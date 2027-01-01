import Tessera
@_spi(Kinds) import TesseraCore
@_spi(Kinds) import TesseraWidgets

// The states of `stacktrace` that its design page draws: `draw.py`, which draws the harbours
// of a map and stops at the harbour that has no lamp. The demo is a crash of `Water`.

extension WorkPage {
  /// A crash to follow back to its line: the trace of `Water`, and under it the file of a
  /// frame, opened at the line the frame names. Where the window has room for both, the
  /// file of the chosen frame is always there; where it has not, Enter opens it.
  @MainActor
  package final class DrivenStacktrace: @MainActor Application {
    /// The card that has the keys.
    private enum Stop {
      case trace
      case file
    }

    /// The width under which the trace gives its place to an open file.
    private static let columnsForBoth = 60
    /// The height under which the file takes rows only when it is opened.
    private static let rowsForBoth = 20

    private var size = TerminalSize(columns: 80, rows: 24)
    /// The frame under the cursor, as the trace last reported it.
    private var selected = 0
    /// Whether the file is open, in a window that has no room to show it unasked.
    private var isOpen = false
    private var focus: Stop? = .trace
    /// The number of the first line of the file in view.
    private var top = DrivenStacktrace.top(of: 0)
    package private(set) var isFinished = false

    private var isNarrow: Bool { size.columns < Self.columnsForBoth }
    private var hasRoomForBoth: Bool { !isNarrow && size.rows >= Self.rowsForBoth }
    private var showsFile: Bool { hasRoomForBoth || isOpen }
    /// Whether the chosen frame is a call of Water, whose file can be read.
    private var isOwnFrame: Bool { CrashedWater.frames[selected].app != false }

    package var body: some View {
      DemoFrame(
        "Crash", goal: "a trace to follow back to its line", quit: finish
      ) {
        VStack(alignment: .leading, spacing: 0) {
          trace
          if showsFile {
            file(of: CrashedWater.frames[selected])
          }
        }
        .syntaxHighlighter(DrawHighlighter())
        // With room for both, `esc` goes back to the trace; without, it closes the file.
        .keyBinding(
          "esc", label: hasRoomForBoth ? "back" : "close", priority: 560,
          isEnabled: hasRoomForBoth ? focus == .file : isOpen
        ) {
          self.back()
        }
      }
    }

    /// The trace with the source under its calls, or, while the file shows, without it, so
    /// that code stands in one place. Where an open file has taken the trace's place, one
    /// row of it names the frame, which the arrows still move and `c` still copies.
    private var trace: some View {
      let isFolded = isOpen && isNarrow
      var wording = Wording()
      // Enter opens a file that is not there and goes into one of Water's that is. A call of
      // the library has nothing to go into, so Enter gets no word there. The folded trace
      // has room for fewer words beside the keys.
      wording.legend.open =
        if showsFile, !isOwnFrame {
          ""
        } else if hasRoomForBoth {
          "read file"
        } else if showsFile {
          "read"
        } else {
          "open file"
        }
      return Stacktrace(
        CrashedWater.error,
        frames: showsFile ? CrashedWater.framesWithoutSource : CrashedWater.frames,
        selection: Binding(
          get: { self.selected },
          set: { number in
            if let number {
              self.select(number)
            }
          })
      )
      .onActivate { _ in self.enter() }
      .wording(wording)
      .tabStopName("trace")
      .prefersDefaultFocus()
      .frame(height: isFolded ? 3 : nil)
      .focused(Binding(get: { self.focus }, set: { self.focus = $0 }), equals: .trace)
    }

    package init() {}

    /// The number of the first line in view for the frame numbered `frame`: two above its
    /// own, which say what it is part of.
    private static func top(of frame: Int) -> Int {
      max(1, (CrashedWater.frames[frame].line ?? 1) - 2)
    }

    package func apply(_ event: InputEvent) {
      guard case .resize(let size) = event else {
        return
      }
      let hadRoomForBoth = hasRoomForBoth
      self.size = size
      // A window that loses the room keeps the file only where the keys are in it.
      if hadRoomForBoth, !hasRoomForBoth {
        isOpen = focus == .file
      }
    }

    private func finish() {
      isFinished = true
    }

    private func select(_ number: Int) {
      selected = number
      top = Self.top(of: number)
    }

    /// Goes into the file that is there, or opens it.
    private func enter() {
      if showsFile {
        if isOwnFrame {
          focus = .file
        }
      } else {
        isOpen = true
        top = Self.top(of: selected)
      }
    }

    private func back() {
      if hasRoomForBoth {
        focus = .trace
      } else {
        isOpen = false
      }
    }

    private func file(of frame: StackFrame) -> some View {
      let name = frame.file ?? ""
      return FillingCard(name) {
        if frame.app == false {
          Text("\(name) is part of Tessera, not of Water.")
        } else {
          Code(CrashedWater.source)
            .language("swift")
            .lineNumbers()
            .marks(frame.line.map { [CodeMark(line: $0, tone: .error)] } ?? [])
            .longLines(.wrap)
            .scrollPosition(line: Binding(get: { self.top }, set: { self.top = $0 }))
            .tabStopName("file")
            // Another frame starts at its own line.
            .id(frame.line)
            .focused(
              Binding(get: { self.focus }, set: { self.focus = $0 }), equals: .file)
        }
      }
    }
  }

