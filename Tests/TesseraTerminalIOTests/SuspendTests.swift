#if os(macOS) || os(Linux)
  import CTesseraTerminalPlatform
  import TesseraTerminalTestSupport
  import Testing

  @testable import TesseraTerminalIO

  /// The stop itself, in a process that leads its session, which the kernel does not stop.
  struct SuspendTests {
    @Test(.timeLimit(.minutes(1)))
    func `a stop drops what the terminal still held and goes on where no shell watches`()
      async throws
    {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      try pty.send(Array("typed\n".utf8))

      let hasEnded = await pty.reading {
        await #expect(processExitsWith: .success) { [path = pty.path as String] in
          try PTYFixture.adopt(path: path)
          try #require(isInputWaiting(for: 10_000))

          try #require(tessera_suspend(STDIN_FILENO, nil) == 0)

          try #require(!isInputWaiting(for: 0))
        }
      }
      #expect(hasEnded)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a stop leaves the attributes it is given and the cleanup there was`()
      async throws
    {
      let pty = try PTYFixture()
      defer { pty.closeAll() }

      let hasEnded = await pty.reading {
        await #expect(processExitsWith: .success) { [path = pty.path as String] in
          try PTYFixture.adopt(path: path)
          var cooked = termios()
          try #require(tcgetattr(STDIN_FILENO, &cooked) == 0)
          var raw = cooked
          raw.c_lflag &= ~tcflag_t(ICANON)
          try #require(tcsetattr(STDIN_FILENO, TCSANOW, &raw) == 0)
          tessera_cleanup_install(STDIN_FILENO, STDOUT_FILENO, nil, 0, &cooked)

          try #require(tessera_suspend(STDIN_FILENO, &cooked) == 0)

          var left = termios()
          try #require(tcgetattr(STDIN_FILENO, &left) == 0)
          try #require(left.c_lflag & tcflag_t(ICANON) != 0)
          try #require(tessera_cleanup_has_saved_termios_for_testing() == 1)
        }
      }
      #expect(hasEnded)
    }

    @Test(.timeLimit(.minutes(1)))
    func `a program that leads its session cannot be suspended`() async throws {
      let pty = try PTYFixture()
      defer { pty.closeAll() }

      let hasEnded = await pty.reading {
        await #expect(processExitsWith: .success) { [path = pty.path as String] in
          try PTYFixture.adopt(path: path)

          // It is in the foreground, so nothing but its session keeps it from a stop.
          try #require(tcgetpgrp(STDIN_FILENO) == getpgrp())
          try #require(tessera_can_suspend(STDIN_FILENO) == 0)
        }
      }
      #expect(hasEnded)
    }
  }

  /// Whether standard input has something to read within `milliseconds`.
  private func isInputWaiting(for milliseconds: CInt) -> Bool {
    var descriptor = pollfd(fd: STDIN_FILENO, events: Int16(POLLIN), revents: 0)
    return poll(&descriptor, 1, milliseconds) == 1
  }
#endif
