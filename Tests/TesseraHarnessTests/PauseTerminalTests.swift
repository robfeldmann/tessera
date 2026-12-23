#if os(macOS) || os(Linux)
  import CustomDump
  import TesseraTerminalIO
  import TesseraTerminalSnapshotSupport
  import TesseraTerminalTestSupport
  import Testing

  /// Ctrl-Z and `fg`, pressed and typed at a program that runs as the job of a real shell.
  ///
  /// Each test runs an interactive bash in a child process whose controlling terminal is a
  /// pseudo-terminal, and plays the terminal from here. The program is `launch keys` of
  /// `TerminalTestProgram`.
  @TerminalPlayer
  @Suite(
    .serialized, .timeLimit(.minutes(2)),
    .enabled(if: access(bash, X_OK) == 0, "This machine has no \(bash)."),
    .disabled(
      if: VirtualTerminal.isGhosttyUnavailable,
      "Ghostty virtual terminal support is unavailable in this build.")
  )
  struct PauseTerminalTests {
    @Test
    func `control z hands the shell its terminal and fg brings the program back`()
      async throws
    {
      try await playShell { shell in
        try await shell.launch()
        try shell.terminal.press("x")
        try await shell.terminal.wait { $0.shows("text: abcx") }
        let screen = shell.terminal.output.rows

        try await shell.pause()

        try shell.terminal.expectRestored()
        #expect(!shell.terminal.output.shows("text: abcx"))
        try await shell.expectReadsKeys()

        try await shell.foreground(showing: "text: abcx")

        expectNoDifference(shell.terminal.output.rows, screen)
        try shell.terminal.press("y")
        try await shell.terminal.wait { $0.shows("text: abcxy") }
        try await shell.interrupt()
      }
    }

    /// The second press reaches the program, the terminal, or the shell, by its distance
    /// from the first.
    @Test(arguments: [0, 4, 12, 20, 40])
    func `control z pressed twice takes one fg`(milliseconds: Int) async throws {
      try await playShell { shell in
        try await shell.launch()
        // A program that has read a key has read the replies to its queries before it, which
        // a pause waits for.
        try shell.terminal.press("x")
        try await shell.terminal.wait { $0.shows("text: abcx") }
        let prompts = shell.prompts

        try shell.terminal.press("\u{1A}")
        try await Task.sleep(for: .milliseconds(milliseconds))
        try shell.terminal.press("\u{1A}")
        try await shell.terminal.wait { _ in shell.prompts > prompts }

        try await shell.foreground(showing: "text: abcx")
        try shell.terminal.press("y")
        try await shell.terminal.wait { $0.shows("text: abcxy") }
        try await shell.interrupt()
      }
    }

    @Test
    func `a size that changes while the program is stopped is drawn on fg`() async throws
    {
      try await playShell { shell in
        try await shell.launch()
        #expect(shell.terminal.output.shows("size: 80x24"))
        try await shell.pause()

        try shell.terminal.pty.setSize(columns: 60, rows: 20)

        try await shell.foreground(showing: "size: 60x20")
        #expect(shell.terminal.output.shows("text: abc"))
        try await shell.interrupt()
      }
    }

    @Test
    func `bg leaves the terminal to the shell and the program stops again`() async throws
    {
      try await playShell { shell in
        try await shell.launch()
        try await shell.pause()

        let start = shell.terminal.output.bytes.count
        try await shell.run("bg")
        // The shell tells of the stop once, before the prompt that follows it, so it is
        // asked until it has.
        let deadline = ContinuousClock.now + .seconds(30)
        while try await !shell.run("jobs").contains("Stopped") {
          try #require(ContinuousClock.now < deadline)
        }
        try await shell.expectReadsKeys()
        #expect(!shell.terminal.output.bytes.dropFirst(start).contains(0x1B))
        try shell.terminal.expectRestored()

        try await shell.foreground(showing: "text: abc")
        try shell.terminal.press("x")
        try await shell.terminal.wait { $0.shows("text: abcx") }
        try await shell.interrupt()
      }
    }

    @Test
    func `the kitty protocol is off while the shell has the terminal and on after fg`()
      async throws
    {
      try await playShell { shell in
        try await shell.launch()
        #expect(shell.terminal.output.keyboardModes == 1)
        try shell.terminal.press("x")
        try await shell.terminal.wait { $0.shows("text: abcx") }

        // Ctrl-Z as the protocol sends it.
        try await shell.pause(pressing: "\u{1B}[122;5u")

        try shell.terminal.expectRestored()
        try await shell.expectReadsKeys()

        try await shell.foreground(showing: "text: abcx")

        try await shell.terminal.wait { $0.keyboardModes == 1 }
        let prompts = shell.prompts
        // Ctrl-Shift-Z undoes, and pauses nothing.
        try shell.terminal.press("\u{1B}[122:90;6u\u{1B}[122:90;6:3u")
        try await shell.terminal.wait { !$0.shows("abcx") }
        #expect(shell.prompts == prompts)
        try await shell.pause(pressing: "\u{1B}[122;5u")
        try shell.terminal.expectRestored()
        try await shell.foreground(showing: "text: abc")
        try await shell.interrupt()
      }
    }

    @Test
    func `a program a script runs pauses together with the script`() async throws {
      let scratch = try ScratchDirectory()
      let script = try scratch.write(
        "script.sh", "\"$PROGRAM\" launch keys\necho ended\n")
      try await playShell { shell in
        try await shell.launch("\(bash) \(script)")

        try await shell.pause()

        try shell.terminal.expectRestored()
        try await shell.foreground(showing: "text: abc")
        try await shell.interrupt()
      }
    }

    @Test
    func `a program ended while it is stopped writes nothing to the shell`() async throws
    {
      try await playShell { shell in
        try await shell.launch()
        try await shell.pause()

        let start = shell.terminal.output.bytes.count
        try await shell.run("kill -TERM $(jobs -p)")
        let reply = try await shell.run("fg")

        #expect(reply.contains("Terminated"))
        #expect(!shell.terminal.output.bytes.dropFirst(start).contains(0x1B))
      }
    }

    @Test
    func `the keys queued behind control z reach neither the shell nor the program`()
      async throws
    {
      try await playShell { shell in
        try await shell.launch()
        let start = shell.terminal.output.bytes.count
        let prompts = shell.prompts

        // The press as the Kitty protocol sends it, its release, Enter, and a letter.
        try shell.terminal.press("\u{1B}[122;5u\u{1B}[122;5:3u\rq")
        try await shell.terminal.wait { _ in shell.prompts > prompts }
        #expect(
          shell.terminal.output.text(from: start).contains("Stopped"))
        // A line the shell had been given would come before this one.
        try await shell.expectReadsKeys()

        try await shell.foreground(showing: "text: abc")
        try shell.terminal.press("x")
        try await shell.terminal.wait { $0.shows("text: abcx") }
        #expect(shell.terminal.output.shows("enters: 0"))
        try await shell.interrupt()
      }
    }

    /// A key's release leaves the terminal after its press, and over a slow link long
    /// after the program has read the press and left the protocol. The terminal here
    /// answers the query behind the pop only after it has sent the release, as one at the
    /// other end of a link would.
    @Test(arguments: [false, true])
    func `a release that arrives after the program has left the protocol reaches no one`(
      pauses: Bool
    ) async throws {
      try await playShell { shell in
        try await shell.launch()
        try shell.terminal.press("x")
        try await shell.terminal.wait { $0.shows("text: abcx") }
        let prompts = shell.prompts
        // Ctrl-Z or Ctrl-C.
        let key = pauses ? 122 : 99

        try shell.terminal.press("\u{1B}[\(key);5u")
        try await shell.terminal.wait(answering: false) { $0.keyboardModes == 0 }
        try await Task.sleep(for: .milliseconds(50))
        try shell.terminal.press("\u{1B}[\(key);5:3u")
        try await shell.terminal.wait { _ in shell.prompts > prompts }

        try await shell.expectReadsKeys()
        if pauses {
          try await shell.foreground(showing: "text: abcx")
          try await shell.interrupt()
        }
      }
    }

    @Test(arguments: [false, true])
    func `a terminal that stops answering holds the program up for half a second at most`(
      pauses: Bool
    ) async throws {
      try await playShell { shell in
        try await shell.launch()
        try shell.terminal.press("x")
        try await shell.terminal.wait { $0.shows("text: abcx") }
        let prompts = shell.prompts
        let written = shell.terminal.output.bytes.count
        let start = ContinuousClock.now

        try shell.terminal.press(pauses ? "\u{1A}" : "\u{3}")
        try await shell.terminal.wait(answering: false) { _ in shell.prompts > prompts }

        // Far more than the limit, for a machine busy with other tests.
        #expect(start.duration(to: .now) < .seconds(5))
        #expect(shell.terminal.output.text(from: written).contains("\u{1B}[c"))
        if pauses {
          try await shell.foreground(showing: "text: abcx")
          try await shell.interrupt()
        }
      }
    }

    /// The pause drops what was not read, the end of the paste with it.
    @Test
    func `a paste a pause cut off does not leave the program deaf`() async throws {
      try await playShell { shell in
        try await shell.launch()

        try await shell.pause(pressing: "\u{1A}\u{1B}[200~abc")
        try await shell.foreground(showing: "text: abc")
        try shell.terminal.press("y")

        try await shell.terminal.wait { $0.shows("abcy") }
        try await shell.interrupt()
      }
    }

    @Test
    func `a program no shell watches goes on`() async throws {
      let terminal = try PlayedTerminal()
      defer { terminal.pty.closeAll() }
      let path = terminal.pty.path

      async let played: Void = terminal.play {
        let entries = terminal.output.alternateScreens
        try terminal.press("\u{1A}x")
        try await terminal.wait { $0.shows("text: abcx") }
        expectNoDifference(terminal.output.alternateScreens, entries)
        try terminal.press("\u{3}")
      }
      await #expect(processExitsWith: .signal(SIGINT)) { [path = path as String] in
        try PTYFixture.adopt(path: path)
        // The second command keeps `sh` from becoming the program.
        try PTYFixture.execute(
          "/bin/sh", ["-c", "\"$PROGRAM\" launch keys; exit 0"],
          environment: programEnvironment())
      }
      try await played

      try terminal.expectRestored()
    }

    @Test
    func `a traced run with a pause in it replays`() async throws {
      let scratch = try ScratchDirectory()
      let trace = scratch.appending("run.jsonl")
      try await playShell { shell in
        try await shell.launch("TESSERA_TRACE=\(trace) \"$PROGRAM\" launch keys")
        try await shell.pause()
        try await shell.foreground(showing: "text: abc")
        try shell.terminal.press("x")
        try await shell.terminal.wait { $0.shows("text: abcx") }
        try await shell.interrupt()

        let reply = try await shell.run(
          "\"$PROGRAM\" replay \(trace) --app keys; echo status $?")

        #expect(reply.contains("status 0\r\n"))
      }
    }

    /// Runs `script` over an interactive bash, which it leaves at a prompt with no job.
    private func playShell(_ script: @TerminalPlayer (Shell) async throws -> Void)
      async throws
    {
      let shell = Shell(terminal: try PlayedTerminal())
      defer { shell.terminal.pty.closeAll() }
      let path = shell.terminal.pty.path

      async let played: Void = shell.terminal.play(from: Shell.isAtPrompt) {
        try await script(shell)
        try shell.terminal.press("exit 0\r")
      }
      await #expect(processExitsWith: .exitCode(0)) { [path = path as String] in
        try PTYFixture.adopt(path: path)
        try PTYFixture.execute(
          bash, ["--norc", "--noprofile", "--noediting", "-i"],
          environment: programEnvironment(adding: [
            "BASH_SILENCE_DEPRECATION_WARNING": "1", "HISTFILE": "/dev/null",
            "LC_ALL": "C", "PS1": Shell.prompt,
          ]))
      }
      try await played

      try shell.terminal.expectRestored()
    }
  }

  private let bash = "/bin/bash"

  /// What finds the program, and tells it the colours of the played terminal, whatever ran
  /// the tests.
  private func programEnvironment(adding more: [String: String] = [:]) throws
    -> [String: String]
  {
    var environment = more
    environment["COLORTERM"] = "truecolor"
    environment["PROGRAM"] = try TestProducts.path(of: "TerminalTestProgram")
    environment["TERM"] = "xterm-256color"
    return environment
  }

  /// A bash at the other end of a played terminal.
  @TerminalPlayer
  private struct Shell {
    nonisolated static let prompt = "shell> "

    let terminal: PlayedTerminal

    /// How many prompts the shell has written.
    var prompts: Int {
      terminal.output.text.matches(of: #/shell> /#).count
    }

    /// Whether the shell has written its first prompt.
    nonisolated static func isAtPrompt(_ output: PlayedTerminal.Output) -> Bool {
      output.text.contains(prompt)
    }

    /// Types `line`, waits for the next prompt, and returns what came of it, its own echo
    /// first.
    @discardableResult
    func run(_ line: String) async throws -> String {
      try await reply(to: line + "\r")
    }

    /// Checks that the shell gets what is typed, whole and with nothing before it.
    func expectReadsKeys() async throws {
      let reply = try await run("echo typed")
      expectNoDifference(reply, "echo typed\r\ntyped\r\n\(Self.prompt)")
    }

    /// Runs the program and waits for its first frame.
    func launch(_ line: String = "\"$PROGRAM\" launch keys") async throws {
      try terminal.press(line + "\r")
      try await terminal.wait { $0.shows("text: abc") }
    }

    /// Presses `keys`, Ctrl-Z as the legacy encoding sends it unless told otherwise, and
    /// waits for the shell to say the program has stopped.
    func pause(pressing keys: String = "\u{1A}") async throws {
      let reply = try await reply(to: keys)
      #expect(reply.contains("Stopped"))
    }

    /// Brings the program back, and waits until it has asked for the terminal's colours
    /// again and been answered.
    func foreground(showing words: String) async throws {
      let start = terminal.output.bytes.count
      try terminal.press("fg\r")
      try await terminal.wait {
        $0.shows(words) && $0.text(from: start).contains("\u{1B}[c")
      }
    }

    /// Ends the program with Ctrl-C.
    func interrupt() async throws {
      _ = try await reply(to: "\u{3}")
    }

    private func reply(to keys: String) async throws -> String {
      let start = terminal.output.bytes.count
      let prompts = prompts
      try terminal.press(keys)
      try await terminal.wait { _ in self.prompts > prompts }
      return terminal.output.text(from: start)
    }
  }
#endif
