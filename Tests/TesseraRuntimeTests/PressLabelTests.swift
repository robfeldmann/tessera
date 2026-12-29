import Tessera
import TesseraCore
import TesseraTerminalInput
import Testing

/// What the fixture views were told, one line each.
private final class Told {
  var lines: [String] = []
}

/// A one-row label of what its parent holds.
private struct Tag: Equatable, LeafView, _PressLabelView {
  var text: String

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: text.count, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.write(text, at: TerminalPosition(column: 0, row: 0), style: Style())
  }
}

/// A one-row view that records what it is sent: where, whether from a label, and for a
/// release whether it landed on the view.
private struct Control: DescribedView {
  let name: String
  let told: Told
  var interest: PointerInterest = .presses
  var takesFocus = true
  /// Whether the view takes nothing, as a disabled one.
  var isOff = false
  var actsOnLabelPress = true

  var viewDescription: ViewDescription {
    ViewDescription(role: "control", label: name)
  }

  var isFocusable: Bool {
    takesFocus && !isOff
  }

  var pointerInterest: PointerInterest {
    interest
  }

  var body: some View {
    TextRows(name)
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
    var place = "\(pointer.position.column),\(pointer.position.row)"
    if pointer.kind == .release(.left) {
      place += pointer.isOnPressedView ? " on" : " off"
    }
    return DescribedEvent(name: kind, value: .string(place))
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard !isOff, case .string(let place) = event.value else {
      return .ignored
    }
    told.lines.append("\(name): \(event.name) \(place)")
    return .handled
  }
}

private func pointer(_ kind: MouseEventKind, _ column: Int, _ row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

/// A one-row control that draws `>` before its name while the pointer rests on it.
private struct Lit: DescribedView {
  var isOff = false
  var actsOnLabelPress = true
  var takesFocus = true
  var viewDescription: ViewDescription { ViewDescription(role: "lit", label: "lit") }
  var isFocusable: Bool { takesFocus && !isOff }
  var pointerInterest: PointerInterest { isOff ? [] : [.presses, .hover] }

  var body: some View {
    EnvironmentReader { environment in
      TextRows(environment.hoveredPart == nil ? " lit" : ">lit")
    }
  }

  func hoverPart(at pointer: PointerEvent) -> Int? { 0 }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    DescribedEvent(name: "pointer")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition { .handled }
}

/// A pressable card around a label and the control under it, drawing hover as `Lit` does.
private struct Around: DescribedView {
  var lit = Lit()
  var viewDescription: ViewDescription { ViewDescription(role: "card", label: "card") }
  var pointerInterest: PointerInterest { [.presses, .hover] }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      EnvironmentReader { environment in
        TextRows(environment.hoveredPart == nil ? " card" : ">card")
      }
      VStack(alignment: .leading, spacing: 0) {
        Tag(text: "Label")
        lit
      }
    }
  }

  func hoverPart(at pointer: PointerEvent) -> Int? { 0 }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    DescribedEvent(name: "pointer")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition { .handled }
}

/// The lines of `graph`'s screen that start with `>`.
@MainActor
private func lit(_ graph: ViewGraph) -> [String] {
  graph.update()
  let size = TerminalSize(columns: 20, rows: 8)
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<size.rows).compactMap { row in
    let line = (0..<size.columns).map { column -> String in
      if case .grapheme(let text) = buffer[row, column].content {
        return text
      }
      return " "
    }.joined()
    return line.hasPrefix(">") ? line.trimmingCharacters(in: .whitespaces) : nil
  }
}

@MainActor
private func makeGraph<Root: View>(@ViewBuilder _ root: @escaping () -> Root) -> ViewGraph
{
  let graph = ViewGraph(root: root, size: TerminalSize(columns: 20, rows: 8))
  graph.layoutIfNeeded()
  return graph
}

/// The label of the view that has focus.
@MainActor
private func focused(in graph: ViewGraph) -> String? {
  graph.diagnostics.nodes.first { $0.identity == graph.focusedIdentity }?
    .viewDescription?.label
}

/// Presses and releases the primary button on one cell, and answers what the press did.
@MainActor
private func click(_ column: Int, _ row: Int, in graph: ViewGraph) -> DispatchStage? {
  _ = graph.dispatch(pointer(.press(.left), column, row))
  let stage = graph.lastDispatch?.stage
  _ = graph.dispatch(pointer(.release(.left), column, row))
  return stage
}

/// A view with an open menu in a layer over the middle of the screen.
private struct Menu: DescribedView {
  let told: Told

  var viewDescription: ViewDescription {
    ViewDescription(role: "menu")
  }

  var body: some View {
    TextRows("menu").layer(
      isOpen: true, policy: .exclusive, placement: .screen(.center),
      closeEvent: { _ in DescribedEvent(name: "close", value: .string("now")) },
      content: { TextRows("item") })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("menu: \(event.name)")
    return .handled
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct PressLabelTests {
  @Test
  func `a press on a label with a menu open only closes the menu`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        VStack(spacing: 0) {
          Tag(text: "Label")
          Control(name: "a", told: told)
        }
        Menu(told: told)
      }
    }

    _ = click(0, 0, in: graph)

