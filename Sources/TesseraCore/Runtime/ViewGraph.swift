import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

private struct _LayoutPlacement {
  let origin: TerminalPosition
  let proposal: ProposedSize
  let clip: Rect?
}

private final class _LayoutPlacementCollector {
  var placements: [ObjectIdentifier: _LayoutPlacement] = [:]
  /// The union of the frames each wrapper that is a layout gave the subviews it applies to
  /// one by one.
  var wrapperFrames: [ObjectIdentifier: Rect] = [:]
}

/// What the subviews made for one layout share: the graph that measures them and, while the
/// layout places them, where their places go. It holds both weakly, since a program's layout
/// can keep its subviews.
private final class _LayoutPass {
  private(set) weak var collector: _LayoutPlacementCollector?
  private(set) weak var graph: ViewGraph?

  init(graph: ViewGraph, collector: _LayoutPlacementCollector?) {
    self.collector = collector
    self.graph = graph
  }
}

/// A wrapper a layout looks through, with the view it acts as for one subview.
private struct _SubviewWrapper {
  let node: RuntimeNode
  let view: any View
}

/// An open layer: a tree of its own above the page.
private struct Layer {
  /// What the last layout placed the layer by, besides its content and the surface.
  struct Basis: Equatable {
    var anchor: Rect?
    var avoiding: Rect?
    /// Whether the opener is hidden, and the layer with it.
    var isHidden: Bool
    /// The cells the layer may cover.
    var room: Rect
  }

  /// What the view that opens the layer says of it, apart from its content.
  struct Options: Equatable {
    var avoidsFocus: Bool
    var clearsSafeArea: Bool
    var coversAnchorWhenShort: Bool
    var dimsPage: Bool
    var margin: EdgeInsets
    var marginMinimumColumns: Int
    var marginMinimumRows: Int
    var group: String?
    var placement: LayerPlacement
    var policy: LayerPolicy
    var asksQuestion: Bool
    var answersWhileDisabled: Bool
    var leavesFocus: Bool

    init(_ view: any _LayerView) {
      avoidsFocus = view.avoidsFocus
      clearsSafeArea = view.clearsSafeArea
      coversAnchorWhenShort = view.coversAnchorWhenShort
      dimsPage = view.dimsPage
      margin = view.margin
      marginMinimumColumns = view.marginMinimumColumns
      marginMinimumRows = view.marginMinimumRows
      group = view.group
      placement = view.placement
      policy = view.policy
      asksQuestion = view.asksQuestion
      answersWhileDisabled = view.answersWhileDisabled
      leavesFocus = view.leavesFocus
    }
  }

  /// Whether the owner knows that the layer has nowhere to be drawn.
  enum Loss {
    /// The last layout drew it, or it holds nothing to draw.
    case none
    /// The owner is still to be asked to close it.
    case owed
    case told
  }

  /// The node of the ``_LayerView`` that opened it, which gives the layer its content.
  let opener: RuntimeNode
  /// The root of its content. It has no parent, so nothing that climbs from a view in the
  /// layer reaches the page.
  let root: RuntimeNode
  var options: Options
  var basis: Basis?
  /// The cells the last layout gave it, or `nil` when it is not drawn.
  var frame: LayerFrame?
  /// Whether an inert view held the opener at the last walk over the input targets: the
  /// layer is then drawn and takes no part in input.
  var isInert = false
  /// Whether the opener was on a covered screen at that walk: the layer then takes no
  /// part in input.
  var isCovered = false
  /// Whether the layer takes no part in input, as the owner it has is inert or covered.
  var takesNoInput: Bool {
    isInert || isCovered
  }
  var loss = Loss.none
  /// Whether the layer left the bottom edge for the top one, to stay clear of the focused
  /// view. It stays there until it closes.
  var movedToTop = false
  /// What is wrong with the name the layer opens beside, as of the last layout.
  var problem: LayerAnchorProblem?

  /// Whether the layer takes focus and keys from everything below it.
  var isExclusive: Bool {
    options.policy == .exclusive && !takesNoInput
  }

  /// Whether the layer is drawn above every layer of another policy, however late that one
  /// opened.
  var isPassive: Bool {
    options.policy == .passive
  }

  var policy: LayerPolicy {
    options.policy
  }
}

/// Where a pointer event at a position goes.
private struct PointerReach {
  /// The views the event can reach.
  var surface: PointerSurface
  /// Where in the graph's layers the layer drawn at the position is, whether or not it takes
  /// the pointer there.
  var drawn: Int?
  /// Where in the graph's layers the topmost layer that takes the keys is, when the position is
  /// outside it.
  var outside: Int?
  /// Where in the graph's layers the layer that holds the position and takes the pointer there
  /// is.
  var holder: Int?
}

/// An explicit, synchronous runtime tree reconciled from declarative view values.
public final class ViewGraph {
  /// How many counted layout passes one ``layoutIfNeeded()`` takes at most while the
  /// readers of the declared keys, the programs told their scroll views' ports, and the
  /// bodies that read their size settle; a pass laid out again for a change of focus, for
  /// a reveal or for a view that comes to tick behind its instant is not counted.
  private static let maximumSettlingPasses = 3

  // MARK: Graph

  // swiftformat:sort:begin
  /// What was wrong with the names layers open beside, in the step so far.
  private var anchorProblems: [LayerAnchorProblem] = []
  private var baseEnvironment: EnvironmentValues
  /// Whether the environment the root reads was replaced since the last update.
  private var baseEnvironmentIsStale = false
  /// How many nodes the graph has built, the last one's ``RuntimeNode/serial``.
  private var builtNodes = 0
  /// The most UTF-8 bytes of a text the host puts on the clipboard for a view, or `nil`,
  /// the default, when it puts none there. A host with a clipboard says so before it sends
  /// the first event; ``HostRequests/copy(_:)`` answers by it.
  package var clipboardLimit: Int?
  /// The time the views read, which only ``advance(to:)`` moves.
  private let clock = ViewClock()
  /// What a view asked the host to put on the clipboard while it took the latest event,
  /// until ``takeCopyRequest()`` hands it over or the next event forgets it.
  private var copyRequest: CopyRequest?
  /// The printed name of each key path an environment override has named, kept because
  /// printing a key path symbolicates its accessors.
  private var environmentOverrideNames: [AnyKeyPath: String] = [:]
  /// Whether the event being taken is a deliberate act of the user, so that what a view
  /// asks of the host while it takes it counts.
  private var eventMayCopy = false
  /// Whether an update changed whether a view is focusable, or the pointer input it asks
  /// for, since the focus order, the pointer interest, and the hit targets were collected.
  private var inputTargetsAreStale = false
  /// What the latest ``dispatch(_:)`` did with its event, or `nil` before the first.
  package private(set) var lastDispatch: DispatchRecord?
  /// The nodes whose views open layers are placed by, in the order they were made.
  private var layerMarks: [RuntimeNode] = []
  /// The open layers, in the order they opened, the topmost last, and the passive ones
  /// after every other.
  private var layers: [Layer] = []
  /// Whether every changed view has the page laid out, also one that kept its size, which a
  /// test turns on to compare the two.
  package var laysOutEveryChange = false
  private let makeRoot: () -> any View
  private let now: () -> ContinuousClock.Instant
  /// Whether the paint pass enters every node, also those with nothing in sight, which a
  /// test turns on to compare the two.
  package var paintsEverything = false
  /// The nodes the paint pass has entered since the graph was made. A test reads it to keep
  /// the cost of a frame bounded by what is in sight, not by the size of the tree.
  package private(set) var paintVisits = 0
  /// The lines drawn inside the panes of the pane stacks being drawn.
  private var paneLines = _PaneLines()
  private lazy var rootNode = buildNode(
    view: makeRoot(),
    identity: .root,
    slot: nil,
    parent: nil,
    environment: baseEnvironment,
    environmentOverrides: []
  )
  /// Whether the graph routes input to its views. A host whose views draw on a described
  /// surface, where the terminal owns focus and sends a view its events itself, sets it to
  /// `false`: ``dispatch(_:)`` then answers every event `.ignored`, so the graph takes no
  /// Tab, hits no view with a pointer event, moves no focus, holds no press and offers no
  /// key to a view. No view then declares a key, so ``keyDeclarations()`` and the readers
  /// of the declared keys, such as the key legend, list none, and ``pointerInterest`` and
  /// ``pointerTracking`` ask the terminal for no pointer input.
  package var routesInput = true
  /// Whether a leaf changed and kept its size: nothing has to be measured or placed, and all
  /// that follows a layout still has to run.
  private var settlingIsPending = false
  /// The nodes that hold a ``SightClaimingView``, in the order they were made.
  private var sightClaimers: [RuntimeNode] = []
  private var size: TerminalSize
  /// The nodes whose ``StatefulView`` state an event changed, and those whose instant came,
  /// since the graph last brought them up to date, oldest first.
  private var stateChangedNodes: [RuntimeNode] = []
  /// Work recorded by the most recently completed graph passes.
  public private(set) var statistics = GraphStatistics()
  /// The ticking nodes whose views asked for an instant, or whose instant had passed, when
  /// the input targets were last collected: those in sight, and those of no cells that
  /// nothing hides. One that has been brought up to date since may ask for none; its
  /// ``RuntimeNode/dueAt`` says.
  private var tickingNodes: [RuntimeNode] = []
  /// Whether a resize has changed the size since the last render pass drew it, so the update
  /// that starts the next pass still names the viewport as a cause.
  private var viewportChangedSinceRender = false
  /// What the type of each view the graph has held says of it.
  private var viewTraits: [ObjectIdentifier: ViewTraits] = [:]
  /// How code outside the views asks for an update of this graph. The host is told through
  /// its handler, and calls ``update()`` while something is owed.
  package let wakeSignal = WakeSignal()
  /// The nodes the collection of the input targets has entered since the graph was made.
  private var walkVisits = 0
  // swiftformat:sort:end

  // MARK: Input

  // swiftformat:sort:begin
  private let focusRouter: FocusRouter
  private let focusValues = FocusValueSettler()
  private var heldKeys = HeldKeys()
  private let pointerRouter: PointerRouter
  private let scrollSettler: ScrollSettler
  // swiftformat:sort:end

  // MARK: Keys

  // swiftformat:sort:begin
  /// The declared keys the readers of them last read.
  private var declaredKeySnapshot: [DeclaredKey] = []
  /// The nodes of the ``_FocusWithinView``s, which a move of focus can turn.
  private var focusWithinViews: [RuntimeNode] = []
  /// The nodes that hold a ``DeclaredKeysReader``, oldest first. Without one, settling
  /// costs nothing.
  private var keyReaders: [RuntimeNode] = []
  /// The nodes the last walk found ticking again with their instant already passed: they
  /// came into sight, or stopped being hidden, after it.
  private var lapsedNodes: [RuntimeNode] = []
  /// The nodes whose body the last walk found out of date: it reads their size, or what a
  /// view in sight has, which changed.
  private var outdatedNodes: [RuntimeNode] = []
  /// The nodes whose view had an event of its own to send when it was last reconciled.
  private var owingNodes: [RuntimeNode] = []
  /// The ring focus within tinted when the graph was last rendered.
  private weak var renderedRingHost: RuntimeNode?
  // swiftformat:sort:end

  // MARK: Layout

  // swiftformat:sort:begin
  /// The riders this layout answered otherwise for ``_ScrollEdgeTakenKey`` than the last
  /// time they asked, each once, with the answer the layout before ended with. One that
  /// ends this layout with another is laid out again, as what measured it went by that
  /// answer.
  private var answeredScrollEdgeRiders: [(rider: RuntimeNode, before: Bool)] = []

  /// The number of the layout pass under way, or of the last one, which a node records with
  /// each measurement it takes or reads.
  private var layoutPass = 0
  private var subviewSpreads: [ObjectIdentifier: _SubviewSpread] = [:]
  /// How many nodes the latest layout pass counted the subviews of, each at most once.
  package private(set) var subviewSpreadVisits = 0
  // swiftformat:sort:end

  /// Whether the program asked its host for every movement of the pointer itself, so
  /// ``dispatch(_:)`` leaves a move no view takes to it. Otherwise the terminal reports
  /// movements only for the views, and while one of them draws what is under the pointer
  /// the graph takes each move no view takes, at ``DispatchStage/hover``.
  package var programReadsMoves: Bool {
    get { pointerRouter.programReadsMoves }
    set { pointerRouter.programReadsMoves = newValue }
  }

  /// The nodes the walks for routing input have entered since the graph was made: the hit
  /// test, the collection of the focus order and the pointer targets, and the walks over
  /// the visible described views. A test reads it to keep the cost of a pointer event, and
  /// of reading the pointer tracking, bounded by the depth of the tree, not its size.
  package var inputWalkVisits: Int {
    walkVisits + focusRouter.walkVisits + pointerRouter.walkVisits
  }

  /// Terminal features declaratively requested by the current graph.
  public var terminalRequirements: TerminalRequirements {
    layers.reduce(aggregateRequirements(rootNode)) { result, layer in
      .union(result, aggregateRequirements(layer.root))
    }
  }

  /// Whether the graph has changes that require another render pass.
  public var needsRender: Bool {
    rootNode.needsRender || layers.contains(where: \.root.needsRender)
      || tintedRingHost !== renderedRingHost
  }

  /// The view whose ring focus within tints: the nearest ``_FocusRingHost`` around the view
  /// that draws focus, unless it draws in a style of its own or its environment turns the
  /// tint off.
  ///
  /// The walk ends at the root of a layer, so no ring under a layer is tinted for a view in
  /// it. A pane is not tinted for a divider between panes inside it, which shows its own
  /// focus.
  private var tintedRingHost: RuntimeNode? {
    guard let focused = focusRouter.node, focusRouter.drawsFocus(focused) else {
      return nil
    }
    var ancestor = focused.parent
    while let node = ancestor, !(node.canHostFocusRing && node.hasEdge) {
      ancestor = node.parent
    }
    guard let host = ancestor, host.environment.focusWithinBorder,
      (host.view as? any _FocusRingHost)?.takesFocusWithinTint == true
    else {
      return nil
    }
    let isDivider = focused.parent?.isPaneStack == true && !focused.isPane
    return isDivider && (host.isPane || host.parent?.isPane == true) ? nil : host
  }

  /// Whether the graph must be measured and placed before rendering.
  public var needsLayout: Bool {
    layoutIsPending
  }

  /// Whether the page or an open layer must be measured and placed.
  private var layoutIsPending: Bool {
    settlingIsPending || rootNode.needsLayout
      || layers.contains { $0.root.needsLayout || isOverFocus($0) }
  }

  /// An immutable local projection of the latest graph state.
  public var diagnostics: GraphDiagnostics {
    GraphDiagnostics(
      nodes: diagnosticNodes(),
      statistics: statistics,
      requestedTerminalRequirements: terminalRequirements,
      effectiveTerminalRequirements: nil
    )
  }

  /// Creates and lowers the initial root value immediately.
  public convenience init<Root: View>(
    root: @escaping () -> Root,
    size: TerminalSize,
    environment: EnvironmentValues = EnvironmentValues()
  ) {
    self.init(root: root, size: size, environment: environment) { .now }
  }

  /// Creates a graph that reads pass timings from `now` instead of the system clock.
  package init<Root: View>(
    root: @escaping () -> Root,
    size: TerminalSize,
    environment: EnvironmentValues = EnvironmentValues(),
    now: @escaping () -> ContinuousClock.Instant
  ) {
    self.now = now
    makeRoot = root
    self.size = Self.sanitized(size)
    baseEnvironment = environment
    baseEnvironment.viewClock = clock
    baseEnvironment.wakeSignal = wakeSignal
    // Building the root asks whether a view draws its focus.
    focusRouter = FocusRouter()
    scrollSettler = ScrollSettler()
    pointerRouter = PointerRouter(
      focus: focusRouter, names: focusValues, scrolling: scrollSettler)
    _ = rootNode
  }
}

extension ViewGraph {

  /// The cells the page and its layers may cover.
  private var surface: Rect {
    Rect(column: 0, row: 0, columns: size.columns, rows: size.rows)
  }

  /// Replaces the environment the root reads; the next `update()` invalidates every node
  /// whose environment changed with it.
  package func setEnvironment(_ environment: EnvironmentValues) {
    baseEnvironment = environment
    baseEnvironment.viewClock = clock
    baseEnvironment.wakeSignal = wakeSignal
    baseEnvironmentIsStale = true
  }

  /// Re-evaluates the root and reconciles it with the persistent runtime tree.
  ///
  /// When focus has arrived at a view, settling can send that view the event it sends as
  /// focus arrives, which runs the program, and evaluate the root again.
  public func update() {
    statistics = GraphStatistics()
    statistics.focusChanges = focusRouter.takeChangesSinceUpdate()
    statistics.unreportedScrollGeometries = scrollSettler.unreportedPortCount
    statistics.record(.updateRequested)
    if viewportChangedSinceRender {
      statistics.record(.layoutViewportChanged)
      statistics.record(.renderViewportChanged)
    }
    let start = now()
    focusValues.begin()
    reconcileRoot()
    settleHover()
    settleWithoutLayout()
    statistics.updateDuration = start.duration(to: now())
  }

  /// Evaluates the root and brings up to date every node the program, an event, or a
  /// change of focus changed.
  private func reconcileRoot() {
    baseEnvironmentIsStale = false
    wakeSignal.settle()
    focusValues.owesEvaluation = false
    rootNode = reconcile(
      node: rootNode,
      view: makeRoot(),
      environment: baseEnvironment,
      environmentOverrides: []
    )
    reconcileChangedViewStates()
    reconcileRefocusedLayers()
  }

  /// Brings the graph up to date after a move of the pointer that no view and no program
  /// took, which can have changed only what the pointer rests on.
  ///
  /// The root is not evaluated: only the views the pointer came to or left are brought up
  /// to date, in place, so a move that stays on one part evaluates no body. It is a whole
  /// ``update()`` when the root's environment was replaced since the last.
  package func updateHover() {
    guard !baseEnvironmentIsStale else {
      update()
      return
    }
    statistics = GraphStatistics()
    statistics.unreportedScrollGeometries = scrollSettler.unreportedPortCount
    let start = now()
    settleHover()
    statistics.updateDuration = start.duration(to: now())
  }

  /// Settles the input targets and the readers of the declared keys after the tree
  /// changed, when no layout is pending to settle them.
  private func settleWithoutLayout() {
    // A layout to come collects the order again; without one, only a view that became
    // focusable or inert or stopped being so, or changed the pointer input it asks for,
    // changes it.
    if !layoutIsPending {
      if inputTargetsAreStale {
        refreshInputTargets()
      }
      settleFocusValues()
      _ = settleFocusMove()
      settleHover()
    }
    // Only a reveal a held press put off runs here, from the frames of the last layout: a
    // change of focus changes the environment of the views it moves between and a moved
    // chosen row changes its view, so either lays out again, and the layout reveals.
    if scrollSettler.revealIsOwed, !layoutIsPending {
      _ = revealFocus()
    }
    if !layoutIsPending {
      // Evaluating the root again settles everything below this.
      if sendOwedEvents() {
        reevaluateRoot()
        return
      }
      _ = settleKeyReaders()
    }
  }

  /// Brings up to date, in place, each node whose state an event changed, or whose instant
  /// came, and no update has reconciled since: its body is evaluated again with the new
  /// state and nothing above it, so no other view's body runs.
  ///
  /// Ancestors come first, so a node whose ancestor also changed is brought up to date
  /// once, by the ancestor's body, and then passed over.
  private func reconcileChangedViewStates() {
    guard !stateChangedNodes.isEmpty else {
      return
    }
    var nodes = stateChangedNodes
    stateChangedNodes.removeAll(keepingCapacity: true)
    if nodes.count > 1 {
      nodes = nodes.map { (depth(of: $0), $0) }.sorted { $0.0 < $1.0 }.map(\.1)
    }
    for node in nodes where node.needsStateUpdate {
      reconcileInPlace(node)
    }
  }

  /// Brings up to date, in place, each layer that holds a view focus moved to or from: the
  /// mark a change of focus leaves on the views around it ends at the layer's root, so an
  /// owner that is unchanged passes its layer over.
  private func reconcileRefocusedLayers() {
    // Evaluating a body can open and close layers, so the list is read anew each time.
    var index = 0
    while index < layers.count {
      let root = layers[index].root
      if root.needsFocusUpdate {
        reconcileInPlace(root)
      }
      index += 1
    }
  }

  /// How many ancestors `node` has, those around the opener of a layer that holds it
  /// included, so a layer always comes after what opened it.
  private func depth(of node: RuntimeNode) -> Int {
    var depth = 0
    var ancestor = parentAcrossLayers(of: node)
    while let next = ancestor {
      depth += 1
      ancestor = parentAcrossLayers(of: next)
    }
    return depth
  }

  /// The parent of `node`, or, for the root of a layer, the node that opened the layer.
  private func parentAcrossLayers(of node: RuntimeNode) -> RuntimeNode? {
    node.parent ?? layers.first { $0.root === node }?.opener
  }

  /// Whether an inert view, and whether a covered screen, holds `node` or the opener of a
  /// layer that holds it: one walk answers both. Past a layer that answers while disabled,
  /// or from the start when `ignoringDisabled`, a view that is inert because it is
  /// disabled holds nothing back.
  private func holders(
    of node: RuntimeNode, ignoringDisabled: Bool = false
  ) -> (isInert: Bool, isCovered: Bool) {
    var isInert = false
    var isCovered = false
    var ignoresDisabled = ignoringDisabled
    var ancestor: RuntimeNode? = node
    while let next = ancestor {
      if let inert = next.view as? any _InertView, inert.isInert {
        isInert = isInert || !(ignoresDisabled && inert.ownsKeys)
      }
      isCovered = isCovered || (next.view as? any _ScreenView)?.isCovered == true
      if let parent = next.parent {
        ancestor = parent
      } else {
        let layer = layers.first { $0.root === next }
        ignoresDisabled = ignoresDisabled || layer?.options.answersWhileDisabled == true
        ancestor = layer?.opener
      }
    }
    return (isInert, isCovered)
  }

  /// Whether `node`, whose view took the press being held, can hold it still: it is not
  /// hidden, inert or on a covered screen, and its view asks for presses.
  private func canHoldPress(_ node: RuntimeNode) -> Bool {
    guard !node.isHidden, let view = node.view as? any DescribedView,
      !view.pointerInterest(in: node.environment)
        .isDisjoint(with: [.presses, .outsidePresses])
    else {
      return false
    }
    let held = holders(of: node)
    return !held.isInert && !held.isCovered
  }

