import TesseraTerminalCore

package final class RuntimeNode {
  /// How many measurements a node keeps from earlier layout passes, at 104 bytes each.
  ///
  /// A node that holds this many and is measured at a new proposal drops the earliest kept
  /// measurement the current pass has not taken or read, or, when the pass used every one,
  /// keeps them all. So a pass never drops a measurement it used, however many sizes deeply
  /// nested stacks ask one node, and a clean node whose parent proposes a new size on each
  /// pass, beside a sibling that grows, holds at most this many and one pass's more.
  private static let keptMeasurements = 64
  /// The most kept sizes a changed leaf is asked for again. One layout leaves a text in
  /// rows of stacks about nine, and stacks nested deeper about a dozen, so this covers an
  /// ordinary page with room to spare. A node also keeps those of earlier layouts until it
  /// is marked for layout, so beside a sibling that keeps changing its width they add up,
  /// and a wrapping text would be wrapped once for each at every change, none of it counted
  /// in the statistics. Above this the page is laid out, which drops them.
  private static let askedAgainMeasurements = 16

  package let identity: NodeIdentity
  package let slot: _ViewSlot?
  /// What tells the node from every other its graph has built, which its place in the tree
  /// and its address in memory do not once it is gone.
  package let serial: Int
  package weak var parent: RuntimeNode?
  /// The view the node answers for, to cast and ask what it adopts: an empty one for the
  /// node of an `Optional`, whose view is the node's child. To compare or reconcile, take
  /// ``value``.
  package var view: any View
  /// The `Optional` the node was built from, if it was built from one.
  private var optional: (any View)?
  /// The view the node was built from, of the type ``viewType`` names: the one to compare
  /// with the next and to reconcile the node with.
  package var value: any View {
    get { optional ?? view }
    set {
      if optional == nil {
        view = newValue
      } else {
        optional = newValue
      }
    }
  }
  package var viewType: ObjectIdentifier
  package var viewTypeName: String
  package var children: [RuntimeNode] = [] {
    didSet { drawnChildren = children.indices }
  }
  /// The one view the node holds, or `nil` when it holds none or several.
  package var onlyChild: RuntimeNode? {
    switch children.count {
    case 1: children[0]
    case 2 where children[1].isLayoutMark: children[0]
    default: nil
    }
  }
  /// The children the paint pass visits, from the first to the last that draws a cell or
  /// holds something that does. The end of a layout finds them; until then they are all,
  /// since a layer that opens at a caret has the views there drawn during the layout, maybe
  /// before their own ends.
  package var drawnChildren = 0..<0
  package var environment: EnvironmentValues
  package var environmentOverrides: [EnvironmentOverride]
  package var leafStorage: (any _LeafStorage)?
  package var proposal: ProposedSize?
  package var measuredSize: TerminalSize?
  /// What the node measured at each proposal since it was last marked for layout, with
  /// the last layout pass that took or read it. Marking a node for layout marks every node
  /// above it and forgets what each of them measured, so a node that is not marked
  /// measures what it held: its view, its environment, its state, and everything below it
  /// are what they were.
  private var measurements: [(proposal: ProposedSize, size: TerminalSize, pass: Int)] = []
  package var frame = Rect(column: 0, row: 0, columns: 0, rows: 0)
  package var clip = Rect(column: 0, row: 0, columns: 0, rows: 0)
  /// The clip the layout that placed the node asked for, or `nil` when it asked for none
  /// or is a scroll port's, whose clip to its viewport the graph undoes as it does the
  /// port's own.
  package var requestedClip: Rect?
  package var needsLayout = true
  package var needsRender = true
  /// Whether the enclosing layout did not place this node, so it and everything under it has
  /// a zero-size frame and draws nothing.
  package var isHidden = false
  /// Whether focus moved to or from this node or a node below it, or the pointer to or from
  /// a part of this node, since the last update, so the next update reconciles the node
  /// even when its view and environment are unchanged.
  package var needsFocusUpdate = false
  /// For a node whose view is a ``_FocusWithinView``, what the graph last told it.
  package var holdsFocusWithin = false
  /// Whether an event changed the state of the node's ``StatefulView``, or an instant its
  /// view asked for came, since the graph last brought the node up to date, so the graph
  /// reconciles it even when its view is unchanged.
  package var needsStateUpdate = false
  /// Whether the node's view is a ``StatefulView``, which the node's type keeps fixed, so a
  /// view without state is never cast to find out.
  package let holdsViewState: Bool
  /// Whether the node's view is a ``StyledView``, which the graph gives the style its
  /// environment holds.
  package let takesStyle: Bool
  /// Whether the node's view is a ``SizeAwareView``, which the graph tells its frame size
  /// after each layout.
  package let readsLaidOutSize: Bool
  /// Whether the node's view is a ``SightAwareView``, which the graph tells when what it
  /// opens is in sight.
  package let isSightAware: Bool
  /// Whether the node's view is a ``SightClaimingView``, which the graph tells after each
  /// layout whether it is in sight.
  package let claimsBySight: Bool
  /// Whether the node's view is a ``_ScrollPortView``, which the graph lends the node's
  /// offset and writes the port of each layout.
  package let holdsScrollPort: Bool
  /// Whether the node's view is a ``_ScrollEdgeRider``, which each layout gives to the
  /// nearest host above it.
  package let ridesScrollEdge: Bool
  /// Whether the node's view is a ``_ScrollEdgeBarrier``, through which no rider below
  /// reaches a host above.
  package let barsScrollEdge: Bool
  /// Whether the node's view is a ``DescribedView``, which the node's type keeps fixed, so
  /// a view that is not one is never cast to find out.
  package let isDescribed: Bool
  /// Whether the node's view is a ``DescribedView`` that is no ``_ArrangingView``, whose rows
  /// stay rows.
  package let keepsRows: Bool
  /// Whether the node's view is a ``_StructuralView``, which has children, not a body.
  package let isStructural: Bool
  /// Whether the node's view is a ``_LayoutView``, which places what it holds.
  package let isLayout: Bool
  /// Whether the node's view is a ``_ViewList``, whose views the layout around it places.
  package let isViewList: Bool
  /// Whether the node's view is a ``_LayoutValueProvider``, which the layout around it
  /// reads values from.
  package let givesLayoutValues: Bool
  /// Whether the node's view is a ``_RowTakingView``.
  package let takesRowsItself: Bool
  /// Whether the node or one below it takes the rows it is offered, once asked. It holds
  /// as long as the measurements do.
  package var takesRows: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// Whether the node's view is a ``_FractionView``.
  package let resolvesFractions: Bool
  /// Whether the node or one below it has a fraction, once asked. It holds as long as the
  /// measurements do.
  package var hasFraction: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// Whether the node's view is a ``_FillingView``.
  package let resolvesFilledAxes: Bool
  /// The axes the node fills, once asked. They hold as long as the measurements do.
  package var filledAxes: _FilledAxes?
  /// Whether the node's view is a ``_LayoutValueRelay``.
  package let relaysLayoutValues: Bool
  /// Whether the node's view is a ``_LayoutMark``.
  package let isLayoutMark: Bool
  /// Whether the node's view is a ``_ProgramKeyView``, which the program declares keys on.
  package let holdsProgramKeys: Bool
  /// Whether the node's view is a ``_PaneStackView``.
  package let isPaneStack: Bool
  /// Whether the node is a pane of the ``_PaneStackView`` directly above it.
  package let isPane: Bool
  /// Whether the node's view is a ``_ScreenStackView``.
  package let isScreenStack: Bool
  /// Whether the node's view is a ``_DefaultFocusPreferring``, which says whether what it
  /// holds is preferred for default focus.
  package let ranksDefaultFocus: Bool
  /// Whether the node's view is a ``_FocusGroupView``.
  package let isFocusGroup: Bool
  /// Whether the node's view is a ``_FocusWithinView``, which the graph tells whether it
  /// holds the focused view.
  package let readsFocusWithin: Bool
  /// Whether the node's view is a ``_FocusRingHost``, one with its ring or without.
  package let canHostFocusRing: Bool
  /// Whether the node's view is a ``_FocusRingPart``.
  package let drawsRingPart: Bool
  /// Whether the node's view is a ``_DeclaredKeysReading``, which reads the keys declared.
  package let readsDeclaredKeys: Bool
  /// Whether the node's view can be compared with the one that replaces it: it is an
  /// ``_EquatableView`` or `Equatable`.
  package let isComparable: Bool
  /// Whether the node's view is an ``_AnyViewIdentityBarrier``, whose content can change
  /// type while its own stays.
  package let erasesContentType: Bool
  /// Whether the node's view is an ``_EquatableEnvironmentModifier``.
  package let setsEnvironment: Bool
  /// Whether the node's view is a ``_DescriptionWalkable``, which says how the described
  /// tree treats it.
  package let guidesDescription: Bool
  /// Whether the described tree has the node as a described view: its view is a
  /// ``DescribedView`` that does not also tell the walk how to treat it, as a timeline view
  /// does to stand aside for its content.
  package var isDescribedInTree: Bool {
    isDescribed && !guidesDescription
  }
  /// Whether the node's view is a ``_LayerView``, which can open a layer above the page.
  package let opensLayer: Bool

  /// The next instant the node's view asked for: for a view with a body, the time from
  /// which what its body gave is out of date. `nil` when it asks for none.
  package var dueAt: Duration?
  /// Whether the node's view says whether what it holds is inert.
  package let canBeInert: Bool
  /// Whether the node's view is a ``_FocusNaming``, which has a name in a focus value of the
  /// program.
  package let namesFocus: Bool
  /// Whether the node's view is a ``_LayerMark``, which open layers are placed by.
  package let isLayerMark: Bool
  /// For a node whose view is a ``_LayerView``, the root of its open layer; `nil` while
  /// the layer is closed, and for every other node.
  package internal(set) var layerRoot: RuntimeNode?
  /// For a node whose view is a ``_ScrollEdgeHost``, the rider the last layout gave it and
  /// the reader the graph lends the view; `nil` for every other node.
  package let scrollEdgeHosting: ScrollEdgeHosting?
  /// For a node whose view is a ``_ScrollEdgeRider``, whether it has asked the graph for
  /// ``_ScrollEdgeTakenKey``, and what the graph last answered.
  package var asksScrollEdgeTaken = false
  package var scrollEdgeTaken = false
  /// The offset a scroll view keeps when the program gives it no binding: zero when the
  /// node is built, and kept for as long as the node lasts, whatever its view's body does.
  package var scrollOffset: TerminalPosition { keptScrollOffset.offset }
  private var keptScrollOffset = KeptScrollOffset()
  /// Whether the user moved the node's scroll port last, rather than a program bringing a
  /// view into sight.
  package var isScrolledByUser = false
  /// The port the graph last gave the node's ``_ScrollPortObserver``, or `nil` before its
  /// first.
  package var reportedScrollPort: ScrollPort?
  /// The binding onto ``scrollOffset`` and the count of the view's moves that the graph
  /// lends the node's scroll view, made once for the node. Writing either through it lays
  /// the node out again without evaluating any view's body.
  package private(set) lazy var scrollOffsetBinding = Binding<KeptScrollOffset>(
    get: { [weak self] in
      self?.keptScrollOffset ?? KeptScrollOffset()
    },
    set: { [weak self] kept in
      guard let self, kept != keptScrollOffset else {
        return
      }
      keptScrollOffset = kept
      markNeedsLayout()
    }
  )
  /// Reads the port the node's scroll view drew at its last layout, which the graph lends
  /// the view for what it draws below itself after layout.
  package private(set) lazy var scrollPortReader: () -> ScrollPort? = { [weak self] in
    (self?.view as? any _ScrollPortView)?.port
  }
  /// For a node that holds a ``DeclaredKeysReader``, what the reader read of the declared
  /// keys when its content was last built.
  package var keyReading: (any Equatable)?
  package var terminalRequirements = TerminalRequirements()
  /// Whether a press at a cell of the node's clip hits the node: it is visible and draws
  /// cells, takes focus, or asks for pointer input. A layout container or a blank leaf
  /// lets the press through to what is drawn beneath it.
  package var isHitTarget = false
  /// The smallest rectangle holding the clip of every hit target at or below the node, or
  /// `nil` when there is none, so the hit test skips a subtree a position misses.
  package var hitBounds: Rect?
  /// The cells that reach the node's view ahead of what is drawn there, as
  /// ``DescribedView/hitOutsets`` gives them; `nil` when the view has none.
  package var grabClip: Rect?
  /// Whether a child of the node has a ``grabClip``.
  package var holdsGrabClip = false

  /// How many measurements the node keeps.
  package var keptMeasurementCount: Int {
    measurements.count
  }

  /// Whether the node's view is an ``_EdgeHost`` that has its edge now.
  package var hasEdge: Bool {
    (view as? any _EdgeHost)?.hasEdge == true
  }

  package init<Content: View>(
    identity: NodeIdentity,
    serial: Int,
    slot: _ViewSlot?,
    parent: RuntimeNode?,
    view: Content,
    environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride]
  ) {
    self.identity = identity
    self.serial = serial
    self.slot = slot
    self.parent = parent
    let isOptional = Content.self is any _OptionalView.Type
    self.view = isOptional ? EmptyView?.none : view
    optional = isOptional ? view : nil
    viewType = ObjectIdentifier(Content.self)
    viewTypeName = reportedName(of: Content.self)
    holdsViewState = Content.self is any StatefulView.Type
    takesStyle = Content.self is any StyledView.Type
    readsLaidOutSize = Content.self is any SizeAwareView.Type
    isSightAware = Content.self is any SightAwareView.Type
    claimsBySight = Content.self is any SightClaimingView.Type
    holdsScrollPort = Content.self is any _ScrollPortView.Type
    ridesScrollEdge = Content.self is any _ScrollEdgeRider.Type
    barsScrollEdge = Content.self is any _ScrollEdgeBarrier.Type
    isDescribed = Content.self is any DescribedView.Type
    keepsRows = isDescribed && !(Content.self is any _ArrangingView.Type)
    isStructural = Content.self is any _StructuralView.Type
    isLayout = Content.self is any _LayoutView.Type
    isViewList = Content.self is any _ViewList.Type
    givesLayoutValues = Content.self is any _LayoutValueProvider.Type
    takesRowsItself = Content.self is any _RowTakingView.Type
    resolvesFractions = Content.self is any _FractionView.Type
    resolvesFilledAxes = Content.self is any _FillingView.Type
    relaysLayoutValues = Content.self is any _LayoutValueRelay.Type
    isLayoutMark = Content.self is any _LayoutMark.Type
    holdsProgramKeys = Content.self is any _ProgramKeyView.Type
    isPaneStack = Content.self is any _PaneStackView.Type
    isPane = parent?.isPaneStack == true && Content.self is any _PaneView.Type
    isScreenStack = Content.self is any _ScreenStackView.Type
    ranksDefaultFocus = Content.self is any _DefaultFocusPreferring.Type
    isFocusGroup = Content.self is any _FocusGroupView.Type
    readsFocusWithin = Content.self is any _FocusWithinView.Type
    canHostFocusRing = Content.self is any _FocusRingHost.Type
    drawsRingPart = Content.self is any _FocusRingPart.Type
    readsDeclaredKeys = Content.self is any _DeclaredKeysReading.Type
    isComparable =
      Content.self is any _EquatableView.Type || Content.self is any Equatable.Type
    erasesContentType = Content.self is any _AnyViewIdentityBarrier.Type
    setsEnvironment = Content.self is any _EquatableEnvironmentModifier.Type
    guidesDescription = Content.self is any _DescriptionWalkable.Type
    opensLayer = Content.self is any _LayerView.Type
    canBeInert = Content.self is any _InertView.Type
    namesFocus = Content.self is any _FocusNaming.Type
    isLayerMark = Content.self is any _LayerMark.Type
    scrollEdgeHosting =
      Content.self is any _ScrollEdgeHost.Type ? ScrollEdgeHosting() : nil
    self.environment = environment
    self.environmentOverrides = environmentOverrides
    leafStorage = isOptional ? nil : _makeLeafStorageIfNeeded(view)
    scrollEdgeHosting?.host = self
  }

  package func markNeedsLayout() {
    needsLayout = true
    needsRender = true
    forgetMeasurements()
    parent?.markNeedsLayout()
  }

  /// What the node measured at `proposal` since it was last marked for layout, if it was
  /// measured at it, recorded as used in layout pass `pass`.
  package func measurement(at proposal: ProposedSize, pass: Int) -> TerminalSize? {
    guard let index = measurements.firstIndex(where: { $0.proposal == proposal }) else {
      return nil
    }
    measurements[index].pass = pass
    return measurements[index].size
  }

  /// Keeps `size` as what the node measures at `proposal`, taken in layout pass `pass`,
  /// dropping the earliest kept measurement that pass has not used when the node holds as
  /// many as it keeps.
  package func remember(_ size: TerminalSize, at proposal: ProposedSize, pass: Int) {
    if measurements.count >= Self.keptMeasurements,
      let stale = measurements.firstIndex(where: { $0.pass != pass })
    {
      measurements.remove(at: stale)
    }
    measurements.append((proposal, size, pass))
  }

  /// Whether `size`, asked again for every proposal the node was measured at, answers what
  /// it did, so nothing laid out around the node can move. A node that keeps more than it
  /// is asked again, and so any that has dropped one, answers `false` unasked.
  func keepsMeasurements(_ size: (ProposedSize) -> TerminalSize) -> Bool {
    !needsLayout && !measurements.isEmpty
      && measurements.count <= Self.askedAgainMeasurements
      && measurements.allSatisfy { size($0.proposal) == $0.size }
  }

  package func forgetMeasurements() {
    measurements.removeAll(keepingCapacity: true)
    takesRows = nil
    hasFraction = nil
    filledAxes = nil
  }

  package func markNeedsRender() {
    needsRender = true
    parent?.markNeedsRender()
  }

  package func clearDirtyFlagsRecursively() {
    needsLayout = false
    needsRender = false
    for child in children {
      child.clearDirtyFlagsRecursively()
    }
  }
}

