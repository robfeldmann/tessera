import CustomDump
import TernWire
import Tessera
import TesseraCore
import TesseraRuntime
import TesseraTern
import Testing

/// The app's selection, which the fixture list writes.
final class Selection: @unchecked Sendable {
  var item: String?
}

/// A list kind that takes `select` and records the item it names as the selection.
struct Choices: DescribedView {
  let items: [String]
  let selection: Selection

  var viewDescription: ViewDescription {
    ViewDescription(
      role: "choices",
      props: [
        "items": .list(items.map(DescriptionValue.string)),
        "selected": selection.item.map(DescriptionValue.string) ?? .name("null"),
      ]
    )
  }

  var body: some View {
    TextRows(selection.item ?? "none")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "select", case .string(let item)? = event.value else {
      return .ignored
    }
    selection.item = item
    return .handled
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct WireEventTests {
  @Test
  func `a wire event is the described event a scenario sends for the same input`() {
    let events = [
      Event.select(ItemEvent(surface: "s1", id: "main.0", item: .string("b"))),
      .activate(ItemEvent(surface: "s1", id: "main.0", item: .string("b"))),
      .change(ChangeEvent(surface: "s1", id: "main.0", value: .integer(40))),
      .change(ChangeEvent(surface: "s1", id: "main.0", checked: true)),
      .action(ActionEvent(surface: "s1", id: "main.0", act: "click")),
      .action(
        ActionEvent(surface: "s1", id: "main.0", act: "sort", value: .string("name"))),
      .action(
        ActionEvent(
          surface: "s1", id: "main.0", act: "submit", values: ["size": .string("m")])),
      .send(SendEvent(surface: "s1", id: "main.0", text: "hi")),
      .focus(NodeEvent(surface: "s1", id: "main.0")),
      .toggle(ToggleEvent(surface: "s1", id: "main.0", open: true)),
    ]

    expectNoDifference(
      events.map(DescribedEvent.init(wire:)),
      [
        DescribedEvent(name: "select", value: .string("b")),
        DescribedEvent(name: "activate", value: .string("b")),
        DescribedEvent(name: "change", value: .integer(40)),
        DescribedEvent(name: "change", value: .bool(true)),
        DescribedEvent(name: "click"),
        DescribedEvent(name: "sort", value: .string("name")),
        DescribedEvent(name: "submit", value: .record(["size": .string("m")])),
        DescribedEvent(name: "send", value: .string("hi")),
        DescribedEvent(name: "focus"),
        DescribedEvent(name: "toggle", value: .record(["open": .bool(true)])),
      ])
  }

  @Test
  func `a kind takes a wire event as it takes the scenario's event`() throws {
    func selection(after deliver: (SurfaceView, ViewGraph) throws -> EventDisposition)
      throws -> (EventDisposition, String?)
    {
      let selection = Selection()
      let graph = ViewGraph(
        root: { Choices(items: ["a", "b"], selection: selection) },
        size: TerminalSize(columns: 20, rows: 4))
      graph.layoutIfNeeded()
      let view = SurfaceWalk().view(of: graph.describedNodes())
      return (try deliver(view, graph), selection.item)
    }

    let scenario = try selection { view, graph in
      try Step.deliver(
        DescribedEvent(name: "select", value: .string("b")),
        to: try #require(view.identities["main.0"]), graph: graph,
        isolation: MainActor.shared)
    }
    let wire = try selection { view, graph in
      try view.deliver(
        .select(ItemEvent(surface: "s1", id: "main.0", item: .string("b"))),
        to: "main.0", graph: graph, isolation: MainActor.shared)
    }

    #expect(scenario.0 == .handled)
    #expect(scenario.1 == "b")
    #expect(wire.0 == scenario.0)
    #expect(wire.1 == scenario.1)
  }

  @Test
  func `a wire event reaches the view that held its node's id`() throws {
    let selection = Selection()
    let graph = ViewGraph(
      root: { Choices(items: ["a", "b"], selection: selection) },
      size: TerminalSize(columns: 20, rows: 4))
    graph.layoutIfNeeded()
    let view = SurfaceWalk().view(of: graph.describedNodes())

    let disposition = try view.deliver(
      .select(ItemEvent(surface: "s1", id: "main.0", item: .string("b"))),
      to: "main.0", graph: graph, isolation: MainActor.shared)

    #expect(disposition == .handled)
    #expect(selection.item == "b")
  }

  @Test
  func `a wire event for an id the last frame did not hold names the id`() throws {
    let selection = Selection()
    let graph = ViewGraph(
      root: { Choices(items: ["a"], selection: selection) },
      size: TerminalSize(columns: 20, rows: 4))
    graph.layoutIfNeeded()
    let view = SurfaceWalk().view(of: graph.describedNodes())

    let error = #expect(throws: WireEventError.self) {
      try view.deliver(
        .select(ItemEvent(surface: "s1", id: "main.9", item: .string("a"))),
        to: "main.9", graph: graph, isolation: MainActor.shared)
    }

    #expect(error == .unknownNode("main.9"))
    #expect(selection.item == nil)
  }
}
