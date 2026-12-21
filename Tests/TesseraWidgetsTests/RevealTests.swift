import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

// MARK: - Fixtures

/// A page that holds, under `lead` lines of text, a list of `rows` rows the program
/// chooses from when `showsList`, in a scroll view `inner` rows tall when given, and `tail` lines of text
/// under it. A list of one row heads the page when `leadList`. The page scrolls sideways
/// when `horizontal`, keeps its offset in the program's `offset` when given, and tells
/// the program the row it is scrolled by when `reports`; a key legend follows it when
/// `legend`.
@MainActor
private final class PageApp: @MainActor Application {
  var selection: String? = "r0"
  var leadList = false
  var lead = 0
  var rows = 6
  var showsList = true
  /// The rows the program added above the first of `rows`.
  var added = 0
  /// The most rows the list shows, scrolling its own rows past them.
  var cap: Int?
  var wide = false
  /// Whether a list of one other row takes the place of the list of `rows`.
  var replaced = false
  var inner: Int?
  var tail = 0
  var horizontal = false
  var offset: TerminalPosition?
  var reports = false
  var reportedRow: Int?
  /// How many times the program was told the row the page is scrolled by.
  var timesTold = 0
  var legend = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if reports {
        page.onScrollGeometryChange(for: [Int].self) {
          [$0.contentOffset.row, $0.containerSize.rows]
        } action: { _, geometry in
          self.reportedRow = geometry[0]
          self.timesTold += 1
        }
      } else {
        page
      }
      if legend {
        KeyLegend()
      }
    }
  }

  @ViewBuilder private var page: some View {
    let axes: Axis.Set = horizontal ? .horizontal : .vertical
    if offset != nil {
      ScrollView(
        axes,
        offset: Binding(
          get: { self.offset ?? TerminalPosition(column: 0, row: 0) },
          set: { self.offset = $0 })
      ) {
        content
      }
      .scrollIndicators(.hidden)
    } else {
      ScrollView(axes) { content }
        .scrollIndicators(.hidden)
    }
  }

  private var content: some View {
    VStack(alignment: .leading, spacing: 0) {
      if leadList {
        List(selection: "h") { Item("head").id("h") }
      }
      if lead > 0 {
        Text(lines(lead))
      }
      if !showsList {
        EmptyView()
      } else if let inner {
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

  @ViewBuilder private var list: some View {
    if replaced {
      List(selection: "x") { Item("other").id("x") }
        .id("replaced")
    } else {
      List(selection: selection) {
        ForEach(0..<added, id: \.self) { Item("added \($0)").id("a\($0)") }
        ForEach(0..<rows, id: \.self) {
          Item(self.wide ? "row \($0) \(String(repeating: "x", count: 30))" : "row \($0)")
            .id("r\($0)")
        }
      }
      .max(cap.map { .lines($0) })
      .onSelect { self.selection = $0 }
    }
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
  offsets(in: graph, "scroll")
}

/// The columns each scroll view of `graph` is scrolled by, the outermost first.
@MainActor
private func scrolledColumns(in graph: ViewGraph) -> [Int] {
  offsets(in: graph, "scrollColumns")
}

@MainActor
private func offsets(in graph: ViewGraph, _ key: String) -> [Int] {
  graph.layoutIfNeeded()
  return graph.diagnostics.nodes
    .filter { $0.viewType.hasPrefix("TesseraWidgets.ScrollView<") }
    .compactMap { node in
      guard case .integer(let offset)? = node.viewState[key] else {
        return nil
      }
      return offset
    }
}

/// A press and release of the left button on the cell at `column` and `row`.
@MainActor
private func click(
  _ app: some Application, _ graph: ViewGraph, at column: Int, _ row: Int
) {
  let position = TerminalPosition(column: column, row: row)
  step(app, graph, .mouse(MouseEvent(kind: .press(.left), position: position)))
  step(app, graph, .mouse(MouseEvent(kind: .release(.left), position: position)))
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
  func `a view larger than the viewport with no chosen row shows from its first row`() {
    let app = PageApp()
    app.selection = nil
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
  func `a resize the page reveals after is told to the program once, as drawn`() {
    let app = PageApp()
    app.lead = 3
    app.rows = 1
    app.reports = true
    let graph = graph(of: app, rows: 5)
    let told = app.timesTold

    step(app, graph, .resize(TerminalSize(columns: 20, rows: 3)))

    #expect(scrolls(in: graph) == [1])
    #expect(app.reportedRow == 1)
    #expect(app.timesTold - told == 1)
  }

  @Test(arguments: [20, 30])
  func `a resize after the wheel moved the page leaves the focused view out of sight`(
    columns: Int
  ) {
    let app = PageApp()
    app.lead = 3
    app.rows = 1
    app.tail = 4
    let graph = graph(of: app, rows: 5)
    turn(app, graph, .down, at: 10, 0)
    let wheeled = scrolls(in: graph)

    step(app, graph, .resize(TerminalSize(columns: columns, rows: 2)))

    #expect(wheeled == [1])
    #expect(graph.focusedIdentity == lists(in: graph).first)
    #expect(scrolls(in: graph) == [1])
  }

  @Test
  func `a row added above the chosen one leaves the page where the user put it`() {
    let app = PageApp()
    app.rows = 3
    app.tail = 8
    let graph = graph(of: app, rows: 4)
    let focused = graph.focusedIdentity
    for _ in 0..<4 {
      turn(app, graph, .down, at: 10, 0)
    }
    let wheeled = scrolls(in: graph)

    app.added = 1
    graph.update()
    graph.layoutIfNeeded()

    #expect(focused == lists(in: graph).first)
    #expect(wheeled == [4])
    #expect(graph.focusedIdentity == focused)
    #expect(app.selection == "r0")
    #expect(scrolls(in: graph) == [4])
  }

  @Test
  func `a turn of the wheel that moves the list's own rows moves no page`() {
    let app = PageApp()
    app.lead = 2
    app.rows = 10
    app.cap = 3
    app.tail = 2
    app.offset = TerminalPosition(column: 0, row: 0)
    let graph = graph(of: app, rows: 4)
    let revealed = scrolls(in: graph)
    app.offset = TerminalPosition(column: 0, row: 0)
    graph.update()
    graph.layoutIfNeeded()
    let moved = scrolls(in: graph)

    turn(app, graph, .down, at: 2, 2)

    #expect(revealed == [1])
    #expect(moved == [0])
    #expect(graph.focusedIdentity == lists(in: graph).first)
    #expect(scrolls(in: graph) == [0])
  }

  @Test
  func
    `a resize that hides the view a Tab revealed after the wheel moves the page again`()
  {
    let app = PageApp()
    app.leadList = true
    app.lead = 2
    app.rows = 2
    app.selection = "r1"
    app.tail = 2
    let graph = graph(of: app, rows: 4)
    turn(app, graph, .down, at: 10, 0)
    turn(app, graph, .up, at: 10, 0)
    let wheeled = scrolls(in: graph)
    press(app, graph, .tab)
    let revealed = scrolls(in: graph)

    step(app, graph, .resize(TerminalSize(columns: 20, rows: 3)))

    #expect(wheeled == [0])
    #expect(revealed == [1])
    #expect(graph.focusedIdentity == lists(in: graph).last)
    #expect(scrolls(in: graph) == [2])
  }

  @Test
  func `landing on a row in an inner scroll view counts the move that showed the view`() {
    let app = PageApp()
    app.leadList = true
    app.lead = 1
    app.inner = 2
    app.selection = "r4"
    app.tail = 2
    let graph = graph(of: app, rows: 3)

    press(app, graph, .tab)

    #expect(graph.focusedIdentity == lists(in: graph).last)
    #expect(scrolls(in: graph) == [1, 3])
  }

  @Test
  func `a key that moves the chosen row keeps the columns the user scrolled to`() {
    let app = PageApp()
    app.horizontal = true
    app.wide = true
    app.rows = 3
    let graph = graph(of: app, columns: 10, rows: 5)
    turn(app, graph, .right, at: 5, 0)
    turn(app, graph, .right, at: 5, 0)
    let scrolled = scrolledColumns(in: graph)

    press(app, graph, .down)

    #expect(scrolled.first.map { $0 > 0 } == true)
    #expect(app.selection == "r1")
    #expect(scrolledColumns(in: graph) == scrolled)
  }

  @Test
  func `a click on a row of a tall list leaves the page where it is`() {
    let app = PageApp()
    app.leadList = true
    app.lead = 2
    app.rows = 10
    let graph = graph(of: app, rows: 5)
    for _ in 0..<5 {
      turn(app, graph, .down, at: 10, 0)
    }
    let wheeled = scrolls(in: graph)
    let focused = graph.focusedIdentity

    click(app, graph, at: 2, 2)

    #expect(focused == lists(in: graph).first)
    #expect(graph.focusedIdentity == lists(in: graph).last)
    #expect(scrolls(in: graph) == wheeled)
  }

  @Test(arguments: [false, true])
  func `the program is told the offset the reveal drew`(legend: Bool) {
    let app = PageApp()
    app.leadList = true
    app.lead = 2
    app.rows = 4
    app.tail = 2
    app.reports = true
    app.legend = legend
    let graph = graph(of: app, rows: 5)
    let told = app.timesTold

    press(app, graph, .tab)

    #expect(graph.focusedIdentity == lists(in: graph).last)
    #expect(graph.statistics.unreportedScrollGeometries == 0)
    #expect(app.reportedRow.map { [$0] } == scrolls(in: graph))
    #expect(scrolls(in: graph) != [0])
    #expect(app.timesTold - told == 1)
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

  @Test
  func `a list the program adds in sight after the wheel takes focus`() {
    let app = PageApp()
    app.showsList = false
    app.lead = 1
    app.rows = 1
    app.tail = 6
    let graph = graph(of: app, rows: 3)
    let empty = graph.focusedIdentity
    turn(app, graph, .down, at: 10, 0)
    let shown = scrolls(in: graph)

    app.showsList = true
    graph.update()
    graph.layoutIfNeeded()

    #expect(empty == nil)
    #expect(shown == [1])
    #expect(scrolls(in: graph) == [1])
    #expect(graph.focusedIdentity == lists(in: graph).first)
  }

  @Test
  func `focus returns to the default when the focused list goes, after the wheel`() {
    let app = PageApp()
    app.lead = 2
    app.rows = 2
    app.tail = 6
    let graph = graph(of: app, rows: 5)
    let first = graph.focusedIdentity
    turn(app, graph, .down, at: 10, 0)
    turn(app, graph, .up, at: 10, 0)
    let wheeled = graph.focusedIdentity

    app.replaced = true
    graph.update()
    graph.layoutIfNeeded()

    #expect(first != nil)
    #expect(wheeled == first)
    #expect(graph.focusedIdentity == lists(in: graph).first)
    #expect(graph.focusedIdentity != first)
  }

  @Test
  func `default focus on a list partly out of sight is told to the program once`() {
    let app = PageApp()
    app.leadList = true
    app.lead = 3
    app.rows = 4
    app.reports = true
    app.legend = true
    let graph = graph(of: app, rows: 6)
    let first = graph.focusedIdentity
    let told = app.timesTold

    app.leadList = false
    graph.update()
    graph.layoutIfNeeded()

    #expect(first != nil)
    #expect(graph.focusedIdentity == lists(in: graph).first)
    #expect(scrolls(in: graph) != [0])
    #expect(app.reportedRow.map { [$0] } == scrolls(in: graph))
    #expect(app.timesTold - told == 1)
    #expect(graph.statistics.unreportedScrollGeometries == 0)
  }

  @Test
  func `a page that stops overflowing gives default focus again`() {
    let app = PageApp()
    app.lead = 3
    app.rows = 3
    let graph = graph(of: app, rows: 3)
    for _ in 0..<3 {
      turn(app, graph, .down, at: 10, 0)
    }
    let scrolled = graph.focusedIdentity

    app.lead = 0
    graph.update()
    graph.layoutIfNeeded()

    #expect(scrolled == nil)
    #expect(scrolls(in: graph) == [0])
    #expect(graph.focusedIdentity == lists(in: graph).first)
  }
}