extension RuntimeNode {
  /// Whether the last layout placed the node and its clip keeps room: whether the graph
  /// draws it.
  var isVisible: Bool {
    !isHidden && clip.size.columns > 0 && clip.size.rows > 0
  }

  /// Whether a turn of the wheel over the node can move it: it is a visible scroll view
  /// whose content overflows it at its last layout.
  var takesWheel: Bool {
    holdsScrollPort && isVisible
      && (view as? any _ScrollPortView)?.port?.overflows == true
  }

  /// The words of each ``_CopyableTextView`` at or under the node that a
  /// ``_CopiedRegionView`` holds, one to a line in the order they stand. A view that gives
  /// its words is not looked into. The rows a ``_PartlyBuiltView`` has not built stand
  /// before and after what is read of the rows it has.
  var markedText: String {
    var lines: [String] = []
    appendMarkedText(isMarked: false, to: &lines)
    return lines.joined(separator: "\n")
  }

  /// Whether ``markedText`` has words, found without building it: the walk ends at the
  /// first view that has some.
  var hasMarkedText: Bool {
    holdsMarkedText(isMarked: false)
  }

  private func holdsMarkedText(isMarked: Bool) -> Bool {
    guard !isHidden else {
      return false
    }
    let isMarked = isMarked || view is any _CopiedRegionView
    if isMarked, let view = view as? any _CopyableTextView {
      return view.hasCopyableText
    }
    if isMarked, (view as? any _PartlyBuiltView)?.hasUnbuiltWords == true {
      return true
    }
    return children.contains { $0.holdsMarkedText(isMarked: isMarked) }
  }

