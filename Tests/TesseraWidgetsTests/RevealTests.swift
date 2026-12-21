import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

// MARK: - Fixtures

/// A page that holds, under `lead` lines of text, a list of `rows` rows the program
/// chooses from, in a scroll view `inner` rows tall when given, and `tail` lines of text
/// under it. A list of one row heads the page when `leadList`.
@MainActor
private final class PageApp: @MainActor Application {
  var selection: String? = "r0"
  var leadList = false
  var lead = 0
  var rows = 6
  var inner: Int?
  var tail = 0

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        if leadList {
          List(selection: "h") { Item("head").id("h") }
        }
        if lead > 0 {
          Text(lines(lead))
        }
        if let inner {
          ScrollView { list }
            .scrollIndicators(.hidden)
            .frame(height: inner)
        } else {
          list
        }
        if tail > 0 {
          Text(lines(tail))
        }
      }
    }
    .scrollIndicators(.hidden)
  }

  private var list: some View {
    List(selection: selection) {
      ForEach(0..<rows, id: \.self) { Item("row \($0)").id("r\($0)") }
    }
    .onSelect { self.selection = $0 }
  }

  private func lines(_ count: Int) -> String {
    (0..<count).map { "line \($0)" }.joined(separator: "\n")
  }

  func apply(_: InputEvent) {}
}

@MainActor
private func graph(
  of app: some Application, columns: Int = 20, rows: Int
) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func step(_ app: some Application, _ graph: ViewGraph, _ event: InputEvent) {
  Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
  graph.layoutIfNeeded()
}

@MainActor
private func press(_ app: some Application, _ graph: ViewGraph, _ code: KeyCode) {
  step(app, graph, .key(Key(code: code)))
}

/// A turn of the wheel over the cell at `column` and `row`.
@MainActor
private func turn(
  _ app: some Application, _ graph: ViewGraph, _ direction: MouseScrollDirection,
  at column: Int, _ row: Int
) {
  step(
    app, graph,
    .mouse(
      MouseEvent(
        kind: .scroll(direction), position: TerminalPosition(column: column, row: row))))
}

/// The rows each scroll view of `graph` is scrolled by, the outermost first.
@MainActor
private func scrolls(in graph: ViewGraph) -> [Int] {
  graph.layoutIfNeeded()
  return graph.diagnostics.nodes
    .filter { $0.viewType.hasPrefix("TesseraWidgets.ScrollView<") }
    .compactMap { node in
      guard case .integer(let row)? = node.viewState["scroll"] else {
        return nil
      }
      return row
    }
}

/// The identities of the lists of `graph`, in document order.
@MainActor
private func lists(in graph: ViewGraph) -> [NodeIdentity] {
  graph.diagnostics.nodes.filter { $0.viewType.hasPrefix("TesseraWidgets.List<") }
    .map(\.identity)
}

// MARK: - Tests

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Focus brings what it shows into sight` {
  @Test
  func `focus that lands on a view partly out of sight moves the page to show it whole`()
  {
    let app = PageApp()
    app.leadList = true
    app.lead = 2
    app.rows = 4
    app.tail = 2
    let graph = graph(of: app, rows: 4)
    let elsewhere = graph.focusedIdentity
    let before = scrolls(in: graph)

    press(app, graph, .tab)

    #expect(elsewhere == lists(in: graph).first)
    #expect(before == [0])
    #expect(graph.focusedIdentity == lists(in: graph).last)
    #expect(scrolls(in: graph) == [3])
  }

  @Test
  func `a view larger than the viewport shows from its first row`() {
    let app = PageApp()
    app.lead = 2
    app.rows = 6
    let graph = graph(of: app, rows: 3)

    #expect(graph.focusedIdentity == lists(in: graph).last)
    #expect(scrolls(in: graph) == [2])
  }

  @Test
  func `a move of the chosen row brings it into sight through two scroll views at once`()
  {
    let app = PageApp()
    app.leadList = true
    app.lead = 2
    app.inner = 2
    app.tail = 2
    let graph = graph(of: app, rows: 3)
    turn(app, graph, .down, at: 10, 2)
    turn(app, graph, .down, at: 10, 1)
    press(app, graph, .tab)
    let focused = graph.focusedIdentity
    turn(app, graph, .down, at: 0, 1)
    turn(app, graph, .down, at: 0, 1)
    turn(app, graph, .up, at: 10, 0)
    turn(app, graph, .up, at: 10, 0)
    let wheeled = scrolls(in: graph)

    press(app, graph, .down)

    #expect(focused == lists(in: graph).last)
    #expect(wheeled == [0, 2])
    #expect(app.selection == "r1")
    #expect(scrolls(in: graph) == [1, 1])
  }

  @Test
  func `a resize that hides the focused view moves the page to show it again`() {
    let app = PageApp()
    app.lead = 3
    app.rows = 1
    let graph = graph(of: app, rows: 5)
    let focused = graph.focusedIdentity

    step(app, graph, .resize(TerminalSize(columns: 20, rows: 3)))

    #expect(focused == lists(in: graph).first)
    #expect(graph.focusedIdentity == focused)
    #expect(scrolls(in: graph) == [1])
  }

  @Test
  func `a resize after the wheel moved the page leaves the focused view out of sight`() {
    let app = PageApp()
    app.lead = 3
    app.rows = 1
    app.tail = 4
    let graph = graph(of: app, rows: 5)
    turn(app, graph, .down, at: 10, 0)
    let wheeled = scrolls(in: graph)

    step(app, graph, .resize(TerminalSize(columns: 20, rows: 2)))

    #expect(wheeled == [1])
    #expect(graph.focusedIdentity == lists(in: graph).first)
    #expect(scrolls(in: graph) == [1])
  }

  @Test
  func `default focus passes over a list the user scrolled into sight`() {
    let app = PageApp()
    app.lead = 3
    app.rows = 3
    let graph = graph(of: app, rows: 3)
    let hidden = graph.focusedIdentity
    for _ in 0..<3 {
      turn(app, graph, .down, at: 10, 0)
    }
    let scrolled = graph.focusedIdentity
    let shown = scrolls(in: graph)

    press(app, graph, .tab)

    #expect(hidden == nil)
    #expect(shown == [3])
    #expect(scrolled == nil)
    #expect(graph.focusedIdentity == lists(in: graph).last)
  }
}