    #expect(told.lines == ["menu: close"])
  }

  @Test
  func `a press on a label goes to the first view beside it, at its first cell`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Control(name: "other", told: told)
        VStack(spacing: 0) {
          Tag(text: "Label")
          HStack(spacing: 1) {
            Control(name: "a", told: told)
            Control(name: "b", told: told)
          }
          Tag(text: "Note")
        }
      }
    }

    let label = click(3, 1, in: graph)
    let note = click(2, 3, in: graph)

    #expect(label == .label && note == .label)
    #expect(focused(in: graph) == "a")
    #expect(
      told.lines == [
        "a: press 0,0", "a: release 3,-1 on",
        "a: press 0,0", "a: release 2,1 on",
      ])
  }

  @Test
  func `a drag from a label reaches no view, and a release elsewhere is off it`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        VStack(spacing: 0) {
          Tag(text: "Label")
          Control(name: "a", told: told)
        }
        Control(name: "below", told: told)
      }
    }

    _ = graph.dispatch(pointer(.press(.left), 1, 0))
    _ = graph.dispatch(pointer(.drag(.left), 1, 2))
    _ = graph.dispatch(pointer(.release(.left), 1, 2))
    _ = graph.dispatch(pointer(.press(.left), 1, 0))
    _ = graph.dispatch(pointer(.drag(.left), 0, 1))
    _ = graph.dispatch(pointer(.release(.left), 0, 1))

    #expect(
      told.lines == [
        "a: press 0,0", "a: release 1,1 off",
        "a: press 0,0", "a: release 0,0 on",
      ])
  }

  @Test
  func `a label asks the first control alone, and nothing when that one takes nothing`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Tag(text: "Label")
        Control(name: "off", told: told, isOff: true)
        Control(name: "on", told: told)
      }
    }

    let before = focused(in: graph)
    let stage = click(0, 0, in: graph)

    #expect(stage == nil)
    #expect(focused(in: graph) == before)
    #expect(told.lines.isEmpty)
  }

  @Test
  func `a label takes no press of another button`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Tag(text: "Label")
        Control(name: "a", told: told)
      }
    }

    let before = focused(in: graph)
    _ = graph.dispatch(pointer(.press(.right), 0, 0))
    _ = graph.dispatch(pointer(.release(.right), 0, 0))
    _ = graph.dispatch(pointer(.press(.middle), 0, 0))
    _ = graph.dispatch(pointer(.release(.middle), 0, 0))

    #expect(told.lines.isEmpty)
    #expect(focused(in: graph) == before)
  }

  @Test
  func `a press on a label in a label's parent stays in the inner one`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Tag(text: "Outer")
        Control(name: "x", told: told)
        VStack(spacing: 0) {
          Tag(text: "Inner")
          Control(name: "y", told: told)
        }
      }
    }

    _ = click(0, 2, in: graph)
    #expect(focused(in: graph) == "y")
    _ = click(0, 0, in: graph)
    #expect(focused(in: graph) == "x")

    told.lines = []
    _ = graph.dispatch(pointer(.press(.left), 0, 0))
    _ = graph.dispatch(pointer(.release(.left), 0, 2))
    #expect(told.lines == ["x: press 0,0", "x: release 0,1 off"])
  }

  @Test
  func `a view that asks for no presses takes the focus from its label`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Control(name: "first", told: told)
        VStack(spacing: 0) {
          Tag(text: "Label")
          Control(name: "keys", told: told, interest: [])
          Control(name: "pressed", told: told)
        }
      }
    }

    let stage = click(0, 1, in: graph)

    #expect(stage == .focusMove)
    #expect(focused(in: graph) == "keys")
    #expect(told.lines.isEmpty)
  }

  @Test
  func `a label gives a view that acts on no label press its focus and nothing else`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        Control(name: "first", told: told)
        VStack(spacing: 0) {
          Tag(text: "Label")
          Control(name: "value", told: told, actsOnLabelPress: false)
          Control(name: "next", told: told)
        }
      }
    }

    let stage = click(0, 1, in: graph)

    #expect(stage == .focusMove)
    #expect(focused(in: graph) == "value")
    #expect(told.lines.isEmpty)
  }

  @Test
  func `a view scrolled out of sight or inert takes nothing from its label`() {
    let told = Told()
    let graph = makeGraph {
      VStack(spacing: 0) {
        ScrollView(offset: .constant(TerminalPosition(column: 0, row: 0))) {
          VStack(spacing: 0) {
            Tag(text: "Scrolled")
            Control(name: "clipped", told: told)
          }
        }
        .frame(height: 1)
        VStack(spacing: 0) {
          Tag(text: "Inert")
          Control(name: "sample", told: told).inert()
        }
      }
    }

    _ = click(0, 0, in: graph)
    _ = click(0, 1, in: graph)

    #expect(told.lines.isEmpty)
  }

  @Test(arguments: [(false, ">lit"), (true, ">card")])
  func `a label lights what a press on it would act on`(isOff: Bool, expected: String) {
    let graph = makeGraph { Around(lit: Lit(isOff: isOff)) }

    _ = graph.dispatch(pointer(.move, 1, 1))

    #expect(lit(graph).first == expected)
  }

  @Test(arguments: [(true, []), (false, [">card"])])
  func `a label of a view that acts on no label press lights nothing of it`(
    takesFocus: Bool, expected: [String]
  ) {
    let graph = makeGraph {
      Around(lit: Lit(actsOnLabelPress: false, takesFocus: takesFocus))
    }

    _ = graph.dispatch(pointer(.move, 1, 1))

    #expect(lit(graph) == expected)
  }

  @Test
  func `a press held from a label lights its control there and nothing from elsewhere`() {
    let graph = makeGraph { Around() }

    _ = graph.dispatch(pointer(.move, 1, 1))
    _ = graph.dispatch(pointer(.press(.left), 1, 1))
    _ = graph.dispatch(pointer(.drag(.left), 2, 1))
    let fromLabel = lit(graph)
    _ = graph.dispatch(pointer(.release(.left), 2, 1))
    _ = graph.dispatch(pointer(.press(.left), 1, 2))
    _ = graph.dispatch(pointer(.drag(.left), 1, 1))

    #expect(fromLabel == [">lit"])
    #expect(lit(graph).isEmpty)
  }
}
