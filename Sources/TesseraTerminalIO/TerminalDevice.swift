import TesseraTerminalCore

/// Package-internal terminal device operations used to build owned platform I/O seams.
package struct TerminalDevice: Sendable {
  /// Reads raw input byte chunks from terminal input.
  package var bytes: @Sendable () -> AsyncStream<[UInt8]>

  /// Whether ``suspend`` would stop the program and hand the terminal back to a shell.
  package var canSuspend: @Sendable () -> Bool

  /// Reads the terminal's current per-cell pixel size, or `nil` when unknown.
  package var cellPixelSize: @Sendable () async -> CellPixelSize?

  /// Emergency cleanup state for terminal modes acquired by this device.
  package var cleanupState: PlatformCleanupState

  /// Enters the terminal's alternate screen buffer.
  package var enterAltScreen: @Sendable () async throws -> Void

  /// Enables raw input mode.
  package var enterRawMode: @Sendable () async throws -> Void

  /// Leaves the terminal's alternate screen buffer.
  package var exitAltScreen: @Sendable () async throws -> Void

  /// Restores the terminal input mode captured before entering raw mode.
  package var exitRawMode: @Sendable () async throws -> Void

  /// Drops what the terminal has sent and not been read, up to its answers to what it was
  /// asked: stops reading for ``bytes``, calls `ask`, which writes one query for the primary
  /// device attributes (`CSI c`), and discards input until the terminal has answered
  /// `answers` such queries, for at most half a second.
  ///
  /// A device that cannot discard input calls nothing.
  package var dropInput:
    @Sendable (_ answers: Int, _ ask: @escaping @Sendable () async throws -> Void)
      async throws -> Void

  /// Whether byte and size streams terminate together after draining one input source.
  package var inputStreamsShareLifetime: Bool

  /// Reads the terminal's current size.
  package var size: @Sendable () async throws -> TerminalSize

  /// Streams terminal-size changes.
  package var sizeChanges: @Sendable () -> AsyncStream<TerminalSize>

  /// Stops the program the way Ctrl-Z stops one that leaves the key to its terminal, and
  /// returns once it runs in the foreground again.
  ///
  /// The device stops reading input first and then calls its argument, which leaves every
  /// terminal mode but raw mode. The device leaves raw mode itself, last before the stop, so
  /// that the terminal sends no signal for a key pressed until then, and enters it again
  /// before it reads on. Input not yet read at the stop is dropped. With `answers`, the
  /// device also discards input before the stop, as ``dropInput`` does, until the terminal
  /// has answered that many queries, of which `leaveModes` asks the last.
  package var suspend:
    @Sendable (
      _ answers: Int?, _ leaveModes: @escaping @Sendable () async throws -> Void
    ) async throws -> Void

  /// Performs one output write operation and returns the number of bytes written.
  ///
  /// The write either blocks until it makes progress or throws. `PlatformIO.flush` retries
  /// only `PlatformIOError.writeInterrupted`, so an implementation waits out a full output
  /// buffer itself rather than throwing `PlatformIOError.writeWouldBlock`.
  package var write: @Sendable (ArraySlice<UInt8>) async throws -> Int

  package init(
    bytes: @escaping @Sendable () -> AsyncStream<[UInt8]> = {
      AsyncStream { $0.finish() }
    },
    canSuspend: @escaping @Sendable () -> Bool = { false },
    cellPixelSize: @escaping @Sendable () async -> CellPixelSize? = { nil },
    cleanupState: PlatformCleanupState = .unavailable,
    dropInput:
      @escaping @Sendable (Int, @escaping @Sendable () async throws -> Void)
      async throws -> Void = { _, _ in },
    enterAltScreen: @escaping @Sendable () async throws -> Void = {},
    enterRawMode: @escaping @Sendable () async throws -> Void = {},
    exitAltScreen: @escaping @Sendable () async throws -> Void = {},
    exitRawMode: @escaping @Sendable () async throws -> Void = {},
    inputStreamsShareLifetime: Bool = false,
    size: @escaping @Sendable () async throws -> TerminalSize,
    sizeChanges: @escaping @Sendable () -> AsyncStream<TerminalSize> = {
      AsyncStream { $0.finish() }
    },
    suspend:
      @escaping @Sendable (Int?, @escaping @Sendable () async throws -> Void)
      async throws -> Void = { _, _ in },
    write: @escaping @Sendable (ArraySlice<UInt8>) async throws -> Int
  ) {
    self.bytes = bytes
    self.canSuspend = canSuspend
    self.cellPixelSize = cellPixelSize
    self.cleanupState = cleanupState
    self.dropInput = dropInput
    self.enterAltScreen = enterAltScreen
    self.enterRawMode = enterRawMode
    self.exitAltScreen = exitAltScreen
    self.exitRawMode = exitRawMode
    self.inputStreamsShareLifetime = inputStreamsShareLifetime
    self.size = size
    self.sizeChanges = sizeChanges
    self.suspend = suspend
    self.write = write
  }
}
