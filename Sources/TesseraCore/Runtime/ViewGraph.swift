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

/// A wrapper a layout looks through, with the view it acts as for one subview.
private struct _SubviewWrapper {
  let node: RuntimeNode
  let view: any View
}

/// An explicit, synchronous runtime tree reconciled from declarative view values.
public final class ViewGraph {
  /// How many counted layout passes one ``layoutIfNeeded()`` takes at most while the
  /// readers of the declared keys, and the programs told their scroll views' ports,
  /// settle; a pass laid out again for a change of focus or for a reveal is not counted.
  private static let maximumSettlingPasses = 3

  // MARK: Graph

  // swiftformat:sort:begin
  private var baseEnvironment: EnvironmentValues
  /// The printed name of each key path an environment override has named, kept because
  /// printing a key path symbolicates its accessors.
  private var environmentOverrideNames: [AnyKeyPath: String] = [:]
  /// Whether an update changed whether a view is focusable, or the pointer input it asks
  /// for, since the focus order, the pointer interest, and the hit targets were collected.
  private var inputTargetsAreStale = false
  /// The nodes the walks for routing input have entered since the graph was made: the hit
  /// test, the collection of the focus order and the pointer targets, and the walks over
  /// the visible described views. A test reads it to keep the cost of a pointer event, and
  /// of reading the pointer tracking, bounded by the depth of the tree, not its size.
  package private(set) var inputWalkVisits = 0
  /// What the latest ``dispatch(_:)`` did with its event, or `nil` before the first.
  package private(set) var lastDispatch: DispatchRecord?
  private let makeRoot: () -> any View
  private let now: () -> ContinuousClock.Instant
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
  private var size: TerminalSize
  /// The nodes whose ``StatefulView`` state an event changed since the graph last brought
  /// them up to date, oldest first.
  private var stateChangedNodes: [RuntimeNode] = []
  /// Work recorded by the most recently completed graph passes.
  public private(set) var statistics = GraphStatistics()
  /// Whether a resize has changed the size since the last render pass drew it, so the update
  /// that starts the next pass still names the viewport as a cause.
  private var viewportChangedSinceRender = false
  // swiftformat:sort:end

  // MARK: Focus

  // swiftformat:sort:begin
  /// The focusable nodes in document order, as of the last layout pass, the first of each
  /// identity only.
  private var focusableNodes: [RuntimeNode] = []
  /// The identity focus arrived at since the graph last settled, whose focused node is sent
  /// its ``DescribedView/focusEvent`` once it draws its focus, whatever view the identity
  /// holds by then; `nil` when focus arrived nowhere or came with a press.
  private var focusArrival: NodeIdentity?
  /// Focus changes made outside a pass, which the next update counts in its statistics.
  private var focusChangesSinceUpdate = 0
  /// The identity of the view that holds focus, or `nil` when none does.
  private var focusIdentity: NodeIdentity?
  /// The node that holds focus, or `nil` when none does or the update just destroyed it,
  /// until the next layout finds the node that now has the focused identity.
  private var focusNode: RuntimeNode?
  /// The identities in ``focusableNodes`` when the user first moved a scroll port since
  /// the last walk over the input targets, which tells from them what the move brought
  /// into sight.
  private var focusOrderBeforeUserScroll: Set<NodeIdentity> = []
  /// The nodes a walk over the input targets moved focus between, which are brought up to
  /// date in place so they draw their focus in the frame that walk is for.
  private var focusSettlingNodes: [RuntimeNode] = []
  /// Where in ``focusableNodes`` the focused view would stand while it is out of sight,
  /// so Tab and Shift-Tab move on from it to its neighbours: the number of focusable nodes
  /// before it. `nil` when the focused view is in the order or none is focused.
  private var focusSlot: Int?
  /// The focusable views the user's moving a scroll port brought into the focus order,
  /// for as long as they stay in it. While nothing has focus, default focus passes over
  /// them while a port the user moved last holds them.
  private var scrolledIntoOrder: Set<NodeIdentity> = []
  /// The focus changes made since ``beginStep()``, oldest first.
  private var stepFocusChanges: [FocusChange] = []
  /// Whether the user moved a scroll port since the last walk over the input targets.
  private var userScrolledSinceWalk = false
  // swiftformat:sort:end

  // MARK: Keys

  // swiftformat:sort:begin
  /// The declared keys the readers of them last read.
  private var declaredKeySnapshot: [DeclaredKey] = []
  /// The last visible view, in document order, that captures input, as of the last walk
  /// over the input targets; `nil` when none does.
  private var inputCapturer: RuntimeNode?
  /// The nodes that hold a ``DeclaredKeysReader``, oldest first. Without one, settling
  /// costs nothing.
  private var keyReaders: [RuntimeNode] = []
  // swiftformat:sort:end

  // MARK: Layout

  // swiftformat:sort:begin
  /// The number of the layout pass under way, or of the last one, which a node records with
  /// each measurement it takes or reads.
  private var layoutPass = 0
  /// The riders this layout answered otherwise for ``_ScrollEdgeTakenKey`` than the last
  /// time they asked, which are laid out again, as what measured them went by that answer.
  private var movedScrollEdgeRiders: [RuntimeNode] = []
  private var subviewSpreads: [ObjectIdentifier: _SubviewSpread] = [:]
  /// How many nodes the latest layout pass counted the subviews of, each at most once.
  package private(set) var subviewSpreadVisits = 0
  // swiftformat:sort:end

  // MARK: Pointer

  // swiftformat:sort:begin
  /// The last press, which the next one continues as a double or triple click.
  private var lastPress: PressRecord?
  /// The visible views that ask for presses or the wheel outside them, in document order,
  /// as of the last collection.
  private var outsideNodes: [RuntimeNode] = []
  /// The press being held and the view that took it, or `nil` when no press is held.
  private var pointerCapture: PointerCapture?
  /// The pointer input the visible views ask for together, as of the last collection.
  private var visiblePointerInterest: PointerInterest = []
  // swiftformat:sort:end

  // MARK: Scrolling

  // swiftformat:sort:begin
  /// Whether the focused view took the last event other than a turn of the wheel, until
  /// a reveal step finds its rectangle moved: a rectangle the view moved itself comes into
  /// sight through every scroll port, one the program moved only through the ports that
  /// neither the user nor the program moved last.
  private var focusTookInput = false
  /// What the reveal step found of the focused view after the last layout, which the next
  /// compares with what it finds to tell why it brings a rectangle into sight.
  private var lastReveal: RevealRecord?
  /// The observer nodes the last walk over the input targets gave a scroll view, so a
  /// later scroll view of the same observer is not its nearest.
  private var observedScrollPortObservers: Set<ObjectIdentifier> = []
  /// Whether a layout left the reveal step undone because a press was held, as
  /// ``revealFocus()`` says, so the end of the hold runs it.
  private var revealIsOwed = false
  /// The nodes of each ``_ScrollPortObserver`` whose scroll view the last walk over the
  /// input targets found at a port other than the one last given it, with that port, in
  /// document order.
  private var unreportedScrollPorts: [(observer: RuntimeNode, port: ScrollPort)] = []
  /// Whether a turn of the wheel moved something since the reveal step last ran, so a
  /// chosen row the turn moved is not brought into sight.
  private var wheelTurnedSinceReveal = false
  // swiftformat:sort:end

  /// Terminal features declaratively requested by the current graph.
  public var terminalRequirements: TerminalRequirements {
    aggregateRequirements(rootNode)
  }

  /// Whether the graph has changes that require another render pass.
  public var needsRender: Bool {
    rootNode.needsRender
  }

  /// Whether the graph must be measured and placed before rendering.
  public var needsLayout: Bool {
    rootNode.needsLayout
  }

  /// An immutable local projection of the latest graph state.
  public var diagnostics: GraphDiagnostics {
    GraphDiagnostics(
      nodes: diagnosticNodes(rootNode),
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
    _ = rootNode
  }
}

extension ViewGraph {

  /// Replaces the environment the root reads; the next `update()` invalidates every node
  /// whose environment changed with it.
  package func setEnvironment(_ environment: EnvironmentValues) {
    baseEnvironment = environment
  }

  /// Re-evaluates the root and reconciles it with the persistent runtime tree.
  ///
  /// When focus has arrived at a view, settling can send that view the event it sends as
  /// focus arrives, which runs the program, and evaluate the root again.
  public func update() {
    statistics = GraphStatistics()
    statistics.focusChanges = focusChangesSinceUpdate
    focusChangesSinceUpdate = 0
    statistics.unreportedScrollGeometries = unreportedScrollPorts.count
    statistics.record(.updateRequested)
    if viewportChangedSinceRender {
      statistics.record(.layoutViewportChanged)
      statistics.record(.renderViewportChanged)
    }
    let start = now()
    rootNode = reconcile(
      node: rootNode,
      view: makeRoot(),
      environment: baseEnvironment,
      environmentOverrides: []
    )
    reconcileChangedViewStates()
    settleWithoutLayout()
    statistics.updateDuration = start.duration(to: now())
  }

  /// Settles the input targets and the readers of the declared keys after the tree
  /// changed, when no layout is pending to settle them.
  private func settleWithoutLayout() {
    // A layout to come collects the order again; without one, only a view that became
    // focusable or stopped being so, or changed the pointer input it asks for, changes it.
    if inputTargetsAreStale, !rootNode.needsLayout {
      refreshInputTargets()
      _ = settleFocusMove()
    }
    // Only a reveal a held press put off runs here, from the frames of the last layout: a
    // change of focus changes the environment of the views it moves between and a moved
    // chosen row changes its view, so either lays out again, and the layout reveals.
    if revealIsOwed, !rootNode.needsLayout {
      _ = revealFocus()
    }
    if !rootNode.needsLayout {
      // Evaluating the root again settles everything below this.
      if sendFocusArrival() {
        reevaluateRoot()
        return
      }
      _ = settleKeyReaders()
    }
  }

