@_spi(Kinds) import Tessera
@_spi(Kinds) import TesseraWidgets

extension TextPage {
  /// A build of ``WaterProgram`` and its tests that prints for ten seconds, above the run
  /// before it, whose first two lines show until it is opened.
  ///
  /// The output follows its newest line until the reader scrolls up, and `r` runs the build
  /// again once it has ended.
  package final class DrivenAnsi: @MainActor Application {
    /// How often the build has been run again.
    private var reruns = 0
    package private(set) var isFinished = false

    package var body: some View {
      // The inner view reads the time since the outer one appeared, which the run's
      // number makes anew.
      TimelineView(.none) { run in
        let start = run.appeared
        // Beats are counted from the program's first frame, not from the start: one more
        // beat than the build takes, so that one comes at or after its end.
        let end = start + BuildLog.duration + BuildLog.beat
        TimelineView(.every(BuildLog.beat, until: end)) { context in
          self.page(printed: BuildLog.printed(after: context.now - start))
        }
      }
      .id(reruns)
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func page(printed: Int) -> some View {
      let isEnded = printed == BuildLog.lines.count
      let isFirst = reruns == 0
      return DemoFrame(
        "Build", goal: "its output as it comes, in its own colours",
        quit: finish
      ) {
        VStack(alignment: .leading, spacing: 0) {
          FillingCard("This run · \(isEnded ? "failed" : "running")") {
            ANSIText(BuildLog.lines.prefix(printed).joined(separator: "\n"))
              .follow()
              .tabStopName("this run")
          }
          Card("Last run · \(isFirst ? "passed" : "failed")") {
            ScrollView {
              ANSIText(
                (isFirst ? BuildLog.passed : BuildLog.lines).joined(separator: "\n")
              )
              .preview(lines: 2)
              .tabStopName("last run")
            }
          }
          .inset()
        }
        .keyBinding("r", label: "rerun", priority: 2, isEnabled: isEnded) {
          self.runAgain()
        }
      }
    }

    private func finish() {
      isFinished = true
    }

    private func runAgain() {
      reruns += 1
    }
  }
}

/// What the build of ``WaterProgram`` prints, with the escape sequences of its colours.
private enum BuildLog {
  /// How often the page looks for new lines.
  static let beat = Duration.milliseconds(100)
  /// The time from one line to the next.
  private static let pace = Duration.milliseconds(400)

  /// The time from the first line to the last.
  static let duration = pace * (lines.count - 1)

  /// This run: the test of `undo()` with no glass to take back fails, since nothing but
  /// the key's being off keeps the count at zero.
  static let lines: [String] =
    [
      compiled("TesseraCore", "1.2"),
      compiled("TesseraLayout", "0.6"),
      compiled("TesseraRuntime", "0.9"),
      compiled("TesseraTerminal", "0.7"),
      compiled("TesseraWidgets", "1.6"),
      compiled("Tessera", "0.2"),
      compiled("TesseraHarness", "0.9"),
      compiled("Water.swift", "0.8"),
      linked,
      "\u{1B}[1;36mTesting\u{1B}[0m Water",
      pass("starts with no glass"),
      pass("starts unfinished"),
      pass("the goal is 8 glasses"),
      pass("+ drinks a glass"),
      pass("+ is off at the goal"),
      pass("- takes a glass back"),
      pass("- is off with no glass"),
      "\u{1B}[31m✗ undo() stops at zero\u{1B}[0m",
      "  WaterTests.swift:12",
      "  expected \u{1B}[32m0\u{1B}[0m, found \u{1B}[31m-1\u{1B}[0m",
      pass("q quits"),
      pass("drinks add up"),
      pass("the screen counts glasses"),
      pass("a square for each glass"),
      "\u{1B}[1;31mBuild finished: 1 of 12 tests failed\u{1B}[0m",
    ]

  /// The run before, when the failing test was not yet written.
  static let passed: [String] = [
    compiled("Water.swift", "0.8"),
    linked,
    pass("starts with no glass"),
    pass("+ drinks a glass"),
    pass("- takes a glass back"),
    pass("the goal is 8 glasses"),
    pass("7 other tests"),
    "\u{1B}[1;32mBuild finished: all 11 tests passed\u{1B}[0m",
  ]

  private static let linked = "\u{1B}[32m✓\u{1B}[0m Linked Water \u{1B}[2m0.3 s\u{1B}[0m"

  /// The number of lines of this run printed `elapsed` after its start.
  static func printed(after elapsed: Duration) -> Int {
    min(Int(elapsed / pace) + 1, lines.count)
  }

  private static func compiled(_ name: String, _ seconds: String) -> String {
    "\u{1B}[32m✓\u{1B}[0m Compiled \(name) \u{1B}[2m\(seconds) s\u{1B}[0m"
  }

  private static func pass(_ test: String) -> String {
    "\u{1B}[32m✓\u{1B}[0m \(test)"
  }
}
