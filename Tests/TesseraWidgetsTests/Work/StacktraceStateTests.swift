import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private func own(_ name: String) -> StackFrame {
  StackFrame(function: name, file: "app/draw.py", line: 23, column: 18).library(false)
}

private func library(_ name: String) -> StackFrame {
  StackFrame(function: name, file: "/usr/lib/runpy.py", line: 88, column: 5).library()
}

/// One of the reader's own, a run of two library frames, and another of the reader's own.
private let mixed = [own("main"), library("run"), library("exec"), own("module")]

/// A trace as the graph reads it in `style`; `hearsSelect` gives it a `select` handler.
private func stacktrace(
  _ frames: [StackFrame], selected: Int? = nil, error: StackError? = nil,
  style: StacktraceStyle = .automatic, hearsSelect: Bool = true
) -> Stacktrace {
  var environment = EnvironmentValues()
  environment.stacktraceStyle = style
  var trace = Stacktrace(error, frames: frames)
  trace.selected = selected
  if hearsSelect {
    trace = trace.onSelect { _ in }
  }
  trace.takeStyle(from: environment)
  return trace
}

private func state(
  _ frames: [StackFrame], selected: Int? = nil, style: StacktraceStyle = .automatic,
  hearsSelect: Bool = true
) -> StacktraceState {
  var state = StacktraceState()
  state.reconcile(
    with: stacktrace(
      frames, selected: selected, style: style, hearsSelect: hearsSelect))
  return state
}

private let folded: [StacktraceRow] = [
  .frame(0, run: nil), .run(1, count: 2, isOpen: false), .frame(3, run: nil),
]

private let unfolded: [StacktraceRow] = [
  .frame(0, run: nil), .run(1, count: 2, isOpen: true), .frame(1, run: 1),
  .frame(2, run: 1), .frame(3, run: nil),
]

@Suite
struct StacktraceRowsTests {
  @Test
  func `library frames that stand together fold into one row that counts them`() {
    #expect(state(mixed).rows == folded)
  }

  @Test
  func `a single library frame between two of the reader's folds as a run of one`() {
    #expect(
      state([own("a"), library("b"), own("c")]).rows == [
        .frame(0, run: nil), .run(1, count: 1, isOpen: false), .frame(2, run: nil),
      ])
  }

  @Test
  func `a frame that does not say whose it is stands as the reader's own`() {
    let plain = [StackFrame(function: "a"), StackFrame(function: "b")]
    #expect(state(plain).rows == [.frame(0, run: nil), .frame(1, run: nil)])
  }

  @Test
  func `plain lines list every library frame and never fold them`() {
    let rows = state(mixed, style: .mono).rows
    #expect(rows == (0..<4).map { .frame($0, run: nil) })
  }

  @Test
  func `the frame the program selects is the chosen one and has the cursor`() {
    let trace = state(mixed, selected: 3)
    #expect(trace.chosen == 3)
    #expect(trace.cursor == .frame(3))
    #expect(trace.cursorPlace == 2)
  }

  @Test(arguments: [nil, 4, 99, -1] as [Int?])
  func `a selected number that is missing or past the list chooses the reader's first`(
    selected: Int?
  ) {
    let trace = state([library("a"), own("b"), own("c")], selected: selected)
    #expect(trace.chosen == 1)
    #expect(trace.cursor == .frame(1))
    #expect(trace.rows.first == .run(0, count: 1, isOpen: false))
  }

  @Test
  func `a trace of only library frames chooses the first and opens its run`() {
    let trace = state([library("a"), library("b")])
    #expect(trace.chosen == 0)
    #expect(
      trace.rows == [
        .run(0, count: 2, isOpen: true), .frame(0, run: 0), .frame(1, run: 0),
      ])
    #expect(trace.cursorPlace == 1)
  }

  @Test
  func `a selected library frame opens its run`() {
    let trace = state(mixed, selected: 2)
    #expect(trace.rows == unfolded)
    #expect(trace.cursorPlace == 3)
  }

  @Test
  func `a trace without frames has no rows, no choice and nothing for the keys`() {
    var trace = state([], selected: 0)
    #expect(trace.rows.isEmpty)
    #expect(trace.chosen == nil)
    #expect(trace.cursor == nil)
    #expect(trace.down() == .passed)
    #expect(trace.up() == .passed)
    #expect(trace.enter() == .passed)
    #expect(trace.space() == .passed)
    #expect(trace.right() == .passed)
    #expect(trace.left() == .passed)
    #expect(trace.home() == .handled())
    #expect(trace.end() == .handled())
    #expect(trace.click(row: 0) == .passed)
    #expect(trace.secondPress(row: nil) == .passed)
  }

  @Test
  func `a trace of one frame hands the arrows to the page`() {
    var trace = state([own("a")])
    #expect(trace.down() == .passed)
    #expect(trace.up() == .passed)
    #expect(trace.home() == .handled())
    #expect(trace.end() == .handled())
    #expect(trace.enter() == .handled([.activate(0)]))
  }
}

