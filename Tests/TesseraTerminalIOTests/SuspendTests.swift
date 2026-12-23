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

          try #require(tessera_suspend(STDIN_FILENO) == 0)

          try #require(!isInputWaiting(for: 0))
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
