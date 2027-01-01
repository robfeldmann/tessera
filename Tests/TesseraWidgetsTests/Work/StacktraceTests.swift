import Observation
@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Two calls of the reader's own, only the deepest with its source, over one of a library.
private let calls = [
  StackFrame(function: "main", file: "draw.py", line: 23).library(false)
    .source(StackSource(["lamp(colour)"], firstLine: 23, failedLine: 23)),
  StackFrame(function: "<module>", file: "draw.py", line: 31).library(false),
  StackFrame(function: "run", file: "runpy.py", line: 88).library(),
]

private let failure = StackError(type: "TypeError", message: "no lamp")

/// A line wider than the screen, so a block of it takes the focus to scroll.
private let wideSource = "lamp = harbour" + String(repeating: ".lamp", count: 8)

/// Colours the first four bytes of a source as a keyword, on every line of it.
private struct KeywordFirst: SyntaxHighlighter {
  func tokens(for source: String, language: String) -> [SyntaxToken] {
    var start = 0
    let lines = source.utf8.split(separator: 0x0A, omittingEmptySubsequences: false)
    return lines.map { line in
      let token = SyntaxToken(range: start..<(start + min(line.count, 4)), role: .keyword)
      start += line.count + 1
      return token
    }
  }
}

/// A stack trace in a graph, driven event by event.
@MainActor
private final class Session {
  let graph: ViewGraph
  private let size: TerminalSize

  init(columns: Int = 40, rows: Int = 16, _ root: @escaping @MainActor () -> some View) {
    size = TerminalSize(columns: columns, rows: rows)
    graph = ViewGraph(root: root, size: size)
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ event: InputEvent, at time: Duration? = nil) -> EventDisposition {
    let disposition = graph.dispatch(event, at: time)
    // As the program's loop does after every event.
    graph.update()
    graph.layoutIfNeeded()
    return disposition
  }

  /// A press and its release. Every click comes at the same moment, so a second on one
  /// cell is the second press of a double-click.
  func click(column: Int, row: Int) {
    send(listClick(column: column, row: row), at: .zero)
    send(
      .mouse(
        MouseEvent(
          kind: .release(.left), position: TerminalPosition(column: column, row: row))),
      at: .zero)
  }

  /// The screen as it is drawn now.
  func screen() -> Buffer {
    var buffer = Buffer(size: size)
    var cursor: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { buffer in
      withUnsafeMutablePointer(to: &cursor) { cursor in
        graph.render(into: Frame(buffer: buffer, cursorPosition: cursor))
      }
    }
    return buffer
  }

  /// The row that shows `text`.
  func row(of text: String) -> Int? {
    let buffer = screen()
    return (0..<size.rows).first { row in
      var line = ""
      for column in 0..<size.columns {
        switch buffer[row, column].content {
        case .grapheme(let grapheme): line += grapheme
        case .blank: line += " "
        case .continuation, .raw: break
        }
      }
      return line.contains(text)
    }
  }
}

@MainActor
@Suite
struct StacktraceViewTests {
  @Test
  func
    `stacktrace sends one select and one activate for a double-click on the frame below the chosen one`()
    throws
  {
    var heard: [String] = []
    let session = Session {
      Stacktrace(failure, frames: calls)
        .onSelect { heard.append("select \($0)") }
        .onActivate { heard.append("activate \($0)") }
    }
    let row = try #require(session.row(of: "<module>"))

    session.click(column: 8, row: row)
    // The call holds still while its source takes the place under the calls.
    #expect(session.row(of: "<module>") == row)
    session.click(column: 8, row: row)

    #expect(heard == ["select 1", "activate 1"])
  }

  @Test
  func `the sideways arrows open and close a library run, and Home goes back`() {
    var heard: [Int] = []
    let session = Session {
      Stacktrace(failure, frames: calls).onSelect { heard.append($0) }
    }

    session.send(listKey(.down))
    session.send(listKey(.down))
    #expect(session.row(of: "runpy.py") == nil)
    session.send(listKey(.right))
    #expect(session.row(of: "runpy.py") != nil)
    session.send(listKey(.left))
    #expect(session.row(of: "runpy.py") == nil)
    session.send(listKey(.home))

    #expect(heard == [1, 0])
  }

