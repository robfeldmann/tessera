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
  /// The device over the standard handles of a child that has adopted a pty.
  private func standardIO(readsInterruptKeys: Bool) -> PlatformIO {
    let handles = PlatformHandles(
      stdin: FileDescriptor(rawValue: STDIN_FILENO),
      stdout: FileDescriptor(rawValue: STDOUT_FILENO))
    return PlatformIO(
      terminalDevice: .live(handles: handles, readsInterruptKeys: readsInterruptKeys),
      cleanupRegistry: .disabled)
  }

  @Suite(.serialized, .timeLimit(.minutes(1)))
  struct TerminalDeviceLiveTests {
    /// The key as the Kitty protocol sends it, which the device raises nothing for.
    private static let quitKey = "\u{1B}[92;5u"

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
    func `control backslash sent as a key ends a session that reads the interrupt keys`()
      async throws
    {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      try pty.send(Array(Self.quitKey.utf8))

      let hasEnded = await pty.reading {
        await #expect(processExitsWith: .signal(SIGQUIT)) { [path = pty.path as String] in
          try PTYFixture.adopt(path: path)
          let io = standardIO(readsInterruptKeys: true)
          try await io.enableRawMode()
          // Nothing takes the events, as with a program that hangs.
          let events = io.events
          try await Task.sleep(for: .seconds(20))
          withExtendedLifetime(events) {}
        }
      }
      #expect(hasEnded)
    }

    /// The key is pressed again and again, so that one press falls after the second the
    /// reader gives the paste, however long the child takes to start. The presses are
    /// further apart than that second.
    @Test
    func `control backslash ends a session whose terminal lost the end of a paste`()
      async throws
    {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      try pty.send(Array("\u{1B}[200~abc".utf8))
      let quitKey = Array(Self.quitKey.utf8)
      let presses = Task {
        while !Task.isCancelled {
          try? await Task.sleep(for: .seconds(2))
          try? pty.send(quitKey)
        }
      }
      defer { presses.cancel() }

      let hasEnded = await pty.reading {
        await #expect(processExitsWith: .signal(SIGQUIT)) { [path = pty.path as String] in
          try PTYFixture.adopt(path: path)
          let io = standardIO(readsInterruptKeys: true)
          try await io.enableRawMode()
          let events = io.events
          try await Task.sleep(for: .seconds(20))
          withExtendedLifetime(events) {}
        }
      }
      #expect(hasEnded)
    }

    @Test
    func `control backslash sent as a key stays a key in any other session`() async throws
    {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      try pty.send(Array(Self.quitKey.utf8))

      let hasEnded = await pty.reading {
        await #expect(processExitsWith: .success) { [path = pty.path as String] in
          try PTYFixture.adopt(path: path)
          let io = standardIO(readsInterruptKeys: false)
          try await io.enableRawMode()
          var events = io.events.makeAsyncIterator()
          let event = await events.next()
          try await io.disableRawMode()
          try #require(event == .key(Key(code: .character("\\"), modifiers: .control)))
        }
      }
      #expect(hasEnded)
    }

    /// The first wait of the reader is the one macOS shows: it does not end when raw mode
    /// makes the keys typed before it readable. Nothing here depends on how fast either
    /// side is.
    @Test
    func `keys typed before raw mode arrive once it is set`() async throws {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      try pty.send(Array("abc".utf8))
      let (sleeping, continuation) = AsyncStream.makeStream(of: Void.self)
      let waits = SyscallCallCounter()
      var system = POSIXSystem.live
      system.poll = { descriptors, count, timeout in
        guard waits.increment() == 0 else {
          return poll(descriptors, count, timeout)
        }
        continuation.yield()
        // The second descriptor is the pipe that wakes the reader: no input ends this.
        return poll(descriptors.map { $0 + 1 }, 1, -1)
      }
      let io = POSIXSystem.$override.withValue(system) { pty.io() }
      var reader = sleeping.makeAsyncIterator()
      _ = await reader.next()

      try await io.enableRawMode()
      var events = io.events.makeAsyncIterator()
      var keys: [InputEvent?] = []
      for _ in 0..<3 {
        keys.append(await events.next())
      }
      try await io.disableRawMode()

      expectNoDifference(keys, "abc".map { .key(Key(code: .character($0))) })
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
