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
    Text(name)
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
    if pointer.isFromLabel {
      place += " label"
    }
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

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct PressLabelTests {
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
        "a: press 0,0 label", "a: release 3,-1 label on",
        "a: press 0,0 label", "a: release 2,1 label on",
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
        "a: press 0,0 label", "a: release 1,1 label off",
        "a: press 0,0 label", "a: release 0,0 label on",
      ])
  }

  @Test
  func `a view that takes nothing is passed by, and with none the press goes on`() {
    let told = Told()
    let graph = makeGraph {
      Slot(
        VStack(spacing: 0) {
          Tag(text: "First")
          Control(name: "off", told: told, isOff: true)
          Control(name: "on", told: told)
          VStack(spacing: 0) {
            Tag(text: "Second")
            Control(name: "dead", told: told, isOff: true)
          }
        })
    }

    let first = click(0, 0, in: graph)
    let second = click(0, 3, in: graph)

    #expect(first == .label && second == nil)
    #expect(told.lines == ["on: press 0,0 label", "on: release 0,-2 label on"])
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
    #expect(told.lines == ["x: press 0,0 label", "x: release 0,1 label off"])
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
}