  @Test(arguments: ["open", ""])
  func `stacktrace names Enter by its row, and hints a frame only with a word for it`(
    word: String
  ) {
    var words = Wording()
    words.legend.open = word
    let session = Session {
      VStack(spacing: 0) {
        Stacktrace(failure, frames: calls)
          .onActivate { _ in }
          .wording(words)
        KeyLegend()
      }
    }

    #expect((session.row(of: "⏎ open") != nil) == !word.isEmpty)
    #expect((session.row(of: "⏎") != nil) == !word.isEmpty)
    session.send(listKey(.down))
    session.send(listKey(.down))
    #expect(session.row(of: "⏎ unfold") != nil)
    session.send(listKey(.enter))
    #expect(session.row(of: "⏎ fold") != nil)
  }

  @Test
  func `stacktrace keeps a fill on the chosen frame without the focus`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          VStack(spacing: 0) {
            Stacktrace(failure, frames: calls)
            Input()
          }
        }
      }, columns: 40, rows: 16, keys: [listKey(.tab)])
    let grid = try screen.styledGridText()

    #expect(grid.contains("bg=selection.inactive"))
    #expect(!grid.contains("bg=selection.fill"))
  }

  @Test
  func `a call without code keeps the rule and says there is no source`() throws {
    let session = Session { Stacktrace(failure, frames: calls) }
    let module = try #require(session.row(of: "<module>"))
    #expect(session.row(of: "library frame") == module + 1)

    session.send(listKey(.down))

    #expect(session.row(of: "<module>") == module)
    #expect(session.row(of: "─ <module> ─") == module + 2, "\(session.text())")
    #expect(session.row(of: "There is no source to show here") == module + 3)
  }

  @Test(arguments: [
    // The trace has the focus, then the block.
    ([] as [KeyCode], "TypeError: no lamp"), ([.tab], wideSource),
  ])
  func `c copies the trace or the block that has the focus`(
    keys: [KeyCode], copied: String
  ) {
    let session = Session {
      VStack(spacing: 0) {
        Stacktrace(failure, frames: calls)
        Code(wideSource).copyable()
      }
    }
    for key in keys {
      session.send(listKey(key))
    }

    session.send(listKey("c"))

    let text = session.graph.takeCopyRequest()?.text
    #expect(text?.hasPrefix(copied) == true, "\(text ?? "nothing")")
  }

  @Test(arguments: [false, true])
  func `c from a view that has no copy takes the first in sight`(isBlockFirst: Bool) {
    let session = Session(rows: 24) {
      VStack(spacing: 0) {
        // It takes the focus first and has no key `c`.
        Toggle("Lamps", isOn: false)
        if isBlockFirst {
          Code("x = 1").copyable()
        }
        Stacktrace(failure, frames: calls)
        if !isBlockFirst {
          Code("x = 1").copyable()
        }
      }
    }

    session.send(listKey("c"))

    let text = session.graph.takeCopyRequest()?.text
    #expect(
      text?.hasPrefix(isBlockFirst ? "x = 1" : "TypeError: no lamp") == true,
      "\(text ?? "nothing")")
  }
}

/// Thirty calls, each with a source line that names it.
private let deepCalls = (0..<30).map { number in
  StackFrame(function: "call\(number)", file: "draw.py", line: 7).library(false)
    .source(StackSource(["step_\(number)()"], firstLine: 7, failedLine: 7))
}

private let looks: [StacktraceStyle] = [.frames, .mono, .split]

extension Session {
  /// Every row of the screen as text.
  func text() -> String {
    let buffer = screen()
    return (0..<buffer.size.rows).map { row in
      var line = ""
      for column in 0..<buffer.size.columns {
        switch buffer[row, column].content {
        case .grapheme(let grapheme): line += grapheme
        case .blank: line += " "
        case .continuation, .raw: break
        }
      }
      return line
    }.joined(separator: "\n")
  }

  func wheel(_ direction: MouseScrollDirection, column: Int, row: Int) {
    send(
      .mouse(
        MouseEvent(
          kind: .scroll(direction),
          position: TerminalPosition(column: column, row: row))))
  }
}

@MainActor
@Suite
struct StacktraceShortViewTests {
  @Test(arguments: looks)
  func `stacktrace keeps the cursor in sight in a view with fewer rows than it likes`(
    look: StacktraceStyle
  ) {
    var chosen: [Int] = []
    let session = Session(rows: 12) {
      Stacktrace(failure, frames: deepCalls)
        .onSelect { chosen.append($0) }
        .stacktraceStyle(look)
    }

    session.send(listKey(.end))

    #expect(session.row(of: "call29") != nil, "\(session.text())")
    #expect(session.row(of: "call0 ") == nil)
    #expect(session.row(of: "Copy") != nil)
    #expect(session.row(of: "step_29()") != nil || look == .mono, "\(session.text())")

    session.send(listKey(.home))

    #expect(session.row(of: "call0 ") != nil, "\(session.text())")
    #expect(chosen == [29, 0])
  }