@Suite
struct StacktraceResetTests {
  @Test
  func `the same list sent again leaves an opened run open and the choice made`() {
    var trace = state(mixed)
    _ = trace.end()
    _ = trace.click(row: 1)
    trace.reconcile(with: stacktrace(mixed.map(\.self)))
    #expect(trace.rows == unfolded)
    #expect(trace.chosen == 3)
  }

  @Test
  func `a new list folds the runs a person opened`() {
    var trace = state(mixed)
    _ = trace.click(row: 1)
    trace.reconcile(with: stacktrace(mixed + [own("start")]))
    #expect(trace.rows == folded + [.frame(4, run: nil)])
  }

  @Test
  func `a new list opens the run that holds the chosen frame`() {
    var trace = state(mixed, selected: 2)
    trace.reconcile(with: stacktrace(mixed + [own("start")], selected: 2))
    #expect(trace.rows == unfolded + [.frame(4, run: nil)])
    #expect(trace.cursorPlace == 3)
  }

  @Test
  func `a person's choice covers selected through new lists`() {
    var trace = state(mixed, selected: 0)
    _ = trace.end()
    trace.reconcile(with: stacktrace(mixed + [own("start")], selected: 0))
    #expect(trace.chosen == 3)
    #expect(trace.cursor == .frame(3))
  }

  @Test
  func `a changed selected takes over from a person's choice and moves the cursor`() {
    var trace = state(mixed, selected: 0)
    _ = trace.end()
    trace.reconcile(with: stacktrace(mixed, selected: 2))
    #expect(trace.chosen == 2)
    #expect(trace.cursor == .frame(2))
    #expect(trace.rows == unfolded)
  }

  @Test
  func `a selected that is taken away chooses the reader's first again`() {
    var trace = state(mixed, selected: 3)
    trace.reconcile(with: stacktrace(mixed))
    #expect(trace.chosen == 0)
    #expect(trace.cursor == .frame(0))
  }

  @Test
  func `a changed selected moves a cursor that stands on a run`() {
    var trace = state(mixed)
    _ = trace.down()
    trace.reconcile(with: stacktrace(mixed, selected: 3))
    #expect(trace.cursor == .frame(3))
  }

  @Test
  func `the program answering with the person's choice moves nothing`() {
    var trace = state(mixed, selected: 0)
    _ = trace.click(row: 1)
    _ = trace.click(row: 3)
    _ = trace.click(row: 1)
    #expect(trace.rows == folded)
    let cursor = trace.cursor
    trace.reconcile(with: stacktrace(mixed, selected: 2))
    #expect(trace.rows == folded)
    #expect(trace.chosen == 2)
    #expect(trace.cursor == cursor)
  }

  @Test
  func `a late echo of an earlier choice does not move the choice back`() {
    let frames = [own("a"), own("b"), own("c")]
    var trace = state(frames, selected: 0)
    _ = trace.down()
    _ = trace.click(row: 2)
    trace.reconcile(with: stacktrace(frames, selected: 1))
    #expect(trace.chosen == 2)
    #expect(trace.cursor == .frame(2))
    trace.reconcile(with: stacktrace(frames, selected: 2))
    #expect(trace.chosen == 2)
    trace.reconcile(with: stacktrace(frames, selected: 0))
    #expect(trace.chosen == 0)
  }

