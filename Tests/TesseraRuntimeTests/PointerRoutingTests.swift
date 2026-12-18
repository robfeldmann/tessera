import Tessera
import TesseraCore
import TesseraTerminalInput
import Testing

/// What the fixture views were told, one line each.
private final class Told {
  var lines: [String] = []
  var showsWheel = true
}

/// A view that asks for the pointer input it is given, may take focus, and records every
/// pointer event it is sent with the position relative to its top-left cell.
private struct Pad<Content: View>: DescribedView {
  let name: String
  let told: Told
  var interest: PointerInterest = [.presses, .wheel]
  var takesFocus = false
  var takesEvents = true
  let content: Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "pad", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var pointerInterest: PointerInterest {
    interest
  }

  var body: some View {
    Slot(content)
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let kind =
      switch pointer.kind {
      case .press: "press"
      case .drag: "drag"
      case .release: "release"
      case .move: "move"
      case .scroll: "scroll"
      }
    let place = "\(pointer.position.column),\(pointer.position.row)"
    return DescribedEvent(
      name: kind, value: .string(pointer.isInside ? place : "\(place) outside"))
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard case .string(let place) = event.value else {
      return .ignored
    }
    told.lines.append("\(name): \(event.name) \(place)")
    return takesEvents ? .handled : .ignored
  }
}

extension Pad where Content == Text {
  /// A one-row pad `width` cells wide.
  init(
    _ name: String, told: Told, width: Int,
    interest: PointerInterest = [.presses, .wheel],
    takesFocus: Bool = false, takesEvents: Bool = true
  ) {
    self.init(
      name: name, told: told, interest: interest, takesFocus: takesFocus,
      takesEvents: takesEvents,
      content: Text(name + String(repeating: ".", count: max(0, width - name.count))))
  }
}

/// An app showing a pad that takes presses over empty space, which records the input it
/// applied.
private final class PadApp: Application {
  let told: Told
  private(set) var applied: [InputEvent] = []

  var body: some View {
    VStack(spacing: 0) {
      Pad("pad", told: told, width: 5, takesFocus: true)
      if told.showsWheel {
        Pad("wheel", told: told, width: 5, interest: .wheel)
      }
    }
  }