  @Test(arguments: looks)
  func `stacktrace takes a click on a row of a scrolled list as that call`(
    look: StacktraceStyle
  ) throws {
    var chosen: [Int] = []
    let session = Session(rows: 12) {
      Stacktrace(failure, frames: deepCalls)
        .onSelect { chosen.append($0) }
        .stacktraceStyle(look)
    }
    session.send(listKey(.end))
    let row = try #require(session.row(of: "call27"))

    session.click(column: 4, row: row)

    #expect(chosen == [29, 27])
  }

  @Test(arguments: looks)
  func `stacktrace scrolls its rows on the wheel and leaves the choice`(
    look: StacktraceStyle
  ) {
    var chosen: [Int] = []
    let session = Session(rows: 12) {
      Stacktrace(failure, frames: deepCalls)
        .onSelect { chosen.append($0) }
        .stacktraceStyle(look)
    }

    for _ in 0..<4 {
      session.wheel(.down, column: 4, row: 6)
    }

    // Two blanks follow a name in a list of columns, one on the rule and in plain lines.
    let blanks = look == .mono ? " " : "  "
    #expect(session.row(of: "call0" + blanks) == nil, "\(session.text())")
    #expect(chosen.isEmpty)

    session.send(listKey(.down))

    #expect(session.row(of: "call1" + blanks) != nil, "\(session.text())")
    #expect(chosen == [1])
  }

  @Test
  func `stacktrace leaves the wheel to the page where all its rows show`() {
    let session = Session(rows: 8) {
      ScrollView {
        Stacktrace(failure, frames: deepCalls)
      }
    }
    let top = session.text()

    session.wheel(.down, column: 4, row: 4)

    #expect(session.text() != top)
  }

  @Test
  func `stacktrace that scrolls takes the focus from a press on its source`() throws {
    var chosen: [Int] = []
    let session = Session(rows: 16) {
      VStack(spacing: 0) {
        Toggle("Lamps", isOn: false)
        Stacktrace(failure, frames: deepCalls)
          .onSelect { chosen.append($0) }
          .frame(height: 12)
      }
    }
    let row = try #require(session.row(of: "step_0()"))

    session.click(column: 12, row: row)
    session.send(listKey(.down))

    #expect(chosen == [1])
  }
}

@MainActor
@Suite
struct StacktraceSplitSourceTests {
  @Test
  func `split keeps the source beside the chosen call in sight in a scroll view`() {
    let session = Session(columns: 80, rows: 12) {
      ScrollView {
        Stacktrace(failure, frames: deepCalls).stacktraceStyle(.split)
      }
    }

    session.send(listKey(.end))

    #expect(session.row(of: "call29") != nil, "\(session.text())")
    #expect(session.row(of: "step_29()") != nil, "\(session.text())")
  }

  @Test(arguments: [StacktraceStyle.frames, .split])
  func `a scroll view reveals the call row of a narrow trace`(look: StacktraceStyle) {
    let session = Session(rows: 12) {
      ScrollView {
        Stacktrace(failure, frames: deepCalls).stacktraceStyle(look)
      }
    }

    session.send(listKey(.end))

    #expect(session.row(of: "call29  ") != nil, "\(session.text())")
  }

  @Test
  func `split puts the source level with the chosen call`() {
    let session = Session(columns: 80, rows: 40) {
      Stacktrace(failure, frames: deepCalls).stacktraceStyle(.split)
    }

    session.send(listKey(.down))
    session.send(listKey(.down))

    #expect(session.row(of: "step_2()") == session.row(of: "call2 "))
  }

  @Test
  func `source beside the calls that is taller than the view shows its failed line`() {
    let frame = StackFrame(function: "draw", file: "draw.py", line: 108)
      .source(StackSource((101...115).map { "step_\($0)()" }, firstLine: 101))
    let session = Session(rows: 8) {
      Stacktrace(failure, frames: [frame]).stacktraceStyle(.split)
    }

    #expect(session.row(of: "step_108()") != nil, "\(session.text())")
  }

  @Test
  func `a call that is not a library's equals one that never said so`() {
    let call = StackFrame(function: "draw")

    #expect(call.library().isLibrary)
    #expect(call.library(false) == call)
  }
}

