#if os(macOS) || os(Linux)
  import Foundation
  import ReplayBench
  import Tessera

  /// A program run in a pseudo-terminal, with the surfaces it sends drawn as kind views.
  ///
  /// The app is the terminal of the program ``environmentVariable`` names: it answers the
  /// program's queries, draws the surface the program shows, and sends the program the keys,
  /// pastes, clicks and sizes it is sent. The bottom row is the host's own, with a button that
  /// ends the program. The app ends with its program. The wheel scrolls the main region,
  /// which follows its end otherwise.
  ///
  /// Keys and pastes reach the program as a terminal sends them, Ctrl-C and Ctrl-Z too, and
  /// clicks as events of the protocol. Ctrl-\ ends the host, as it ends every app, which hangs
  /// the program up. A program that ignores the hang-up outlives the host, as it outlives any
  /// terminal.
  ///
  /// The host's own exit status is that of a program that failed, or 128 and the signal that
  /// ended it, or 126 when the program could not be started. It is 0 once Stop was pressed.
  @MainActor
  public final class ProgramApp: @MainActor Application {
    /// The environment variable that names the command to run.
    public static let environmentVariable = "TESSERA_PROGRAM"

    /// How often the program's output is read: 30 times a second. Nothing outside the app can
    /// wake it, so it looks by itself.
    private static let beat = Duration.milliseconds(33)
    /// What the times the session is told are counted from.
    private static let start = ContinuousClock.now
    /// How many rows a turn of the wheel scrolls.
    private static let wheelRows = 3
    /// The variables that say which terminal a program is in, none of which is true of a
    /// program in the host, and the host's own.
    private static let ownVariables: Set<String> = [
      "STY", "TERMINFO", "TERM_PROGRAM", "TERM_PROGRAM_VERSION", "TERM_SESSION_ID",
      "TESSERA_PROGRAM", "TESSERA_TRACE", "TMUX", "TMUX_PANE", "ZELLIJ",
    ]

    public private(set) var isFinished = false

    private let command: String
    private let scroll = ScrollMemo()
    private var session: ProgramSession
    private var child: ChildProcess?
    private var content = ProgramPage.Content()

    public var body: some View {
      TimelineView(isFinished ? .none : .every(Self.beat)) { _ in
        self.beat()
      }
      // These two would end and pause the host.
      .keyBinding("ctrl", "c", label: "interrupt") { self.forward("c") }
      .keyBinding("ctrl", "z", label: "suspend") { self.forward("z") }
    }

    private var page: ProgramPage {
      let surface = session.shown
      return ProgramPage(
        content: content, command: command, surface: surface,
        log: surface == nil ? session.log(last: content.size.rows - 1) : [],
        scroll: scroll
      ) { [weak self] in self?.stop() }
    }

    private var status: String {
      if session.drawsCells {
        return "draws cells, not shown"
      }
      return session.shown.map { $0.title ?? $0.id } ?? "plain output"
    }

    /// An app that runs `command`, once it is told the size of its terminal.
    public init(command: String) {
      self.command = command
      session = ProgramSession(columns: 80, kindNames: WireDecoder.kindNames)
    }

    /// The command `environment` names; `nil` when it is unset or empty.
    public static func command(in environment: [String: String]) -> String? {
      environment[environmentVariable].flatMap { $0.isEmpty ? nil : $0 }
    }

    /// The environment of the program: the host's without what is not true in the host's
    /// terminal.
    static func childEnvironment(from environment: [String: String]) -> [String: String] {
      var child = environment.filter { !ownVariables.contains($0.key) }
      child["TERM"] = "xterm-256color"
      child["COLORTERM"] = "truecolor"
      return child
    }

    public func apply(_ event: InputEvent) {
      switch event {
      case .resize(let size):
        resize(to: size)
      case .key(let key):
        // Ctrl-C and Ctrl-Z come by their bindings.
        let isBound =
          key.modifiers == .control
          && [.character("c"), .character("z")].contains(key.code)
        if !isBound { child?.send(session.press(key)) }
      case .paste(let text):
        child?.send(session.paste(text))
      case .mouse(let mouse) where mouse.position.row < content.size.rows - 1:
        handle(mouse)
      default:
        break
      }
    }

    private func forward(_ letter: Character) {
      child?.send(session.press(Key(code: .character(letter), modifiers: .control)))
    }

    private func handle(_ mouse: MouseEvent) {
      switch mouse.kind {
      case .press(.left):
        let page = page
        guard session.shown != nil,
          let node = NodeHit.node(at: mouse.position, in: page, size: content.size)
        else {
          return
        }
        child?.send(session.click(node, modifiers: mouse.modifiers))
      case .scroll(.up):
        content.top = max(min(content.top ?? .max, scroll.overflow) - Self.wheelRows, 0)
      case .scroll(.down):
        let top = (content.top ?? scroll.overflow) + Self.wheelRows
        content.top = top >= scroll.overflow ? nil : top
      default:
        break
      }
    }

    private func resize(to size: TerminalSize) {
      content.size = size
      let rows = max(size.rows - 1, 1)
      let answer = session.resize(columns: size.columns)
      if let child {
        child.resize(columns: size.columns, rows: rows)
        child.send(answer)
        return
      }
      do {
        child = try ChildProcess(
          command: command,
          environment: Self.childEnvironment(from: ProcessInfo.processInfo.environment),
          columns: size.columns, rows: rows)
      } catch {
        LastWords.shared.say("\(command): \(error)", status: 126)
        isFinished = true
      }
    }

    // MARK: The beat

    /// Takes what the program wrote since the last beat, answers it, and gives the page. The
    /// page of a beat that brought nothing equals the last, so nothing of it is evaluated.
    private func beat() -> EquatableView<ProgramPage> {
      if let child, !isFinished {
        let end = child.end()
        var answer = session.read(child.takeOutput())
        answer += session.expireChunks(at: Self.start.duration(to: .now))
        child.send(answer)
        if let end { finish(end) }
      }
      content.revision = session.revision
      content.status = status
      return EquatableView(page)
    }

    /// Hangs the program up, as closing its terminal does, and kills it when asked again.
    private func stop() {
      child?.signal(content.isStopping ? SIGKILL : SIGHUP)
      content.isStopping = true
    }

    private func finish(_ end: ChildProcess.End) {
      isFinished = true
      // However the program ends then, it is the end the user asked for.
      guard !content.isStopping else {
        return
      }
      let how: String
      let hostStatus: Int32
      switch end {
      case .exited(0), .unknown: return
      case .exited(let status):
        how = "exited with status \(status)"
        hostStatus = status
      case .signalled(let signal):
        how = "ended by signal \(signal)"
        hostStatus = 128 + signal
      }
      let last = session.log(last: 10).filter { !$0.isEmpty }
      LastWords.shared.say(
        (last + ["\(command): \(how)"]).joined(separator: "\n"), status: hostStatus)
    }
  }

  /// Writes the last words, as the process ends.
  private func writeLastWords() {
    MainActor.assumeIsolated { LastWords.shared.writeAndExit() }
  }

  /// What the host has to say once its terminal is the shell's again, on standard error,
  /// and the status it ends with.
  ///
  /// The app draws until the process ends, and the process ends in the harness, so the words
  /// wait for its exit.
  @MainActor
  private final class LastWords {
    static let shared = LastWords()

    private var last: (words: String, status: Int32)?

    func say(_ words: String, status: Int32) {
      if last == nil {
        atexit { writeLastWords() }
      }
      last = (words, status)
    }

    func writeAndExit() {
      guard let last else {
        return
      }
      FileHandle.standardError.write(Data("\(last.words)\n".utf8))
      // The status given to `exit` is the harness's, and calling `exit` again is undefined.
      _exit(last.status)
    }
  }
#endif