  private func appendMarkedText(isMarked: Bool, to lines: inout [String]) {
    guard !isHidden else {
      return
    }
    let isMarked = isMarked || view is any _CopiedRegionView
    if isMarked, let view = view as? any _CopyableTextView {
      let words = view.copyableText
      if !words.isEmpty {
        lines.append(words)
      }
      return
    }
    let unbuilt = isMarked ? (view as? any _PartlyBuiltView)?.unbuiltWords : nil
    lines += unbuilt?.before ?? []
    for child in children where child.view is any _LeadingWordsView {
      child.appendMarkedText(isMarked: isMarked, to: &lines)
    }
    for child in children where !(child.view is any _LeadingWordsView) {
      child.appendMarkedText(isMarked: isMarked, to: &lines)
    }
    lines += unbuilt?.after ?? []
  }
}

/// A leaf view that draws no cells of its own, such as a spacer or one that only restyles
/// what is under it, so a press on its cells passes through to what is drawn beneath it.
package protocol _BlankLeafView: LeafView {}

/// A leaf view that draws only some of the cells it covers, such as a border's ring, whose
/// inside it leaves to what is drawn beneath it.
///
/// The leaf is still the node under a press on any of its cells, so a press inside an empty
/// box does not fall through to the page under it. What it draws decides only whether a row
/// beside a button is blank.
package protocol _HollowLeafView: LeafView {
  /// Whether the leaf draws nothing at `position`, a cell of its own, when it fills `size`.
  func isBlank(at position: TerminalPosition, in size: TerminalSize) -> Bool
}