@MainActor
@Suite
struct StacktraceRowTests {
  @Test
  func `stacktrace keeps the colours of the source on the failed line`() throws {
    let roles = derivedRoles(at: .truecolor)
    let line = "lamp = len(\"harbour\")"
    let session = Session(columns: 60) {
      Stacktrace(
        frames: [
          StackFrame(function: "main", file: "draw.py", line: 24)
            .source(StackSource([line, line], firstLine: 23, failedLine: 24))
        ])
        .language("python")
        .syntaxHighlighter(KeywordFirst())
        .environment(\.styleRoles, roles)
    }
    let plain = try #require(session.row(of: line))
    let failed = plain + 1
    let buffer = session.screen()
    // The border, two cells in and the gutter of five stand before the source.
    let source = 8..<(8 + line.count)

    #expect(
      source.map { buffer[failed, $0].style.foreground }
        == source.map { buffer[plain, $0].style.foreground })
    #expect(
      source.contains {
        buffer[plain, $0].style.foreground != buffer[plain, 8].style.foreground
      })
    #expect(buffer[failed, 8].style.background != buffer[plain, 8].style.background)
  }

  @Test
  func `the failed line has no fill where the terminal's colours are unknown`() throws {
    let session = Session(columns: 60) {
      Stacktrace(
        frames: [
          StackFrame(function: "main", file: "draw.py", line: 24).library(false)
            .source(StackSource(["a()", "boom()"], firstLine: 23, failedLine: 24))
        ])
    }

    let plain = try #require(session.row(of: "a()"))
    let failed = try #require(session.row(of: "boom()"))
    let buffer = session.screen()

    #expect(
      (1..<59).map { buffer[failed, $0].style.background }
        == (1..<59).map { buffer[plain, $0].style.background })
    #expect(session.text().contains("24 ▌ boom()"), "\(session.text())")
  }

  @Test
  func `stacktrace marks the failed line of source that keeps its line breaks`() throws {
    let session = Session {
      Stacktrace(
        frames: [
          StackFrame(function: "main", file: "draw.py", line: 22).source(
            StackSource(
              ["def main():\n", "    fail()\r\n", "    more(\n)\n"], firstLine: 21,
              failedLine: 22))
        ])
    }

    let text = session.text()

    #expect(text.contains("22 ▌     fail()"), "\(text)")
    #expect(text.contains("23 │     more( )"), "\(text)")
  }

  @Test(arguments: [(80, StacktraceStyle.split), (100, .split), (40, .frames)])
  func `stacktrace keeps the line number and some of the function beside a long file`(
    columns: Int, look: StacktraceStyle
  ) {
    let session = Session(columns: columns) {
      Stacktrace(
        frames: [
          StackFrame(
            function: "authenticate_user", file: "app/authentication_service_handler.py",
            line: 1_234)
        ]
      )
      .stacktraceStyle(look)
    }

    let text = session.text()

    #expect(text.contains("authent"), "\(text)")
    #expect(text.contains(".py:1234"), "\(text)")
  }

  @Test(arguments: [StacktraceStyle.mono, .split])
  func `stacktrace shows its whole message and the button at every length near the room`(
    look: StacktraceStyle
  ) {
    for length in 12...40 {
      let session = Session {
        Stacktrace(
          StackError(type: "E", message: String(repeating: "z", count: length)),
          frames: calls
        )
        .stacktraceStyle(look)
      }

      let text = session.text()

      #expect(text.filter { $0 == "z" }.count == length, "\(text)")
      #expect(text.contains("Copy"), "\(text)")
    }
  }

  @Test
  func `stacktrace wraps the calls of a narrow plain trace once for each list`() throws {
    var environment = EnvironmentValues()
    environment.stacktraceStyle = .mono
    func trace(line: Int) -> Stacktrace {
      var trace = Stacktrace(
        frames: (0..<20).map { number in
          StackFrame(
            function: "call\(number)",
            file: "/usr/lib/python3.12/site-packages/lamps/draw.py", line: line)
        })
      trace.takeStyle(from: environment)
      trace.laidOut = LaidOutGeometry(
        size: TerminalSize(columns: 40, rows: 60),
        visible: Rect(column: 0, row: 0, columns: 40, rows: 60), charset: .unicode)
      return trace
    }
    var state = StacktraceState()
    let first = trace(line: 7)
    first.reconcile(&state, isFocused: false, in: environment)
    var kept = first
    kept.viewState = state
    func wrapped(_ trace: Stacktrace, width: Int) -> Int {
      StacktraceLayout(trace: trace, width: width, environment: environment).wrapped
    }

    #expect(wrapped(kept, width: 40) == 0)
    #expect(wrapped(kept, width: 30) == 20)

    var second = trace(line: 8)
    state.reconcile(with: second)
    second.viewState = state

    #expect(wrapped(second, width: 40) == 20)
  }

  @Test
  func `stacktrace keeps the rows of its source from one layout to the next`() throws {
    // Wider than every width below, so each one breaks it into rows of its own.
    var trace = Stacktrace(frames: [
      StackFrame(function: "main", file: "draw.py", line: 1)
        .source(StackSource([wideSource], firstLine: 1))
    ])
    let environment = EnvironmentValues()
    trace.takeStyle(from: environment)
    var state = StacktraceState()
    func layouts(width: Int) -> Int? {
      trace.laidOut = LaidOutGeometry(
        size: TerminalSize(columns: width, rows: 60),
        visible: Rect(column: 0, row: 0, columns: width, rows: 60), charset: .unicode)
      trace.reconcile(&state, isFocused: false, in: environment)
      return state.kept.code?.layouts
    }

    let first = try #require(layouts(width: 40))
    #expect(layouts(width: 40) == first)
    // The unbroken rows are kept, so another width lays only its broken ones.
    #expect(layouts(width: 30) == first + 1)
  }
}