  @Test(arguments: [false, true])
  func `a program that holds the latest choice leaves no echo to come`(isLater: Bool) {
    let frames = [own("a"), own("b"), own("c")]
    var trace = state(frames, selected: 0)
    _ = trace.down()
    if isLater {
      _ = trace.down()
    }
    _ = trace.up()
    // The program states the choice the person ended on, then one of its own.
    let held = isLater ? 1 : 0
    let own = isLater ? 2 : 1
    trace.reconcile(with: stacktrace(frames, selected: held))
    trace.reconcile(with: stacktrace(frames, selected: own))
    #expect(trace.chosen == own)
  }

  @Test
  func `a selected of the program's own forgets the choices still unanswered`() {
    let frames = [own("a"), own("b"), own("c"), own("d")]
    var trace = state(frames, selected: 0)
    _ = trace.down()
    _ = trace.down()
    trace.reconcile(with: stacktrace(frames, selected: 3))
    #expect(trace.chosen == 3)
    trace.reconcile(with: stacktrace(frames, selected: 1))
    #expect(trace.chosen == 1)
  }

  @Test
  func `a choice made while the program states no selected is not held against one`() {
    let frames = [own("a"), own("b"), own("c")]
    var choices = state(frames)
    _ = choices.down()
    _ = choices.down()
    // The program states a number the person passed: its own news, not a late answer.
    choices.reconcile(with: stacktrace(frames, selected: 1))
    #expect(choices.chosen == 1)
  }

  @Test
  func `a program that takes no select is never waited for`() {
    let frames = [own("a"), own("b"), own("c")]
    var choices = state(frames, selected: 0, hearsSelect: false)
    _ = choices.down()
    _ = choices.down()
    choices.reconcile(with: stacktrace(frames, selected: 1, hearsSelect: false))
    #expect(choices.chosen == 1)
  }

  @Test
  func `a driver's choice of a folded library frame opens its run`() {
    var trace = state(mixed)
    #expect(trace.select(2) == .handled([.select(2)]))
    #expect(trace.rows == unfolded)
    #expect(trace.cursor == .frame(2))
    #expect(trace.select(9) == .passed)
  }

  @Test
  func `code that arrives later leaves the runs as a person set them`() {
    var trace = state(mixed)
    _ = trace.click(row: 1)
    var frames = mixed
    frames[0] = frames[0].source(StackSource(["main()"]))
    frames[2] = frames[2].source(StackSource(["exec()"]))
    trace.reconcile(with: stacktrace(frames))
    #expect(trace.rows == unfolded)
    #expect(trace.rowsLaid == folded.count + unfolded.count)
  }

  @Test(arguments: [
    own("other"),
    StackFrame(function: "module", file: "app/other.py", line: 23, column: 18).library(
      false),
    StackFrame(function: "module", file: "app/draw.py", line: 24, column: 18).library(
      false),
    StackFrame(function: "module", file: "app/draw.py", line: 23, column: 19).library(
      false),
  ])
  func `a call that differs in function or place makes a new list`(last: StackFrame) {
    var trace = state(mixed)
    _ = trace.click(row: 1)
    trace.reconcile(with: stacktrace(mixed.dropLast() + [last]))
    #expect(trace.rows == folded)
  }

