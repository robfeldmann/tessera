import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A kind that takes focus, declares `+` to bump and `r` to reset, bumps for a primary
/// click on its count and resets for a secondary click, and changes the app's state only
/// in `receive`.
private struct Tally: InteractiveKind {
  static var role: String { "tally" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] {
    [KindProp("label", \.label), KindProp("disabled", \.isDisabled)]
  }

  let label: String
  let count: Int
  var isDisabled = false
  let set: (Int) -> Void

  var takesFocus: Bool {
    true
  }

  var keys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.character("+")), label: "bump", event: .init(name: "bump")),
      KeyDeclaration(
        KeyPattern(.character("r")), label: "reset", event: .init(name: "reset")),
    ]
  }

  var pointerEvents: PointerInterest {
    .presses
  }

  var body: some View {
    TesseraCore.Text("\(label) \(count)")
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press(.left) where pointer.position.column >= label.count + 1:
      DescribedEvent(name: "bump")
    case .press(.right):
      DescribedEvent(name: "reset")
    default:
      nil
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    switch event.name {
    case "bump": set(count + 1)
    case "reset": set(0)
    default: return .ignored
    }
    return .handled
  }
}

/// An app holding two tallies, the second possibly disabled, and the raw input it applied.
private final class TallyApp: Application {
  var counts = [3, 7]
  var isSecondDisabled = false
  var isSecondHidden = false
  private(set) var applied: [InputEvent] = []

  var body: some View {
    VStack(spacing: 0) {
      Tally(label: "a", count: counts[0]) { self.counts[0] = $0 }
      Tally(label: "b", count: counts[1], isDisabled: isSecondDisabled) {
        self.counts[1] = $0
      }
      .hidden(isSecondHidden)
    }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

private func key(_ character: Character) -> InputEvent {
  .key(Key(code: .character(character)))
}

private let tab = InputEvent.key(Key(code: .tab))

private func click(_ button: MouseButton = .left, column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .press(button), position: TerminalPosition(column: column, row: row))
  )
}

@MainActor
private func makeGraph(for app: TallyApp) -> ViewGraph {
  let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 4))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct InteractiveKindTests {
  @Test
  func `a kind's key and the described event it declares end in equal models`() throws {
    let byKey = TallyApp()
    let keyGraph = makeGraph(for: byKey)
    let byEvent = TallyApp()
    let eventGraph = makeGraph(for: byEvent)

    let dispositions = [tab, tab, key("+"), key("+")].map {
      Step.run(byKey, graph: keyGraph, event: $0, isolation: MainActor.shared)
    }
    let second = try #require(
      eventGraph.diagnostics.nodes.first { $0.viewDescription?.label == "b" })
    for _ in 0..<2 {
      try Step.deliver(
        DescribedEvent(name: "bump"), to: second.identity, graph: eventGraph,
        isolation: MainActor.shared)
    }

    #expect(dispositions == [.handled, .handled, .handled, .handled])
    #expect(byKey.counts == [3, 9])
    #expect(byKey.counts == byEvent.counts)
    #expect(byKey.applied.isEmpty)
  }

  @Test
  func `a click on a kind and the key it declares end in equal models`() {
    let byKey = TallyApp()
    let keyGraph = makeGraph(for: byKey)
    let byClick = TallyApp()
    let clickGraph = makeGraph(for: byClick)

    let keyed = [tab, tab, key("+"), key("+"), key("r"), key("+")].map {
      Step.run(byKey, graph: keyGraph, event: $0, isolation: MainActor.shared)
    }
    let clicked = [
      click(column: 2, row: 1), click(column: 2, row: 1),
      click(.right, column: 0, row: 1),
      click(column: 2, row: 1),
    ].map {
      Step.run(byClick, graph: clickGraph, event: $0, isolation: MainActor.shared)
    }

    #expect(keyed.allSatisfy { $0 == .handled })
    #expect(clicked.allSatisfy { $0 == .handled })
    #expect(byClick.counts == [3, 1])
    #expect(byKey.counts == byClick.counts)
    #expect(clickGraph.focusedIdentity == keyGraph.focusedIdentity)
    #expect(byClick.applied.isEmpty)
  }

  @Test
  func `a disabled kind asks for no pointer input and a click on it reaches the app`() {
    let app = TallyApp()
    app.isSecondDisabled = true
    let graph = makeGraph(for: app)
    let press = click(column: 2, row: 1)

    let interest = graph.diagnostics.nodes.map(\.pointerInterest)
    let disposition = Step.run(
      app, graph: graph, event: press, isolation: MainActor.shared)

    #expect(interest.filter { !$0.isEmpty } == [.presses])
    #expect(disposition == .ignored)
    #expect(app.applied == [press])
    #expect(app.counts == [3, 7])
    #expect(graph.focusedIdentity == nil)
  }

  @Test
  func `a key no view takes reaches the app through the step`() {
    let app = TallyApp()
    let graph = makeGraph(for: app)
    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)

    let disposition = Step.run(
      app, graph: graph, event: key("q"), isolation: MainActor.shared)

    #expect(disposition == .ignored)
    #expect(app.applied == [key("q")])
    #expect(app.counts == [3, 7])
  }

  @Test
  func `a disabled kind takes no focus and declares no keys`() {
    let app = TallyApp()
    app.isSecondDisabled = true
    let graph = makeGraph(for: app)

    let labels = graph.focusOrder.map { identity in
      graph.diagnostics.nodes.first { $0.identity == identity }?.viewDescription?.label
    }
    let declared = graph.keyDeclarations().map(\.declaration.label)
    for event in [tab, tab, key("+")] {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }

    #expect(labels == ["a"])
    #expect(declared == ["bump", "reset"])
    #expect(app.counts == [4, 7])
  }

  @Test(arguments: ["disabled", "hidden"])
  func `focus clears when the focused kind is disabled or hidden`(change: String) {
    let app = TallyApp()
    let graph = makeGraph(for: app)
    for event in [tab, tab] {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    let second = graph.focusedIdentity
    graph.beginStep()

    if change == "disabled" {
      app.isSecondDisabled = true
    } else {
      app.isSecondHidden = true
    }
    graph.update()
    let changes = graph.focusChangesThisStep
    let disposition = Step.run(
      app, graph: graph, event: key("+"), isolation: MainActor.shared)

    #expect(second != nil)
    #expect(changes == [FocusChange(from: second, to: nil, cause: .removed)])
    #expect(graph.focusOrder.count == 1)
    #expect(graph.diagnostics.nodes.allSatisfy { !$0.isFocused })
    // The first tally takes focus and has none, so its declared key reaches no view.
    #expect(disposition == .ignored)
    #expect(app.counts == [3, 7])
  }
}
