/// One node of the described tree: a described view with what its slots hold, or a cells node.
///
/// A cells node stands for a view the described surface cannot draw itself. On such a surface
/// Tessera lays it out and renders it into cells, and the surface shows the rows as they are.
package struct DescribedNode: Equatable, Sendable {
  /// The graph node this stands for: the described view, or the root of the cells.
  package var identity: NodeIdentity

  /// The id the app gave the node, unique among its siblings, or `nil` when it has none.
  ///
  /// It comes from the keyed slots, a `ForEach` key or an `.id(X)`, between the node and the
  /// described node it belongs to, a key in that node's own body included:
  ///
  /// - Under one keyed slot it is that slot's `X`, when the keyed item can hold only one
  ///   node. When it can hold several, `X#p` names the node's place in it: `p` lists, joined
  ///   by `.`, the node's position in each view below the slot that holds several views,
  ///   such as a `TupleView`. A node's key so stays the same when another node of the item
  ///   appears or disappears: in `ForEach { if show { Divider() }; Text(…) }` the text is
  ///   always `X#1`.
  /// - Under a keyed slot inside another, the keys join outer first with `/`: `p/x`, or
  ///   `p#1/x` when the inner slot has a place in the outer item.
  /// - When siblings still share a key, as two `.id("b")` side by side do, the first keeps
  ///   it and each later one gets `key#n`, with the smallest `n` from 1 that no sibling has.
  package var key: String?

  /// What the layout holding the node gave it, or `nil` when it gave nothing a described
  /// surface could use.
  package var layout: DescribedLayout?

  /// The view's description, or `nil` for a cells node.
  package var viewDescription: ViewDescription?

  /// The props the modifiers above the node gave it, beside its description's own, under
  /// their own names; see ``NodeProps``. A cells node can hold them too.
  package var nodeProps: [String: DescriptionValue]

  /// Whether what the node shows has left, as a toast whose time is up: a described surface
  /// is sent its page without it, while an event for it still finds it.
  package var hasLeft = false
  /// What the default slot holds, or for a stack the views it arranges, in order.
  package var children: [Self]

  /// What each named slot holds, by the slot's name. A slot that holds nothing is absent.
  package var slots: [String: [Self]]

  /// Whether this is a cells node.
  package var isCells: Bool {
    viewDescription == nil
  }

  /// A node with every part given.
  package init(
    identity: NodeIdentity,
    key: String? = nil,
    layout: DescribedLayout? = nil,
    viewDescription: ViewDescription?,
    nodeProps: [String: DescriptionValue] = [:],
    children: [Self] = [],
    slots: [String: [Self]] = [:]
  ) {
    self.identity = identity
    self.key = key
    self.layout = layout
    self.viewDescription = viewDescription
    self.nodeProps = nodeProps
    self.children = children
    self.slots = slots
  }
}

/// What the layout holding a described node gave it: its main-axis constraint, its
/// priority, and the size a fixed frame around it sets.
///
/// Each value is the one the layout holding the node reads. A layout reads a value through a
/// chain of single children, so a value belongs to the outermost node of that chain: the
/// outermost value between the node and the described node above it, or, for a node with
/// one child, a value further down its chain of single children, as on the `Text` in
/// `VStack { Text("a").layoutPriority(5) }`, which is the `VStack`'s. Spacing that only
/// insets a node, such as padding, is not here: on a described surface spacing is the
/// surface's.
package struct DescribedLayout: Equatable, Sendable {
  /// A main-axis sizing rule, in cells or as a share of what the layout has.
  package enum Constraint: Equatable, Sendable {
    /// A share of the surplus, by weight.
    case fill(Int)
    /// Exactly this many cells.
    case length(Int)
    /// At most this many cells.
    case max(Int)
    /// At least this many cells.
    case min(Int)
    /// This percentage of what the layout has.
    case percentage(Int)
    /// This fraction, numerator over denominator, of what the layout has.
    case ratio(Int, Int)
  }

  /// The node's main-axis constraint, or `nil` when it has none.
  package var constraint: Constraint?

  /// The node's layout priority, or `nil` when it was not set.
  package var priority: Int?

  /// The columns a fixed frame gives the node, or `nil` when no frame fixes its width.
  package var width: Int?

  /// The rows a fixed frame gives the node, or `nil` when no frame fixes its height.
  package var height: Int?

  /// A layout value with the given parts.
  package init(
    constraint: Constraint? = nil,
    priority: Int? = nil,
    width: Int? = nil,
    height: Int? = nil
  ) {
    self.constraint = constraint
    self.priority = priority
    self.width = width
    self.height = height
  }
}