  /// The view that owns `layer`: the nearest described view around its opener that is no
  /// layout, since a stack is described too and takes no events.
  private func owner(of layer: Layer) -> RuntimeNode {
    var ancestor = parentAcrossLayers(of: layer.opener)
    while let node = ancestor {
      if node.isDescribedInTree, !node.isStructural {
        return node
      }
      ancestor = parentAcrossLayers(of: node)
    }
    preconditionFailure(
      """
      The layer opened at \(layer.opener.identity) has no owner to ask to close it. \
      Write layer(isOpen:…) in the body of a type that conforms to DescribedView, whose \
      receive(_:) handles the layer's closeEvent, and use that view here.
      """)
  }

  /// Measures and places dirty nodes using the graph's vertical composition rule.
  ///
  /// When a view reads the keys the visible views declare, as the key legend does, and
  /// what it reads changes with this layout, the graph builds that view's content again
  /// and lays out again. When a scroll view that a view observes laid out a port other
  /// than the one last given that view, the graph gives it the port, and when the program
  /// ran anything for it, evaluates the root again, so what the program changed shows in
  /// the frame this layout is for, and lays out again. When the focused view's rectangle
  /// does not show, the graph moves the scroll ports that hold it and lays out again
  /// before it reports any port; while a press is held that waits for the end of the
  /// hold. It takes up to three passes in all, not counting two laid out again for a
  /// change of focus, a layer that stays clear of the focused view, a reveal or a scroll
  /// view that moved on or off a host's edge, nor any laid out again for a view that comes
  /// into sight behind the instant it asked for, and
  /// reports nothing after the last: a port the last pass laid out is reported when
  /// something next lays the view out, and until then
  /// ``GraphStatistics/unreportedScrollGeometries`` counts it. When focus has arrived at
  /// a view, settling can send that view the event it sends as focus arrives, which runs
  /// the program, and evaluate the root again. Last, when the layout moved another view
  /// under the pointer, the views it came to and left are brought up to date and laid out
  /// once more, so the frame draws what is under the pointer in it.
  ///
  /// A move of focus is written to the program's focus values even when no layout is
  /// pending, so the program reads where focus is before it handles the next event.
  public func layoutIfNeeded() {
    focusValues.begin()
    if !stateChangedNodes.isEmpty {
      reconcileChangedViewStates()
      settleWithoutLayout()
    } else if focusValues.isOwed(for: focusRouter.identity) {
      settleFocusValues()
    }
    guard layoutIsPending else {
      return
    }

    statistics.beginLayoutPass()
    let start = now()
    var settlingPasses = 0
    var deferredPassesLeft = 2
    while true {
      measureAndPlace()
      let ridersMoved = settleScrollEdgeRiders()
      refreshInputTargets()
      // A view that comes to tick with its instant passed is brought up to date in this
      // frame, and the pass that takes is not counted. Each is due once at a given time,
      // since its next instant is later than it, so this ends; a run of views that each
      // vanish as they come into sight costs a layout pass each.
      if settleLapsedNodes() {
        continue
      }
      settlingPasses += 1
      guard settlingPasses < Self.maximumSettlingPasses else {
        settleFocusValues()
        _ = settleFocusMove()
        break
      }
      // A box sized to its content measured its riders as the last layout gave its edge;
      // when this one gave it otherwise, the pass is laid out again before anything reads it.
      if ridersMoved {
        // Left out of the count as a deferred pass is, so a view that reads its size, a
        // layer that lost its place and a resize still settle in the passes there are.
        if deferredPassesLeft > 0 {
          deferredPassesLeft -= 1
          settlingPasses -= 1
        }
        continue
      }
      let settled = settleAfterLayout()
      // A pass laid out again before any port was reported, for a change of focus, a layer
      // under the focused view or a reveal, is not counted, so the passes the program's
      // readers have are left whole; two such passes at most are left out, so this ends.
      if settled == .deferred, deferredPassesLeft > 0 {
        deferredPassesLeft -= 1
        settlingPasses -= 1
      } else if settled == .settled {
        break
      }
    }
    // Hover changes how a view looks and never its size, so one pass settles it, and what
    // the passes above settled stands.
    settleHover()
    let hoverChangedLayout = layoutIsPending
    if hoverChangedLayout {
      measureAndPlace()
    }
    // A view brought up to date can take input, or ask for an instant, that it did not,
    // and leave nothing to lay out.
    if hoverChangedLayout || inputTargetsAreStale {
      refreshInputTargets()
    }
    statistics.unreportedScrollGeometries = scrollSettler.unreportedPortCount
    statistics.layoutDuration = start.duration(to: now())
  }

  /// Measures and places the nodes marked for layout, of the page and then of each layer.
  private func measureAndPlace() {
    settlingIsPending = false
    layoutPass += 1
    subviewSpreads.removeAll(keepingCapacity: true)
    subviewSpreadVisits = 0
    layOutPage()
    layOutLayers(openedIn: rootNode)
  }

  /// Lays out the layers opened in `surface`, the root of the page or of a layer, each
  /// before those opened in it, since its layout says whether their openers are in sight.
  /// The list is in drawing order, where a passive layer comes after one it opened. Those
  /// of a group are laid out from the last opened, which the others stand clear of.
  private func layOutLayers(openedIn surface: RuntimeNode) {
    func layOut(_ index: Int) {
      layOutLayer(at: index)
      layOutLayers(openedIn: layers[index].root)
    }
    for index in layers.indices
    where layers[index].options.group == nil
      && surfaceRoot(of: layers[index].opener) === surface
    {
      layOut(index)
    }
    for index in layers.indices.reversed()
    where layers[index].options.group != nil
      && surfaceRoot(of: layers[index].opener) === surface
    {
      layOut(index)
    }
  }

  /// Measures and places the page over the whole surface, unless nothing in it asks for
  /// layout.
  private func layOutPage() {
    guard rootNode.needsLayout else {
      return
    }
    _ = measure(rootNode, proposal: ProposedSize(width: size.columns, height: size.rows))
    place(rootNode, in: surface, clip: surface, requestedClip: nil)
    finishLayout(rootNode)
  }

  /// Measures the layer at `index` and places it where its placement says, unless nothing
  /// in it asks for layout and what it is placed by is where it was.
  ///
  /// It is proposed the whole surface, and proposed its frame when that has less room
  /// than it asked for. With nowhere to be drawn, as when the control it follows is out
  /// of sight, it is hidden, and its owner is asked to close it once the layout is
  /// settled.
  private func layOutLayer(at index: Int) {
    noteAnchorProblem(ofLayerAt: index)
    let layer = layers[index]
    let root = layer.root
    let basis = Layer.Basis(
      anchor: anchor(of: layer), avoiding: cellsToAvoid(for: layer),
      isHidden: layer.opener.isHidden, room: room(forLayerAt: index))
    guard root.needsLayout || basis != layer.basis else {
      return
    }
    let surface = surface
    let placement = layer.movedToTop ? .screen(.top) : layer.options.placement
    let asked = measure(
      root, proposal: ProposedSize(width: size.columns, height: size.rows))
    var frame =
      basis.isHidden
      ? nil
      : placement.frame(
        size: asked, anchor: basis.anchor, surface: basis.room,
        coversAnchorWhenShort: layer.options.coversAnchorWhenShort,
        avoiding: basis.avoiding)
    if var rect = frame?.rect {
      if rect.size != asked {
        // Only an axis that was cut is proposed smaller: a view sized as a share of its
        // proposal, offered its own answer on the other, would take the share twice.
        let taken = measure(
          root,
          proposal: ProposedSize(
            width: rect.size.columns < asked.columns ? rect.size.columns : size.columns,
            height: rect.size.rows < asked.rows ? rect.size.rows : size.rows,
            base: FractionBase(width: size.columns, height: size.rows)))
        // One placed on the bottom edge that takes fewer rows has the cells of those
        // alone. They are the last rows, unless that puts it on the cells it stays off or
        // it has moved to the top for them; then they are the first.
        if layer.options.placement == .screen(.bottom), rect.maxRow == basis.room.maxRow,
          taken.rows < rect.size.rows
        {
          let lowest = Rect(
            column: rect.origin.column, row: rect.maxRow - taken.rows,
            columns: rect.size.columns, rows: taken.rows)
          let keepsLastRow =
            placement == .screen(.bottom)
            && basis.avoiding.flatMap { lowest.intersection($0) } == nil
          rect = keepsLastRow ? lowest : Rect(origin: rect.origin, size: lowest.size)
          frame = LayerFrame(rect: rect, side: nil)
        }
      }
      place(root, in: rect, clip: rect, requestedClip: nil)
      layers[index].loss = .none
      if placement == .screen(.bottom), rect.maxRow < basis.room.maxRow {
        layers[index].movedToTop = true
      }
    } else {
      placeHidden(root, at: surface.origin, clip: surface)
      let isEmpty = asked.columns == 0 || asked.rows == 0
      if basis.isHidden || !(isEmpty || surface.isEmpty), layer.loss == .none {
        layers[index].loss = .owed
      }
    }
    layers[index].basis = basis
    if layers[index].movedToTop {
      layers[index].basis?.avoiding = nil
    }
    layers[index].frame = frame
    finishLayout(root)
  }

  /// The cells in sight of the control `layer` follows, or `nil` when there are none, or
  /// it follows none.
  private func anchor(of layer: Layer) -> Rect? {
    // Picks the part the layer follows; `nil` when it follows the whole owner.
    var isPart: ((DescribedPart) -> Bool)?
    switch layer.options.placement {
    case .atCaret(let name, _):
      // The view's columns on the caret's row, so the layer stays put while a person types.
      guard let node = view(named: name, for: layer), let cell = caret(in: node) else {
        return nil
      }
      return Rect(
        column: node.clip.origin.column, row: cell.origin.row,
        columns: node.clip.size.columns, rows: 1)
    case .beside(let name, _):
      return view(named: name, for: layer)?.clip
    case .alongsideOwner(let id, _, _, _):
      isPart = { $0.props["id"] == .string(id) }
    case .besideOwner(let named, _, _):
      isPart = named.map { name in { $0.label == name } }
    case .screen:
      return nil
    }
    let owner = owner(of: layer)
    guard owner.isVisible else {
      return nil
    }
    guard let isPart else {
      return owner.clip
    }
    guard let view = owner.view as? any DescribedView,
      let drawn = view.describedParts(
        in: owner.frame.size, charset: owner.environment.charset
      ).first(where: isPart)
    else {
      return nil
    }
    return Rect(
      column: owner.frame.origin.column + drawn.rect.origin.column,
      row: owner.frame.origin.row + drawn.rect.origin.row,
      columns: drawn.rect.size.columns, rows: drawn.rect.size.rows
    ).intersection(owner.clip)
  }

  /// The view in sight that `layer` opens beside by `name`, the first in document order;
  /// `nil` when there is none. A view in the layer itself does not count.
  private func view(named name: String, for layer: Layer) -> RuntimeNode? {
    let named = views(named: name, for: layer).filter(\.isVisible)
    return named.count > 1 ? first(of: named) : named.first
  }

  /// The views with `name` that are not in `layer`, in sight or not, in no order.
  private func views(named name: String, for layer: Layer) -> [RuntimeNode] {
    layerMarks.filter {
      ($0.view as? any _NamedView)?.anchorName == name
        && surfaceRoot(of: $0) !== layer.root
    }
  }

  /// The first of `nodes` in document order, those of the page before a layer's.
  private func first(of nodes: [RuntimeNode]) -> RuntimeNode? {
    func search(_ node: RuntimeNode) -> RuntimeNode? {
      if node.isLayerMark, nodes.contains(where: { $0 === node }) {
        return node
      }
      for child in node.children {
        if let found = search(child) {
          return found
        }
      }
      return nil
    }
    return search(rootNode) ?? layers.lazy.compactMap { search($0.root) }.first
  }

  /// The cell where the views at and below `node` show the caret, or `nil` when they show
  /// none.
  ///
  /// Only drawing says where a caret is, so they are drawn apart from the frame.
  private func caret(in node: RuntimeNode) -> Rect? {
    let renderedNodes = statistics.renderedNodes
    defer { statistics.renderedNodes = renderedNodes }
    var buffer = Buffer(size: size)
    var position: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { buffer in
      withUnsafeMutablePointer(to: &position) { position in
        // Only the caret is read, which no ring's tint moves.
        render(node, into: Frame(buffer: buffer, cursorPosition: position), ringHost: nil)
      }
    }
    return position.map { Rect(column: $0.column, row: $0.row, columns: 1, rows: 1) }
  }

  /// Notes what is wrong with the name the layer at `index` opens beside, if anything.
  private func noteAnchorProblem(ofLayerAt index: Int) {
    let layer = layers[index]
    let name: String
    switch layer.options.placement {
    case .atCaret(let anchor, _), .beside(let anchor, _):
      name = anchor
    case .alongsideOwner, .besideOwner, .screen:
      layers[index].problem = nil
      return
    }
    let named = views(named: name, for: layer)
    let kind: LayerAnchorProblem.Kind? =
      named.isEmpty ? .missing : named.count(where: \.isVisible) > 1 ? .shared : nil
    let problem = kind.map {
      LayerAnchorProblem(kind: $0, name: name, owner: owner(of: layer).identity)
    }
    layers[index].problem = problem
    if let problem, !anchorProblems.contains(problem) {
      anchorProblems.append(problem)
    }
  }

  /// The cells the layer at `index` may cover: its room, less the rows of the layers of its
  /// group that opened after it on the same surface, each at the edge it was placed at.
  private func room(forLayerAt index: Int) -> Rect {
    let layer = layers[index]
    let room = room(for: layer)
    guard let group = layer.options.group else {
      return room
    }
    let surface = surfaceRoot(of: layer.opener)
    var top = room.origin.row
    var end = room.maxRow
    for later in layers[(index + 1)...]
    where later.options.group == group && surfaceRoot(of: later.opener) === surface {
      guard let rect = later.frame?.rect else {
        continue
      }
      if later.movedToTop || later.options.placement == .screen(.top) {
        top = max(top, rect.maxRow)
      } else {
        end = min(end, rect.origin.row)
      }
    }
    return Rect(
      column: room.origin.column, row: top, columns: room.size.columns,
      rows: max(end - top, 0))
  }

  /// The cells `layer` may cover. A layer on the screen gives up its margin and, when it
  /// stays in the safe area, the window's insets; any other has the surface.
  ///
  /// Margins that would leave no row or column give way, the bottom and trailing ones
  /// first.
  private func room(for layer: Layer) -> Rect {
    let options = layer.options
    guard case .screen = options.placement,
      options.clearsSafeArea || options.margin != .zero
    else {
      return surface
    }
    let insets = options.clearsSafeArea ? safeAreaInsets(for: layer) : .zero
    let columns = size.columns - insets.leading - insets.trailing
    let rows = size.rows - insets.top - insets.bottom
    let hasRoom =
      size.columns >= options.marginMinimumColumns
      && size.rows >= options.marginMinimumRows
    let margin = hasRoom ? options.margin : .zero
    let top = min(margin.top, max(rows - 1, 0))
    let bottom = min(margin.bottom, max(rows - top - 1, 0))
    let leading = min(margin.leading, max(columns - 1, 0))
    let trailing = min(margin.trailing, max(columns - leading - 1, 0))
    return Rect(
      column: insets.leading + leading, row: insets.top + top,
      columns: columns - leading - trailing, rows: rows - top - bottom)
  }

  /// The cells along each edge of the window that insets hold, which `layer` stays off.
  ///
  /// An inset counts when it reaches the window's edge, or one that counts and has columns
  /// in common with it. One in the layer itself does not count, nor one that scrolls, nor
  /// one that would leave no row free.
  private func safeAreaInsets(for layer: Layer) -> EdgeInsets {
    let marks = layerMarks.filter {
      $0.view is any _SafeAreaInsetView && $0.isVisible
        && surfaceRoot(of: $0) !== layer.root && !scrolls($0)
    }
    func cells(on edge: VerticalEdge) -> [Rect] {
      marks.filter { ($0.view as? any _SafeAreaInsetView)?._isInset(on: edge) == true }
        .map(\.clip)
    }

    var end = surface.maxRow
    var held: [Rect] = []
    for rect in cells(on: .bottom).sorted(by: { $0.maxRow > $1.maxRow })
    where rect.origin.row > surface.origin.row
      && (rect.maxRow == surface.maxRow
        || held.contains { $0.origin.row == rect.maxRow && $0.sharesColumns(with: rect) })
    {
      held.append(rect)
      end = min(end, rect.origin.row)
    }

    var top = surface.origin.row
    held.removeAll()
    for rect in cells(on: .top).sorted(by: { $0.origin.row < $1.origin.row })
    where rect.maxRow < end
      && (rect.origin.row == surface.origin.row
        || held.contains { $0.maxRow == rect.origin.row && $0.sharesColumns(with: rect) })
    {
      held.append(rect)
      top = max(top, rect.maxRow)
    }
    return EdgeInsets(
      top: top - surface.origin.row, leading: 0, bottom: surface.maxRow - end, trailing: 0
    )
  }

  /// Whether `node` is in the content of a scroll view that can move it.
  private func scrolls(_ node: RuntimeNode) -> Bool {
    var ancestor = node.parent
    while let next = ancestor {
      if next.holdsScrollPort,
        (next.view as? any _ScrollPortView)?.port?.overflows == true
      {
        return true
      }
      ancestor = next.parent
    }
    return false
  }

  /// Whether focus moved since `layer`, which stays clear of the focused view, was placed.
  private func isOverFocus(_ layer: Layer) -> Bool {
    guard layer.options.avoidsFocus, let basis = layer.basis else {
      return false
    }
    return basis.avoiding != cellsToAvoid(for: layer)
  }

  /// The cells of the focused view that `layer` stays clear of, or `nil` when it covers
  /// what it likes, moved out of the way before, or holds that view, itself or in a layer
  /// opened inside it.
  private func cellsToAvoid(for layer: Layer) -> Rect? {
    guard layer.options.avoidsFocus, !layer.movedToTop, let focused = focusRouter.node,
      focused.isVisible
    else {
      return nil
    }
    var ancestor: RuntimeNode? = focused
    while let next = ancestor {
      if next === layer.root {
        return nil
      }
      ancestor = parentAcrossLayers(of: next)
    }
    return focused.clip
  }

  /// The root of the page or of the layer that holds `node`.
  private func surfaceRoot(of node: RuntimeNode) -> RuntimeNode {
    var root = node
    while let parent = root.parent {
      root = parent
    }
    return root
  }

  /// Renders through the borrowed frame capability, laying out first when required.
  public func render(into frame: borrowing Frame) {
    statistics.beginRenderPass()
    statistics.record(.renderRequested)
    if frame.size != size {
      resize(to: frame.size)
    }
    layoutIfNeeded()

    let start = now()
    let ringHost = tintedRingHost
    renderedRingHost = ringHost
    render(rootNode, into: frame, ringHost: ringHost)
    clearRenderFlags(rootNode)
    renderLayers(into: frame, ringHost: ringHost)
    statistics.renderDuration = start.duration(to: now())
    viewportChangedSinceRender = false
  }

  /// Changes the graph viewport and invalidates layout only when the size changed.
  public func resize(to size: TerminalSize) {
    let size = Self.sanitized(size)
    guard size != self.size else {
      return
    }
    self.size = size
    viewportChangedSinceRender = true
    statistics.record(.layoutViewportChanged)
    statistics.record(.renderViewportChanged)
    markSubtreeNeedsLayout(rootNode)
    for layer in layers {
      markSubtreeNeedsLayout(layer.root)
    }
  }

