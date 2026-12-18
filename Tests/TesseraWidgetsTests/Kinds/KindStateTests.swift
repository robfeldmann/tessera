import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A list's cursor, as a kind's state is written: a value with transition functions.
private struct ListCursor: Equatable, Sendable {
  var row = 0

  /// The cursor moved by `delta` rows of `count`, kept on a row.
  func moved(by delta: Int, of count: Int) -> Self {
    Self(row: row + delta).clamped(to: count)
  }

  /// The cursor kept on one of `count` rows.
  func clamped(to count: Int) -> Self {
    Self(row: max(0, min(row, count - 1)))
  }
}

/// Counts body evaluations, by view.
private final class Bodies {
  var root = 0
  var list = 0
  var sibling = 0
}

/// A list that owns its cursor: Up and Down move it and are declared only where they can,
/// a click sets it, Return reports the row under it to the app, and rows that shrink clamp
/// it.
private struct CursorList: InteractiveKind, StatefulView {
  static var role: String { "cursorList" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] {
    [KindProp("label", \.label)]
  }

  let label: String
  let rows: [String]
  let bodies: Bodies
  let pick: (String) -> Void
  var viewState = ListCursor()

  var takesFocus: Bool {
    true
  }

  var keys: [KeyDeclaration] {
    var keys: [KeyDeclaration] = []
    if viewState.row > 0 {
      keys.append(KeyDeclaration(KeyPattern(.up), label: "up", event: .init(name: "up")))
    }
    if viewState.row < rows.count - 1 {
      keys.append(
        KeyDeclaration(KeyPattern(.down), label: "down", event: .init(name: "down")))
    }
    keys.append(
      KeyDeclaration(KeyPattern(.enter), label: "pick", event: .init(name: "pick")))
    return keys
  }

  var pointerEvents: PointerInterest {
    .presses
  }

  var stateDescription: [String: DescriptionValue] {
    ["cursor": .integer(viewState.row)]
  }

  var body: some View {
    bodies.list += 1
    let lines = rows.enumerated().map {
      ($0.offset == viewState.row ? ">" : " ") + $0.element
    }
    return TesseraCore.Text(lines.joined(separator: "\n"))
  }

  func reconcile(_ state: inout ListCursor, isFocused: Bool) {
    state = state.clamped(to: rows.count)
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .press(.left) = pointer.kind else {
      return nil
    }
    return DescribedEvent(name: "set", value: .integer(pointer.position.row))
  }

  func receive(_ event: DescribedEvent, state: inout ListCursor) -> EventDisposition {
    switch (event.name, event.value) {
    case ("up", _): state = state.moved(by: -1, of: rows.count)
    case ("down", _): state = state.moved(by: 1, of: rows.count)
    case ("set", .integer(let row)?): state = ListCursor(row: row).clamped(to: rows.count)
    case ("pick", _): pick(rows[state.row])
    default: return .ignored
    }
    return .handled
  }
}

/// A view that only counts its body evaluations.
private struct Sibling: View {
  let bodies: Bodies

  var body: some View {
    bodies.sibling += 1
    return TesseraCore.Text("sibling")
  }
}

/// An app holding the list's rows, whether the list is shown and hidden, and what it
/// picked.
private final class ListApp: Application {
  var rows = ["a", "b", "c", "d"]
  var isShown = true
  var isHidden = false
  var picked: [String] = []
  let bodies = Bodies()

  var body: some View {
    VStack(spacing: 0) {
      Sibling(bodies: bodies)
      if isShown {
        CursorList(label: "list", rows: rows, bodies: bodies) { self.picked.append($0) }
          .hidden(isHidden)
      }
    }
  }

  func apply(_ event: InputEvent) {}

  func graph() -> ViewGraph {
    let graph = ViewGraph(
      root: {
        self.bodies.root += 1
        return self.body
      },
      size: TerminalSize(columns: 8, rows: 5)
    )
    graph.layoutIfNeeded()
    return graph
  }
}

private func key(_ code: KeyCode) -> InputEvent {
  .key(Key(code: code))
}

private func click(row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: .press(.left), position: TerminalPosition(column: 1, row: row)))
}

/// The list's cursor as the projection reads it, or `nil` when the list is not in the
/// graph.
@MainActor
private func cursor(in graph: ViewGraph) -> DescriptionValue? {
  graph.diagnostics.nodes.first { $0.viewDescription?.role == "cursorList" }?
    .viewState["cursor"]
}