  /// Brings up to date, in place, each node whose state an event changed and no update
  /// has reconciled since: its body is evaluated again with the new state and nothing
  /// above it, so no other view's body runs.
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
      _ = reconcile(
        node: node, view: node.view, environment: node.environment,
        environmentOverrides: node.environmentOverrides)
    }
  }

  /// How many ancestors `node` has.
  private func depth(of node: RuntimeNode) -> Int {
    var depth = 0
    var ancestor = node.parent
    while let next = ancestor {
      depth += 1
      ancestor = next.parent
    }
    return depth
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
  /// hold. It takes up to three passes in all, not counting one laid out again for a
  /// change of focus and one for a reveal, and reports nothing after the last: a port the
  /// last pass laid out is reported when something next lays the view out, and until then
  /// ``GraphStatistics/unreportedScrollGeometries`` counts it. When focus has arrived at
  /// a view, settling can send that view the event it sends as focus arrives, which runs
  /// the program, and evaluate the root again.
  public func layoutIfNeeded() {
    if !stateChangedNodes.isEmpty {
      reconcileChangedViewStates()
      settleWithoutLayout()
    }
    guard rootNode.needsLayout else {
      return
    }

    statistics.beginLayoutPass()
    let start = now()
    var settlingPasses = 0
    var deferredPassesLeft = 2
    while true {
      layoutPass += 1
      subviewSpreads.removeAll(keepingCapacity: true)
      subviewSpreadVisits = 0
      let proposal = ProposedSize(width: size.columns, height: size.rows)
      _ = measure(rootNode, proposal: proposal)
      let rootFrame = Rect(column: 0, row: 0, columns: size.columns, rows: size.rows)
      place(rootNode, in: rootFrame, clip: rootFrame, requestedClip: nil)
      clearLayoutFlags(rootNode)
      let ridersMoved = !movedScrollEdgeRiders.isEmpty
      for rider in movedScrollEdgeRiders {
        rider.markNeedsLayout()
      }
      movedScrollEdgeRiders.removeAll(keepingCapacity: true)
      refreshInputTargets()
      settlingPasses += 1
      guard settlingPasses < Self.maximumSettlingPasses else {
        break
      }
      // A box sized to its content measured its riders as the last layout gave its edge;
      // when this one gave it otherwise, the pass is laid out again before anything reads it.
      if ridersMoved {
        continue
      }
      let settled = settleAfterLayout()
      // A pass laid out again before any port was reported, for a change of focus or a
      // reveal, is not counted, so the passes the program's readers have are left whole;
      // each happens once in a layout, so two such passes at most are left out.
      if settled == .deferred, deferredPassesLeft > 0 {
        deferredPassesLeft -= 1
        settlingPasses -= 1
      } else if settled == .settled {
        break
      }
    }
    statistics.unreportedScrollGeometries = unreportedScrollPorts.count
    statistics.layoutDuration = start.duration(to: now())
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
    render(rootNode, into: frame)
    clearRenderFlags(rootNode)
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
  }

  /// Routes a key, a paste, or a mouse event to the views, and answers whether one of them
  /// took it.
  ///
  /// The graph lays out first when layout is pending, so the event meets the views as they
  /// are drawn. Then, in order:
  ///
  /// 1. A visible view that captures input, such as an open menu, takes every key and paste
  ///    but Ctrl-C, which is never captured and routes on through the steps below, so the
  ///    application can quit on it. It is given the described event the input sends it, as
  ///    the focused view is, when it has one, and no other view is offered the input.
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
  ///    the focus order. The focused view is offered keys even while it is scrolled out of
  ///    sight, since it keeps focus there. After every visible view, each button a scroll
  ///    view has scrolled wholly out of sight is offered the key in document order.
  /// 5. For a key, each visible view that declares a matching key of the program's own (a
  ///    `keyBinding`) takes it in its `receive`: the views that hold the focused view
  ///    first, then the others, each group innermost first and then side by side in document
  ///    order, leaving out a view whose key is scoped to focus and does not hold it. No
  ///    kind's key gives way to a program's.
  /// 6. Otherwise the event is `.ignored`, and the host hands it to the application.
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
  /// A graph whose `routesInput` is off routes nothing and answers every event `.ignored`.
  ///
  /// The first view whose `receive` answers ``EventDisposition/handled`` ends the routing.
  /// A resize and every other event are never routed and answer `.ignored`. The graph
  /// changes no state of its own beyond focus, the held press, the last press it counts
  /// clicks by, whether the focused view took the event (which decides how the next layout
  /// reveals it), and the record of the last dispatch; a view that takes an event
  /// changes the app's state, which the next ``update()`` brings into the graph.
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
    let record = route(event, at: time)
    lastDispatch = record
    if case .mouse(let mouse) = event, case .scroll = mouse.kind {
      focusTookInput = false
    } else {
      let tookInput =
        record.disposition == .handled && record.handler != nil
        && record.handler == focusIdentity
      // A reveal a held press put off is still for the event the view took then.
      focusTookInput = tookInput || (revealIsOwed && focusTookInput)
    }
    return record.disposition
  }

  /// Returns a deterministic, value-free textual projection of the runtime tree.
  public func dump() -> String {
    var lines: [String] = []
    appendDump(rootNode, depth: 0, to: &lines)
    let requirements = terminalRequirements
    lines.append(
      "statistics created=\(statistics.nodesCreated) destroyed=\(statistics.nodesDestroyed) "
        + "updated=\(statistics.nodesUpdated) bodies=\(statistics.bodyEvaluations) "
        + "equatableSkips=\(statistics.equatableSkips) leaves=\(statistics.leafUpdates) "
        + "measurements=\(statistics.measurements) placements=\(statistics.placements) "
        + "renders=\(statistics.renderedNodes)"
    )
    lines.append("requirements requested=\(requirements) effective=unavailable")
    if !focusableNodes.isEmpty {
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

  private func buildNode<Content: View>(
    view: Content,
    identity: NodeIdentity,
    slot: _ViewSlot?,
    parent: RuntimeNode?,
    environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride]
  ) -> RuntimeNode {
    var view = view
    let node = RuntimeNode(
      identity: identity,
      slot: slot,
      parent: parent,
      view: view,
      environment: environment,
      environmentOverrides: environmentOverrides
    )
    if node.holdsViewState {
      view = startingViewState(view, identity: identity)
      node.view = view
    }
    if node.holdsScrollPort {
      view = lendingScrollPort(view, of: node)
      node.view = view
    }
    if let hosting = node.scrollEdgeHosting {
      view = lendingScrollEdge(view, reader: hosting.reader)
      node.view = view
    }
    statistics.nodesCreated += 1
    if view is any _DeclaredKeysReading {
      keyReaders.append(node)
    }

    if node.leafStorage != nil {
      return node
    }

    let environment = childEnvironment(of: view, at: node, environment)
    if let structural = view as? any _StructuralView {
      var children: [_ViewChild] = []
      structural._visitChildren(
        in: environment,
        environmentOverrides: environmentOverrides
      ) { children.append($0) }
      endNodeProps(below: view, in: environment, of: &children)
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
  private func reconcile<Content: View>(
    node: RuntimeNode,
    view: Content,
    environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride]
  ) -> RuntimeNode {
    let sameType = node.viewType == ObjectIdentifier(Content.self)
    var view = sameType && node.holdsViewState ? adoptingViewState(view, of: node) : view
    if sameType, node.holdsScrollPort {
      view = lendingScrollPort(view, of: node)
    }
    if sameType, let hosting = node.scrollEdgeHosting {
      view = lendingScrollEdge(view, reader: hosting.reader)
    }
    let sameEnvironment = node.environment._hasEqualValues(as: environment)
    let erasedContentTypeChanged = hasChangedErasedContentType(
      old: node.view,
      new: view
    )

    if sameType, sameEnvironment, !node.needsFocusUpdate, !node.needsStateUpdate,
      viewsAreEqual(node.view, view)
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
      view = reconcilingViewState(view, at: node)
    }
    let oldView = node.view
    let oldEnvironmentOverrides = node.environmentOverrides
    node.view = view
    node.environment = environment
    node.environmentOverrides = environmentOverrides
    if let old = oldView as? any DescribedView,
      old.isFocusable != (view as? any DescribedView)?.isFocusable
        || old.pointerInterest != (view as? any DescribedView)?.pointerInterest
        || old.capturesInput != (view as? any DescribedView)?.capturesInput
    {
      inputTargetsAreStale = true
    }
    statistics.nodesUpdated += 1

    if let leafStorage = node.leafStorage {
      leafStorage.update(from: view)
      statistics.leafUpdates += 1
      invalidate(node, environmentChanged: !sameEnvironment, viewChanged: true)
      return node
    }

    let innerEnvironment = childEnvironment(of: view, at: node, environment)
    guard let structural = view as? any _StructuralView else {
      statistics.bodyEvaluations += 1
      let child = _ViewChild(
        slot: .body,
        view: view.body,
        environment: innerEnvironment,
        environmentOverrides: environmentOverrides
      )
      let childrenChanged = reconcileChildren(
        of: node,
        with: [child],
        discardExisting: false
      )
      invalidate(node, environmentChanged: !sameEnvironment, viewChanged: childrenChanged)
      return node
    }

    var children: [_ViewChild] = []
    if let modifier = view as? any _EquatableEnvironmentModifier {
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
    endNodeProps(below: view, in: environment, of: &children)
    let childrenChanged = reconcileChildren(
      of: node,
      with: children,
      discardExisting: erasedContentTypeChanged
    )
    invalidate(
      node,
      environmentChanged: !sameEnvironment,
      viewChanged: childrenChanged || !hasSameOwnLayout(oldView, view)
    )
    return node
  }

  /// `view`, a ``StatefulView`` for a new node with `identity`, holding its new state
  /// reconciled with it.
  private func startingViewState<Content: View>(
    _ view: Content, identity: NodeIdentity
  ) -> Content {
    guard let stateful = view as? any StatefulView else {
      preconditionFailure("A node that holds state holds a stateful view.")
    }
    let isFocused = identity == focusIdentity && focusNode == nil
    return unerased(
      stateful._adoptingViewState(from: nil)._reconciled(isFocused: isFocused), as: view)
  }

  /// `view`, a value of the ``StatefulView`` `node` holds, holding `node`'s state as it
  /// is, so the view compares with the node's view on equal terms.
  private func adoptingViewState<Content: View>(
    _ view: Content, of node: RuntimeNode
  ) -> Content {
    guard let stateful = view as? any StatefulView else {
      preconditionFailure("A node that holds state holds a stateful view.")
    }
    let adopted = stateful._adoptingViewState(from: node.view)
    guard node.readsLaidOutSize, let sized = adopted as? any SizeAwareView else {
      return unerased(adopted, as: view)
    }
    return unerased(sized._adoptingLaidOut(from: node.view), as: view)
  }

  /// `view`, a ``_ScrollPortView`` of `node`, holding the binding onto `node`'s offset and
  /// the port of `node`'s last layout, so it scrolls and answers as the view it replaces.
  private func lendingScrollPort<Content: View>(
    _ view: Content, of node: RuntimeNode
  ) -> Content {
    guard var scroller = view as? any _ScrollPortView else {
      preconditionFailure("A node that holds a scroll port holds a scroll port view.")
    }
    scroller.nodeOffset = node.scrollOffsetBinding
    scroller.nodePort = node.scrollPortReader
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
    _ view: Content, at node: RuntimeNode
  ) -> Content {
    guard let stateful = view as? any StatefulView else {
      preconditionFailure("A node that holds state holds a stateful view.")
    }
    let isFocused =
      node.identity == focusIdentity && (focusNode == nil || focusNode === node)
    return unerased(stateful._reconciled(isFocused: isFocused), as: view)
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

  /// Hands `event` to `view`, the view of `node`, and answers whether it took it.
  ///
  /// When the view is a ``StatefulView`` whose state the event changed, the node holds
  /// the new state at once, so what is read of the view next sees it, and the node is
  /// brought up to date before the graph next updates or lays out.
  private func receive(
    _ event: DescribedEvent, at node: RuntimeNode, view: any DescribedView
  ) -> EventDisposition {
    guard node.holdsViewState, let stateful = view as? any StatefulView else {
      return view.receive(event)
    }
    var disposition = EventDisposition.ignored
    guard let changed = stateful._receiving(event, disposition: &disposition) else {
      return disposition
    }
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
    return disposition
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
  private func hasSameOwnLayout(_ old: any View, _ new: any View) -> Bool {
    if let layout = old as? any _LayoutView, !layout._hasSameLayout(as: new) {
      return false
    }
    if let provider = old as? any _LayoutValueProvider,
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
    var remaining = node.children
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

    for child in newChildren {
      if let existingIndex = remaining.firstIndex(where: { $0.slot == child.slot }) {
        let existing = remaining.remove(at: existingIndex)
        let updated = reconcile(
          node: existing,
          view: child.view,
          environment: child.environment,
          environmentOverrides: child.environmentOverrides
        )
        updated.parent = node
        reconciled.append(updated)
        // A child found past the front of the remaining ones moved ahead of the ones
        // before it.
        changed = changed || existingIndex != 0 || updated !== existing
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
    node.children = reconciled
    return changed || !remaining.isEmpty
  }

  private func destroy(_ node: RuntimeNode) {
    if node === focusNode {
      focusNode = nil
    }
    node.needsStateUpdate = false
    if node === pointerCapture?.node {
      pointerCapture = nil
    }
    if node.view is any _DeclaredKeysReading {
      keyReaders.removeAll { $0 === node }
    }
    for child in node.children {
      destroy(child)
    }
    statistics.nodesDestroyed += 1
  }

  /// What `node` measures at `proposal`: what it measured at it before, while neither it
  /// nor anything below it has been marked for layout since, and otherwise measured now.
  private func measure(_ node: RuntimeNode, proposal: ProposedSize) -> TerminalSize {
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
    } else if let layout = node.view as? any _LayoutView {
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
          : ProposedSize(width: proposal.width, height: nil)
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
    if node.view is any _LayoutView {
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

    guard let layout = node.view as? any _LayoutView else {
      let proposal =
        node.proposal
        ?? ProposedSize(width: frame.size.columns, height: frame.size.rows)
      for child in node.children {
        // A cached measurement restores only the node it was taken of, so each child is
        // measured again under this node's proposal before it is placed.
        let childSize = measure(
          child,
          proposal: forwardsCompleteProposal(from: node, to: child)
            ? proposal : ProposedSize(width: proposal.width, height: nil)
        )
        let childFrame =
          child.view is any _LayoutView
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
    var taken = false
    if let hosting = scrollEdgeHosting(above: rider) {
      taken =
        !reachesScrollEdge(rider, of: hosting)
        || (hosting.rider != nil && hosting.rider !== rider)
    }
    if rider.asksScrollEdgeTaken, rider.scrollEdgeTaken != taken {
      movedScrollEdgeRiders.append(rider)
    }
    rider.asksScrollEdgeTaken = true
    rider.scrollEdgeTaken = taken
    return taken
  }

  /// Whether the right side of `rider`'s scroll view is the right side of the content of
  /// the host `hosting` keeps, as the two were last placed; before either is, it is taken
  /// to be, as a lone scroll view's is.
  private func reachesScrollEdge(
    _ rider: RuntimeNode, of hosting: ScrollEdgeHosting
  ) -> Bool {
    var ancestor = rider.parent
    while let current = ancestor, !current.holdsScrollPort {
      ancestor = current.parent
    }
    guard let scroller = ancestor, let host = hosting.host,
      let view = host.view as? any _ScrollEdgeHost,
      scroller.frame.size.columns > 0, host.frame.size.columns > 0
    else {
      return true
    }
    return scroller.frame.origin.column + scroller.frame.size.columns
      == host.frame.origin.column + host.frame.size.columns - view.edgeInset
  }

  /// What the nearest scroll edge host above `rider` keeps of its rider, or `nil` when a
  /// barrier stands between them or no host is above.
  private func scrollEdgeHosting(above rider: RuntimeNode) -> ScrollEdgeHosting? {
    var ancestor = rider.parent
    while let current = ancestor {
      if let hosting = current.scrollEdgeHosting {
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
      if child.view is any _ViewList || appliesToEachSubview(child) {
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
    where child.view is any _ViewList || appliesToEachSubview(child) {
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
    appendLayoutSubviews(of: node, wrappers: [], collector: collector, to: &subviews)
    return _LayoutSubviewsProxy(subviews)
  }

  /// Appends the subviews below `node`, each under `wrappers`, the wrappers between the
  /// layout and `node` that apply to each subview, outermost first, each marked with
  /// whether a view list lies directly below it.
  private func appendLayoutSubviews(
    of node: RuntimeNode,
    wrappers: [_SubviewChainLink],
    collector: _LayoutPlacementCollector?,
    to subviews: inout [_LayoutSubviewProxy]
  ) {
    for child in node.children {
      if child.view is any _ViewList {
        var wrappers = wrappers
        if !wrappers.isEmpty {
          wrappers[wrappers.count - 1].isListedBelow = true
        }
        appendLayoutSubviews(
          of: child, wrappers: wrappers, collector: collector, to: &subviews)
        continue
      }
      if appliesToEachSubview(child) {
        appendLayoutSubviews(
          of: child,
          wrappers: wrappers + [_SubviewChainLink(node: child)],
          collector: collector,
          to: &subviews
        )
        continue
      }

      if wrappers.isEmpty {
        subviews.append(
          _LayoutSubviewProxy(
            measure: { [weak self, child] proposal in
              guard let self else {
                return TerminalSize(columns: 0, rows: 0)
              }
              return measure(child, proposal: proposal)
            },
            place: { [child, weak collector] origin, proposal, clip in
              collector?.placements[ObjectIdentifier(child)] = _LayoutPlacement(
                origin: origin,
                proposal: proposal,
                clip: clip
              )
            },
            value: { [weak self, child] key in
              guard let self else {
                return nil
              }
              return layoutValue(for: key, in: child)
            }
          )
        )
      } else {
        let views = _SubviewChainLink.fittedViews(of: wrappers, over: child.view)
        subviews.append(
          wrappedSubview(
            child,
            wrappers: zip(wrappers, views).map {
              _SubviewWrapper(node: $0.node, view: $1)
            }[...],
            collector: collector
          )
        )
      }
    }
  }

  /// The subview `child` gives under `wrappers`: each wrapper that is a layout measures and
  /// places `child` as if it held only `child`, and the layout values of `wrappers` come
  /// before those of `child`. Each wrapper acts as the view it holds for `child`, fitted to
  /// `child` when it is a ``_SubviewFittedModifier``.
  private func wrappedSubview(
    _ child: RuntimeNode,
    wrappers: ArraySlice<_SubviewWrapper>,
    collector: _LayoutPlacementCollector?
  ) -> _LayoutSubviewProxy {
    let modifier = wrappers.firstIndex { $0.view is any _LayoutView }
    return _LayoutSubviewProxy(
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

  private func layoutValue(for key: ObjectIdentifier, in node: RuntimeNode) -> Any? {
    if node.ridesScrollEdge, key == ObjectIdentifier(_ScrollEdgeTakenKey.self) {
      return scrollEdgeTaken(at: node)
    }
    if let provider = node.view as? any _LayoutValueProvider,
      let value = provider._layoutValue(for: key)
    {
      return value
    }

    guard node.children.count == 1 else {
      return nil
    }
    return layoutValue(for: key, in: node.children[0])
  }

  private func render(_ node: RuntimeNode, into frame: borrowing Frame) {
    if let leafStorage = node.leafStorage, !node.clip.isEmpty {
      frame.withRenderRegion(in: node.frame, clip: node.clip) { region in
        leafStorage.render(in: &region, environment: node.environment)
      }
      statistics.renderedNodes += 1
    }

    for child in node.children {
      render(child, into: frame)
    }
  }

  private func markSubtreeNeedsLayout(_ node: RuntimeNode) {
    node.needsLayout = true
    node.needsRender = true
    node.forgetMeasurements()
    for child in node.children {
      markSubtreeNeedsLayout(child)
    }
  }

  private func clearLayoutFlags(_ node: RuntimeNode) {
    node.needsLayout = false
    for child in node.children {
      clearLayoutFlags(child)
    }
  }

  private func clearRenderFlags(_ node: RuntimeNode) {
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
    return find(in: rootNode)
  }

  private func collectParts(
    _ node: RuntimeNode, into result: inout [NodeIdentity: [DescribedPart]]
  ) {
    if let view = node.view as? any DescribedView, !node.frame.isEmpty,
      Self.isVisible(node)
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
  }

  private func diagnosticNodes(_ root: RuntimeNode) -> [NodeDiagnostics] {
    var result: [NodeDiagnostics] = []
    appendDiagnostics(root, to: &result)
    return result
  }

  /// Appends the diagnostics of `node` and the nodes below it, in document order. `inert`
  /// says whether a view above `node` is inert, which leaves it no input, as routing reads
  /// it.
  private func appendDiagnostics(
    _ node: RuntimeNode, to result: inout [NodeDiagnostics], inert: Bool = false
  ) {
    let inert = inert || (node.view as? any _InertView)?.isInert == true
    let described = inert ? nil : node.view as? any DescribedView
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
      handlerKinds: inert ? [] : Self.handlerKinds(of: node.view),
      requestedTerminalRequirements: node.terminalRequirements,
      needsLayout: node.needsLayout,
      needsRender: node.needsRender
    )
    diagnostics.viewDescription = (node.view as? any DescribedView)?.viewDescription
    diagnostics.isStructural = isStructural(node.view)
    diagnostics.isFocusable = described?.isFocusable == true
    diagnostics.isFocused = node === focusNode
    diagnostics.isInert = inert
    diagnostics.pointerInterest = described?.pointerInterest ?? []
    if node.holdsViewState {
      diagnostics.viewState = (node.view as? any StatefulView)?.stateDescription ?? [:]
    }
    if node.holdsScrollPort, let port = (node.view as? any _ScrollPortView)?.port {
      diagnostics.viewState.merge(
        port.stateDescription(scrolledByUser: node.isScrolledByUser)
      ) { _, port in port }
    }
    result.append(diagnostics)
    for child in node.children {
      appendDiagnostics(child, to: &result, inert: inert)
    }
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

  /// Whether `view` is one of the library's structural nodes: a view list, a slot, a
  /// modifier, an identity wrapper, or a layout the described tree passes through, such as
  /// `frame` or `padding`. A layout drawn as cells, an app's own included, is not one.
  private func isStructural(_ view: any View) -> Bool {
    guard view is any _StructuralView else {
      return false
    }
    guard let walkable = view as? any _DescriptionWalkable else {
      return !(view is any _LayoutView)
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
        + "handlers=\(Self.handlerKinds(of: node.view)) "
        + "requirements=\(node.terminalRequirements)"
    )
    for child in node.children {
      appendDump(child, depth: depth + 1, to: &lines)
    }
  }

  private func viewsAreEqual(_ old: any View, _ new: any View) -> Bool {
    if let equatable = old as? any _EquatableView {
      return equatable._isContentEqual(to: new)
    }
    guard let equatable = old as? any Equatable else {
      return false
    }
    return compareEquatable(equatable, to: new)
  }

  private func compareEquatable<Value: Equatable>(
    _ old: Value,
    to new: any View
  ) -> Bool {
    guard let new = new as? Value else {
      return false
    }
    return old == new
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

// MARK: - Focus and key routing

/// A node of a view that holds the program's keys.
private typealias ProgramKeyNode = (node: RuntimeNode, view: any _ProgramKeyView)

extension ViewGraph {
  /// The identity of the view that holds focus, or `nil` when none does.
  ///
  /// While any view in ``focusOrder`` routes input, one has focus: the first layout gives
  /// it to the view that has it by default, the first in the order that prefers default
  /// focus (`prefersDefaultFocus()`) or else the first in the order, and when the focused
  /// view leaves the order, focus goes to that view again. Focus moves with Tab and
  /// Shift-Tab, a click, and ``focus(_:)`` and ``advanceFocus(_:)``. It is `nil` only
  /// while no view on screen takes focus, or in a graph that routes no input. Reading it
  /// lays the graph out first when layout is pending, so it answers for the views as they
  /// will be drawn. A focus change that layout makes is drawn in the frame that layout is
  /// for; any other is drawn from the next ``update()``.
  package var focusedIdentity: NodeIdentity? {
    layoutIfNeeded()
    return focusIdentity
  }

  /// The identities of the focusable views in document order: the order Tab moves focus
  /// through.
  ///
  /// A view is in the order when it is a described view that says it is focusable and it
  /// is visible: its last layout placed it and its clip keeps room, so the graph draws it.
  /// A view the layout did not place, such as a hidden kind or a
  /// candidate a `ViewThatFits` did not choose, is left out, as is one inside a zero-height
  /// or zero-width frame and one clipped out of sight, such as a row a scroll view has
  /// scrolled away. Views that share an identity, as duplicate `ForEach` ids give, appear
  /// once, as the first of them. Reading the order lays the graph out first when layout is
  /// pending.
  ///
  /// A focused view clipped out of sight keeps focus though it is not in the order: Tab
  /// and Shift-Tab move on from where it stands in document order.
  package var focusOrder: [NodeIdentity] {
    layoutIfNeeded()
    return focusableNodes.map(\.identity)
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
    return stepFocusChanges
  }

  /// Whether the last layout placed `node` and its clip keeps room: whether the graph
  /// draws it.
  private static func isVisible(_ node: RuntimeNode) -> Bool {
    !node.isHidden && node.clip.size.columns > 0 && node.clip.size.rows > 0
  }

  /// The node the described tree has in place of `node`, the node of a view that holds the
  /// program's keys, since the tree looks through the view and a record of routing names
  /// only nodes the tree has.
  ///
  /// That is the first node below it that is a described view or draws cells of its own,
  /// found through a chain of single children. Where the chain ends at a view the tree has
  /// no node for, such as a collection of several children, the nearest described view
  /// around it stands in, and the graph's root where there is none.
  private static func standIn(for node: RuntimeNode) -> RuntimeNode {
    func isInTree(_ node: RuntimeNode) -> Bool {
      node.view is any DescribedView || node.leafStorage != nil
    }
    var below = node
    while !isInTree(below), below.children.count == 1 {
      below = below.children[0]
    }
    if isInTree(below) {
      return below
    }
    var above = node
    while let parent = above.parent {
      above = parent
      if above.view is any DescribedView {
        return above
      }
    }
    return above
  }

  /// The kinds of input `view` handles, for diagnostics: `focus` when it takes focus and
  /// `key` when it declares keys.
  private static func handlerKinds(of view: any View) -> [String] {
    if let program = view as? any _ProgramKeyView {
      return program.programKeys.isEmpty ? [] : ["key"]
    }
    guard let described = view as? any DescribedView else {
      return []
    }
    var kinds: [String] = []
    if described.isFocusable {
      kinds.append("focus")
    }
    if !described.declaredKeys.isEmpty {
      kinds.append("key")
    }
    if !described.pointerInterest.isEmpty {
      kinds.append("pointer")
    }
    return kinds
  }

  /// The event of the first key `view` declares that `key` matches.
  private static func declaredEvent(
    of view: any DescribedView, for key: Key
  ) -> DescribedEvent? {
    view.declaredKeys.first { $0.key.matches(key) }?.event
  }

  /// The focus move a key asks for: Tab forward, Shift-Tab backward, nothing for any other.
  private static func focusDirection(of key: Key) -> FocusDirection? {
    if KeyPattern(.tab).matches(key) {
      .forward
    } else if KeyPattern(.tab, modifiers: .shift).matches(key) {
      .backward
    } else {
      nil
    }
  }

  /// Whether `key` is never captured: Ctrl-C, which a terminal host that reports it as a
  /// key leaves to the application to quit on. The legacy byte `0x03` decodes as `C` with
  /// Control, the kitty encoding as `c`.
  private static func isReservedFromCapture(_ key: Key) -> Bool {
    (key.code == .character("c") || key.code == .character("C"))
      && key.modifiers.contains(.control)
  }

  /// Marks `node` and its ancestors so the next update reconciles them.
  private static func markNeedsFocusUpdate(_ node: RuntimeNode?) {
    var marked = node
    while let current = marked, !current.needsFocusUpdate {
      current.needsFocusUpdate = true
      marked = current.parent
    }
  }

  /// Whether a scroll view that holds `node` declares a key `matching` accepts, which a
  /// button it has scrolled out of sight leaves to it: a key that moves the view is never
  /// taken by a button the user cannot see.
  private static func isHeldByScrollView(
    _ node: RuntimeNode, declaring matching: (KeyDeclaration) -> Bool
  ) -> Bool {
    var ancestor = node.parent
    while let current = ancestor {
      if current.holdsScrollPort, let view = current.view as? any _ProgramKeyView,
        view.programKeys.contains(where: matching)
      {
        return true
      }
      ancestor = current.parent
    }
    return false
  }

  /// Gives focus to the focusable view `identity` names, and answers whether it has focus
  /// now.
  ///
  /// The graph lays out first when layout is pending. A view that is not in
  /// ``focusOrder`` does not take focus, and focus stays where it was. The change is
  /// recorded with the cause ``FocusChange/Cause/programmatic``, and the views draw it
  /// from the next ``update()``.
  @discardableResult
  package func focus(_ identity: NodeIdentity) -> Bool {
    layoutIfNeeded()
    guard let node = focusableNodes.first(where: { $0.identity == identity }) else {
      return false
    }
    changeFocus(to: node, cause: .programmatic, inPass: false)
    return true
  }

  /// Moves focus to the next or the previous view of ``focusOrder``, wrapping at its
  /// ends; with nothing focused, forward focuses the first view and backward the last.
  ///
  /// The graph lays out first when layout is pending. The change is recorded with the
  /// cause ``FocusChange/Cause/programmatic``.
  package func advanceFocus(_ direction: FocusDirection) {
    layoutIfNeeded()
    advanceFocus(direction, cause: .programmatic)
  }

  /// Starts a step: forgets the focus changes the previous step made.
  package func beginStep() {
    stepFocusChanges.removeAll(keepingCapacity: true)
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
  /// whose `receive` takes it wins.
  package func keyDeclarations() -> [DeclaredKey] {
    layoutIfNeeded()
    return collectKeyDeclarations()
  }

  /// Where routing would offer `key`, in the order it offers it, without offering it.
  ///
  /// This is the order ``dispatch(_:)`` follows for a key: when a visible view captures
  /// input and the key is not Ctrl-C, only that view, at ``DispatchStage/inputCapture``;
  /// otherwise, when the graph has focusable views, Tab and Shift-Tab are answered by
  /// moving focus and no view is offered them; otherwise each view on the focus chain that
  /// has an event for the key, the focused view first, then each visible view off the chain
  /// that takes no focus and declares it, in document order, then each button a scroll
  /// view has scrolled out of sight, in document order, then each view that holds a key
  /// the program declares, at ``DispatchStage/program``. A view that is offered a key may
  /// still decline it from its `receive`, which this cannot know: the list names who is
  /// asked, never who answers.
  /// Empty when no view is offered the key, or when the graph routes no input. The graph
  /// lays out first when layout is pending.
  package func keyOffers(for key: Key) -> [KeyOffer] {
    guard routesInput else {
      return []
    }
    layoutIfNeeded()
    if !Self.isReservedFromCapture(key), let capturer = inputCapturer {
      return [KeyOffer(node: capturer.identity, stage: .inputCapture)]
    }
    if !focusableNodes.isEmpty, Self.focusDirection(of: key) != nil {
      return [KeyOffer(node: nil, stage: .focusMove)]
    }
    var offers: [KeyOffer] = []
    let chain = focusChain()
    forEachRouteCandidate(of: .key(key), key: key, chain: chain) { node, _, sent, stage in
      if sent != nil {
        offers.append(KeyOffer(node: node.identity, stage: stage))
      }
      return true
    }
    return offers
  }

  /// Brings up to date the views a layout moved focus between, reveals the focused view,
  /// sends the view focus arrived at its ``DescribedView/focusEvent`` and evaluates the
  /// root again when the view takes it, and then reports the scroll ports and brings the
  /// readers of the declared keys up to date, and answers whether that left layout pending.
  ///
  /// When the change of focus or the reveal leaves layout pending, no port is reported:
  /// the geometry the next pass lays out is the one drawn, and that pass's walk over the
  /// input targets notes each port again. The readers of the declared keys are brought up
  /// to date with the change of focus, which changes the keys, so the two share one pass.
  private func settleAfterLayout() -> Settling {
    if settleFocusMove() {
      _ = settleKeyReaders()
      return .deferred
    }
    if revealFocus() {
      return .deferred
    }
    if sendFocusArrival() {
      reevaluateRoot()
      if rootNode.needsLayout {
        return .pending
      }
    }
    let programChanged = reportScrollPorts()
    let keysChanged = settleKeyReaders()
    return programChanged || keysChanged ? .pending : .settled
  }

  /// Gives each observer the port the last walk found unreported, then, when the program
  /// ran anything for one, evaluates the root again with whatever the program changed, and
  /// answers whether that left layout pending.
  ///
  /// Every view is laid out and none is measured or drawn while the program runs.
  private func reportScrollPorts() -> Bool {
    guard !unreportedScrollPorts.isEmpty else {
      return false
    }
    let reports = unreportedScrollPorts
    unreportedScrollPorts.removeAll(keepingCapacity: true)
    var programRan = false
    for (node, port) in reports {
      guard let observer = node.view as? any _ScrollPortObserver else {
        continue
      }
      let old = node.reportedScrollPort
      node.reportedScrollPort = port
      programRan = observer.observe(from: old, to: port) || programRan
    }
    guard programRan else {
      return false
    }
    reevaluateRoot()
    return rootNode.needsLayout
  }

  /// Evaluates the root again with whatever the program changed while the graph settled,
  /// and settles what that changed when it leaves no layout pending.
  private func reevaluateRoot() {
    rootNode = reconcile(
      node: rootNode,
      view: makeRoot(),
      environment: baseEnvironment,
      environmentOverrides: []
    )
    reconcileChangedViewStates()
    settleWithoutLayout()
  }

  /// Sends the view focus arrived at its ``DescribedView/focusEvent``, once it has focus
  /// and draws it, and answers whether the view took the event, which ran the program.
  ///
  /// While another view captures input the arrival waits for the capture to end, as the
  /// focused view draws as unfocused until then. An arrival at a view that lost focus
  /// again, or sends no event, sends nothing.
  private func sendFocusArrival() -> Bool {
    guard let identity = focusArrival, let node = focusNode,
      inputCapturer == nil || inputCapturer === node
    else {
      return false
    }
    focusArrival = nil
    guard identity == focusIdentity, let view = node.view as? any DescribedView,
      view.isFocusable, let event = view.focusEvent
    else {
      return false
    }
    return receive(event, at: node, view: view) == .handled
  }

  /// Gives `node`, which holds a scroll port, to each observer above it that has no scroll
  /// view yet in this walk, up to the next node out that holds a scroll port, and records
  /// the port to be reported after the walk to each whose last port differs. A graph that
  /// routes no input reports no port: the surface it draws on owns the offset there.
  private func noteUnreportedScrollPort(_ node: RuntimeNode) {
    guard routesInput, let port = (node.view as? any _ScrollPortView)?.port else {
      return
    }
    var ancestor = node.parent
    while let current = ancestor, !current.holdsScrollPort {
      if current.view is any _ScrollPortObserver,
        observedScrollPortObservers.insert(ObjectIdentifier(current)).inserted,
        port != current.reportedScrollPort
      {
        unreportedScrollPorts.append((current, port))
      }
      ancestor = current.parent
    }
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
    guard keys != declaredKeySnapshot else {
      return false
    }
    declaredKeySnapshot = keys
    for reader in keyReaders {
      guard keyReaders.contains(where: { $0 === reader }),
        let view = reader.view as? any _DeclaredKeysReading
      else {
        continue
      }
      if let last = reader.keyReading, _isEqual(view._reading(of: keys), last) {
        continue
      }
      reader.needsFocusUpdate = true
      _ = reconcile(
        node: reader, view: reader.view, environment: reader.environment,
        environmentOverrides: reader.environmentOverrides)
    }
    return rootNode.needsLayout
  }

  /// The keys ``keyDeclarations()`` lists, read from the last layout; none in a graph that
  /// routes no input.
  ///
  /// While a view captures input only the keys it declares count, as no key but Ctrl-C
  /// reaches another view. Otherwise: the keys of the visible views, and of the focused
  /// view and the views that hold it wherever they are, in document order; then those of
  /// the buttons scrolled out of sight, marked not drawn, less any that a scroll view
  /// holding the button declares too; then the program's keys, less those the graph or the
  /// focus chain answers first.
  private func collectKeyDeclarations() -> [DeclaredKey] {
    guard routesInput else {
      return []
    }
    if let capturer = inputCapturer, let view = capturer.view as? any DescribedView {
      return view.declaredKeys.map {
        DeclaredKey(
          node: capturer.identity, declaration: $0, stage: .inputCapture,
          requiresFocus: false)
      }
    }
    let chain = focusChain()
    var result: [DeclaredKey] = []
    var programs: [ProgramKeyNode] = []
    var scrolledAway: [DeclaredKey] = []
    forEachVisibleDescribedNode(
      program: { node, view in programs.append((node, view)) },
      scrolledAway: { node, view in
        // The view draws its keys out of sight, so the legend lists them.
        for var declaration in view.declaredKeys
        where !Self.isHeldByScrollView(node, declaring: { $0.key == declaration.key }) {
          declaration.isDrawn = false
          scrolledAway.append(
            DeclaredKey(
              node: node.identity, declaration: declaration, stage: .declared,
              requiresFocus: false))
        }
      },
      { node, view in
        let declarations = view.declaredKeys
        guard !declarations.isEmpty else {
          return true
        }
        let stage: DispatchStage
        if node === chain.first?.node {
          stage = .focused
        } else if chain.contains(where: { $0.node === node }) {
          stage = .ancestor
        } else {
          stage = .declared
        }
        for declaration in declarations {
          result.append(
            DeclaredKey(
              node: node.identity, declaration: declaration, stage: stage,
              requiresFocus: view.isFocusable))
        }
        return true
      })
    result += scrolledAway
    for (node, view) in offered(programs) {
      for declaration in view.programKeys
      where !isAnsweredBeforeProgram(declaration.key, chain: chain) {
        result.append(
          DeclaredKey(
            node: Self.standIn(for: node).identity, declaration: declaration,
            stage: .program,
            requiresFocus: false))
      }
    }
    return result
  }

  /// The views of `found`, which are in the order the walk finished them, that routing
  /// offers a program's key.
  ///
  /// The views the program declares keys on come first, then the library's fallbacks, the
  /// views whose keys are `keysAreFallback`. Within each class the views whose keys are
  /// scoped to focus are offered only when they hold the focused view, or, if they are
  /// `offeredWithoutFocus`, while no view has focus; those that hold it come first, then
  /// the rest, each group in the order the walk finished them, innermost first and then
  /// side by side in document order. While no view has focus a fallback is offered only if
  /// it is the first that declares keys in that order, or holds that one, so a key never
  /// passes between siblings.
  private func offered(_ found: [ProgramKeyNode]) -> [ProgramKeyNode] {
    guard !found.isEmpty else {
      return found
    }
    var path: [RuntimeNode] = []
    var node = focusNode
    while let current = node {
      path.append(current)
      node = current.parent
    }
    func holdsFocus(_ node: RuntimeNode) -> Bool {
      path.contains { $0 === node }
    }
    func ordered(_ views: [ProgramKeyNode], restricted: Bool) -> [ProgramKeyNode] {
      let held = views.filter { holdsFocus($0.node) }
      var rest = views.filter {
        !holdsFocus($0.node)
          && (!$0.view.isFocusScoped || ($0.view.offeredWithoutFocus && focusNode == nil))
      }
      if restricted, let first = rest.first(where: { !$0.view.programKeys.isEmpty }) {
        rest = rest.filter { candidate in
          var ancestor: RuntimeNode? = first.node
          while let current = ancestor, current !== candidate.node {
            ancestor = current.parent
          }
          return ancestor != nil
        }
      }
      return held + rest
    }
    let program = found.filter { !$0.view.keysAreFallback }
    let fallback = found.filter(\.view.keysAreFallback)
    return ordered(program, restricted: false) + ordered(fallback, restricted: true)
  }

  /// Whether the graph answers `key` before any program's key is offered: Tab and Shift-Tab
  /// move focus while a view takes it, and a view on the focus chain that takes `key` as
  /// typed text has an event for it. Such a key is never a program's, and the legend does
  /// not list it.
  private func isAnsweredBeforeProgram(
    _ key: KeyPattern, chain: [(node: RuntimeNode, view: any DescribedView)]
  ) -> Bool {
    if !focusableNodes.isEmpty,
      key == KeyPattern(.tab) || key == KeyPattern(.tab, modifiers: .shift)
    {
      return true
    }
    let pressed = InputEvent.key(Key(code: key.code, modifiers: key.modifiers))
    return chain.contains { $0.view.describedEvent(for: pressed) != nil }
  }

  /// The focused node and each ancestor whose view is described, innermost first.
  private func focusChain() -> [(node: RuntimeNode, view: any DescribedView)] {
    var chain: [(node: RuntimeNode, view: any DescribedView)] = []
    var node = focusNode
    while let current = node {
      if let view = current.view as? any DescribedView {
        chain.append((current, view))
      }
      node = current.parent
    }
    return chain
  }

  /// Offers `event` to the views and records what became of it; only a key, a paste, or a
  /// mouse event is offered, and a mouse event as ``routePointer(_:_:at:)`` says.
  ///
  /// A view that captures input gets every paste, and every key but Ctrl-C, and ends the
  /// routing whether or not it takes it. Otherwise Tab and Shift-Tab move focus while
  /// the focus order holds a view. Anything else goes to the views in the order of
  /// ``forEachRouteCandidate(of:key:chain:_:)``, a paste only along the focus chain, until
  /// one takes it. A held press changes none of this, but a paste, or a key that is not
  /// being let go, ends its hold on the reveal of the focused view, as ``revealFocus()``
  /// says.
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
      return routePointer(event, mouse, at: time)
    default:
      return DispatchRecord(event: event, disposition: .ignored)
    }
    layoutIfNeeded()
    if key?.kind != .release {
      pointerCapture?.holdsReveal = false
    }

    if key.map({ !Self.isReservedFromCapture($0) }) ?? true, let capturer = inputCapturer,
      let view = capturer.view as? any DescribedView
    {
      let sent =
        view.describedEvent(for: event)
        ?? key.flatMap { Self.declaredEvent(of: view, for: $0) }
      if let sent {
        _ = receive(sent, at: capturer, view: view)
      }
      return DispatchRecord(
        event: event, disposition: .handled, handler: capturer.identity,
        stage: .inputCapture, describedEvent: sent, path: [capturer.identity])
    }

    if let key, !focusableNodes.isEmpty, let direction = Self.focusDirection(of: key) {
      advanceFocus(direction, cause: .tab)
      return DispatchRecord(event: event, disposition: .handled, stage: .focusMove)
    }

    var path: [NodeIdentity] = []
    var taken: DispatchRecord?
    let chain = focusChain()
    forEachRouteCandidate(of: event, key: key, chain: chain) { node, view, sent, stage in
      path.append(node.identity)
      guard let sent else {
        return true
      }
      let disposition: EventDisposition
      if stage == .program, let program = view as? any _ProgramKeyView {
        disposition = program.receive(sent)
      } else if let described = view as? any DescribedView {
        disposition = receive(sent, at: node, view: described)
      } else {
        disposition = .ignored
      }
      guard disposition == .handled else {
        return true
      }
      taken = DispatchRecord(
        event: event, disposition: .handled, handler: node.identity, stage: stage,
        describedEvent: sent, path: path)
      return false
    }
    return taken ?? DispatchRecord(event: event, disposition: .ignored, path: path)
  }

  /// Calls `body` with each view routing offers `event` to, in the order it offers them,
  /// until `body` answers `false`.
  ///
  /// This is the one order ``dispatch(_:)`` and ``keyOffers(for:)`` both follow: each view
  /// on the focus chain, the focused view first, with the event it has for `event` or for
  /// the `key` it declares, then each visible view off the chain that takes no focus and
  /// declares `key`, in document order, then each button a scroll port has scrolled out of
  /// sight: a view that takes focus is offered a key only while it is on the chain. A
  /// chain view with no event for it is still visited, with `nil`, so a dispatch record's
  /// path lists it; a declared view is visited only with its event. Last come the views
  /// that hold the program's keys, which no kind's key gives way to; a scroll view among
  /// them whose key `body` takes, answering `false`, is marked as moved by the user.
  private func forEachRouteCandidate(
    of event: InputEvent,
    key: Key?,
    chain: [(node: RuntimeNode, view: any DescribedView)],
    _ body: (RuntimeNode, any View, DescribedEvent?, DispatchStage) -> Bool
  ) {
    for (index, link) in chain.enumerated() {
      let described =
        link.view.describedEvent(for: event)
        ?? key.flatMap { Self.declaredEvent(of: link.view, for: $0) }
      guard body(link.node, link.view, described, index == 0 ? .focused : .ancestor)
      else {
        return
      }
    }
    guard let key else {
      return
    }
    var programs: [ProgramKeyNode] = []
    var scrolledAway: [(node: RuntimeNode, view: any DescribedView)] = []
    let reached = forEachVisibleDescribedNode(
      program: { node, view in programs.append((node, view)) },
      scrolledAway: { node, view in scrolledAway.append((node, view)) },
      { node, view in
        guard !view.isFocusable, !chain.contains(where: { $0.node === node }),
          let declared = Self.declaredEvent(of: view, for: key)
        else {
          return true
        }
        return body(node, view, declared, .declared)
      })
    guard reached else {
      return
    }
    for (node, view) in scrolledAway {
      guard let declared = Self.declaredEvent(of: view, for: key),
        !Self.isHeldByScrollView(node, declaring: { $0.key.matches(key) })
      else {
        continue
      }
      guard body(node, view, declared, .declared) else {
        return
      }
    }
    for (node, view) in offered(programs) {
      guard let declared = view.programKeys.first(where: { $0.key.matches(key) })?.event
      else {
        continue
      }
      guard body(Self.standIn(for: node), view, declared, .program) else {
        // A scroll view that takes its key was moved by the user: the stand-in that
        // routing names is another node.
        if node.holdsScrollPort {
          noteUserScroll(of: node)
        }
        return
      }
    }
  }

  /// Calls `body` with each visible node of the graph, in document order, whose view is
  /// described, and with each node on the focus chain wherever it is, until `body` answers
  /// `false`; answers whether it never did. `program` is called with each such node whose
  /// view holds program keys, after the nodes below it.
  ///
  /// The walk decides visibility the way rendering decides what to draw, by each node's
  /// own clip: a list or a per-subview wrapper places its children with the clip it was
  /// given, so a child can be drawn below a node with an empty clip. The walk skips only
  /// a hidden subtree, whose every node the layout marked hidden, and an inert one. The
  /// focused view and each view that holds it are visited even when scrolled out of sight,
  /// since keys still reach them.
  ///
  /// `scrolledAway` is called, in document order, with each button that is out of sight
  /// only because a scroll port shows another part of its content: with the clip of every
  /// scroll port above it undone, it would show a cell. A button scrolled away keeps its
  /// key, and is offered it after every visible view.
  @discardableResult
  private func forEachVisibleDescribedNode(
    program: ((RuntimeNode, any _ProgramKeyView) -> Void)? = nil,
    scrolledAway: ((RuntimeNode, any DescribedView) -> Void)? = nil,
    _ body: (RuntimeNode, any DescribedView) -> Bool
  ) -> Bool {
    var chain: [RuntimeNode] = []
    var link = focusNode
    while let current = link {
      chain.append(current)
      link = current.parent
    }
    chain.reverse()
    return forEachVisibleDescribedNode(
      rootNode, depth: 0, chain: chain, portRoom: nil, program: program,
      scrolledAway: scrolledAway, body)
  }

  /// The walk of ``forEachVisibleDescribedNode(program:scrolledAway:_:)`` from `node`,
  /// `depth` levels below the root; `chain` is the focus chain from the root down, so
  /// `node` is on it when it is the chain's node at `depth`. `portRoom` is the room the
  /// parent of `node` has with the clips of the scroll ports above it undone, or `nil`
  /// when no scroll port holds it.
  private func forEachVisibleDescribedNode(
    _ node: RuntimeNode,
    depth: Int,
    chain: [RuntimeNode],
    portRoom: Rect?,
    program: ((RuntimeNode, any _ProgramKeyView) -> Void)?,
    scrolledAway: ((RuntimeNode, any DescribedView) -> Void)?,
    _ body: (RuntimeNode, any DescribedView) -> Bool
  ) -> Bool {
    inputWalkVisits += 1
    guard !node.isHidden, (node.view as? any _InertView)?.isInert != true else {
      return true
    }
    let isOnChain = depth < chain.count && chain[depth] === node
    let reached = Self.isVisible(node) || isOnChain
    if reached, let view = node.view as? any DescribedView, !body(node, view) {
      return false
    }
    let childRoom = scrolledAway.flatMap {
      node.offerIfScrolledAway(reached: reached, portRoom: portRoom, $0)
    }
    for child in node.children
    where !forEachVisibleDescribedNode(
      child, depth: depth + 1, chain: chain, portRoom: childRoom, program: program,
      scrolledAway: scrolledAway, body)
    {
      return false
    }
    if let program, reached, let view = node.view as? any _ProgramKeyView {
      program(node, view)
    }
    return true
  }

  /// Moves focus one place along the focus order, wrapping: forward from the last view goes
  /// to the first, and backward from the first to the last. With nothing focused, forward
  /// takes the first view and backward the last. From a focused view out of sight, the move
  /// goes to the view after or before the place where it stands. With no view in the order,
  /// focus stays as it is.
  private func advanceFocus(_ direction: FocusDirection, cause: FocusChange.Cause) {
    let order = focusableNodes
    guard !order.isEmpty else {
      return
    }
    // The views before and after the focused one. A focused view out of sight stands
    // between the views around its slot, and with nothing focused the order wraps.
    let (before, after) =
      if let index = focusNode.flatMap({ node in order.firstIndex { $0 === node } }) {
        (index - 1, index + 1)
      } else {
        ((focusSlot ?? 0) - 1, focusSlot ?? 0)
      }
    let next =
      switch direction {
      case .forward: after % order.count
      case .backward: (before + order.count) % order.count
      }
    changeFocus(to: order[next], cause: cause, inPass: false)
  }

  /// Collects, in one walk over the current frames, the focus order, the view that captures
  /// input, the pointer input the visible views ask for, the views that ask for presses or
  /// the wheel outside them, and each node's hit target and hit bounds; then, when no view
  /// has focus or the focused view has left the focus order, gives focus to the view that
  /// has it by default, or to none when the order is empty. The same walk tells each
  /// ``SizeAwareView`` where it was laid out, before anything is read of it, and notes each
  /// scroll view whose port the graph is to report after it.
  private func refreshInputTargets() {
    var targets = InputTargets()
    unreportedScrollPorts.removeAll(keepingCapacity: true)
    observedScrollPortObservers.removeAll(keepingCapacity: true)
    collectInputTargets(rootNode, into: &targets)
    let nodes = targets.focusable
    focusableNodes = nodes
    userScrolledSinceWalk = false
    focusOrderBeforeUserScroll.removeAll(keepingCapacity: true)
    scrolledIntoOrder.formIntersection(targets.focusableIdentities)
    // Whether the focused view draws its focus depends on the capture.
    let captureChanged = inputCapturer !== targets.capturer
    let releasing = targets.capturer == nil ? inputCapturer : nil
    defer {
      if captureChanged {
        settleFocusDrawing()
      }
      // Focus returns to the focused view when the view that captured input goes.
      if let releasing, focusArrival == nil, let node = focusNode, node !== releasing {
        focusArrival = node.identity
      }
    }
    inputCapturer = targets.capturer
    visiblePointerInterest = targets.interest
    outsideNodes = targets.outside
    inputTargetsAreStale = false
    if targets.interest.isEmpty {
      // The host stops the terminal reporting the pointer, so the release never comes.
      pointerCapture = nil
    }
    focusSlot = nil
    if let focusIdentity, let node = nodes.first(where: { $0.identity == focusIdentity })
    {
      focusNode = node
      return
    }
    if let kept = targets.keptFocus {
      focusNode = kept.node
      focusSlot = kept.slot
      return
    }
    // A graph that routes no input moves no focus: the terminal owns it. While no view
    // has focus, a view the user scrolled into sight takes it only from Tab or a click;
    // when the focused view goes, focus returns to the view that has it by default.
    let placed: RuntimeNode?
    if !routesInput {
      placed = nil
    } else if focusIdentity == nil {
      placed = targets.preferredUnscrolled ?? targets.firstUnscrolled
    } else {
      placed = targets.preferredFocus ?? nodes.first
    }
    guard placed != nil || focusIdentity != nil else {
      return
    }
    if let left = focusNode {
      focusSettlingNodes.append(left)
    }
    if let placed {
      focusSettlingNodes.append(placed)
    }
    changeFocus(
      to: placed, cause: focusIdentity == nil ? .defaultFocus : .removed, inPass: true)
  }

  /// Brings up to date, in place, the views the last walk over the input targets moved
  /// focus between that are still in the tree, so each draws whether it has focus in the
  /// frame that walk is for, and answers whether that left layout pending.
  ///
  /// Only those views' bodies are evaluated again, an ancestor before a view it holds.
  private func settleFocusMove() -> Bool {
    guard !focusSettlingNodes.isEmpty else {
      return false
    }
    let nodes = focusSettlingNodes.map { (depth(of: $0), $0) }.sorted { $0.0 < $1.0 }
    focusSettlingNodes.removeAll(keepingCapacity: true)
    for (_, node) in nodes where node.needsFocusUpdate {
      _ = reconcile(
        node: node, view: node.view, environment: node.environment,
        environmentOverrides: node.environmentOverrides)
    }
    return rootNode.needsLayout
  }

  /// Moves focus to `node` and records the change, unless focus is already there.
  ///
  /// The nodes that lose and gain focus, and their ancestors, are marked so the next
  /// update reconciles them and their bodies read the new ``EnvironmentValues/isFocused``.
  /// A change made during a pass counts in that pass's statistics; any other counts in the
  /// next update's.
  private func changeFocus(
    to node: RuntimeNode?, cause: FocusChange.Cause, inPass: Bool
  ) {
    guard node?.identity != focusIdentity else {
      return
    }
    Self.markNeedsFocusUpdate(focusNode)
    Self.markNeedsFocusUpdate(node)
    stepFocusChanges.append(
      FocusChange(from: focusIdentity, to: node?.identity, cause: cause))
    focusIdentity = node?.identity
    focusNode = node
    focusSlot = nil
    focusArrival = cause == .click ? nil : node?.identity
    if inPass {
      statistics.focusChanges += 1
    } else {
      focusChangesSinceUpdate += 1
    }
  }

  /// Marks the focused view, and no view around it, to be brought up to date in place, so
  /// it draws whether it has focus as the capture just found says.
  private func settleFocusDrawing() {
    guard let node = focusNode else {
      return
    }
    node.needsFocusUpdate = true
    focusSettlingNodes.append(node)
  }

  /// The environment `view`'s `node` gives what it holds: for a focusable view,
  /// `environment` saying whether the view draws its focus.
  ///
  /// The focused node has focus. After the update destroyed it and before the next layout
  /// finds its successor, a node with the focused identity has it. While another view
  /// captures input, the view with focus keeps it and draws as unfocused, as no key reaches
  /// it until the capture ends.
  private func childEnvironment(
    of view: any View, at node: RuntimeNode, _ environment: EnvironmentValues
  ) -> EnvironmentValues {
    var environment = environment
    if node.scrollEdgeHosting != nil, !environment.hasScrollEdgeHost {
      environment.hasScrollEdgeHost = true
    } else if node.barsScrollEdge, environment.hasScrollEdgeHost {
      environment.hasScrollEdgeHost = false
    }
    if let reader = view as? any _DeclaredKeysReading {
      node.keyReading = reader._reading(of: declaredKeySnapshot)
      var inner = environment
      inner.declaredKeys = declaredKeySnapshot
      return inner
    }
    guard let described = view as? any DescribedView, described.isFocusable else {
      return environment
    }
    let isFocused =
      node.identity == focusIdentity && (focusNode == nil || focusNode === node)
      && (inputCapturer == nil || inputCapturer === node)
    guard environment.isFocused != isFocused else {
      return environment
    }
    var inner = environment
    inner.isFocused = isFocused
    return inner
  }
}

// MARK: - Pointer routing and hit testing

/// A press being held: the view that took it, which receives what follows until the
/// release of its button, or until the view leaves the graph.
private struct PointerCapture {
  /// The node of the view that took the press.
  let node: RuntimeNode
  /// The button whose release ends the capture.
  let button: MouseButton
  /// The click count of the press, which the drags and the release that follow carry.
  let clickCount: Int
  /// The described event the press sent the taker, which the drags and the release that
  /// follow carry, so the taker knows what was pressed whatever has moved since.
  let pressEvent: DescribedEvent?
  /// The taker's environment as it was at the press, which the drags and the release
  /// that follow carry, so a value the taker reads from it is the press's.
  let environment: EnvironmentValues
  /// Whether the press keeps the focused view from being brought into sight: until the
  /// user turns to the keyboard, as ``ViewGraph/revealFocus()`` says.
  var holdsReveal = true

  /// The capture of a press of `button` by `node` with `clickCount`, which sent the node
  /// `pressEvent`.
  init(
    node: RuntimeNode, button: MouseButton, clickCount: Int, pressEvent: DescribedEvent?
  ) {
    self.node = node
    self.button = button
    self.clickCount = clickCount
    self.pressEvent = pressEvent
    self.environment = node.environment
  }
}

/// The last press a view took, which a press of the same button on the same cell soon
/// after continues for that view.
private struct PressRecord {
  let button: MouseButton
  let position: TerminalPosition
  let time: Duration
  /// The node of the view that took the press; held weakly, so a view that leaves the
  /// graph is not kept for a click that can no longer continue.
  weak var taker: RuntimeNode?
  /// The click count the taker received.
  let clickCount: Int
  /// Whether the taker was under the press, rather than a view that takes presses outside
  /// it.
  let wasUnder: Bool
  /// Whether the taker acted for the app on a press of the click or its release, as
  /// ``DescribedView/activates(by:)`` says.
  var activated: Bool
}

/// The click count a press gives each view offered it: one more than the press it
/// continues to the view that took that press, and 1 to every other view.
private struct ClickCount {
  /// A press that continues no earlier one.
  static var single: Self { Self(taker: nil, previous: 0) }

  /// The node of the view that took the press this one continues.
  let taker: RuntimeNode?
  /// The click count that view received for it.
  let previous: Int

  func count(for node: RuntimeNode) -> Int {
    node === taker ? previous + 1 : 1
  }
}

/// What one walk over the current frames collects for routing input.
private struct InputTargets {
  /// The focus order: the visible focusable nodes in document order, the first of each
  /// identity only.
  var focusable: [RuntimeNode] = []
  /// The first focusable node, in document order, that prefers default focus.
  var preferredFocus: RuntimeNode?
  /// The first focusable node, in document order, that prefers default focus and that the
  /// user's moving a scroll port did not bring into the order.
  var preferredUnscrolled: RuntimeNode?
  /// The first focusable node, in document order, that the user's moving a scroll port
  /// did not bring into the order.
  var firstUnscrolled: RuntimeNode?
  /// The focused node when it is out of sight but still focusable, with the number of
  /// focusable nodes before it.
  var keptFocus: (node: RuntimeNode, slot: Int)?
  var focusableIdentities: Set<NodeIdentity> = []
  /// The pointer input the visible views ask for together, and the wheel for a scroll view
  /// whose content overflows it. When empty, a held press is dropped, since the terminal
  /// then reports no release.
  var interest: PointerInterest = []
  /// The visible views that ask for presses or the wheel outside them, in document order.
  /// Routing asks the last first, so a view drawn over another comes before it.
  var outside: [RuntimeNode] = []
  /// The visible view that captures input, the last in document order when several do, so
  /// one drawn over another wins; `nil` when none does.
  var capturer: RuntimeNode?
}

extension ViewGraph {
  /// The longest time between two presses of one button on one cell that makes the
  /// second continue the first as a double click.
  package static let multiClickInterval: Duration = .milliseconds(500)

  /// The pointer input the visible views ask for, together.
  ///
  /// The graph lays out first when layout is pending. A view is visible as for
  /// ``focusOrder``, so a view scrolled out of sight asks for nothing. The value is
  /// collected with the focus order, so reading it walks no tree. A graph that routes no
  /// input asks for none.
  package var pointerInterest: PointerInterest {
    guard routesInput else {
      return []
    }
    layoutIfNeeded()
    return visiblePointerInterest
  }

  /// The pointer reporting the graph asks the terminal for: none while no visible view
  /// asks for pointer input, every movement while one asks for motion, and otherwise
  /// presses, releases, drags, and the wheel.
  ///
  /// A host reads it after each step and changes the terminal's mouse tracking when it
  /// changed. The graph lays out first when layout is pending.
  package var pointerTracking: PointerTracking {
    PointerTracking(pointerInterest)
  }

  /// The view that took the press being held, which receives what follows until the
  /// release, or `nil` when no press is held. A view that is hidden keeps the hold; the
  /// hold ends without a release when the view leaves the graph, or when no visible view
  /// asks for pointer input.
  package var pointerCaptureIdentity: NodeIdentity? {
    pointerCapture?.node.identity
  }

  /// `mouse` as the view at `node` meets it: its position relative to the node's frame,
  /// and for a drag or a release, the press it follows from `capture`, and for a release,
  /// whether a press there would go to the node's view, `isOnPressedView`.
  private static func pointerEvent(
    _ mouse: MouseEvent, at node: RuntimeNode, clickCount: Int = 1,
    following capture: PointerCapture? = nil, isOnPressedView: Bool = false
  ) -> PointerEvent {
    func local(_ position: TerminalPosition) -> TerminalPosition {
      TerminalPosition(
        column: position.column - node.frame.origin.column,
        row: position.row - node.frame.origin.row)
    }
    return PointerEvent(
      kind: mouse.kind,
      position: local(mouse.position),
      size: node.frame.size,
      modifiers: mouse.modifiers,
      clickCount: clickCount,
      charset: node.environment.charset,
      environment: capture?.environment ?? node.environment,
      pressEvent: capture?.pressEvent,
      isOnPressedView: isOnPressedView)
  }

  /// Collects the input targets at and below `node` into `targets`, in document order,
  /// marks the node's hit target and hit bounds, and answers the hit bounds.
  ///
  /// Visibility is decided as in `forEachVisibleDescribedNode`: a hidden subtree is
  /// skipped, and a child is visited even when `node`'s own clip is empty. A node that is
  /// not hidden and reads its geometry is told it first; a hidden one keeps the last it
  /// was told. `preferring` says whether the nearest view above `node` that says whether
  /// what it holds prefers default focus says it does, `inert` whether a view above it is
  /// inert, which leaves only the hit targets of its drawn text, and `userScrolled` whether
  /// a scroll port above it was moved by the user last, which keeps default focus off it
  /// when that move brought it into the focus order.
  @discardableResult
  private func collectInputTargets(
    _ node: RuntimeNode, into targets: inout InputTargets, preferring: Bool = false,
    inert: Bool = false, userScrolled: Bool = false
  ) -> Rect? {
    inputWalkVisits += 1
    let preferring =
      (node.view as? any _DefaultFocusPreferring)?.prefersDefaultFocus ?? preferring
    let inert = inert || (node.view as? any _InertView)?.isInert == true
    guard !node.isHidden else {
      node.isHitTarget = false
      node.hitBounds = nil
      return nil
    }
    var isTarget = false
    if node.readsLaidOutSize {
      tellLaidOut(node)
    }
    if node.holdsScrollPort {
      noteUnreportedScrollPort(node)
      // A port with nothing to scroll is no longer one the user moved.
      if node.isScrolledByUser,
        (node.view as? any _ScrollPortView)?.port?.overflows == false
      {
        node.isScrolledByUser = false
      }
    }
    if Self.isVisible(node) {
      if !inert, let view = node.view as? any DescribedView {
        let interest = view.pointerInterest
        let isFocusable = view.isFocusable
        if isFocusable, targets.focusableIdentities.insert(node.identity).inserted {
          targets.focusable.append(node)
          if userScrolled, userScrolledSinceWalk,
            !focusOrderBeforeUserScroll.contains(node.identity)
          {
            scrolledIntoOrder.insert(node.identity)
          }
          let scrolledIn = userScrolled && scrolledIntoOrder.contains(node.identity)
          if !scrolledIn, targets.firstUnscrolled == nil {
            targets.firstUnscrolled = node
          }
          if preferring, targets.preferredFocus == nil {
            targets.preferredFocus = node
          }
          if preferring, !scrolledIn, targets.preferredUnscrolled == nil {
            targets.preferredUnscrolled = node
          }
        }
        targets.interest.formUnion(interest)
        // Capture never depends on where the view was laid out: a resize alone must not
        // make a view take every key. This walk is the only place that decides who
        // captures, so it asks the view as it is before its first layout.
        let captures =
          node.readsLaidOutSize
          ? (view as? any SizeAwareView)?._withoutLaidOut().capturesInput
            ?? view.capturesInput
          : view.capturesInput
        if captures {
          targets.capturer = node
        }
        if !interest.isDisjoint(with: [.outsidePresses, .outsideWheel]) {
          targets.outside.append(node)
        }
        isTarget = isFocusable || !interest.isEmpty
      }
      if let leafStorage = node.leafStorage, !leafStorage.isBlank {
        isTarget = true
      }
    } else if !inert, targets.keptFocus == nil, node.identity == focusIdentity,
      (node.view as? any DescribedView)?.isFocusable == true
    {
      targets.keptFocus = (node, targets.focusable.count)
    }
    node.isHitTarget = isTarget
    var bounds = isTarget || (!inert && takesWheel(node)) ? node.clip : nil
    if bounds != nil, !isTarget {
      targets.interest.insert(.wheel)
    }
    let userScrolled = userScrolled || (node.holdsScrollPort && node.isScrolledByUser)
    for child in node.children {
      if let childBounds = collectInputTargets(
        child, into: &targets, preferring: preferring, inert: inert,
        userScrolled: userScrolled)
      {
        bounds = bounds.map { $0.union(childBounds) } ?? childBounds
      }
    }
    node.hitBounds = bounds
    return bounds
  }

  /// Hands the frame size and the visible part to the ``SizeAwareView`` of `node`, unless it
  /// holds them already or the graph routes no input.
  ///
  /// The node's view changes in place and nothing is invalidated: the geometry is read
  /// where the view declares keys and takes events, which the graph reads from the node's
  /// view afterwards. A node that is placed but clipped away entirely is told too, with an
  /// empty visible part.
  private func tellLaidOut(_ node: RuntimeNode) {
    guard routesInput, let sized = node.view as? any SizeAwareView,
      let told = sized._laidOut(
        at:
          LaidOutGeometry(
            frame: node.frame, clip: node.clip, charset: node.environment.charset))
    else {
      return
    }
    assert(
      told._ignoresLaidOutForFocusAndPointer(),
      "\(node.viewTypeName) reads its laid-out geometry in isFocusable or pointerInterest"
    )
    node.view = told
  }

  /// The deepest hit target below and including `node` at `position`, the last child
  /// first, since rendering draws a later sibling over an earlier one and a child over its
  /// parent.
  ///
  /// The search enters only a subtree whose hit bounds hold the position, so its cost
  /// follows the depth of the tree rather than its size.
  ///
  /// With `wheel`, a scroll view whose content overflows it is a hit target over its
  /// whole clip, blank cells included, since a turn of the wheel there moves it.
  ///
  /// With `passingBlanks`, a leaf that draws nothing at the position, as the ring of a
  /// border inside its edges, is passed by for what is drawn beneath it.
  private func deepestTarget(
    at position: TerminalPosition, in node: RuntimeNode, wheel: Bool = false,
    passingBlanks: Bool = false
  ) -> RuntimeNode? {
    inputWalkVisits += 1
    for child in node.children.reversed()
    where !child.isHidden && child.hitBounds?.contains(position) == true {
      if let hit = deepestTarget(
        at: position, in: child, wheel: wheel, passingBlanks: passingBlanks)
      {
        return hit
      }
    }
    let isTarget = node.isHitTarget || (wheel && takesWheel(node))
    guard isTarget, node.clip.contains(position) else {
      return nil
    }
    if passingBlanks, let leaf = node.view as? any _HollowLeafView,
      leaf.isBlank(
        at: TerminalPosition(
          column: position.column - node.frame.origin.column,
          row: position.row - node.frame.origin.row),
        in: node.frame.size)
    {
      return nil
    }
    return node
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
    return hitChain(at: position).map(\.identity)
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
    var node = hitChain(at: position).first { $0.identity == identity }
    if node == nil, let near = nearTarget(at: position)?.node, near.identity == identity {
      node = near
    }
    guard let node, let view = node.view as? any DescribedView,
      view.pointerInterest.contains(.presses)
    else {
      return nil
    }
    let press = MouseEvent(kind: .press(.left), position: position)
    guard let pressed = view.describedEvent(for: Self.pointerEvent(press, at: node))
    else {
      return nil
    }
    let release = MouseEvent(kind: .release(.left), position: position)
    let capture = PointerCapture(
      node: node, button: .left, clickCount: 1, pressEvent: pressed)
    return view.describedEvent(
      for: Self.pointerEvent(
        release, at: node, following: capture, isOnPressedView: true)) ?? pressed
  }

  /// Whether a primary press at `position`, where `chain` is the hit chain, would be offered
  /// to `node` with no view taking it before: in the order ``routePress(_:button:clicks:along:to:)``
  /// offers a press, a view taking it when it has an event for it.
  private func pressReaches(
    _ node: RuntimeNode, at position: TerminalPosition, along chain: [RuntimeNode]
  ) -> Bool {
    let press = MouseEvent(kind: .press(.left), position: position)
    func first(of nodes: some Sequence<RuntimeNode>, asking interest: PointerInterest)
      -> RuntimeNode?
    {
      nodes.first { candidate in
        guard let view = candidate.view as? any DescribedView,
          view.pointerInterest.contains(interest)
        else {
          return false
        }
        return candidate === node
          || view.describedEvent(for: Self.pointerEvent(press, at: candidate)) != nil
      }
    }
    let outside = outsideNodes.reversed().lazy.filter { candidate in
      !chain.contains { $0 === candidate }
    }
    if let taker = first(of: outside, asking: .outsidePresses)
      ?? first(of: chain, asking: .presses)
    {
      return taker === node
    }
    return nearTarget(at: position)
      .flatMap { first(of: [$0.node], asking: .presses) } === node
  }

  /// The view a primary press at `position` goes to from the blank row beside it when no
  /// other view takes the press; `nil` when there is none, or it is disabled. The graph lays
  /// out first when layout is pending.
  package func nearPress(at position: TerminalPosition) -> NodeIdentity? {
    layoutIfNeeded()
    guard let node = nearTarget(at: position)?.node,
      (node.view as? any DescribedView)?.pointerInterest.contains(.presses) == true
    else {
      return nil
    }
    return node.identity
  }

  /// The view on the row directly below `position`, or else above it, that takes presses on
  /// the rows beside it, and the chain it is on, innermost first; `nil` when neither row has
  /// one, or a cell of the pressed row across the view's visible width is not blank.
  ///
  /// On each row the search stops at the innermost view that takes such presses or asks for
  /// presses of its own. The first found settles it: a disabled one, or one whose row is not
  /// blank, leaves nothing to the other side. An inert view is on no chain, so it is not
  /// found.
  private func nearTarget(
    at position: TerminalPosition
  ) -> (node: RuntimeNode, chain: [RuntimeNode])? {
    for row in [position.row + 1, position.row - 1] {
      let chain = hitChain(at: TerminalPosition(column: position.column, row: row))
      for node in chain {
        guard let view = node.view as? any DescribedView else {
          continue
        }
        if view.takesNearPresses(in: node.environment) {
          return isRowBlank(position.row, across: node) ? (node, chain) : nil
        }
        if view.pointerInterest.contains(.presses) {
          break
        }
      }
    }
    return nil
  }

  /// Whether every cell of the screen's row `row` across the visible width of `node` is
  /// blank: nothing is drawn there, and what is under it, if anything, holds `node`.
  private func isRowBlank(_ row: Int, across node: RuntimeNode) -> Bool {
    let columns = node.clip.origin.column..<node.clip.maxColumn
    return columns.allSatisfy { column in
      let position = TerminalPosition(column: column, row: row)
      guard rootNode.hitBounds?.contains(position) == true,
        let hit = deepestTarget(at: position, in: rootNode, passingBlanks: true)
      else {
        return true
      }
      var holder = node.parent
      while let current = holder, current !== hit {
        holder = current.parent
      }
      return holder != nil
    }
  }

  /// The node under `position` and every node that holds it, innermost first, less an
  /// inert view and the nodes in it, which a pointer event passes by.
  ///
  /// With `wheel`, an overflowing scroll view is a hit target over its blank cells too.
  private func hitChain(
    at position: TerminalPosition, wheel: Bool = false
  ) -> [RuntimeNode] {
    var chain: [RuntimeNode] = []
    var node =
      rootNode.hitBounds?.contains(position) == true
      ? deepestTarget(at: position, in: rootNode, wheel: wheel) : nil
    while let current = node {
      if (current.view as? any _InertView)?.isInert == true {
        chain.removeAll(keepingCapacity: true)
      } else {
        chain.append(current)
      }
      node = current.parent
    }
    return chain
  }

  /// Offers a mouse event to the views where the pointer is, after laying out, and records
  /// what became of it.
  ///
  /// While a press is held, its drags, its release, and presses of other buttons go only to
  /// the view that took it, wherever the pointer is; with none held, drags and releases
  /// reach no view. The held button's release, or a release that names no button, ends the
  /// hold, and so does another press of that button, whose release was lost, which is then
  /// routed as a new press. A new press reaches no view when it continues a click whose
  /// taker was under the pointer, acted for the app as ``DescribedView/activates(by:)``
  /// says (a button's click does not), and no longer is; otherwise ``routePress`` routes
  /// it. A move goes to the views under the pointer, innermost first, and a turn of the
  /// wheel first to the views that ask for it outside them, then to those under the
  /// pointer; a held press changes neither.
  private func routePointer(
    _ event: InputEvent, _ mouse: MouseEvent, at time: Duration?
  ) -> DispatchRecord {
    layoutIfNeeded()
    let isWheel = if case .scroll = mouse.kind { true } else { false }
    let chain = hitChain(at: mouse.position, wheel: isWheel)
    var record = DispatchRecord(
      event: event, disposition: .ignored, hitPath: chain.map(\.identity))
    switch mouse.kind {
    case .press(let button):
      let continued = continuedPress(of: button, at: mouse.position, time: time)
      let clicks = continued.map { ClickCount(taker: $0.taker, previous: $0.clickCount) }
      let taker: RuntimeNode?
      if let capture = pointerCapture, capture.button != button {
        taker = offerCaptured(
          mouse, clickCount: (clicks ?? .single).count(for: capture.node), to: &record)
      } else {
        // A press of the button that holds the capture means its release was lost.
        pointerCapture = nil
        // A turn that moved something was laid out before this press, so one still noted
        // moved nothing, and must not pass for a turn during the hold.
        wheelTurnedSinceReveal = false
        if let continued, let time, continued.wasUnder, continued.activated,
          !chain.contains(where: { $0 === continued.taker })
        {
          // The press continues a click whose taker was under it, acted for the app as
          // `activates(by:)` says (a button's click does not), and no longer is, as when
          // the first press of a double press opened a card over the row: what is under it
          // now was not pressed, so the press reaches no view, and a later press of the
          // same click neither.
          lastPress = PressRecord(
            button: button, position: mouse.position, time: time, taker: continued.taker,
            clickCount: continued.clickCount + 1, wasUnder: true, activated: true)
          return record
        }
        taker = routePress(
          mouse, button: button, clicks: clicks ?? .single, along: chain, to: &record)
      }
      if let time, let taker {
        let count = (clicks ?? .single).count(for: taker)
        lastPress = PressRecord(
          button: button, position: mouse.position, time: time, taker: taker,
          clickCount: count, wasUnder: chain.contains { $0 === taker },
          activated: activates(taker, by: record)
            || (count > 1 && continued?.activated == true))
      } else {
        lastPress = nil
      }
    case .drag, .release:
      guard let capture = pointerCapture else {
        return record
      }
      var isOnPressedView = false
      if case .release = mouse.kind {
        isOnPressedView = pressReaches(capture.node, at: mouse.position, along: chain)
      }
      offerCaptured(
        mouse, clickCount: capture.clickCount, following: true,
        isOnPressedView: isOnPressedView, to: &record)
      if case .release = mouse.kind, lastPress?.taker === capture.node,
        activates(capture.node, by: record)
      {
        lastPress?.activated = true
      }
      if case .release(let button) = mouse.kind, button == nil || button == capture.button
      {
        pointerCapture = nil
      }
    case .move:
      offer(mouse, along: chain, asking: .motion, to: &record)
    case .scroll:
      let outside = offerOutside(
        mouse, clicks: .single, skipping: chain, asking: .outsideWheel, to: &record)
      if outside == nil, case .scroll(let direction) = mouse.kind {
        offerWheel(mouse, direction, along: chain, to: &record)
      }
      if record.disposition == .handled {
        wheelTurnedSinceReveal = true
      }
    }
    return record
  }

  /// Whether `node` took the event `record` dispatched and acted for the app by it.
  private func activates(_ node: RuntimeNode, by record: DispatchRecord) -> Bool {
    guard record.disposition == .handled, record.handler == node.identity,
      let event = record.describedEvent, let view = node.view as? any DescribedView
    else {
      return false
    }
    return view.activates(by: event)
  }

  /// Routes a press with no press held: to the views that ask for presses outside them,
  /// then along `chain`, then, for a primary press, to the view that takes it from the blank
  /// row beside it; the view that takes it captures what follows, and a primary press
  /// focuses the view it is meant for. Answers the node of the view that took the press.
  private func routePress(
    _ mouse: MouseEvent, button: MouseButton, clicks: ClickCount,
    along chain: [RuntimeNode], to record: inout DispatchRecord
  ) -> RuntimeNode? {
    if let taker = offerOutside(
      mouse, clicks: clicks, skipping: chain, asking: .outsidePresses, to: &record)
    {
      pointerCapture = PointerCapture(
        node: taker, button: button, clickCount: clicks.count(for: taker),
        pressEvent: record.describedEvent)
      return taker
    }
    var chain = chain
    var taker = offer(mouse, clicks: clicks, along: chain, asking: .presses, to: &record)
    if taker == nil, button == .left, let near = nearTarget(at: mouse.position) {
      taker = offer(
        mouse, clicks: clicks, along: [near.node], asking: .presses, to: &record)
      if taker != nil {
        record.stage = .near
        chain = near.chain
      }
    }
    if let taker {
      pointerCapture = PointerCapture(
        node: taker, button: button, clickCount: clicks.count(for: taker),
        pressEvent: record.describedEvent)
    }
    focusOnPress(button: button, taker: taker, along: chain, to: &record)
    return taker
  }

  /// Focuses the innermost focusable view on `chain` with the cause `click` after a
  /// primary press, when it or a view inside it took the press or it asks for no presses.
  private func focusOnPress(
    button: MouseButton, taker: RuntimeNode?, along chain: [RuntimeNode],
    to record: inout DispatchRecord
  ) {
    guard button == .left,
      let index = chain.firstIndex(where: isInFocusOrder),
      let target = (chain[index].view as? any DescribedView)
    else {
      return
    }
    let targetTook =
      taker.flatMap { taker in chain.firstIndex { $0 === taker } }
      .map { $0 <= index } ?? false
    let asksNoPresses = !target.pointerInterest.contains(.presses)
    guard targetTook || asksNoPresses else {
      return
    }
    guard chain[index].identity != focusIdentity else {
      return
    }
    changeFocus(to: chain[index], cause: .click, inPass: false)
    if taker == nil {
      record.disposition = .handled
      record.stage = .focusMove
    }
  }

  /// The press a press of `button` at `position` at `time` continues: the last press a view
  /// took, when it was of the same button, on the same cell, and no longer than
  /// ``multiClickInterval`` before; otherwise none, as always with no time. Its taker is
  /// `nil` once that view has left the graph.
  private func continuedPress(
    of button: MouseButton, at position: TerminalPosition, time: Duration?
  ) -> PressRecord? {
    guard let time, let last = lastPress, last.button == button,
      last.position == position, last.time <= time,
      time - last.time <= Self.multiClickInterval
    else {
      return nil
    }
    return last
  }

  /// Whether `node` is in the focus order.
  private func isInFocusOrder(_ node: RuntimeNode) -> Bool {
    guard (node.view as? any DescribedView)?.isFocusable == true else {
      return false
    }
    return focusableNodes.contains { $0 === node }
  }

  /// Offers `mouse` to each described view on `chain` that asks for `interest`, innermost
  /// first, until one takes it; answers the node of the one that did.
  @discardableResult
  private func offer(
    _ mouse: MouseEvent, clicks: ClickCount = .single, along chain: [RuntimeNode],
    asking interest: PointerInterest, to record: inout DispatchRecord
  ) -> RuntimeNode? {
    var offered = 0
    for node in chain {
      guard let view = node.view as? any DescribedView,
        view.pointerInterest.contains(interest)
      else {
        continue
      }
      record.path.append(node.identity)
      offered += 1
      let pointer = Self.pointerEvent(
        mouse, at: node, clickCount: clicks.count(for: node))
      guard let described = view.describedEvent(for: pointer),
        receive(described, at: node, view: view) == .handled
      else {
        continue
      }
      record.disposition = .handled
      record.handler = node.identity
      record.stage = offered == 1 ? .hit : .ancestor
      record.describedEvent = described
      return node
    }
    return nil
  }

  /// Offers a press or a turn of the wheel to each visible view that asks for `interest`,
  /// the presses or the wheel outside it, and is not on `chain`, the last in document
  /// order, drawn on top, first; answers the node of the one that took it.
  private func offerOutside(
    _ mouse: MouseEvent, clicks: ClickCount, skipping chain: [RuntimeNode],
    asking interest: PointerInterest, to record: inout DispatchRecord
  ) -> RuntimeNode? {
    for node in outsideNodes.reversed() where !chain.contains(where: { $0 === node }) {
      guard let view = node.view as? any DescribedView,
        view.pointerInterest.contains(interest)
      else {
        continue
      }
      record.path.append(node.identity)
      let pointer = Self.pointerEvent(
        mouse, at: node, clickCount: clicks.count(for: node))
      guard let described = view.describedEvent(for: pointer),
        receive(described, at: node, view: view) == .handled
      else {
        continue
      }
      record.disposition = .handled
      record.handler = node.identity
      record.stage = .outside
      record.describedEvent = described
      return node
    }
    return nil
  }

  /// Offers `mouse` to the view that holds the pointer capture, whatever it asks for,
  /// while it is not hidden; otherwise the event reaches no view. `isOnPressedView` says
  /// whether a press where a release landed would go to that view. Answers the node of the
  /// view when it took the event.
  @discardableResult
  private func offerCaptured(
    _ mouse: MouseEvent, clickCount: Int, following: Bool = false,
    isOnPressedView: Bool = false, to record: inout DispatchRecord
  ) -> RuntimeNode? {
    guard let capture = pointerCapture, !capture.node.isHidden,
      let view = capture.node.view as? any DescribedView
    else {
      return nil
    }
    let node = capture.node
    record.path = [node.identity]
    let pointer = Self.pointerEvent(
      mouse, at: node, clickCount: clickCount, following: following ? capture : nil,
      isOnPressedView: isOnPressedView)
    guard let described = view.describedEvent(for: pointer),
      receive(described, at: node, view: view) == .handled
    else {
      return nil
    }
    record.disposition = .handled
    record.handler = node.identity
    record.stage = .captured
    record.describedEvent = described
    return node
  }
}

extension ViewGraph {
  /// Whether a turn of the wheel over `node` can move it: it is a visible scroll view
  /// whose content overflows it at its last layout.
  private func takesWheel(_ node: RuntimeNode) -> Bool {
    node.holdsScrollPort && Self.isVisible(node)
      && (node.view as? any _ScrollPortView)?.port?.overflows == true
  }

  /// Records that the user moved the scroll port of `node`, and keeps the focus order as
  /// it stood before the first such move since the last walk over the input targets.
  private func noteUserScroll(of node: RuntimeNode) {
    node.isScrolledByUser = true
    if !userScrolledSinceWalk {
      userScrolledSinceWalk = true
      focusOrderBeforeUserScroll = Set(focusableNodes.lazy.map(\.identity))
    }
  }

  /// Offers a turn of the wheel along `chain`, innermost first, until one takes it: to
  /// each described view that asks for the wheel, and to each scroll view, which moves
  /// unless it is at the end the turn leads past or its binding refuses the move.
  private func offerWheel(
    _ mouse: MouseEvent, _ direction: MouseScrollDirection, along chain: [RuntimeNode],
    to record: inout DispatchRecord
  ) {
    var isFirstOffer = true
    for node in chain {
      let offers = record.path.count
      if node.holdsScrollPort, let scroller = node.view as? any _ScrollPortView {
        record.path.append(node.identity)
        if scroller.wheel(direction) == .handled {
          noteUserScroll(of: node)
          record.disposition = .handled
          record.handler = node.identity
        }
      } else {
        offer(mouse, along: [node], asking: .wheel, to: &record)
      }
      if record.disposition == .handled {
        record.stage = isFirstOffer ? .hit : .ancestor
        return
      }
      isFirstOffer = isFirstOffer && record.path.count == offers
    }
  }
}

/// What the reveal step found of the focused view after a layout.
private struct RevealRecord {
  /// The focused view.
  var identity: NodeIdentity
  /// Its ``DescribedView/revealRect`` as it gave it, in its own coordinates.
  var rect: Rect?
  /// Whether that rectangle, held to the frame, or the frame when the view gives none,
  /// showed as much of itself as its scroll ports can show: no port that holds it had to
  /// move.
  var showed: Bool
  /// The offset each scroll port that holds the view is to draw at the next layout, by
  /// the port's node.
  var offsets: [ObjectIdentifier: TerminalPosition]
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

/// A move of a scroll port the reveal step works out before it makes any.
private struct PortMove {
  /// The node of the scroll view.
  let node: RuntimeNode
  /// The offset the port drew at the last layout.
  let drawn: TerminalPosition
  /// The offset the port is to move to.
  var offset: TerminalPosition
}

extension ViewGraph {
  /// Brings into sight the focused view, or the part of it its
  /// ``DescribedView/revealRect`` names, from the frames of the last layout, and answers
  /// whether that left layout pending.
  ///
  /// The step moves the scroll ports that hold the rectangle when focus has just landed
  /// on the view, first to show the view and then its rectangle; when the rectangle moved
  /// within the view, unless a turn of the wheel moved it, through every port when the
  /// view moved it on an event it took and else through the ports that neither the user
  /// moved last nor the program moved since; and when the rectangle showed at the last
  /// layout and does not now, as after a resize, through those same ports. Otherwise, as
  /// after a scroll by the user or the program, it moves nothing.
  ///
  /// While a press is held the step moves nothing and is owed: the press can move focus,
  /// and scrolling the view then would take what was pressed from under the pointer, so
  /// its release would land on something else. It runs once the hold ends, in the same
  /// step even when nothing else changed: at the release, when the view that took the
  /// press leaves the graph, or when no visible view asks for pointer input. A paste or a
  /// key during the hold ends the wait too, so that the keyboard keeps showing what it
  /// moves after a release the terminal never reported; letting go of a key does not, as
  /// it moves nothing. A turn of the wheel during the hold settles what is owed: the step
  /// records what it finds and moves nothing, so the page stays where the user put it.
  private func revealFocus() -> Bool {
    revealIsOwed = false
    guard routesInput, focusIdentity != nil else {
      lastReveal = nil
      wheelTurnedSinceReveal = false
      focusTookInput = false
      return false
    }
    let isHeld = pointerCapture?.holdsReveal == true
    guard !isHeld || wheelTurnedSinceReveal else {
      revealIsOwed = true
      return false
    }
    // An update that rebuilt the focused view leaves no node until the next layout.
    guard let node = focusNode, let view = node.view as? any DescribedView else {
      return false
    }
    let turnedWheel = wheelTurnedSinceReveal
    wheelTurnedSinceReveal = false
    let frame = node.frame
    // The rectangle as the view gives it tells whether it moved; cut to the frame, it
    // changes with the frame's size too, as in a resize.
    let given = view.revealRect
    let rect = given.flatMap {
      $0.intersection(Rect(origin: TerminalPosition(column: 0, row: 0), size: frame.size))
    }
    let target = rect.map { $0.offset(by: frame.origin) } ?? frame
    var moves: [PortMove] = []
    reveal(target, of: node, keeping: [], into: &moves)
    let shows = !moves.contains { $0.offset != $0.drawn }
    if let last = lastReveal, last.identity == node.identity {
      if given != last.rect {
        let tookInput = focusTookInput
        focusTookInput = false
        if turnedWheel {
          moves.removeAll()
        } else if !tookInput {
          moves.removeAll()
          reveal(
            target, of: node, keeping: Self.movedPorts(of: node, since: last),
            into: &moves)
        }
      } else if last.showed, !shows {
        moves.removeAll()
        reveal(
          target, of: node, keeping: Self.movedPorts(of: node, since: last), into: &moves)
      } else {
        moves.removeAll()
      }
    } else {
      focusTookInput = false
      if rect != nil {
        moves.removeAll()
        reveal(frame, of: node, keeping: [], into: &moves)
        reveal(target, of: node, keeping: [], into: &moves)
      }
    }
    if isHeld {
      moves.removeAll()
      focusTookInput = false
    }
    lastReveal = RevealRecord(
      identity: node.identity, rect: given, showed: shows,
      offsets: Self.portOffsets(of: node, after: moves))
    return move(moves)
  }

  /// Works out, into `moves`, the moves of the scroll ports that hold `node` which bring
  /// `rect`, in the coordinates of the screen, into sight after the moves already there:
  /// innermost first, each port the least distance that shows the part of `rect` it holds;
  /// on an axis where that part covers the viewport the port stays, and where it is larger
  /// than the viewport without covering it the port goes to its first row or column. A
  /// port whose node is in `kept` stays where it is.
  private func reveal(
    _ rect: Rect, of node: RuntimeNode, keeping kept: Set<ObjectIdentifier>,
    into moves: inout [PortMove]
  ) {
    var rect = rect.offset(by: Self.shift(of: node, by: moves))
    var ancestor = node.parent
    while let portNode = ancestor {
      ancestor = portNode.parent
      guard portNode.holdsScrollPort,
        let port = (portNode.view as? any _ScrollPortView)?.port
      else {
        continue
      }
      let viewport = Rect(origin: portNode.frame.origin, size: port.viewportSize)
        .offset(by: Self.shift(of: portNode, by: moves))
      let index = moves.firstIndex { $0.node === portNode }
      let current = index.map { moves[$0].offset } ?? port.offset
      var wanted = current
      if !kept.contains(ObjectIdentifier(portNode)) {
        wanted = port.held(
          TerminalPosition(
            column: current.column
              + Self.revealDistance(of: rect.columnRange, in: viewport.columnRange),
            row: current.row
              + Self.revealDistance(of: rect.rowRange, in: viewport.rowRange)))
      }
      if let index {
        moves[index].offset = wanted
      } else if wanted != current {
        moves.append(PortMove(node: portNode, drawn: port.offset, offset: wanted))
      }
      let moved = rect.offset(
        by: TerminalPosition(
          column: current.column - wanted.column, row: current.row - wanted.row))
      guard let shown = moved.intersection(viewport) else {
        return
      }
      rect = shown
    }
  }

  /// Moves each scroll port `moves` names, marking it as not moved by the user, and
  /// answers whether that left layout pending.
  ///
  /// A port whose view keeps its offset in the program's binding is moved through that
  /// binding, so the root is evaluated again, as for a reported port, to show the move.
  private func move(_ moves: [PortMove]) -> Bool {
    var movedProgram = false
    for move in moves where move.offset != move.drawn {
      guard let scroller = move.node.view as? any _ScrollPortView else {
        continue
      }
      let kept = move.node.scrollOffset
      guard scroller.scroll(to: move.offset) == .handled else {
        continue
      }
      move.node.isScrolledByUser = false
      if move.node.scrollOffset == kept {
        movedProgram = true
      }
    }
    if movedProgram {
      rootNode = reconcile(
        node: rootNode,
        view: makeRoot(),
        environment: baseEnvironment,
        environmentOverrides: []
      )
      reconcileChangedViewStates()
    }
    return rootNode.needsLayout
  }
}

extension ViewGraph {
  /// The offset each scroll port that holds `node` is to draw once `moves` are made, by
  /// the port's node.
  private static func portOffsets(
    of node: RuntimeNode, after moves: [PortMove]
  ) -> [ObjectIdentifier: TerminalPosition] {
    var offsets: [ObjectIdentifier: TerminalPosition] = [:]
    var ancestor = node.parent
    while let portNode = ancestor {
      ancestor = portNode.parent
      guard portNode.holdsScrollPort,
        let port = (portNode.view as? any _ScrollPortView)?.port
      else {
        continue
      }
      offsets[ObjectIdentifier(portNode)] =
        moves.first { $0.node === portNode }?.offset ?? port.offset
    }
    return offsets
  }

  /// The nodes of the scroll ports that hold `node` and that the user moved last, or that
  /// drew another offset than the one `record` left them to draw: the user or the program
  /// moved them since.
  private static func movedPorts(
    of node: RuntimeNode, since record: RevealRecord
  ) -> Set<ObjectIdentifier> {
    var moved: Set<ObjectIdentifier> = []
    var ancestor = node.parent
    while let portNode = ancestor {
      ancestor = portNode.parent
      guard portNode.holdsScrollPort,
        let port = (portNode.view as? any _ScrollPortView)?.port
      else {
        continue
      }
      let key = ObjectIdentifier(portNode)
      if portNode.isScrolledByUser
        || record.offsets[key].map({ $0 != port.offset }) == true
      {
        moved.insert(key)
      }
    }
    return moved
  }

  /// How far the content moves on screen, from where the last layout drew it, at `node`
  /// once the scroll ports above it make `moves`.
  private static func shift(of node: RuntimeNode, by moves: [PortMove])
    -> TerminalPosition
  {
    var column = 0
    var row = 0
    var ancestor = node.parent
    while let above = ancestor, !moves.isEmpty {
      if let move = moves.first(where: { $0.node === above }) {
        column += move.drawn.column - move.offset.column
        row += move.drawn.row - move.offset.row
      }
      ancestor = above.parent
    }
    return TerminalPosition(column: column, row: row)
  }

  /// How far a port's offset moves on one axis so that `span` shows in `viewport`: not at
  /// all when it covers the viewport already, to the span's start when it is larger than
  /// the viewport or starts before it, and else the least distance that shows its end.
  private static func revealDistance(of span: Range<Int>, in viewport: Range<Int>) -> Int
  {
    if span.lowerBound <= viewport.lowerBound, span.upperBound >= viewport.upperBound {
      return 0
    }
    if span.count > viewport.count || span.lowerBound < viewport.lowerBound {
      return span.lowerBound - viewport.lowerBound
    }
    return max(span.upperBound - viewport.upperBound, 0)
  }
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
  /// This rectangle moved by `distance`.
  fileprivate func offset(by distance: TerminalPosition) -> Self {
    Rect(
      column: origin.column + distance.column, row: origin.row + distance.row,
      columns: size.columns, rows: size.rows)
  }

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

extension RuntimeNode {
  /// The room this node has with the clips of the scroll ports above it undone: its own
  /// clip when no scroll port holds it, and otherwise its frame within `portRoom`, the room
  /// of its parent, and within the clip the layout that placed it asked for, which is
  /// empty when they share no cell.
  fileprivate func room(in portRoom: Rect?) -> Rect {
    guard let portRoom else {
      return clip
    }
    let empty = Rect(origin: frame.origin, size: TerminalSize(columns: 0, rows: 0))
    guard let room = frame.intersection(portRoom) else {
      return empty
    }
    guard let requestedClip else {
      return room
    }
    return room.intersection(requestedClip) ?? empty
  }

  /// Offers this node to `scrolledAway` when it is a button a scroll port has scrolled
  /// wholly out of sight, and returns the room its children have with the clips of the
  /// scroll ports above them undone, or `nil` when no scroll port holds them. `portRoom` is
  /// the room of its parent; `reached` says whether the walk reached it as a visible view
  /// or one on the focus chain.
  ///
  /// A view that keeps its keys while scrolled away is offered when it was not reached and
  /// its room is not empty. Its children get an empty room, as do those of a view that
  /// declares keys or captures input, which answers for what it holds: a button group's
  /// buttons are offered once, through the group, and those inside a confirmation, a menu
  /// bar, or a status bar are not offered at all.
  fileprivate func offerIfScrolledAway(
    reached: Bool,
    portRoom: Rect?,
    _ scrolledAway: (RuntimeNode, any DescribedView) -> Void
  ) -> Rect? {
    let room = room(in: portRoom)
    if isDescribed, let view = view as? any DescribedView,
      view.keepsKeysWhileScrolledAway || view.capturesInput || !view.declaredKeys.isEmpty
    {
      if !reached, !room.isEmpty, view.keepsKeysWhileScrolledAway {
        scrolledAway(self, view)
      }
      return Rect(origin: frame.origin, size: TerminalSize(columns: 0, rows: 0))
    }
    return childRoom(room: room, portRoom: portRoom)
  }

  /// The room this node's children have with the clips of the scroll ports above them
  /// undone, given `room`, the room of this node, and `portRoom`, that of its parent; `nil`
  /// when no scroll port holds them.
  ///
  /// A scroll port that has room gives its children the whole of its content on each axis
  /// it scrolls, drawn at its offset, and on the other its room within its viewport, where
  /// its clip holds, so the cells its marks take hold none of the content.
  fileprivate func childRoom(room: Rect, portRoom: Rect?) -> Rect? {
    guard holdsScrollPort, !room.isEmpty, let port = (view as? any _ScrollPortView)?.port
    else {
      return portRoom == nil ? nil : room
    }
    let held =
      room.intersection(Rect(origin: frame.origin, size: port.viewportSize))
      ?? Rect(origin: room.origin, size: TerminalSize(columns: 0, rows: 0))
    return Rect(
      column: port.scrollsColumns
        ? frame.origin.column - port.offset.column : held.origin.column,
      row: port.scrollsRows ? frame.origin.row - port.offset.row : held.origin.row,
      columns: port.scrollsColumns ? port.contentSize.columns : held.size.columns,
      rows: port.scrollsRows ? port.contentSize.rows : held.size.rows
    )
  }
}
