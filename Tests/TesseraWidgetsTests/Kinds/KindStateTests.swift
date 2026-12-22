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

  var keyBindings: [KeyDeclaration] {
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
    graph.focus(graph.focusOrder[0])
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
    graph.focus(graph.focusOrder[0])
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
    _ = graph.dispatch(key(.down))
    _ = graph.dispatch(key(.down))
    let atBottom = labels()

    #expect(atTop == ["down", "pick"])
    #expect(inside == ["up", "down", "pick"])
    #expect(atBottom == ["up", "pick"])
  }

  @Test
  func `the state outlives hiding and focus loss and leaves with its node`() {
    let app = ListApp()
    let graph = app.graph()
    let list = graph.focusedIdentity
    for event in [key(.down), key(.down)] {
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

    // The list added again is the only view that takes focus, so it has focus again, and
    // its cursor starts afresh.
    #expect(list != nil)
    #expect(whileHidden == .integer(2))
    #expect(shownAgain == .integer(2))
    #expect(graph.focusedIdentity == list)
    #expect(cursor(in: graph) == .integer(0))
  }
}

// MARK: - An equatable tree

/// What the graph asked of one fold: how often it reconciled the state and evaluated the
/// body, and whether each reconcile was told the fold has focus.
private final class FoldLog {
  var reconciles = 0
  var bodies = 0
  var focus: [Bool] = []
}

/// A fold's cursor over its visible rows, its open branches, and whether it is locked,
/// which takes it out of the focus order.
private struct FoldState: Equatable, Sendable {
  var cursor = 0
  var open: Set<String> = []
  var locked = false
}

/// A branch of a fold and the leaves it shows when open.
private struct Branch: Equatable {
  let id: String
  let leaves: [String]
}

/// A two-level tree that owns its cursor and open branches and compares equal by value, so
/// the graph skips it when the app builds it again unchanged. Its first row shows `*` while
/// it has focus; its reconcile reads its visible rows, which the open branches decide.
private struct Fold: Equatable, InteractiveKind, StatefulView {
  static var role: String { "fold" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] {
    [KindProp("label", \.label)]
  }

  let label: String
  let branches: [Branch]
  let log: FoldLog
  var viewState = FoldState()

  /// The ids of the rows the fold shows: each branch, followed by its leaves when open.
  var visibleIDs: [String] {
    branches.flatMap { [$0.id] + (viewState.open.contains($0.id) ? $0.leaves : []) }
  }

  var takesFocus: Bool {
    !viewState.locked
  }

  var keyBindings: [KeyDeclaration] {
    [
      KeyDeclaration(KeyPattern(.down), label: "down", event: .init(name: "down")),
      KeyDeclaration(
        KeyPattern(.character("o")), label: "open", event: .init(name: "open")),
      KeyDeclaration(
        KeyPattern(.character("l")), label: "lock", event: .init(name: "lock")),
    ]
  }

  var pointerEvents: PointerInterest {
    .presses
  }

  var stateDescription: [String: DescriptionValue] {
    ["cursor": .integer(viewState.cursor)]
  }

  var body: some View {
    log.bodies += 1
    return EnvironmentReader { environment in
      let rows = visibleIDs.enumerated().map {
        ($0.offset == viewState.cursor ? ">" : " ") + $0.element
      }
      return TesseraCore.Text(
        ([environment.isFocused ? "*" : "-"] + rows).joined(separator: "\n"))
    }
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.label == rhs.label && lhs.branches == rhs.branches
      && lhs.viewState == rhs.viewState
  }

  func reconcile(_ state: inout FoldState, isFocused: Bool) {
    log.reconciles += 1
    log.focus.append(isFocused)
    state.cursor = max(0, min(state.cursor, visibleIDs.count - 1))
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press(.left), .drag(.left):
      DescribedEvent(name: "set", value: .integer(pointer.position.row - 1))
    default: nil
    }
  }

  func receive(_ event: DescribedEvent, state: inout FoldState) -> EventDisposition {
    let rows = visibleIDs
    switch (event.name, event.value) {
    case ("down", _): state.cursor = min(state.cursor + 1, rows.count - 1)
    case ("open", _) where rows.indices.contains(state.cursor):
      state.open.formSymmetricDifference([rows[state.cursor]])
    case ("lock", _): state.locked = true
    case ("set", .integer(let row)?) where rows.indices.contains(row): state.cursor = row
    default: return .ignored
    }
    return .handled
  }
}

