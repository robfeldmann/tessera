#if os(macOS)
  import CustomDump
  import Darwin
  import TesseraCore
  import TesseraLayout
  import TesseraRuntime
  import TesseraTerminalCore
  import TesseraTerminalInput
  import TesseraTerminalSnapshotSupport
  import TesseraTerminalTestSupport
  import Testing

  @testable import TesseraHarness
  @_spi(Kinds) import TesseraWidgets

  /// What a program `launch` runs does in a terminal of its own: how it starts, and the keys
  /// that end it.
  ///
  /// Each test runs `launch` in a child process whose controlling terminal is a
  /// pseudo-terminal, and plays the terminal from here: it answers what the program asks,
  /// sends bytes, reads the screen, and looks at the device after the child is gone.
  @TerminalPlayer
  @Suite(.serialized, .timeLimit(.minutes(2)))
  struct LiveHostTerminalTests {
    /// Ctrl-A, then Shift-Right twice: the first two letters selected.
    private static let selectTwo = "\u{1}\u{1B}[1;2C\u{1B}[1;2C"

    @Test
    func `a terminal that reports its colours has the first frame drawn in them`()
      async throws
    {
      let terminal = try PlayedTerminal()
      defer { terminal.pty.closeAll() }
      let path = terminal.pty.path

      async let played: Void = terminal.play(typingWhileAsked: "x") {
        try await terminal.wait { $0.shows("text: abcx") }
        try terminal.press("\u{3}")
      }
      await #expect(processExitsWith: .signal(SIGINT)) { [path = path as String] in
        try await launchKeys(at: path)
      }
      try await played

      try terminal.expectRestored()
      // The selection fill is a tint derived from the reported colours, never reverse video.
      #expect(terminal.output.text.contains(/\u{1B}\[48;2;[0-9;]+mchosen/))
      #expect(!terminal.output.text.contains("\u{1B}[7mchosen"))
    }

    @Test
    func `a terminal that answers nothing starts the program and keeps typed keys`()
      async throws
    {
      let terminal = try PlayedTerminal(answersProbes: false)
      defer { terminal.pty.closeAll() }
      let path = terminal.pty.path

      async let played: Void = terminal.play(typingWhileAsked: "x") {
        try await terminal.wait { $0.shows("text: abcx") }
        try terminal.press("\u{3}")
      }
      await #expect(processExitsWith: .signal(SIGINT)) { [path = path as String] in
        try await launchKeys(at: path)
      }
      try await played

      try terminal.expectRestored()
      #expect(terminal.output.text.contains("\u{1B}[7mchosen"))
    }

    @Test
    func `control c copies a selection and ends the program with nothing selected`()
      async throws
    {
      let terminal = try PlayedTerminal()
      defer { terminal.pty.closeAll() }
      let path = terminal.pty.path

      async let played: Void = terminal.play {
        try terminal.press(Self.selectTwo)
        try terminal.press("\u{3}")
        try await terminal.wait { $0.copies == ["YWI="] }
        // Typing replaces what is still selected, so nothing is.
        try terminal.press("x")
        try await terminal.wait { $0.shows("text: xc") }
        try terminal.press("\u{3}")
      }
      await #expect(processExitsWith: .signal(SIGINT)) { [path = path as String] in
        try await launchKeys(at: path)
      }
      try await played

      try terminal.expectRestored()
      expectNoDifference(terminal.output.copies, ["YWI="])
    }

    @Test
    func `control c ends the program from a dialog`() async throws {
      let terminal = try PlayedTerminal()
      defer { terminal.pty.closeAll() }
      let path = terminal.pty.path

      async let played: Void = terminal.play {
        try terminal.press("\u{F}")
        try await terminal.wait { $0.shows("Rename") }
        try terminal.press("\u{3}")
      }
      await #expect(processExitsWith: .signal(SIGINT)) { [path = path as String] in
        try await launchKeys(at: path)
      }
      try await played

      try terminal.expectRestored()
    }

    @Test
    func `control z reaches the program and control backslash ends it`() async throws {
      let terminal = try PlayedTerminal()
      defer { terminal.pty.closeAll() }
      let path = terminal.pty.path

      async let played: Void = terminal.play {
        try terminal.press("\u{1A}")
        try await terminal.wait { $0.shows("keys: z") }
        try terminal.press("x")
        try await terminal.wait { $0.shows("text: abcx") }
        try terminal.press("\u{1C}")
      }
      await #expect(processExitsWith: .signal(SIGQUIT)) { [path = path as String] in
        try await launchKeys(at: path)
      }
      try await played

      try terminal.expectRestored()
    }

    @Test
    func `each control c of one read is judged alone`() async throws {
      let terminal = try PlayedTerminal()
      defer { terminal.pty.closeAll() }
      let path = terminal.pty.path

      async let played: Void = terminal.play {
        // The first two copy, the third finds nothing selected, and no key follows it.
        try terminal.press(Self.selectTwo + "\u{3}\u{3}x\u{3}y")
      }
      await #expect(processExitsWith: .signal(SIGINT)) { [path = path as String] in
        try await launchKeys(at: path)
      }
      try await played

      try terminal.expectRestored()
      #expect(!terminal.output.copies.isEmpty)
      #expect(!terminal.output.text.contains("xyc"))
    }

    @Test
    func `a program that finishes on control c ends as finished`() async throws {
      let terminal = try PlayedTerminal()
      defer { terminal.pty.closeAll() }
      let path = terminal.pty.path

      async let played: Void = terminal.play {
        try terminal.press("\u{3}")
      }
      await #expect(processExitsWith: .exitCode(0)) { [path = path as String] in
        try await launchKeys(at: path, name: "finishing")
      }
      try await played

      try terminal.expectRestored()
    }

    @Test
    func `a session launch records on a terminal that answers replays`() async throws {
      let terminal = try PlayedTerminal()
      defer { terminal.pty.closeAll() }
      let scratch = try ScratchDirectory()
      let trace = scratch.appending("keys.trace.jsonl")
      let paths = [terminal.pty.path, trace]

      async let played: Void = terminal.play {
        try terminal.press("x")
        try await terminal.wait { $0.shows("text: abcx") }
        try terminal.press("\u{3}")
      }
      await #expect(processExitsWith: .signal(SIGINT)) { [paths = paths as [String]] in
        try await launchKeys(at: paths[0], trace: paths[1])
      }
      try await played

      let replay = await replayKeys(trace)
      #expect(replay.exitCode == 0, "\(replay.stdout)\(replay.stderr)")
    }

    @Test(arguments: [SIGINT, SIGTERM])
    func `a signal from outside restores the terminal`(signal: CInt) async throws {
      let terminal = try PlayedTerminal()
      defer { terminal.pty.closeAll() }
      let path = terminal.pty.path

      async let played: Void = terminal.play {
        // The child leads the only group in the terminal.
        let child = terminal.pty.foregroundProcessGroup
        try #require(child > 1 && child != getpgrp())
        kill(child, signal)
      }
      await #expect(processExitsWith: .signal(signal)) { [path = path as String] in
        try await launchKeys(at: path)
      }
      try await played

      try terminal.expectRestored()
    }
  }

  @MainActor
  private func keysRegistry() -> ApplicationRegistry {
    var registry = ApplicationRegistry()
    registry.register("keys", viewports: [.desktop]) { KeysApp() }
    registry.register("finishing", viewports: [.desktop]) {
      KeysApp(finishesOnInterrupt: true)
    }
    return registry
  }

  @MainActor
  private func replayKeys(_ trace: String) async -> CommandOutput {
    await HarnessCLI.run(
      arguments: ["replay", trace, "--app", "keys"], registry: keysRegistry(),
      inputIsTerminal: false, outputIsTerminal: false, configuration: .default)
  }

  /// Runs `launch NAME` as the executable does, on the terminal at `path`, recording to
  /// `trace` when one is given.
  @MainActor
  private func launchKeys(at path: String, name: String = "keys", trace: String? = nil)
    async throws
  {
    try PTYFixture.adopt(path: path)
    // The child's colour depth is the played terminal's, whatever ran the tests.
    setenv("COLORTERM", "truecolor", 1)
    setenv("TERM", "xterm-256color", 1)
    unsetenv("NO_COLOR")
    let output = await HarnessCLI.run(
      arguments: ["launch", name], registry: keysRegistry(),
      inputIsTerminal: true, outputIsTerminal: true,
      configuration: HarnessCLI.launchConfiguration,
      environment: trace.map { ["TESSERA_TRACE": $0] } ?? [:])
    HarnessCLI.finish(output)
  }

  /// A field that holds `abc`, the Ctrl keys that reached the program, and a dialog Ctrl-O
  /// opens.
  @MainActor
  private final class KeysApp: @MainActor Application {
    private(set) var isFinished = false
    private let finishesOnInterrupt: Bool
    private var isOpen = false
    private var keys = ""
    private var text = "abc"

    var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        TesseraCore.Text("keys: \(keys)")
        TesseraCore.Text("text: \(text)")
        Input(Binding(get: { self.text }, set: { self.text = $0 }))
        EnvironmentReader { environment in
          TesseraCore.Text("chosen", style: environment.styleRoles[.selectionFill])
        }
      }
      .overlay {
        if isOpen {
          Overlay("Rename") {
            TesseraCore.Text("Rename it?")
          } end: {
          } foot: {
          }
          .modal()
          .onClose { self.isOpen = false }
        }
      }
    }

    init(finishesOnInterrupt: Bool = false) {
      self.finishesOnInterrupt = finishesOnInterrupt
    }

    func apply(_ event: InputEvent) {
      guard case .key(let key) = event, key.modifiers == .control,
        case .character(let letter) = key.code
      else {
        return
      }
      keys.append(letter)
      switch letter {
      case "c": isFinished = finishesOnInterrupt
      case "o": isOpen = true
      default: break
      }
    }
  }
#endif
