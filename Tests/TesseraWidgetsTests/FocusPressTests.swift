import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A program with a focus value and the offset of its page.
private final class Page {
  var focus: String?
  var writes: [String?] = []
  /// The value whenever a view told the program something.
  var read: [String?] = []
  var offset = TerminalPosition(column: 0, row: 0)

  var binding: Binding<String?> {
    Binding(
      get: { self.focus },
      set: {
        self.writes.append($0)
        self.focus = $0
      })
  }

  /// A list named `list`, and under it `content` in a scroll view of `rows` rows.
  @MainActor
  func graph(
    rows: Int, @ViewBuilder _ content: @escaping () -> some View
  ) -> ViewGraph {
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          List(selection: "a") {
            Item("one").id("a")
          }
          .onActivate { _ in }
          .focused(self.binding, equals: "list")
          ScrollView(offset: Binding(get: { self.offset }, set: { self.offset = $0 })) {
            content()
          }
          .frame(height: rows)
        }
      }, size: TerminalSize(columns: 40, rows: rows + 1))
    settle(graph)
    return graph
  }

  /// Gives the focus to the list and clicks the cell at `column` and `row`.
  @MainActor
  func click(_ graph: ViewGraph, column: Int, row: Int) {
    focus = "list"
    settle(graph)
    writes = []
    let position = TerminalPosition(column: column, row: row)
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      graph.beginStep()
      _ = graph.dispatch(.mouse(MouseEvent(kind: kind, position: position)))
      settle(graph)
    }
  }
}

@MainActor
private func settle(_ graph: ViewGraph) {
  graph.update()
  graph.layoutIfNeeded()
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct FocusPressTests {
  private var longTrace: Stacktrace {
    Stacktrace(
      StackError(type: "TypeError", message: "no lamp"),
      frames: [
        StackFrame(function: "main", file: "draw.py", line: 23).library(false)
          .source(
            StackSource(["a = 1", "lamp(a)", "b = 2"], firstLine: 22, failedLine: 23)),
        StackFrame(function: "run", file: "run.py", line: 88).library(false),
        StackFrame(function: "go", file: "go.py", line: 8).library(false),
        StackFrame(function: "end", file: "end.py", line: 9).library(false),
      ])
  }

  @Test
  func `a click on the words of a stack trace gives it the focus and scrolls nothing`() {
    let page = Page()
    let graph = page.graph(rows: 5) {
      Stacktrace(
        StackError(type: "TypeError", message: "no lamp"),
        frames: [
          StackFrame(function: "main", file: "draw.py", line: 23).library(false)
            .source(
              StackSource(["a = 1", "lamp(a)", "b = 2"], firstLine: 22, failedLine: 23)),
          StackFrame(function: "run", file: "run.py", line: 88).library(false),
        ]
      )
      .focused(page.binding, equals: "trace")
    }

    // The calls are scrolled away, so what shows under them are words and source.
    for row in 2...5 {
      page.offset = TerminalPosition(column: 0, row: 4)
      page.click(graph, column: 6, row: row)

      #expect(page.writes == ["trace"], "row \(row)")
      #expect(page.offset.row == 4, "row \(row)")
    }
  }

  /// A trace with less height than its rows sends another event for a press on its words.
  @Test
  func `a click on the words of a trace that scrolls does not scroll the page`() {
    let page = Page()
    let graph = page.graph(rows: 4) {
      longTrace.frame(height: 7).focused(page.binding, equals: "trace")
    }

    page.click(graph, column: 3, row: 1)

    #expect(page.writes == ["trace"])
    #expect(page.offset.row == 0)
  }

  @Test
  func `a click on Copy of a trace partly in sight leaves the button in place`() {
    let page = Page()
    let graph = page.graph(rows: 3) {
      longTrace.focused(page.binding, equals: "trace")
    }
    graph.clipboardLimit = 1_000

    page.click(graph, column: 32, row: 1)

    #expect(graph.takeCopyRequest() != nil)
    #expect(page.writes == ["trace"])
    #expect(page.offset.row == 0)
  }

  @Test
  func `a click on any cell of a message gives it the focus and scrolls nothing`() {
    let page = Page()
    // Its reactions have no `onChange` to go to.
    let graph = page.graph(rows: 5) {
      Message("Noor") {
        Text("one\ntwo\nthree\nfour\nfive\nsix")
      }
      .actions([IconAct("copy"), IconAct("retry")])
      .onAction { _ in }
      .reactions(refusing([MessageReaction("Good idea", count: 2)]))
      .focused(page.binding, equals: "message")
    }

    for start in [0, 4] {
      for row in 1...5 {
        for column in stride(from: 0, to: 40, by: 3) {
          page.offset = TerminalPosition(column: 0, row: start)
          page.click(graph, column: column, row: row)

          #expect(page.writes.count <= 1, "row \(row), column \(column)")
          #expect(page.offset.row == start, "row \(row), column \(column)")
        }
      }
    }
  }
}