  /// The states the page of `stacktrace` draws, by name.
  static var stacktraceStates: [KindState] {
    [
      KindState("stacktrace", "traceback") { traceback() },
      KindState("stacktrace", "traceback-bare") {
        traceback(DrawTrace.frames.map(DrawTrace.withoutCode))
        Input()
      },
      KindState("stacktrace", "traceback-deep") {
        Stacktrace(
          StackError(
            type: "RecursionError", message: "maximum recursion depth exceeded"),
          frames: DrawTrace.deep
        )
        .language("py")
        .stacktraceStyle(.split)
        .syntaxHighlighter(DrawHighlighter())
      },
      KindState("stacktrace", "traceback-long") {
        Stacktrace(
          StackError(
            type: "json.decoder.JSONDecodeError",
            message:
              "Expecting ',' delimiter: line 14 column 5 (char 212) in harbours.json"
          ),
          frames: [
            StackFrame(function: "<module>", file: "draw.py", line: 9).library(false)
          ]
        )
      },
      KindState("stacktrace", "traceback-mono") { traceback().stacktraceStyle(.mono) },
      KindState("stacktrace", "traceback-split") { traceback().stacktraceStyle(.split) },
    ]
  }

  private static func traceback(_ frames: [StackFrame] = DrawTrace.frames) -> some View {
    Stacktrace(DrawTrace.error, frames: frames)
      .language("py")
      .syntaxHighlighter(DrawHighlighter())
  }
}

/// The crash the demo shows: an earlier ``WaterProgram``, which offered undo with no glass
/// drunk, was asked to take back one too many.
private enum CrashedWater {
  static let error = StackError(
    type: "Fatal error", message: "No glass to take back")

  /// The two calls of the program, the deepest first, over the library's that led there.
  static let frames: [StackFrame] = [
    call("Water.undo()", line: 39),
    call("Water.body", line: 29),
    library("press()", file: "KeyBinding.swift", line: 146),
    library("send()", file: "ViewGraph.swift", line: 1_830),
    library("route()", file: "ViewGraph.swift", line: 3_791),
    library("dispatch()", file: "ViewGraph.swift", line: 1_102),
    library("step()", file: "LiveHost.swift", line: 212),
    library("main()", file: "HarnessCLI.swift", line: 57),
  ]

  static let framesWithoutSource = frames.map { frame in
    var frame = frame
    frame.source = nil
    return frame
  }

  static let source = #"""
    import Tessera
    import TesseraHarness