/// The rows of the screen `graph` draws, after it laid out.
@MainActor
private func screen(of graph: ViewGraph) -> [String] {
  let size = TerminalSize(columns: 8, rows: 5)
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<size.rows).map { row in
    String(
      (0..<size.columns).map { column -> Character in
        if case .grapheme(let text)? = buffer.cell(row: row, column: column)?.content {
          return text.first ?? " "
        }
        return " "
      }
    ).trimmingSuffix()
  }
}

extension String {
  fileprivate func trimmingSuffix() -> String {
    String(reversed().drop { $0 == " " }.reversed())
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct KindStateTests {
  @Test
  func `keys move the cursor and a click sets it, without the app's state`() {
    let app = ListApp()
    let graph = app.graph()

    for event in [key(.tab), key(.down), key(.down)] {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    let afterKeys = screen(of: graph)
    Step.run(app, graph: graph, event: click(row: 2), isolation: MainActor.shared)
    Step.run(app, graph: graph, event: key(.enter), isolation: MainActor.shared)

    #expect(afterKeys == ["sibling", " a", " b", ">c", " d"])
    #expect(cursor(in: graph) == .integer(1))
    #expect(screen(of: graph) == ["sibling", " a", ">b", " c", " d"])
    #expect(app.picked == ["b"])
  }

  @Test
  func `a change of state draws its node again and evaluates no other body`() {
    let app = ListApp()
    let graph = app.graph()
    graph.focus(graph.focusOrder.first)
    graph.update()
    _ = screen(of: graph)
    let before = (app.bodies.root, app.bodies.sibling, app.bodies.list)

    let disposition = graph.dispatch(key(.down))
    let drawn = screen(of: graph)

    #expect(disposition == .handled)
    #expect(drawn == ["sibling", " a", ">b", " c", " d"])
    #expect(app.bodies.root == before.0)
    #expect(app.bodies.sibling == before.1)
    #expect(app.bodies.list == before.2 + 1)
  }

  @Test
  func `an event that leaves the state as it was draws nothing again`() {
    let app = ListApp()
    let graph = app.graph()
    graph.focus(graph.focusOrder.first)
    graph.update()
    _ = screen(of: graph)
    let list = app.bodies.list

    let disposition = graph.dispatch(click(row: 1))

    #expect(disposition == .handled)
    #expect(!graph.needsRender)
    #expect(!graph.needsLayout)
    #expect(app.bodies.list == list)
  }

  @Test
  func `rows that shrink under the cursor clamp it before the list draws`() {
    let app = ListApp()
    let graph = app.graph()
    for event in [key(.tab), key(.down), key(.down), key(.down)] {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }

    app.rows = ["a", "b"]
    graph.update()

    #expect(cursor(in: graph) == .integer(1))
    #expect(screen(of: graph) == ["sibling", " a", ">b", "", ""])
  }

  @Test
  func `the declared keys follow the cursor`() {
    let app = ListApp()
    let graph = app.graph()
    func labels() -> [String] {
      graph.keyDeclarations().map(\.declaration.label)
    }

    let atTop = labels()
    for event in [key(.tab), key(.down)] {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    let inside = labels()
    graph.dispatch(key(.down))
    graph.dispatch(key(.down))
    let atBottom = labels()

    #expect(atTop == ["down", "pick"])
    #expect(inside == ["up", "down", "pick"])
    #expect(atBottom == ["up", "pick"])
  }

  @Test
  func `the state outlives hiding and focus loss and leaves with its node`() {
    let app = ListApp()
    let graph = app.graph()
    for event in [key(.tab), key(.down), key(.down)] {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }

    app.isHidden = true
    graph.update()
    graph.layoutIfNeeded()
    let whileHidden = cursor(in: graph)
    app.isHidden = false
    graph.update()
    graph.layoutIfNeeded()
    let shownAgain = cursor(in: graph)
    app.isShown = false
    graph.update()
    app.isShown = true
    graph.update()

    #expect(whileHidden == .integer(2))
    #expect(shownAgain == .integer(2))
    #expect(graph.focusedIdentity == nil)
    #expect(cursor(in: graph) == .integer(0))
  }
}
