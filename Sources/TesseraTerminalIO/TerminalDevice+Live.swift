import CTesseraTerminalPlatform
import Synchronization
import SystemPackage
import TesseraTerminalCore

extension TerminalDevice {
  package static var live: Self {
    do {
      return try liveFromStandardHandles()
    } catch {
      return failing(error)
    }
  }

  private static var unsupported: Self {
    failing(PlatformIOError.unsupportedPlatform)
  }

  private static func liveFromStandardHandles() throws -> Self {
    #if os(macOS) || os(Linux) || os(Windows)
      return live(handles: try PlatformHandles.standard())
    #else
      throw PlatformIOError.unsupportedPlatform
    #endif
  }

  private static func failing(_ error: any Error) -> Self {
    Self(
      bytes: { AsyncStream { $0.finish() } },
      enterAltScreen: { throw error },
      enterRawMode: { throw error },
      exitAltScreen: { throw error },
      exitRawMode: { throw error },
      size: { throw error },
      write: { _ in throw error }
    )
  }

  /// The device behind `handles`.
  ///
  /// A session that reads them is still ended by Ctrl-`\`: the device raises `SIGQUIT` for
  /// it, and where the terminal sends it as a key, the input reader raises it.
  ///
  /// - Parameter readsInterruptKeys: Whether raw mode hands Ctrl-C and Ctrl-Z to the reader
  ///   as bytes, in place of the signals a POSIX device sends for them. A Windows console in
  ///   raw mode always does.
  package static func live(handles: PlatformHandles, readsInterruptKeys: Bool = false)
    -> Self
  {
    #if os(macOS) || os(Linux)
      let input = LiveInput()
      let mode = LiveTerminalMode()
      let stdin = handles.stdin.rawValue
      let stdout = handles.stdout.rawValue
      let size: @Sendable () throws -> TerminalSize = {
        try readTerminalSize(fileDescriptor: stdout)
      }
      let write: @Sendable (ArraySlice<UInt8>) throws -> Int = { bytes in
        try writeOnce(bytes, to: stdout)
      }

      let quit: (@Sendable () -> Void)? =
        readsInterruptKeys ? { @Sendable in tessera_end_quit(stdin) } : nil
      return Self(
        bytes: { input.bytes(fileDescriptor: stdin, quit: quit) },
        canSuspend: { tessera_can_suspend(stdin) != 0 },
        cellPixelSize: { readCellPixelSize(fileDescriptor: stdout) },
        cleanupState: PlatformCleanupState(
          inputFileDescriptor: stdin,
          outputFileDescriptor: stdout
        ) { await mode.savedTermios() },
        dropInput: { answers, ask in
          _ = try await input.withReaderParked(after: ask) { source in
            source.dropInput(untilAnswers: answers)
          }
        },
        enterAltScreen: {
          // DEC private mode 1049: enter alternate screen, `CSI ? 1049 h`.
          try writeAll(Array("\u{1B}[?1049h".utf8), to: stdout)
        },
        enterRawMode: {
          try await mode.enterRawMode(
            fileDescriptor: stdin, readsInterruptKeys: readsInterruptKeys)
          // macOS does not wake a sleeping `poll` for the keys typed before raw mode,
          // which only now are there to read.
          await input.pollAgain()
        },
        exitAltScreen: {
          // DEC private mode 1049: leave alternate screen, `CSI ? 1049 l`.
          try writeAll(Array("\u{1B}[?1049l".utf8), to: stdout)
        },
        exitRawMode: { try await mode.exitRawMode(fileDescriptor: stdin) },
        size: size,
        sizeChanges: { TerminalResizeRegistry.sizeChanges { try size() } },
        suspend: { answers, leaveModes in
          // No one enters or leaves raw mode while the program is being suspended, so this
          // holds until the reader is parked.
          let saved = await mode.savedTermios()
          let left = try await input.withReaderParked(after: leaveModes) { source in
            if let answers {
              source.dropInput(untilAnswers: answers)
            }
            return try suspendProgram(
              fileDescriptor: stdin, restoring: saved,
              readsInterruptKeys: readsInterruptKeys)
          }
          if case .some(.some(let left)) = left {
            await mode.saveTermios(left)
          }
        },
        write: write
      )
    #elseif os(Windows)
      let system = WindowsConsoleSystem.current
      let mode = WindowsConsoleMode(
        inputHandle: handles.inputHandle,
        outputHandle: handles.outputHandle,
        system: system
      )
      let inputLoop = WindowsInputLoop(
        inputHandle: handles.inputHandle,
        outputHandle: handles.outputHandle,
        system: system,
        requiresByteAndSizeConsumers: true
      )
      let outputHandle = handles.outputHandle

      return Self(
        bytes: { inputLoop.bytes() },
        cellPixelSize: { nil },
        cleanupState: PlatformCleanupState(
          inputHandle: handles.inputHandle,
          outputHandle: outputHandle
        ) { await mode.savedModes() },
        enterAltScreen: {
          // DEC private mode 1049: enter alternate screen, `CSI ? 1049 h`.
          try writeAll(Array("\u{1B}[?1049h".utf8), to: outputHandle, system: system)
        },
        enterRawMode: { try await mode.enterRawMode() },
        exitAltScreen: {
          // DEC private mode 1049: leave alternate screen, `CSI ? 1049 l`.
          try writeAll(Array("\u{1B}[?1049l".utf8), to: outputHandle, system: system)
        },
        exitRawMode: { try await mode.exitRawMode() },
        inputStreamsShareLifetime: true,
        size: { try readTerminalSize(outputHandle: outputHandle, system: system) },
        sizeChanges: { inputLoop.sizeChanges() },
        write: { try writeOnce($0, to: outputHandle, system: system) }
      )
    #else
      return unsupported
    #endif
  }
}