  init(told: Told) {
    self.told = told
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

private func pointer(
  _ kind: MouseEventKind, _ column: Int, _ row: Int
) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

/// The labels of the described views among `identities`, in order.
@MainActor
private func labels(_ identities: [NodeIdentity], in graph: ViewGraph) -> [String] {
  let nodes = graph.diagnostics.nodes
  return identities.compactMap { identity in
    nodes.first { $0.identity == identity }?.viewDescription?.label
  }
}

/// One line per dispatched event: the event, the disposition, the stage, the handler, every
/// view offered the event, and the described views under the pointer.
@MainActor
private func routingTable(_ events: [InputEvent], in graph: ViewGraph) -> [String] {
  events.map { event in
    let disposition = graph.dispatch(event)
    let record = graph.lastDispatch
    let stage = record?.stage.map { "\($0)" } ?? "-"
    let handler = labels(record?.handler.map { [$0] } ?? [], in: graph).first ?? "-"
    let path = labels(record?.path ?? [], in: graph).joined(separator: ",")
    let hit = labels(record?.hitPath ?? [], in: graph).joined(separator: ",")
    return "\(name(of: event)) \(disposition) \(stage) \(handler) [\(path)] hit [\(hit)]"
  }
}

private func name(of event: InputEvent) -> String {
  guard case .mouse(let mouse) = event else {
    return "\(event)"
  }
  let kind =
    switch mouse.kind {
    case .press: "press"
    case .drag: "drag"
    case .release: "release"
    case .move: "move"
    case .scroll: "scroll"
    }
  return "\(kind)(\(mouse.position.column),\(mouse.position.row))"
}

@MainActor
private func makeGraph<Root: View>(
  columns: Int = 20, rows: Int = 6, @ViewBuilder _ root: @escaping () -> Root
) -> ViewGraph {
  let graph = ViewGraph(root: root, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct PointerRoutingTests {
  @Test
  func `where siblings overlap the later one is hit, and the earlier one elsewhere`() {
    let told = Told()
    let graph = makeGraph {
      ZStack {
        Pad("under", told: told, width: 10)
        Pad("over", told: told, width: 4)
      }
    }

    let table = routingTable(
      [pointer(.press(.left), 1, 0), pointer(.press(.left), 7, 0)], in: graph)

    #expect(
      table == [
        "press(1,0) handled hit over [over] hit [over]",
        "press(7,0) handled hit under [under] hit [under]",
      ])
    #expect(told.lines == ["over: press 1,0", "under: press 7,0"])
  }

  @Test
  func `a press on a part a scroll view clips away misses the view drawn there`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        ScrollView(offset: .constant(TerminalPosition(column: 0, row: 0))) {
          VStack(spacing: 0) {
            Pad("r0", told: told, width: 20)
            Pad("r1", told: told, width: 20)
            Pad("clipped", told: told, width: 20)
          }
        }
        .frame(height: 2)
        Pad("below", told: told, width: 5)
      }
    }

    let reader = labels(
      graph.hitPath(at: TerminalPosition(column: 10, row: 2)), in: graph)
    let table = routingTable(
      [pointer(.press(.left), 10, 2), pointer(.press(.left), 1, 2)], in: graph)

    #expect(reader.isEmpty)
    #expect(
      table == [
        "press(10,2) ignored - - [] hit []",
        "press(1,2) handled hit below [below] hit [below]",
      ])
    #expect(told.lines == ["below: press 1,0"])
  }

  @Test
  func `a press and the wheel go to the view hit, then to the views that hold it`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad(
          name: "outer", told: told,
          content: VStack(spacing: 0) {
            Pad("inner", told: told, width: 5, takesEvents: false)
            Pad("deaf", told: told, width: 5, interest: [])
          })
        Pad("solo", told: told, width: 5)
      }
    }

    let table = routingTable(
      [
        pointer(.press(.left), 1, 0), pointer(.scroll(.down), 2, 0),
        pointer(.press(.left), 1, 1), pointer(.scroll(.up), 1, 2),
      ], in: graph)

    #expect(
      table == [
        "press(1,0) handled ancestor outer [inner,outer] hit [inner,outer]",
        "scroll(2,0) handled ancestor outer [inner,outer] hit [inner,outer]",
        "press(1,1) handled hit outer [outer] hit [deaf,outer]",
        "scroll(1,2) handled hit solo [solo] hit [solo]",
      ])
    #expect(
      told.lines == [
        "inner: press 1,0", "outer: press 1,0", "inner: scroll 2,0", "outer: scroll 2,0",
        "outer: press 1,1", "solo: scroll 1,0",
      ])
  }

  @Test
  func `the view that took a press gets the drags and the release, even outside it`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("grab", told: told, width: 5)
        Pad("other", told: told, width: 5)
      }
    }

    let held = routingTable(
      [
        pointer(.press(.left), 1, 0), pointer(.drag(.left), 15, 3),
        pointer(.drag(.left), 1, 1),
      ], in: graph)
    let captured = labels(graph.pointerCaptureIdentity.map { [$0] } ?? [], in: graph)
    let released = routingTable(
      [pointer(.release(.left), 15, 5), pointer(.drag(.left), 1, 1)], in: graph)

    #expect(
      held == [
        "press(1,0) handled hit grab [grab] hit [grab]",
        "drag(15,3) handled captured grab [grab] hit []",
        "drag(1,1) handled captured grab [grab] hit [other]",
      ])
    #expect(captured == ["grab"])
    #expect(
      released == [
        "release(15,5) handled captured grab [grab] hit []",
        "drag(1,1) handled hit other [other] hit [other]",
      ])
    #expect(graph.pointerCaptureIdentity == nil)
    #expect(
      told.lines == [
        "grab: press 1,0", "grab: drag 15,3 outside", "grab: drag 1,1 outside",
        "grab: release 15,5 outside", "other: drag 1,0",
      ])
  }

  @Test
  func `a primary press focuses the focusable view under it with the cause click`() throws
  {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("field", told: told, width: 5, interest: [], takesFocus: true)
        Pad("list", told: told, width: 5, takesFocus: true)
        Pad("button", told: told, width: 5)
      }
    }
    let identities = graph.focusOrder

    let toField = routingTable([pointer(.press(.left), 1, 0)], in: graph)
    let fieldChanges = graph.focusChangesThisStep
    graph.beginStep()
    let toList = routingTable([pointer(.press(.left), 1, 1)], in: graph)
    let listChanges = graph.focusChangesThisStep
    graph.beginStep()
    let kept = routingTable(
      [pointer(.press(.right), 1, 0), pointer(.press(.left), 1, 2)], in: graph)

    #expect(labels(identities, in: graph) == ["field", "list"])
    #expect(toField == ["press(1,0) handled focusMove - [] hit [field]"])
    #expect(fieldChanges == [FocusChange(from: nil, to: identities[0], cause: .click)])
    #expect(toList == ["press(1,1) handled hit list [list] hit [list]"])
    #expect(
      listChanges
        == [FocusChange(from: identities[0], to: identities[1], cause: .click)])
    #expect(
      kept == [
        "press(1,0) ignored - - [] hit [field]",
        "press(1,2) handled hit button [button] hit [button]",
      ])
    #expect(graph.focusChangesThisStep.isEmpty)
    #expect(graph.focusedIdentity == identities[1])
  }

  @Test
  func `motion goes only to views that ask for it`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("menu", told: told, width: 5, interest: [.presses, .motion])
        Pad("list", told: told, width: 5)
      }
    }

    let table = routingTable(
      [pointer(.move, 2, 0), pointer(.move, 2, 1)], in: graph)

    #expect(
      table == [
        "move(2,0) handled hit menu [menu] hit [menu]",
        "move(2,1) ignored - - [] hit [list]",
      ])
  }

  @Test
  func `a view that asks for presses outside it is offered a press elsewhere first`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("menu", told: told, width: 5, interest: [.presses, .outsidePresses])
        Pad("list", told: told, width: 5)
      }
    }

    let closing = routingTable([pointer(.press(.left), 1, 1)], in: graph)
    let inside = routingTable([pointer(.press(.left), 1, 0)], in: graph)

    #expect(closing == ["press(1,1) handled outside menu [menu] hit [list]"])
    #expect(inside == ["press(1,0) handled hit menu [menu] hit [menu]"])
    #expect(told.lines == ["menu: press 1,1 outside", "menu: press 1,0"])
  }

  @Test
  func `a mouse event no view takes reaches the app, and one a view takes does not`() {
    let told = Told()
    let app = PadApp(told: told)
    let graph = makeGraph { app.body }
    let missed = pointer(.press(.left), 12, 4)

    let dispositions = [missed, pointer(.press(.left), 1, 0)].map {
      Step.run(app, graph: graph, event: $0, isolation: MainActor.shared)
    }

    #expect(dispositions == [.ignored, .handled])
    #expect(app.applied == [missed])
    #expect(told.lines == ["pad: press 1,0"])
  }

  @Test
  func `on a described surface a mouse event is not routed and moves no focus`() {
    let told = Told()
    let app = PadApp(told: told)
    let graph = makeGraph { app.body }
    let press = pointer(.press(.left), 1, 0)

    Step.runUnrouted(app, graph: graph, event: press, isolation: MainActor.shared)

    #expect(app.applied == [press])
    #expect(told.lines.isEmpty)
    #expect(graph.focusedIdentity == nil)
    #expect(graph.pointerCaptureIdentity == nil)
  }

  @Test
  func `the graph asks for the pointer only while a visible view wants it`() {
    let told = Told()
    var interest: PointerInterest = []
    var scrollRow = 1
    let graph = makeGraph {
      ScrollView(offset: .constant(TerminalPosition(column: 0, row: scrollRow))) {
        VStack(spacing: 0) {
          Pad("plain", told: told, width: 5, interest: [])
          Pad("asks", told: told, width: 5, interest: interest)
        }
      }
      .frame(height: 1)
    }
    var tracking: [PointerTracking] = []
    let record = {
      graph.update()
      tracking.append(graph.pointerTracking)
    }

    record()
    interest = .wheel
    record()
    interest = [.presses, .motion]
    record()
    scrollRow = 0
    record()
    scrollRow = 1
    record()
    interest = []
    record()

    #expect(tracking == [.none, .buttons, .motion, .none, .motion, .none])
    #expect(graph.pointerInterest.isEmpty)
  }
}
