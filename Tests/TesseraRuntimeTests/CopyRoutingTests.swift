import CustomDump
import Tessera
import TesseraCore
import TesseraTerminalInput
import Testing

/// A one-row label of what its parent holds.
private struct Tag: Equatable, LeafView, _PressLabelView {
  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 5, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.write("Label", at: TerminalPosition(column: 0, row: 0), style: Style())
  }
}

/// A view that asks for a copy of its name with that of each event it takes.
private struct Copier<Content: View>: DescribedView {
  let name: String
  /// The names of the events the view leaves to others.
  var declines: Set<String> = []
  @ViewBuilder var content: Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "copier", label: name)
  }

  var isFocusable: Bool {
    true
  }

  var actsOnLabelPress: Bool {
    true
  }

  var pointerInterest: PointerInterest {
    .presses
  }

  var body: some View {
    content
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press: DescribedEvent(name: "press")
    case .release: DescribedEvent(name: "release")
    default: nil
    }
  }

  func receive(_ event: DescribedEvent, asking host: inout HostRequests)
    -> EventDisposition
  {
    guard !declines.contains(event.name) else {
      return .ignored
    }
    host.copy("\(name) \(event.name)")
    return .handled
  }
}

/// What each of `events` had put on the clipboard of a host that takes every text, marked
/// when the view was told it was refused.
@MainActor
private func copies(_ events: [InputEvent], in graph: ViewGraph) -> [String?] {
  events.map { event in
    _ = graph.dispatch(event)
    graph.layoutIfNeeded()
    return graph.takeCopyRequest().map { $0.isAccepted ? $0.text : "refused \($0.text)" }
  }
}

@MainActor
private func makeGraph<Root: View>(@ViewBuilder _ root: @escaping () -> Root) -> ViewGraph
{
  let graph = ViewGraph(root: root, size: TerminalSize(columns: 20, rows: 8))
  graph.clipboardLimit = .max
  graph.layoutIfNeeded()
  return graph
}

private func mouse(_ kind: MouseEventKind, _ position: TerminalPosition) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: position))
}

/// A press or a release that reaches a view by way of a label or a layer is the user's act
/// as one on the view itself is.
@MainActor
struct CopyRoutingTests {
  @Test
  func `a press and a release on a label copy for the view it labels`() {
    let graph = makeGraph {
      VStack(alignment: .leading, spacing: 0) {
        Tag()
        Copier(name: "value") { TextRows("value") }
      }
    }
    let label = TerminalPosition(column: 1, row: 0)
    let elsewhere = TerminalPosition(column: 15, row: 6)

    let copied = copies(
      [
        mouse(.press(.left), label), mouse(.release(.left), label),
        mouse(.press(.left), label), mouse(.release(.left), elsewhere),
      ], in: graph)

    expectNoDifference(
      copied, ["value press", "value release", "value press", "value release"])
  }

  @Test
  func `what a layer's view leaves to its owner, and what closes the layer, copies`()
    throws
  {
    let graph = makeGraph {
      Copier(name: "owner") {
        TextRows("owner").layer(
          isOpen: true, policy: .exclusive, placement: .screen(.center),
          closeEvent: { _ in DescribedEvent(name: "close") },
          content: { Copier(name: "item", declines: ["release"]) { TextRows("item") } })
      }
    }
    let item = try #require(graph.openLayers.first?.frame).origin
    let outside = TerminalPosition(column: 19, row: 7)

    let copied = copies(
      [
        mouse(.press(.left), item), mouse(.release(.left), item),
        mouse(.press(.left), outside), .key(Key(code: .escape)),
      ], in: graph)

    expectNoDifference(
      copied, ["item press", "owner release", "owner close", "owner close"])
  }
}