package protocol _LeafStorage: AnyObject {
  /// Whether the leaf draws no cells.
  var isBlank: Bool { get }
  /// The storage itself where the leaf is a ``_LineLeaf``.
  var lineStorage: (any _LineLeafStorage)? { get }
  func update(from view: any View)
  func sizeThatFits(_ proposal: ProposedSize, environment: EnvironmentValues)
    -> TerminalSize
  func render(in region: inout RenderRegion, environment: EnvironmentValues)
  /// When the leaf is to be drawn again as time passes.
  func tickRequirement(
    size: TerminalSize, in environment: EnvironmentValues
  ) -> TickRequirement
}

private class ConcreteLeafStorage<Leaf: LeafView>: _LeafStorage {
  fileprivate final var leaf: Leaf
  fileprivate final var state: Leaf.NodeState

  /// Fixed by the leaf's type, so the walk after each layout reads it without a cast.
  final let isBlank = Leaf.self is any _BlankLeafView.Type
  var lineStorage: (any _LineLeafStorage)? { nil }

  init(_ leaf: Leaf) {
    self.leaf = leaf
    state = leaf.makeState()
  }

  final func update(from view: any View) {
    guard let leaf = view as? Leaf else {
      preconditionFailure("A leaf storage can only receive its original leaf type.")
    }
    self.leaf = leaf
  }

