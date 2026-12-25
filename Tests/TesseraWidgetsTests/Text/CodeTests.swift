import Observation
import Synchronization
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor private let failing = DrawFile.excerpt(17...25)

/// The whole file in less height than it has rows, from line 17, line 5 marked too.
@MainActor
private func wholeFile() -> Code {
  Code(DrawFile.source(Array(1...DrawFile.lines.count)))
    .language("py")
    .numbers()
    .marks([CodeMark(line: 5, tone: .warning), CodeMark(line: 23, tone: .error)])
    .top(.constant(17))
}

/// A turn of the wheel over a line of a block.
private func wheel(_ direction: MouseScrollDirection) -> InputEvent {
  .mouse(
    MouseEvent(kind: .scroll(direction), position: TerminalPosition(column: 8, row: 1)))
}

/// The end of a click of the left button.
private func release(column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: .release(.left), position: TerminalPosition(column: column, row: row)))
}

/// A code block in a graph, driven event by event.
@MainActor
private final class Session {
  let graph: ViewGraph

  /// How far the lines are moved to the left.
  var sideways: DescriptionValue? {
    node?.viewState["sideways"]
  }

  /// The number of the first line in view.
  var top: DescriptionValue? {
    node?.viewState["top"]
  }

  private var node: NodeDiagnostics? {
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "code" }
  }

  init(columns: Int = 40, rows: Int = 12, _ root: @escaping @MainActor () -> some View) {
    graph = ViewGraph(root: root, size: TerminalSize(columns: columns, rows: rows))
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ event: InputEvent) -> EventDisposition {
    let disposition = graph.dispatch(event)
    graph.layoutIfNeeded()
    return disposition
  }
}

/// What a program holds and hears.
@MainActor
@Observable
private final class Program {
  var top = 1
  var folds: [String] = []
}

/// A highlighter that counts what it is asked.
private struct CountingHighlighter: SyntaxHighlighter {
  final class Count: Sendable {
    let asked = Mutex(0)
  }

  let count = Count()

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.count === rhs.count
  }

  func tokens(for source: String, language: String) -> [SyntaxToken] {
    count.asked.withLock { $0 += 1 }
    return []
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Code kind` {
  @Test
  func `right and l move a wide line a column, left and h move it back`() {
    let session = Session { failing }

    #expect(session.send(listKey(.right)) == .handled)
    #expect(session.send(listKey("l")) == .handled)
    #expect(session.sideways == .integer(2))
    #expect(session.send(listKey(.left)) == .handled)
    #expect(session.send(listKey("h")) == .handled)
    #expect(session.sideways == .integer(0))
  }

  @Test
  func `a key at either edge goes on to the views around the block`() {
    let session = Session { failing }

    #expect(session.send(listKey(.left)) == .ignored)
    // The longest line has 62 cells and there are 35.
    for _ in 0..<27 {
      #expect(session.send(listKey(.right)) == .handled)
    }
    #expect(session.send(listKey("l")) == .ignored)
    #expect(session.sideways == .integer(27))
  }

  @Test
  func `the wheel turned sideways moves the lines and stops at the edge`() {
    let session = Session { failing }

    #expect(session.send(wheel(.left)) == .ignored)
    #expect(session.send(wheel(.right)) == .handled)
    #expect(session.sideways == .integer(1))
  }

  @Test
  func `only a block with somewhere to scroll takes the focus`() {
    func focusStops(_ code: Code, columns: Int = 40, rows: Int = 12) -> Int {
      Session(columns: columns, rows: rows) { code }.graph.focusOrder.count
    }

    #expect(focusStops(failing) == 1)
    #expect(focusStops(failing, columns: 80) == 0)
    #expect(focusStops(failing, columns: 80, rows: 6) == 1)
    #expect(focusStops(failing.wrap(), rows: 20) == 0)
    #expect(focusStops(failing.scrollsSideways(false)) == 0)
    #expect(focusStops(failing.copyable(), columns: 80) == 0)
  }

  @Test
  func `a block that may not scroll sideways gives the bar no row`() {
    func rows(_ code: Code) -> DescriptionValue? {
      let session = Session { VStack { code } }
      return session.graph.diagnostics.nodes
        .first { $0.viewDescription?.role == "code" }
        .map { .integer($0.frame.size.rows) }
    }

    #expect(rows(failing) == .integer(10))
    #expect(rows(failing.scrollsSideways(false)) == .integer(9))
  }

  @Test(arguments: [
    [listKey("c")],
    [listClick(column: 34, row: 0), release(column: 34, row: 0)],
  ])
  func `copying takes the exact source, hidden lines and tabs too`(
    _ events: [InputEvent]
  ) {
    let source = "if tide:\n\tsave(name)\n\tlamp(colour)\n\nmain()\n"
    let session = Session {
      Code(source).numbers().copyable().preview(lines: 3)
        .folds([CodeFold(from: 2, to: 3)])
        .frame(width: 40, height: 12, alignment: .topLeading)
    }

    for event in events {
      session.send(event)
    }

    #expect(session.graph.takeCopyRequest()?.text == source)
  }

  @Test
  func `c copies the block that has the focus, not the first on the page`() {
    let first = "one\ntwo\nthree\nfour\nfive\nsix"
    let second = "uno\ndos\ntres\ncuatro\ncinco\nseis"
    let session = Session(columns: 40, rows: 10) {
      VStack(spacing: 0) {
        Code(first).copyable().frame(width: 40, height: 5)
        Code(second).copyable().frame(width: 40, height: 5)
      }
    }

    session.send(listKey(.tab))
    session.send(listKey("c"))

    #expect(session.graph.takeCopyRequest()?.text == second)
  }

  @Test
  func `a block that is not copyable leaves c to others`() {
    let session = Session { failing }

    #expect(session.send(listKey("c")) == .ignored)
    #expect(session.graph.takeCopyRequest() == nil)
  }

  @Test
  func `scrolling changes the program's top and a new top scrolls the block`() {
    let program = Program()
    let session = Session(columns: 80, rows: 8) {
      wholeFile().top(Binding(get: { program.top }, set: { program.top = $0 }))
    }

    session.send(listKey("j"))
    #expect(program.top == 2)
    program.top = 17
    session.graph.update()
    session.graph.layoutIfNeeded()
    #expect(session.top == .integer(17))
    session.send(listKey("k"))
    #expect(program.top == 16)
    session.send(listKey("G"))
    #expect(session.send(listKey(.down)) == .ignored)
    #expect(program.top == 24)
  }

  @Test
  func `a press on a fold's row opens it and tells the program`() {
    let program = Program()
    let session = Session(columns: 80) {
      failing.folds([CodeFold(from: 18, to: 20)]).onFold { fold, isOpen in
        program.folds.append("\(fold.from) \(isOpen)")
      }
    }

    session.send(listClick(column: 8, row: 1))
    session.send(listClick(column: 8, row: 1))

    #expect(program.folds == ["18 true", "18 false"])
  }

  @Test
  func `the highlighter is asked once for a source however far it scrolls`() {
    let highlighter = CountingHighlighter()
    let session = Session(rows: 6) {
      failing.syntaxHighlighter(highlighter)
    }

    for key in [listKey("j"), listKey("l"), listKey(.pageDown)] {
      session.send(key)
    }

    #expect(highlighter.count.asked.withLock { $0 } == 1)
  }
}
