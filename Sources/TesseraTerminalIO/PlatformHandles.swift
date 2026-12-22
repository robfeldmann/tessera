#if os(macOS) || os(Linux)
  // `PlatformCleanupState` stores a `termios`, which Swift 6.4 on Linux attributes to this
  // module (its header includes `<termios.h>`) and wants imported by the storing file.
  import CTesseraTerminalPlatform

  /// POSIX terminal handles for standard input and output.
  ///
  /// The descriptors are borrowed from the process for its whole lifetime and are never
  /// closed by this type, so copies (including the raw values captured by the live
  /// device's closures) cannot outlive them.
  package struct PlatformHandles {
    package let stdin: FileDescriptor
    package let stdout: FileDescriptor

    package init(stdin: FileDescriptor, stdout: FileDescriptor) {
      self.stdin = stdin
      self.stdout = stdout
    }

    /// Creates handles for this process's standard terminal file descriptors.
    package static func standard() throws -> Self {
      Self(
        stdin: FileDescriptor(rawValue: STDIN_FILENO),
        stdout: FileDescriptor(rawValue: STDOUT_FILENO)
      )
    }
  }

  package struct PlatformCleanupState: Sendable {
    package static let unavailable = Self(
      inputFileDescriptor: -1,
      outputFileDescriptor: -1
    ) { nil }

    private let inputFileDescriptor: CInt
    private let outputFileDescriptor: CInt
    private let savedTermios: @Sendable () async -> termios?

    package init(
      inputFileDescriptor: CInt,
      outputFileDescriptor: CInt,
      savedTermios: @escaping @Sendable () async -> termios?
    ) {
      self.inputFileDescriptor = inputFileDescriptor
      self.outputFileDescriptor = outputFileDescriptor
      self.savedTermios = savedTermios
    }

    package func install(
      teardownBytes: [UInt8],
      in cleanupRegistry: CleanupRegistryClient
    ) async {
      await cleanupRegistry.install(
        PlatformCleanupRegistration(
          inputFileDescriptor: inputFileDescriptor,
          outputFileDescriptor: outputFileDescriptor,
          savedTermios: await savedTermios(),
          teardownBytes: teardownBytes
        )
      )
    }
  }
#elseif os(Windows)
  /// Windows terminal handles for standard input and output consoles.
  ///
  /// The handles are borrowed from the process for its whole lifetime and are never closed
  /// by this type.
  package struct PlatformHandles {
    package let inputHandle: UInt
    package let outputHandle: UInt

    package init(inputHandle: UInt, outputHandle: UInt) {
      self.inputHandle = inputHandle
      self.outputHandle = outputHandle
    }

    /// Creates handles for this process's standard terminal console handles.
    package static func standard() throws -> Self {
      let system = WindowsConsoleSystem.current
      guard let inputHandle = system.standardInputHandle(),
        let outputHandle = system.standardOutputHandle()
      else {
        throw PlatformIOError.unsupportedTerminalEnvironment
      }

      guard system.getConsoleMode(inputHandle) != nil,
        system.getConsoleMode(outputHandle) != nil
      else {
        throw PlatformIOError.unsupportedTerminalEnvironment
      }

      return Self(inputHandle: inputHandle, outputHandle: outputHandle)
    }
  }

  package struct PlatformCleanupState: Sendable {
    package static let unavailable = Self(
      inputHandle: 0,
      outputHandle: 0
    ) { nil }

    private let inputHandle: UInt
    private let outputHandle: UInt
    private let savedConsoleModes: @Sendable () async -> WindowsConsoleMode.SavedModes?

    package init(
      inputHandle: UInt,
      outputHandle: UInt,
      savedConsoleModes: @escaping @Sendable () async -> WindowsConsoleMode.SavedModes?
    ) {
      self.inputHandle = inputHandle
      self.outputHandle = outputHandle
      self.savedConsoleModes = savedConsoleModes
    }

    package func install(
      teardownBytes: [UInt8],
      in cleanupRegistry: CleanupRegistryClient
    ) async {
      guard let modes = await savedConsoleModes() else {
        return
      }

      await cleanupRegistry.install(
        PlatformCleanupRegistration(
          inputHandle: inputHandle,
          outputHandle: outputHandle,
          savedInputMode: modes.input,
          savedOutputMode: modes.output,
          teardownBytes: teardownBytes
        )
      )
    }
  }
#else
  /// Unsupported-platform placeholder handles.
  package enum PlatformHandles {
    package static func standard() throws -> Self {
      throw PlatformIOError.unsupportedPlatform
    }
  }

  package struct PlatformCleanupState: Sendable {
    package static let unavailable = Self()

    package func install(
      teardownBytes: [UInt8],
      in cleanupRegistry: CleanupRegistryClient
    ) async {}
  }
#endif
