import TernCore
import TernWire
import TesseraCore

import enum TesseraLayout.Axis

/// What one walk of a described tree sends: the regions, and for each wire id the graph
/// node it stands for.
package struct SurfaceView: Equatable {
  /// The regions, each node's id derived as the reconciler derives it.
  package var regions: SurfaceRegions

  /// The graph node behind each wire id of ``regions``: the described view, or the root
  /// of a cells node. A column the walk adds around a region's content has none.
  package var identities: [String: NodeIdentity]

  /// The cells nodes, in tree order: each one's wire id and graph node.
  package var cells: [CellsNode]

  package init(
    regions: SurfaceRegions = SurfaceRegions(),
    identities: [String: NodeIdentity] = [:],
    cells: [CellsNode] = []
  ) {
    self.regions = regions
    self.identities = identities
    self.cells = cells
  }
}

/// A cells node of a walk: the wire id it is sent under and the graph node it draws.
package struct CellsNode: Equatable {
  package var id: String
  package var identity: NodeIdentity

  package init(id: String, identity: NodeIdentity) {
    self.id = id
    self.identity = identity
  }
}

/// The walk from a described tree to the regions of a TSP surface.
///
/// The app's root goes into `main`. A region's root is a `col`: when the tree's root is
/// not one column, the walk wraps what the root holds in one. Every id is the one
/// `SurfaceRegions.childID` derives from the node's place, its `key` prop being the
/// described node's key. A named slot's content follows the node's children, under the key
/// of the slot's wire name, in a `row` when it is several nodes; the node's prop of that
/// name holds the content's id. An empty slot is left out, and so is its prop. A node that
/// has left, as a toast whose time is up, is left out too, and the siblings after it keep
/// their ids: one without a key is sent its own place as its key.
package struct SurfaceWalk {
  /// The wire form of each described view.
  package var lowering: Lowering

  /// The props of each cells node, by its graph node: the rows it draws.
  package var cellsProps: (NodeIdentity) -> [String: JSONValue]

  package init(
    lowering: Lowering = Lowering(),
    cellsProps: @escaping (NodeIdentity) -> [String: JSONValue] = { _ in [:] }
  ) {
    self.lowering = lowering
    self.cellsProps = cellsProps
  }

  /// The surface `tree`, the described tree of an app's root, becomes.
  package func view(of tree: [DescribedNode]) -> SurfaceView {
    var view = SurfaceView()
    guard tree.contains(where: { !$0.hasLeft }) else {
      return view
    }
    let id = "main"
    if tree.count == 1, tree[0].viewDescription?.role == "col" {
      view.regions.main = node(tree[0], id: id, along: .vertical, into: &view)
    } else {
      view.regions.main = Node(
        id: id, kind: .col,
        children: children(tree, under: id, along: .vertical, into: &view))
    }
    return view
  }

  /// The wire node of `described`, which a stack along `axis` holds.
  private func node(
    _ described: DescribedNode, id: String, along axis: Axis, into view: inout SurfaceView
  ) -> Node {
    view.identities[id] = described.identity
    guard let description = described.viewDescription else {
      view.cells.append(CellsNode(id: id, identity: described.identity))
      var props = lowering.nodeProps(of: described, along: axis)
      props.merge(cellsProps(described.identity)) { _, rows in rows }
      return Node(id: id, kind: Lowering.cellsKind, props: props)
    }
    let lowered = lowering.lower(description, of: described, along: axis)
    // A kind that is not a stack holds its content in a column.
    let contentAxis = Lowering.axis(of: lowered.kind) ?? .vertical
    var props = lowered.props
    var content = children(described.children, under: id, along: contentAxis, into: &view)
    // The place of the next slot's content among the node's children, left ones counted.
    var place = described.children.count
    for (name, held) in described.slots.sorted(by: { $0.key < $1.key }) {
      let wireName = lowered.slots[name] ?? name
      // The wire's `children` are a node's own children, not a slot of a prop of its own.
      if wireName == "children" {
        content += children(
          held, under: id, along: contentAxis, startingAt: place, sentAt: content.count,
          into: &view)
        place += held.count
        continue
      }
      place += 1
      guard held.contains(where: { !$0.hasLeft }) else {
        continue
      }
      let key = JSONValue.string(wireName)
      let slotID = SurfaceRegions.childID(parent: id, key: key, index: content.count)
      var slotNode: Node
      if held.count == 1 {
        slotNode = node(held[0], id: slotID, along: contentAxis, into: &view)
      } else {
        slotNode = Node(
          id: slotID, kind: "row",
          children: children(held, under: slotID, along: .horizontal, into: &view))
      }
      slotNode.props["key"] = key
      props[wireName] = .string(slotID)
      content.append(slotNode)
    }
    return Node(id: id, kind: lowered.kind, props: props, children: content)
  }

  /// The wire nodes of `nodes`, without those that have left. `offset` is the place of the
  /// first of them among its siblings, and `sent` the place the first one sent takes.
  private func children(
    _ nodes: [DescribedNode],
    under parent: String,
    along axis: Axis,
    startingAt offset: Int = 0,
    sentAt sent: Int = 0,
    into view: inout SurfaceView
  ) -> [Node] {
    var content: [Node] = []
    for (index, child) in nodes.enumerated() where !child.hasLeft {
      let place = offset + index
      // A node sent at an earlier place than its own says its own, so its id stays.
      let moved = sent + content.count != place
      let key = (child.key ?? (moved ? String(place) : nil)).map(JSONValue.string)
      let id = SurfaceRegions.childID(parent: parent, key: key, index: place)
      var lowered = node(child, id: id, along: axis, into: &view)
      if let key {
        lowered.props["key"] = key
      }
      content.append(lowered)
    }
    return content
  }
}