/// An app holding a column of folds, named by their labels, each with the same branches.
private final class FoldApp: Application {
  var names = ["p"]
  var logs: [String: FoldLog] = [:]
  let branches = [Branch(id: "a", leaves: ["a1", "a2"]), Branch(id: "b", leaves: [])]

  var body: some View {
    VStack(spacing: 0) {
      ForEach(names, id: \.self) { name in
        Fold(label: name, branches: self.branches, log: self.log(name))
      }
    }
  }

  func log(_ name: String) -> FoldLog {
    if let log = logs[name] {
      return log
    }
    let log = FoldLog()
    logs[name] = log
    return log
  }

  func apply(_ event: InputEvent) {}

  func graph() -> ViewGraph {
    let graph = ViewGraph(root: { self.body }, size: TerminalSize(columns: 8, rows: 5))
    graph.layoutIfNeeded()
    return graph
  }
}

/// The cursor of the fold labelled `name`, as the projection reads it.
@MainActor
private func cursor(of name: String, in graph: ViewGraph) -> DescriptionValue? {
  graph.diagnostics.nodes.first { $0.viewDescription?.label == name }?.viewState["cursor"]
}

/// Runs each of `events` as one step of `app`.
@MainActor
private func run(_ events: [InputEvent], _ app: some Application, _ graph: ViewGraph) {
  for event in events {
    Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
  }
}

private func character(_ character: Character) -> InputEvent {
  .key(Key(code: .character(character)))
}

// MARK: - Nested kinds

/// Counts the body evaluations of a nested pair.
private final class NestCounts {
  var outer = 0
  var inner = 0
}

/// A kind that counts X presses it ignores, inside a kind that counts them too.
private struct Inner: InteractiveKind, StatefulView {
  static var role: String { "inner" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] { [] }

  let counts: NestCounts
  var viewState = 0

  var takesFocus: Bool {
    true
  }

  var keyBindings: [KeyDeclaration] {
    [KeyDeclaration(KeyPattern(.character("x")), label: "x", event: .init(name: "x"))]
  }

  var body: some View {
    counts.inner += 1
    return TesseraCore.Text("inner \(viewState)")
  }

  func receive(_ event: DescribedEvent, state: inout Int) -> EventDisposition {
    state += 1
    return .ignored
  }
}

/// A kind that counts X presses and holds an ``Inner``.
private struct Outer: InteractiveKind, StatefulView {
  static var role: String { "outer" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] { [] }

  let counts: NestCounts
  var viewState = 0

  var keyBindings: [KeyDeclaration] {
    [KeyDeclaration(KeyPattern(.character("x")), label: "x", event: .init(name: "x"))]
  }

  var body: some View {
    counts.outer += 1
    return VStack(spacing: 0) {
      TesseraCore.Text("outer \(viewState)")
      Inner(counts: counts)
    }
  }