#if os(macOS) || os(Linux)
  /// The reader of a live device's input, kept so that a suspend can park it.
  private final class LiveInput: Sendable {
    private let source = Mutex<POSIXInputLoop.InputSource?>(nil)

    func bytes(fileDescriptor: CInt, quit: (@Sendable () -> Void)?) -> AsyncStream<
      [UInt8]
    > {
      guard
        let started = POSIXInputLoop.InputSource.start(
          fileDescriptor: fileDescriptor, quit: quit)
      else {
        return AsyncStream { $0.finish() }
      }
      source.withLock { $0 = started.source }
      return started.bytes
    }

    /// Does what `InputSource.pollAgain()` does, or nothing before there is a reader, which
    /// then asks about its descriptor when it starts.
    func pollAgain() async {
      await source.withLock(\.self)?.pollAgain()
    }

    /// Does what `InputSource.withReaderParked(after:_:)` does, or nothing before there is a
    /// reader, and hands the reader to `work`.
    func withReaderParked<Value: Sendable>(
      after prepare: @Sendable () async throws -> Void,
      _ work: @escaping @Sendable (POSIXInputLoop.InputSource) throws -> Value
    ) async throws -> Value? {
      guard let source = source.withLock(\.self) else {
        return nil
      }
      return try await source.withReaderParked(after: prepare) { try work(source) }
    }
  }

  /// Stops the program with the terminal as `saved` describes it, or as it is when raw mode
  /// is off, and enters raw mode again once the program is back. Returns the attributes the
  /// shell left, for the end of raw mode.
  private func suspendProgram(
    fileDescriptor: CInt,
    restoring saved: termios?,
    readsInterruptKeys: Bool
  ) throws -> termios? {
    let error: CInt
    if var saved {
      error = tessera_suspend(fileDescriptor, &saved)
    } else {
      error = tessera_suspend(fileDescriptor, nil)
    }
    guard error == 0 else {
      throw Errno(rawValue: error)
    }
    guard saved != nil else {
      return nil
    }
    return try setRawMode(
      fileDescriptor: fileDescriptor, readsInterruptKeys: readsInterruptKeys)
  }

  /// Sets the terminal's raw mode, and returns the attributes it had before.
  private func setRawMode(fileDescriptor: CInt, readsInterruptKeys: Bool) throws
    -> termios
  {
    var original = termios()
    guard tcgetattr(fileDescriptor, &original) == 0 else {
      throw PlatformIOError.rawModeFailed(errno: Errno(rawValue: errno))
    }

    var raw = original
    raw.c_lflag &= ~tcflag_t(ICANON | ECHO)
    // Enter sends a carriage return and Ctrl-J a line feed. A device that translates one
    // into the other leaves no way to tell them apart. Flow control would keep Ctrl-S and
    // Ctrl-Q for itself, and Ctrl-S would stop the output.
    raw.c_iflag &= ~tcflag_t(ICRNL | IGNCR | INLCR | IXON)
    if readsInterruptKeys {
      tessera_termios_read_interrupt_keys(&raw)
    }

    guard tcsetattr(fileDescriptor, TCSANOW, &raw) == 0 else {
      throw PlatformIOError.rawModeFailed(errno: Errno(rawValue: errno))
    }
    return original
  }

  private actor LiveTerminalMode {
    private var originalTermios: termios?

    func enterRawMode(fileDescriptor: CInt, readsInterruptKeys: Bool) throws {
      if originalTermios != nil {
        return
      }

      originalTermios = try setRawMode(
        fileDescriptor: fileDescriptor, readsInterruptKeys: readsInterruptKeys)
    }

    /// Takes `termios` as what the end of raw mode restores.
    func saveTermios(_ termios: termios) {
      originalTermios = termios
    }

    func exitRawMode(fileDescriptor: CInt) throws {
      guard var originalTermios else {
        return
      }

      guard tcsetattr(fileDescriptor, TCSANOW, &originalTermios) == 0 else {
        throw PlatformIOError.rawModeFailed(errno: Errno(rawValue: errno))
      }

      self.originalTermios = nil
    }

    func savedTermios() -> termios? {
      originalTermios
    }
  }

  private func readTerminalSize(fileDescriptor: CInt) throws -> TerminalSize {
    var windowSize = winsize()
    let result = ioctl(fileDescriptor, UInt(TIOCGWINSZ), &windowSize)

    guard result != -1, windowSize.ws_col > 0, windowSize.ws_row > 0 else {
      throw PlatformIOError.terminalSizeUnavailable(errno: Errno(rawValue: errno))
    }

    return TerminalSize(
      columns: Int(windowSize.ws_col),
      rows: Int(windowSize.ws_row)
    )
  }

  private func readCellPixelSize(fileDescriptor: CInt) -> CellPixelSize? {
    var windowSize = winsize()
    guard ioctl(fileDescriptor, UInt(TIOCGWINSZ), &windowSize) != -1,
      windowSize.ws_col > 0,
      windowSize.ws_row > 0,
      windowSize.ws_xpixel > 0,
      windowSize.ws_ypixel > 0
    else {
      return nil
    }

    return CellPixelSize(
      height: Int(windowSize.ws_ypixel) / Int(windowSize.ws_row),
      width: Int(windowSize.ws_xpixel) / Int(windowSize.ws_col)
    )
  }

  /// Writes once, waiting for the terminal to accept bytes when it would block.
  ///
  /// Throws `CancellationError` when the calling task is cancelled during that wait. The
  /// caller keeps the bytes that were not written.
  private func writeOnce(
    _ bytes: ArraySlice<UInt8>,
    to fileDescriptor: CInt
  ) throws -> Int {
    while true {
      do {
        return try POSIXSyscalls.write(fileDescriptor: fileDescriptor, bytes: bytes)
      } catch PlatformIOError.writeWouldBlock {
        try POSIXSyscalls.waitUntilWritable(fileDescriptor: fileDescriptor)
      } catch PlatformIOError.writeInterrupted {
        continue
      }
    }
  }

  private func writeAll(_ bytes: [UInt8], to fileDescriptor: CInt) throws {
    var offset = 0

    while offset < bytes.count {
      do {
        let written = try writeOnce(bytes[offset...], to: fileDescriptor)

        guard written > 0 else {
          throw PlatformIOError.writeFailed(errno: Errno(rawValue: 0))
        }

        offset += written
      } catch PlatformIOError.writeInterrupted {
        continue
      }
    }
  }