/// Three calls of the reader's own: a long excerpt, a short one and none.
private let sourced = [
  StackFrame(function: "first", file: "draw.py", line: 8).library(false)
    .source(StackSource(["a()", "boom()", "c()", "d()"], firstLine: 7, failedLine: 8)),
  StackFrame(function: "second", file: "draw.py", line: 20).library(false)
    .source(StackSource(["short()"], firstLine: 20, failedLine: 20)),
  StackFrame(function: "third", file: "draw.py", line: 30).library(false),
]

/// Thirty calls with five lines of source each, the third of them the failed one.
private let tallCalls = (0..<30).map { number in
  StackFrame(function: "call\(number)", file: "draw.py", line: 7).library(false)
    .source(
      StackSource(
        ["a()", "b()", "failed_\(number)()", "d()", "e()"], firstLine: 5, failedLine: 7))
}

@MainActor
@Suite
struct StacktraceSourcePlaceTests {
  @Test(arguments: [StacktraceStyle.frames, .split])
  func `the calls hold still and the rule names the chosen one`(look: StacktraceStyle)
    throws
  {
    let session = Session {
      Stacktrace(failure, frames: sourced).stacktraceStyle(look)
    }
    let second = try #require(session.row(of: "second  "))
    let rule = try #require(session.row(of: "─ first ─"))
    #expect(rule == second + 2)
    #expect(session.row(of: "boom()") == rule + 2)

    session.send(listKey(.down))

    #expect(session.row(of: "second  ") == second, "\(session.text())")
    #expect(session.row(of: "─ second ─") == rule)
    #expect(session.row(of: "short()") == rule + 1)
    #expect(session.row(of: "boom()") == nil)
  }

  @Test
  func `the height stays while calls of other source are chosen`() throws {
    let session = Session { Stacktrace(failure, frames: sourced) }
    let end = try #require(session.row(of: "╰"))

    session.send(listKey(.down))
    #expect(session.row(of: "╰") == end, "\(session.text())")
    session.send(listKey(.down))
    #expect(session.row(of: "There is no source to show here") != nil)
    #expect(session.row(of: "╰") == end, "\(session.text())")
  }

  @Test(arguments: [StacktraceStyle.frames, .split])
  func `a trace with no code draws no rule and no source`(look: StacktraceStyle) {
    let bare = sourced.map { frame in
      var frame = frame
      frame.source = nil
      return frame
    }
    let session = Session {
      Stacktrace(failure, frames: bare).stacktraceStyle(look)
    }

    #expect(session.row(of: " first ─") == nil, "\(session.text())")
    #expect(session.row(of: "There is no source") == nil, "\(session.text())")
  }

  @Test
  func `little height keeps the last call and the failed line in sight`() {
    let session = Session(rows: 14) { Stacktrace(failure, frames: tallCalls) }

    session.send(listKey(.end))

    for text in ["call25  ", "call29  ", "─ call29 ─", "failed_29()", "d()"] {
      #expect(session.row(of: text) != nil, "\(text)\n\(session.text())")
    }
  }

  @Test(arguments: 3...12)
  func `the smallest heights keep the cursor and drop the rule before the failed line`(
    rows: Int
  ) {
    let session = Session(rows: rows) { Stacktrace(failure, frames: tallCalls) }

    session.send(listKey(.end))

    let text = session.text()
    // Inside the card: the message, a blank, three calls, the rule, the failed line.
    let hasSource = rows >= 9
    #expect(session.row(of: "call29  ") != nil, "\(text)")
    #expect((session.row(of: "call27  ") != nil) == (rows >= 7), "\(text)")
    #expect((session.row(of: "─ call29 ─") != nil) == hasSource, "\(text)")
    #expect((session.row(of: "failed_29()") != nil) == hasSource, "\(text)")
  }