  /// Routes a key, a paste, or a mouse event to the views, and answers whether one of them
  /// took it.
  ///
  /// A key pressed or repeating, or a paste, takes the hover away from every view, whether
  /// or not one takes it, and nothing is hovered again until the pointer is reported. A key
  /// let go, or a modifier or lock key alone, leaves it.
  ///
  /// The graph lays out first when layout is pending, so the event meets the views as they
  /// are drawn. While an exclusive layer is open, only the views of the topmost one and of
  /// the shared layers above it, and its owner while no view in it takes focus, are offered
  /// a key or a paste, and no other view and not the application gets one but Ctrl-C, which
  /// goes on to the page's views in steps 4 and 5. The keys the program put on an owner that
  /// offers them to its layer, as a search panel does, come after the layer's own. A layer
  /// opened inside an inert view takes
  /// no input. Then, in order:
  ///
  /// 1. A visible view that captures input, such as an open menu, takes every key and paste
  ///    but Ctrl-C, which is never captured and routes on through the steps below, so the
  ///    application can quit on it. It is given the described event the input sends it, as
  ///    the focused view is, when it has one, and no other view is offered the input.
  ///    Otherwise the companion layers above the surface with focus are offered the up and
  ///    down arrows, the page keys, Enter, Tab and Escape before the steps below, the
  ///    topmost first: the view in it that would have focus and those that hold it, or the
  ///    layer's owner when no view in it takes focus, then the others in it that declare
  ///    the key. While the layer's owner has the focus, the layer's views are offered any
  ///    other key one of them declares too. Escape is the topmost's alone, and last asks
  ///    its owner to close it. A key none of them takes goes on to those steps, so a page
  ///    key stays the focused view's unless a view in such a layer pages.
  /// 2. Tab and Shift-Tab move focus forward and back through the focus order, wrapping at
  ///    its ends, and are taken by the graph; with nothing focusable they are ordinary keys.
  /// 3. The focused view, then each described view that holds it, innermost first, is
  ///    asked for the described event the input sends it (its `describedEvent(for:)`, or
  ///    for a key it gives no event for, the event of the first declared key the key
  ///    matches) and, when there is one, takes it in its `receive(_:)`.
  /// 4. For a key, each visible view that declares a matching key and was not asked yet,
  ///    in document order, takes the declared event in its `receive`. A view that takes
  ///    focus is never offered a key here, only while it is focused or holds the focused
  ///    view. A view is visible when it is not hidden and its own clip is not empty, as for
  ///    a press. The focused view is offered keys even while it is scrolled out of
  ///    sight, since it keeps focus there. After every visible view, each button a scroll
  ///    view has scrolled wholly out of sight is offered the key in document order. While a
  ///    shared layer is open, the surface with focus goes through this step and the next
  ///    before the others do, and Escape closes a shared layer that has focus between them.
  /// 5. For a key, each visible view that declares a matching key of the program's own (a
  ///    `keyBinding`) takes it in its `receive`: the views that hold the focused view
  ///    first, then the others, each group innermost first and then side by side in document
  ///    order, leaving out a view whose key is scoped to focus and does not hold it. No
  ///    kind's key gives way to a program's.
  /// 6. While an exclusive layer is open, a press of Escape sends the topmost one's
  ///    owner the event that closes it, and every other key and paste but Ctrl-C ends
  ///    here, `.handled`.
  /// 7. Otherwise the event is `.ignored`, and the host hands it to the application.
  ///
  /// A press, a move, or a turn of the wheel goes to the views under the pointer: the
  /// deepest view that draws, takes focus, or asks for pointer input where the pointer is,
  /// a later sibling over an earlier one, then each view that holds it, innermost first,
  /// each asked only for the kinds of pointer input it says it wants. A layout container
  /// that draws nothing lets the pointer through to what is drawn beneath it. A view that
  /// asks for presses outside it is offered a press elsewhere before the views under the
  /// pointer. A primary-button press that a focusable view, or a view inside it, takes
  /// focuses that view, as does one on a focusable view that asks for no presses. The view
  /// that takes a press receives the drags, the release, and other buttons' presses that
  /// follow it, even outside its frame, until that button's release; with no press held,
  /// drags and releases are `.ignored`.
  ///
  /// Where the pointer rests is followed through all of this, so a view that draws the row
  /// or title under it draws the one a press would go to. A move no view takes is then the
  /// graph's own and answers `.handled` when only that following asked the terminal for it.
  ///
  /// The pointer reaches the views of the topmost layer drawn where it is. While an
  /// exclusive layer is open, it reaches no view below that one. A press outside its frame
  /// closes it as Escape does and reaches nothing else, but for its owner, which is offered
  /// a press on its own cells first; a turn of the wheel there reaches nothing. A press
  /// beside a companion layer closes it and goes on. A press on a passive layer that no
  /// view in it takes closes it, and a turn of the wheel there goes to what is under it.
  /// The application is handed no press and no turn of the wheel on a layer or while an
  /// exclusive one is open, and none of the drags and the release that follow such a press.
  ///
  /// A graph whose `routesInput` is off routes nothing and answers every event `.ignored`.
  ///
  /// The first view whose `receive` answers ``EventDisposition/handled`` ends the routing.
  ///
  /// The release of a key follows its first press, where the terminal reports releases; what
  /// became of its repeats does not matter, since going by the latest repeat could leave a
  /// key stuck down in the program. A letter's case and the modifiers may change
  /// while it is held, but a held digit or sign that Shift changes counts as pressed anew.
  /// When a view or the graph took the press, the release is `.handled` whatever has focus by
  /// then; when the press was `.ignored`, so is the release, and no view is offered it. A
  /// release with no known press, as after the terminal lost focus, is routed like any other
  /// key. A terminal may name a release by the key alone, so the release of a character typed
  /// with AltGr or Option may not be matched to its press, on any layout, nor that of one
  /// typed with Shift when Shift is let go first on a layout other than US.
  ///
  /// A resize and every other event are never routed and answer `.ignored`. The graph
  /// changes no state of its own beyond focus, the hover, the held keys and press, the last
  /// press it counts clicks by, whether the focused view took the event (which decides how
  /// the next layout reveals it), and the record of the last dispatch; a view that takes an
  /// event changes the app's state, which the next ``update()`` brings into the graph.
  ///
  /// The event carries no time, so every press counts as a single click.
  public func dispatch(_ event: InputEvent) -> EventDisposition {
    dispatch(event, at: nil)
  }

  /// Routes `event` as ``dispatch(_:)`` does, at `time` on the host's input clock, a
  /// duration from any origin the host keeps fixed; presses of one button on one cell
  /// within ``multiClickInterval`` of each other count as a double or a triple click. With
  /// no time every press is a single click.
  package func dispatch(_ event: InputEvent, at time: Duration?) -> EventDisposition {
    copyRequest = nil
    eventMayCopy = event.mayCopy
    defer { eventMayCopy = false }
    if PointerRouter.isTyping(event) {
      pointerRouter.dismissHover()
    }
    let record = routeFollowingPress(event, at: time)
    lastDispatch = record
    scrollSettler.noteDispatch(record, focused: focusRouter.identity)
    return record.disposition
  }

  /// Hands over what a view asked the host to put on the clipboard while it took the latest
  /// event, or `nil` when none did.
  ///
  /// A request is handed over once: a second call answers `nil`, whatever was updated or
  /// drawn between the two. A host calls this after each event it dispatches or delivers,
  /// because the next event forgets a request that was not taken. When several views asked
  /// during one event, the request is the last one's.
  package func takeCopyRequest() -> CopyRequest? {
    guard let request = copyRequest else {
      return nil
    }
    copyRequest = nil
    return request
  }

  /// Returns a deterministic, value-free textual projection of the runtime tree.
  public func dump() -> String {
    var lines: [String] = []
    appendDump(rootNode, depth: 0, to: &lines)
    for layer in layers {
      lines.append(
        "layer owner=\(owner(of: layer).identity) policy=\(layer.policy) "
          + "frame=\(layer.frame.map { Self.describe($0.rect) } ?? "none")")
      appendDump(layer.root, depth: 0, to: &lines)
    }
    let requirements = terminalRequirements
    lines.append(
      "statistics created=\(statistics.nodesCreated) destroyed=\(statistics.nodesDestroyed) "
        + "updated=\(statistics.nodesUpdated) bodies=\(statistics.bodyEvaluations) "
        + "equatableSkips=\(statistics.equatableSkips) leaves=\(statistics.leafUpdates) "
        + "measurements=\(statistics.measurements) placements=\(statistics.placements) "
        + "renders=\(statistics.renderedNodes)"
    )
    lines.append("requirements requested=\(requirements) effective=unavailable")
    if !focusRouter.tabOrder.isEmpty {
      lines.append(
        "focus order=\(focusOrder.map(\.description)) "
          + "focused=\(focusedIdentity?.description ?? "none")")
    }
    return lines.joined(separator: "\n")
  }

  /// Measures the root under `proposal` without placing or drawing it.
  ///
  /// A layout pass always proposes the whole viewport, so no pass can ask a view for its
  /// natural extent. A `nil` dimension in `proposal` does: a stack answers with its content,
  /// and a view that fills whatever it is offered (a scrolling viewport, a spacer) answers
  /// with its content or its minimum instead of the viewport. Proposing two different
  /// heights and comparing the answers tells a view that fills its proposal from one that
  /// does not.
  ///
  /// The measurement leaves the statistics as they were, invalidates layout, and forgets
  /// what every node measured, so the next pass measures every node again.
  package func measuredRootSize(proposing proposal: ProposedSize) -> TerminalSize {
    let recorded = statistics
    layoutPass += 1
    subviewSpreads.removeAll(keepingCapacity: true)
    let measured = measure(rootNode, proposal: proposal)
    subviewSpreads.removeAll(keepingCapacity: true)
    statistics = recorded
    markSubtreeNeedsLayout(rootNode)
    return measured
  }

  /// The described tree of the graph as of its last update, without the views its last
  /// layout did not place, though with every view a hidden view holds.
  ///
  /// The root is treated as a slot: each view in it becomes a described node, a cells node,
  /// or is passed through to what it holds. A described view's own cells are never in the
  /// tree; the walk enters it only through its slots, or through the children of a stack.
  /// A hidden view, one whose walk treatment is
  /// ``_DescriptionWalkTreatment/passThroughHidden``, places none of what it holds, and the
  /// walk describes that where it stands among its siblings.
  package func describedNodes() -> [DescribedNode] {
    DescriptionWalk.tree(in: rootNode)
  }

  /// Hands `event` to the described node `identity` names, as the walk reports it, and
  /// answers what the node's view did with it.
  ///
  /// The node is found by building the described tree as of the last update, so an event
  /// for a node that tree does not hold is an error that names the node, and never reaches
  /// a view: a node no longer in the graph, a node drawn as cells, or an identity that
  /// several nodes of the tree share. A node a hidden view holds is in the tree but takes
  /// no events until it is shown. A view that takes the event changes the app's state
  /// through the closures it holds; the graph does not change until the next ``update()``,
  /// which a host runs after every delivery as it does after every input event, so the
  /// change invalidates, lays out, and draws as any other does. A node's identity follows
  /// its place and its key, not its position among its siblings, so an event for a
  /// `ForEach` row reaches the same row after the rows move.
  @discardableResult
  package func deliver(
    _ event: DescribedEvent,
    to identity: NodeIdentity
  ) throws(EventDeliveryError) -> EventDisposition {
    let reach = DescriptionWalk.Reach(target: identity)
    _ = DescriptionWalk.tree(in: rootNode, reach: reach)
    switch reach.found.count {
    case 0:
      guard let reason = DescriptionWalk.whyNotDescribed(identity, under: rootNode) else {
        throw .nodeGone(identity)
      }
      throw .notDescribed(identity, reason)
    case 1:
      switch reach.found[0] {
      case .view(let node, let view):
        copyRequest = nil
        eventMayCopy = true
        defer { eventMayCopy = false }
        return receive(event, at: node, view: view)
      case .cells:
        throw .notDescribed(identity, .cells)
      case .hidden:
        throw .hidden(identity)
      }
    default:
      throw .sharedIdentity(identity, count: reach.found.count)
    }
  }
}

extension ViewGraph {
  private func traits<Content: View>(of type: Content.Type) -> ViewTraits {
    let key = ObjectIdentifier(type)
    if let traits = viewTraits[key] {
      return traits
    }
    let traits = ViewTraits(of: type)
    viewTraits[key] = traits
    return traits
  }