  func receive(_ event: DescribedEvent, state: inout Int) -> EventDisposition {
    state += 1
    return .handled
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct FoldStateTests {
  @Test
  func `reconcile reads what the current state derives, not the placeholder`() {
    let app = FoldApp()
    let graph = app.graph()

    run([key(.tab), character("o"), key(.down), key(.down), key(.down)], app, graph)

    #expect(cursor(of: "p", in: graph) == .integer(3))
    #expect(screen(of: graph) == ["*", " a", " a1", " a2", ">b"])
  }

  @Test
  func `steps that change nothing reconcile no state`() {
    let app = FoldApp()
    let graph = app.graph()
    run([key(.tab), key(.down)], app, graph)
    let log = app.log("p")
    let reconciles = log.reconciles
    let bodies = log.bodies

    run(Array(repeating: character("z"), count: 10), app, graph)

    #expect(log.reconciles == reconciles)
    #expect(log.bodies == bodies)
    #expect(screen(of: graph) == ["*", " a", ">b", "", ""])
  }

  @Test
  func `a change of an equatable kind draws through a step`() {
    let app = FoldApp()
    let graph = app.graph()

    run([key(.tab), key(.down)], app, graph)

    #expect(screen(of: graph) == ["*", " a", ">b", "", ""])
  }

  @Test
  func `a reordered fold keeps its state and one added again starts afresh`() {
    let app = FoldApp()
    app.names = ["p", "q"]
    let graph = app.graph()
    run([key(.down)], app, graph)

    app.names = ["q", "p"]
    graph.update()
    let reordered = (cursor(of: "p", in: graph), cursor(of: "q", in: graph))
    app.names = ["q"]
    graph.update()
    app.names = ["q", "p"]
    graph.update()

    #expect(reordered.0 == .integer(1))
    #expect(reordered.1 == .integer(0))
    #expect(cursor(of: "p", in: graph) == .integer(0))
  }

  @Test
  func `moving focus away tells reconcile the fold lost it`() {
    let app = FoldApp()
    app.names = ["p", "q"]
    let graph = app.graph()

    let focused = app.log("p").focus.last
    run([key(.tab)], app, graph)

    #expect(focused == true)
    #expect(app.log("p").focus.last == false)
    #expect(app.log("q").focus.last == true)
  }

  @Test
  func `a drag under capture moves the cursor`() {
    let app = FoldApp()
    let graph = app.graph()
    run([key(.tab), character("o")], app, graph)

    run(
      [
        .mouse(
          MouseEvent(kind: .press(.left), position: TerminalPosition(column: 1, row: 1))),
        .mouse(
          MouseEvent(kind: .drag(.left), position: TerminalPosition(column: 9, row: 3))),
      ], app, graph)

    #expect(cursor(of: "p", in: graph) == .integer(2))
    #expect(screen(of: graph) == ["*", " a", " a1", ">a2", " b"])
  }

  @Test
  func `a click below the last row changes nothing`() {
    let app = FoldApp()
    let graph = app.graph()

    let disposition = graph.dispatch(click(row: 4))

    #expect(disposition == .ignored)
    #expect(cursor(of: "p", in: graph) == .integer(0))
  }

  @Test
  func `a change that makes the focused fold unfocusable moves focus off it at once`() {
    let app = FoldApp()
    let graph = app.graph()
    run([key(.tab)], app, graph)

    run([character("l")], app, graph)

    #expect(graph.focusedIdentity == nil)
    #expect(app.log("p").focus.last == false)
    #expect(screen(of: graph) == ["-", ">a", " b", "", ""])
  }

  @Test
  func `a change to a kind and the kind around it evaluates each body once`() {
    let counts = NestCounts()
    let graph = ViewGraph(
      root: { Outer(counts: counts) }, size: TerminalSize(columns: 8, rows: 5))
    graph.layoutIfNeeded()
    graph.focus(graph.focusOrder[0])
    graph.update()
    _ = screen(of: graph)
    let before = (counts.outer, counts.inner)

    let disposition = graph.dispatch(character("x"))
    let drawn = screen(of: graph)

    #expect(disposition == .handled)
    #expect(drawn == ["outer 1", "inner 1", "", "", ""])
    #expect(counts.outer == before.0 + 1)
    #expect(counts.inner == before.1 + 1)
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct KindStateContractExampleTests {
  @Test
  func
    `the worked example opens a branch and survives clicks below it and an empty tree`()
  {
    var selected: [String] = []
    let empty = ViewGraph(
      root: { ExampleTree(branches: []) }, size: TerminalSize(columns: 8, rows: 5))
    empty.layoutIfNeeded()
    let tree = ViewGraph(
      root: {
        ExampleTree(branches: [("a", ["a1"]), ("b", [])]) { selected.append($0) }
      },
      size: TerminalSize(columns: 8, rows: 5))
    tree.layoutIfNeeded()

    for event in [key(.tab), key(.enter), key(.down), click(row: 4)] {
      _ = empty.dispatch(event)
    }
    for event in [key(.tab), key(.enter), click(row: 4), click(row: 2)] {
      _ = tree.dispatch(event)
    }

    #expect(screen(of: empty) == ["", "", "", "", ""])
    #expect(screen(of: tree) == ["a", "a1", "b", "", ""])
    #expect(selected == ["b"])
    #expect(
      tree.diagnostics.nodes.first { $0.viewDescription?.role == "exampleTree" }?
        .viewState
        == ["cursor": .integer(2), "open": .list([.string("a")])])
  }
}