  @Test(arguments: [false, true])
  func `a wheeled list stays on a click on the source and on a copy`(
    isCopy: Bool
  ) throws {
    let session = Session(rows: 14) {
      Stacktrace(failure, frames: tallCalls)
    }
    for _ in 0..<3 {
      session.wheel(.down, column: 4, row: 5)
    }
    let first = try #require(session.row(of: "call9 "), "\(session.text())")

    if isCopy {
      session.send(listKey(.character("c")))
    } else {
      let source = try #require(session.row(of: "failed_0()"))
      session.click(column: 12, row: source)
    }

    #expect(session.row(of: "call9 ") == first, "\(session.text())")
  }

  @Test
  func `one long excerpt leaves the list half of the rows under the head`() {
    let calls = (0..<20).map { number in
      StackFrame(function: "call\(number)", file: "draw.py", line: 1).library(false)
        .source(
          StackSource(
            Array(repeating: "x()", count: number == 19 ? 60 : 3), firstLine: 1,
            failedLine: 1))
    }
    let session = Session(rows: 30) { Stacktrace(failure, frames: calls) }

    // Twenty-six rows stand under the card's edge, the message and the blank.
    #expect(session.row(of: "call12 ") != nil, "\(session.text())")
    #expect(session.row(of: "call13 ") == nil, "\(session.text())")
  }

  @Test
  func `a click on the source under the calls chooses and activates nothing`() throws {
    var heard: [String] = []
    let session = Session {
      Stacktrace(failure, frames: sourced)
        .onSelect { heard.append("select \($0)") }
        .onActivate { heard.append("activate \($0)") }
    }
    let source = try #require(session.row(of: "boom()"))

    session.click(column: 8, row: source)
    session.click(column: 8, row: source)
    session.click(column: 8, row: source - 2)

    #expect(heard.isEmpty)
  }

  @Test(arguments: [StacktraceStyle.frames, .split])
  func `at forty columns the rule cuts a long name at its end`(look: StacktraceStyle) {
    let name = "authenticate_every_user_of_the_harbour_at_once"
    let session = Session {
      Stacktrace(
        failure,
        frames: [
          StackFrame(function: name, file: "a.py", line: 1).library(false)
            .source(StackSource(["x()"], firstLine: 1, failedLine: 1))
        ]
      )
      .stacktraceStyle(look)
    }

    #expect(session.row(of: "─ authenticate_every_user") != nil, "\(session.text())")
    #expect(session.row(of: "… ─") != nil, "\(session.text())")
  }
}

/// Twenty-one calls, four that stand together from a library.
private let callsOverRun = (0..<21).map { number in
  StackFrame(function: "call\(number)", file: "draw.py", line: 7).library(
    (3...6).contains(number))
}

/// Forty calls with their source, every fourth from a library.
private let callsWithRuns = (0..<40).map { number in
  StackFrame(function: "call\(number)", file: "draw.py", line: 7).library(number % 4 == 3)
    .source(StackSource(["a()", "b()", "c()", "d()"], firstLine: 7, failedLine: 7))
}

@MainActor
@Suite
struct StacktraceDoubleClickTests {
  /// Whether something covers the trace.
  @Observable
  @MainActor
  final class Sheet {
    var isOpen = false
  }