  private func buildNode<Content: View>(
    view: Content,
    identity: NodeIdentity,
    slot: _ViewSlot?,
    parent: RuntimeNode?,
    environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride]
  ) -> RuntimeNode {
    var view = view
    builtNodes += 1
    let node = RuntimeNode(
      identity: identity,
      serial: builtNodes,
      slot: slot,
      parent: parent,
      view: view,
      environment: environment,
      environmentOverrides: environmentOverrides,
      traits: traits(of: Content.self)
    )
    if node.takesStyle {
      view = takingStyle(view, from: environment)
      node.view = view
    }
    if node.holdsViewState {
      view = startingViewState(view, identity: identity, in: environment)
      node.view = view
    }
    if node.holdsScrollPort {
      view = lendingScrollPort(view, of: node, in: environment)
      node.view = view
    }
    if let hosting = node.scrollEdgeHosting {
      view = lendingScrollEdge(view, reader: hosting.reader)
      node.view = view
    }
    statistics.nodesCreated += 1
    if node.readsDeclaredKeys {
      keyReaders.append(node)
    }
    if node.isLayerMark {
      layerMarks.append(node)
    }
    if node.claimsBySight {
      sightClaimers.append(node)
    }
    if node.readsFocusWithin {
      focusWithinViews.append(node)
    }
    if node.namesFocus {
      focusValues.add(node)
    }

    if node.leafStorage != nil {
      return node
    }
    if node.opensLayer {
      updateLayer(of: node)
    }

    let environment = childEnvironment(of: view, at: node, environment)
    if node.isStructural, let structural = view as? any _StructuralView {
      var children: [_ViewChild] = []
      structural._visitChildren(
        in: environment,
        environmentOverrides: environmentOverrides
      ) { children.append($0) }
      endNodeProps(below: node.view, in: environment, of: &children)
      node.children = children.map { child in
        buildNode(
          view: child.view,
          identity: identity.appending(child.slot.description),
          slot: child.slot,
          parent: node,
          environment: child.environment,
          environmentOverrides: child.environmentOverrides
        )
      }
      return node
    }

    statistics.bodyEvaluations += 1
    let body = view.body
    node.children = [
      buildNode(
        view: body,
        identity: identity.appending(_ViewSlot.body.description),
        slot: .body,
        parent: node,
        environment: environment,
        environmentOverrides: environmentOverrides
      )
    ]
    return node
  }

  /// Brings `node` up to date with `view`, marking it for layout only when something it
  /// lays out or draws changed: its environment, its own layout values, or its children.
  ///
  /// A view that is not equatable is re-evaluated on every update, but a structural or
  /// composite view whose children all reconcile unchanged leaves the graph clean, so a
  /// root built by a view builder costs no layout or drawing when nothing changed.
  ///
  /// It calls itself once per nesting level, and in a debug build each cast of `view` holds
  /// a copy of it in the frame until the levels below are done. Casts belong in functions
  /// that return before the next level, or a deep tree overflows the one megabyte Windows
  /// gives the main thread.
  private func reconcile<Content: View>(
    node: RuntimeNode,
    view: Content,
    environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride]
  ) -> RuntimeNode {
    let sameType = node.viewType == ObjectIdentifier(Content.self)
    var view = view
    if sameType, node.takesStyle {
      view = takingStyle(view, from: environment)
    }
    if sameType, node.holdsViewState {
      view = adoptingViewState(view, of: node, in: environment)
    }
    if sameType, node.holdsScrollPort {
      view = lendingScrollPort(view, of: node, in: environment)
    }
    if sameType, let hosting = node.scrollEdgeHosting {
      view = lendingScrollEdge(view, reader: hosting.reader)
    }
    let sameEnvironment = node.environment._hasEqualValues(as: environment)
    let erasedContentTypeChanged =
      sameType && node.erasesContentType
      && hasChangedErasedContentType(old: node.value, new: view)

    if sameType, sameEnvironment, !node.needsFocusUpdate, !node.needsStateUpdate,
      node.isComparable, node.traits.areEqual?(node.value, view) == true
    {
      statistics.equatableSkips += 1
      return node
    }
    node.needsFocusUpdate = false
    node.needsStateUpdate = false

    guard sameType else {
      let parent = node.parent
      let identity = node.identity
      let slot = node.slot
      recordViewInvalidation()
      destroy(node)
      return buildNode(
        view: view,
        identity: identity,
        slot: slot,
        parent: parent,
        environment: environment,
        environmentOverrides: environmentOverrides
      )
    }

    if node.holdsViewState {
      view = reconcilingViewState(view, at: node, in: environment)
    }
    let oldView = node.view
    let oldEnvironment = node.environment
    let oldEnvironmentOverrides = node.environmentOverrides
    node.value = view
    node.environment = environment
    node.environmentOverrides = environmentOverrides
    noteInputChanges(of: node, from: oldView, in: oldEnvironment, to: view)
    statistics.nodesUpdated += 1

    if let leafStorage = node.leafStorage {
      leafStorage.update(from: view)
      statistics.leafUpdates += 1
      if leavesLayoutAsItIs(node, leafStorage) {
        statistics.record(
          sameEnvironment ? .renderViewChanged : .renderEnvironmentChanged)
        settlingIsPending = true
        node.markNeedsRender()
      } else {
        invalidate(node, environmentChanged: !sameEnvironment, viewChanged: true)
      }
      return node
    }
    if node.opensLayer {
      updateLayer(of: node)
    }

    let childrenChanged = reconcileChildren(
      of: node,
      with: childViews(
        of: view,
        at: node,
        replacing: oldView,
        oldEnvironmentOverrides: oldEnvironmentOverrides,
        sameEnvironment: sameEnvironment
      ),
      discardExisting: erasedContentTypeChanged
    )
    invalidate(
      node,
      environmentChanged: !sameEnvironment,
      viewChanged: childrenChanged || !hasSameOwnLayout(oldView, view, at: node)
    )
    return node
  }

  /// Marks the input targets stale when `view` takes input otherwise than `oldView` did.
  private func noteInputChanges<Content: View>(
    of node: RuntimeNode,
    from oldView: any View,
    in oldEnvironment: EnvironmentValues,
    to view: Content
  ) {
    if let old = node.traits.describedView?(oldView) {
      let new = node.describedView
      if old.isFocusable != new?.isFocusable
        || old.pointerInterest(in: oldEnvironment)
          != new?.pointerInterest(in: node.environment)
        || old.capturesInput != new?.capturesInput
      {
        inputTargetsAreStale = true
      }
    }
    if node.canBeInert,
      (oldView as? any _InertView)?.isInert != (view as? any _InertView)?.isInert
    {
      inputTargetsAreStale = true
    }
  }

  /// The children `view` lists for `node`, or its body, evaluated here, as the only one.
  /// What `view` reads of focus and keys is recorded on `node` on the way.
  ///
  /// `sameEnvironment` says whether the environment is what it was for `oldView`; the
  /// overrides are compared here, for the one kind of view that asks.
  private func childViews<Content: View>(
    of view: Content,
    at node: RuntimeNode,
    replacing oldView: any View,
    oldEnvironmentOverrides: [EnvironmentOverride],
    sameEnvironment: Bool
  ) -> [_ViewChild] {
    let environment = node.environment
    let environmentOverrides = node.environmentOverrides
    let innerEnvironment = childEnvironment(of: view, at: node, environment)
    guard node.isStructural, let structural = view as? any _StructuralView else {
      statistics.bodyEvaluations += 1
      return [
        _ViewChild(
          slot: .body,
          view: view.body,
          environment: innerEnvironment,
          environmentOverrides: environmentOverrides
        )
      ]
    }

    var children: [_ViewChild] = []
    if node.setsEnvironment, let modifier = view as? any _EquatableEnvironmentModifier {
      modifier._visitChildren(
        in: environment,
        environmentOverrides: environmentOverrides,
        reusing: reusableChildEnvironment(
          of: node,
          replacing: oldView,
          with: modifier,
          sameEnvironment: sameEnvironment
            && oldEnvironmentOverrides == environmentOverrides
        )
      ) { children.append($0) }
    } else {
      structural._visitChildren(
        in: innerEnvironment,
        environmentOverrides: environmentOverrides
      ) { children.append($0) }
    }
    endNodeProps(below: node.view, in: environment, of: &children)
    return children
  }

  /// Opens, brings up to date, or closes the layer of `opener`, as its view says.
  ///
  /// The content is given the opener's environment, less what the views around the opener
  /// say of themselves: whether one has focus, which part of one the pointer rests on,
  /// whether one draws a scroll view's edge, and each ``_LayerLocalKey``.
  private func updateLayer(of opener: RuntimeNode) {
    guard let view = opener.view as? any _LayerView else {
      return
    }
    let index = layers.firstIndex { $0.opener === opener }
    guard let content = view.layerContent else {
      if let index {
        closeLayer(at: index)
      }
      return
    }
    var environment = opener.environment
    environment._resetLayerLocalKeys()
    if environment.isFocused {
      environment.isFocused = false
    }
    if environment.hasScrollEdgeHost {
      environment.hasScrollEdgeHost = false
    }
    if environment.hoveredPart != nil {
      environment.hoveredPart = nil
    }
    guard let index else {
      // The content can open layers of its own, which belong above this one, and a passive
      // layer stays above them all.
      let options = Layer.Options(view)
      let passiveCount = layers.count(where: \.isPassive)
      let front = layers.count - passiveCount
      let root = buildNode(
        view: content,
        identity: opener.identity.appending("layer"),
        slot: nil,
        parent: nil,
        environment: environment,
        environmentOverrides: opener.environmentOverrides
      )
      let layer = Layer(opener: opener, root: root, options: options)
      layers.insert(
        layer,
        at: layer.isPassive ? layers.count { !$0.isPassive } + passiveCount : front)
      opener.layerRoot = root
      return
    }
    let root = layers[index].root
    let options = Layer.Options(view)
    if layers[index].options != options {
      let wasPassive = layers[index].isPassive
      if layers[index].options.policy != options.policy {
        // Which layers take input is read from the walk over the input targets.
        inputTargetsAreStale = true
      }
      if layers[index].options.placement != options.placement {
        layers[index].movedToTop = false
      }
      layers[index].options = options
      root.markNeedsLayout()
      if layers[index].isPassive != wasPassive {
        let layer = layers.remove(at: index)
        layers.insert(
          layer, at: layer.isPassive ? layers.count : layers.count { !$0.isPassive })
      }
    }
    // The type of the content is part of the opener's, so its root stays the same node.
    _ = reconcile(
      node: root,
      view: content,
      environment: environment,
      environmentOverrides: opener.environmentOverrides
    )
  }

  /// Closes the layer at `index`, and with it the layers its views opened.
  private func closeLayer(at index: Int) {
    let layer = layers.remove(at: index)
    layer.opener.layerRoot = nil
    layer.opener.markNeedsRender()
    if let group = layer.options.group {
      // The others stand off its rows.
      for other in layers where other.options.group == group {
        other.root.markNeedsLayout()
      }
    }
    destroy(layer.root)
    // Nothing on the page changes with it, so only this brings about the walk that gives
    // focus back.
    inputTargetsAreStale = true
  }

  /// `view`, a ``StyledView``, holding the style `environment` holds.
  private func takingStyle<Content: View>(
    _ view: Content, from environment: EnvironmentValues
  ) -> Content {
    guard var styled = view as? any StyledView else {
      preconditionFailure("A node that takes a style holds a styled view.")
    }
    styled.takeStyle(from: environment)
    guard let typed = styled as? Content else {
      preconditionFailure("A styled view keeps its type when it takes its style.")
    }
    return typed
  }

  /// `view`, a ``StatefulView`` for a new node with `identity`, holding its new state
  /// reconciled with it.
  private func startingViewState<Content: View>(
    _ view: Content, identity: NodeIdentity, in environment: EnvironmentValues
  ) -> Content {
    guard let stateful = view as? any StatefulView else {
      preconditionFailure("A node that holds state holds a stateful view.")
    }
    let isFocused = identity == focusRouter.identity && focusRouter.node == nil
    return unerased(
      stateful._adoptingViewState(from: nil)
        ._reconciled(isFocused: isFocused, in: environment),
      as: view)
  }

  /// `view`, a value of the ``StatefulView`` `node` holds, holding `node`'s state as it
  /// is, so the view compares with the node's view on equal terms. A size-aware view takes
  /// the node's geometry, drawn in `environment`.
  private func adoptingViewState<Content: View>(
    _ view: Content, of node: RuntimeNode, in environment: EnvironmentValues
  ) -> Content {
    guard let stateful = view as? any StatefulView else {
      preconditionFailure("A node that holds state holds a stateful view.")
    }
    let adopted = stateful._adoptingViewState(from: node.view)
    guard node.readsLaidOutSize, let sized = adopted as? any SizeAwareView else {
      return unerased(adopted, as: view)
    }
    return unerased(sized._adoptingLaidOut(from: node.view, in: environment), as: view)
  }

  /// `view`, a ``_ScrollPortView`` of `node`, holding the binding onto `node`'s offset,
  /// the words of `environment` and the port of `node`'s last layout, so it scrolls and answers as the view it replaces.
  private func lendingScrollPort<Content: View>(
    _ view: Content, of node: RuntimeNode, in environment: EnvironmentValues
  ) -> Content {
    guard var scroller = view as? any _ScrollPortView else {
      preconditionFailure("A node that holds a scroll port holds a scroll port view.")
    }
    scroller.nodeOffset = node.scrollOffsetBinding
    scroller.nodePort = node.scrollPortReader
    scroller.wording = environment.wording
    scroller.port = (node.view as? any _ScrollPortView)?.port
    guard let typed = scroller as? Content else {
      preconditionFailure("A scroll port view keeps its type when it takes its port.")
    }
    return typed
  }

  /// `view`, a ``_ScrollEdgeHost``, holding `reader`, the reader of its node's rider.
  private func lendingScrollEdge<Content: View>(
    _ view: Content, reader: @escaping () -> _ScrollEdgeRide?
  ) -> Content {
    guard var host = view as? any _ScrollEdgeHost else {
      preconditionFailure("A node that hosts a scroll edge holds a scroll edge host.")
    }
    host.edgeRide = reader
    guard let typed = host as? Content else {
      preconditionFailure("A scroll edge host keeps its type when it takes its rider.")
    }
    return typed
  }

  /// `view`, holding `node`'s state, with that state reconciled with it and with whether
  /// `node` has focus.
  private func reconcilingViewState<Content: View>(
    _ view: Content, at node: RuntimeNode, in environment: EnvironmentValues
  ) -> Content {
    guard let stateful = view as? any StatefulView else {
      preconditionFailure("A node that holds state holds a stateful view.")
    }
    let isFocused =
      node.identity == focusRouter.identity
      && (focusRouter.node == nil || focusRouter.node === node)
    let reconciled = stateful._reconciled(isFocused: isFocused, in: environment)
    if routesInput || stateful.owesWithoutInput, reconciled.owedEvent != nil {
      owingNodes.append(node)
    }
    return unerased(reconciled, as: view)
  }

  /// `stateful` as the type of `view`, which it is a value of.
  private func unerased<Content: View>(
    _ stateful: any StatefulView, as view: Content
  ) -> Content {
    guard let typed = stateful as? Content else {
      preconditionFailure("A stateful view keeps its type when it takes its state.")
    }
    return typed
  }

  /// Hands `event`, which the view of `node` declined, to the owner of the layer that holds
  /// the node, adds each owner it asks to `path`, and answers the owner that took it.
  ///
  /// The owner alone is asked, not the views around it, so nothing a layer declines reaches
  /// the page. An owner that declines and ``DescribedView/handsDownDeclinedEvents`` has it
  /// go on to the owner of its own layer, one layer at a time. A node of the page has no
  /// such owner. An owner that takes no focus, declares no key and asks for no pointer
  /// input, as a disabled kind does, is handed nothing. `willAsk` runs before each owner is
  /// asked.
  private func handDown(
    _ event: DescribedEvent, from node: RuntimeNode, path: inout [NodeIdentity],
    willAsk: () -> Void
  ) -> RuntimeNode? {
    var node = node
    while !layers.isEmpty {
      var root = node
      while let parent = root.parent {
        root = parent
      }
      guard let layer = layers.first(where: { $0.root === root }) else {
        return nil
      }
      let owner = owner(of: layer)
      guard let view = owner.view as? any DescribedView,
        view.isFocusable || !view.declaredKeys.isEmpty
          || !view.pointerInterest(in: owner.environment).isEmpty
      else {
        return nil
      }
      path.append(owner.identity)
      willAsk()
      if receive(event, at: owner, view: view) == .handled {
        return owner
      }
      guard view.handsDownDeclinedEvents else {
        return nil
      }
      node = owner
    }
    return nil
  }

  /// Hands `event` to `view`, the view of `node`, and answers whether it took it.
  ///
  /// When the view is a ``StatefulView`` whose state the event changed, the node holds
  /// the new state at once, so what is read of the view next sees it, and the node is
  /// brought up to date before the graph next updates or lays out.
  private func receive(
    _ event: DescribedEvent, at node: RuntimeNode, view: any DescribedView
  ) -> EventDisposition {
    var host = HostRequests(
      node: node.identity, copyLimit: eventMayCopy ? clipboardLimit : nil
    ) { node.markedText }
    var disposition = EventDisposition.ignored
    defer {
      if eventMayCopy, disposition == .handled, let request = host.copyRequest {
        copyRequest = request.replacing(copyRequest)
        if request.isAccepted {
          noteCopy(from: node)
        }
      }
      if disposition == .handled, host.closesLayer {
        closeLayer(holding: node)
      }
    }
    guard node.holdsViewState, let stateful = view as? any StatefulView else {
      disposition = view.receive(event, asking: &host)
      return disposition
    }
    guard
      let changed = stateful._receiving(event, disposition: &disposition, asking: &host)
    else {
      return disposition
    }
    hold(changed, at: node, replacing: view)
    return disposition
  }

  /// Tells the view that says so of a copy the view of `node` sent: that view itself, or
  /// for a ``CopyForwardingView`` the nearest one around it.
  private func noteCopy(from node: RuntimeNode) {
    var holder = node
    if node.view is any CopyForwardingView {
      while !(holder.view is any CopyNotingView), let parent = holder.parent {
        holder = parent
      }
    }
    guard holder.holdsViewState, let noting = holder.view as? any CopyNotingView,
      let changed = noting._notingCopy(at: clock.now)
    else {
      return
    }
    hold(changed, at: holder, replacing: noting)
  }

  /// Makes `changed`, which holds a new state, the view of `node` in place of `view`.
  private func hold(
    _ changed: any StatefulView, at node: RuntimeNode, replacing view: any DescribedView
  ) {
    if changed.isFocusable != view.isFocusable

      || changed.pointerInterest != view.pointerInterest
      || changed.capturesInput != view.capturesInput
    {
      inputTargetsAreStale = true
    }
    node.view = changed
    // A focused view that stops taking focus leaves the focus order, so the walk over the
    // input targets that the stale targets bring about moves focus on before anything
    // reads it, and both views draw the move in this step.
    if !node.needsStateUpdate {
      node.needsStateUpdate = true
      stateChangedNodes.append(node)
    }
    node.markNeedsRender()
  }

  /// Whether the changed leaf of `node` takes the cells it did at every size it was offered
  /// and tells the layouts around it nothing but its size, so only its picture changes.
  private func leavesLayoutAsItIs(
    _ node: RuntimeNode, _ leafStorage: any _LeafStorage
  ) -> Bool {
    guard !laysOutEveryChange, !node.givesLayoutValues, !node.takesRowsItself,
      !node.resolvesFilledAxes, !node.resolvesFractions, !node.ridesScrollEdge,
      !node.isLayoutMark, !node.isPane
    else {
      return false
    }
    return node.keepsMeasurements {
      Self.sanitized(leafStorage.sizeThatFits($0, environment: node.environment))
    }
  }

  /// Records why `node` changed and marks it and its ancestors for layout, unless nothing
  /// did.
  private func invalidate(
    _ node: RuntimeNode,
    environmentChanged: Bool,
    viewChanged: Bool
  ) {
    guard environmentChanged || viewChanged else {
      return
    }
    recordInvalidation(environmentChanged: environmentChanged)
    node.markNeedsLayout()
  }

  /// Whether `new` asks for the layout `old` did, apart from its children: the same
  /// algorithm and values for a layout view, and the same values for the enclosing layout to
  /// read. Any other structural or composite view shapes layout only through its children.
  private func hasSameOwnLayout(
    _ old: any View, _ new: any View, at node: RuntimeNode
  ) -> Bool {
    if let layout = node.traits.layoutView?(old),
      !layout._hasSameLayout(as: new)
    {
      return false
    }
    if node.givesLayoutValues, let provider = old as? any _LayoutValueProvider,
      !provider._hasSameLayoutValues(as: new)
    {
      return false
    }
    return true
  }

  /// Keeps the node props given to `view`, and their entry among the environment
  /// overrides, from reaching `children` when the walk makes a node of `view` and goes on
  /// into them: the content of a slot, and the views a described stack arranges, as
  /// ``NodeProps`` says.
  private func endNodeProps(
    below view: any View,
    in environment: EnvironmentValues,
    of children: inout [_ViewChild]
  ) {
    guard environment._hasNodeProps, view is any _SlotMarker || view is any DescribedView
    else {
      return
    }
    for index in children.indices {
      children[index].environment.nodeProps = nil
      children[index].environmentOverrides.removeAll {
        $0 == EnvironmentValues.nodePropsOverride
      }
    }
  }

  private func hasChangedErasedContentType(old: any View, new: any View) -> Bool {
    guard
      let old = old as? any _AnyViewIdentityBarrier,
      let new = new as? any _AnyViewIdentityBarrier
    else {
      return false
    }

    return old.erasedContentType != new.erasedContentType
  }

  /// The environment `node`'s one child already holds, when `modifier` would hand it the
  /// same one: the parent's environment and overrides are unchanged and `modifier` sets
  /// what `old` did.
  private func reusableChildEnvironment(
    of node: RuntimeNode,
    replacing old: any View,
    with modifier: any _EquatableEnvironmentModifier,
    sameEnvironment: Bool
  ) -> EnvironmentValues? {
    guard
      sameEnvironment,
      let old = old as? any _EquatableEnvironmentModifier,
      old._hasSameEnvironmentOverride(as: modifier),
      node.children.count == 1,
      node.children[0].slot == .index(0)
    else {
      return nil
    }

    return node.children[0].environment
  }

  private func recordViewInvalidation() {
    statistics.record(.layoutViewChanged)
    statistics.record(.renderViewChanged)
  }

  private func recordInvalidation(environmentChanged: Bool) {
    if environmentChanged {
      statistics.record(.layoutEnvironmentChanged)
      statistics.record(.renderEnvironmentChanged)
    } else {
      recordViewInvalidation()
    }
  }

  /// Reconciles `node`'s children with `newChildren`, matched by slot.
  ///
  /// Returns whether the children changed as a list: a child was added, removed, replaced by
  /// one of another type, or moved. A child that changed in place marks itself.
  private func reconcileChildren(
    of node: RuntimeNode,
    with newChildren: [_ViewChild],
    discardExisting: Bool
  ) -> Bool {
    // A slice, so that taking its first child, as most lists do of each, moves no other.
    var remaining = node.children[...]
    var reconciled: [RuntimeNode] = []
    reconciled.reserveCapacity(newChildren.count)
    var changed = false

    if discardExisting {
      for child in remaining {
        destroy(child)
      }
      changed = !remaining.isEmpty
      remaining.removeAll(keepingCapacity: true)
    }

    // Most siblings hold one environment, so the first of them settles for the others
    // whether the new one is the one they have.
    var adopted: (old: EnvironmentValues, new: EnvironmentValues)?
    for child in newChildren {
      if let existingIndex = remaining.firstIndex(where: { $0.slot == child.slot }) {
        // A child found past the front of the remaining ones moved ahead of the ones
        // before it.
        let isFirst = existingIndex == remaining.startIndex
        let existing =
          isFirst ? remaining.removeFirst() : remaining.remove(at: existingIndex)
        var environment = child.environment
        if let adopted, environment.isIdentical(to: adopted.new),
          existing.environment.isIdentical(to: adopted.old)
        {
          environment = adopted.old
        } else if !environment.isIdentical(to: existing.environment),
          environment._hasEqualValues(as: existing.environment)
        {
          adopted = (existing.environment, environment)
          environment = existing.environment
        }
        let updated = reconcile(
          node: existing,
          view: child.view,
          environment: environment,
          environmentOverrides: child.environmentOverrides
        )
        updated.parent = node
        reconciled.append(updated)
        changed = changed || !isFirst || updated !== existing
      } else {
        reconciled.append(
          buildNode(
            view: child.view,
            identity: node.identity.appending(child.slot.description),
            slot: child.slot,
            parent: node,
            environment: child.environment,
            environmentOverrides: child.environmentOverrides
          )
        )
        changed = true
      }
    }

    for removed in remaining {
      destroy(removed)
    }
    changed = changed || !remaining.isEmpty
    // The same list keeps what the last layout found in it to paint: an update that changes
    // nothing asks for no layout to find it again.
    if changed {
      node.children = reconciled
    }
    return changed
  }

  private func destroy(_ node: RuntimeNode) {
    if node.opensLayer, let index = layers.firstIndex(where: { $0.opener === node }) {
      closeLayer(at: index)
    }
    focusRouter.forget(node)
    if node.namesFocus {
      focusValues.remove(node)
    }
    node.needsFocusUpdate = false
    node.needsStateUpdate = false
    pointerRouter.forget(node)
    if node.readsDeclaredKeys {
      keyReaders.removeAll { $0 === node }
    }
    if node.isLayerMark {
      layerMarks.removeAll { $0 === node }
    }
    if node.claimsBySight {
      sightClaimers.removeAll { $0 === node }
      // Not left to the view's end: something may hold the node until the frame is over.
      _ = (node.view as? any SightClaimingView)?._claiming(
        isInSight: false, at: clock.now, in: node.environment)
    }
    if node.readsFocusWithin {
      focusWithinViews.removeAll { $0 === node }
    }
    for child in node.children {
      destroy(child)
    }
    statistics.nodesDestroyed += 1
  }

  /// What `node` measures at `proposal`: what it measured at it before, while neither it
  /// nor anything below it has been marked for layout since, and otherwise measured now.
  private func measure(_ node: RuntimeNode, proposal: ProposedSize) -> TerminalSize {
    var proposal = proposal
    // What a fraction is of tells offers apart only where there is one, so every other view
    // is measured once for them all.
    if proposal.hasSeparateBase {
      proposal.fractionBase =
        hasFraction(node)
        ? proposal.fractionBase
        : FractionBase(width: proposal.width, height: proposal.height)
    }
    if let cached = node.measurement(at: proposal, pass: layoutPass) {
      node.proposal = proposal
      node.measuredSize = cached
      return cached
    }

    node.proposal = proposal
    statistics.measurements += 1

    let measured: TerminalSize
    if let leafStorage = node.leafStorage {
      measured = Self.sanitized(
        leafStorage.sizeThatFits(proposal, environment: node.environment)
      )
    } else if let layout = node.layoutView {
      measured = Self.sanitized(
        layout._sizeThatFits(
          proposal,
          subviews: makeLayoutSubviews(for: node, collector: nil)
        )
      )
    } else {
      var width = 0
      var height = 0
      for child in node.children {
        let childProposal =
          forwardsCompleteProposal(from: node, to: child)
          ? proposal
          : proposal.withoutHeight
        let childSize = measure(child, proposal: childProposal)
        width = max(width, childSize.columns)
        height = max(height, childSize.rows)
      }
      measured = TerminalSize(columns: width, rows: height)
    }

    node.remember(measured, at: proposal, pass: layoutPass)
    node.measuredSize = measured
    return measured
  }

  /// Whether a node that is neither a leaf nor a layout passes `child` its whole proposal.
  ///
  /// A wrapper with one child stands in for that child, so the child is proposed what the
  /// wrapper is, and measures what the wrapper reports. Children of a node with several
  /// children are proposed only the width, unless the child leads through single children
  /// to a layout, which reads the height itself.
  private func forwardsCompleteProposal(from node: RuntimeNode, to child: RuntimeNode)
    -> Bool
  {
    node.children.count == 1 || leadsToLayout(child)
  }

  private func leadsToLayout(_ node: RuntimeNode) -> Bool {
    if node.isLayout {
      return true
    }
    guard node.children.count == 1, let child = node.children.first else {
      return false
    }
    return leadsToLayout(child)
  }

  /// Places `node` in `frame`, drawn within `clip`; `requestedClip` is the clip the layout
  /// that placed it asked for, if any.
  private func place(
    _ node: RuntimeNode, in frame: Rect, clip: Rect, requestedClip: Rect?
  ) {
    node.frame = frame
    node.isHidden = false
    node.requestedClip = requestedClip
    node.clip =
      frame.intersection(clip)
      ?? Rect(column: frame.origin.column, row: frame.origin.row, columns: 0, rows: 0)
    statistics.placements += 1
    // A host is placed before what it holds, so each layout gives it the first rider
    // placed below it over rows and no columns: one whose scroll view overflows and
    // keeps no column of its own.
    node.scrollEdgeHosting?.rider = nil
    if node.ridesScrollEdge, frame.size.columns == 0, frame.size.rows > 0 {
      giveScrollEdge(to: node)
    }

    guard let layout = node.layoutView else {
      let proposal =
        node.proposal
        ?? ProposedSize(width: frame.size.columns, height: frame.size.rows)
      for child in node.children {
        // A cached measurement restores only the node it was taken of, so each child is
        // measured again under this node's proposal before it is placed.
        let childSize = measure(
          child,
          proposal: forwardsCompleteProposal(from: node, to: child)
            ? proposal : proposal.withoutHeight
        )
        let childFrame =
          child.isLayout
          ? frame
          : Rect(origin: frame.origin, size: childSize)
        place(child, in: childFrame, clip: node.clip, requestedClip: nil)
      }
      return
    }

    let collector = _LayoutPlacementCollector()
    let proposal =
      node.proposal
      ?? ProposedSize(width: frame.size.columns, height: frame.size.rows)
    let subviews = makeLayoutSubviews(for: node, collector: collector)
    layout._placeSubviews(in: frame, proposal: proposal, subviews: subviews)
    if node.holdsScrollPort, var scroller = layout as? any _ScrollPortView {
      // The view changes in place and nothing is invalidated: the port records what this
      // layout drew, and is written only when it differs, so an idle frame copies nothing.
      let port = scroller._port(in: frame, proposal: proposal, subviews: subviews)
      if port != scroller.port {
        scroller.port = port
        node.view = scroller
      }
    }

    let contents = placeLayoutChildren(
      of: node,
      in: frame,
      collector: collector,
      clip: node.clip,
      byScrollPort: node.holdsScrollPort
    )
    for list in contents.emptyLists {
      placeEmptyList(list, at: frame.origin, clip: node.clip)
    }
  }

  /// Gives `rider` to the nearest scroll edge host above it, unless the host already has a
  /// rider in this layout.
  private func giveScrollEdge(to rider: RuntimeNode) {
    if let hosting = scrollEdgeHosting(above: rider), hosting.rider == nil {
      hosting.rider = rider
    }
  }

  /// Whether `rider`'s scroll view keeps a column of its own: its right side is not the
  /// right side of the host's content, or another rider placed first in this layout holds
  /// the host's edge. Measured before it is placed, the rider reads the last layout's.
  private func scrollEdgeTaken(at rider: RuntimeNode) -> Bool {
    let taken = scrollEdgeIsTaken(at: rider)
    if rider.asksScrollEdgeTaken, rider.scrollEdgeTaken != taken,
      !answeredScrollEdgeRiders.contains(where: { $0.rider === rider })
    {
      answeredScrollEdgeRiders.append((rider, rider.scrollEdgeTaken))
    }
    rider.asksScrollEdgeTaken = true
    rider.scrollEdgeTaken = taken
    return taken
  }

  /// The answer of ``scrollEdgeTaken(at:)`` as the frames and the hosts' riders stand.
  private func scrollEdgeIsTaken(at rider: RuntimeNode) -> Bool {
    guard let hosting = scrollEdgeHosting(above: rider) else {
      return false
    }
    return !reachesScrollEdge(rider, of: hosting)
      || (hosting.rider != nil && hosting.rider !== rider)
  }

  /// Marks for layout each rider the layout just done leaves with another answer than the
  /// layout before it did, and answers whether there is one.
  ///
  /// A rider is asked while it is measured, by the host's last rider, and while it is
  /// placed, when the host has none until one that overflows is placed. A scroll view that
  /// fits, around one that overflows, so hears two answers in every layout; only the
  /// answer the layout ends with says whether anything moved.
  private func settleScrollEdgeRiders() -> Bool {
    var moved = false
    for (rider, before) in answeredScrollEdgeRiders {
      rider.scrollEdgeTaken = scrollEdgeIsTaken(at: rider)
      if rider.scrollEdgeTaken != before {
        rider.markNeedsLayout()
        moved = true
      }
    }
    answeredScrollEdgeRiders.removeAll(keepingCapacity: true)
    return moved
  }

  /// Whether the right side of `rider`'s scroll view is the right side of the content of
  /// the host `hosting` keeps, as the two were last placed; before either is, it is taken
  /// to be, as a lone scroll view's is.
  private func reachesScrollEdge(
    _ rider: RuntimeNode, of hosting: ScrollEdgeHosting
  ) -> Bool {
    guard let edge = scrollEdge(of: rider, hosting) else {
      return true
    }
    let inset = edge.host.edgeInset(
      columns: edge.hostFrame.size.columns, surfaceColumns: size.columns)
    return edge.scrollerFrame.origin.column + edge.scrollerFrame.size.columns
      >= edge.hostFrame.origin.column + edge.hostFrame.size.columns - inset
  }

  /// Whether the ring of the nearest host above `rider` stands right beside its scroll
  /// view, as the two were last placed.
  private func scrollEdgeIsBesideRing(at rider: RuntimeNode) -> Bool {
    guard let hosting = scrollEdgeHosting(above: rider),
      let edge = scrollEdge(of: rider, hosting),
      let ring = edge.host.ringColumn(columns: edge.hostFrame.size.columns)
    else {
      return false
    }
    return edge.scrollerFrame.origin.column + edge.scrollerFrame.size.columns
      >= edge.hostFrame.origin.column + ring
  }

  /// `rider`'s scroll view and the host `hosting` keeps, where each was last placed; `nil`
  /// before either is.
  private func scrollEdge(
    of rider: RuntimeNode, _ hosting: ScrollEdgeHosting
  ) -> (scrollerFrame: Rect, host: any _ScrollEdgeHost, hostFrame: Rect)? {
    var ancestor = rider.parent
    while let current = ancestor, !current.holdsScrollPort {
      ancestor = current.parent
    }
    guard let scroller = ancestor, let host = hosting.host,
      let view = host.view as? any _ScrollEdgeHost,
      scroller.frame.size.columns > 0, host.frame.size.columns > 0
    else {
      return nil
    }
    return (scroller.frame, view, host.frame)
  }

  /// What the nearest scroll edge host above `rider` keeps of its rider, or `nil` when a
  /// barrier stands between them or no host is above.
  private func scrollEdgeHosting(above rider: RuntimeNode) -> ScrollEdgeHosting? {
    var ancestor = rider.parent
    while let current = ancestor {
      if let hosting = current.scrollEdgeHosting, current.hasEdge {
        return hosting
      }
      if current.barsScrollEdge {
        return nil
      }
      ancestor = current.parent
    }
    return nil
  }

  /// Places the layout subviews below `node`, descending through view lists and the
  /// wrappers that apply to each of several subviews.
  ///
  /// Returns the union of the frames the layout placed, or `nil` when it placed none, and
  /// the child lists that contain no placed subview. Each nonempty descendant list takes
  /// the union of its children's frames, and each wrapper that applies to several subviews
  /// the union of the frames it gave them; the caller positions the returned empty lists.
  /// `byScrollPort` says whether the layout is a scroll port's.
  private func placeLayoutChildren(
    of node: RuntimeNode,
    in bounds: Rect,
    collector: _LayoutPlacementCollector,
    clip: Rect,
    byScrollPort: Bool
  ) -> (union: Rect?, emptyLists: [RuntimeNode]) {
    var union: Rect?
    var emptyLists: [RuntimeNode] = []
    for child in node.children {
      let childFrame: Rect?
      if child.isViewList || appliesToEachSubview(child) {
        let contents = placeLayoutChildren(
          of: child,
          in: bounds,
          collector: collector,
          clip: clip,
          byScrollPort: byScrollPort
        )
        if let contentsFrame = contents.union {
          let listFrame =
            collector.wrapperFrames[ObjectIdentifier(child)] ?? contentsFrame
          setListFrame(child, listFrame, clip: clip)
          for list in contents.emptyLists {
            placeEmptyList(list, at: listFrame.origin, clip: clip)
          }
          childFrame = listFrame
        } else {
          emptyLists.append(child)
          childFrame = nil
        }
      } else {
        childFrame = placeLayoutSubview(
          child,
          in: bounds,
          collector: collector,
          clip: clip,
          byScrollPort: byScrollPort
        )
      }

      if let childFrame {
        union = union.map { $0.union(childFrame) } ?? childFrame
      }
    }
    return (union, emptyLists)
  }

  /// Places one layout subview where the layout put it and returns its frame, or hides it
  /// at the layout's origin and returns `nil` when the layout did not place it.
  ///
  /// A scroll port's clip to its viewport is not recorded as the clip the subview asked
  /// for: the room of a scroll port's content undoes it, as it undoes the port's own clip.
  private func placeLayoutSubview(
    _ child: RuntimeNode,
    in bounds: Rect,
    collector: _LayoutPlacementCollector,
    clip: Rect,
    byScrollPort: Bool
  ) -> Rect? {
    guard let placement = collector.placements[ObjectIdentifier(child)] else {
      placeHidden(child, at: bounds.origin, clip: clip)
      return nil
    }

    let childSize = measure(child, proposal: placement.proposal)
    let childFrame = Rect(origin: placement.origin, size: childSize)
    let childClip: Rect
    if let requestedClip = placement.clip {
      childClip =
        requestedClip.intersection(clip)
        ?? Rect(
          origin: placement.origin,
          size: TerminalSize(columns: 0, rows: 0)
        )
    } else {
      childClip = clip
    }
    place(
      child, in: childFrame, clip: childClip,
      requestedClip: byScrollPort ? nil : placement.clip)
    return childFrame
  }

  /// Gives `node` and every descendant a zero-size frame at `origin`, so nothing below a
  /// subview the layout did not place keeps its measured size.
  private func placeHidden(_ node: RuntimeNode, at origin: TerminalPosition, clip: Rect) {
    let frame = Rect(origin: origin, size: TerminalSize(columns: 0, rows: 0))
    setListFrame(node, frame, clip: clip)
    node.isHidden = true
    for child in node.children {
      placeHidden(child, at: origin, clip: node.clip)
    }
  }

  /// Gives a list that holds no placed subview, and each of its descendant lists, a
  /// zero-size frame at `origin`.
  private func placeEmptyList(
    _ list: RuntimeNode,
    at origin: TerminalPosition,
    clip: Rect
  ) {
    let frame = Rect(origin: origin, size: TerminalSize(columns: 0, rows: 0))
    setListFrame(list, frame, clip: clip)
    for child in list.children
    where child.isViewList || appliesToEachSubview(child) {
      placeEmptyList(child, at: origin, clip: clip)
    }
  }

  /// Gives `list` `frame`, drawn within `clip`. A list is placed by no layout of its own,
  /// so it asks for no clip, whatever a layout asked for when it last placed the node.
  private func setListFrame(_ list: RuntimeNode, _ frame: Rect, clip: Rect) {
    list.frame = frame
    list.isHidden = false
    list.requestedClip = nil
    list.clip =
      frame.intersection(clip)
      ?? Rect(origin: frame.origin, size: TerminalSize(columns: 0, rows: 0))
    statistics.placements += 1
  }

  /// Builds one subview per child of `node`, descending through view lists, and through
  /// wrappers whose content gives other than one subview, so each element is measured and
  /// placed by the layout individually.
  private func makeLayoutSubviews(
    for node: RuntimeNode,
    collector: _LayoutPlacementCollector?
  ) -> _LayoutSubviewsProxy {
    var subviews: [_LayoutSubviewProxy] = []
    subviews.reserveCapacity(node.children.count)
    appendLayoutSubviews(
      of: node, in: nil, wrappers: [],
      pass: _LayoutPass(graph: self, collector: collector),
      to: &subviews)
    let hasFraction = { [weak self, node] in self?.hasFraction(node) == true }
    return _LayoutSubviewsProxy(
      subviews, environment: node.environment, hasFraction: hasFraction)
  }

  /// Appends the subviews below `node`, each under `wrappers`, the wrappers between the
  /// layout and `node` that apply to each subview, outermost first, each marked with
  /// whether a view list lies directly below it.
  ///
  /// `place` is where `node` stands in the nearest keyed element around it, `nil` when no
  /// element is.
  private func appendLayoutSubviews(
    of node: RuntimeNode,
    in place: _LayoutElementPlace?,
    wrappers: [_SubviewChainLink],
    pass: _LayoutPass,
    to subviews: inout [_LayoutSubviewProxy]
  ) {
    let count = node.children.count
    for (index, child) in node.children.enumerated() {
      let childPlace =
        if case .id? = child.slot {
          _LayoutElementPlace(element: child)
        } else {
          place?.member(index, of: count)
        }
      appendLayoutSubviews(
        at: child, in: childPlace, wrappers: wrappers, pass: pass, to: &subviews
      )
    }
  }

  /// Appends the subview `child` is, or those below it when a layout looks through it, as
  /// ``appendLayoutSubviews(of:in:wrappers:pass:to:)`` does for each of its children.
  private func appendLayoutSubviews(
    at child: RuntimeNode,
    in place: _LayoutElementPlace?,
    wrappers: [_SubviewChainLink],
    pass: _LayoutPass,
    to subviews: inout [_LayoutSubviewProxy]
  ) {
    if child.isViewList {
      var wrappers = wrappers
      if !wrappers.isEmpty {
        wrappers[wrappers.count - 1].isListedBelow = true
      }
      appendLayoutSubviews(
        of: child, in: place, wrappers: wrappers, pass: pass, to: &subviews)
      return
    }
    if appliesToEachSubview(child) {
      appendLayoutSubviews(
        of: child,
        in: place,
        wrappers: wrappers + [_SubviewChainLink(node: child)],
        pass: pass,
        to: &subviews
      )
      return
    }

    let id = place?.id ?? _LayoutSubviewID(node: child.serial)
    guard wrappers.isEmpty else {
      let views = _SubviewChainLink.fittedViews(of: wrappers, over: child.view)
      subviews.append(
        wrappedSubview(
          child,
          id: id,
          wrappers: zip(wrappers, views).map {
            _SubviewWrapper(node: $0.node, view: $1)
          }[...],
          collector: pass.collector
        )
      )
      return
    }
    subviews.append(
      _LayoutSubviewProxy(
        id: id,
        measure: { [pass, child] proposal in
          pass.graph?.measure(child, proposal: proposal)
            ?? TerminalSize(columns: 0, rows: 0)
        },
        place: { [pass, child] origin, proposal, clip in
          pass.collector?.placements[ObjectIdentifier(child)] = _LayoutPlacement(
            origin: origin,
            proposal: proposal,
            clip: clip
          )
        },
        value: { [pass, child] key in
          pass.graph?.layoutValue(for: key, in: child)
        }
      )
    )
  }

  /// The subview `child` gives under `wrappers`: each wrapper that is a layout measures and
  /// places `child` as if it held only `child`, and the layout values of `wrappers` come
  /// before those of `child`. Each wrapper acts as the view it holds for `child`, fitted to
  /// `child` when it is a ``_SubviewFittedModifier``.
  private func wrappedSubview(
    _ child: RuntimeNode,
    id: _LayoutSubviewID,
    wrappers: ArraySlice<_SubviewWrapper>,
    collector: _LayoutPlacementCollector?
  ) -> _LayoutSubviewProxy {
    let modifier = wrappers.firstIndex { $0.view is any _LayoutView }
    return _LayoutSubviewProxy(
      id: id,
      measure: { [weak self, child] proposal in
        guard let self else {
          return TerminalSize(columns: 0, rows: 0)
        }
        guard let modifier, let layout = wrappers[modifier].view as? any _LayoutView
        else {
          return measure(child, proposal: proposal)
        }
        let inner = wrappedSubview(
          child,
          id: id,
          wrappers: wrappers[(modifier + 1)...],
          collector: nil
        )
        return Self.sanitized(
          layout._sizeThatFits(proposal, subviews: _LayoutSubviewsProxy([inner]))
        )
      },
      place: { [weak self, child, weak collector] origin, proposal, clip in
        guard let self, let collector else {
          return
        }
        guard let modifier, let layout = wrappers[modifier].view as? any _LayoutView
        else {
          collector.placements[ObjectIdentifier(child)] = _LayoutPlacement(
            origin: origin,
            proposal: proposal,
            clip: clip
          )
          return
        }
        let inner = wrappedSubview(
          child,
          id: id,
          wrappers: wrappers[(modifier + 1)...],
          collector: collector
        )
        let size = Self.sanitized(
          layout._sizeThatFits(proposal, subviews: _LayoutSubviewsProxy([inner]))
        )
        let bounds = Rect(origin: origin, size: size)
        let key = ObjectIdentifier(wrappers[modifier].node)
        collector.wrapperFrames[key] =
          collector.wrapperFrames[key]?.union(bounds) ?? bounds
        layout._placeSubviews(
          in: bounds,
          proposal: proposal,
          subviews: _LayoutSubviewsProxy([
            _LayoutSubviewProxy(
              id: inner.id,
              measure: inner.measure,
              place: { innerOrigin, innerProposal, innerClip in
                if let innerClip = Self.intersection(of: clip, innerClip, at: innerOrigin)
                {
                  inner.placeClipped(innerOrigin, innerProposal, innerClip)
                } else {
                  inner.place(innerOrigin, innerProposal)
                }
              },
              value: inner.value
            )
          ])
        )
      },
      value: { [weak self, child] key in
        guard let self else {
          return nil
        }
        if key == ObjectIdentifier(_FilledAxesKey.self) {
          return wrappers.reversed().reduce(filledAxes(child)) { axes, wrapper in
            (wrapper.view as? any _FillingView)?._filledAxes(holding: axes) ?? axes
          }
        }
        for wrapper in wrappers {
          if let provider = wrapper.view as? any _LayoutValueProvider,
            let value = provider._layoutValue(for: key)
          {
            return value
          }
        }
        return layoutValue(for: key, in: child)
      }
    )
  }

  /// Whether a layout around `node` looks through it to the subviews its content gives
  /// (see ``RuntimeNode/appliesToEachSubview(given:)``).
  private func appliesToEachSubview(_ node: RuntimeNode) -> Bool {
    node.isSubviewWrapper
      && node.appliesToEachSubview(given: subviewSpread(of: node.children[0]))
  }

  /// How many layout subviews `node` gives, counting no further than two, and whether it
  /// gives them through a view list.
  ///
  /// A layout pass asks this of every node a chain of wrappers holds, at each wrapper of
  /// the chain, so the pass remembers each answer and finds it once per node.
  private func subviewSpread(of node: RuntimeNode) -> _SubviewSpread {
    let key = ObjectIdentifier(node)
    if let spread = subviewSpreads[key] {
      return spread
    }
    subviewSpreadVisits += 1
    let spread = node.subviewSpread { subviewSpread(of: $0) }
    subviewSpreads[key] = spread
    return spread
  }

  private func takesRows(_ node: RuntimeNode) -> Bool {
    if let takesRows = node.takesRows {
      return takesRows
    }
    let itself =
      node.takesRowsItself
      && (node.view as? any _RowTakingView)?._takesRows(in: node.environment) == true
    let takesRows = itself || node.children.contains { self.takesRows($0) }
    node.takesRows = takesRows
    return takesRows
  }

  /// Whether `node` or one below it has a fraction.
  private func hasFraction(_ node: RuntimeNode) -> Bool {
    if let hasFraction = node.hasFraction {
      return hasFraction
    }
    let itself =
      node.resolvesFractions && (node.view as? any _FractionView)?._hasFraction == true
    let hasFraction = itself || node.children.contains { self.hasFraction($0) }
    node.hasFraction = hasFraction
    return hasFraction
  }

  /// The axes `node` fills.
  private func filledAxes(_ node: RuntimeNode) -> _FilledAxes {
    if let filledAxes = node.filledAxes {
      return filledAxes
    }
    let filling = node.resolvesFilledAxes ? node.view as? any _FillingView : nil
    var axes: _FilledAxes = []
    if let index = filling?._fillingIndex, node.children.indices.contains(index) {
      axes = filledAxes(node.children[index])
    } else {
      for child in node.children {
        axes.formUnion(filledAxes(child))
      }
    }
    axes = filling?._filledAxes(holding: axes) ?? axes
    node.filledAxes = axes
    return axes
  }

  private func layoutValue(for key: ObjectIdentifier, in node: RuntimeNode) -> Any? {
    if key == ObjectIdentifier(_FilledAxesKey.self) {
      return filledAxes(node)
    }
    if key == ObjectIdentifier(_TakesRowsKey.self) {
      return takesRows(node)
    }
    if node.ridesScrollEdge, key == ObjectIdentifier(_ScrollEdgeTakenKey.self) {
      return scrollEdgeTaken(at: node)
    }
    if node.ridesScrollEdge, key == ObjectIdentifier(_ScrollEdgeBesideRingKey.self) {
      return scrollEdgeIsBesideRing(at: node)
    }
    if node.givesLayoutValues,
      let provider = node.view as? any _LayoutValueProvider,
      let value = provider._layoutValue(for: key)
    {
      return value
    }

    if node.relaysLayoutValues,
      let relay = node.view as? any _LayoutValueRelay,
      relay._relaysLayoutValue(for: key)
    {
      return layoutValueSource(below: node).flatMap { layoutValue(for: key, in: $0) }
    }

    if key == ObjectIdentifier(_FrameFractionsKey.self),
      node.layoutView?._modifiesEachSubview == false
    {
      return nil
    }
    return node.onlyChild.flatMap { layoutValue(for: key, in: $0) }
  }

  /// The first ``_LayoutValueSource`` below `node`, in the order its children stand.
  private func layoutValueSource(below node: RuntimeNode) -> RuntimeNode? {
    for child in node.children {
      if child.view is any _LayoutValueSource {
        return child
      }
      if let source = layoutValueSource(below: child) {
        return source
      }
    }
    return nil
  }

  private func render(
    _ node: RuntimeNode, into frame: borrowing Frame, ringHost: RuntimeNode?,
    isRingTinted: Bool = false
  ) {
    paintVisits += 1
    let isRingTinted =
      node.canHostFocusRing && node.hasEdge ? node === ringHost : isRingTinted
    if node.isPane, node === ringHost {
      paneLines.focusedPane = node.clip
    }
    if let leafStorage = node.leafStorage, !node.clip.isEmpty {
      frame.withRenderRegion(in: node.frame, clip: node.clip) { region in
        if let line = leafStorage.lineStorage {
          line.render(
            in: &region, environment: node.environment, at: node.frame.origin,
            around: paneLines.around)
          if let drawn = line.line(
            cells: node.clip, at: node.frame.origin, environment: node.environment)
          {
            paneLines.append(drawn)
          }
        } else {
          leafStorage.render(
            in: &region,
            environment: isRingTinted ? ringTintedEnvironment(of: node) : node.environment
          )
        }
      }
      statistics.renderedNodes += 1
    }

    if node.isPaneStack {
      renderPaneStack(
        node, into: frame, ringHost: ringHost, isRingTinted: isRingTinted)
      return
    }
    for child in childrenToPaint(of: node) {
      render(child, into: frame, ringHost: ringHost, isRingTinted: isRingTinted)
    }
  }

  /// The children of `node` the paint pass visits: none before the first, and none after the
  /// last, that has something in sight.
  private func childrenToPaint(of node: RuntimeNode) -> ArraySlice<RuntimeNode> {
    paintsEverything ? node.children[...] : node.children[node.drawnChildren]
  }

  /// Draws the panes of a ``_PaneStackView``, then the lines between and around them, which
  /// join the lines drawn before them.
  private func renderPaneStack(
    _ node: RuntimeNode, into frame: borrowing Frame, ringHost: RuntimeNode?,
    isRingTinted: Bool
  ) {
    let outer = paneLines.enterStack()
    for child in childrenToPaint(of: node) where child.isPane {
      render(child, into: frame, ringHost: ringHost, isRingTinted: isRingTinted)
    }
    for child in childrenToPaint(of: node) where !child.isPane {
      render(child, into: frame, ringHost: ringHost, isRingTinted: isRingTinted)
    }
    paneLines.leaveStack(outer)
  }

  /// The environment a leaf under the tinted ring draws in: a part of the ring is told of
  /// the tint, and the ring's title takes the `focus` role where it sets no colour of its
  /// own, keeping its own weight.
  private func ringTintedEnvironment(of node: RuntimeNode) -> EnvironmentValues {
    var environment = node.environment
    if node.drawsRingPart {
      environment.drawsFocusWithinRing = true
    } else if let base = environment.ringTitleBase,
      environment.defaultStyle.foreground == base.foreground
    {
      var focused = environment.defaultStyle.merging(environment.styleRoles[.focus])
      if !environment.defaultStyle.attributes.contains(.bold) {
        focused.attributes.remove(.bold)
      }
      // The default `focus` role is the title's own bold, so nothing is copied for it.
      if focused != environment.defaultStyle {
        environment.defaultStyle = focused
      }
    }
    return environment
  }

  /// Draws each layer that has a frame over what is drawn before it, in the list's order.
  ///
  /// A layer that dims the page turns every cell drawn before it to the `disabled` role,
  /// and a layer covers the pictures before it in the whole of its frame, filled or not.
  /// The caret of a view below the layer that has the keys is shown only when the layer's
  /// owner has the keys and the caret is on its cells, and that of a view in a layer above
  /// it, or in any layer while the page has the keys, never. A layer drawn over a caret
  /// hides it.
  private func renderLayers(into frame: borrowing Frame, ringHost: RuntimeNode?) {
    guard !layers.isEmpty else {
      return
    }
    let holder = keyLayerIndex
    for (index, layer) in layers.enumerated() {
      if let caret = frame.visibleCursor,
        layer.frame?.rect.contains(caret) == true
          || (index == holder && !hasKeys(ownerOf: layer, at: caret))
      {
        frame.hideCursor()
      }
      if let rect = layer.frame?.rect {
        if layer.options.dimsPage {
          frame.restyle(layer.opener.environment.styleRoles[.disabled])
        }
        frame.cutPictures(under: rect)
        let caret = frame.visibleCursor
        render(layer.root, into: frame, ringHost: ringHost)
        if index > holder ?? -1 {
          if let caret {
            frame.setCursorPosition(caret)
          } else {
            frame.hideCursor()
          }
        }
      }
      clearRenderFlags(layer.root)
    }
  }

  /// Whether the owner of `layer` has the layer's keys and `position` is on its cells.
  private func hasKeys(ownerOf layer: Layer, at position: TerminalPosition) -> Bool {
    let owner = owner(of: layer)
    return focusRouter.node === owner && owner.clip.contains(position)
  }

  private func markSubtreeNeedsLayout(_ node: RuntimeNode) {
    node.needsLayout = true
    node.needsRender = true
    node.forgetMeasurements()
    for child in node.children {
      markSubtreeNeedsLayout(child)
    }
  }

  /// Ends the layout of `node` and everything below it: nothing there needs layout, and
  /// each node knows which of its children the paint pass has to visit.
  ///
  /// What counts is the clip of the leaves, since a view whose own clip is empty can hold
  /// one that is in sight: a view list has no clip of its own, and a wrapper's may be
  /// smaller than what it wraps. A pane counts wherever it is, since the focused one tells
  /// the lines around it where it lies.
  ///
  /// - Returns: Whether the paint pass has to visit `node`.
  @discardableResult
  private func finishLayout(_ node: RuntimeNode) -> Bool {
    node.needsLayout = false
    var first: Int?
    var last = 0
    for (index, child) in node.children.enumerated() where finishLayout(child) {
      first = first ?? index
      last = index
    }
    node.drawnChildren = first.map { $0..<(last + 1) } ?? 0..<0
    return first != nil || node.isPane || (node.leafStorage != nil && !node.clip.isEmpty)
  }

  /// Marks `node` and everything below it as drawn. A node is only ever marked together
  /// with those above it, so there is nothing to clear below one that is not.
  private func clearRenderFlags(_ node: RuntimeNode) {
    guard node.needsRender else {
      return
    }
    node.needsRender = false
    for child in node.children {
      clearRenderFlags(child)
    }
  }

  private func aggregateRequirements(_ node: RuntimeNode) -> TerminalRequirements {
    node.children.reduce(node.terminalRequirements) { result, child in
      .union(result, aggregateRequirements(child))
    }
  }

  /// The parts each visible described view draws that a tool can address, by the identity
  /// of the view, for the views that have any.
  ///
  /// This is apart from ``diagnostics``: a view draws its parts again to name them, so only
  /// a tool that addresses parts pays for it, and a frame never does.
  package func describedParts() -> [NodeIdentity: [DescribedPart]] {
    var result: [NodeIdentity: [DescribedPart]] = [:]
    collectParts(rootNode, into: &result)
    return result
  }

  /// The view the node `identity` names holds now, as the graph last brought it up to
  /// date and laid it out, or `nil` when no node has that identity.
  package func view(at identity: NodeIdentity) -> (any View)? {
    node(at: identity)?.view
  }

  /// How many measurements the node `identity` names keeps for the next layout pass to
  /// reuse, or `nil` when no node has that identity.
  package func keptMeasurementCount(at identity: NodeIdentity) -> Int? {
    node(at: identity)?.keptMeasurementCount
  }

  private func node(at identity: NodeIdentity) -> RuntimeNode? {
    func find(in node: RuntimeNode) -> RuntimeNode? {
      if node.identity == identity {
        return node
      }
      for child in node.children {
        if let found = find(in: child) {
          return found
        }
      }
      return nil
    }
    if let found = find(in: rootNode) {
      return found
    }
    for layer in layers {
      if let found = find(in: layer.root) {
        return found
      }
    }
    return nil
  }

  private func collectParts(
    _ node: RuntimeNode, into result: inout [NodeIdentity: [DescribedPart]]
  ) {
    if let view = node.view as? any DescribedView, !node.frame.isEmpty,
      node.isVisible
    {
      let parts = view.describedParts(
        in: node.frame.size, charset: node.environment.charset)
      if !parts.isEmpty {
        result[node.identity] = parts
      }
    }
    for child in node.children {
      collectParts(child, into: &result)
    }
    if let layerRoot = node.layerRoot {
      collectParts(layerRoot, into: &result)
    }
  }

  /// The diagnostics of the page's nodes and then of each layer's, as they are drawn.
  private func diagnosticNodes() -> [NodeDiagnostics] {
    var result: [NodeDiagnostics] = []
    appendDiagnostics(rootNode, to: &result)
    for layer in layers {
      appendDiagnostics(layer.root, to: &result, inert: layer.isInert)
    }
    return result
  }

  /// Appends the diagnostics of `node` and the nodes below it, in document order. `inert`
  /// says whether a view above `node`, or around the opener of its layer, is inert, which
  /// leaves it no input, as routing reads it.
  private func appendDiagnostics(
    _ node: RuntimeNode, to result: inout [NodeDiagnostics], inert: Bool = false
  ) {
    let inert =
      inert || node.canBeInert && (node.view as? any _InertView)?.isInert == true
    let view = node.isDescribed ? node.view as? any DescribedView : nil
    let described = inert ? nil : view
    var diagnostics = NodeDiagnostics(
      identity: node.identity,
      viewType: node.viewTypeName,
      parentIdentity: node.parent?.identity,
      childIdentities: node.children.map(\.identity),
      proposal: node.proposal,
      measuredSize: node.measuredSize,
      frame: node.frame,
      clip: node.clip,
      environmentOverrides: node.environmentOverrides.map(name),
      handlerKinds: inert ? [] : Self.handlerKinds(of: node),
      requestedTerminalRequirements: node.terminalRequirements,
      needsLayout: node.needsLayout,
      needsRender: node.needsRender
    )
    diagnostics.viewDescription = view?.viewDescription
    diagnostics.isStructural = isStructural(node)
    diagnostics.isFocusable = described?.isFocusable == true
    diagnostics.isFocused = node === focusRouter.node
    diagnostics.isInert = inert
    diagnostics.pointerInterest = described?.pointerInterest(in: node.environment) ?? []
    if node.holdsViewState {
      diagnostics.viewState = (node.view as? any StatefulView)?.stateDescription ?? [:]
    }
    if let scroller = portNode(reportedBy: node),
      let port = (scroller.view as? any _ScrollPortView)?.port
    {
      diagnostics.viewState.merge(
        port.stateDescription(scrolledByUser: scroller.isScrolledByUser)
      ) { _, port in port }
    }
    result.append(diagnostics)
    for child in node.children {
      appendDiagnostics(child, to: &result, inert: inert)
    }
  }

  /// The node whose scroll port tools read on `node`: `node` itself, or for a view that
  /// reports the port it wraps, the first one below it.
  private func portNode(reportedBy node: RuntimeNode) -> RuntimeNode? {
    var inner = node
    if node.view is any _ScrollPortReporting {
      while !inner.holdsScrollPort, inner.children.count == 1 {
        inner = inner.children[0]
      }
    }
    return inner.holdsScrollPort ? inner : nil
  }

  private func name(_ override: EnvironmentOverride) -> String {
    switch override {
    case .named(let name):
      return name
    case .keyPath(let keyPath):
      if let name = environmentOverrideNames[keyPath] {
        return name
      }
      let name = String(reflecting: keyPath)
      environmentOverrideNames[keyPath] = name
      return name
    }
  }

  /// Whether the view of `node` is one of the library's structural nodes: a view list, a
  /// slot, a modifier, an identity wrapper, or a layout the described tree passes through,
  /// such as `frame` or `padding`. A layout drawn as cells, an app's own included, is not
  /// one.
  private func isStructural(_ node: RuntimeNode) -> Bool {
    guard node.isStructural else {
      return false
    }
    guard node.guidesDescription, let walkable = node.view as? any _DescriptionWalkable
    else {
      return !node.isLayout
    }
    if case .cells = walkable._descriptionWalkTreatment {
      return false
    }
    return true
  }

  private func appendDump(_ node: RuntimeNode, depth: Int, to lines: inout [String]) {
    let indent = String(repeating: "  ", count: depth)
    let proposal = node.proposal.map(Self.describe) ?? "unmeasured"
    let measured = node.measuredSize.map(Self.describe) ?? "unmeasured"
    lines.append(
      "\(indent)\(node.identity) \(node.viewTypeName) proposal=\(proposal) "
        + "measured=\(measured) frame=\(Self.describe(node.frame)) "
        + "clip=\(Self.describe(node.clip)) dirty=[layout:\(node.needsLayout),render:\(node.needsRender)] "
        + "environment=\(node.environmentOverrides.map(name)) "
        + "handlers=\(Self.handlerKinds(of: node)) "
        + "requirements=\(node.terminalRequirements)"
    )
    for child in node.children {
      appendDump(child, depth: depth + 1, to: &lines)
    }
  }
}

