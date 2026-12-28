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

    /// The name of the layer the view owns: its role, or its type when it has none.
    var layerName: String {
      "`\(role ?? type)`"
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

  /// The number of the open layer drawn at the cell, as ``Projection/layers`` lists them
  /// from 1; absent for a cell of the page.
  var layer: Int?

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

  /// The owner of the layer a press at the cell asks to close as it reaches nothing, because
  /// no view takes the press and the cell is outside that layer, an exclusive one, or on
  /// it, a passive one; absent when a press closes none.
  var closes: Entry?

  /// The owners of the companion layers a press at the cell asks to close because it is
  /// beside them, the topmost first; the press goes on all the same.
  var closesBeside: [Entry]

  /// The owner of the inert layer drawn at the cell, which takes no press and keeps it from
  /// the views under it; absent when no such layer is there or a press closes another.
  var blockedBy: Entry?

  /// The described views a press does not reach because it closes a layer or lands on an
  /// inert one: those of the page and of the layers under that layer that hold the cell,
  /// the last drawn first. Empty for every other press.
  var covers: [Entry]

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
        (.hover, "hover"), (.watchedPresses, "watched-presses"),
        (.hoverWithin, "hover-within"),
      ]
      return Entry(
        path: path, type: node?.type ?? "?", role: node?.role, label: node?.label,
        asks: names.filter { asked.contains($0.0) }.map(\.1))
    }

    // As the graph does, take the topmost layer whose frame holds the cell for what is
    // drawn there, and the topmost exclusive one above it for the one a press is outside.
    var layer: Int?
    var outsideOf: (number: Int, layer: Projection.Layer)?
    for (index, open) in projection.layers.enumerated().reversed() {
      if open.frame?.rect.contains(position) == true {
        layer = index + 1
        break
      }
      if outsideOf == nil, open.takesKeys {
        outsideOf = (index + 1, open)
      }
    }
    let drawn = layer.map { (number: $0, layer: projection.layers[$0 - 1]) }
    let inertLayer = drawn.flatMap { $0.layer.inert == true ? $0 : nil }
    let passiveLayer = drawn.flatMap {
      $0.layer.inert != true && $0.layer.policy == "passive" ? $0 : nil
    }
    // Under an exclusive layer only its views and those of the layers above it take input,
    // and the views of a companion or a passive layer ask for no press outside themselves.
    // A press outside an exclusive layer, or on an inert or a passive one, is offered to
    // none outside itself.
    let keyLayer = projection.layers.lastIndex(where: \.takesKeys).map { $0 + 1 } ?? 0
    func asksOutside(_ number: Int) -> Bool {
      guard number >= keyLayer, number > 0 else {
        return number == keyLayer
      }
      let policy = projection.layers[number - 1].policy
      return policy == "exclusive" || policy == "shared"
    }
    let hit = host.hitPath(at: position)
    let paths = hit.map(\.description)
    let onChain = Set(paths)
    // The graph offers a press to the views that ask for presses outside themselves in
    // reverse document order, and skips a hidden view and everything under it. This reads
    // the same set from the diagnostics' node list, so it relies on two facts of the
    // graph: a hidden view has an empty clip, which is the test used here for "visible",
    // and that list is in document order, the order the graph walks.
    let outside =
      outsideOf == nil && inertLayer == nil && passiveLayer == nil
      ? interests.reversed().filter { node in
        let path = node.identity.description
        return node.pointerInterest.contains(.outsidePresses) && !node.clip.isEmpty
          && !onChain.contains(path)
          && asksOutside(nodes[path]?.layer ?? 0)
      }.map { entry($0.identity.description) }
      : []
    let presses = paths.filter { interest[$0]?.contains(.presses) == true }.map(entry)
    let described = Set(projection.nodes.filter { $0.props != nil }.map(\.path))
    let chain = paths.map(entry)
    let under = chain.first { described.contains($0.path) } ?? chain.first
    var near = host.nearPress(at: position).map { entry($0.description) }
    near?.near = true
    let isTaken =
      !outside.isEmpty || hit.contains { host.pressEvent(at: position, to: $0) != nil }
    var reaches = isTaken ? under : near ?? under
    var closes: Entry?
    var blockedBy: Entry?
    var covers: [Entry] = []
    func covered(byLayer number: Int) -> [Entry] {
      projection.nodes.reversed().filter { node in
        described.contains(node.path) && (node.layer ?? 0) < number
          && node.clip.rect.contains(position)
      }.map { entry($0.path) }
    }
    // Outside an exclusive layer a press reaches the layer's owner, when it is on the
    // owner's cells and the owner takes it, and otherwise only closes the layer.
    if let outsideOf, !isTaken {
      reaches = nil
      closes = entry(outsideOf.layer.owner)
      covers = covered(byLayer: outsideOf.number)
    } else if let passiveLayer, !isTaken, near == nil {
      reaches = nil
      closes = entry(passiveLayer.layer.owner)
      covers = covered(byLayer: passiveLayer.number)
    } else if let inertLayer {
      blockedBy = entry(inertLayer.layer.owner)
      covers = covered(byLayer: inertLayer.number)
    }
    // A press closes the companions above the layer it is on or outside of.
    let above = outsideOf?.number ?? layer ?? 0
    let closesBeside = projection.layers.dropFirst(above).reversed()
      .filter { $0.policy == "companion" && $0.inert != true && $0.frame != nil }
      .map { entry($0.owner) }
    return Self(
      column: position.column, row: position.row, layer: layer, chain: chain,
      offered: outside + presses + (near.map { [$0] } ?? []), reaches: reaches,
      closes: closes, closesBeside: closesBeside, blockedBy: blockedBy, covers: covers,
      under: under)
  }
}
