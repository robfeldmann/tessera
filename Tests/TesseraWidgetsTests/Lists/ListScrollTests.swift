import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A list in fewer rows than it has scrolls them itself.
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A list that does not fit` {
  @Test
  func `keeps the selected row in sight and draws its mark`() {
    let page = Page(count: 20)
    let graph = page.graph(rows: 6)
    #expect(graph.lines[0].contains("row 0"))
    #expect(graph.list["viewport"] == .integer(6))

    graph.press(.tab, .end)
    #expect(page.selection == 19)
    #expect(graph.lines[5].contains("row 19"))
    #expect(graph.lines[5].hasSuffix("█"))

    graph.press(.pageUp)
    #expect(page.selection == 13)
    graph.press(.home)
    #expect(page.selection == 0)
    #expect(graph.lines[0].contains("row 0"))
  }

  @Test
  func `scrolls under the wheel and leaves the selection`() {
    let page = Page(count: 20)
    let graph = page.graph(rows: 6)
    graph.send(wheel(.down))
    #expect(graph.lines[0].contains("row 3"))
    #expect(page.selection == 0)
  }

  @Test
  func `keeps the rows its layout gives it, and shows every row in more room`() {
    let page = Page(count: 8, selection: 7)
    let graph = page.graph(rows: 4)
    #expect(graph.lines[3].contains("row 7"))
    graph.resize(rows: 10)
    let shown = graph.lines
    #expect(shown[0].contains("row 0"))
    #expect(shown[7].contains("row 7"))
    #expect(!shown.joined().contains("█"))
  }

  @Test
  func `scrolls with the keys when nobody reads its rows`() {
    let graph = ListGraph(rows: 4) {
      List {
        ForEach(0..<10, id: \.self) { Item("row \($0)") }
      }
    }
    graph.press(.tab, .down)
    #expect(graph.lines[0].contains("row 1"))
    graph.press(.end)
    #expect(graph.lines[3].contains("row 9"))
    graph.press(.pageUp)
    #expect(graph.lines[0].contains("row 3"))
    #expect(graph.graph.keyDeclarations().map(\.declaration.label).contains("scroll"))
  }

  @Test
  func `shows the heading over its first row again`() {
    var selection: Int? = 0
    let graph = ListGraph(rows: 4) {
      List(selection: Binding(get: { selection }, set: { selection = $0 })) {
        Text("Quay")
        ForEach(0..<10, id: \.self) { Item("row \($0)") }
        Text("Tide out")
      }
    }
    graph.press(.tab, .end)
    #expect(graph.lines[3].contains("Tide out"))
    graph.press(.home)
    #expect(graph.lines[0].contains("Quay"))
  }

  @Test
  func `scrolls once inside a scroll view, which moves it`() {
    let page = Page(count: 200)
    let graph = ListGraph(rows: 6) { ScrollView { page.list } }
    #expect(graph.list["viewport"] == .integer(200))
    graph.press(.tab, .end)
    #expect(page.selection == 199)
    let shown = graph.lines
    #expect(shown[5].contains("row 199"))
    #expect(shown[0].contains("row 194"))
  }

  @Test(arguments: [Port.scrollView, .pane], [64, 65, 200])
  func `shows the row selected after another was scrolled out of sight`(
    port: Port, count: Int
  ) {
    let page = Page(count: count)
    let graph = ListGraph(rows: 6) { page.list(in: port) }
    graph.press(.tab, .down)
    #expect(page.selection == 1)
    for _ in 0..<8 {
      graph.send(wheel(.down))
    }
    #expect(!graph.lines.contains { $0.contains("row 2 ") })
    graph.press(.down)
    #expect(page.selection == 2)
    #expect(graph.lines.contains { $0.contains("row 2 ") })

    graph.press(.pageDown, .pageDown, .down)
    let selected = page.selection.map { "row \($0) " } ?? "none"
    #expect(graph.lines.contains { $0.contains(selected) })

    page.selection = 50
    graph.update()
    #expect(graph.lines.contains { $0.contains("row 50 ") })
  }

  @Test(arguments: [false, true])
  func `builds about the rows it shows, not those it holds`(inScrollView: Bool) {
    let page = Page(count: 10_000, selection: 5_000)
    let graph = ListGraph(rows: 10) { page.list(inScrollView: inScrollView) }
    graph.press(.tab)
    let built = page.built
    graph.press(.down)
    #expect(page.selection == 5_001)
    #expect(page.built - built < 100)
  }
}

private func wheel(_ direction: MouseScrollDirection) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: .scroll(direction), position: TerminalPosition(column: 2, row: 1)))
}

/// What scrolls a list that does not scroll itself.
enum Port {
  case pane, scrollView
}

/// A list of numbered rows whose selection the page holds, and how many rows it has built.
@MainActor
private final class Page {
  let count: Int
  var selection: Int?
  private(set) var built = 0

  var list: some View {
    List(selection: Binding(get: { self.selection }, set: { self.selection = $0 })) {
      ForEach(0..<count, id: \.self) { self.row($0) }
    }
  }

  init(count: Int, selection: Int? = 0) {
    self.count = count
    self.selection = selection
  }

  @ViewBuilder
  func list(inScrollView: Bool) -> some View {
    if inScrollView {
      ScrollView { list }
    } else {
      list
    }
  }

  @ViewBuilder
  func list(in port: Port) -> some View {
    switch port {
    case .scrollView: ScrollView { list }
    case .pane:
      SplitView(panes: .constant([SplitViewPane(id: "rows", sizing: .init(ideal: 6))])) {
        list
      }
    }
  }

  func graph(rows: Int) -> ListGraph<some View> {
    ListGraph(rows: rows) { self.list }
  }

  private func row(_ number: Int) -> Item {
    built += 1
    return Item("row \(number)")
  }
}