extension ViewGraph {
  /// The intersection of two requested clips, either of which may be absent.
  private static func intersection(
    of outer: Rect?, _ inner: Rect?, at origin: TerminalPosition
  )
    -> Rect?
  {
    guard let outer else {
      return inner
    }
    guard let inner else {
      return outer
    }
    return outer.intersection(inner)
      ?? Rect(origin: origin, size: TerminalSize(columns: 0, rows: 0))
  }

  private static func sanitized(_ size: TerminalSize) -> TerminalSize {
    TerminalSize(columns: max(size.columns, 0), rows: max(size.rows, 0))
  }

  private static func describe(_ proposal: ProposedSize) -> String {
    "(\(proposal.width.map(String.init) ?? "nil"),\(proposal.height.map(String.init) ?? "nil"))"
  }

  private static func describe(_ size: TerminalSize) -> String {
    "(\(size.columns)x\(size.rows))"
  }

  private static func describe(_ rect: Rect) -> String {
    "(\(rect.origin.column),\(rect.origin.row),\(rect.size.columns)x\(rect.size.rows))"
  }
}

// MARK: - Time

extension ViewGraph {
  /// The time the views read, counted from the program's first frame. It stands at zero
  /// until ``advance(to:)`` moves it.
  package var time: Duration {
    clock.now
  }

