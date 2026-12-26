import Tessera
@_spi(Kinds) import TesseraWidgets

// The states of `stacktrace` that its design page draws: `draw.py`, which draws the harbours
// of a map and stops at the harbour that has no lamp.

extension WorkPage {
  /// A trace with the source of every call, a block that can be copied, a field, and under
  /// them what the trace asked for.
  @MainActor
  package final class DrivenStacktrace: Application {
    private var asked: [String] = []
    private var selected = 0

    package var body: some View {
      VStack(alignment: .leading, spacing: 0) {
        Stacktrace(
          error: DrawTrace.error,
          frames: DrawTrace.frames,
          selected: selected,
          language: "py"
        )
        .onSelect { frame in
          self.selected = frame
          self.asked.append("select \(frame)")
        }
        .onActivate { self.asked.append("activate \($0)") }
        Code("draw.py --harbours harbours.json --out lamps.png")
          .copyable()
        Input()
        Text("asked: \(asked.suffix(3).joined(separator: ", "))")
      }
      .syntaxHighlighter(DrawHighlighter())
    }

    package init() {}

    package func apply(_ event: InputEvent) {}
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
          error: StackError(
            type: "RecursionError", message: "maximum recursion depth exceeded"),
          frames: DrawTrace.deep, language: "py"
        )
        .stacktraceStyle(.split)
        .syntaxHighlighter(DrawHighlighter())
      },
      KindState("stacktrace", "traceback-long") {
        Stacktrace(
          error: StackError(
            type: "json.decoder.JSONDecodeError",
            message:
              "Expecting ',' delimiter: line 14 column 5 (char 212) in harbours.json"
          ),
          frames: [StackFrame(fn: "<module>", file: "draw.py", line: 9).app(true)]
        )
      },
      KindState("stacktrace", "traceback-mono") { traceback().stacktraceStyle(.mono) },
      KindState("stacktrace", "traceback-split") { traceback().stacktraceStyle(.split) },
    ]
  }

  private static func traceback(_ frames: [StackFrame] = DrawTrace.frames) -> some View {
    Stacktrace(error: DrawTrace.error, frames: frames, language: "py")
      .syntaxHighlighter(DrawHighlighter())
  }
}

/// Why `draw.py` stopped, and the calls that led there.
private enum DrawTrace {
  static let error = StackError(
    type: "TypeError", message: "'NoneType' object is not subscriptable")

  /// Two calls of the reader's own over two of Python's, the deepest first.
  static let frames: [StackFrame] = [
    StackFrame(fn: "main", file: "draw.py", line: 23, col: 18)
      .app(true)
      .code(
        StackCode(
          start: 21,
          lines: [
            "def main():",
            "    for harbour in harbours:",
            "        colour = harbour[\"lamp\"][\"colour\"]",
            "        draw(harbour, colour)",
          ],
          line: 23
        )
      ),
    StackFrame(fn: "<module>", file: "draw.py", line: 31, col: 1)
      .app(true)
      .code(
        StackCode(
          start: 30, lines: ["if __name__ == \"__main__\":", "    main()"], line: 31)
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
    StackFrame(fn: "ring_\(number)", file: "lamps.py", line: 7).app(true)
      .code(StackCode(start: 7, lines: ["ring_\(number + 1)(harbour)"], line: 7))
  }

  static func withoutCode(_ frame: StackFrame) -> StackFrame {
    var frame = frame
    frame.code = nil
    return frame
  }

  private static func library(_ name: String, line: Int, col: Int, source: String)
    -> StackFrame
  {
    StackFrame(fn: name, file: "/usr/lib/python3.12/runpy.py", line: line, col: col)
      .app(false)
      .code(StackCode(start: line, lines: [source], line: line))
  }
}