/// How the walk treats a view that is not described and is not a leaf.
package enum _DescriptionWalkTreatment {
  /// The view and everything under it are one cells node.
  case cells
  /// The view is dropped and the walk continues into its children: the described surface
  /// owns what it does, such as spacing.
  case passThrough
  /// Like ``passThrough``, for a view that hides what it holds: the view places none of it,
  /// so it draws nothing and takes no room, yet the walk describes it where it stands among
  /// its siblings, every view under it included, and refuses an event for any of them with
  /// ``EventDeliveryError/hidden(_:)``.
  ///
  /// Nothing under a hidden view is placed, so the walk cannot tell what a layout there
  /// would leave unplaced once shown: it describes every view under the hidden one.
  case passThroughHidden
  /// Like ``passThrough``, except that when everything the view holds is cells, or it holds
  /// nothing, one cells node starts at this view, so Tessera lays the cells out at the size
  /// this view fixes.
  case passThroughKeepingCells
}

/// A view that tells the walk how to treat it.
///
/// A ``DescribedView`` that is one, such as a timeline view, which is described only to
/// hold state and to tick, is not a node of the tree: the walk treats it as this says.
///
/// Without this, a layout view is a cells node, and every other view that is not a leaf is
/// passed through.
package protocol _DescriptionWalkable {
  /// How the walk treats this view.
  var _descriptionWalkTreatment: _DescriptionWalkTreatment { get }

  /// Adds what this view gives the node it holds to `layout`, leaving each part an outer
  /// view already set.
  func _describeLayout(into layout: inout DescribedLayout)
}

extension _DescriptionWalkable {
  package func _describeLayout(into layout: inout DescribedLayout) {}
}

/// Builds the described tree from a graph's runtime nodes.
enum DescriptionWalk {
  /// What a walk found at one identity while it built the tree: for each node of the tree
  /// that stands for it, what it is.
  ///
  /// An identity that two nodes of the tree share, as two rows of a `ForEach` that were given
  /// the same id do, is reached twice.
  final class Reach {
    /// What a node of the tree that stands for the identity is.
    enum Found {
      /// A cells node.
      case cells
      /// A node a hidden view holds, which takes no events.
      case hidden
      /// A described view and its node, which takes events.
      case view(RuntimeNode, any DescribedView)
    }

    /// The identity looked for.
    let target: NodeIdentity

    /// What each node of the tree that stands for `target` is, in tree order.
    private(set) var found: [Found] = []

    init(target: NodeIdentity) {
      self.target = target
    }

    /// Notes the nodes `emitted` for `node`, when `node` is what was looked for; `hidden`
    /// is whether a hidden view holds `node`.
    func note(_ node: RuntimeNode, emitted: [DescribedNode], hidden: Bool) {
      guard node.identity == target else {
        return
      }
      for emitted in emitted where emitted.identity == target {
        if hidden {
          found.append(.hidden)
        } else if !emitted.isCells, let view = node.view as? any DescribedView {
          found.append(.view(node, view))
        } else {
          found.append(.cells)
        }
      }
    }
  }

  /// The id that the keyed slots above a node give it, while the walk is between them and
  /// the node.
  struct PendingKey {
    /// The keys of the keyed slots, joined outer first.
    var keys: String
    /// The node's places below the nearest keyed slot, joined by `.`.
    var places = ""

    /// The key the node takes.
    var key: String {
      places.isEmpty ? keys : "\(keys)#\(places)"
    }
  }

  /// The name a view gives the only control under it, while the walk is between them.
  struct PendingName {
    var control: RuntimeNode
    var name: String
  }