  final func sizeThatFits(
    _ proposal: ProposedSize,
    environment: EnvironmentValues
  ) -> TerminalSize {
    leaf.sizeThatFits(proposal, state: &state, environment: environment)
  }

  final func render(in region: inout RenderRegion, environment: EnvironmentValues) {
    leaf.render(in: &region, state: &state, environment: environment)
  }

  func tickRequirement(
    size: TerminalSize, in environment: EnvironmentValues
  ) -> TickRequirement {
    .none
  }
}

/// The storage of a leaf that asks for ticks, apart so that no other leaf is cast to find
/// out.
private final class TickingLeafStorage<Leaf: _TickingLeaf>: ConcreteLeafStorage<Leaf> {
  override func tickRequirement(
    size: TerminalSize, in environment: EnvironmentValues
  ) -> TickRequirement {
    leaf.tickRequirement(state: state, size: size, environment: environment)
  }
}

/// The storage of a leaf that draws a line and joins the lines beside it.
package protocol _LineLeafStorage: _LeafStorage {
  /// The line the leaf draws where `cells` of it are in sight.
  func line(
    cells: Rect, at origin: TerminalPosition, environment: EnvironmentValues
  ) -> _DrawnLine?
  func render(
    in region: inout RenderRegion,
    environment: EnvironmentValues,
    at origin: TerminalPosition,
    around: _LinesAround
  )
}

