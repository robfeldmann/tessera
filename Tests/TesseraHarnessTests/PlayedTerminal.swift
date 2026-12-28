#if os(macOS) || os(Linux)
  import Dispatch
  import TesseraTerminalIO
  import TesseraTerminalSnapshotSupport
  import TesseraTerminalTestSupport
  import Testing

  @testable import TesseraHarness

  /// The actor the played terminal runs on, with a queue of its own: the program waits only
  /// so long for an answer, and other tests hold the main actor for longer than that.
  @globalActor
  actor TerminalPlayer {
    /// Runs the actor's jobs on one queue. Dispatch's own serial queue is an executor only
    /// on Apple platforms.
    private final class QueueExecutor: SerialExecutor {
      private let queue = DispatchQueue(label: "tessera.tests.terminal-player")

      func enqueue(_ job: consuming ExecutorJob) {
        let job = UnownedJob(job)
        queue.async {
          job.runSynchronously(on: self.asUnownedSerialExecutor())
        }
      }
    }

    static let shared = TerminalPlayer()

    private let executor = QueueExecutor()

    nonisolated var unownedExecutor: UnownedSerialExecutor {
      executor.asUnownedSerialExecutor()
    }
  }

  /// The terminal a child process runs in, played by the test.
  @TerminalPlayer
  final class PlayedTerminal {
    /// Everything the child has written, and the screen it makes.
    struct Output {
      private(set) var bytes: [UInt8] = []
      private let screen = VirtualTerminal.ghostty(cols: 80, rows: 24)

      /// What was written, which can end within a character.
      var text: String {
        // swiftlint:disable:next optional_data_string_conversion
        String(decoding: bytes, as: UTF8.self)
      }

      /// How many Kitty keyboard modes are on: each push of flags that no pop has ended.
      var keyboardModes: Int {
        text.matches(of: /\u{1B}\[>[0-9]+u/).count - text.matches(of: /\u{1B}\[<u/).count
      }

      /// How often a program has gone to the alternate screen.
      var alternateScreens: Int {
        text.matches(of: /\u{1B}\[\?1049h/).count
      }

      /// What each OSC 52 write put on the clipboard, in base64.
      var copies: [String] {
        text.matches(of: /\u{1B}\]52;c;([^\u{7}\u{1B}]*)/).map { String($0.1) }
      }

      /// The private modes that are on, by number, and the cursor's (25) when it is off.
      var changedModes: Set<Int> {
        var modes: Set<Int> = []
        for match in text.matches(of: /\u{1B}\[\?([0-9;]+)([hl])/) {
          for mode in match.1.split(separator: ";").compactMap({ Int($0) }) {
            if (match.2 == "h") != (mode == 25) {
              modes.insert(mode)
            } else {
              modes.remove(mode)
            }
          }
        }
        return modes
      }

      /// The rows of the screen.
      var rows: [String] {
        (0..<24).map { screen.text(row: $0) }
      }

      /// What was written after the first `count` bytes.
      func text(from count: Int) -> String {
        // swiftlint:disable:next optional_data_string_conversion
        String(decoding: bytes.dropFirst(count), as: UTF8.self)
      }

      func shows(_ words: String) -> Bool {
        (0..<24).contains { screen.text(row: $0).contains(words) }
      }

      mutating func append(_ more: [UInt8]) {
        bytes += more
        screen.feed(more)
      }
    }

    struct TimedOut: Error {
      var output: String
    }

    let pty: PTYFixture
    private(set) var output = Output()
    /// How many of the written bytes have had their queries answered.
    private var answered = 0
    private let answerer: TerminalAnswerer?
    private let drawsPictures: Bool
    private let before: PTYFixture.Attributes

    /// A terminal that reports a dark theme's colours, or with `answersProbes` `false` one
    /// that answers no query at all. With `drawsPictures` it also says it takes Kitty
    /// graphics.
    init(answersProbes: Bool = true, drawsPictures: Bool = false) throws {
      answerer = answersProbes ? TerminalAnswerer(theme: .dark) : nil
      self.drawsPictures = drawsPictures
      pty = try PTYFixture()
      try pty.setSize(columns: 80, rows: 24)
      before = try pty.attributes
    }

    /// Waits for `start`, the program's first frame unless told otherwise, does `script`,
    /// and reads on until the child is gone, since a process that ends waits for its
    /// terminal to take its last bytes.
    ///
    /// `early` is sent while the first queries wait for their answers. A child that outlives
    /// the script, or whose script fails, is killed. One that does not own the terminal yet
    /// finds it hung up and ends by itself.
    func play(
      typingWhileAsked early: String = "",
      from start: (Output) -> Bool = { $0.shows("text: abc") },
      _ script: @TerminalPlayer () async throws -> Void
    ) async throws {
      do {
        if !early.isEmpty {
          try await wait(answering: false) { $0.text.contains("\u{1B}[c") }
          try press(early)
        }
        try await wait(until: start)
        try await script()
        try await wait { _ in pty.foregroundProcessGroup <= 0 }
      } catch {
        pty.endProgram()
        throw error
      }
    }

    func press(_ keys: String) throws {
      try pty.send(Array(keys.utf8))
    }

    /// Reads what the child writes until `condition` holds, answering what it asks unless
    /// `answering` is `false`.
    func wait(answering: Bool = true, until condition: (Output) -> Bool) async throws {
      let deadline = ContinuousClock.now + .seconds(30)
      while true {
        output.append(try pty.readAvailable())
        if answering {
          try answerQueries()
        }
        if condition(output) {
          return
        }
        guard ContinuousClock.now < deadline else {
          throw TimedOut(
            output: output.rows.filter { !$0.allSatisfy(\.isWhitespace) }.joined(
              separator: " | "))
        }
        try await Task.sleep(for: .milliseconds(10))
      }
    }

    /// Answers each round of queries not yet answered. A session writes a round at once and
    /// closes it with DA1.
    private func answerQueries() throws {
      guard let answerer else {
        return
      }
      let close = Array("\u{1B}[c".utf8)
      // A terminal that has the Kitty keyboard protocol, with none of its flags on.
      let kitty = Array("\u{1B}[?u".utf8)
      while let end = output.bytes[answered...].firstRange(of: close)?.upperBound {
        let round = output.bytes[answered..<end]
        if round.firstRange(of: kitty) != nil {
          try pty.send(Array("\u{1B}[?0u".utf8))
        }
        // swiftlint:disable:next optional_data_string_conversion
        let asked = String(decoding: round, as: UTF8.self)
        if drawsPictures,
          let query = asked.firstMatch(of: /\u{1B}_G[^\u{1B}]*a=q[^\u{1B}]*/),
          let id = query.0.firstMatch(of: /i=([0-9]+)/)?.1
        {
          try pty.send(Array("\u{1B}_Gi=\(id);OK\u{1B}\\".utf8))
        }
        try pty.send(answerer.replies(to: round))
        answered = end
      }
    }

    /// Checks that the terminal is as the child, which is gone or stopped, found it.
    func expectRestored(sourceLocation: SourceLocation = #_sourceLocation) throws {
      output.append(try pty.readAvailable())
      #expect(output.changedModes.isEmpty, sourceLocation: sourceLocation)
      #expect(output.keyboardModes == 0, sourceLocation: sourceLocation)
      #expect(try pty.attributes == before, sourceLocation: sourceLocation)
    }
  }
#endif