  /// What the views in a slot become, where `node` is the root of a slot's content.
  ///
  /// `key` is what the keyed slots above `node` and below the enclosing described node give
  /// it, `node`'s own slot included. `layout` is what the views between them gave `node`.
  /// `claimed` is whether an emitted node above already took the layout values of the chain
  /// of single children `node` is in. `hidden` is whether a hidden view holds `node`. A
  /// node the layout did not place draws nothing and becomes nothing, unless it is a hidden
  /// view or one holds it. `name` is what a view above `node` gives a control at or under it.
  static func nodes(
    in node: RuntimeNode,
    key: PendingKey? = nil,
    layout: DescribedLayout? = nil,
    claimed: Bool = false,
    hidden: Bool = false,
    name: PendingName? = nil,
    reach: Reach? = nil
  ) -> [DescribedNode] {
    let emitted = emit(
      in: node, key: key, layout: layout, claimed: claimed, hidden: hidden, name: name,
      reach: reach)
    reach?.note(node, emitted: emitted, hidden: hidden)
    return emitted
  }

  private static func emit(
    in node: RuntimeNode,
    key: PendingKey?,
    layout: DescribedLayout?,
    claimed: Bool,
    hidden: Bool,
    name: PendingName?,
    reach: Reach?
  ) -> [DescribedNode] {
    let hidden = hidden || hides(node)
    if node.isHidden, !hidden {
      return []
    }
    if node.isDescribedInTree, let described = node.view as? any DescribedView {
      let description = described.viewDescription(in: node.environment)
      return [
        describedNode(
          node, view: described, description: description, key: key?.key,
          layout: owned(layout, by: node, claimed: claimed), hidden: hidden, name: name,
          reach: reach)
      ]
    }
    if node.leafStorage != nil {
      return [cellsNode(node, key: key?.key, layout: layout)]
    }
    let walkable = node.view as? any _DescriptionWalkable
    let treatment = Self.treatment(of: node)
    if case .cells = treatment {
      // The tree a surface receives stops here: a layout it cannot arrange is one cells
      // node. A search for where an event goes looks on, since a described view the layout
      // holds still takes the events its node is sent.
      if let reach {
        for child in node.children {
          _ = nodes(in: child, hidden: hidden, reach: reach)
        }
      }
      return [
        cellsNode(node, key: key?.key, layout: owned(layout, by: node, claimed: claimed))
      ]
    }
    var layout = layout
    if let walkable {
      var given = layout ?? DescribedLayout()
      walkable._describeLayout(into: &given)
      if claimed {
        given.constraint = nil
        given.priority = nil
      }
      layout = given == DescribedLayout() ? nil : given
    }
    // A layout reads a value through a chain of single children, and through a list to each
    // of its elements, so several children of anything else share none of it.
    let passes = node.children.count == 1 || node.view is any _ViewList
    var content = node.children.flatMap {
      nodes(
        in: $0, key: descending(key, into: $0, of: node),
        layout: passes ? layout : nil, claimed: claimed && passes, hidden: hidden,
        name: name, reach: reach)
    }
    if let layerRoot = node.layerRoot {
      content += nodes(in: layerRoot, key: key, hidden: hidden, reach: reach)
    }
    if case .passThroughKeepingCells = treatment, content.allSatisfy(\.isCells) {
      return [
        cellsNode(node, key: key?.key, layout: owned(layout, by: node, claimed: claimed))
      ]
    }
    return content
  }

  /// The described tree under a root runtime node, with sibling keys made unique.
  ///
  /// A `reach` collects what the walk finds at its target.
  static func tree(in root: RuntimeNode, reach: Reach? = nil) -> [DescribedNode] {
    var nodes = nodes(in: root, reach: reach)
    uniquingKeys(&nodes)
    return nodes
  }

  /// Why the runtime node at `identity` under `root` is not a node of the described tree, or
  /// `nil` when no runtime node has that identity.
  ///
  /// This runs only for an event that found no node in the tree, so it may walk the runtime
  /// tree: it takes the nodes from `root` down to the first one with `identity`, and names
  /// the nearest cause above or at it.
  static func whyNotDescribed(
    _ identity: NodeIdentity, under root: RuntimeNode
  ) -> EventDeliveryError.Reason? {
    func path(to node: RuntimeNode) -> [RuntimeNode] {
      guard node.identity.isPrefix(of: identity) else {
        return []
      }
      if node.identity == identity {
        return [node]
      }
      for child in node.children {
        let found = path(to: child)
        if !found.isEmpty {
          return [node] + found
        }
      }
      if let layerRoot = node.layerRoot {
        let found = path(to: layerRoot)
        return found.isEmpty ? [] : [node] + found
      }
      return []
    }
    let path = path(to: root)
    if path.isEmpty {
      return nil
    }
    // What a hidden view holds is described though no layout placed it.
    if path.prefix(while: { !hides($0) }).contains(where: \.isHidden) {
      return .notPlaced
    }
    return cause(along: path.dropLast()) ?? .cells
  }

