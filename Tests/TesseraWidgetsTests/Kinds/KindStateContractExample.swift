import TesseraCore

@_spi(Kinds) @testable import TesseraWidgets

// The worked example of the kind-state contract, kept here so it compiles as written.

/// A tree's state, written as a value with pure transitions.
package struct ExampleTreeState: Equatable, Sendable {
  package var cursor = 0
  package var open: Set<String> = []

  /// The cursor moved by `delta` over `count` rows, kept on a row.
  func moved(by delta: Int, of count: Int) -> Self {
    var next = self
    next.cursor = max(0, min(cursor + delta, count - 1))
    return next
  }

  /// The state with `id` opened or closed.
  func toggled(_ id: String) -> Self {
    var next = self
    next.open.formSymmetricDifference([id])
    return next
  }
}

/// A tree whose branches open in place, owning its cursor and open set.
/// A tree whose branches open in place, owning its cursor and open set.
package struct ExampleTree: InteractiveKind, StatefulView {
  package static var role: String { "exampleTree" }
  package static var cells: KindCells { .drawn }
  package static var props: [KindProp<Self>] { [] }

  /// The branches, each with the leaves it shows when open.
  let branches: [(id: String, leaves: [String])]
  var onSelect: ((String) -> Void)?
  /// A placeholder the graph replaces with the node's state; not a prop.
  package var viewState = ExampleTreeState()

  /// Derived from the state, so a computed property over `viewState`, never set in `init`.
  var visibleIDs: [String] {
    branches.flatMap { [$0.id] + (viewState.open.contains($0.id) ? $0.leaves : []) }
  }

  package var takesFocus: Bool { true }
  package var pointerEvents: PointerInterest { .presses }

  /// Down only where there is a row below, so the legend follows the cursor.
  package var keys: [KeyDeclaration] {
    var keys = [
      KeyDeclaration(KeyPattern(.enter), label: "open", event: .init(name: "toggle"))
    ]
    if viewState.cursor < visibleIDs.count - 1 {
      keys.append(
        KeyDeclaration(KeyPattern(.down), label: "next", event: .init(name: "down")))
    }
    return keys
  }

  package var stateDescription: [String: DescriptionValue] {
    [
      "cursor": .integer(viewState.cursor),
      "open": .list(viewState.open.sorted().map(DescriptionValue.string)),
    ]
  }

  package var body: some View {
    TesseraCore.Text(visibleIDs.joined(separator: "\n"))
  }

  package func reconcile(_ state: inout ExampleTreeState, isFocused: Bool) {
    state.open.formIntersection(branches.map(\.id))  // drop branches that are gone
    state = state.moved(by: 0, of: visibleIDs.count)  // clamp to the rows left
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .press(.left) = pointer.kind else {
      return nil
    }
    return DescribedEvent(name: "select", value: .integer(pointer.position.row))
  }

  package func receive(_ event: DescribedEvent, state: inout ExampleTreeState)
    -> EventDisposition
  {
    let rows = visibleIDs
    switch (event.name, event.value) {
    case ("down", _): state = state.moved(by: 1, of: rows.count)
    case ("select", .integer(let row)?) where rows.indices.contains(row):
      state.cursor = row
      onSelect?(rows[row])
    case ("toggle", _) where rows.indices.contains(state.cursor):
      state = state.toggled(rows[state.cursor])
    default: return .ignored
    }
    return .handled
  }
}
