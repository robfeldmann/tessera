import Tessera
import TesseraCore
import TesseraTerminalInput
import Testing

/// What the fixture views were told, one line each.
private final class Told {
  var lines: [String] = []
  var showsWheel = true
  var menuOpen = true
}

/// A view that asks for the pointer input it is given, may take focus, and records every
/// pointer event it is sent with the position relative to its top-left cell.
private struct Pad<Content: View>: DescribedView {
  let name: String
  let told: Told
  var interest: PointerInterest = [.presses, .wheel]
  var takesFocus = false
  var takesEvents = true
  /// Whether the view gives no event for a press with a modifier held, letting the app
  /// have it.
  var declinesModified = false
  /// Whether a press outside the view closes the menu it stands for.
  var closesMenu = false
  /// Whether every event the view takes acts for the app, as a button's click does.
  var acts = false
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
    if declinesModified, !pointer.modifiers.isEmpty {
      return nil
    }
    let kind =
      switch pointer.kind {
      case .press: "press"
      case .drag: "drag"
      case .release: "release"
      case .move: "move"
      case .scroll: "scroll"
      }
    let place =
      "\(pointer.position.column),\(pointer.position.row)"
      + (pointer.isInside ? "" : " outside")
      + (pointer.clickCount > 1 ? " x\(pointer.clickCount)" : "")
    return DescribedEvent(name: kind, value: .string(place))
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard case .string(let place) = event.value else {
      return .ignored
    }
    told.lines.append("\(name): \(event.name) \(place)")
    if closesMenu, event.name == "press", place.hasSuffix("outside") {
      told.menuOpen = false
    }
    return takesEvents ? .handled : .ignored
  }

  func activates(by event: DescribedEvent) -> Bool {
    acts
  }
}

extension Pad where Content == Text {
  /// A one-row pad `width` cells wide.
  init(
    _ name: String, told: Told, width: Int,
    interest: PointerInterest = [.presses, .wheel],
    takesFocus: Bool = false, takesEvents: Bool = true, declinesModified: Bool = false,
    closesMenu: Bool = false, acts: Bool = false
  ) {
    self.init(
      name: name, told: told, interest: interest, takesFocus: takesFocus,
      takesEvents: takesEvents, declinesModified: declinesModified,
      closesMenu: closesMenu, acts: acts,
      content: Text(name + String(repeating: ".", count: max(0, width - name.count))))
  }
}

/// An app showing a menu that closes on a press outside it, over a focusable list that
/// declines a press with a modifier held, which records the input it applied.
private final class MenuApp: Application {
  let told: Told
  private(set) var applied: [InputEvent] = []

  var body: some View {
    VStack(spacing: 0) {
      if told.menuOpen {
        Pad(
          "menu", told: told, width: 5, interest: [.presses, .outsidePresses],
          closesMenu: true)
      }
      Pad("list", told: told, width: 5, takesFocus: true, declinesModified: true)
      Pad("off", told: told, width: 5, takesFocus: true, takesEvents: false)
    }
  }

