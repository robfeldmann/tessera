import Observation
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Observable
@MainActor
private final class Page: @MainActor Application {
  var style = OverlayStyle.automatic
  var closes = 0
  var presses: [String] = []
  var owner = ""
  var service = ""

  var body: some View { drawer(self) }

  func apply(_ event: InputEvent) {}
}

/// A drawer along the bottom edge, which stays in the tree once a person has closed it.
@MainActor
private func drawer(_ page: Page) -> some View {
  Overlay("Logs", side: .bottom) {
    Input(text: Binding(get: { page.owner }, set: { page.owner = $0 }))
    Input(text: Binding(get: { page.service }, set: { page.service = $0 }))
    Button("Export") { page.presses.append("export") }
  }
  .modal()
  .onDismiss { page.closes += 1 }
  .overlayStyle(page.style)
}

@MainActor
private func open(_ page: Page, columns: Int) -> ViewGraph {
  let graph = ViewGraph(
    root: { page.body }, size: TerminalSize(columns: columns, rows: 12))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func send(_ events: InputEvent..., to page: Page, graph: ViewGraph) {
  for event in events {
    Step.run(page, graph: graph, event: event, isolation: MainActor.shared)
  }
}

private func key(_ code: KeyCode) -> InputEvent {
  .key(Key(code: code))
}

@MainActor
private func click(column: Int, row: Int, on page: Page, graph: ViewGraph) {
  let position = TerminalPosition(column: column, row: row)
  send(
    .mouse(MouseEvent(kind: .press(.left), position: position)),
    .mouse(MouseEvent(kind: .release(.left), position: position)), to: page, graph: graph)
}

@MainActor
private func lines(_ graph: ViewGraph, columns: Int) -> [String] {
  drawnText(of: graph, columns: columns, rows: 12)
    .split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
}

@MainActor
@Suite
struct `Overlay styles` {
  @Test
  func `a style reaches the overlays opened under it, and the nearest one wins`() {
    let view = VStack {
      Overlay("Outer") {
        Overlay("Inherits") { Text("a") }
        Overlay("Restored") { Text("b") }.overlayStyle(.automatic)
        Overlay("Own") { Text("c") }.overlayStyle(.edge)
      }
      .overlayStyle(.inset)
      Overlay("Unstyled") { Text("d") }
    }

    let graph = ViewGraph(root: { view }, size: TerminalSize(columns: 60, rows: 24))
    graph.layoutIfNeeded()
    var sent: [String: DescriptionValue] = [:]
    for description in graph.diagnostics.nodes.compactMap(\.viewDescription)
    where description.role == "overlay" {
      guard case .spans(let head) = description.props["head"] else { continue }
      sent[head.map(\.content).joined()] = description.props["variant"] ?? .name("")
    }

    #expect(
      sent == [
        "Outer": .name("inset"), "Inherits": .name("inset"), "Restored": .name(""),
        "Own": .name("edge"), "Unstyled": .name(""),
      ])
  }

  @Test(arguments: [
    (OverlayStyle.automatic, String?.none), (.edge, "edge"), (.inset, "inset"),
  ])
  func `an overlay is drawn in the look it is sent as`(
    style: OverlayStyle, sent: String?
  ) {
    let page = Page()
    page.style = style
    #expect(
      sentLooks(of: "overlay", in: drawer(page)) == [sent.map { .name($0) }])

    for columns in [80, 40] {
      let drawn = lines(open(page, columns: columns), columns: columns)
      // An inset drawer is a ringed card, and any other is a rule across the window.
      let head = drawn.first { $0.contains("Logs") }
      #expect(head?.contains("╭") == (style == .inset))
    }
  }

  @Test(arguments: [OverlayStyle.automatic, .inset], [80, 40])
  func `a press and a key land on the overlay where its look draws it`(
    style: OverlayStyle, columns: Int
  ) throws {
    let page = Page()
    page.style = style
    let graph = open(page, columns: columns)
    let drawn = lines(graph, columns: columns)
    let head = try #require(drawn.firstIndex { $0.contains("Logs") })
    let body = try #require(drawn.firstIndex { $0.contains("Export") })
    let export = try #require(Array(drawn[body]).firstIndex(of: "E"))

    click(column: export, row: body, on: page, graph: graph)
    #expect(page.presses == ["export"])
    #expect(page.closes == 0)

    // The window's first column is a docked drawer's own. An inset one leaves it clear
    // of itself while the window has the room.
    let isOutside = style == .inset && columns > 60
    click(column: 0, row: head, on: page, graph: graph)
    #expect(page.closes == (isOutside ? 1 : 0))

    if !isOutside {
      let esc = try #require(drawn[head].range(of: "esc"))
      let column = drawn[head].distance(
        from: drawn[head].startIndex, to: esc.lowerBound)
      click(column: column, row: head, on: page, graph: graph)
      #expect(page.closes == 1)
    }

    let second = Page()
    second.style = style
    send(key(.escape), to: second, graph: open(second, columns: columns))
    #expect(second.closes == 1)
  }

  @Test
  func `a style that changes keeps the focus and what a person closed`() {
    let page = Page()
    let graph = open(page, columns: 60)
    send(key(.tab), to: page, graph: graph)
    let focused = graph.focusedIdentity

    for style in [OverlayStyle.inset, .edge, .automatic, .inset] {
      page.style = style
      graph.update()
      graph.layoutIfNeeded()
      #expect(graph.focusedIdentity == focused)
    }
    send(key(.character("x")), to: page, graph: graph)
    #expect(page.service == "x")
    #expect(page.owner.isEmpty)

    send(key(.escape), to: page, graph: graph)
    page.style = .automatic
    graph.update()
    graph.layoutIfNeeded()
    #expect(!lines(graph, columns: 60).contains { $0.contains("Logs") })
    #expect(page.closes == 1)
  }
}
