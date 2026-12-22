import TesseraCore
import TesseraTerminalCore

/// What a press at one cell reaches: the view under it, the views that hold the cell
/// around it, and the order the graph offers the press to the ones that ask for it.
struct HitReading: Encodable, Equatable, Sendable {
  /// One view the press passes.
  struct Entry: Encodable, Equatable, Sendable {
    var path: String
    var type: String
    var role: String?
    var label: String?

    /// The pointer input the view asks for: `presses`, `motion`, `wheel`, `hover`,
    /// `outside-presses`, `outside-wheel`.
    var asks: [String]

    /// `true` for a button pressed from the blank row beside it, which does not hold the
    /// cell; absent for every other view.
    var near: Bool?  // swiftlint:disable:this discouraged_optional_boolean

    /// The view as a failure names it: its path, type, and label.
    var named: String {
      "`\(path)` (\(type)\(label.map { " \"\($0)\"" } ?? ""))"
    }

    /// The entry as one line: the path, then the type and role, then what it asks for.
    var line: String {
      var parts = ["\(path) (\(type)\(role.map { ", role \($0)" } ?? ""))"]
      if let label {
        parts.append("label \"\(label)\"")
      }
      if !asks.isEmpty {
        parts.append("asks \(asks.joined(separator: ", "))")
      }
      if near == true {
        parts.append("(near)")
      }
      return parts.joined(separator: " ")
    }
  }

  var column: Int
  var row: Int

  /// The views that hold the cell, innermost first: the deepest hit target, then each
  /// ancestor. Empty when the cell is on no view.
  var chain: [Entry]

  /// The views the graph offers a press at the cell, in the order it offers them: first the
  /// visible views that ask for presses outside themselves and are not on the chain, the
  /// last in document order first; then the views on the chain that ask for presses,
  /// innermost first; then, marked ``Entry/near``, the button that takes the press from the
  /// blank row beside it. A view that takes the press ends the offer, so a later one is only
  /// offered what an earlier one did not take.
  var offered: [Entry]

  /// The view a press reaches: ``under``, or the button that takes the press from the blank
  /// row beside it when no other view takes the press. A view on the chain takes it when it
  /// has an event for a press at the cell, and a view that asks for presses outside itself
  /// is held to take every one.
  var reaches: Entry?

  /// The view the cell belongs to: the innermost view on the chain that the projection
  /// describes, as it does every kind, or the innermost view when none is described.
  var under: Entry?

  /// Reads what a press at `position` reaches in `host`.
  @MainActor
  static func read(at position: TerminalPosition, in host: any ScenarioHost) -> Self {
    let projection = host.projection
    let nodes = Dictionary(
      projection.nodes.map { ($0.path, $0) }
    ) { first, _ in first }
    let interests = host.diagnostics.nodes
    var interest: [String: PointerInterest] = [:]
    for node in interests {
      interest[node.identity.description] = node.pointerInterest
    }

    func entry(_ path: String) -> Entry {
      let node = nodes[path]
      let asked = interest[path] ?? []
      let names: [(PointerInterest, String)] = [
        (.presses, "presses"), (.motion, "motion"), (.wheel, "wheel"),
        (.outsidePresses, "outside-presses"), (.outsideWheel, "outside-wheel"),
        (.hover, "hover"),
      ]
      return Entry(
        path: path, type: node?.type ?? "?", role: node?.role, label: node?.label,
        asks: names.filter { asked.contains($0.0) }.map(\.1))
    }

    let hit = host.hitPath(at: position)
    let paths = hit.map(\.description)
    let onChain = Set(paths)
    // The graph offers a press to the views that ask for presses outside themselves in
    // reverse document order, and skips a hidden view and everything under it. This reads
    // the same set from the diagnostics' node list, so it relies on two facts of the
    // graph: a hidden view has an empty clip, which is the test used here for "visible",
    // and that list is in document order, the order the graph walks.
    let outside = interests.reversed().filter { node in
      node.pointerInterest.contains(.outsidePresses) && !node.clip.isEmpty
        && !onChain.contains(node.identity.description)
    }.map { entry($0.identity.description) }
    let presses = paths.filter { interest[$0]?.contains(.presses) == true }.map(entry)
    let described = Set(projection.nodes.filter { $0.props != nil }.map(\.path))
    let chain = paths.map(entry)
    let under = chain.first { described.contains($0.path) } ?? chain.first
    var near = host.nearPress(at: position).map { entry($0.description) }
    near?.near = true
    let isTaken =
      !outside.isEmpty || hit.contains { host.pressEvent(at: position, to: $0) != nil }
    return Self(
      column: position.column, row: position.row, chain: chain,
      offered: outside + presses + (near.map { [$0] } ?? []),
      reaches: isTaken ? under : near ?? under, under: under)
  }
}
