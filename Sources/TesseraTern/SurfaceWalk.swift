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
///
/// A key the app gave is sent as it is. A key the walk makes, from a node's place or a
/// slot's name, yields to it: when the app gave that key to a sibling, the walk sends
/// `key#n` instead, with the smallest `n` from 1 that the app gave no sibling. So an id
/// of the app's neither meets a sibling's nor changes when siblings come and go.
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

  /// The keys the app gave `siblings`, those that have left among them, so a key made
  /// beside them stays when they go. Empty when the walk makes no key there: each of
  /// `siblings` has one, and no slot is beside them.
  private static func givenKeys(
    of siblings: [DescribedNode], besideSlots: Bool = false
  ) -> Set<String> {
    guard besideSlots || siblings.contains(where: { $0.key == nil }) else {
      return []
    }
    return Set(siblings.lazy.compactMap(\.key))
  }

  /// `made`, a key of the walk's making, or, when the app gave it to a sibling, `made#n`
  /// with the smallest `n` from 1 that the app gave no sibling. Places and slot names
  /// differ from one another, so two keys made this way never meet.
  private static func key(_ made: String, besides given: Set<String>) -> String {
    guard given.contains(made) else {
      return made
    }
    var suffix = 1
    while given.contains("\(made)#\(suffix)") {
      suffix += 1
    }
    return "\(made)#\(suffix)"
  }

  private static func isSpacer(_ described: DescribedNode) -> Bool {
    described.viewDescription?.role == "spacer"
  }

  /// Gives the segments of a status strip, which the app divides with a `Spacer` and ranks
  /// with `layoutPriority`, the wire's `side` and `priority`. `segments` are the nodes of
  /// `described` without the spacers and those that have left.
  private static func sendSides(on segments: inout [Node], of described: [DescribedNode])
  {
    var isRight = false
    var next = segments.startIndex
    for child in described where !child.hasLeft {
      if isSpacer(child) {
        isRight = true
        continue
      }
      if segments[next].kind == "seg" {
        if isRight {
          segments[next].props["side"] = "right"
        }
        if let priority = child.layout?.priority {
          segments[next].props["priority"] = .number(Double(priority))
        }
      }
      next += 1
    }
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
        children: children(
          tree, under: id, along: .vertical, besides: Self.givenKeys(of: tree),
          into: &view))
    }
    return view
  }

  /// The wire node of `described`, which a stack along `axis` holds.
  private func node(
    _ described: DescribedNode, id: String, along axis: Axis, into view: inout SurfaceView
  ) -> Node {
    view.identities[id] = described.identity
    guard let description = described.viewDescription, !description.needsCells else {
      view.cells.append(CellsNode(id: id, identity: described.identity))
      var props = lowering.nodeProps(of: described, along: axis)
      props.merge(cellsProps(described.identity)) { _, rows in rows }
      return Node(id: id, kind: Lowering.cellsKind, props: props)
    }
    let lowered = lowering.lower(description, of: described, along: axis)
    // A kind that is not a stack holds its content in a column.
    let contentAxis = Lowering.axis(of: lowered.kind) ?? .vertical
    var props = lowered.props
    // The wire's `children` are a node's own children, not a slot of a prop of its own.
    var siblings = described.children
    for (name, held) in described.slots
    where (lowered.slots[name] ?? name) == "children" {
      siblings += held
    }
    let given = Self.givenKeys(of: siblings, besideSlots: !described.slots.isEmpty)
    let splits = lowered.kind == "status"
    var content = children(
      splits ? described.children.filter { !Self.isSpacer($0) } : described.children,
      under: id, along: contentAxis, besides: given, into: &view)
    if splits {
      Self.sendSides(on: &content, of: described.children)
    }
    // The place of the next slot's content among the node's children, left ones counted.
    var place = described.children.count
    for (name, held) in described.slots.sorted(by: { $0.key < $1.key }) {
      let wireName = lowered.slots[name] ?? name
      if wireName == "children" {
        content += children(
          held, under: id, along: contentAxis, startingAt: place, sentAt: content.count,
          besides: given, into: &view)
        place += held.count
        continue
      }
      place += 1
      guard held.contains(where: { !$0.hasLeft }) else {
        continue
      }
      let key = JSONValue.string(Self.key(wireName, besides: given))
      let slotID = SurfaceRegions.childID(parent: id, key: key, index: content.count)
      var slotNode: Node
      if held.count == 1 {
        slotNode = node(held[0], id: slotID, along: contentAxis, into: &view)
      } else {
        slotNode = Node(
          id: slotID, kind: "row",
          children: children(
            held, under: slotID, along: .horizontal, besides: Self.givenKeys(of: held),
            into: &view))
      }
      slotNode.props["key"] = key
      props[wireName] = .string(slotID)
      content.append(slotNode)
    }
    return Node(id: id, kind: lowered.kind, props: props, children: content)
  }

  /// The wire nodes of `nodes`, without those that have left. `offset` is the place of the
  /// first of them among its siblings, `sent` the place the first one sent takes, and
  /// `given` the keys the app gave the siblings.
  private func children(
    _ nodes: [DescribedNode],
    under parent: String,
    along axis: Axis,
    startingAt offset: Int = 0,
    sentAt sent: Int = 0,
    besides given: Set<String>,
    into view: inout SurfaceView
  ) -> [Node] {
    var content: [Node] = []
    for (index, child) in nodes.enumerated() where !child.hasLeft {
      let place = offset + index
      var name = child.key
      if name == nil {
        let position = String(place)
        let made = Self.key(position, besides: given)
        // A node sent at an earlier place than its own says its own, so its id stays.
        if made != position || sent + content.count != place {
          name = made
        }
      }
      let key = name.map(JSONValue.string)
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