  /// Whether `node` hides what it holds, as the layout decides it.
  ///
  /// A hidden view is one whose walk treatment is
  /// ``_DescriptionWalkTreatment/passThroughHidden``. A layout that looks through a
  /// modifier around a view list applies the modifier to each element, fitted to it (see
  /// ``_SubviewFittedModifier``), so such a modifier hides nothing of its own, and each
  /// element of the list is hidden when the modifier fitted to it is.
  private static func hides(_ node: RuntimeNode) -> Bool {
    if isHiding(node.view), !isLookedThrough(node) {
      return true
    }
    guard let parent = node.parent, parent.view is any _ViewList else {
      return false
    }
    return _SubviewChainLink.fittedViews(of: chain(above: parent), over: node.view)
      .contains(where: isHiding)
  }

  private static func isHiding(_ view: any View) -> Bool {
    (view as? any _DescriptionWalkable)?._descriptionWalkTreatment == .passThroughHidden
  }

  /// Whether a layout looks through `node` to the subviews its content gives, as it does
  /// when `node` is a wrapper that applies to each of them and a layout holds it through
  /// view lists and other such wrappers alone.
  private static func isLookedThrough(_ node: RuntimeNode) -> Bool {
    guard appliesToEachSubview(node) else {
      return false
    }
    var ancestor = node.parent
    while let current = ancestor {
      if current.view is any _LayoutView {
        return true
      }
      guard current.view is any _ViewList || appliesToEachSubview(current) else {
        return false
      }
      ancestor = current.parent
    }
    return false
  }

  /// The wrappers a layout looks through on its way to the elements of `list`, outermost
  /// first.
  private static func chain(above list: RuntimeNode) -> [_SubviewChainLink] {
    var links: [_SubviewChainLink] = []
    var isListedBelow = true
    var ancestor = list.parent
    while let current = ancestor {
      if current.view is any _ViewList {
        isListedBelow = true
      } else if isLookedThrough(current) {
        links.append(_SubviewChainLink(node: current, isListedBelow: isListedBelow))
        isListedBelow = false
      } else {
        break
      }
      ancestor = current.parent
    }
    return links.reversed()
  }

  private static func appliesToEachSubview(_ node: RuntimeNode) -> Bool {
    node.isSubviewWrapper
      && node.appliesToEachSubview(given: subviewSpread(of: node.children[0]))
  }

  private static func subviewSpread(of node: RuntimeNode) -> _SubviewSpread {
    node.subviewSpread(of: subviewSpread)
  }

  /// The kind on the way down `ancestors`, from the root, whose own body the path goes into
  /// and does not leave through one of the kind's slots, which keeps the walk from
  /// describing what is below it.
  ///
  /// Stacks, `Flex`, and `Spacer` are described views the walk passes through, and a layout
  /// the walk draws as cells is looked through for a described view it holds, so none of
  /// them is ever the cause.
  private static func cause(along ancestors: ArraySlice<RuntimeNode>)
    -> EventDeliveryError.Reason?
  {
    func isKind(_ node: RuntimeNode) -> Bool {
      node.isDescribedInTree && node.leafStorage == nil
        && !(node.view is any _StructuralView)
    }
    var index = ancestors.startIndex
    while index < ancestors.endIndex {
      let ancestor = ancestors[index]
      index += 1
      guard isKind(ancestor) else {
        continue
      }
      // The kind's slots hold nodes of the described tree again; a nested kind's slots
      // are still the outer kind's own body.
      var nesting = 0
      var exit: Int?
      for candidate in index..<ancestors.endIndex {
        let node = ancestors[candidate]
        if node.view is any _SlotMarker {
          if nesting == 0 {
            exit = candidate
            break
          }
          nesting -= 1
        } else if isKind(node) {
          nesting += 1
        }
      }
      guard let exit else {
        return .insideKind(typeName(of: ancestor.view))
      }
      index = exit + 1
    }
    return nil
  }