  @Test
  func `a frame that changes owner makes a new list`() {
    var trace = state(mixed)
    var frames = mixed
    frames[3] = frames[3].library()
    trace.reconcile(with: stacktrace(frames))
    #expect(
      trace.rows == [.frame(0, run: nil), .run(1, count: 3, isOpen: false)])
  }

  @Test
  func `a frame that starts to say it is the reader's own is the same call`() {
    let unsaid = [StackFrame(function: "main"), library("run")]
    var trace = state(unsaid)
    _ = trace.click(row: 1)
    trace.reconcile(with: stacktrace([unsaid[0].library(false), library("run")]))
    #expect(trace.rows.count == 3)
  }

  @Test
  func `a folded run opens again when the card turns split`() {
    var trace = state(mixed, selected: 2)
    _ = trace.click(row: 1)
    trace.reconcile(
      with: stacktrace(mixed, selected: 2))
    #expect(trace.rows == folded)
    trace.reconcile(
      with: stacktrace(mixed, selected: 2, style: .split))
    #expect(trace.rows == unfolded)
    #expect(trace.cursor == .run(1))
  }

  @Test
  func `a choice past the end of a new list gives way and does not come back`() {
    var trace = state(mixed, selected: 0)
    _ = trace.end()
    trace.reconcile(with: stacktrace([own("a"), own("b")], selected: 0))
    #expect(trace.chosen == 0)
    #expect(trace.cursor == .frame(0))
    trace.reconcile(with: stacktrace(mixed, selected: 0))
    #expect(trace.chosen == 0)
  }

  @Test
  func `a selected past the list is chosen once a new list reaches it`() {
    var trace = state([own("a")], selected: 3)
    #expect(trace.chosen == 0)
    trace.reconcile(with: stacktrace(mixed, selected: 3))
    #expect(trace.chosen == 3)
    #expect(trace.cursor == .frame(3))
  }

  @Test
  func `a run that closes with the cursor in it leaves the cursor on the run`() {
    var trace = state(mixed, selected: 2)
    _ = trace.click(row: 1)
    #expect(trace.rows == folded)
    #expect(trace.cursor == .run(1))
    #expect(trace.chosen == 2)
    _ = trace.enter()
    #expect(trace.cursor == .run(1))
  }

  @Test
  func `a cursor on a run a new list does not have goes to the nearest row`() {
    var trace = state(mixed)
    _ = trace.down()
    trace.reconcile(with: stacktrace([own("a"), own("b"), own("c")]))
    #expect(trace.cursor == .frame(1))
    #expect(trace.chosen == 0)
    #expect(trace.enter() == .handled([.select(1), .activate(1)]))
    #expect(trace.chosen == 1)
  }

  @Test
  func `a cursor past the end of a shorter list goes to its last row`() {
    var trace = state([own("a"), own("b"), own("c"), library("d")])
    _ = trace.end()
    trace.reconcile(with: stacktrace([own("a"), own("b")]))
    #expect(trace.cursor == .frame(1))
  }

  @Test
  func `plain lines put a cursor on a run on its first frame and folding opens none`() {
    var trace = state(mixed)
    _ = trace.down()
    trace.reconcile(with: stacktrace(mixed, style: .mono))
    #expect(trace.cursor == .frame(1))
    #expect(trace.cursorPlace == 1)
    trace.reconcile(with: stacktrace(mixed))
    #expect(trace.rows == folded)
    #expect(trace.cursor == .run(1))
  }

  @Test
  func `a library frame chosen in plain lines has its run open in the card`() {
    var trace = state(mixed, style: .mono)
    _ = trace.click(row: 2)
    trace.reconcile(with: stacktrace(mixed))
    #expect(trace.rows == unfolded)
    #expect(trace.cursor == .frame(2))
  }
}

@Suite
struct StacktraceKeyTests {
  @Test
  func `down and up move the cursor and choose a frame as they reach one`() {
    var trace = state(mixed)
    #expect(trace.down() == .handled())
    #expect(trace.cursor == .run(1))
    #expect(trace.chosen == 0)
    #expect(trace.down() == .handled([.select(3)]))
    #expect(trace.chosen == 3)
    #expect(trace.up() == .handled())
    #expect(trace.chosen == 3)
    #expect(trace.up() == .handled([.select(0)]))
    #expect(trace.chosen == 0)
  }

  @Test
  func `the keys back onto the chosen frame send nothing`() {
    var trace = state([own("a"), library("b"), own("c")], selected: 2)
    _ = trace.up()
    #expect(trace.down() == .handled())
    #expect(trace.cursor == .frame(2))
    _ = trace.up()
    #expect(trace.end() == .handled())
    #expect(trace.cursor == .frame(2))
  }