  /// The earliest instant, later than ``time``, that a ticking view asks for, or `nil`
  /// when none asks for one: the time a host next calls ``advance(to:)``.
  ///
  /// The graph lays out first when layout is pending. A view ticks while a cell of it is in
  /// sight, under an open layer or not. One whose own frame has no cells has nothing to
  /// clip away, so it ticks while nothing hides it. One that is hidden, or has cells that
  /// are all clipped or scrolled away, asks for nothing until it comes back. The value is
  /// collected with the focus order, so reading it walks no tree.
  package var nextTick: Duration? {
    layoutIfNeeded()
    var earliest: Duration?
    for node in tickingNodes {
      guard let dueAt = comingInstant(of: node) else {
        continue
      }
      earliest = earliest.map { min($0, dueAt) } ?? dueAt
    }
    return earliest
  }

  /// What the ticking views that ask for an instant to come ask for, in document order,
  /// the page before the layers. ``nextTick`` is the earliest of their instants; a host
  /// that waits for motion to end reads here whether any of it does.
  package var tickRequirements: [TickRequirement] {
    layoutIfNeeded()
    return tickingNodes.compactMap { node in
      comingInstant(of: node) == nil ? nil : tickRequirement(of: node)
    }
  }

  /// The instant `node` asks for, when it is later than ``time``.
  private func comingInstant(of node: RuntimeNode) -> Duration? {
    guard let dueAt = node.dueAt, dueAt > clock.now else {
      return nil
    }
    return dueAt
  }

  /// Moves the views' time on to `time` and marks each ticking view whose instant has
  /// come, and answers whether there was one, so that the graph is to be rendered.
  ///
  /// A leaf that is due is drawn again and not laid out; a view with a body has it
  /// evaluated again before the graph next lays out, as one whose state an event changed.
  /// The root and the views that are not due are not evaluated, unless the root's
  /// environment was replaced since the last ``update()``, which is then made. However
  /// many instants of a view have passed, it is brought up to date once, at `time`. A time
  /// that is not later than ``time`` changes nothing.
  @discardableResult
  package func advance(to time: Duration) -> Bool {
    guard time > clock.now else {
      return false
    }
    // What is pending is of the time before, and decides which views are in sight.
    layoutIfNeeded()
    clock.advance(to: time)
    var isDue = false
    for node in tickingNodes {
      guard let dueAt = node.dueAt, dueAt <= time else {
        continue
      }
      isDue = true
      if node.leafStorage != nil {
        node.dueAt = tickRequirement(of: node).next(after: time)
      } else if !node.needsStateUpdate {
        node.needsStateUpdate = true
        stateChangedNodes.append(node)
      }
      node.markNeedsRender()
    }
    guard isDue else {
      return false
    }
    if baseEnvironmentIsStale {
      update()
    } else {
      statistics = GraphStatistics()
      statistics.unreportedScrollGeometries = scrollSettler.unreportedPortCount
    }
    return true
  }

  private func tickRequirement(of node: RuntimeNode) -> TickRequirement {
    if let leafStorage = node.leafStorage {
      return leafStorage.tickRequirement(size: node.frame.size, in: node.environment)
    }
    return (node.view as? any DescribedView)?.tickRequirement(in: node.environment)
      ?? .none
  }
}

// MARK: - Focus, keys, and settling

extension ViewGraph {
  /// The identity of the view that holds focus, or `nil` when none does.
  ///
  /// While any focusable view is visible and routes input, one has focus: the first layout
  /// gives it to the view that has it by default, the first visible one in
  /// ``focusOrder`` that prefers default focus (`prefersDefaultFocus()`) or else the first
  /// visible one, and when the focused view stops taking focus, focus goes to that view
  /// again. Focus moves with Tab and Shift-Tab, a click, and ``focus(_:)`` and
  /// ``advanceFocus(_:)``. It is `nil` only while no view on screen takes focus and none
  /// was given it, after a pane collapsed under the focused view with none beside it to
  /// take focus (``_PaneStackView``), or in a graph that routes no input. Reading it lays
  /// the graph out first when layout is pending, so it answers for the views as they will
  /// be drawn. A focus change that layout makes is drawn in the frame that layout is
  /// for; any other is drawn from the next ``update()``.
  package var focusedIdentity: NodeIdentity? {
    layoutIfNeeded()
    return focusRouter.identity
  }

  /// The identities of the focusable views in document order: the order Tab moves focus
  /// through.
  ///
  /// A view is in the order when it is a described view that says it is focusable and it
  /// is visible, or only a scroll view holds it out of sight. A view is visible when its
  /// last layout placed it and its clip keeps room, so the graph draws it. A view a scroll
  /// view has scrolled away is brought into sight when it takes focus; until then it takes
  /// no press and no focus by default. A view the layout did not place, such as a hidden
  /// kind or a candidate a `ViewThatFits` did not choose, is left out, as is one inside a
  /// zero-height or zero-width frame and one clipped out of sight by something that does
  /// not scroll. Views that share an identity, as duplicate `ForEach` ids give, appear
  /// once. Reading the order lays the graph out first when layout is pending.
  ///
  /// A focused view that leaves the order and stays focusable, as one clipped away does,
  /// keeps focus: Tab and Shift-Tab move on from where it stands in document order.
  package var focusOrder: [NodeIdentity] {
    layoutIfNeeded()
    return focusRouter.tabOrder.map(\.identity)
  }

  /// The focus changes made since the current step began, oldest first.
  ///
  /// A host's step calls ``beginStep()`` before it delivers its event, so the list holds
  /// the changes the step's event made and those its update and layout made, including
  /// focus moving on because the update removed, hid, disabled, or made inert the focused
  /// view; a focused view clipped out of sight keeps focus. The graph lays out first when
  /// layout is pending. Reading does not consume the list, so every reader of a step sees
  /// the same changes.
  package var focusChangesThisStep: [FocusChange] {
    layoutIfNeeded()
    return focusRouter.stepChanges
  }

  /// Where in ``layers`` the topmost layer that takes focus and keys is.
  private var exclusiveLayerIndex: Int? {
    layers.lastIndex(where: \.isExclusive)
  }

  /// Where in ``layers`` the layer that has the keys is: the shared layer that has focus,
  /// else the topmost layer that takes the keys; `nil` while the page has them.
  private var keyLayerIndex: Int? {
    guard !layers.isEmpty else {
      return nil
    }
    let shared = focusRouter.focusedSharedLayer.flatMap { root in
      layers.lastIndex { $0.root === root }
    }
    return shared ?? exclusiveLayerIndex
  }

  /// Where in ``layers`` the topmost shared layer is that Escape closes although focus is
  /// not in it, since no view in it takes focus: `nil` when there is none above the layer
  /// that takes the keys.
  private var unfocusableLayerIndex: Int? {
    layers.indices.dropFirst((exclusiveLayerIndex ?? -1) + 1).last { index in
      let layer = layers[index]
      return layer.policy == .shared && !layer.takesNoInput
        && (layer.opener.view as? any _LayerView)?.closes == true
        && !focusRouter.order.contains { surfaceRoot(of: $0) === layer.root }
    }
  }

  /// The surfaces keys are offered to: the one with focus, the topmost layer that takes the
  /// keys or else the page, the shared layers above that one, and the companion layers
  /// above the surface with focus.
  private var keyReach: FocusRouter.KeyReach {
    let bottom = exclusiveLayerIndex
    let bottomRoot = bottom.map { layers[$0].root } ?? rootNode
    var reach = FocusRouter.KeyReach(
      root: bottomRoot, page: bottom == nil ? nil : rootNode)
    if let bottom {
      if (owner(of: layers[bottom]).view as? any DescribedView)?
        .offersLayerItsProgramKeys == true
      {
        reach.attached = programKeyHolders(of: layers[bottom])
      }
      // A key put outside `disabled(true)` is not disabled with the layer inside it.
      for layer in layers.reversed() where layer.policy == .exclusive {
        reach.attachedToAny += programKeyHolders(of: layer).filter { node in
          let held = holders(
            of: node, ignoringDisabled: layer.options.answersWhileDisabled)
          return !held.isInert && !held.isCovered
        }
        // The views around the layer are the page's, disabled or not as it is.
        reach.aroundOwners += programKeys(around: owner(of: layer)).filter { node in
          let held = holders(of: node)
          return !held.isInert && !held.isCovered
        }
      }
    }
    guard layers.count > (bottom ?? -1) + 1 else {
      return reach
    }
    let holder = keyLayerIndex
    if let holder, holder != bottom {
      reach.root = layers[holder].root
      reach.closing = closing(layers[holder])
      reach.others.append(bottomRoot)
    }
    for index in ((bottom ?? -1) + 1)..<layers.count where !layers[index].takesNoInput {
      switch layers[index].policy {
      case .companion where index > holder ?? -1 && layers[index].frame != nil:
        reach.companions.insert((layers[index].root, closing(layers[index])), at: 0)
      case .shared where index != holder:
        reach.others.append(layers[index].root)
      case .companion, .exclusive, .passive, .shared:
        break
      }
    }
    return reach
  }

  /// What is wrong with the names layers open beside, in this step: each name no view had,
  /// whose layer was not drawn, and each that several views in sight had. The graph lays
  /// out first when layout is pending.
  package var layerAnchorProblems: [LayerAnchorProblem] {
    layoutIfNeeded()
    return anchorProblems
  }

  /// The open layers, in the order they are drawn, each above the ones before it. The graph
  /// lays out first when layout is pending.
  package var openLayers: [OpenLayer] {
    layoutIfNeeded()
    let holder = keyLayerIndex
    return layers.enumerated().map { index, layer in
      OpenLayer(
        root: layer.root.identity, owner: owner(of: layer).identity, policy: layer.policy,
        frame: layer.frame?.rect, holdsKeys: index == holder, isInert: layer.isInert,
        isCovered: layer.isCovered,
        returnTo: focusRouter.returnTarget(ofLayer: layer.root))
    }
  }

  /// The kinds of input the view of `node` handles, for diagnostics: `focus` when it takes
  /// focus, `key` when it declares keys and `pointer` when it asks for pointer input.
  private static func handlerKinds(of node: RuntimeNode) -> [String] {
    if node.holdsProgramKeys, let program = node.view as? any _ProgramKeyView {
      return program.programKeys.isEmpty ? [] : ["key"]
    }
    guard node.isDescribed, let described = node.view as? any DescribedView else {
      return []
    }
    var kinds: [String] = []
    if described.isFocusable {
      kinds.append("focus")
    }
    if !described.declaredKeys.isEmpty {
      kinds.append("key")
    }
    if !described.pointerInterest(in: node.environment).isEmpty {
      kinds.append("pointer")
    }
    return kinds
  }

  /// `record`, of an event no view took, as taken by the layer that keeps it from the
  /// page and the program.
  private static func keptByLayer(_ record: DispatchRecord) -> DispatchRecord {
    var record = record
    record.disposition = .handled
    record.stage = .layer
    return record
  }

  /// Gives focus to the focusable view `identity` names, and answers whether it has focus
  /// now.
  ///
  /// The graph lays out first when layout is pending. A view that is not in
  /// ``focusOrder`` does not take focus, and focus stays where it was. The change is
  /// recorded with the cause ``FocusChange/Cause/programmatic``, and the views draw it
  /// from the next ``update()``, which brings a view a scroll view had scrolled away into
  /// sight.
  @discardableResult
  package func focus(_ identity: NodeIdentity) -> Bool {
    layoutIfNeeded()
    return focusRouter.focus(identity)
  }

  /// Moves focus to the next or the previous view of ``focusOrder``, wrapping at its
  /// ends; with nothing focused, forward focuses the first visible view and backward the
  /// last, or, when none is visible, the first after what is in sight and the last before
  /// it.
  ///
  /// The graph lays out first when layout is pending. The change is recorded with the
  /// cause ``FocusChange/Cause/programmatic``.
  package func advanceFocus(_ direction: FocusDirection) {
    layoutIfNeeded()
    focusRouter.advance(direction, cause: .programmatic)
  }

  /// Starts a step: forgets the focus changes the previous step made, and the names layers
  /// no longer open beside.
  package func beginStep() {
    focusRouter.beginStep()
    if !anchorProblems.isEmpty {
      anchorProblems = layers.compactMap(\.problem)
    }
  }

  /// The keys the visible views declare, in document order, each with where routing
  /// offers it: to the focused view, to an ancestor of it, or to a view that only
  /// declares it.
  ///
  /// The graph lays out first when layout is pending. A view is visible as ``focusOrder``
  /// says, so a view scrolled out of sight lists no key unless it has focus or holds the
  /// focused view: those keep their keys while out of sight, as the keys the program
  /// declares on them do. A button a scroll view has scrolled wholly out of sight keeps
  /// its keys too, after those of every visible view, each marked not drawn. A key two
  /// views declare is listed for both; routing gives it to the first in the order
  /// ``dispatch(_:)`` documents, so an entry at
  /// ``DispatchStage/focused`` or ``DispatchStage/ancestor`` shadows a
  /// ``DispatchStage/declared`` one, and among declared ones the first in document order
  /// whose `receive` takes it wins. While a layer that takes the keys is open, the list
  /// holds the keys of the topmost one and ends with the Escape that closes it, at
  /// ``DispatchStage/layer``, unless a view captures input.
  ///
  /// While Tab leads to a stop with a name, the list also holds that Tab, at
  /// ``DispatchStage/focusMove``: no view declares it, and its node is the stop.
  package func keyDeclarations() -> [DeclaredKey] {
    layoutIfNeeded()
    return collectKeyDeclarations()
  }

  /// Whether a visible view, on the page or in any open layer, owns `key`, so that a host
  /// leaves the key alone even when routing gave it to no view: the view may be behind a
  /// dialog, or be disabled, alone or with the content that holds it. A view that `inert(_:)`
  /// holds owns nothing, nor does one in a layer opened from there. The graph lays out
  /// first when layout is pending.
  package func ownsKey(_ key: Key) -> Bool {
    guard routesInput else {
      return false
    }
    layoutIfNeeded()
    return focusRouter.isKeyOwned(key, below: rootNode)
      || layers.contains { layer in
        !isInSample(layer.opener)
          && (focusRouter.isKeyOwned(key, below: layer.root)
            // The owner may take no room on the page, as a search panel does.
            || programKeyHolders(of: layer).contains { holder in
              (holder.view as? any _ProgramKeyView)?.ownedKeys
                .contains { $0.matches(key) || $0.matches(key.standard) } == true
            })
      }
  }

  /// The views that hold the keys the program put on the owner of `layer`, innermost first.
  /// A view that arranges the owner, or holds others beside it, is of the page, and so are
  /// the keys on it.
  private func programKeyHolders(of layer: Layer) -> [RuntimeNode] {
    var holders: [RuntimeNode] = []
    var node = owner(of: layer).parent
    while let next = node, !next.isLayout, next.children.count == 1 {
      if next.holdsProgramKeys {
        holders.append(next)
      }
      node = next.parent
    }
    return holders
  }

  /// The views of the page that hold `owner` and keys the program put on them, innermost
  /// first.
  private func programKeys(around owner: RuntimeNode) -> [RuntimeNode] {
    var holders: [RuntimeNode] = []
    var node = owner.parent
    while let next = node {
      if next.holdsProgramKeys {
        holders.append(next)
      }
      node = next.parent
    }
    return owner.isWithin(rootNode) ? holders : []
  }

  /// Whether an inert view that does not own its keys holds `node`, or the opener of a
  /// layer that holds it.
  private func isInSample(_ node: RuntimeNode) -> Bool {
    var ancestor: RuntimeNode? = node
    while let next = ancestor {
      if let inert = next.view as? any _InertView, inert.isInert, !inert.ownsKeys {
        return true
      }
      ancestor = parentAcrossLayers(of: next)
    }
    return false
  }