    /// Counts the glasses of water drunk today.
    @MainActor
    final class Water: @MainActor Application {
      static let goal = 8

      private(set) var glasses = 0
      /// Set by the quit key.
      private(set) var isFinished = false

      /// A square for each glass, filled once it is drunk.
      private var squares: String {
        String(repeating: "■ ", count: glasses)
          + String(repeating: "□ ", count: Self.goal - glasses)
      }

      var body: some View {
        // The legend lists the keys that work now.
        VStack(alignment: .leading, spacing: 1) {
          Text("Water today")
          Text(squares)
          Text("\(glasses) of \(Self.goal) glasses")
          KeyLegend()
        }
        .padding(1)
        .keyBinding("+", label: "drink") { self.drink() }
        .keyBinding("-", label: "undo") { self.undo() }
        .keyBinding("q", label: "quit") { self.isFinished = true }
      }

      func apply(_ event: InputEvent) {}

      /// Adds a glass.
      func drink() { glasses += 1 }

      func undo() {
        precondition(glasses > 0, "No glass to take back")
        glasses -= 1
      }
    }

    // Run it with `swift run Water launch water`.
    @main
    enum Program {
      @MainActor static func main() async {
        var registry = ApplicationRegistry()
        registry.register("water", viewports: [.mobile]) { Water() }
        await HarnessCLI.main(registry: registry)
      }
    }
    """#

  /// A call of the program, with the line of the call and the lines about it.
  private static func call(_ name: String, line: Int) -> StackFrame {
    let first = line - 1
    let lines = source.split(separator: "\n", omittingEmptySubsequences: false)
    return StackFrame(function: name, file: "Water.swift", line: line).library(false)
      .source(
        StackSource(
          lines[(first - 1)..<(first + 2)].map(String.init), firstLine: first,
          failedLine: line))
  }

  private static func library(_ name: String, file: String, line: Int) -> StackFrame {
    StackFrame(function: name, file: file, line: line).library()
  }
}

/// Why `draw.py` stopped, and the calls that led there.
private enum DrawTrace {
  static let error = StackError(
    type: "TypeError", message: "'NoneType' object is not subscriptable")

  /// Two calls of the reader's own over two of Python's, the deepest first.
  static let frames: [StackFrame] = [
    StackFrame(function: "main", file: "draw.py", line: 23, column: 18)
      .library(false)
      .source(
        StackSource(
          [
            "def main():",
            "    for harbour in harbours:",
            "        colour = harbour[\"lamp\"][\"colour\"]",
            "        draw(harbour, colour)",
          ], firstLine: 21, failedLine: 23)
      ),
    StackFrame(function: "<module>", file: "draw.py", line: 31, column: 1)
      .library(false)
      .source(
        StackSource(
          ["if __name__ == \"__main__\":", "    main()"], firstLine: 30, failedLine: 31)
      ),
    library("_run_code", line: 88, col: 5, source: "    exec(code, run_globals)"),
    library(
      "_run_module_as_main",
      line: 198,
      col: 12,
      source: "    return _run_code(code, main_globals, None)"
    ),
  ]

  /// Thirty calls of a ring of lamps that never closes, more than a short view holds.
  static let deep: [StackFrame] = (0..<30).map { number in
    StackFrame(function: "ring_\(number)", file: "lamps.py", line: 7).library(false)
      .source(StackSource(["ring_\(number + 1)(harbour)"], firstLine: 7, failedLine: 7))
  }

  static func withoutCode(_ frame: StackFrame) -> StackFrame {
    var frame = frame
    frame.source = nil
    return frame
  }

  private static func library(_ name: String, line: Int, col: Int, source: String)
    -> StackFrame
  {
    StackFrame(
      function: name, file: "/usr/lib/python3.12/runpy.py", line: line, column: col
    )
    .library()
    .source(StackSource([source], firstLine: line, failedLine: line))
  }
}