  /// The short name of a view's type, without module or generic arguments; for a layout
  /// container, the name of the layout it runs, so an app's own `Layout` is named, not its
  /// container.
  private static func typeName(of view: any View) -> String {
    if view is TextRows {
      return "Text"
    }
    var name = String(describing: type(of: view))
    let container = "_LayoutContainer<"
    if name.hasPrefix(container) {
      name = String(name.dropFirst(container.count))
    }
    return String(name.prefix { $0 != "<" && $0 != "," })
  }

  /// How the walk treats a view that is not described and is not a leaf.
  static func treatment(of node: RuntimeNode) -> _DescriptionWalkTreatment {
    (node.view as? any _DescriptionWalkable)?._descriptionWalkTreatment
      ?? (node.view is any _LayoutView ? .cells : .passThrough)
  }

  /// The key `child` of `parent` takes: its own slot's key joined to `key`, or `key` with
  /// the child's position added when `parent` holds several children.
  private static func descending(
    _ key: PendingKey?,
    into child: RuntimeNode,
    of parent: RuntimeNode
  ) -> PendingKey? {
    if let id = child.slot.flatMap(userKey) {
      return PendingKey(keys: key.map { "\($0.key)/\(id)" } ?? id)
    }
    guard var key, parent.children.count > 1, case .index(let index) = child.slot else {
      return key
    }
    key.places += key.places.isEmpty ? "\(index)" : ".\(index)"
    return key
  }

  /// The layout an emitted `node` carries: `layout`, and, unless a node above it already
  /// took them, the constraint and priority found down its chain of single children, which
  /// the layout holding `node` reads for it.
  private static func owned(
    _ layout: DescribedLayout?,
    by node: RuntimeNode,
    claimed: Bool
  ) -> DescribedLayout? {
    guard !claimed, node.children.count == 1 else {
      return layout
    }
    var owned = layout ?? DescribedLayout()
    var current = node.children[0]
    while true {
      if let walkable = current.view as? any _DescriptionWalkable {
        var read = DescribedLayout()
        walkable._describeLayout(into: &read)
        owned.constraint = owned.constraint ?? read.constraint
        owned.priority = owned.priority ?? read.priority
      }
      guard current.children.count == 1 else {
        break
      }
      current = current.children[0]
    }
    return owned == DescribedLayout() ? nil : owned
  }

  private static func cellsNode(
    _ node: RuntimeNode,
    key: String?,
    layout: DescribedLayout?
  ) -> DescribedNode {
    DescribedNode(
      identity: node.identity, key: key, layout: layout, viewDescription: nil,
      nodeProps: node.environment.nodeProps?.describedProps ?? [:])
  }

  private static func describedNode(
    _ node: RuntimeNode,
    view: any DescribedView,
    description: ViewDescription,
    key: String?,
    layout: DescribedLayout?,
    hidden: Bool,
    name: PendingName?,
    reach: Reach?
  ) -> DescribedNode {
    var described = DescribedNode(
      identity: node.identity, key: key, layout: layout, viewDescription: description,
      nodeProps: node.environment.nodeProps?.describedProps ?? [:])
    if node.isSightAware,
      (node.view as? any SightAwareView)?.hasLeft(at: node.environment.now) == true
    {
      described.hasLeft = true
    }
    var name = name
    if let name, name.control === node {
      if described.nodeProps["accessibilityLabel"] == nil {
        described.nodeProps["accessibilityLabel"] = .string(name.name)
      }
    } else if let naming = view as? any _ControlNamingView,
      let given = naming.controlName,
      !view.isControl
    {
      name = onlyControl(under: node).map { PendingName(control: $0, name: given) }
    }
    if node.leafStorage != nil {
      return described
    }
    // The node took the layout values of its chain of single children.
    let single = node.children.count == 1
    if node.view is any _StructuralView {
      described.children = node.children.flatMap {
        nodes(
          in: $0, key: descending(nil, into: $0, of: node), claimed: single,
          hidden: hidden, name: name, reach: reach)
      }
    } else {
      for child in node.children {
        collectSlots(
          in: child, nesting: 0, key: descending(nil, into: child, of: node),
          claimed: single, hidden: hidden, name: name, reach: reach, into: &described)
      }
    }
    uniquingKeys(&described.children)
    for name in described.slots.keys {
      uniquingKeys(&described.slots[name, default: []])
    }
    return described
  }