private final class ConcreteLineLeafStorage<Leaf: _LineLeaf>:
  ConcreteLeafStorage<Leaf>, _LineLeafStorage
{
  override var lineStorage: (any _LineLeafStorage)? { self }

  func line(
    cells: Rect, at origin: TerminalPosition, environment: EnvironmentValues
  ) -> _DrawnLine? {
    leaf.line(cells: cells, at: origin, environment: environment)
  }

  func render(
    in region: inout RenderRegion,
    environment: EnvironmentValues,
    at origin: TerminalPosition,
    around: _LinesAround
  ) {
    leaf.render(in: &region, environment: environment, at: origin, around: around)
  }
}

private func _makeLeafStorageIfNeeded<Content: View>(
  _ view: Content
) -> (any _LeafStorage)? {
  guard let leaf = view as? any LeafView else {
    return nil
  }
  if let leaf = leaf as? any _TickingLeaf {
    return _openTickingLeafStorage(leaf)
  }
  if let leaf = leaf as? any _LineLeaf {
    return _openLineLeafStorage(leaf)
  }
  return _openLeafStorage(leaf)
}

private func _openTickingLeafStorage<Leaf: _TickingLeaf>(
  _ leaf: Leaf
) -> any _LeafStorage {
  TickingLeafStorage(leaf)
}