#endif

#if os(Windows)
  private func readTerminalSize(
    outputHandle: UInt,
    system: WindowsConsoleSystem
  ) throws -> TerminalSize {
    guard let size = system.terminalSize(outputHandle) else {
      throw PlatformIOError.consoleOperationFailed(
        operation: .getConsoleScreenBufferInfo,
        errorCode: system.lastErrorCode()
      )
    }
    return size
  }

  private func writeOnce(
    _ bytes: ArraySlice<UInt8>,
    to outputHandle: UInt,
    system: WindowsConsoleSystem
  ) throws -> Int {
    guard bytes.isEmpty == false else {
      return 0
    }

    // The rest of a frame would land on the restored screen of a process that is ending.
    let announcement = tessera_cleanup_write_begin()
    guard announcement >= 0 else {
      return bytes.count
    }
    defer { tessera_cleanup_write_end(announcement) }

    let count = min(bytes.count, Int(UInt32.max))
    guard
      let written = bytes.withUnsafeBufferPointer({ buffer in
        system.writeFile(outputHandle, buffer.baseAddress, UInt32(count))
      })
    else {
      throw PlatformIOError.consoleOperationFailed(
        operation: .writeFile,
        errorCode: system.lastErrorCode()
      )
    }

    return written
  }

  private func writeAll(
    _ bytes: [UInt8],
    to outputHandle: UInt,
    system: WindowsConsoleSystem
  ) throws {
    var offset = 0

    while offset < bytes.count {
      let written = try writeOnce(bytes[offset...], to: outputHandle, system: system)

      guard written > 0 else {
        throw PlatformIOError.writeFailed(errno: Errno(rawValue: 0))
      }

      offset += written
    }
  }

  extension TerminalDevice {
    package static func windowsConsoleMode(
      inputHandle: UInt,
      outputHandle: UInt,
      system: WindowsConsoleSystem = .current
    ) -> Self {
      let mode = WindowsConsoleMode(
        inputHandle: inputHandle,
        outputHandle: outputHandle,
        system: system
      )

      return Self(
        cleanupState: PlatformCleanupState(
          inputHandle: inputHandle,
          outputHandle: outputHandle
        ) { await mode.savedModes() },
        enterRawMode: { try await mode.enterRawMode() },
        exitRawMode: { try await mode.exitRawMode() },
        size: { throw PlatformIOError.unsupportedPlatform },
        write: { _ in throw PlatformIOError.unsupportedPlatform }
      )
    }
  }
#endif