  /// The control under `node`, or `nil` when it holds none or several.
  private static func onlyControl(under node: RuntimeNode) -> RuntimeNode? {
    var first: RuntimeNode?
    let isAlone = PointerRouter.visitControls(under: node) { control in
      defer { first = first ?? control }
      return first == nil
    }
    return isAlone ? first : nil
  }

  /// Finds the slot markers of the described view whose body holds `node`.
  ///
  /// The body may hold described views of its own, whose slots hold the outer view's markers
  /// in turn. `nesting` counts the composite described views entered and not yet left through
  /// one of their slots; a marker met at zero nesting is the outer view's own. `key` is what
  /// the keyed slots in the outer view's own body give `node`, which the marker's content
  /// carries on. `claimed` is whether the chain from the outer view to `node` is of single
  /// children, whose layout values the outer view took. `hidden` is whether a hidden view
  /// holds `node`.
  private static func collectSlots(
    in node: RuntimeNode,
    nesting: Int,
    key: PendingKey?,
    claimed: Bool,
    hidden: Bool,
    name: PendingName?,
    reach: Reach?,
    into described: inout DescribedNode
  ) {
    let hidden = hidden || hides(node)
    if node.isHidden, !hidden {
      return
    }
    var nesting = nesting
    let single = claimed && node.children.count == 1
    if let marker = node.view as? any _SlotMarker {
      guard nesting == 0 else {
        for child in node.children {
          collectSlots(
            in: child, nesting: nesting - 1, key: key, claimed: single, hidden: hidden,
            name: name, reach: reach, into: &described)
        }
        return
      }
      let content = node.children.flatMap {
        nodes(
          in: $0, key: descending(key, into: $0, of: node), claimed: single,
          hidden: hidden, name: name, reach: reach)
      }
      if let slot = marker.name {
        if !content.isEmpty {
          described.slots[slot, default: []] += content
        }
      } else {
        described.children += content
      }
      return
    }
    if node.isDescribedInTree, node.leafStorage == nil,
      !(node.view is any _StructuralView)
    {
      nesting += 1
    }
    for child in node.children {
      // Keys inside a nested described view's own body are that view's, not the outer's.
      let childKey = nesting == 0 ? descending(key, into: child, of: node) : key
      collectSlots(
        in: child, nesting: nesting, key: childKey, claimed: single, hidden: hidden,
        name: name, reach: reach, into: &described)
    }
    if let layerRoot = node.layerRoot {
      collectSlots(
        in: layerRoot, nesting: nesting, key: key, claimed: false, hidden: hidden,
        name: nil, reach: reach, into: &described)
    }
  }

  /// Makes the keys of `nodes`, which are siblings, unique: the first node with a key keeps
  /// it, and each later one with the same key gets `key#n`, with the smallest `n` from 1
  /// that no sibling has.
  private static func uniquingKeys(_ nodes: inout [DescribedNode]) {
    guard nodes.count > 1 else {
      return
    }
    let keys = nodes.compactMap(\.key)
    var taken = Set(keys)
    guard taken.count < keys.count else {
      return
    }
    var kept: Set<String> = []
    for index in nodes.indices {
      guard let key = nodes[index].key, !kept.insert(key).inserted else {
        continue
      }
      var suffix = 1
      while taken.contains("\(key)#\(suffix)") {
        suffix += 1
      }
      let unique = "\(key)#\(suffix)"
      taken.insert(unique)
      kept.insert(unique)
      nodes[index].key = unique
    }
  }

  /// The id an app gave a node through its slot: a `ForEach` key or an `.id(X)`.
  private static func userKey(_ slot: _ViewSlot) -> String? {
    switch slot {
    case .explicit(let id), .id(let id):
      String(describing: id.base)
    case .body, .branch, .index:
      nil
    }
  }
}