private func _openLineLeafStorage<Leaf: _LineLeaf>(_ leaf: Leaf) -> any _LeafStorage {
  ConcreteLineLeafStorage(leaf)
}

private func _openLeafStorage<Leaf: LeafView>(_ leaf: Leaf) -> any _LeafStorage {
  ConcreteLeafStorage(leaf)
}

/// What a node whose view is a ``_ScrollEdgeHost`` keeps of the rider each layout gives
/// it.
package final class ScrollEdgeHosting {
  /// The host's node.
  package weak var host: RuntimeNode?
  /// The node of the rider the last layout gave the host, if it gave one.
  package weak var rider: RuntimeNode?
  /// Reads the rider and the rows of its viewport from the host's top as the last layout
  /// placed them, which the graph lends the host's view.
  package private(set) lazy var reader: () -> _ScrollEdgeRide? = { [weak self] in
    guard let self, let host, let rider,
      let view = rider.view as? any _ScrollEdgeRider
    else {
      return nil
    }
    let top = rider.frame.origin.row - host.frame.origin.row
    return _ScrollEdgeRide(
      rider: view, rows: top..<(top + rider.frame.size.rows),
      environment: rider.environment)
  }
}

/// The name `type` goes by in what the graph reports.
private func reportedName(of type: any View.Type) -> String {
  func original<List: _StandInList>(of list: List.Type) -> any View.Type {
    List.Original.self
  }
  guard let list = type as? any _StandInList.Type else {
    return String(reflecting: type)
  }
  return reportedName(of: original(of: list))
}
