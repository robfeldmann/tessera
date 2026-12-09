import CustomDump
import TernWire
import Tessera
import TesseraCore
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
    Text(selection.item ?? "none")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "select", case .record(let fields)? = event.value,
      case .string(let item)? = fields["item"]
    else {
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
  func `a wire event is the described event of its name and its other fields`() {
    let event = DescribedEvent(
      wire: .select(ItemEvent(surface: "s1", id: "main.0", item: .string("b"))))

    #expect(
      event == DescribedEvent(name: "select", value: .record(["item": .string("b")])))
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