  /// Where routing would offer `key`, in the order it offers it, without offering it.
  ///
  /// This is the order ``dispatch(_:)`` follows for a key: when a visible view captures
  /// input and the key is not Ctrl-C, only that view, at ``DispatchStage/inputCapture``;
  /// otherwise, when the graph has focusable views, Tab and Shift-Tab are answered by
  /// moving focus and no view is offered them; otherwise each view on the focus chain
  /// that has an event for the key, the focused view first, then each visible view off
  /// the chain that takes no focus and declares it, in document order, then each button a
  /// scroll view has scrolled out of sight, in document order, then each view that holds
  /// a key the program declares, at ``DispatchStage/program``. A view that is offered a
  /// key may still decline it from its `receive`, which this cannot know: the list names
  /// who is asked, never who answers. While a layer that takes the keys is open, only the
  /// topmost one is asked, as ``dispatch(_:)`` says, then the keys the program put on its
  /// owner when that offers them, and after it the page for Ctrl-C;
  /// Escape goes last to the layer's owner, at ``DispatchStage/layer``. Empty when no view
  /// is offered the key, or when the graph routes no input. The graph lays out first when
  /// layout is pending.
  package func keyOffers(for key: Key) -> [KeyOffer] {
    guard routesInput else {
      return []
    }
    layoutIfNeeded()
    var offers = focusRouter.keyOffers(for: key, in: keyReach)
    if let top = unfocusableLayerIndex ?? exclusiveLayerIndex,
      FocusRouter.closesLayer(key),
      offers.first?.stage != .inputCapture
    {
      offers.append(KeyOffer(node: owner(of: layers[top]).identity, stage: .layer))
    }
    return offers
  }

  /// Brings up to date the views a layout moved focus between, reveals the focused view,
  /// sends the view focus arrived at its ``DescribedView/focusEvent``, and the owner of a
  /// layer that has nowhere to be drawn the event that closes it, and evaluates the
  /// root again when a view takes one, and then reports the scroll ports and brings the
  /// readers of the declared keys up to date, and answers whether that left layout pending.
  ///
  /// When the change of focus, a layer that is to stay clear of the focused view, or the
  /// reveal leaves layout pending, no port is reported: the geometry the next pass lays
  /// out is the one drawn, and that pass's walk over the input targets notes each port
  /// again. The readers of the declared keys are brought up to date with the change of
  /// focus, which changes the keys, so the two share one pass.
  private func settleAfterLayout() -> Settling {
    settleFocusValues()
    if settleFocusMove() {
      _ = settleKeyReaders()
      return .deferred
    }
    // A layer placed clear of the focused view is under it again when a layer above, laid
    // out after it, moved that view.
    if layoutIsPending {
      return .deferred
    }
    if revealFocus() {
      return .deferred
    }
    // Before the owed events: what a new body puts in a layer decides whether the layer
    // has somewhere to be drawn.
    if settleOutdatedNodes() {
      return .pending
    }
    if sendOwedEvents() {
      reevaluateRoot()
      if layoutIsPending {
        return .pending
      }
    }
    let programChanged = reportScrollPorts()
    let keysChanged = settleKeyReaders()
    return programChanged || keysChanged ? .pending : .settled
  }

  /// Evaluates again the bodies the walk found out of date, and answers whether that left
  /// layout pending.
  private func settleOutdatedNodes() -> Bool {
    guard !outdatedNodes.isEmpty else {
      return false
    }
    let nodes = outdatedNodes
    outdatedNodes.removeAll(keepingCapacity: true)
    reconcileInPlace(nodes)
    return layoutIsPending
  }

  /// Evaluates again the bodies the walk found behind their instant, and answers whether
  /// that left layout pending.
  private func settleLapsedNodes() -> Bool {
    guard !lapsedNodes.isEmpty else {
      return false
    }
    reconcileInPlace(lapsedNodes)
    lapsedNodes.removeAll(keepingCapacity: true)
    return layoutIsPending
  }

  /// Brings the focused view into sight as
  /// ``ScrollSettler/revealFocus(identity:node:isLayerOwner:isHeld:part:)`` says,
  /// evaluates the root again when that moved a port through the program's binding, and
  /// answers whether that left layout pending.
  ///
  /// It runs only while no layout is pending, from the frames of the last one. A graph that
  /// routes no input reveals nothing.
  private func revealFocus() -> Bool {
    assert(
      !layoutIsPending, "The reveal step reads the frames of a finished layout.")
    let movedProgram = scrollSettler.revealFocus(
      identity: routesInput ? focusRouter.identity : nil, node: focusRouter.node,
      isLayerOwner: focusRouter.chainEnd != nil,
      isHeld: pointerRouter.holdsReveal, part: focusRouter.arrivalPart)
    if movedProgram {
      reconcileRoot()
    }
    return layoutIsPending
  }

  /// Reports the scroll ports the last walk noted, then, when the program ran anything for
  /// one, evaluates the root again with whatever the program changed, and answers whether
  /// that left layout pending.
  private func reportScrollPorts() -> Bool {
    guard scrollSettler.reportPorts() else {
      return false
    }
    reevaluateRoot()
    return layoutIsPending
  }

  /// Evaluates the root again with whatever the program changed while the graph settled,
  /// and settles what that changed when it leaves no layout pending.
  private func reevaluateRoot() {
    reconcileRoot()
    settleWithoutLayout()
  }

  /// Sends the events the last update or layout brought about, and answers whether a view
  /// took one, which ran the program. Nobody pressed anything for these events, so a view
  /// that takes one can put nothing on the clipboard.
  private func sendOwedEvents() -> Bool {
    let mayCopy = eventMayCopy
    eventMayCopy = false
    defer { eventMayCopy = mayCopy }
    // What a view has to tell comes first: the program hears that an edit ended before
    // the view that has the focus now says anything.
    let owedTaken = sendViewsOwn()
    let arrivalTaken = sendFocusArrival()
    return sendAnchorLosses() || arrivalTaken || owedTaken
  }

  /// Sends each view that has one its ``StatefulView/owedEvent``, and answers whether one
  /// took it, which ran the program.
  private func sendViewsOwn() -> Bool {
    guard !owingNodes.isEmpty else {
      return false
    }
    let nodes = owingNodes
    owingNodes.removeAll(keepingCapacity: true)
    var taken = false
    for node in nodes {
      guard let view = node.view as? any StatefulView, let event = view.owedEvent else {
        continue
      }
      if receive(event, at: node, view: view) == .handled {
        taken = true
        focusRouter.dropArrival(at: node)
      }
    }
    return taken
  }

  /// Asks the owner of each layer that has nowhere to be drawn to close it, the topmost
  /// first and once until the layer is drawn again, and answers whether one took the
  /// event. The owner of an inert layer is asked once the layer is inert no more.
  private func sendAnchorLosses() -> Bool {
    guard !layers.isEmpty, routesInput else {
      return false
    }
    var taken = false
    for index in layers.indices.reversed()
    where layers[index].loss == .owed && !layers[index].isInert {
      layers[index].loss = .told
      taken =
        askToClose(layers[index], owner: owner(of: layers[index]), for: .anchorHidden)
        .disposition == .handled || taken
    }
    return taken
  }

  /// Sends the view focus arrived at its ``DescribedView/focusEvent``, once it has focus
  /// and draws it, and answers whether the view took the event, which ran the program.
  private func sendFocusArrival() -> Bool {
    guard let arrival = focusRouter.takeArrival() else {
      return false
    }
    return receive(arrival.event, at: arrival.node, view: arrival.view) == .handled
  }

  /// Gives each reader of the declared keys the keys declared now, when what it reads of
  /// them changed, and answers whether that left layout pending.
  ///
  /// The keys depend on what the last layout placed and on where focus is, so a reader's
  /// content, built while the tree updated, can be one step behind them. The graph
  /// reconciles each reader whose reading differs from the one its content was built from,
  /// in place: its content is evaluated again and nothing above it, so no other view's
  /// body runs, and layout is invalidated only when that content changed.
  private func settleKeyReaders() -> Bool {
    guard !keyReaders.isEmpty else {
      return false
    }
    let keys = collectKeyDeclarations()
    let windowChanged = keys != declaredKeySnapshot
    declaredKeySnapshot = keys
    for reader in keyReaders {
      guard keyReaders.contains(where: { $0 === reader }),
        let view = reader.view as? any _DeclaredKeysReading,
        windowChanged || view._readsContentKeys
      else {
        continue
      }
      if let last = reader.keyReading,
        _isEqual(view._reading(of: declaredKeys(for: view, at: reader)), last)
      {
        continue
      }
      reader.needsFocusUpdate = true
      reconcileInPlace(reader)
    }
    return layoutIsPending
  }

  /// The keys `reader`, the view of `node`, reads.
  private func declaredKeys(
    for reader: any _DeclaredKeysReading, at node: RuntimeNode
  ) -> [DeclaredKey] {
    guard reader._readsContentKeys else {
      return declaredKeySnapshot
    }
    return focusRouter.keyDeclarations(below: node)
  }

  /// The keys ``keyDeclarations()`` lists, read from the last layout; none in a graph that
  /// routes no input.
  private func collectKeyDeclarations() -> [DeclaredKey] {
    guard routesInput else {
      return []
    }
    var keys = focusRouter.keyDeclarations(in: keyReach)
    // The layer answers Escape itself, after every view in it, unless a view captures input.
    if let top = unfocusableLayerIndex ?? exclusiveLayerIndex, !focusRouter.isCapturing {
      keys.append(closeKey(of: layers[top]))
    }
    return keys
  }

  /// Escape as `layer` declares it: its owner is asked to close it.
  private func closeKey(of layer: Layer) -> DeclaredKey {
    guard let opener = layer.opener.view as? any _LayerView else {
      preconditionFailure("A layer has a layer view.")
    }
    let declaration = KeyDeclaration(
      KeyPattern(.escape), label: layer.opener.environment.wording.legend.close,
      event: opener.closeEvent(.escape), priority: 530, isListed: opener.closes)
    return DeclaredKey(
      node: owner(of: layer).identity, declaration: declaration, stage: .layer,
      requiresFocus: false)
  }

  /// Routes `event`, sending a key's release where its first press went. The release of a
  /// key whose press the graph took is `.handled`, so the program never hears half a key;
  /// that of a key the program was given is offered to no view; and one that follows no
  /// known press is routed like any other key. The repeats of a letter that moved focus
  /// are not typed into the view focus went to, and those of a press that acts once reach
  /// nothing. Nor does a press that comes too soon for the view it is for
  /// (``KeyDeclaration/waitsForPause``).
  private func routeFollowingPress(
    _ event: InputEvent, at time: Duration?
  ) -> DispatchRecord {
    guard case .key(let key) = event else {
      return route(event, at: time)
    }
    guard key.kind == .release else {
      let isHurried = heldKeys.followsWithoutPause(key, at: time)
      if heldKeys.seeRepeatOfOnce(key, at: time) || isHurried && waitsForPause(key) {
        return DispatchRecord(event: event, disposition: .handled, stage: .held)
      }
      if heldKeys.repeatsFocusMove(key), focusRouter.takesText(key) {
        return DispatchRecord(event: event, disposition: .handled, stage: .focusMove)
      }
      let record = route(event, at: time)
      if key.kind == .press {
        let owner: HeldKeys.Owner = record.disposition == .handled ? .graph : .program
        heldKeys.press(key, owner: owner, at: time)
      }
      if record.stage == .focusMove {
        heldKeys.noteFocusMove(by: key)
      }
      if record.disposition == .handled {
        heldKeys.note(focusRouter.taker(of: record), of: key)
      }
      return record
    }
    let owner = heldKeys.release(key)
    if owner == .program {
      return DispatchRecord(event: event, disposition: .ignored)
    }
    var record = route(event, at: time)
    if owner == .graph, record.disposition == .ignored {
      record.disposition = .handled
      record.stage = .release
    }
    return record
  }

  /// Whether the view `key` would be offered to first takes it only after a pause.
  private func waitsForPause(_ key: Key) -> Bool {
    guard routesInput else {
      return false
    }
    layoutIfNeeded()
    return focusRouter.waitsForPause(key, in: keyReach)
  }

  /// Offers `event` to the views, after laying out, and records what became of it; only a
  /// key, a paste, or a mouse event is offered: a key or a paste as
  /// ``FocusRouter/route(_:key:in:receive:handDown:)`` says, and a mouse event as
  /// ``PointerRouter/route(_:_:at:on:receive:handDown:)`` does. While a layer that takes the keys
  /// is open, what no view takes of them goes no further, but for Ctrl-C, and Escape
  /// closes the layer.
  ///
  /// A held press changes nothing of where a key or a paste goes, but a paste, or a key
  /// that is not being let go, ends its hold on the reveal of the focused view, as
  /// ``ScrollSettler/revealFocus(identity:node:isLayerOwner:isHeld:part:)`` says.
  private func route(_ event: InputEvent, at time: Duration?) -> DispatchRecord {
    guard routesInput else {
      return DispatchRecord(event: event, disposition: .ignored)
    }
    let key: Key?
    switch event {
    case .key(let pressed):
      key = pressed
    case .paste:
      key = nil
    case .mouse(let mouse):
      layoutIfNeeded()
      return route(event, mouse, at: time)
    case .focusLost:
      // The keys let go from here on are not reported.
      heldKeys.forgetAll()
      pointerRouter.pointerLeft()
      return DispatchRecord(event: event, disposition: .ignored)
    default:
      return DispatchRecord(event: event, disposition: .ignored)
    }
    layoutIfNeeded()
    if key?.kind != .release {
      pointerRouter.endRevealHold()
    }
    var reach = keyReach
    reach.taker = key.flatMap(heldKeys.taker(ofRepeated:))
    let record = focusRouter.route(
      event, key: key, in: reach, receive: receive(_:at:view:),
      handDown: handDown(_:from:path:willAsk:))
    if record.disposition == .ignored, let key, FocusRouter.closesLayer(key),
      let index = unfocusableLayerIndex
    {
      return sendClose(of: layers[index], for: .escape, after: record)
    }
    guard record.disposition == .ignored, let top = exclusiveLayerIndex else {
      return record
    }
    guard let key else {
      return Self.keptByLayer(record)
    }
    if FocusRouter.isReservedFromCapture(key) {
      return record
    }
    return FocusRouter.closesLayer(key)
      ? sendClose(of: layers[top], for: .escape, after: record) : Self.keptByLayer(record)
  }

  /// Offers `mouse`, the mouse event of `event`, to the views of the surface under the
  /// pointer, and closes the layers a press closes.
  ///
  /// With no press held, or for another press of the held button, whose release was lost,
  /// a press closes the companion layers drawn above the surface it is on, and goes on. One
  /// outside the topmost layer that takes the keys is offered to that layer's owner alone,
  /// when it is on it, and asks the owner to close the layer when the owner does not take
  /// it. One on a passive layer that no view in it takes asks the layer's owner to close
  /// it. A turn of the wheel outside the layer that takes the keys reaches nothing. What
  /// follows a held press goes to the view that took it wherever the pointer is, and closes
  /// nothing. The program is not handed a press or a turn of the wheel while a layer takes
  /// the keys or that is on a layer, nor what follows such a press, whether or not a view
  /// took it and though the layer has closed since.
  private func route(
    _ event: InputEvent, _ mouse: MouseEvent, at time: Duration?
  ) -> DispatchRecord {
    let isWheel = if case .scroll = mouse.kind { true } else { false }
    let reach = pointerReach(at: mouse.position, isWheel: isWheel)
    if isWheel {
      pointerRouter.followWheel(mouse) { pointerReach(at: $0).surface }
    }
    let isKept = pointerRouter.followsKeptPress(mouse.kind)
    let keeps = exclusiveLayerIndex != nil || reach.holder != nil
    var isFree = false
    // The rest of a multiple click does not answer the question it opened.
    var isHasty = false
    switch mouse.kind {
    case .press(let button):
      if keeps {
        pointerRouter.keepPress(of: button)
      }
      isFree = pointerRouter.heldButton.map { $0 == button } ?? true
      if isFree {
        closeCompanions(above: reach.outside ?? reach.drawn ?? -1)
      }
      if let outside = reach.outside {
        isHasty =
          layers[outside].options.asksQuestion
          && pointerRouter.isSoonAfterPress(of: button, at: time)
      }
      if isFree, !isHasty, let outside = reach.outside, case .covered = reach.surface {
        pointerRouter.dropPress()
        pointerRouter.follow(mouse)
        return sendClose(
          of: layers[outside], for: .outsidePress,
          after: DispatchRecord(event: event, disposition: .ignored))
      }
    case .scroll:
      if reach.outside != nil {
        return Self.keptByLayer(DispatchRecord(event: event, disposition: .ignored))
      }
    case .drag, .move, .release:
      break
    }
    let record = pointerRouter.route(
      event, mouse, at: time, on: reach.surface, newestSerial: builtNodes,
      receive: receive(_:at:view:),
      handDown: handDown(_:from:path:willAsk:))
    guard record.disposition == .ignored else {
      return record
    }
    switch mouse.kind {
    case .press where isFree:
      if let outside = reach.outside, !isHasty {
        pointerRouter.dropPress()
        return sendClose(of: layers[outside], for: .outsidePress, after: record)
      }
      if let holder = reach.holder, layers[holder].isPassive {
        pointerRouter.dropPress()
        return sendClose(of: layers[holder], for: .press, after: record)
      }
      return keeps ? Self.keptByLayer(record) : record
    case .press, .scroll:
      return keeps ? Self.keptByLayer(record) : record
    default:
      return isKept ? Self.keptByLayer(record) : record
    }
  }

  /// How Escape closes `layer`: the view that is asked to, and the key as it declares it.
  private func closing(_ layer: Layer) -> FocusRouter.KeyReach.Closing {
    (owner(of: layer), closeKey(of: layer))
  }

  /// Asks the owner of each companion layer drawn above the surface at `index` in
  /// ``layers``, the topmost first, to close it for a press beside it.
  private func closeCompanions(above index: Int) {
    for layer in layers[(index + 1)...].reversed()
    where layer.policy == .companion && !layer.isInert && layer.frame != nil {
      _ = askToClose(layer, owner: owner(of: layer), for: .outsidePress)
    }
  }

  /// Where a pointer event at `position` goes; `isWheel` says whether it is a turn of the
  /// wheel, which goes through a passive layer to what is under it.
  ///
  /// The page, or the topmost layer whose frame holds the position, is what is drawn
  /// there, and an inert layer keeps its cells from what is under it and takes no event
  /// there. Under a layer that takes the keys its views are out of reach, but for that
  /// layer's owner on its own cells, which count as inside the layer.
  private func pointerReach(
    at position: TerminalPosition, isWheel: Bool = false
  ) -> PointerReach {
    var outside: Int?
    var drawn: Int?
    for index in layers.indices.reversed() {
      let layer = layers[index]
      if layer.frame?.rect.contains(position) == true,
        !(isWheel && layer.isPassive && !layer.isInert)
      {
        drawn = index
        break
      }
      if outside == nil, layer.isExclusive {
        outside = index
      }
    }
    let root = drawn.map { layers[$0].root } ?? rootNode
    guard let outside else {
      guard let drawn else {
        return PointerReach(surface: .views(root))
      }
      if layers[drawn].isInert {
        return PointerReach(surface: .covered, drawn: drawn)
      }
      return PointerReach(
        surface: layers[drawn].isPassive ? .passive(root) : .views(root), drawn: drawn,
        holder: drawn)
    }
    let owner = owner(of: layers[outside])
    let isOnOwner =
      owner.isVisible && owner.clip.contains(position) && surfaceRoot(of: owner) === root
    return PointerReach(
      surface: isOnOwner ? .owner(owner) : .covered, drawn: drawn, outside: outside)
  }

  /// Sends the owner of `layer` the event that asks it to close the layer, and answers
  /// `record` as taken by the layer, whatever the owner answers.
  private func sendClose(
    of layer: Layer, for reason: LayerCloseReason, after record: DispatchRecord
  ) -> DispatchRecord {
    let owner = owner(of: layer)
    let event = askToClose(layer, owner: owner, for: reason).event
    var record = Self.keptByLayer(record)
    record.handler = owner.identity
    record.describedEvent = event
    if record.path.last != owner.identity {
      record.path.append(owner.identity)
    }
    return record
  }

  /// Asks the owner of the layer holding `node` to close it, as Escape does. A node of the
  /// page is in no layer, and nothing is asked.
  private func closeLayer(holding node: RuntimeNode) {
    var root = node
    while let parent = root.parent {
      root = parent
    }
    guard let layer = layers.first(where: { $0.root === root }) else {
      return
    }
    _ = askToClose(layer, owner: owner(of: layer), for: .escape)
  }

  /// Hands `owner`, which owns `layer`, the event that asks it to close the layer. An owner
  /// that declines and ``DescribedView/handsDownDeclinedEvents`` has it handed down as an
  /// event of its layer would be.
  private func askToClose(
    _ layer: Layer, owner: RuntimeNode, for reason: LayerCloseReason
  ) -> (event: DescribedEvent, disposition: EventDisposition) {
    guard let opener = layer.opener.view as? any _LayerView,
      let view = owner.view as? any DescribedView
    else {
      preconditionFailure("A layer has a layer view and a described owner.")
    }
    let event = opener.closeEvent(reason)
    var disposition = receive(event, at: owner, view: view)
    if disposition == .ignored, view.handsDownDeclinedEvents {
      var asked: [NodeIdentity] = []
      if handDown(event, from: owner, path: &asked, willAsk: {}) != nil {
        disposition = .handled
      }
    }
    return (event, disposition)
  }

  /// Collects, in one walk over the current frames, the focus order, the view that captures
  /// input, the pointer input the visible views ask for, the views that ask for presses or
  /// the wheel outside them, and each node's hit target and hit bounds, and hands the
  /// routing its share, which moves focus on when the focused view has left the order and
  /// finds again what the pointer rests on. The same walk tells each ``SizeAwareView``
  /// where it was laid out, before anything is read of it, and notes each scroll view whose
  /// port the graph is to report after it. Each ``SightClaimingView`` is told after it.
  private func refreshInputTargets() {
    var targets = InputTargets()
    tickingNodes.removeAll(keepingCapacity: true)
    lapsedNodes.removeAll(keepingCapacity: true)
    scrollSettler.beginCollection()
    for index in layers.indices {
      (layers[index].isInert, layers[index].isCovered) = holders(
        of: layers[index].opener,
        ignoringDisabled: layers[index].options.answersWhileDisabled)
    }
    let top = exclusiveLayerIndex
    collectInputTargets(rootNode, into: &targets, reach: top == nil ? .full : .covered)
    for (index, layer) in layers.enumerated() {
      let isUnder = top.map { index < $0 } ?? false
      let reach: InputReach
      if layer.takesNoInput {
        reach = .inert
      } else {
        switch layer.policy {
        case .exclusive:
          targets.focus.beginScope(
            layer.root, holder: owner(of: layer), isShared: false, after: nil)
          targets.pointer.noteLayer()
          reach = isUnder ? .covered : .full
        case .shared:
          targets.focus.beginScope(
            layer.root, holder: owner(of: layer), isShared: true,
            leavesFocus: layers[index].options.leavesFocus,
            after: followed(by: layer)
          )
          reach = isUnder ? .covered : .full
        case .companion, .passive:
          targets.pointer.noteLayer()
          reach = isUnder ? .covered : .pointer
        }
      }
      collectInputTargets(layer.root, into: &targets, reach: reach)
    }
    if !sightClaimers.isEmpty {
      settleSightClaims()
    }
    inputTargetsAreStale = false
    pointerRouter.releaseHold(unless: canHoldPress)
    pointerRouter.adopt(targets.pointer) { pointerReach(at: $0).surface }
    // A graph that routes no input moves no focus: the terminal owns it.
    let names = focusValues.isEmpty ? nil : focusValues
    if focusRouter.adopt(targets.focus, placingDefault: routesInput, names: names) {
      statistics.focusChanges += 1
    }
  }