  @Test
  func `Home and End choose a frame a new list left under the cursor`() {
    var last = state([own("a"), library("b")])
    _ = last.down()
    last.reconcile(with: stacktrace([own("a"), own("b")]))
    #expect(last.end() == .handled([.select(1)]))

    var first = state([library("a"), own("b")], selected: 1)
    _ = first.up()
    first.reconcile(
      with: stacktrace([own("a"), own("b")], selected: 1))
    #expect(first.home() == .handled([.select(0)]))
  }

  @Test
  func `up on the first row and down on the last go on to the page`() {
    var trace = state(mixed)
    #expect(trace.up() == .passed)
    #expect(trace.cursor == .frame(0))
    _ = trace.end()
    #expect(trace.down() == .passed)
    #expect(trace.cursor == .frame(3))
  }

  @Test
  func `Home and End go to the first and last rows`() {
    var trace = state(mixed, selected: 2)
    #expect(trace.end() == .handled([.select(3)]))
    #expect(trace.cursor == .frame(3))
    #expect(trace.home() == .handled([.select(0)]))
    #expect(trace.cursor == .frame(0))
    #expect(trace.home() == .handled())
  }

  @Test
  func `End on a run puts the cursor there and keeps the chosen frame`() {
    var trace = state([own("a"), library("b")])
    #expect(trace.end() == .handled())
    #expect(trace.cursor == .run(1))
    #expect(trace.chosen == 0)
  }

  @Test
  func `Enter on a frame activates it`() {
    var trace = state(mixed, selected: 3)
    #expect(trace.enter() == .handled([.activate(3)]))
    #expect(trace.rows == folded)
  }

  @Test(arguments: [true, false])
  func `Enter and Space on a library run unfold it and fold it`(isEnter: Bool) {
    var trace = state(mixed)
    _ = trace.down()
    #expect((isEnter ? trace.enter() : trace.space()) == .handled())
    #expect(trace.rows == unfolded)
    #expect(trace.cursor == .run(1))
    #expect((isEnter ? trace.enter() : trace.space()) == .handled())
    #expect(trace.rows == folded)
    #expect(trace.chosen == 0)
  }

  @Test
  func `the right arrow unfolds a run and the left arrow folds it`() {
    var trace = state(mixed)
    _ = trace.down()
    #expect(trace.left() == .handled())
    #expect(trace.rows == folded)
    #expect(trace.right() == .handled())
    #expect(trace.right() == .handled())
    #expect(trace.rows == unfolded)
    #expect(trace.left() == .handled())
    #expect(trace.rows == folded)
  }

  @Test
  func `the left arrow on a frame inside a run goes to the run`() {
    var trace = state(mixed, selected: 2)
    #expect(trace.left() == .handled())
    #expect(trace.cursor == .run(1))
    #expect(trace.chosen == 2)
    #expect(trace.rows == unfolded)
  }

  @Test
  func `Space and the sideways arrows pass on a frame of the reader's own`() {
    var trace = state(mixed)
    #expect(trace.space() == .passed)
    #expect(trace.right() == .passed)
    #expect(trace.left() == .passed)
    #expect(trace.cursor == .frame(0))
  }

  @Test
  func `the right arrow passes on a frame inside a run`() {
    var trace = state(mixed, selected: 1)
    #expect(trace.right() == .passed)
    #expect(trace.space() == .passed)
  }