  init(told: Told) {
    self.told = told
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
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
  _ kind: MouseEventKind, _ column: Int, _ row: Int, _ modifiers: Modifiers = []
) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: kind, position: TerminalPosition(column: column, row: row),
      modifiers: modifiers))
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
  func `a press and the wheel pass an inert view by to the views that hold it`() {
    let told = Told()
    let graph = makeGraph {
      Pad(
        name: "page", told: told,
        content: VStack(spacing: 0) {
          Pad("sample", told: told, width: 6, takesFocus: true).inert()
          Pad(
            name: "frame", told: told,
            content: Pad("inner", told: told, width: 5)
          )
          .inert()
        })
    }

    let table = routingTable(
      [pointer(.press(.left), 1, 0), pointer(.scroll(.down), 1, 1)], in: graph)

    #expect(
      table == [
        "press(1,0) handled hit page [page] hit [page]",
        "scroll(1,1) handled hit page [page] hit [page]",
      ])
    #expect(told.lines == ["page: press 1,0", "page: scroll 1,1"])
    #expect(graph.focusedIdentity == nil)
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
        "drag(1,1) ignored - - [] hit [other]",
      ])
    #expect(graph.pointerCaptureIdentity == nil)
    #expect(
      told.lines == [
        "grab: press 1,0", "grab: drag 15,3 outside", "grab: drag 1,1 outside",
        "grab: release 15,5 outside",
      ])
  }

  @Test
  func `a drag and a release with no press held reach no view`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("pad", told: told, width: 5)
      }
    }

    let table = routingTable(
      [
        pointer(.press(.left), 12, 4), pointer(.drag(.left), 1, 0),
        pointer(.release(.left), 1, 0),
      ], in: graph)

    #expect(
      table == [
        "press(12,4) ignored - - [] hit []",
        "drag(1,0) ignored - - [] hit [pad]",
        "release(1,0) ignored - - [] hit [pad]",
      ])
    #expect(told.lines.isEmpty)
  }

  @Test
  func `a held press ends with the view that took it, and its release reaches no view`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        if told.showsWheel {
          Pad("grab", told: told, width: 5)
        }
        Pad("other", told: told, width: 5)
      }
    }

    let pressed = routingTable([pointer(.press(.left), 1, 0)], in: graph)
    told.showsWheel = false
    graph.update()
    let heldAfterLeaving = graph.pointerCaptureIdentity != nil
    let rest = routingTable(
      [
        pointer(.drag(.left), 1, 0), pointer(.release(.left), 1, 0),
        pointer(.press(.right), 1, 0),
      ], in: graph)

    #expect(pressed == ["press(1,0) handled hit grab [grab] hit [grab]"])
    #expect(!heldAfterLeaving)
    #expect(
      rest == [
        "drag(1,0) ignored - - [] hit [other]", "release(1,0) ignored - - [] hit [other]",
        "press(1,0) handled hit other [other] hit [other]",
      ])
    #expect(told.lines == ["grab: press 1,0", "other: press 1,0"])
  }

  @Test
  func `a held press ends when no view asks for the pointer, so later presses route`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("grab", told: told, width: 5, interest: told.showsWheel ? .presses : [])
        if !told.menuOpen {
          Pad("table", told: told, width: 5)
        }
      }
    }

    _ = graph.dispatch(pointer(.press(.left), 1, 0))
    told.showsWheel = false
    graph.update()
    let trackingWhileNoneAsks = graph.pointerTracking
    told.menuOpen = false
    graph.update()
    let table = routingTable([pointer(.press(.right), 1, 1)], in: graph)

    #expect(trackingWhileNoneAsks == .none)
    #expect(table == ["press(1,1) handled hit table [table] hit [table]"])
    #expect(told.lines == ["grab: press 1,0", "table: press 1,0"])
  }

  @Test
  func `a press of the held button ends a capture whose release never came`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("first", told: told, width: 5)
        Pad("second", told: told, width: 5)
      }
    }

    let table = routingTable(
      [
        pointer(.press(.left), 1, 0), pointer(.press(.left), 1, 1),
        pointer(.release(.left), 2, 0),
      ], in: graph)

    #expect(
      table == [
        "press(1,0) handled hit first [first] hit [first]",
        "press(1,1) handled hit second [second] hit [second]",
        "release(2,0) handled captured second [second] hit [first]",
      ])
    #expect(
      told.lines == [
        "first: press 1,0", "second: press 1,0", "second: release 2,-1 outside",
      ])
  }

  @Test
  func `a press another view took does not count toward the next view's clicks`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("list", told: told, width: 5)
        if told.menuOpen {
          Pad(
            "menu", told: told, width: 5, interest: [.presses, .outsidePresses],
            closesMenu: true)
        }
      }
    }

    _ = graph.dispatch(pointer(.press(.left), 1, 0), at: .zero)
    graph.update()
    _ = graph.dispatch(pointer(.press(.left), 1, 0), at: .milliseconds(100))

    #expect(told.lines == ["menu: press 1,-1 outside", "list: press 1,0"])
  }

  @Test
  func `a second button pressed during a held press goes to the holder, which keeps it`()
  {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("grab", told: told, width: 5)
        Pad("other", told: told, width: 5)
      }
    }

    let table = routingTable(
      [
        pointer(.press(.left), 1, 0), pointer(.press(.right), 1, 1),
        pointer(.release(.right), 1, 1), pointer(.release(.left), 2, 1),
        pointer(.press(.right), 1, 1),
      ], in: graph)

    #expect(
      table == [
        "press(1,0) handled hit grab [grab] hit [grab]",
        "press(1,1) handled captured grab [grab] hit [other]",
        "release(1,1) handled captured grab [grab] hit [other]",
        "release(2,1) handled captured grab [grab] hit [other]",
        "press(1,1) handled hit other [other] hit [other]",
      ])
    #expect(
      told.lines == [
        "grab: press 1,0", "grab: press 1,1 outside", "grab: release 1,1 outside",
        "grab: release 2,1 outside", "other: press 1,0",
      ])
  }

  @Test
  func `a release after a press that closed a menu reaches no view under it`() {
    let told = Told()
    let app = MenuApp(told: told)
    let graph = makeGraph { app.body }
    let launchFocus = graph.focusedIdentity
    let release = pointer(.release(.left), 1, 0)

    let dispositions = [pointer(.press(.left), 1, 1), release].map {
      Step.run(app, graph: graph, event: $0, isolation: MainActor.shared)
    }

    #expect(dispositions == [.handled, .ignored])
    #expect(told.menuOpen == false)
    #expect(app.applied == [release])
    #expect(told.lines == ["menu: press 1,1 outside"])
    #expect(graph.focusedIdentity == launchFocus)
  }

  @Test
  func `a press a focusable view declines moves no focus and reaches the app`() {
    let told = Told()
    told.menuOpen = false
    let app = MenuApp(told: told)
    let graph = makeGraph { app.body }
    let declined = [pointer(.press(.left), 1, 1), pointer(.press(.left), 1, 0, .shift)]

    let dispositions = declined.map {
      Step.run(app, graph: graph, event: $0, isolation: MainActor.shared)
    }
    let stages = graph.lastDispatch?.stage
    let taken = Step.run(
      app, graph: graph, event: pointer(.press(.left), 1, 0), isolation: MainActor.shared)

    #expect(dispositions == [.ignored, .ignored])
    #expect(stages == nil)
    #expect(app.applied == declined)
    #expect(told.lines == ["off: press 1,0", "list: press 1,0"])
    #expect(taken == .handled)
    #expect(labels(graph.focusedIdentity.map { [$0] } ?? [], in: graph) == ["list"])
  }

  @Test
  func `views that ask for presses outside them are offered one, the last drawn first`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("first", told: told, width: 5, interest: .outsidePresses, takesEvents: false)
        Pad("second", told: told, width: 5, interest: .outsidePresses, takesEvents: false)
        Pad("list", told: told, width: 5)
      }
    }

    let table = routingTable([pointer(.press(.left), 1, 2)], in: graph)

    #expect(table == ["press(1,2) handled hit list [second,first,list] hit [list]"])
    #expect(
      told.lines == [
        "second: press 1,1 outside", "first: press 1,2 outside", "list: press 1,0",
      ])
  }

  @Test
  func `a layout container that draws nothing lets a press through to what is beneath`() {
    let told = Told()
    let graph = makeGraph {
      ZStack {
        Pad(
          name: "page", told: told,
          content: VStack(spacing: 0) {
            ForEach(0..<6, id: \.self) { row in
              Text("page row \(row)")
            }
          })
        VStack(spacing: 0) {
          Pad("menu", told: told, width: 5)
          Spacer()
        }
      }
    }

    let table = routingTable(
      [pointer(.press(.left), 2, 3), pointer(.press(.left), 2, 0)], in: graph)

    #expect(
      table == [
        "press(2,3) handled hit page [page] hit [page]",
        "press(2,0) handled hit menu [menu] hit [menu]",
      ])
    #expect(told.lines == ["page: press 2,3", "menu: press 2,0"])
  }

  @Test
  func `a view its layout no longer places is not hit where it was drawn`() {
    let told = Told()
    let graph = makeGraph {
      ViewThatFits(in: .horizontal) {
        Pad("wide", told: told, width: 15)
        Pad("narrow", told: told, width: 5)
      }
    }

    let wide = routingTable([pointer(.press(.left), 8, 0)], in: graph)
    graph.resize(to: TerminalSize(columns: 10, rows: 6))
    let narrow = routingTable(
      [pointer(.press(.left), 8, 0), pointer(.press(.left), 1, 0)], in: graph)

    #expect(wide == ["press(8,0) handled hit wide [wide] hit [wide]"])
    #expect(
      narrow == [
        "press(8,0) ignored - - [] hit []",
        "press(1,0) handled hit narrow [narrow] hit [narrow]",
      ])
  }

  @Test
  func `presses of one button on one cell soon after each other count up as clicks`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("pad", told: told, width: 5)
      }
    }
    let presses: [(MouseButton, Int, Int)] = [
      (.left, 1, 0), (.left, 1, 100), (.left, 1, 600), (.left, 2, 700), (.right, 2, 800),
      (.right, 2, 1_300), (.right, 2, 1_801),
    ]

    for (button, column, milliseconds) in presses {
      let time = Duration.milliseconds(milliseconds)
      _ = graph.dispatch(pointer(.press(button), column, 0), at: time)
      _ = graph.dispatch(pointer(.release(button), column, 0), at: time)
    }
    _ = graph.dispatch(pointer(.press(.left), 2, 0))

    #expect(
      told.lines == [
        "pad: press 1,0", "pad: release 1,0",
        "pad: press 1,0 x2", "pad: release 1,0 x2",
        "pad: press 1,0 x3", "pad: release 1,0 x3",
        "pad: press 2,0", "pad: release 2,0",
        "pad: press 2,0", "pad: release 2,0",
        "pad: press 2,0 x2", "pad: release 2,0 x2",
        "pad: press 2,0", "pad: release 2,0",
        "pad: press 2,0",
      ])
  }

  @Test
  func `a pointer event enters only the branch under the pointer, not the whole tree`() {
    let told = Told()
    let graph = makeGraph(rows: 200) {
      VStack(spacing: 0) {
        ForEach(0..<200, id: \.self) { row in
          Pad("row \(row)", told: told, width: 10, interest: [.presses, .motion])
        }
      }
    }
    let before = graph.inputWalkVisits

    _ = graph.pointerTracking
    _ = graph.dispatch(pointer(.move, 2, 150))
    _ = graph.dispatch(pointer(.drag(.left), 2, 10))
    _ = graph.dispatch(pointer(.press(.left), 2, 150))
    _ = graph.dispatch(pointer(.drag(.left), 2, 10))
    _ = graph.pointerTracking

    #expect(graph.inputWalkVisits - before <= 40)
    #expect(
      told.lines == [
        "row 150: move 2,0", "row 150: press 2,0", "row 150: drag 2,-140 outside",
      ])
  }

  @Test
  func `a primary press focuses the focusable view under it with the cause click`() throws
  {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("list", told: told, width: 5, takesFocus: true)
        Pad("field", told: told, width: 5, interest: [], takesFocus: true)
        Pad("button", told: told, width: 5)
      }
    }
    let identities = graph.focusOrder
    graph.beginStep()

    let toField = routingTable([pointer(.press(.left), 1, 1)], in: graph)
    let fieldChanges = graph.focusChangesThisStep
    graph.beginStep()
    let toList = routingTable([pointer(.press(.left), 1, 0)], in: graph)
    let listChanges = graph.focusChangesThisStep
    _ = graph.dispatch(pointer(.release(.left), 1, 0))
    graph.beginStep()
    let kept = routingTable(
      [pointer(.press(.right), 1, 1), pointer(.press(.left), 1, 2)], in: graph)

    // The list has focus at launch.
    #expect(labels(identities, in: graph) == ["list", "field"])
    #expect(toField == ["press(1,1) handled focusMove - [] hit [field]"])
    #expect(
      fieldChanges
        == [FocusChange(from: identities[0], to: identities[1], cause: .click)])
    #expect(toList == ["press(1,0) handled hit list [list] hit [list]"])
    #expect(
      listChanges
        == [FocusChange(from: identities[1], to: identities[0], cause: .click)])
    #expect(
      kept == [
        "press(1,1) ignored - - [] hit [field]",
        "press(1,2) handled hit button [button] hit [button]",
      ])
    #expect(graph.focusChangesThisStep.isEmpty)
    #expect(graph.focusedIdentity == identities[0])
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
    #expect(graph.pointerTracking != .none)
    graph.routesInput = false
    let launchFocus = graph.focusedIdentity
    let press = pointer(.press(.left), 1, 0)

    let disposition = Step.run(
      app, graph: graph, event: press, isolation: MainActor.shared)

    #expect(disposition == .ignored)
    #expect(app.applied == [press])
    #expect(told.lines.isEmpty)
    #expect(graph.focusedIdentity == launchFocus)
    #expect(graph.pointerCaptureIdentity == nil)
    #expect(graph.pointerTracking == .none)
  }

  @Test
  func `the graph asks for the pointer only while a visible view wants it`() {
    let told = Told()
    var interest: PointerInterest = []
    var rows = 1
    let graph = makeGraph {
      VStack(spacing: 0) {
        Pad("plain", told: told, width: 5, interest: [])
        Pad("asks", told: told, width: 5, interest: interest)
          .frame(height: rows)
      }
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
    rows = 0
    record()
    rows = 1
    record()
    interest = []
    record()

    #expect(tracking == [.none, .buttons, .motion, .none, .motion, .none])
    #expect(graph.pointerInterest.isEmpty)
  }

  @Test
  func `a scroll view asks for the wheel while its content overflows it`() {
    let told = Told()
    var rows = 2
    var scrollRow = 1
    let graph = makeGraph {
      ScrollView(offset: .constant(TerminalPosition(column: 0, row: scrollRow))) {
        VStack(spacing: 0) {
          Pad("plain", told: told, width: 5, interest: [])
          Pad("asks", told: told, width: 5, interest: .motion)
        }
      }
      .frame(height: rows)
    }
    var tracking: [PointerTracking] = []
    let record = {
      graph.update()
      tracking.append(graph.pointerTracking)
    }

    record()
    rows = 1
    record()
    scrollRow = 0
    record()
    rows = 2
    record()

    #expect(tracking == [.motion, .motion, .buttons, .motion])
    #expect(graph.pointerInterest == .motion)
  }

  @Test
  func `a press and a move over a scroll view's blank cells reach what lies beneath`() {
    let told = Told()
    let graph = makeGraph {
      ZStack(alignment: .topLeading) {
        Pad("under", told: told, width: 10, interest: [.presses, .motion])
        ScrollView {
          Text("a\nb\nc")
        }
        .frame(height: 2)
      }
    }

    let table = routingTable(
      [
        pointer(.press(.left), 5, 0), pointer(.move, 5, 0), pointer(.scroll(.down), 5, 0),
      ],
      in: graph)

    #expect(
      table == [
        "press(5,0) handled hit under [under] hit [under]",
        "move(5,0) handled hit under [under] hit [under]",
        "scroll(5,0) handled hit - [] hit []",
      ])
    #expect(told.lines == ["under: press 5,0", "under: move 5,0"])
  }

  @Test
  func
    `a scroll view that fits, shows no cell, or is inert asks for nothing and takes no turn`()
  {
    let told = Told()
    for (name, root) in [
      ("fits", AnyView(ScrollView { Text("a\nb") }.frame(height: 2))),
      ("no cell", AnyView(ScrollView { Text("a\nb\nc") }.frame(height: 0))),
      ("inert", AnyView(ScrollView { Text("a\nb\nc") }.frame(height: 2).inert())),
    ] {
      let graph = makeGraph { root }

      let disposition = graph.dispatch(pointer(.scroll(.down), 5, 0))

      #expect(graph.pointerTracking == .none, "\(name)")
      #expect(disposition == .ignored, "\(name)")
    }
    #expect(told.lines.isEmpty)
  }

  @Test(arguments: [false, true])
  func
    `the second press of a double press reaches no view once the first press hid its taker`(
      removesRow: Bool
    )
  {
    let told = Told()
    var showsCard = false
    let graph = makeGraph {
      ZStack(alignment: .topLeading) {
        if !(removesRow && showsCard) {
          Pad("row", told: told, width: 5, acts: true)
        }
        if showsCard {
          Pad("card", told: told, width: 5)
        }
      }
    }
    func click(at milliseconds: Int) -> [String] {
      let time = Duration.milliseconds(milliseconds)
      return [pointer(.press(.left), 1, 0), pointer(.release(.left), 1, 0)].map { event in
        let disposition = graph.dispatch(event, at: time)
        return "\(name(of: event)) \(disposition)"
      }
    }

    // The first press opens a card over the row, as a tap that shows a row's card does.
    _ = click(at: 0)
    showsCard = true
    graph.update()
    graph.layoutIfNeeded()
    let continued = click(at: 100) + click(at: 200)
    let fresh = click(at: 2_000)

    #expect(
      continued == [
        "press(1,0) ignored", "release(1,0) ignored", "press(1,0) ignored",
        "release(1,0) ignored",
      ])
    #expect(fresh == ["press(1,0) handled", "release(1,0) handled"])
    #expect(
      told.lines == [
        "row: press 1,0", "row: release 1,0", "card: press 1,0", "card: release 1,0",
      ])
  }

  @Test
  func `a press reaches no view once a taker that acted earlier in the click has gone`() {
    let told = Told()
    var acts = true
    var showsCard = false
    let graph = makeGraph {
      if showsCard {
        Pad("card", told: told, width: 5)
      } else {
        Pad("row", told: told, width: 5, acts: acts)
      }
    }
    func click(at milliseconds: Int) {
      for event in [pointer(.press(.left), 1, 0), pointer(.release(.left), 1, 0)] {
        graph.dispatch(event, at: .milliseconds(milliseconds))
      }
    }
    func update() {
      graph.update()
      graph.layoutIfNeeded()
    }

    // The first press acts, the second takes the row without acting, and only then does
    // the card the first press asked for come over the row.
    click(at: 0)
    acts = false
    update()
    click(at: 100)
    showsCard = true
    update()
    click(at: 200)

    #expect(
      told.lines == [
        "row: press 1,0", "row: release 1,0", "row: press 1,0 x2",
        "row: release 1,0 x2",
      ])
  }

  @Test
  func
    `a press reaches the view that replaced its taker as a single press when the taker did not act`()
  {
    let told = Told()
    var playing = false
    let graph = makeGraph {
      if playing {
        Pad("pause", told: told, width: 5)
      } else {
        Pad("play", told: told, width: 5)
      }
    }

    for milliseconds in [0, 100] {
      for event in [pointer(.press(.left), 1, 0), pointer(.release(.left), 1, 0)] {
        graph.dispatch(event, at: .milliseconds(milliseconds))
      }
      playing.toggle()
      graph.update()
      graph.layoutIfNeeded()
    }

    #expect(
      told.lines == [
        "play: press 1,0", "play: release 1,0", "pause: press 1,0", "pause: release 1,0",
      ])
  }
}
