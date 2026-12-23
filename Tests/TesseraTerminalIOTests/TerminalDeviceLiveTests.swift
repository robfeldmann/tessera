import CustomDump
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraTerminalIO

#if os(macOS)
  // Serialized because every test drives a real PTY pair (`openpty`, `tcsetattr` and
  // `TIOCSWINSZ` on the replica). The suite injects `.disabled` cleanup, so it never
  // reaches the `tessera_cleanup_*` shim.
  @Suite(.serialized)
  struct TerminalDeviceLiveTests {
    @Test
    func `live terminal writes alternate screen bytes to pty`() async throws {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      let io = pty.io()

      try await io.enableAltScreen()
      try await io.disableAltScreen()

      expectNoDifference(
        try pty.readAvailable(),
        Array("\u{1B}[?1049h\u{1B}[?1049l".utf8)
      )
    }

    @Test
    func `live terminal raw mode disables echo and restores termios`() async throws {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      let original = try pty.termios()
      let io = pty.io()

      try await io.enableRawMode()
      let raw = try pty.termios()
      try await io.disableRawMode()
      let restored = try pty.termios()

      let rawModeMask = tcflag_t(ICANON | ECHO)
      #expect(raw.c_lflag & tcflag_t(ICANON) == 0)
      #expect(raw.c_lflag & tcflag_t(ECHO) == 0)
      expectNoDifference(restored.c_lflag & rawModeMask, original.c_lflag & rawModeMask)
    }

    @Test
    func `live raw mode tells enter from control j`() async throws {
      let pty = try PTYFixture()
      defer { pty.closeAll() }

      let io = pty.io()
      try await io.enableRawMode()
      try pty.send([0x0D, 0x0A])
      var events = io.events.makeAsyncIterator()
      let first = await events.next()
      let second = await events.next()
      try await io.disableRawMode()

      expectNoDifference(first, .key(Key(code: .enter)))
      expectNoDifference(second, .key(Key(code: .character("j"), modifiers: .control)))
    }

    @Test
    func `live raw mode hands control s and control q to the program`() async throws {
      let pty = try PTYFixture()
      defer { pty.closeAll() }

      let io = pty.io()
      try await io.enableRawMode()
      // With flow control on, the device keeps the first two and Enter arrives first.
      try pty.send([0x13, 0x11, 0x0D])
      var events = io.events.makeAsyncIterator()
      let first = await events.next()
      try await io.disableRawMode()

      expectNoDifference(first, .key(Key(code: .character("s"), modifiers: .control)))
    }

    @Test
    func `live terminal reads configured pty size`() async throws {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      try pty.setSize(columns: 132, rows: 43)
      let io = pty.io()

      let size = try await io.size()

      expectNoDifference(size, TerminalSize(columns: 132, rows: 43))
    }

    @Test
    func `live terminal reports per-cell pixel geometry from pty size`() async throws {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      try pty.setSize(columns: 10, rows: 5, xPixels: 200, yPixels: 100)
      let io = pty.io()

      let pixelSize = await io.cellPixelSize()

      expectNoDifference(pixelSize, CellPixelSize(height: 20, width: 20))
    }

    @Test
    func `live terminal reports nil cell pixels for zero pixel fields`() async throws {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      try pty.setSize(columns: 10, rows: 5, xPixels: 0, yPixels: 0)
      let io = pty.io()

      let pixelSize = await io.cellPixelSize()

      expectNoDifference(pixelSize, nil)
    }

    @Test
    func `live terminal flush writes bytes to pty`() async throws {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      let io = pty.io()

      await io.write([0x48, 0x69])
      try await io.flush()

      expectNoDifference(try pty.readAvailable(), [0x48, 0x69])
    }

    @Test
    func `live terminal reports unsupported invalid descriptors`() async throws {
      let io = PlatformIO(
        terminalDevice: .live(
          handles: PlatformHandles(
            stdin: FileDescriptor(rawValue: -1),
            stdout: FileDescriptor(rawValue: -1)
          )
        ),
        cleanupRegistry: .disabled
      )

      await #expect(throws: PlatformIOError.rawModeFailed(errno: .badFileDescriptor)) {
        try await io.enableRawMode()
      }
    }
  }

  // Each test creates its fixture, uses it on its own task, and closes it in `defer`; the
  // fixture is never shared, and only its descriptor values reach `PlatformIO`.
  private final class PTYFixture {
    private var primaryFileDescriptor: CInt = -1
    private var replicaFileDescriptor: CInt = -1

    init() throws {
      guard
        openpty(
          &primaryFileDescriptor,
          &replicaFileDescriptor,
          nil,
          nil,
          nil
        ) == 0
      else {
        throw PlatformIOError.writeFailed(errno: .init(rawValue: errno))
      }
      let flags = fcntl(primaryFileDescriptor, F_GETFL)
      _ = fcntl(primaryFileDescriptor, F_SETFL, flags | O_NONBLOCK)
    }

    func io() -> PlatformIO {
      PlatformIO(terminalDevice: .live(handles: handles()), cleanupRegistry: .disabled)
    }

    func handles() -> PlatformHandles {
      PlatformHandles(
        stdin: FileDescriptor(rawValue: replicaFileDescriptor),
        stdout: FileDescriptor(rawValue: replicaFileDescriptor)
      )
    }

    func closeAll() {
      if primaryFileDescriptor >= 0 {
        close(primaryFileDescriptor)
        primaryFileDescriptor = -1
      }
      if replicaFileDescriptor >= 0 {
        close(replicaFileDescriptor)
        replicaFileDescriptor = -1
      }
    }

    func readAvailable() throws -> [UInt8] {
      var bytes: [UInt8] = []
      var buffer = [UInt8](repeating: 0, count: 1_024)
      while true {
        let count = buffer.withUnsafeMutableBufferPointer { pointer in
          read(primaryFileDescriptor, pointer.baseAddress, pointer.count)
        }
        if count > 0 {
          bytes.append(contentsOf: buffer.prefix(count))
        } else if count < 0, errno == EAGAIN || errno == EWOULDBLOCK {
          return bytes
        } else if count == 0 {
          return bytes
        } else if errno == EINTR {
          continue
        } else {
          throw PlatformIOError.writeFailed(errno: .init(rawValue: errno))
        }
      }
    }

    /// Writes `bytes` as the terminal does when keys are pressed.
    func send(_ bytes: [UInt8]) throws {
      guard write(primaryFileDescriptor, bytes, bytes.count) == bytes.count else {
        throw PlatformIOError.writeFailed(errno: .init(rawValue: errno))
      }
    }

    func setSize(
      columns: UInt16,
      rows: UInt16,
      xPixels: UInt16 = 0,
      yPixels: UInt16 = 0
    ) throws {
      var size = winsize(
        ws_row: rows,
        ws_col: columns,
        ws_xpixel: xPixels,
        ws_ypixel: yPixels
      )
      guard ioctl(replicaFileDescriptor, UInt(TIOCSWINSZ), &size) == 0 else {
        throw PlatformIOError.terminalSizeUnavailable(errno: .init(rawValue: errno))
      }
    }

    func termios() throws -> termios {
      var value = Darwin.termios()
      guard tcgetattr(replicaFileDescriptor, &value) == 0 else {
        throw PlatformIOError.rawModeFailed(errno: .init(rawValue: errno))
      }
      return value
    }
  }
#endif