  @Test
  func `stacktrace copies the trace on c`() {
    var trace = StacktraceState()
    trace.reconcile(
      with: Stacktrace(
        StackError(type: "TypeError", message: "not subscriptable"),
        frames: mixed))
    #expect(
      trace.copy()
        == .handled([
          .copy(
            """
            TypeError: not subscriptable
                at main (app/draw.py:23:18)
                at run (/usr/lib/runpy.py:88:5)
                at exec (/usr/lib/runpy.py:88:5)
                at module (app/draw.py:23:18)
            """)
        ]))
  }

  @Test
  func `a copy says only what the program gave of the error and each place`() {
    var trace = StacktraceState()
    trace.reconcile(
      with: Stacktrace(
        StackError(message: "boom"),
        frames: [
          StackFrame(function: "", file: "a.py", line: 3),
          StackFrame(file: "b.py", column: 4),
          StackFrame(function: "c"),
        ]))
    #expect(
      trace.copy()
        == .handled([
          .copy(
            """
            boom
                at <anonymous> (a.py:3)
                at <anonymous> (b.py)
                at c
            """)
        ]))
  }

  @Test
  func `a copy without an error heads the frames with Error`() {
    #expect(state([]).copy() == .handled([.copy("Error")]))
  }

  @Test
  func `a changed error is copied though the frames stay`() {
    var trace = StacktraceState()
    trace.reconcile(
      with: stacktrace(mixed, error: StackError(type: "TypeError")))
    _ = trace.click(row: 1)
    trace.reconcile(
      with: stacktrace(mixed, error: StackError(type: "KeyError")))
    #expect(trace.rows == unfolded)
    guard case .copy(let text) = trace.copy().reports.first else {
      Issue.record("no copy")
      return
    }
    #expect(text.hasPrefix("KeyError\n    at main "))
  }

}

@Suite
struct StacktraceMouseTests {
  @Test
  func `a click on a frame chooses it and puts the cursor on it`() {
    var trace = state(mixed)
    #expect(trace.click(row: 2) == .handled([.select(3)]))
    #expect(trace.chosen == 3)
    #expect(trace.cursor == .frame(3))
  }

  @Test
  func `a click on the chosen frame sends select again`() {
    var trace = state(mixed)
    #expect(trace.click(row: 0) == .handled([.select(0)]))
  }

  @Test
  func
    `stacktrace sends one select and one activate for a double-click on the frame below the chosen one`()
  {
    var trace = state([own("a"), own("b"), own("c")])
    let first = trace.click(row: 1)
    // The code above has closed, and another row is under the pointer.
    let second = trace.secondPress(row: 2)
    #expect(first.reports + second.reports == [.select(1), .activate(1)])
    #expect(second.isHandled)
    #expect(trace.chosen == 1)
    #expect(trace.cursor == .frame(1))
  }

  @Test
  func `a second press over the code or a run goes to the frame the first chose`() {
    var trace = state(mixed)
    _ = trace.click(row: 2)
    #expect(trace.secondPress(row: nil) == .handled([.activate(3)]))
    #expect(trace.secondPress(row: 1) == .handled([.activate(3)]))
    #expect(trace.rows == folded)
  }

  @Test
  func `a double-click holds through a list that only adds code to the call`() {
    var trace = state(mixed)
    _ = trace.click(row: 2)
    var frames = mixed
    frames[3] = frames[3].source(StackSource(["draw()"]))
    trace.reconcile(with: stacktrace(frames, selected: 3))
    #expect(trace.secondPress(row: 0) == .handled([.activate(3)]))
  }

  @Test
  func `a second press forgets a call a new list no longer has`() {
    var trace = state(mixed)
    _ = trace.click(row: 2)
    trace.reconcile(with: stacktrace([own("a"), own("b")]))
    #expect(trace.secondPress(row: 1) == .handled([.select(1)]))
  }

  @Test
  func `a second press activates a call a longer list still has at its number`() {
    var trace = state(mixed)
    _ = trace.click(row: 2)
    trace.reconcile(with: stacktrace(mixed + [own("start")]))
    #expect(trace.secondPress(row: 0) == .handled([.activate(3)]))
  }

  @Test
  func `a second press after another call took the number is a click of its own`() {
    var trace = state(mixed)
    _ = trace.click(row: 2)
    trace.reconcile(with: stacktrace(mixed.dropLast() + [own("other")]))
    #expect(trace.secondPress(row: 0) == .handled([.select(0)]))
  }

  @Test
  func `a double-click on a library run is two clicks`() {
    var trace = state(mixed)
    _ = trace.click(row: 2)
    _ = trace.click(row: 1)
    #expect(trace.rows == unfolded)
    #expect(trace.secondPress(row: 1) == .handled())
    #expect(trace.rows == folded)
  }