  @Test
  func `a double-click on a run that moves the trace presses no button above it`() {
    var presses = 0
    let frames =
      [calls[0]]
      + (0..<10).map {
        StackFrame(function: "lib\($0)", file: "lib.py", line: 1).library()
      }
    let session = Session(rows: 24) {
      ZStack(alignment: .bottomLeading) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(0..<24, id: \.self) { _ in Button("Delete") { presses += 1 } }
        }
        Stacktrace(failure, frames: frames)
      }
    }
    session.send(listKey(.down))
    session.send(listKey(.enter))
    guard let row = session.row(of: "library frames") else {
      Issue.record("\(session.text())")
      return
    }

    session.click(column: 4, row: row)
    // The run folded and the trace ends the screen, so a button came under the pointer.
    #expect(
      session.text().split(separator: "\n", omittingEmptySubsequences: false)[row]
        .contains("Delete"))
    session.click(column: 4, row: row)

    #expect(presses == 0)
    #expect(session.row(of: "lib9") != nil, "\(session.text())")
  }

  @Test
  func `a double-click opens no call where a new view stands past the shorter trace`()
    throws
  {
    let cover = Sheet()
    var opened: [Int] = []
    var presses = 0
    // Choosing the last call replaces a line that wraps over many rows by one of one, so
    // a trace at the foot of the screen leaves the row that was pressed above it.
    let long = String(repeating: "wide_", count: 40)
    let frames = [
      StackFrame(function: "first", file: "draw.py", line: 7).library(false)
        .source(StackSource([long], firstLine: 7, failedLine: 7)),
      StackFrame(function: "last", file: "draw.py", line: 9).library(false)
        .source(StackSource(["b()"], firstLine: 9, failedLine: 9)),
    ]
    let session = Session(rows: 24) {
      ZStack(alignment: .bottomLeading) {
        VStack(alignment: .leading, spacing: 0) {
          Stacktrace(failure, frames: frames)
            .onSelect { _ in cover.isOpen = true }
            .onActivate { opened.append($0) }
        }
        if cover.isOpen {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<24, id: \.self) { _ in Button("Delete") { presses += 1 } }
          }
        }
      }
    }
    let row = try #require(session.row(of: "last "), "\(session.text())")

    for _ in 0..<3 {
      session.click(column: 4, row: row)
      #expect(
        session.text().split(separator: "\n", omittingEmptySubsequences: false)[row]
          .contains("Delete"))
    }

    #expect(opened.isEmpty)
    #expect(presses == 0)
  }

  @Test
  func `a double-click whose first press covers the trace opens no call under it`() throws
  {
    let cover = Sheet()
    var opened: [Int] = []
    var presses = 0
    let session = Session {
      ZStack(alignment: .topLeading) {
        Stacktrace(failure, frames: calls)
          .onSelect { _ in cover.isOpen = true }
          .onActivate { opened.append($0) }
        if cover.isOpen {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<12, id: \.self) { _ in Button("Delete") { presses += 1 } }
          }
        }
      }
    }
    let row = try #require(session.row(of: "<module>"))

    session.click(column: 4, row: row)
    #expect(
      session.text().split(separator: "\n", omittingEmptySubsequences: false)[row]
        .contains("Delete"))
    session.click(column: 4, row: row)

    #expect(opened.isEmpty)
    #expect(presses == 0)
  }

  @Test
  func `a double-click whose first press opens a sheet opens no call under it`() throws {
    let sheet = Sheet()
    var opened: [Int] = []
    let session = Session {
      ZStack {
        Stacktrace(failure, frames: calls)
          .onSelect { _ in sheet.isOpen = true }
          .onActivate { opened.append($0) }
        if sheet.isOpen {
          Overlay("Notes", size: .full) { Text("Nothing yet") }
        }
      }
    }
    let row = try #require(session.row(of: "<module>"))

    session.click(column: 4, row: row)
    #expect(session.text().contains("Nothing yet"), "\(session.text())")
    session.click(column: 4, row: row)

    #expect(opened.isEmpty)
  }

  @Test(arguments: [
    (StacktraceStyle.frames, 14, callsOverRun, 10, 0),
    (StacktraceStyle.split, 24, callsWithRuns, 0, 3),
  ])
  func `a double-click on a library run chooses no call`(
    look: StacktraceStyle, rows: Int, frames: [StackFrame], downs: Int, turns: Int
  ) throws {
    var chosen: [Int] = []
    let session = Session(columns: 80, rows: rows) {
      Stacktrace(failure, frames: frames).onSelect { chosen.append($0) }
        .stacktraceStyle(look)
    }
    for _ in 0..<downs {
      session.send(listKey(.down))
    }
    for _ in 0..<turns {
      session.wheel(.down, column: 4, row: rows / 2)
    }
    let row = try #require(session.row(of: "library"), "\(session.text())")
    chosen = []

    session.click(column: 4, row: row)
    session.click(column: 4, row: row)

    #expect(chosen.isEmpty, "\(session.text())")
  }

  @Test(arguments: [2, 3])
  func `a short split trace draws no Copy over its error and still copies`(rows: Int) {
    let session = Session(columns: 30, rows: rows) {
      Stacktrace(
        StackError(type: "TypeError", message: "no lamp in the harbour at all"),
        frames: calls
      )
      .stacktraceStyle(.split)
    }

    #expect(session.text().hasPrefix("✘ TypeError  no lamp in the"), "\(session.text())")
    #expect(!session.text().contains("Copy"), "\(session.text())")
    session.send(listKey("c"))
    #expect(session.graph.takeCopyRequest()?.text.hasPrefix("TypeError: no lamp") == true)
  }
}

