import CustomDump
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalTestSupport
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
    func `live raw mode leaves control c and control z to the device by default`()
      async throws
    {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      let original = try pty.attributes
      let io = pty.io()

      try await io.enableRawMode()
      let raw = try pty.attributes
      try await io.disableRawMode()

      let extended = tcflag_t(ISIG | IEXTEN)
      expectNoDifference(raw.local & extended, extended)
      expectNoDifference(raw.characters, original.characters)
    }

    @Test
    func `live raw mode reads the interrupt keys as keys and leaves control backslash`()
      async throws
    {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      let before = try pty.attributes
      let io = pty.io(readsInterruptKeys: true)

      try await io.enableRawMode()
      let raw = try pty.attributes
      // Ctrl-C, Ctrl-Z, Ctrl-V, Ctrl-O, Ctrl-Y.
      try pty.send([0x03, 0x1A, 0x16, 0x0F, 0x19])
      var events = io.events.makeAsyncIterator()
      var keys: [InputEvent?] = []
      for _ in 0..<5 {
        keys.append(await events.next())
      }
      try await io.disableRawMode()

      #expect(raw.local & tcflag_t(ISIG) != 0)
      #expect(raw.characters[Int(VQUIT)] == before.characters[Int(VQUIT)])
      expectNoDifference(
        keys,
        "czvoy".map { .key(Key(code: .character($0), modifiers: .control)) })
      expectNoDifference(try pty.attributes, before)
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
#endif