  @Test
  func `a second press folds the run the first opened, whatever is under it by then`() {
    var trace = state(mixed)
    _ = trace.click(row: 1)

    // The pointer is on the call below the run by now.
    #expect(trace.secondPress(row: 4) == .handled())
    #expect(trace.rows == folded)
    #expect(trace.chosen == 0)
  }

  @Test
  func `a second press after another run took the number is a click of its own`() {
    var trace = state(mixed)
    _ = trace.click(row: 1)
    trace.reconcile(
      with: stacktrace([own("main"), library("glob"), library("exec"), own("module")]))

    #expect(trace.secondPress(row: 0) == .handled([.select(0)]))
    #expect(trace.rows == folded)
  }

  @Test
  func `a second press after a first press on the code chooses nothing`() {
    var trace = state(mixed)
    _ = trace.clickCode()

    #expect(trace.secondPress(row: 2) == .passed)
    #expect(trace.chosen == 0)
  }

  @Test
  func `a click on a library run unfolds it and folds it and leaves the choice`() {
    var trace = state(mixed)
    #expect(trace.click(row: 1) == .handled())
    #expect(trace.rows == unfolded)
    #expect(trace.chosen == 0)
    #expect(trace.cursor == .frame(0))
    #expect(trace.click(row: 1) == .handled())
    #expect(trace.rows == folded)
  }

  @Test
  func `a click on the code is left to the page and ends the first press`() {
    var trace = state(mixed)
    _ = trace.click(row: 2)
    let before = (trace.rows, trace.chosen, trace.cursor)
    #expect(trace.clickCode() == .passed)
    #expect(trace.secondPress(row: nil) == .passed)
    #expect((trace.rows, trace.chosen, trace.cursor) == before)
  }
}

@Suite(.timeLimit(.minutes(1)))
struct StacktraceSizeTests {
  @Test(arguments: [StacktraceStyle.frames, .split, .mono])
  func `a trace of hundreds of calls draws only the calls in sight`(
    style: StacktraceStyle
  ) {
    var calls = stacktrace((0..<500).map { own("call\($0)") }, style: style)
    calls.viewState.reconcile(with: calls)
    var environment = EnvironmentValues()
    environment.stacktraceStyle = style
    let layout = StacktraceLayout(trace: calls, width: 40, environment: environment)
    #expect(layout.height >= 500)
    // A window of twelve rows, scrolled into the middle of the calls.
    var buffer = Buffer(size: TerminalSize(columns: 40, rows: 12))
    var cursor: TerminalPosition?
    var drawn = 0
    withUnsafeMutablePointer(to: &buffer) { buffer in
      withUnsafeMutablePointer(to: &cursor) { cursor in
        Frame(buffer: buffer, cursorPosition: cursor)
          .withRenderRegion(
            in: Rect(column: 0, row: -250, columns: 40, rows: layout.height)
          ) { region in
            drawn = layout.draw(in: &region, isFocused: true)
          }
      }
    }
    #expect((1...12).contains(drawn))
  }

  @Test
  func `ten thousand frames are walked without laying the rows again`() {
    let frames = (0..<10_000).map { number in
      number.isMultiple(of: 2) ? own("own") : library("library")
    }
    var trace = state(frames)
    #expect(trace.rows.count == 10_000)
    var chosen = 0
    for _ in 1..<10_000 {
      chosen += trace.down().reports.count
    }
    #expect(chosen == 4_999)
    #expect(trace.cursor == .run(9_999))
    #expect(trace.rowsLaid == 10_000)
  }

  @Test
  func `a run of ten thousand frames opens once and is walked to its end`() {
    var trace = state([own("a")] + (0..<10_000).map { _ in library("b") })
    _ = trace.down()
    _ = trace.right()
    #expect(trace.rows.count == 10_002)
    for _ in 0..<10_000 {
      _ = trace.down()
    }
    #expect(trace.chosen == 10_000)
    #expect(trace.rowsLaid == 2 + 10_002)
    #expect(trace.left() == .handled())
    #expect(trace.left() == .handled())
    #expect(trace.rows.count == 2)
    #expect(trace.cursor == .run(1))
  }
}