@MainActor
@Suite
struct StacktraceInputTests {
  @Test
  func `without onActivate a frame has no Enter hint and Enter goes on to the page`() {
    let session = Session {
      VStack(spacing: 0) {
        Stacktrace(failure, frames: calls).onSelect { _ in }
        KeyLegend()
      }
    }

    #expect(session.row(of: "⏎") == nil)
    #expect(session.send(listKey(.enter)) == .ignored)
    session.send(listKey(.down))
    session.send(listKey(.down))
    // A run of library calls still unfolds.
    #expect(session.row(of: "⏎ unfold") != nil)
    #expect(session.send(listKey(.enter)) == .handled)
    #expect(session.row(of: "runpy.py") != nil)
  }

  @Test
  func `a trace of nothing draws nothing and takes no key`() {
    let session = Session {
      VStack(alignment: .leading, spacing: 0) {
        Stacktrace()
        Text("after")
        KeyLegend()
      }
    }

    #expect(session.row(of: "after") == 0)
    #expect(session.row(of: "╭") == nil)
    #expect(session.send(listKey(.down)) == .ignored)
  }

  @Test
  func `a held Enter activates once, and a held Space folds once`() {
    var opened: [Int] = []
    let session = Session {
      Stacktrace(failure, frames: calls).onActivate { opened.append($0) }
    }
    let held = InputEvent.key(Key(code: .enter, kind: .repeat))

    session.send(listKey(.enter), at: .zero)
    session.send(held, at: .milliseconds(500))
    session.send(held, at: .milliseconds(530))
    #expect(opened == [0])

    session.send(listKey(.down), at: .seconds(1))
    session.send(listKey(.down), at: .seconds(2))
    session.send(listKey(" "), at: .seconds(3))
    session.send(
      .key(Key(code: .character(" "), kind: .repeat)), at: .milliseconds(3_500))
    #expect(session.row(of: "runpy.py") != nil)
  }

  @Test
  func `the hints of keys that are not listed are the program's own words`() {
    var words = Wording()
    words.legend.fold = "shut"
    words.legend.unfold = "widen"
    let trace = Stacktrace(failure, frames: calls).wording(words)
    let session = Session { trace }

    let labels = session.graph.keyDeclarations().map(\.declaration.label)
    for word in ["shut", "widen"] {
      #expect(labels.contains(word))
    }
  }
}

@MainActor
@Suite
struct StacktraceSelectionTests {
  @Observable
  fileprivate final class Held {
    var frame: Int?
  }

  private func binding(_ held: Held, takes: Bool = true) -> Binding<Int?> {
    Binding(get: { held.frame }, set: { if takes { held.frame = $0 } })
  }

  @Test
  func `the chosen call is written to the selection, and follows it`() {
    let held = Held()
    let session = Session {
      Stacktrace(failure, frames: calls, selection: binding(held))
    }

    session.send(listKey(.down))
    #expect(held.frame == 1)

    held.frame = 0
    session.graph.update()
    session.graph.layoutIfNeeded()
    #expect(session.row(of: "lamp(colour)") != nil)
  }

  @Test
  func `a write the selection does not take leaves the choice where it was`() {
    let held = Held()
    let session = Session {
      Stacktrace(failure, frames: calls, selection: binding(held, takes: false))
    }

    session.send(listKey(.down))

    #expect(session.row(of: "lamp(colour)") != nil)
  }

  @Test
  func `a constant selection stays, and Enter still activates the call under the cursor`()
  {
    var opened: [Int] = []
    let session = Session {
      Stacktrace(failure, frames: calls, selection: .constant(0))
        .onActivate { opened.append($0) }
    }

    session.send(listKey(.down))
    session.send(listKey(.enter))

    #expect(opened == [1])
    #expect(session.row(of: "lamp(colour)") != nil)
  }
}

@MainActor
@Suite
struct StacktraceClickStyleTests {
  @Test(arguments: [StacktraceStyle.frames, .mono, .split], [20, 80])
  func `a click on a call chooses it in every style at every width`(
    look: StacktraceStyle, columns: Int
  ) throws {
    var chosen: [Int] = []
    let session = Session(columns: columns, rows: 20) {
      Stacktrace(
        failure, frames: calls,
        selection: Binding(get: { chosen.last }, set: { chosen.append($0 ?? -1) })
      )
      .stacktraceStyle(look)
    }
    let row = try #require(session.row(of: "aw.py:31"))

    session.click(column: 6, row: row)

    #expect(chosen == [1])
  }
}