  /// The control `layer` opens beside, whose place in the focus order the views of a shared
  /// layer follow; `nil` when it follows none.
  private func followed(by layer: Layer) -> RuntimeNode? {
    switch layer.options.placement {
    case .atCaret(let name, _), .beside(let name, _): view(named: name, for: layer)
    case .alongsideOwner, .besideOwner: owner(of: layer)
    case .screen: nil
    }
  }

  /// Brings the program's focus values and the place of focus in step, as
  /// ``FocusValueSettler`` does, and evaluates the root again with what that changed, until
  /// they agree or layout is pending, which places the views they are read from.
  private func settleFocusValues() {
    guard routesInput, !focusValues.isEmpty else {
      return
    }
    var isSettled = false
    while !isSettled, !layoutIsPending {
      if inputTargetsAreStale {
        refreshInputTargets()
      }
      let outcome = focusValues.settle(focusRouter, isCovered: isUnderExclusiveLayer(_:))
      if outcome.reveals {
        scrollSettler.revealAgain()
      }
      let didWrite = outcome.didWrite || focusValues.owesEvaluation
      if didWrite {
        reconcileRoot()
      }
      isSettled = !outcome.didMove && !didWrite
    }
  }

  /// Whether a layer that takes the keys is open over `node`.
  private func isUnderExclusiveLayer(_ node: RuntimeNode) -> Bool {
    guard let top = exclusiveLayerIndex else {
      return false
    }
    let root = surfaceRoot(of: node)
    return !layers[top...].contains { $0.root === root }
  }

  /// Brings up to date, in place, the views the last walk over the input targets, or the
  /// program after it, moved focus between that are still in the tree, so each draws whether
  /// it has focus in the frame that walk is for, and answers whether that left layout
  /// pending.
  ///
  /// Only those views' bodies are evaluated again, an ancestor before a view it holds.
  private func settleFocusMove() -> Bool {
    let turned = focusWithinViews.filter {
      focusRouter.isFocusWithin($0) != $0.holdsFocusWithin
    }
    guard focusRouter.hasSettlingNodes || !turned.isEmpty else {
      return false
    }
    for node in turned {
      node.needsFocusUpdate = true
    }
    reconcileInPlace(focusRouter.takeSettlingNodes() + turned)
    return layoutIsPending
  }

  /// Brings up to date, in place, the views the pointer came to or left that are still in
  /// the tree, so each draws the part under it, which leaves layout pending when a view
  /// drew anything otherwise.
  private func settleHover() {
    if pointerRouter.hasSettlingNodes {
      reconcileInPlace(pointerRouter.takeSettlingNodes())
    }
  }

  /// Reconciles `node` with the view it was built from, in the environment it holds: its
  /// body is evaluated again, and nothing above it.
  private func reconcileInPlace(_ node: RuntimeNode) {
    // Its `value`, not its `view`: the view of an `Optional`'s node is of another type,
    // and reconciling with it would replace the node.
    _ = reconcile(
      node: node, view: node.value, environment: node.environment,
      environmentOverrides: node.environmentOverrides)
  }

  /// Evaluates the bodies of those of `nodes` still marked, and nothing above them, an
  /// ancestor before a view it holds.
  private func reconcileInPlace(_ nodes: [RuntimeNode]) {
    let nodes = nodes.map { (depth(of: $0), $0) }.sorted { $0.0 < $1.0 }
    for (_, node) in nodes where node.needsFocusUpdate {
      reconcileInPlace(node)
    }
  }

  /// The environment `view`'s `node` gives what it holds: for a focusable view,
  /// `environment` saying whether the view draws its focus, and for a view that takes the
  /// pointer, which part of it the pointer rests on.
  ///
  /// It is asked for once with each evaluation of what the node holds, so the instant that
  /// puts the evaluation out of date is recorded on `node` here.
  private func childEnvironment(
    of view: any View, at node: RuntimeNode, _ environment: EnvironmentValues
  ) -> EnvironmentValues {
    var environment = environment
    if node.scrollEdgeHosting != nil, !environment.hasScrollEdgeHost,
      (view as? any _EdgeHost)?.hasEdge == true
    {
      environment.hasScrollEdgeHost = true
    } else if node.barsScrollEdge, environment.hasScrollEdgeHost {
      environment.hasScrollEdgeHost = false
    }
    if node.keepsRows, environment.stacksRows {
      environment.stacksRows = false
    }
    if node.readsFocusWithin {
      node.holdsFocusWithin = focusRouter.isFocusWithin(node)
      environment.isFocusWithin = node.holdsFocusWithin
    }
    if node.readsDeclaredKeys, let reader = view as? any _DeclaredKeysReading {
      let keys = declaredKeys(for: reader, at: node)
      node.keyReading = reader._reading(of: keys)
      var inner = environment
      inner.declaredKeys = keys
      if node.isDescribed, let described = view as? any DescribedView {
        noteTick(of: described, at: node)
      }
      return inner
    }
    guard let described = node.traits.describedView?(view) else {
      return environment
    }
    noteTick(of: described, at: node)
    if described.isFocusable {
      let isFocused = focusRouter.drawsFocus(node)
      if environment.isFocused != isFocused {
        environment.isFocused = isFocused
      }
      if environment.tabStopName != nil {
        environment.tabStopName = nil
      }
    }
    let inheritedPart = environment.hoveredPart
    if pointerRouter.isHovering || inheritedPart != nil {
      let part = pointerRouter.hoveredPart(of: node)
      if part != inheritedPart,
        !described.pointerInterest.isDisjoint(with: [.hover, .presses])
      {
        environment.hoveredPart = part
      }
    }
    return environment
  }

  /// Records on `node` the instant at which what `described`, its view, is about to
  /// evaluate goes out of date.
  private func noteTick(of described: any DescribedView, at node: RuntimeNode) {
    let dueAt = described.tickRequirement(in: node.environment).next(after: clock.now)
    if dueAt != nil, node.dueAt == nil {
      // The last walk may have left the node out of the ones that tick.
      inputTargetsAreStale = true
    }
    node.dueAt = dueAt
  }
}

// MARK: - The pointer and the input targets

/// What one walk over the current frames collects for routing input.
private struct InputTargets {
  var focus = FocusRouter.Targets()
  var pointer = PointerRouter.Targets()
}

/// What the walk over the input targets collects of what a view asks for.
private enum InputReach {
  /// Only that it draws what is under the pointer: an open layer takes its input until the
  /// layer closes.
  case covered
  case full
  /// Nothing: the view or one above it is inert, or is in a layer an inert view holds.
  case inert
  /// The pointer input on it and no other: it is in a layer that takes no focus.
  case pointer
}

extension ViewGraph {
  /// The longest time between two presses of one button on one cell that makes the
  /// second continue the first as a double click.
  package static let multiClickInterval = PointerRouter.multiClickInterval

  /// The pointer input the visible views ask for, together.
  ///
  /// The graph lays out first when layout is pending. A view is visible as for
  /// ``focusOrder``, so a view scrolled out of sight, or under a layer that takes focus,
  /// asks for nothing but ``PointerInterest/hover``. The value is collected with the focus
  /// order, so reading it walks no tree. A graph that routes no input asks for none.
  package var pointerInterest: PointerInterest {
    guard routesInput else {
      return []
    }
    layoutIfNeeded()
    return pointerRouter.interest
  }

  /// The pointer reporting the graph asks the terminal for: none while no visible view
  /// asks for pointer input, every movement while one asks for motion or a view, scrolled
  /// into sight or not, draws what is under the pointer, and otherwise presses, releases,
  /// drags, and the wheel.
  ///
  /// A host reads it after each step and changes the terminal's mouse tracking when it
  /// changed. The graph lays out first when layout is pending.
  package var pointerTracking: PointerTracking {
    PointerTracking(pointerInterest)
  }

  /// The view that took the press being held, which receives what follows until the
  /// release, or `nil` when no press is held. A view that is scrolled out of sight, or
  /// that a layer opened over, keeps the hold. The hold ends without a release when the
  /// view leaves the graph, is hidden or inert, or asks for no presses, as a disabled one
  /// does, and when no visible view asks for pointer input.
  package var pointerCaptureIdentity: NodeIdentity? {
    pointerRouter.captureIdentity
  }

  /// The clip of `node` grown by `outsets` and cut to its parent's, or `nil` when `outsets`
  /// add no cell to a clip that has some.
  private static func grabClip(
    of node: RuntimeNode, reaching outsets: EdgeInsets
  ) -> Rect? {
    let clip = node.clip
    guard outsets != .zero, !clip.isEmpty else {
      return nil
    }
    let grown = Rect(
      origin: TerminalPosition(
        column: clip.origin.column - outsets.leading, row: clip.origin.row - outsets.top),
      size: TerminalSize(
        columns: clip.size.columns + outsets.leading + outsets.trailing,
        rows: clip.size.rows + outsets.top + outsets.bottom))
    guard let parent = node.parent else {
      return grown
    }
    return grown.intersection(parent.clip)
  }

  /// Collects the input targets at and below `node` into `targets`, in document order,
  /// marks the node's hit target and hit bounds, and answers the hit bounds.
  ///
  /// Visibility is decided as in the walk of ``FocusRouter`` over the visible views: a
  /// hidden subtree is skipped, and a child is visited even when `node`'s own clip is
  /// empty. A node that is not hidden and reads its geometry is told it first; a hidden one
  /// keeps the last it was told. `preferring` says whether the nearest view above `node`
  /// that says whether what it holds prefers default focus says it does, `reach` what is
  /// collected of it, which leaves only the hit targets of its drawn text unless it is
  /// `full`, and `userScrolled` whether a scroll port above it was moved by the user last,
  /// which keeps default focus off it when that move brought it into the focus order.
  /// `portRoom` is the room of `node`'s parent with the clips of the scroll ports above it
  /// undone, or `nil` when no scroll port holds `node`; a view out of sight with room in it
  /// is held there by a scroll port alone.
  @discardableResult
  private func collectInputTargets(
    _ node: RuntimeNode, into targets: inout InputTargets, preferring: Bool = false,
    reach: InputReach = .full, userScrolled: Bool = false, portRoom: Rect? = nil
  ) -> Rect? {
    walkVisits += 1
    var preferring = preferring
    if node.ranksDefaultFocus, let ranking = node.view as? any _DefaultFocusPreferring {
      preferring = ranking.prefersDefaultFocus
    }
    let reach =
      node.canBeInert && (node.view as? any _InertView)?.isInert == true ? .inert : reach
    node.grabClip = nil
    guard !node.isHidden else {
      node.isHitTarget = false
      node.hitBounds = nil
      return nil
    }
    if node.isPaneStack {
      focusRouter.collectPaneStack(node, into: &targets.focus)
    }
    if node.isScreenStack {
      focusRouter.collectScreenStack(node, into: &targets.focus)
    }
    var isTarget = false
    if node.readsLaidOutSize {
      tellLaidOut(node)
    }
    if node.isSightAware {
      tellSeen(node)
    }
    if node.holdsScrollPort {
      // A graph that routes no input reports no port: the surface it draws on owns the
      // offset there.
      if routesInput {
        scrollSettler.collect(port: node)
      }
      // A port with nothing to scroll is no longer one the user moved.
      if node.isScrolledByUser,
        (node.view as? any _ScrollPortView)?.port?.overflows == false
      {
        node.isScrolledByUser = false
      }
    }
    if node.isVisible {
      let described = node.describedView
      collectTick(node, described)
      if reach == .full, let view = described {
        let interest = view.pointerInterest(in: node.environment)
        let isFocusable = view.isFocusable
        focusRouter.collect(
          node, view, isFocusable: isFocusable, preferring: preferring,
          userScrolled: userScrolled, into: &targets.focus)
        targets.pointer.collect(node, asking: interest)
        isTarget = isFocusable || !interest.isEmpty
        if !interest.isEmpty {
          node.grabClip = Self.grabClip(of: node, reaching: view.hitOutsets)
        }
      } else if reach == .pointer, let view = described {
        let interest = view.pointerInterest(in: node.environment)
          .subtracting([.outsidePresses, .outsideWheel, .watchedPresses])
        targets.pointer.collect(node, asking: interest)
        isTarget = !interest.isEmpty
        if isTarget {
          node.grabClip = Self.grabClip(of: node, reaching: view.hitOutsets)
        }
      }
      if let leafStorage = node.leafStorage, !leafStorage.isBlank {
        isTarget = true
      }
    } else if reach == .full {
      focusRouter.collectUnseen(
        node, isScrolledAway: portRoom != nil && !node.room(in: portRoom).isEmpty,
        into: &targets.focus)
      targets.pointer.collectUnseen(node)
    } else if reach == .pointer {
      targets.pointer.collectUnseen(node)
    }
    if reach == .covered {
      targets.pointer.collectUnseen(node)
    }
    // A view with a body and no cells has nothing to clip away, so it ticks wherever
    // nothing hides it. A leaf of no cells has nothing to draw at any time.
    if !node.isVisible, node.frame.isEmpty, node.leafStorage == nil {
      collectTick(node, node.describedView)
    }
    node.isHitTarget = isTarget
    var bounds =
      isTarget || ((reach == .full || reach == .pointer) && node.takesWheel)
      ? node.clip : nil
    if bounds != nil, !isTarget {
      targets.pointer.noteWheel()
    }
    let userScrolled = userScrolled || (node.holdsScrollPort && node.isScrolledByUser)
    let childRoom = node.childRoom(room: node.room(in: portRoom), portRoom: portRoom)
    let isGroup = node.isFocusGroup && reach == .full
    if isGroup {
      focusRouter.beginGroup(node, in: &targets.focus)
    }
    for child in node.children {
      if let childBounds = collectInputTargets(
        child, into: &targets, preferring: preferring, reach: reach,
        userScrolled: userScrolled, portRoom: childRoom)
      {
        bounds = bounds.map { $0.union(childBounds) } ?? childBounds
      }
    }
    if isGroup {
      focusRouter.endGroup(in: &targets.focus)
    }
    node.holdsGrabClip = node.children.contains { $0.grabClip != nil }
    if let grabClip = node.grabClip {
      bounds = bounds.map { $0.union(grabClip) } ?? grabClip
    }
    node.hitBounds = bounds
    return bounds
  }

  /// Notes the instant the view of `node`, which ticks, asks for: the leaf the node draws,
  /// or `described`.
  ///
  /// What a layer covers or `inert(_:)` holds is drawn, so it ticks too. A view whose last
  /// instant passed while it did not tick is noted to be evaluated again after the walk; a
  /// leaf needs none, as it is drawn from the time it reads.
  private func collectTick(_ node: RuntimeNode, _ described: (any DescribedView)?) {
    if let leafStorage = node.leafStorage {
      node.dueAt =
        leafStorage.tickRequirement(size: node.frame.size, in: node.environment)
        .next(after: clock.now)
    } else if let described {
      if let dueAt = node.dueAt, dueAt <= clock.now {
        node.needsFocusUpdate = true
        lapsedNodes.append(node)
        // The evaluation says when it is due next.
        tickingNodes.append(node)
        return
      }
      node.dueAt = described.tickRequirement(in: node.environment).next(after: clock.now)
    }
    if node.dueAt != nil {
      tickingNodes.append(node)
    }
  }

  /// Tells the ``SightAwareView`` of `node`, which the layout does not hide, the time, once
  /// a layer it opened has a frame. A graph that routes no input leaves the places of layers
  /// to the surface it is under.
  private func tellSeen(_ node: RuntimeNode) {
    if !routesInput
      || layers.contains(where: { $0.frame != nil && owner(of: $0) === node })
    {
      (node.view as? any SightAwareView)?.see(at: clock.now)
    }
  }

  /// Tells each ``SightClaimingView`` whether it is in sight, those out of it first, and
  /// notes each whose body that put out of date.
  private func settleSightClaims() {
    for isInSight in [false, true] {
      for node in sightClaimers where node.isHidden != isInSight {
        guard
          let told = (node.view as? any SightClaimingView)?._claiming(
            isInSight: isInSight, at: clock.now, in: node.environment)
        else {
          continue
        }
        node.view = told.view
        if told.isOutdated {
          node.needsFocusUpdate = true
          outdatedNodes.append(node)
        }
      }
    }
  }

  /// Hands the frame size and the visible part to the ``SizeAwareView`` of `node`, unless it
  /// holds them already or the graph routes no input.
  ///
  /// The node's view changes in place and nothing is invalidated: the geometry is read
  /// where the view declares keys and takes events, which the graph reads from the node's
  /// view afterwards. A node that is placed but clipped away entirely is told too, with an
  /// empty visible part.
  private func tellLaidOut(_ node: RuntimeNode) {
    guard routesInput, var sized = node.view as? any SizeAwareView else {
      return
    }
    // Noted first, so the view asked for focus and keys by this walk already knows.
    if sized.readsMarkedWords,
      let told = sized._notingMarkedWords(node.hasMarkedText)
    {
      node.view = told
      node.needsFocusUpdate = true
      outdatedNodes.append(node)
      sized = told
    }
    let geometry = LaidOutGeometry(
      frame: node.frame, clip: node.clip, environment: node.environment)
    guard let told = sized._laidOut(at: geometry) else {
      return
    }
    assert(
      told._ignoresLaidOutForFocusAndPointer(),
      "\(node.viewTypeName) reads its laid-out geometry in isFocusable or pointerInterest"
    )
    node.view = told
    if sized.laidOutSize != node.frame.size && told.bodyReadsLaidOutSize
      || sized.visibleRect != told.visibleRect && told.bodyReadsLaidOutSight
    {
      node.needsFocusUpdate = true
      outdatedNodes.append(node)
    }
  }

  /// The node under `position` and every node that holds it, innermost first; empty when
  /// the position is on no node.
  ///
  /// The node under a position is the deepest hit target there: a node that draws cells,
  /// takes focus, or asks for pointer input, where its clip, the part of its frame its
  /// ancestors leave on screen, covers the position. A layout container or a blank leaf
  /// such as a spacer is never the node under a position, so a press passes through it to
  /// what is drawn beneath. A hidden node is never hit, an inert view and the views in it
  /// are left out of the path, so a press on them is offered to the views that hold the
  /// inert one, and where siblings overlap the later one, drawn over the earlier, is hit.
  /// A position in a part a scroll view or a
  /// frame clips away hits what is drawn there instead. The graph lays out first when
  /// layout is pending.
  package func hitPath(at position: TerminalPosition) -> [NodeIdentity] {
    layoutIfNeeded()
    return pointerRouter.hitPath(at: position, on: pointerReach(at: position).surface)
  }

  /// The described event a primary click at `position`, a press and its release there, would
  /// send to the view `identity` names, without sending it; `nil` when no press there
  /// reaches that view, the view does not ask for presses, or it has no event for one there.
  ///
  /// It is the event of the release when the view has one, as a button does, which acts on
  /// the release, and otherwise the event of the press.
  ///
  /// A press there reaches the view when the view is the node under `position` or holds
  /// it, or is the view ``nearPress(at:)`` answers, and neither it nor a view that holds it
  /// is inert: an inert view, and every view in one, takes no press. Which view routing
  /// hands the press to first, and whether that view's `receive` takes it, this cannot
  /// know: it answers what the view would make of the press. The graph lays out first when
  /// layout is pending.
  package func pressEvent(
    at position: TerminalPosition, to identity: NodeIdentity
  ) -> DescribedEvent? {
    layoutIfNeeded()
    return pointerRouter.pressEvent(
      at: position, to: identity, on: pointerReach(at: position).surface)
  }

  /// The view a primary press at `position` goes to from the blank row beside it when no
  /// other view takes the press; `nil` when there is none, or it is disabled. The graph lays
  /// out first when layout is pending.
  package func nearPress(at position: TerminalPosition) -> NodeIdentity? {
    layoutIfNeeded()
    return pointerRouter.nearPress(at: position, on: pointerReach(at: position).surface)
  }
}

/// What settling after a layout pass left to do.
private enum Settling {
  /// Another pass, before any port was reported: for a change of focus or a reveal.
  case deferred
  /// Another pass, for what the program or a reader of the keys changed.
  case pending
  /// Nothing: the pass stands.
  case settled
}

extension ScrollPort {
  /// What tools read of the port: its offset, content, and viewport in rows, the same in
  /// columns when it scrolls columns, and whether the user moved it last.
  fileprivate func stateDescription(scrolledByUser: Bool) -> [String: DescriptionValue] {
    var state: [String: DescriptionValue] = [
      "scroll": .integer(offset.row),
      "content": .integer(contentSize.rows),
      "viewport": .integer(viewportSize.rows),
      "wheeled": .bool(scrolledByUser),
    ]
    if scrollsColumns {
      state["scrollColumns"] = .integer(offset.column)
      state["contentColumns"] = .integer(contentSize.columns)
      state["viewportColumns"] = .integer(viewportSize.columns)
    }
    return state
  }
}

extension Rect {
  /// The smallest rectangle containing both rectangles, including zero-size ones.
  fileprivate func union(_ other: Self) -> Self {
    let column = min(origin.column, other.origin.column)
    let row = min(origin.row, other.origin.row)
    return Rect(
      column: column,
      row: row,
      columns: max(maxColumn, other.maxColumn) - column,
      rows: max(maxRow, other.maxRow) - row
    )
  }
}

extension Rect {
  /// Whether a column holds cells of both.
  fileprivate func sharesColumns(with other: Rect) -> Bool {
    origin.column < other.maxColumn && other.origin.column < maxColumn
  }
}
