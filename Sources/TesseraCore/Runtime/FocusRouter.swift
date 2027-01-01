import TesseraTerminalCore
import TesseraTerminalInput

/// Hands an event to a view of a node and answers whether the view took it.
typealias EventReceiver = (DescribedEvent, RuntimeNode, any DescribedView) ->
  EventDisposition

/// Hands the event a layer's view declined to the owner of the layer that holds the view's
/// node, adds each owner it asks to the path, and answers the owner that took it; `nil`
/// when none did, as for a node of the page. The closure runs before each owner is asked.
typealias LayerHandDown = (
  DescribedEvent, RuntimeNode, inout [NodeIdentity], () -> Void
) -> RuntimeNode?

/// An event a view declined, and the node of that view.
private typealias Declined = (event: DescribedEvent, node: RuntimeNode)

/// A node of a view that holds the program's keys.
private typealias ProgramKeyNode = (node: RuntimeNode, view: any _ProgramKeyView)

/// A view with program keys and the keys of it that routing offers.
private typealias OfferedKeys = (
  node: RuntimeNode, view: any _ProgramKeyView, keys: [KeyDeclaration]
)

/// Holds where focus is and what it moves through, and routes keys and pastes by it.
///
/// It reads the tree from the root it is handed, and marks the nodes a change of focus
/// touches; bringing them up to date is the graph's. The roots it keeps are those of the
/// open layers that take focus, to tell one layer from the next, until the walk after
/// the layer closed.
final class FocusRouter {
  /// An open layer that takes focus.
  private struct Scope {
    let root: RuntimeNode
    /// The view that owns the layer, which has the layer's keys while no view in the layer
    /// takes focus.
    let holder: RuntimeNode
    /// Whether focus can leave the layer for what is below it, which keeps its keys.
    var isShared: Bool
    /// The view focus goes back to when the layer closes.
    var returnTo: NodeIdentity?
    /// The pane whose collapse had left no view with focus below the layer, which holds
    /// again once the layer closes.
    var emptiedBy: NodeIdentity?
  }

  /// One screen of a screen stack, as one walk met it.
  fileprivate struct StackScreen: Equatable {
    /// The screen's node, which tells apart two screens whose elements print alike and
    /// so share an identity.
    let node: RuntimeNode

    var identity: NodeIdentity {
      node.identity
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
      lhs.node === rhs.node
    }
  }

  /// What the difference between the scopes of two walks asks of focus.
  private enum ScopeChange {
    /// The topmost layer closed and gives focus back to a view, or to none it knows.
    case closed(returnTo: NodeIdentity?, emptiedBy: NodeIdentity?)
    /// The topmost layer is a new one.
    case opened
  }

  /// The surfaces a key is offered to, in the order they are asked, which the graph knows
  /// from its open layers.
  struct KeyReach {
    /// A layer whose owner is sent the event of `key`, Escape, to close it.
    typealias Closing = (owner: RuntimeNode, key: DeclaredKey)

    /// The layers that answer their own keys before the focused view, and before Tab moves
    /// focus, the topmost first.
    var companions: [(root: RuntimeNode, closing: Closing)] = []
    /// The root of the views that have focus: the page's or a layer's.
    var root: RuntimeNode
    /// How Escape closes the layer of `root` before the other surfaces are asked; `nil` when
    /// `root` is of no shared layer.
    var closing: Closing?
    /// The roots of the other surfaces whose keys count, in the order they are drawn.
    var others: [RuntimeNode] = []
    /// The root of the page, which Ctrl-C goes on to from a layer that takes the keys;
    /// `nil` when there is none, and the page is among the surfaces above.
    var page: RuntimeNode?
    /// The views around the owner of the layer that takes the keys that hold those the
    /// program put on that owner, innermost first. They are offered a key once the views of
    /// the surfaces above and the owner left it.
    var attached: [RuntimeNode] = []
    /// The same views of every layer that takes the keys, the topmost layer's first. Ctrl-C
    /// goes to them before the page.
    var attachedToAny: [RuntimeNode] = []
    /// The views of the page with program keys that hold the owners of those layers. A page
    /// that shows nothing but a search panel takes no room, and Ctrl-C reaches it still.
    var aroundOwners: [RuntimeNode] = []
    /// What took the press that the key routed repeats, `nil` for a new press. Of the
    /// scroll views, of the views off the focus chain and of the last resorts only that one
    /// is offered the key, so that a held key stops where the view that has it ends. A
    /// button is also offered the repeats of a press that another button took, and a scroll
    /// view those of a press that nobody took.
    var taker: HeldKeys.Taker?

    /// Whether a key that no scroll view around the focused view declares is offered to the
    /// scroll view that would have it if no view had focus. Not beside a companion layer,
    /// where only the scroll views around the focused view have their keys.
    var scrollsAway: Bool {
      companions.isEmpty
    }
  }

  /// What one walk over the current frames collects for focus and keys.
  struct Targets {
    /// The views of one surface, the page or a layer, that focus can be given to.
    fileprivate struct Candidates {
      /// The first focusable node, in document order.
      var first: RuntimeNode?
      /// The first focusable node, in document order, that the user's moving a scroll port
      /// did not bring into the order.
      var firstUnscrolled: RuntimeNode?
      /// The first focusable node, in document order, that prefers default focus.
      var preferred: RuntimeNode?
      /// The first focusable node, in document order, that prefers default focus and that
      /// the user's moving a scroll port did not bring into the order.
      var preferredUnscrolled: RuntimeNode?
    }

    /// An open layer that takes focus, as the walk declares it.
    fileprivate struct DeclaredScope {
      let root: RuntimeNode
      let holder: RuntimeNode
      let isShared: Bool
      var leavesFocus = false
      /// How many views of the order stand before those of a shared layer.
      var slot: Int
      var candidates = Candidates()
    }

    /// Where in the order the views of the shared layer being collected stand, and what was
    /// collected before them.
    private struct Place {
      let index: Int
      let start: Int
      let returnableCount: Int
      let hadKeptFocus: Bool
    }

    /// The focusable nodes, in document order, those of a shared layer after the control it
    /// follows: the visible ones, the first of each identity, and those only a scroll port
    /// holds out of sight, likewise. The focus order and Tab's stops are taken from it.
    fileprivate var nodes: [RuntimeNode] = []
    /// The identities of the visible nodes in ``nodes``.
    fileprivate var identities: Set<NodeIdentity> = []
    /// The identities of the nodes in ``nodes`` that are out of sight.
    fileprivate var scrolledAway: Set<NodeIdentity> = []
    /// The page's candidates.
    fileprivate var page = Candidates()
    private var place: Place?
    /// The focused node when it is out of sight but still focusable, with the number of
    /// nodes of ``tabOrder`` before it.
    fileprivate var keptFocus: (node: RuntimeNode, slot: Int)?
    /// The first focusable node, in document order, that prefers default focus in the
    /// region focus is to be restored in.
    fileprivate var preferredInRegion: RuntimeNode?
    /// The nodes focus may go back to that are out of sight but still focusable, each with
    /// the number of nodes of ``tabOrder`` before it.
    fileprivate var returnable: [(node: RuntimeNode, slot: Int)] = []
    /// The open layers that take focus, the topmost last.
    fileprivate var scopes: [DeclaredScope] = []
    /// The nodes of the pane stacks met, an outer one before those it holds.
    fileprivate var paneStacks: [RuntimeNode] = []
    /// The outermost focus groups met that hold a view that takes focus.
    var groups: [FocusGroup] = []
    /// The focus groups being collected, an outer one before those in it.
    var openGroups: [FocusGroup] = []
    /// The screens of each screen stack met, the top one last.
    fileprivate var screenStacks: [NodeIdentity: [StackScreen]] = [:]
    /// The screens that the stacks met had at the last walk and have no more.
    fileprivate var poppedScreens: [NodeIdentity] = []
    /// The visible view that captures input, the last in document order when several do,
    /// so one drawn over another wins; `nil` when none does.
    fileprivate var capturer: RuntimeNode?

    /// Declares the open layer with this root, which takes focus. `holder` is its owner.
    ///
    /// A layer that is not `isShared` takes focus and keys from everything declared before
    /// it: the walk collects nothing of what is below the topmost one. The views of a shared
    /// layer join the order where `anchor` stands, the control the layer follows: after the
    /// last view in it, or at the end of the order when it follows none.
    mutating func beginScope(
      _ root: RuntimeNode, holder: RuntimeNode, isShared: Bool, leavesFocus: Bool = false,
      after anchor: RuntimeNode?
    ) {
      endScope()
      let slot = anchor.map(slot(after:)) ?? nodes.count
      scopes.append(
        DeclaredScope(
          root: root, holder: holder, isShared: isShared, leavesFocus: leavesFocus,
          slot: slot))
      if slot < nodes.count {
        place = Place(
          index: slot, start: nodes.count, returnableCount: returnable.count,
          hadKeptFocus: keptFocus != nil)
      }
    }

    /// How many views of the order stand before what follows `anchor`: those up to the last
    /// one in it, or, when it holds none, up to the next one on its surface.
    private func slot(after anchor: RuntimeNode) -> Int {
      if let last = nodes.lastIndex(where: { $0.isWithin(anchor) }) {
        return last + 1
      }
      return nodes.firstIndex { $0.follows(anchor) }
        ?? nodes.lastIndex { anchor.follows($0) }.map { $0 + 1 } ?? nodes.count
    }

    /// Moves the views collected since a shared layer was declared to their place in the
    /// order.
    fileprivate mutating func endScope() {
      guard let place else {
        return
      }
      self.place = nil
      let views = Array(nodes[place.start...])
      nodes.removeSubrange(place.start...)
      nodes.insert(contentsOf: views, at: place.index)
      func moved(_ slot: Int, isOfLayer: Bool) -> Int {
        if isOfLayer {
          return slot - place.start + place.index
        }
        return slot >= place.index ? slot + views.count : slot
      }
      if let keptFocus {
        self.keptFocus?.slot = moved(keptFocus.slot, isOfLayer: !place.hadKeptFocus)
      }
      for index in returnable.indices {
        returnable[index].slot = moved(
          returnable[index].slot, isOfLayer: index >= place.returnableCount)
      }
      for index in scopes.indices.dropLast() {
        scopes[index].slot = moved(scopes[index].slot, isOfLayer: false)
      }
    }

    /// Removes the visible nodes that share an identity with one out of sight, which came
    /// first, so Tab stops at that one, and moves every slot back past those removed before
    /// it.
    fileprivate mutating func removeShadowed() {
      let isShadowed: (RuntimeNode) -> Bool = { [scrolledAway] node in
        node.isVisible && scrolledAway.contains(node.identity)
      }
      let shadowed = nodes.indices.filter { isShadowed(nodes[$0]) }
      guard !shadowed.isEmpty else {
        return
      }
      func moved(_ slot: Int) -> Int {
        slot - shadowed.prefix { $0 < slot }.count
      }
      if let keptFocus {
        self.keptFocus?.slot = moved(keptFocus.slot)
      }
      for index in returnable.indices {
        returnable[index].slot = moved(returnable[index].slot)
      }
      for index in scopes.indices {
        scopes[index].slot = moved(scopes[index].slot)
      }
      nodes.removeAll(where: isShadowed)
      for group in groups {
        group.removeViews(where: isShadowed)
      }
      groups.removeAll(where: \.members.isEmpty)
    }

    /// Notes `node`, a view of the order, as a candidate of the surface being collected.
    fileprivate mutating func noteCandidate(
      _ node: RuntimeNode, preferring: Bool, scrolledIn: Bool
    ) {
      func note(in candidates: inout Candidates) {
        candidates.first = candidates.first ?? node
        if preferring {
          candidates.preferred = candidates.preferred ?? node
        }
        guard !scrolledIn else {
          return
        }
        candidates.firstUnscrolled = candidates.firstUnscrolled ?? node
        if preferring {
          candidates.preferredUnscrolled = candidates.preferredUnscrolled ?? node
        }
      }
      if scopes.isEmpty {
        note(in: &page)
      } else {
        note(in: &scopes[scopes.count - 1].candidates)
      }
    }
  }

  // swiftformat:sort:begin
  /// The identity focus arrived at since the graph last settled, whose focused node is sent
  /// its ``DescribedView/focusEvent`` once it draws its focus, whatever view the identity
  /// holds by then; `nil` when focus arrived nowhere or came with a press.
  private var arrival: NodeIdentity?
  /// What the focused view shows of itself when it is too large to be seen at once: its
  /// end when an arrow brought focus back from the next view of its group, or what it
  /// showed when focus went to where the user had scrolled; nothing when a press moved
  /// focus to a view that stays under it; `nil` when focus came another way, and once the
  /// user scrolls.
  var arrivalPart: RevealedPart?
  /// The last visible view, in document order, that captures input, as of the last walk
  /// over the input targets; `nil` when none does.
  private var capturer: RuntimeNode?
  /// Focus changes made outside a pass, which the next update counts in its statistics.
  private var changesSinceUpdate = 0
  /// The pane whose collapse left focus in no pane. No view takes it by default until
  /// one is given it or the pane leaves the graph; on a layer, its owner has it meanwhile.
  private var emptiedBy: NodeIdentity?
  /// What each focus group that focus was in remembers, by the group's node.
  var groupMemory: [ObjectIdentifier: FocusGroupMemory] = [:]
  /// The outermost focus groups, as of the last walk.
  var groups: [FocusGroup] = []
  /// The identity of the view that holds focus, or `nil` when none does.
  private(set) var identity: NodeIdentity?
  /// The node that holds focus, or `nil` when none does or the update just destroyed it,
  /// until the next layout finds the node that now has the focused identity.
  private(set) var node: RuntimeNode?
  /// The visible focusable nodes in document order, as of the last layout pass, the first
  /// of each identity only: those a press or default focus gives focus to.
  private(set) var order: [RuntimeNode] = []
  /// The identities in ``order`` when the user first moved a scroll port since the last
  /// walk over the input targets, which tells from them what the move brought into sight.
  private var orderBeforeUserScroll: Set<NodeIdentity> = []
  /// For each collapsed pane that held focus, the view that had it, which takes focus again
  /// when the pane opens with nothing focused; the latest last.
  private var paneReturns: [(pane: NodeIdentity, view: NodeIdentity)] = []
  /// The view that had focus in each region that ``remember(in:)`` was asked about, such
  /// as the one that last had it on each screen of a stack.
  private var regionFocus: [NodeIdentity: NodeIdentity] = [:]
  /// The region the next walk gives focus back to, and the cause it records.
  private var restoring: (region: NodeIdentity, cause: FocusChange.Cause)?
  /// The open layers that take focus, as of the last walk, the topmost last.
  private var scopes: [Scope] = []
  /// The screens of each screen stack, the top one last, as of the last walk.
  private var screenStacks: [NodeIdentity: [StackScreen]] = [:]
  /// The focusable views the user's moving a scroll port brought into the focus order,
  /// for as long as they stay in it. While nothing has focus, default focus passes over
  /// them while a port the user moved last holds them.
  private var scrolledIntoOrder: Set<NodeIdentity> = []
  /// The nodes a walk over the input targets moved focus between, which are brought up to
  /// date in place so they draw their focus in the frame that walk is for.
  private var settlingNodes: [RuntimeNode] = []
  /// Where in ``tabOrder`` the focused view would stand while it is not in it, out of sight
  /// or the owner of a shared layer that no view takes focus in, so Tab and Shift-Tab move on
  /// from it to its neighbours: the number of nodes of the order before it.
  private var slot: Int?
  /// What took the last key routed, when it was a button, a scroll view, or a view by its
  /// last resort for the key; `nil` when none of these did.
  var specialTaker: HeldKeys.Taker?
  /// The focus changes made since ``beginStep()``, oldest first.
  private(set) var stepChanges: [FocusChange] = []
  /// The focus order: the focusable nodes Tab and Shift-Tab visit and a program may focus,
  /// in document order, as of the last layout pass. It is ``order`` with the nodes only a
  /// scroll port holds out of sight.
  private(set) var tabOrder: [RuntimeNode] = []
  /// Whether the user moved a scroll port since the last walk over the input targets.
  private var userScrolledSinceWalk = false
  /// The nodes the walks over the visible described views have entered.
  private(set) var walkVisits = 0
  // swiftformat:sort:end

  /// Whether the last walk over the input targets left nodes to bring up to date.
  var hasSettlingNodes: Bool {
    !settlingNodes.isEmpty
  }

  /// The view the focus chain ends at though views hold it: the owner of the topmost layer
  /// that takes the keys from what is below it, while the owner has them, since the page
  /// around it is under the layer. `nil` when the chain goes on to the root.
  var chainEnd: RuntimeNode? {
    guard let holder = scopes.last(where: { !$0.isShared })?.holder, holder === node
    else {
      return nil
    }
    return holder
  }

  /// The root of the shared layer that has focus, in a view of it or, while none takes
  /// focus, in its owner; `nil` when focus is elsewhere.
  var focusedSharedLayer: RuntimeNode? {
    guard let node else {
      return nil
    }
    for scope in scopes.reversed() {
      guard scope.isShared else {
        return nil
      }
      if node.isWithin(scope.root) || (scope.holder === node && !isInOrder(node)) {
        return scope.root
      }
    }
    return nil
  }
}

// MARK: - Focus

extension FocusRouter {
  /// Whether a view captures input, so keys go to it alone.
  var isCapturing: Bool {
    capturer != nil
  }

  /// `place`, the view that has focus or is to have it, then the view focus goes back to
  /// from there when the layer it is in closes, and so on down the open layers.
  func waysBack(from place: NodeIdentity?) -> [NodeIdentity] {
    var view = place
    var places = [view]
    for scope in scopes.reversed() where isIn(scope, view, isOpen: false) {
      view = scope.returnTo
      places.append(view)
    }
    return places.compactMap(\.self)
  }

  /// The view focus goes back to when the layer with `root` closes, or `nil` when no layer
  /// that takes focus has that root or it remembers no view.
  func returnTarget(ofLayer root: RuntimeNode) -> NodeIdentity? {
    scopes.first { $0.root === root }?.returnTo
  }

  /// Whether the focusable view of `node` draws its focus.
  ///
  /// The focused node has focus. After the update destroyed it and before the next layout
  /// finds its successor, a node with the focused identity has it. While another view
  /// captures input, the view with focus keeps it and draws as unfocused, as no key reaches
  /// it until the capture ends.
  func drawsFocus(_ node: RuntimeNode) -> Bool {
    node.identity == identity && (self.node == nil || self.node === node)
      && (capturer == nil || capturer === node)
  }

  /// Whether `node` or a view below it has focus and draws it, as ``drawsFocus(_:)`` says.
  func isFocusWithin(_ node: RuntimeNode) -> Bool {
    guard let identity, node.identity.isPrefix(of: identity) else {
      return false
    }
    return capturer == nil || capturer === self.node
  }

  /// Lets go of `node`, which leaves the graph; the next layout finds the node that then
  /// has the focused identity.
  func forget(_ node: RuntimeNode) {
    if node === self.node {
      self.node = nil
    }
    if !paneReturns.isEmpty {
      paneReturns.removeAll { $0.pane == node.identity || $0.view == node.identity }
    }
    if emptiedBy == node.identity {
      emptiedBy = nil
    }
    for index in scopes.indices where scopes[index].emptiedBy == node.identity {
      scopes[index].emptiedBy = nil
    }
    if !regionFocus.isEmpty {
      regionFocus[node.identity] = nil
    }
    if !groupMemory.isEmpty {
      groupMemory[ObjectIdentifier(node)] = nil
    }
  }

  /// Remembers which view in `region` has focus, for when the region is shown again.
  ///
  /// While a layer has focus, that is the view in the region that focus goes back to when
  /// the layer closes; a layer that goes back to no view leaves what was remembered. A
  /// region that is destroyed is forgotten.
  func remember(in region: NodeIdentity) {
    let isInRegion = { (scope: Scope) in scope.root.identity.isPrefix(of: region) }
    let (view, isOther, _) = remaining(
      of: identity, below: scopes.count, among: scopes, isOpen: isInRegion)
    guard view != nil || !isOther else {
      return
    }
    regionFocus[region] = view.flatMap { region.isPrefix(of: $0) ? $0 : nil }
  }

  /// Asks the next walk to give focus to the view ``remember(in:)`` found in `region`, even
  /// one out of sight, else to the region's default focus.
  ///
  /// While a layer covers the region, the request waits for the layer to close. A region
  /// with no view to focus leaves focus to the rules for a view that is gone.
  func restore(in region: NodeIdentity, cause: FocusChange.Cause) {
    restoring = (region, cause)
  }

  /// Declares the pane stack at `node`, so that focus leaves a pane of it that collapsed as
  /// ``_PaneStackView`` says.
  func collectPaneStack(_ node: RuntimeNode, into targets: inout Targets) {
    targets.paneStacks.append(node)
  }

  /// Declares the screen stack at `node` and, when another screen is on top than at the
  /// last walk, moves focus with it as ``_ScreenStackView`` says.
  ///
  /// The walk declares a stack before it enters its screens, so that a view the top screen
  /// goes back to is collected though it is out of sight. Of two stacks that change at once,
  /// the one with focus moves it.
  func collectScreenStack(_ node: RuntimeNode, into targets: inout Targets) {
    var screens: [StackScreen] = []
    Self.collectScreens(below: node, into: &screens)
    targets.screenStacks[node.identity] = screens
    guard let former = screenStacks[node.identity], former != screens else {
      return
    }
    targets.poppedScreens += former.filter { !screens.contains($0) }.map(\.identity)
    guard let top = screens.last, former.last != top else {
      return
    }
    // Another screen than the one a collapse left without focus takes it by default.
    let isLeftBehind = { (pane: NodeIdentity) in
      node.identity.isPrefix(of: pane) && !top.identity.isPrefix(of: pane)
    }
    if emptiedBy.map(isLeftBehind) == true {
      emptiedBy = nil
    }
    for index in scopes.indices where scopes[index].emptiedBy.map(isLeftBehind) == true {
      scopes[index].emptiedBy = nil
    }
    if let pending = restoring?.region, !node.identity.isPrefix(of: pending),
      identity.map(node.identity.isPrefix) != true
    {
      return
    }
    restore(
      in: top.identity, cause: former.contains(top) ? .screenReturned : .screenShown)
  }

  /// Whether `node` is a focusable view that shows, so a press gives it focus.
  func isInOrder(_ node: RuntimeNode) -> Bool {
    guard (node.view as? any DescribedView)?.isFocusable == true else {
      return false
    }
    return order.contains { $0 === node }
  }

  /// Gives focus to the view in the focus order `identity` names, as
  /// ``ViewGraph/focus(_:)`` says, and answers whether it has focus now.
  func focus(_ identity: NodeIdentity) -> Bool {
    let named: (RuntimeNode) -> Bool = { $0.identity == identity }
    guard let node = order.first(where: named) ?? tabOrder.first(where: named) else {
      return false
    }
    move(to: node, cause: .programmatic)
    return true
  }

  /// Moves focus to the ``stop(_:)`` that way. With no view in the order, focus stays as it
  /// is.
  func advance(_ direction: FocusDirection, cause: FocusChange.Cause) {
    if let next = stop(direction) {
      let entersInPlace = entersInPlace(next)
      move(to: next, cause: cause)
      if entersInPlace {
        arrivalPart = .shown
      }
    }
  }

  /// The view one place along the focus order, wrapping: forward from the last view is
  /// the first, and backward from the first the last. With nothing focused, forward takes
  /// the first view that shows and backward the last that does; when none shows, the
  /// first after what is in sight and the last before it. From a focused view that is not
  /// in the order, it is the view after or before the place where that one stands. A
  /// focus group is one place of the order, as ``stop(_:among:focused:slot:)`` says.
  /// `nil` with no view in the order.
  private func stop(_ direction: FocusDirection) -> RuntimeNode? {
    let stops = identity == nil && !order.isEmpty ? order : tabOrder
    guard !stops.isEmpty else {
      return nil
    }
    // The views before and after the focused one, found by identity, which a view out of
    // sight shares with its duplicates. A focused view outside the order stands between the
    // views around its slot, and with nothing focused the order wraps from what is in
    // sight.
    let focused = identity.flatMap { identity in
      stops.firstIndex { $0.identity == identity }
    }
    let place =
      focused ?? slot
      ?? (order.isEmpty ? stops.firstIndex { $0.isPastSight } ?? stops.count : 0)
    guard groups.isEmpty else {
      return stop(direction, among: stops, focused: focused, slot: place)
    }
    let (before, after) = (place - 1, focused == nil ? place : place + 1)
    let next =
      switch direction {
      case .forward: after % stops.count
      case .backward: (before + stops.count) % stops.count
      }
    return stops[next]
  }

  /// Moves focus to `node`, unless it is already there; the change counts in the next
  /// update's statistics.
  func move(to node: RuntimeNode, cause: FocusChange.Cause) {
    if changeFocus(to: node, cause: cause) {
      changesSinceUpdate += 1
    }
  }

  /// Moves focus to `node`, a stop the program named, after a walk, and leaves the nodes it
  /// moves between to be brought up to date.
  func place(_ node: RuntimeNode) {
    if let previous = self.node {
      settlingNodes.append(previous)
    }
    settlingNodes.append(node)
    move(to: node, cause: .programmatic)
  }

  /// Moves focus to `node` and records the change, unless focus is already there, and
  /// answers whether it moved.
  ///
  /// The nodes that lose and gain focus, and their ancestors, are marked so the next
  /// update reconciles them and their bodies read the new ``EnvironmentValues/isFocused``.
  private func changeFocus(to node: RuntimeNode?, cause: FocusChange.Cause) -> Bool {
    guard node?.identity != identity else {
      return false
    }
    Self.markNeedsFocusUpdate(self.node)
    Self.markNeedsFocusUpdate(node)
    stepChanges.append(FocusChange(from: identity, to: node?.identity, cause: cause))
    identity = node?.identity
    self.node = node
    slot = nil
    arrivalPart = nil
    if node != nil {
      emptiedBy = nil
    }
    arrival = cause == .click ? nil : node?.identity
    rememberInGroups()
    rememberOnScreens()
    return true
  }

  /// Notes the focused view on each screen that holds it, for the way back to the screen.
  private func rememberOnScreens() {
    guard let identity else {
      return
    }
    for screens in screenStacks.values {
      for screen in screens where screen.identity.isPrefix(of: identity) {
        remember(in: screen.identity)
      }
    }
  }

  /// Marks the focused view, and no view around it, to be brought up to date in place, so
  /// it draws whether it has focus as the capture just found says.
  private func settleFocusDrawing() {
    guard let node else {
      return
    }
    node.needsFocusUpdate = true
    settlingNodes.append(node)
  }

  /// Starts a step: forgets the focus changes the previous step made.
  func beginStep() {
    stepChanges.removeAll(keepingCapacity: true)
  }

  /// The number of focus changes made outside a pass since this was last asked.
  func takeChangesSinceUpdate() -> Int {
    defer {
      changesSinceUpdate = 0
    }
    return changesSinceUpdate
  }

  /// The nodes to bring up to date in place so they draw their focus, in no order, which
  /// are then no longer kept.
  func takeSettlingNodes() -> [RuntimeNode] {
    var nodes: [RuntimeNode] = []
    swap(&nodes, &settlingNodes)
    return nodes
  }

  /// The focused view that focus arrived at and the ``DescribedView/focusEvent`` it is owed,
  /// once: `nil` when none is owed.
  ///
  /// While another view captures input the arrival waits for the capture to end, as the
  /// focused view draws as unfocused until then. An arrival at a view that lost focus
  /// again, or sends no event, sends nothing.
  func takeArrival() -> (
    node: RuntimeNode, view: any DescribedView, event: DescribedEvent
  )? {
    guard let arrived = arrival, let node, capturer == nil || capturer === node else {
      return nil
    }
    arrival = nil
    guard arrived == identity, let view = node.view as? any DescribedView,
      view.isFocusable, let event = view.focusEvent
    else {
      return nil
    }
    return (node, view, event)
  }

  /// Forgets that focus arrived at `node`, which has just sent the program an event of its
  /// own: the ``DescribedView/focusEvent`` would come from the value that event outdated.
  func dropArrival(at node: RuntimeNode) {
    if node === self.node {
      arrival = nil
    }
  }

  /// Records that the user moved the scroll port of `node`, and keeps the focus order as
  /// it stood before the first such move since the last walk over the input targets.
  func noteUserScroll(of node: RuntimeNode) {
    node.isScrolledByUser = true
    arrivalPart = nil
    if !userScrolledSinceWalk {
      userScrolledSinceWalk = true
      orderBeforeUserScroll = Set(order.lazy.map(\.identity))
    }
  }
}

extension FocusRouter {
  /// Appends the screens nearest below `node`, in document order.
  private static func collectScreens(
    below node: RuntimeNode, into screens: inout [StackScreen]
  ) {
    for child in node.children {
      if child.view is any _ScreenView {
        screens.append(StackScreen(node: child))
      } else {
        collectScreens(below: child, into: &screens)
      }
    }
  }

  /// Marks `node` and its ancestors so the next update reconciles them.
  private static func markNeedsFocusUpdate(_ node: RuntimeNode?) {
    var marked = node
    while let current = marked, !current.needsFocusUpdate {
      current.needsFocusUpdate = true
      marked = current.parent
    }
  }
}

// MARK: - Collecting the input targets

extension FocusRouter {
  /// Collects `node`, whose `view` is visible and not inert, into `targets`: its place in
  /// ``Targets/nodes`` when `isFocusable`, and whether it captures input.
  ///
  /// `preferring` says whether it prefers default focus, and `userScrolled` whether a scroll
  /// port above it was moved by the user last, which keeps default focus off it when that
  /// move brought it into the focus order.
  func collect(
    _ node: RuntimeNode, _ view: any DescribedView, isFocusable: Bool, preferring: Bool,
    userScrolled: Bool, into targets: inout Targets
  ) {
    if isFocusable, targets.identities.insert(node.identity).inserted {
      targets.nodes.append(node)
      targets.openGroups.last?.members.append(.view(node))
      if userScrolled, userScrolledSinceWalk,
        !orderBeforeUserScroll.contains(node.identity)
      {
        scrolledIntoOrder.insert(node.identity)
      }
      targets.noteCandidate(
        node, preferring: preferring,
        scrolledIn: userScrolled && scrolledIntoOrder.contains(node.identity))
      if let restoring, preferring, targets.preferredInRegion == nil,
        restoring.region.isPrefix(of: node.identity)
      {
        targets.preferredInRegion = node
      }
    }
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
  }

  /// Collects `node`, which is out of sight and not inert, into `targets` when it is still
  /// focusable: the focused node, so it keeps focus, one focus may go back to, and, when
  /// `isScrolledAway` says only a scroll port holds it out of sight, its place in the focus
  /// order.
  func collectUnseen(
    _ node: RuntimeNode, isScrolledAway: Bool, into targets: inout Targets
  ) {
    // Most of what is out of sight is the text of a long list, which takes no focus.
    guard node.describedView?.isFocusable == true else {
      return
    }
    let isFocused = targets.keptFocus == nil && node.identity == identity
    let isReturnable = mayReturn(to: node.identity)
    guard isFocused || isReturnable || isScrolledAway else {
      return
    }
    let slot = targets.nodes.count
    if isFocused {
      targets.keptFocus = (node, slot)
    }
    if isReturnable {
      targets.returnable.append((node, slot))
    }
    if isScrolledAway, !targets.identities.contains(node.identity),
      targets.scrolledAway.insert(node.identity).inserted
    {
      targets.nodes.append(node)
      targets.openGroups.last?.members.append(.view(node))
    }
  }

  /// Whether a layer that closes, or the region being restored, may give focus back to
  /// `view`.
  private func mayReturn(to view: NodeIdentity) -> Bool {
    if let restoring, regionFocus[restoring.region] == view {
      return true
    }
    return scopes.contains { $0.returnTo == view }
      || paneReturns.contains { $0.view == view }
  }

  /// Takes `targets`, what a walk over the input targets collected, as the focus order and
  /// the capturing view; then, when no view has focus or the focused view neither shows nor
  /// is kept out of sight, gives focus to the view that has it by default, or to none when
  /// no view shows or `placingDefault` is `false`. Answers whether focus changed.
  ///
  /// When a layer that takes focus opened, focus moves into it; when the one focus was in
  /// closed, focus goes back to the view that one remembers. The owner of a layer has focus
  /// while no view in the layer takes it. Focus that is lost goes to the default of the
  /// surface it was on, or, when the pane that held it collapsed, as ``_PaneStackView``
  /// says; focus lost by a view of a focus group goes to the nearest view of the group.
  ///
  /// `names` knows the views the program's focus values name, which come before the default
  /// of a surface; `nil` when no view has a name.
  func adopt(
    _ targets: Targets, placingDefault: Bool, names: FocusValueSettler? = nil
  ) -> Bool {
    var targets = targets
    targets.endScope()
    order = targets.nodes
    if !targets.scrolledAway.isEmpty {
      order.removeAll { !$0.isVisible }
      targets.removeShadowed()
    }
    tabOrder = targets.nodes
    screenStacks = targets.screenStacks
    let standIns = adoptGroups(targets.groups)
    userScrolledSinceWalk = false
    orderBeforeUserScroll.removeAll(keepingCapacity: true)
    scrolledIntoOrder.formIntersection(targets.identities)
    // Whether the focused view draws its focus depends on the capture.
    let captureChanged = capturer !== targets.capturer
    let releasing = targets.capturer == nil ? capturer : nil
    defer {
      if captureChanged {
        settleFocusDrawing()
      }
      // Focus returns to the focused view when the view that captured input goes.
      if let releasing, arrival == nil, let node, node !== releasing {
        arrival = node.identity
      }
    }
    capturer = targets.capturer
    slot = nil

    let scopeChange = adoptScopes(targets.scopes)
    dropReturns(into: targets.poppedScreens)
    let reopened = placingDefault ? takeReopened(in: targets) : nil
    if placingDefault, let restored = takeRestored(from: targets, names: names) {
      return settle(on: restored.view, cause: restored.cause, in: targets)
    }
    if let scopeChange {
      let placed: RuntimeNode?
      let cause: FocusChange.Cause
      switch scopeChange {
      case .closed(let returnTo, let vacancy):
        let surface = surface(of: returnTo)
        // A view the program named while the layer was open.
        let requested =
          placingDefault
          ? names?.requested(among: tabOrder.filter { self.surface(of: $0) == surface })
          : nil
        if requested == nil, placingDefault, let returnTo,
          let collapsed = collapsedPane(holding: returnTo, in: targets)
        {
          return leave(returnTo, in: collapsed, preferring: reopened, targets)
        }
        // With no view to go back to, one that a pane opening again gives back.
        if requested == nil, returnTo == nil || vacancy != nil, let reopened,
          self.surface(of: reopened) == surface
        {
          return settle(on: reopened, cause: .paneReopened, in: targets)
        }
        // A layer that closes leaves a collapse's lack of focus as it found it.
        if requested == nil, placingDefault, let vacancy {
          let changed = settle(
            on: returnTo.flatMap { find($0, in: targets) }
              ?? surface.map { scopes[$0].holder },
            cause: .layerClosed, in: targets)
          emptiedBy = vacancy
          return changed
        }
        placed =
          requested ?? returnTo.flatMap { find($0, in: targets) }
          ?? defaultFocus(
            of: surface, in: targets, standIn: returnTo.flatMap { standIns[$0] },
            names: names)
        cause = requested == nil ? .layerClosed : .programmatic
      case .opened:
        cause = .layerOpened
        // A layer that says so, with nothing to focus, leaves focus below it.
        var surface = scopes.indices.last
        if let top = surface, targets.scopes[top].leavesFocus,
          targets.scopes[top].candidates.first == nil
        {
          if let identity, let current = order.first(where: { $0.identity == identity }) {
            placed = current
            break
          }
          surface = scopes.lastIndex { !$0.isShared }
        }
        placed = defaultFocus(of: surface, in: targets, names: names)
      }
      return settle(on: placingDefault ? placed : nil, cause: cause, in: targets)
    }

    if let identity, let found = order.first(where: { $0.identity == identity }) {
      node = found
      return false
    }
    if let kept = targets.keptFocus {
      node = kept.node
      slot = kept.slot
      return false
    }
    if placingDefault, let identity,
      let collapsed = collapsedPane(holding: identity, in: targets)
    {
      return leave(identity, in: collapsed, preferring: reopened, targets)
    }
    // While no view has focus, or only a layer's owner has the layer's keys, a view the
    // user scrolled into sight takes it only from Tab or a click; when the focused view
    // goes, focus returns to the view that has it by default. A pane that opens again
    // gives its view back, also from the owner of the layer the pane is in.
    let holder = scopes.last { $0.holder.identity == identity }?.holder
    if let reopened, holder == nil || surface(of: reopened) == surface(of: identity) {
      return settle(on: reopened, cause: .paneReopened, in: targets)
    }
    let isUnplaced = identity == nil || holder != nil
    let placed: RuntimeNode? =
      if !placingDefault {
        nil
      } else if emptiedBy == nil {
        defaultFocus(
          of: surface(of: identity), in: targets, passingScrolled: isUnplaced,
          standIn: identity.flatMap { standIns[$0] }, names: names)
      } else {
        holder
      }
    return settle(on: placed, cause: isUnplaced ? .defaultFocus : .removed, in: targets)
  }

  /// The pane out of sight that holds `view`, of the outermost stack of `targets` with one,
  /// and that stack; `nil` when no collapsed pane holds it.
  private func collapsedPane(
    holding view: NodeIdentity, in targets: Targets
  ) -> (stack: RuntimeNode, pane: RuntimeNode)? {
    for stack in targets.paneStacks {
      for pane in stack.children
      where pane.identity.isPrefix(of: view)
        && (pane.view as? any _PaneView)?.isCollapsed == true
      {
        return (stack, pane)
      }
    }
    return nil
  }

  /// Keeps `view`, which had focus in the collapsed pane, to give it back when that pane
  /// opens, and gives focus to the next pane of the stack that shows, else the one before:
  /// to `reopened` when that pane holds it, else to its first view. With neither, the owner
  /// of the layer the stack is in has focus, and on the page no view. Answers whether focus
  /// changed.
  private func leave(
    _ view: NodeIdentity, in collapsed: (stack: RuntimeNode, pane: RuntimeNode),
    preferring reopened: RuntimeNode?, _ targets: Targets
  ) -> Bool {
    let (stack, pane) = collapsed
    paneReturns.removeAll { $0.pane == pane.identity }
    paneReturns.append((pane.identity, view))
    var next: RuntimeNode?
    var previous: RuntimeNode?
    var isPast = false
    for sibling in stack.children {
      if sibling === pane {
        isPast = true
      } else if (sibling.view as? any _PaneView)?.isCollapsed == false {
        if !isPast {
          previous = sibling
        } else {
          next = sibling
          break
        }
      }
    }
    let stop = { (shown: RuntimeNode) -> RuntimeNode? in
      if let reopened, shown.identity.isPrefix(of: reopened.identity) {
        return reopened
      }
      return self.firstStop(in: shown)
    }
    let reached = next.flatMap(stop) ?? previous.flatMap(stop)
    // With no view of a pane to take it, the owner of the layer the stack is in has it.
    let changed = settle(
      on: reached ?? surface(of: view).map { scopes[$0].holder },
      cause: reached != nil && reached === reopened ? .paneReopened : .paneCollapsed,
      in: targets)
    if reached == nil {
      emptiedBy = pane.identity
    }
    return changed
  }

  /// The first view that `node` holds in the focus order, one that shows before one
  /// scrolled out of sight, and none of the dividers of a pane stack in it.
  private func firstStop(in node: RuntimeNode) -> RuntimeNode? {
    let isHeld = { (stop: RuntimeNode) in
      node.identity.isPrefix(of: stop.identity) && stop.parent?.isPaneStack != true
    }
    return order.first(where: isHeld) ?? tabOrder.first(where: isHeld)
  }

  /// Forgets the views kept for panes of `targets` that are open again, and answers the
  /// latest of those that still takes focus.
  ///
  /// A view that another collapsed pane, inside the one that opened, still holds out of
  /// sight is kept for that pane, and one for a pane under a layer that takes the keys
  /// until the layer closes.
  private func takeReopened(in targets: Targets) -> RuntimeNode? {
    let cover = scopes.last { !$0.isShared }?.root.identity
    var reopened: RuntimeNode?
    for index in paneReturns.indices.reversed() {
      let (pane, view) = paneReturns[index]
      let isOpen = targets.paneStacks.contains { stack in
        stack.children.contains {
          $0.identity == pane && ($0.view as? any _PaneView)?.isCollapsed == false
        }
      }
      guard isOpen, cover?.isPrefix(of: pane) ?? true else {
        continue
      }
      if let inner = collapsedPane(holding: view, in: targets) {
        paneReturns[index].pane = inner.pane.identity
        continue
      }
      paneReturns.remove(at: index)
      reopened = reopened ?? find(view, in: targets)
    }
    return reopened
  }

  /// Which of ``scopes`` the view `identity` names is in, or has the keys of as its owner:
  /// `nil` for the page, and the topmost one for no view.
  private func surface(of identity: NodeIdentity?) -> Int? {
    guard let identity else {
      return scopes.indices.last
    }
    return scopes.lastIndex { scope in
      !scope.isShared || scope.root.identity.isPrefix(of: identity)
        || scope.holder.identity == identity
    }
  }

  /// Which of ``scopes`` holds `node`, `nil` for one on the page.
  private func surface(of node: RuntimeNode) -> Int? {
    scopes.lastIndex { $0.root.identity.isPrefix(of: node.identity) }
  }

  /// The view of the scope at `index`, or of the page, that has focus by default, else the
  /// scope's owner; for the page, with none of its own, the first of the focus order, else
  /// the owner of the topmost scope, so that an open layer keeps its keys. With
  /// `passingScrolled` a view the user scrolled into sight is passed over. A view of the
  /// surface that `names` says the program names comes before all of them, and then
  /// `standIn`, the neighbor in a focus group of the view that lost focus.
  private func defaultFocus(
    of index: Int?, in targets: Targets, passingScrolled: Bool = false,
    standIn: RuntimeNode? = nil, names: FocusValueSettler?
  ) -> RuntimeNode? {
    if let names {
      let isOnSurface = { (node: RuntimeNode) in self.surface(of: node) == index }
      if let named = names.named(among: tabOrder.filter(isOnSurface), where: isOnSurface)
      {
        return named
      }
    }
    if let standIn {
      return standIn
    }
    let candidates = index.map { targets.scopes[$0].candidates } ?? targets.page
    let view =
      passingScrolled
      ? candidates.preferredUnscrolled ?? candidates.firstUnscrolled
      : candidates.preferred ?? candidates.first
    if let view {
      return view
    }
    if let index {
      return scopes[index].holder
    }
    return (passingScrolled ? nil : order.first) ?? scopes.last?.holder
  }

  /// Moves focus to `placed` during a walk, leaving the nodes it moves between to be
  /// brought up to date, and answers whether it moved.
  private func settle(
    on placed: RuntimeNode?, cause: FocusChange.Cause, in targets: Targets
  ) -> Bool {
    defer {
      if let placed {
        slot =
          targets.returnable.first { $0.node === placed }?.slot
          ?? targets.scopes.last { $0.isShared && $0.holder === placed }?.slot
      }
    }
    guard placed?.identity != identity else {
      node = placed
      return false
    }
    // A view built again with the focused identity drew itself as focused, and must be
    // told that it is not.
    if let previous = node ?? order.first(where: { $0.identity == identity }) {
      node = previous
      settlingNodes.append(previous)
    }
    if let placed {
      settlingNodes.append(placed)
    }
    return changeFocus(to: placed, cause: cause)
  }

  /// The view `identity` names that focus can go back to, in sight or not.
  private func find(_ identity: NodeIdentity, in targets: Targets) -> RuntimeNode? {
    order.first { $0.identity == identity }
      ?? targets.returnable.first { $0.node.identity == identity }?.node
  }

  /// Takes `declared`, the open layers one walk met, as the scopes, and answers what their
  /// difference from the last walk's asks of focus: `nil` when it stays where it is.
  ///
  /// A view that a layer that closed had focus in, which another layer remembers or which
  /// has focus now, gives way to the view the closed layer remembers. A new layer under an
  /// open one that takes the keys, as one is when an inert view over it takes input again,
  /// or a covered screen's when the screen is shown, remembers what that one does; any
  /// other remembers the view that then has focus.
  private func adoptScopes(_ declared: [Targets.DeclaredScope]) -> ScopeChange? {
    guard
      !scopes.elementsEqual(
        declared, by: { $0.root === $1.root && $0.isShared == $1.isShared })
    else {
      return nil
    }
    let former = scopes
    let isOpen = { (scope: Scope) in declared.contains { $0.root === scope.root } }
    // No view being in every layer, a layer that closes would give back its own where a
    // collapse has left focus on none since the layer opened.
    let focused =
      identity == nil && emptiedBy != nil
      ? (view: nil, isOther: false, emptiedBy: nil)
      : remaining(of: identity, below: former.count, among: former, isOpen: isOpen)
    func kept(_ root: RuntimeNode) -> Int? {
      former.firstIndex { $0.root === root }
    }
    scopes = declared.indices.map { position in
      let scope = declared[position]
      let index =
        kept(scope.root)
        ?? declared[position...].lazy.filter { !$0.isShared }
        .compactMap { kept($0.root) }.first
      var returnTo = focused.view
      var vacancy = focused.isOther ? focused.emptiedBy : emptiedBy
      if let index {
        let below = remaining(
          of: former[index].returnTo, below: index, among: former, isOpen: isOpen)
        returnTo = below.view
        vacancy = below.isOther ? below.emptiedBy : former[index].emptiedBy
      }
      return Scope(
        root: scope.root, holder: scope.holder, isShared: scope.isShared,
        returnTo: returnTo, emptiedBy: vacancy)
    }
    if let top = scopes.last?.root, !former.contains(where: { $0.root === top }) {
      return .opened
    }
    return focused.isOther
      ? .closed(returnTo: focused.view, emptiedBy: focused.emptiedBy) : nil
  }

  /// Leaves no layer to give focus back to a view of `screens`, which have gone.
  private func dropReturns(into screens: [NodeIdentity]) {
    guard !screens.isEmpty else {
      return
    }
    for index in scopes.indices {
      if let view = scopes[index].returnTo,
        screens.contains(where: { $0.isPrefix(of: view) })
      {
        scopes[index].returnTo = nil
      }
    }
  }

  /// The view that stands for `view`, which had focus above the first `count` of `former`,
  /// once those of them that are not `isOpen` have closed, whether it is another, and the
  /// lowest of those closed layers' ``Scope/emptiedBy``, which then holds.
  ///
  /// From the topmost down, each closed layer that `view` was in gives the view it
  /// remembers in its place. A view above a layer that takes the keys was in that layer; a
  /// view above a shared one may be elsewhere, and then stays. A layer that is still open
  /// and that `view` is in, or whose owner it is, keeps it, whatever closed below.
  private func remaining(
    of view: NodeIdentity?, below count: Int, among former: [Scope],
    isOpen: (Scope) -> Bool
  ) -> (view: NodeIdentity?, isOther: Bool, emptiedBy: NodeIdentity?) {
    var view = view
    var isOther = false
    var vacancy: NodeIdentity?
    for scope in former[..<count].reversed() {
      let isOpen = isOpen(scope)
      guard isIn(scope, view, isOpen: isOpen) else {
        continue
      }
      if isOpen {
        break
      }
      view = scope.returnTo
      isOther = true
      vacancy = scope.emptiedBy
    }
    return (view, isOther, vacancy)
  }

  /// Whether `view`, which has focus above the layer of `scope`, is in the layer or has its
  /// keys as its owner. No view is in every layer. While the layer `isOpen` its owner has
  /// its keys even when the owner is in the focus order.
  private func isIn(_ scope: Scope, _ view: NodeIdentity?, isOpen: Bool) -> Bool {
    guard let view else {
      return true
    }
    return !scope.isShared || scope.root.identity.isPrefix(of: view)
      || (scope.holder.identity == view
        && (isOpen || !order.contains { $0.identity == view }))
  }

  /// The view the region being restored gives focus to, once no layer covers the region.
  private func takeRestored(
    from targets: Targets, names: FocusValueSettler?
  ) -> (view: RuntimeNode, cause: FocusChange.Cause)? {
    guard let restoring,
      scopes.last(where: { !$0.isShared })?.root.identity.isPrefix(of: restoring.region)
        ?? true
    else {
      return nil
    }
    self.restoring = nil
    let remembered = regionFocus.removeValue(forKey: restoring.region)
    let isInRegion = { (node: RuntimeNode) in
      restoring.region.isPrefix(of: node.identity)
    }
    let stops = names == nil ? [] : tabOrder.filter(isInRegion)
    if let requested = names?.requested(among: stops) {
      return (requested, .programmatic)
    }
    let view =
      remembered.flatMap { find($0, in: targets) }
      ?? names?.named(among: stops, where: isInRegion)
      ?? targets.preferredInRegion ?? order.first(where: isInRegion)
    return view.map { ($0, restoring.cause) }
  }
}

// MARK: - Key routing

extension FocusRouter {
  /// Whether the node with focus is a layer's owner that takes none itself, so that no
  /// view of the layer has focus.
  private var isHeldByOwner: Bool {
    (node?.view as? any DescribedView)?.isFocusable == false
  }

  /// Whether `view`, which is off the focus chain and declares a key, may take one that
  /// repeats the press `taker` took, or any when `taker` is `nil`: the same view may, and
  /// from one button a held key goes on to the next.
  private static func mayTake(
    _ node: RuntimeNode, _ view: any DescribedView, repeatsPressOf taker: HeldKeys.Taker?
  ) -> Bool {
    switch taker {
    case nil: true
    case .button: view.keepsKeysWhileScrolledAway
    case .view(let identity): identity == node.identity
    case .fallback, .nobody, .once, .other, .scrollView: false
    }
  }

  /// Adds `node` to `path` and hands `view`, its view, the event it has for `event`;
  /// answers the record of it when the view takes it.
  private static func offer(
    _ sent: DescribedEvent?, of event: InputEvent, to node: RuntimeNode, _ view: any View,
    at stage: DispatchStage, path: inout [NodeIdentity], declined: inout Declined?,
    receive: EventReceiver
  ) -> DispatchRecord? {
    path.append(node.identity)
    guard let sent else {
      return nil
    }
    let disposition: EventDisposition
    if stage == .program, let program = view as? any _ProgramKeyView {
      disposition = program.receive(sent)
    } else if let described = view as? any DescribedView {
      disposition = receive(sent, node, described)
    } else {
      disposition = .ignored
    }
    guard disposition == .handled else {
      // The program's keys are not handed down, and what an owner makes of the event that
      // closes its layer is not that layer's to hand it.
      if declined == nil, stage != .program, stage != .layer {
        declined = (sent, node)
      }
      return nil
    }
    return DispatchRecord(
      event: event, disposition: .handled, handler: node.identity, stage: stage,
      describedEvent: sent, path: path)
  }

  /// Offers `event`, a key, which is then `key` too, or a paste, to the views of `reach`,
  /// handing it to each with `receive`, and records what became of it.
  ///
  /// A view that captures input gets every paste, and every key but Ctrl-C, and ends the
  /// routing whether or not it takes it. Otherwise a companion layer is offered its keys,
  /// as ``forEachCompanionCandidate(of:in:leave:_:)`` says, and then Tab and Shift-Tab
  /// move focus while the focus order holds a view. Anything else goes to the views in
  /// the order of ``forEachRouteCandidate(of:key:chain:in:leave:move:_:)``, a paste only
  /// along the focus chain, until one takes it.
  ///
  /// As the routing leaves a surface, `handDown` is given the first event a view of it
  /// declined, so that the owner of a layer takes what its layer did not before a view
  /// outside the layer is offered the key.
  func route(
    _ event: InputEvent, key: Key?, in reach: KeyReach, receive: EventReceiver,
    handDown: LayerHandDown
  ) -> DispatchRecord {
    specialTaker = nil
    let key = key.map { offeredSpelling(of: $0, in: reach) }
    // A view reads the spelling offered; the record keeps the event as it came.
    let offered = key.map(InputEvent.key) ?? event
    if key.map({ !Self.isReservedFromCapture($0) }) ?? true, let capturer,
      let view = capturer.view as? any DescribedView
    {
      let sent = Self.sentEvent(
        of: view, for: offered, key, repeatsPressOf: reach.taker)
      if let event = sent.event {
        _ = receive(event, capturer, view)
      }
      if sent.actsOnce {
        specialTaker = .once
      }
      return DispatchRecord(
        event: event, disposition: .handled, handler: capturer.identity,
        stage: .inputCapture, describedEvent: sent.event, path: [capturer.identity])
    }

    // Both closures are written out: a function they shared would put what it captures on
    // the heap for every key.
    var path: [NodeIdentity] = []
    var taken: DispatchRecord?
    var declined: Declined?
    /// Hands down what the surface being left declined, and answers whether the routing
    /// goes on, which it does not when a layer's owner took it.
    func leaveSurface() -> Bool {
      guard let pending = declined else {
        return true
      }
      declined = nil
      guard let owner = handDown(pending.event, pending.node, &path, {}) else {
        return true
      }
      // The owner does what a view of its layer asked for, as often as that view says.
      // The view that asked is the one that repeats are offered to.
      if let key, let view = pending.node.view as? any DescribedView {
        let actsOnce = Self.declaration(of: view, for: key)?.actsOnce == true
        specialTaker = actsOnce ? .once : .view(pending.node.identity)
      }
      taken = DispatchRecord(
        event: event, disposition: .handled, handler: owner.identity, stage: .layer,
        describedEvent: pending.event, path: path)
      return false
    }
    if let key {
      for companion in reach.companions {
        _ = forEachCompanionCandidate(
          of: key, in: companion, taker: reach.taker, leave: leaveSurface
        ) { node, view, sent, stage in
          taken = Self.offer(
            sent, of: event, to: node, view, at: stage, path: &path, declined: &declined,
            receive: receive)
          // The owner is offered the layer's keys when no view in the layer takes focus.
          // It is in the surface below, so what it declines is not the layer's.
          if node === companion.closing.owner {
            declined = nil
          }
          return taken == nil
        }
        if let taken {
          return taken
        }
        // Escape is the topmost layer's alone.
        if Self.closesLayer(key) {
          break
        }
      }
    }
    if let key, !tabOrder.isEmpty, let direction = Self.focusDirection(of: key) {
      advance(direction, cause: .tab)
      return DispatchRecord(
        event: event, disposition: .handled, stage: .focusMove, path: path)
    }
    forEachRouteCandidate(
      of: offered, key: key, chain: focusChain(), in: reach, leave: leaveSurface,
      move: { step in
        taken = take(step, for: event, path: path)
        return false
      },
      { node, view, sent, stage in
        taken = Self.offer(
          sent, of: event, to: node, view, at: stage, path: &path, declined: &declined,
          receive: receive)
        return taken == nil
      })
    return taken ?? DispatchRecord(event: event, disposition: .ignored, path: path)
  }

  /// What took the key of `record`, the last one routed.
  func taker(of record: DispatchRecord) -> HeldKeys.Taker {
    specialTaker ?? record.handler.map { .view($0) } ?? .other
  }

  /// Where routing would offer `key` among the views of `reach`, in the order it offers it,
  /// without offering it, as ``ViewGraph/keyOffers(for:)`` says.
  func keyOffers(for key: Key, in reach: KeyReach) -> [KeyOffer] {
    offers(of: offeredSpelling(of: key, in: reach), in: reach)
  }

  /// The key routing offers for `key`: itself while a view takes it, else the key it stands
  /// for, as ``Key/standard`` says, spelled as ``underscoreSpelling(of:in:)`` says.
  private func offeredSpelling(of key: Key, in reach: KeyReach) -> Key {
    let standard = key.standard
    if standard != key, isTaken(key, in: reach) {
      return key
    }
    return underscoreSpelling(of: standard, in: reach)
  }

  /// `key` itself, but for Ctrl with `-` whose shifted character the terminal does not
  /// report, which is Ctrl-`_` too.
  ///
  /// `_` is Shift and `-` on a US layout, and the legacy encoding sends one byte for
  /// Ctrl with either. The spelling the Shift held says is offered when a view takes it,
  /// and the other when none does: without Shift, a view that declares Ctrl-`-` keeps it
  /// from one that declares Ctrl-`_`.
  private func underscoreSpelling(of key: Key, in reach: KeyReach) -> Key {
    guard key.code == .character("-"), key.shiftedCode == nil,
      key.modifiers.subtracting([.capsLock, .numLock, .shift]) == .control
    else {
      return key
    }
    let underscore = Key(code: .character("_"), modifiers: key.modifiers, kind: key.kind)
    let isShifted = key.modifiers.contains(.shift)
    let (first, second) = isShifted ? (underscore, key) : (key, underscore)
    return isTaken(first, in: reach) ? first : second
  }

  /// Whether the first view routing would offer `key` waits for a pause before taking it
  /// (``KeyDeclaration/waitsForPause``).
  func waitsForPause(_ key: Key, in reach: KeyReach) -> Bool {
    var first: (any View)?
    _ = offers(of: key, in: reach) { first = first ?? $0 }
    guard let view = first as? any DescribedView else {
      return false
    }
    return Self.declaration(of: view, for: key)?.waitsForPause == true
  }

  /// Whether a view takes `key`: the capturing view while there is one, else any view
  /// routing offers it to.
  private func isTaken(_ key: Key, in reach: KeyReach) -> Bool {
    if let view = capturer?.view as? any DescribedView {
      return view.describedEvent(for: .key(key)) != nil
        || Self.declaration(of: view, for: key) != nil
    }
    return !offers(of: key, in: reach).isEmpty
  }

  /// ``keyOffers(for:in:)`` for the key as it is spelled.
  private func offers(
    of key: Key, in reach: KeyReach, visiting visit: (any View) -> Void = { _ in }
  ) -> [KeyOffer] {
    if !Self.isReservedFromCapture(key), let capturer {
      visit(capturer.view)
      return [KeyOffer(node: capturer.identity, stage: .inputCapture)]
    }
    var offers: [KeyOffer] = []
    func note(
      _ node: RuntimeNode, _ view: any View, _ sent: DescribedEvent?,
      _ stage: DispatchStage
    ) -> Bool {
      if sent != nil {
        visit(view)
        offers.append(KeyOffer(node: node.identity, stage: stage))
      }
      return true
    }
    for companion in reach.companions {
      _ = forEachCompanionCandidate(
        of: key, in: companion, taker: reach.taker, leave: { true }, note)
      if Self.closesLayer(key) {
        break
      }
    }
    if !tabOrder.isEmpty, Self.focusDirection(of: key) != nil {
      offers.append(KeyOffer(node: nil, stage: .focusMove))
      return offers
    }
    forEachRouteCandidate(
      of: .key(key), key: key, chain: focusChain(), in: reach, leave: { true },
      move: { step in
        offers.append(
          step.scroll.map {
            KeyOffer(node: Self.standIn(for: $0.node).identity, stage: .program)
          } ?? KeyOffer(node: nil, stage: .focusMove))
        return true
      }, note)
    return offers
  }

  /// The keys the views of `reach` declare, as ``ViewGraph/keyDeclarations()`` lists them,
  /// read from the last layout.
  ///
  /// While a view captures input only the keys it declares count, as no key but Ctrl-C
  /// reaches another view. Otherwise the keys the companion layers answer come first, the
  /// topmost's ending with its Escape, then those of a layer's owner that has the layer's
  /// keys, then those of each surface in the order it is asked, a shared layer's ending
  /// with its Escape. The graph's own ``groupKeys(in:)`` and ``tabStopKey(in:)`` come
  /// last.
  func keyDeclarations(in reach: KeyReach) -> [DeclaredKey] {
    if let capturer, let view = capturer.view as? any DescribedView {
      return view.declaredKeys.map {
        DeclaredKey(
          node: capturer.identity, declaration: $0, stage: .inputCapture,
          requiresFocus: false)
      }
    }
    let chain = focusChain()
    var result: [DeclaredKey] = []
    for (index, companion) in reach.companions.enumerated() {
      result += companionDeclarations(companion)
      if index == 0 {
        result.append(companion.closing.key)
      }
    }
    if let chainEnd, let view = chainEnd.view as? any DescribedView {
      result += view.declaredKeys.filter {
        !$0.isFallback && !Self.scrollsUnseen($0.event, chainEnd)
      }.map {
        DeclaredKey(
          node: chainEnd.identity, declaration: $0, stage: .focused,
          requiresFocus: view.isFocusable)
      }
    }
    appendDeclarations(
      in: reach.root, chain: chain, scrollsAway: reach.scrollsAway || isHeldByOwner,
      to: &result)
    if let closing = reach.closing {
      result.append(closing.key)
    }
    for root in reach.others {
      appendDeclarations(in: root, chain: chain, to: &result)
    }
    for (node, _, keys) in offered(programs(of: reach.attached), scrollsAway: false) {
      for declaration in keys
      where !isAnsweredBeforeProgram(declaration.key, chain: chain) {
        result.append(
          DeclaredKey(
            node: node.identity, declaration: declaration, stage: .program,
            requiresFocus: false))
      }
    }
    result += groupKeys(in: reach)
    if let tab = tabStopKey(in: reach) {
      result.append(tab)
    }
    // The focused view's fallback keys count only where nothing else declares the key.
    if let focused = chain.first {
      for declaration in focused.view.declaredKeys
      where declaration.isFallback
        && !result.contains(where: { $0.declaration.key == declaration.key })
      {
        result.append(
          DeclaredKey(
            node: focused.node.identity, declaration: declaration, stage: .focused,
            requiresFocus: true))
      }
    }
    return result
  }

  /// What a group does with `key`, unless a view of `reach` is offered it before.
  func firstGroupStep(of key: Key, in reach: KeyReach) -> FocusGroupStep? {
    for companion in reach.companions {
      let isFree = forEachCompanionCandidate(
        of: key, in: companion, taker: reach.taker, leave: { true },
        { _, _, sent, _ in sent == nil })
      guard isFree else {
        return nil
      }
    }
    var first: FocusGroupStep?
    forEachRouteCandidate(
      of: .key(key), key: key, chain: focusChain(), in: reach, leave: { true },
      move: { step in
        first = step
        return false
      },
      { _, _, sent, _ in sent == nil })
    return first
  }

  /// Whether the focused view, or one that holds it, takes `key` as typed text.
  func takesText(_ key: Key) -> Bool {
    takesText(key, chain: focusChain())
  }

  /// Tab as the key legend lists it, under the name of the stop it moves focus to, which
  /// no view declares. `nil` when that stop has no name or already has focus, and when a
  /// view is offered Tab first, as a companion layer is.
  private func tabStopKey(in reach: KeyReach) -> DeclaredKey? {
    guard let next = stop(.forward), next.identity != identity,
      let name = (next.view as? any DescribedView)?.tabStopName
        ?? next.environment.tabStopName,
      offers(of: Key(code: .tab), in: reach).first?.stage == .focusMove
    else {
      return nil
    }
    let declaration = KeyDeclaration(
      KeyPattern(.tab), label: name, event: DescribedEvent(name: "focus"), priority: 510)
    return DeclaredKey(
      node: next.identity, declaration: declaration, stage: .focusMove,
      requiresFocus: false)
  }

  /// The keys the views at and below `root` declare, whether or not they have the window's
  /// keys, read from the last layout.
  func keyDeclarations(below root: RuntimeNode) -> [DeclaredKey] {
    var result: [DeclaredKey] = []
    appendDeclarations(in: root, chain: focusChain(), to: &result)
    return result
  }

  /// Whether a view at or below `root` that keys can reach, or could if the surface had the
  /// window's keys and nothing were disabled, owns `key`, on offer or not; read from the
  /// last layout.
  func isKeyOwned(_ key: Key, below root: RuntimeNode) -> Bool {
    let standard = key.standard
    let owns: (KeyPattern) -> Bool = { $0.matches(key) || $0.matches(standard) }
    var isOwned = false
    forEachVisibleDescribedNode(
      in: root,
      entersDisabled: true,
      program: { _, view in
        isOwned = isOwned || view.ownedKeys.contains(where: owns)
      },
      scrolledAway: { _, view in
        isOwned = isOwned || view.ownedKeys.contains(where: owns)
      },
      { _, view in
        isOwned = isOwned || view.ownedKeys.contains(where: owns)
        return !isOwned
      })
    return isOwned
  }

  /// Appends the keys the views at and below `root` declare to `result`: those of the
  /// visible views, and of the focused view and the views that hold it wherever they are,
  /// in document order; then those of the buttons scrolled out of sight, marked not drawn,
  /// less any that a scroll view holding the button declares too; then the program's keys,
  /// less those the graph or the focus chain answers first. A key that a view asked earlier
  /// takes as typed text is left out of every one of these, and so is a key that would
  /// scroll a view out of sight. While a view that takes focus has it, the keys of a
  /// fallback have the priority `spare`, so the legend shows them only in the room
  /// the others leave.
  private func appendDeclarations(
    in root: RuntimeNode, chain: [(node: RuntimeNode, view: any DescribedView)],
    scrollsAway: Bool = false,
    to result: inout [DeclaredKey]
  ) {
    var programs: [ProgramKeyNode] = []
    var away: [(node: RuntimeNode, view: any DescribedView)] = []
    forEachVisibleDescribedNode(
      in: root,
      program: { node, view in programs.append((node, view)) },
      scrolledAway: { node, view in away.append((node, view)) },
      { node, view in
        let declarations = view.declaredKeys.filter { !$0.isFallback }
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
        let requiresFocus = view.isFocusable
        for declaration in declarations
        where !Self.scrollsUnseen(declaration.event, node) {
          if !requiresFocus, stage != .focused,
            isTyped(declaration.key, chain: chain.prefix { $0.node !== node })
          {
            continue
          }
          result.append(
            DeclaredKey(
              node: node.identity, declaration: declaration, stage: stage,
              requiresFocus: requiresFocus))
        }
        return true
      })
    for (node, view) in Self.shownHoldersFirst(away) {
      // The view draws its keys out of sight, so the legend lists them.
      for var declaration in view.declaredKeys
      where !Self.isHeldByScrollView(node, declaring: { $0.key == declaration.key })
        && !isTyped(declaration.key, chain: chain[...])
      {
        declaration.isDrawn = false
        result.append(
          DeclaredKey(
            node: node.identity, declaration: declaration, stage: .declared,
            requiresFocus: false))
      }
    }
    let hasFocusedView =
      chainEnd == nil && (node?.view as? any DescribedView)?.isFocusable == true
    for (node, view, keys) in offered(programs, scrollsAway: scrollsAway) {
      for var declaration in keys
      where !isAnsweredBeforeProgram(declaration.key, chain: chain) {
        if view.keysAreFallback, hasFocusedView {
          declaration.priority = .spare
        }
        result.append(
          DeclaredKey(
            node: Self.standIn(for: node).identity, declaration: declaration,
            stage: .program, requiresFocus: false))
      }
    }
  }

  /// Calls `body` with each view of `companion`, a layer that stands beside the focused
  /// view, that is offered `key` before that view, until `body` or `leave` answers `false`;
  /// answers whether neither did. `leave` is asked once the layer's views have been offered
  /// the key, before Escape asks the owner to close the layer.
  ///
  /// The layer is offered the up and down arrows, the page keys, Enter, Tab and Escape.
  /// While the layer's owner has the focus, the layer is offered every other key a view in
  /// the layer declares too. `body` is not called for any other key, and one that no view
  /// takes goes on. They go to the view that would have focus if the layer took it, and to
  /// each view that holds it, or to the layer's owner when no view in the layer takes
  /// focus; then to the other views in the layer that declare the key; and Escape last to
  /// the owner, to close the layer.
  private func forEachCompanionCandidate(
    of key: Key, in companion: (root: RuntimeNode, closing: KeyReach.Closing),
    taker: HeldKeys.Taker?, leave: () -> Bool,
    _ body: (RuntimeNode, any View, DescribedEvent?, DispatchStage) -> Bool
  ) -> Bool {
    let isUsual = Self.companionKeys.contains { $0.matches(key) }
    guard isUsual || companion.closing.owner === self.node else {
      return true
    }
    let chain = companionChain(in: companion)
    // A focused owner is offered its other keys as the focused view, after the layer.
    for (node, view) in chain where isUsual || node !== self.node {
      let sent = Self.sentEvent(of: view, for: .key(key), key, repeatsPressOf: taker)
      guard body(node, view, sent.event, .companion) else {
        if sent.actsOnce {
          specialTaker = .once
        }
        return false
      }
    }
    func offer(
      _ node: RuntimeNode, _ view: any View, _ sent: DescribedEvent?,
      _ stage: DispatchStage
    ) -> Bool {
      body(node, view, sent, stage == .program ? .program : .companion)
    }
    guard
      forEachCandidateOffChain(
        of: key, chain: chain, root: companion.root, taker: taker, offer),
      leave()
    else {
      return false
    }
    return offerClose(companion.closing, for: key, body)
  }

  /// Offers the event that closes a layer to its owner when `key` is a press of Escape, and
  /// answers whether the routing goes on.
  private func offerClose(
    _ closing: KeyReach.Closing, for key: Key,
    _ body: (RuntimeNode, any View, DescribedEvent?, DispatchStage) -> Bool
  ) -> Bool {
    guard Self.closesLayer(key) else {
      return true
    }
    return body(
      closing.owner, closing.owner.view, closing.key.declaration.event, .layer)
  }

  /// The view of `companion` its keys go to first and each described view in the layer that
  /// holds it, innermost first, or the layer's owner alone.
  private func companionChain(
    in companion: (root: RuntimeNode, closing: KeyReach.Closing)
  ) -> [(node: RuntimeNode, view: any DescribedView)] {
    var candidates = Targets.Candidates()
    collectReaders(at: companion.root, preferring: false, into: &candidates)
    guard let reader = candidates.preferred ?? candidates.first else {
      let owner = companion.closing.owner
      return (owner.view as? any DescribedView).map { [(owner, $0)] } ?? []
    }
    return described(from: reader, to: nil)
  }

  /// Notes in `candidates` the visible views at and below `node` that could take focus.
  private func collectReaders(
    at node: RuntimeNode, preferring: Bool, into candidates: inout Targets.Candidates
  ) {
    walkVisits += 1
    guard !node.isHidden, (node.view as? any _InertView)?.isInert != true,
      candidates.preferred == nil
    else {
      return
    }
    let preferring =
      (node.view as? any _DefaultFocusPreferring)?.prefersDefaultFocus ?? preferring
    if node.isVisible, (node.view as? any DescribedView)?.isFocusable == true {
      candidates.first = candidates.first ?? node
      if preferring {
        candidates.preferred = node
      }
    }
    for child in node.children {
      collectReaders(at: child, preferring: preferring, into: &candidates)
    }
  }

  /// The keys `companion` answers before the focused view, as
  /// ``forEachCompanionCandidate(of:in:leave:_:)`` offers them.
  private func companionDeclarations(
    _ companion: (root: RuntimeNode, closing: KeyReach.Closing)
  ) -> [DeclaredKey] {
    let chain = companionChain(in: companion)
    var result: [DeclaredKey] = []
    func append(_ node: RuntimeNode, _ view: any DescribedView) {
      let isOwners = companion.closing.owner === self.node
      for declaration in view.declaredKeys
      where !declaration.isFallback
        && (Self.companionKeys.contains(declaration.key)
          || isOwners && node !== self.node)
      {
        result.append(
          DeclaredKey(
            node: node.identity, declaration: declaration, stage: .companion,
            requiresFocus: false))
      }
    }
    for (node, view) in chain {
      append(node, view)
    }
    forEachVisibleDescribedNode(in: companion.root) { node, view in
      if !view.isFocusable, !chain.contains(where: { $0.node === node }) {
        append(node, view)
      }
      return true
    }
    return result
  }

  /// Calls `body` with each view routing offers `event` to, in the order it offers them,
  /// until `body` answers `false`.
  ///
  /// This is the one order ``route(_:key:in:receive:handDown:)`` and ``keyOffers(for:in:)``
  /// both follow: each view on the focus chain, the focused view first, with the event it has for
  /// `event` or for the `key` it declares; the views of the surface with focus that
  /// ``forEachCandidateOffChain(of:chain:root:asked:holders:scrollsAway:taker:beforeFallback:_:)`` visits; the
  /// owner of that surface, when it is a shared layer that `key` closes; and then those
  /// of each other surface, and the keys the program put on the layer's owner. Last comes the
  /// focused view again, when it has a fallback for
  /// the `key` (``KeyDeclaration/isFallback``), unless `key` repeats a press it did not
  /// take by that fallback.
  /// A view on the chain that is out of sight has no event for a key that would scroll it:
  /// nobody would see it move, so the key goes on to a view in sight.
  /// A chain view with no event is still visited, with `nil`, so a dispatch record's path
  /// lists it. Ctrl-C goes on from a layer that takes the keys to the views of the page off
  /// the chain.
  ///
  /// `leave` is asked as each surface but the last page is left, and ends the order when it
  /// answers `false`.
  ///
  /// An arrow that a view of a focus group did not take is `move`'s before it is offered
  /// to the views around the group. A letter that stands for an arrow is `move`'s before
  /// it is offered to a fallback, unless a view on the chain takes text. The order ends
  /// when `move` answers `false`.
  private func forEachRouteCandidate(
    of event: InputEvent,
    key: Key?,
    chain: [(node: RuntimeNode, view: any DescribedView)],
    in reach: KeyReach,
    leave: () -> Bool,
    move: (FocusGroupStep) -> Bool,
    _ body: (RuntimeNode, any View, DescribedEvent?, DispatchStage) -> Bool
  ) {
    let moves = groupMoves(for: key)
    var arrowPlaces = moves?.key.isLetter == false ? moves?.places ?? [] : []
    for (index, link) in chain.enumerated() {
      while let moves, let place = arrowPlaces.last, !link.node.isWithin(place.group.node)
      {
        arrowPlaces.removeLast()
        if let step = step(moves.key, from: place), !move(step) {
          return
        }
      }
      var sent = Self.sentEvent(
        of: link.view, for: event, key, repeatsPressOf: reach.taker)
      if let event = sent.event, Self.scrollsUnseen(event, link.node) {
        sent.event = nil
      }
      guard body(link.node, link.view, sent.event, index == 0 ? .focused : .ancestor)
      else {
        if sent.actsOnce {
          specialTaker = .once
        }
        return
      }
    }
    if let moves {
      for place in arrowPlaces.reversed() {
        if let step = step(moves.key, from: place), !move(step) {
          return
        }
      }
    }
    var letterPlaces: [FocusGroupPlace] = []
    if let key, let moves, moves.key.isLetter, !takesText(key, chain: chain) {
      letterPlaces = moves.places
    }
    func moveByLetter() -> Bool {
      while let moves, let place = letterPlaces.popLast() {
        if let step = step(moves.key, from: place), !move(step) {
          return false
        }
      }
      return true
    }
    if let key,
      !forEachCandidateOffChain(
        of: key, chain: chain, root: reach.root,
        scrollsAway: reach.scrollsAway || isHeldByOwner, taker: reach.taker,
        beforeFallback: moveByLetter,
        body)
    {
      return
    }
    guard leave(), let key else {
      return
    }
    if let closing = reach.closing, !offerClose(closing, for: key, body) {
      return
    }
    for root in reach.others {
      guard
        forEachCandidateOffChain(
          of: key, chain: chain, root: root, taker: reach.taker, body),
        leave()
      else {
        return
      }
    }
    let isInterrupt = reach.page != nil && Self.isReservedFromCapture(key)
    let attached = programs(of: isInterrupt ? reach.attachedToAny : reach.attached)
    for (node, view, keys) in offered(attached, for: key, scrollsAway: false) {
      // A key that acts once a press does nothing for a repeat of it.
      guard let declared = keys.first, reach.taker == nil || !declared.actsOnce else {
        continue
      }
      guard body(node, view, declared.event, .program) else {
        if declared.actsOnce {
          specialTaker = .once
        }
        return
      }
    }
    guard moveByLetter() else {
      return
    }
    if let page = reach.page, isInterrupt {
      guard
        forEachCandidateOffChain(
          of: key, chain: chain, root: page, asked: reach.attachedToAny,
          holders: reach.aroundOwners, taker: reach.taker, body)
      else {
        return
      }
    }
    // Nothing else took the key: the focused view's fallback for it, if it has one.
    if let focused = chain.first,
      reach.taker.map({ $0 == .fallback(focused.node.identity) }) ?? true,
      let fallback = focused.view.declaredKeys.first(where: {
        $0.isFallback && $0.key.matches(key)
      })
    {
      if !body(focused.node, focused.view, fallback.event, .focused) {
        specialTaker = .fallback(focused.node.identity)
      }
    }
  }

  /// Calls `body` with each view at and below `root` and off the focus chain that routing
  /// offers `key` to, with the event it has for it, until `body` answers `false`; answers
  /// whether it never did.
  ///
  /// Each visible view that takes no focus and declares `key` comes first, in document
  /// order, then each button a scroll port has scrolled out of sight: a view that takes
  /// focus is offered a key only while it is on the chain. Last come the views that hold
  /// the program's keys, which no kind's key gives way to, as
  /// ``offered(_:for:scrollsAway:)`` says. When `key` repeats a press, the views before them
  /// are offered it as ``mayTake(_:_:repeatsPressOf:)`` says, and of the scroll views only
  /// its `taker` is, or each when nobody took the press. A scroll view among them whose key
  /// `body` takes is marked as moved by the user.
  /// The program's keys on the `asked` views were offered already and are left out; those
  /// on the `holders` are offered though they are out of sight.
  /// `beforeFallback` is asked before each fallback among them that declares `key`, and
  /// ends the order when it answers `false`.
  private func forEachCandidateOffChain(
    of key: Key,
    chain: [(node: RuntimeNode, view: any DescribedView)],
    root: RuntimeNode,
    asked: [RuntimeNode] = [],
    holders: [RuntimeNode] = [],
    scrollsAway: Bool = false,
    taker: HeldKeys.Taker?,
    beforeFallback: () -> Bool = { true },
    _ body: (RuntimeNode, any View, DescribedEvent?, DispatchStage) -> Bool
  ) -> Bool {
    func offer(
      _ node: RuntimeNode, _ view: any DescribedView, _ declared: KeyDeclaration
    ) -> Bool {
      if body(node, view, declared.event, .declared) {
        return true
      }
      if declared.actsOnce {
        specialTaker = .once
      } else if view.keepsKeysWhileScrolledAway {
        specialTaker = .button
      }
      return false
    }
    var programs: [ProgramKeyNode] = []
    var scrolledAway: [(node: RuntimeNode, view: any DescribedView)] = []
    let reached = forEachVisibleDescribedNode(
      in: root,
      program: { node, view in
        if !asked.contains(where: { $0 === node }) {
          programs.append((node, view))
        }
      },
      scrolledAway: { node, view in scrolledAway.append((node, view)) },
      { node, view in
        guard !view.isFocusable, !chain.contains(where: { $0.node === node }),
          let declared = Self.declaration(of: view, for: key),
          Self.mayTake(node, view, repeatsPressOf: taker)
        else {
          return true
        }
        return offer(node, view, declared)
      })
    guard reached else {
      return false
    }
    for (node, view) in self.programs(of: holders)
    where !(asked + programs.map(\.node)).contains(where: { $0 === node }) {
      // Before the views that hold it: the innermost is offered the key first.
      let place = programs.firstIndex { node.isWithin($0.node) } ?? programs.endIndex
      programs.insert((node, view), at: place)
    }
    for (node, view) in Self.shownHoldersFirst(scrolledAway) {
      guard let declared = Self.declaration(of: view, for: key),
        Self.mayTake(node, view, repeatsPressOf: taker),
        !Self.isHeldByScrollView(node, declaring: { $0.key.matches(key) })
      else {
        continue
      }
      guard offer(node, view, declared) else {
        return false
      }
    }
    for (node, view, keys) in offered(programs, for: key, scrollsAway: scrollsAway) {
      // A key that acts once a press does nothing for a repeat, whose press went to `taker`.
      guard let declared = keys.first, taker == nil || !declared.actsOnce else {
        continue
      }
      if view.keysAreFallback {
        if let taker, taker != .nobody, taker != .scrollView(node.identity) {
          continue
        }
        // A letter the view that takes text left is still one the user typed.
        if case .character = key.code, takesText(key, chain: chain) {
          continue
        }
        guard beforeFallback() else {
          return false
        }
      }
      guard body(Self.standIn(for: node), view, declared.event, .program) else {
        // A scroll view that takes its key was moved by the user: the stand-in that
        // routing names is another node.
        if node.holdsScrollPort {
          noteUserScroll(of: node)
          specialTaker = .scrollView(node.identity)
        } else if declared.actsOnce {
          specialTaker = .once
        }
        return false
      }
    }
    return true
  }

  /// Calls `body` with each visible node at and below `root`, in document order, whose view is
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
  ///
  /// `entersDisabled` walks the inert subtrees that own their keys as well: no key reaches
  /// them, but they answer for the ones they show.
  @discardableResult
  private func forEachVisibleDescribedNode(
    in root: RuntimeNode,
    entersDisabled: Bool = false,
    program: ((RuntimeNode, any _ProgramKeyView) -> Void)? = nil,
    scrolledAway: ((RuntimeNode, any DescribedView) -> Void)? = nil,
    _ body: (RuntimeNode, any DescribedView) -> Bool
  ) -> Bool {
    var chain: [RuntimeNode] = []
    var link = node
    while let current = link {
      chain.append(current)
      link = current.parent
    }
    chain.reverse()
    return forEachVisibleDescribedNode(
      root, under: root, depth: 0, chain: chain, portRoom: nil,
      entersDisabled: entersDisabled,
      program: program,
      scrolledAway: scrolledAway, body)
  }

  /// The walk of ``forEachVisibleDescribedNode(in:program:scrolledAway:_:)`` from `node`,
  /// `depth` levels below `root`; `chain` is the focus chain from the root down, so
  /// `node` is on it when it is the chain's node at `depth`. `portRoom` is the room the
  /// parent of `node` has with the clips of the scroll ports above it undone, or `nil`
  /// when no scroll port holds it.
  private func forEachVisibleDescribedNode(
    _ node: RuntimeNode,
    under root: RuntimeNode,
    depth: Int,
    chain: [RuntimeNode],
    portRoom: Rect?,
    entersDisabled: Bool,
    program: ((RuntimeNode, any _ProgramKeyView) -> Void)?,
    scrolledAway: ((RuntimeNode, any DescribedView) -> Void)?,
    _ body: (RuntimeNode, any DescribedView) -> Bool
  ) -> Bool {
    walkVisits += 1
    guard !node.isHidden else {
      return true
    }
    if node.canBeInert, let inert = node.view as? any _InertView, inert.isInert,
      !(entersDisabled && inert.ownsKeys)
    {
      return true
    }
    let isOnChain = depth < chain.count && chain[depth] === node
    let reached = node.isVisible || isOnChain
    if reached, node.isDescribed, let view = node.view as? any DescribedView,
      !body(node, view)
    {
      return false
    }
    // Only what a scroll port holds can be scrolled away.
    var childRoom: Rect?
    if let scrolledAway, portRoom != nil || node.holdsScrollPort {
      childRoom = node.offerIfScrolledAway(
        under: root, reached: reached, portRoom: portRoom, scrolledAway)
    }
    for child in node.children
    where !forEachVisibleDescribedNode(
      child, under: root, depth: depth + 1, chain: chain, portRoom: childRoom,
      entersDisabled: entersDisabled,
      program: program, scrolledAway: scrolledAway, body)
    {
      return false
    }
    if let program, reached, node.holdsProgramKeys,
      let view = node.view as? any _ProgramKeyView
    {
      program(node, view)
    }
    return true
  }

  /// The views of `found`, which are in the order the walk finished them, that routing
  /// offers a program's key, and the keys each is offered: all of them, or the first that
  /// `key` matches.
  ///
  /// The views the program declares keys on come first, then the library's fallbacks, the
  /// views whose keys are `keysAreFallback`. Among the first, a view whose keys are scoped
  /// to focus is offered them only when it holds the focused view. Within each class those
  /// that hold it come first, then the rest, each group in the order the walk finished them,
  /// innermost first and then side by side in document order.
  ///
  /// The fallbacks that do not hold the focused view are offered a key only when none that
  /// holds it declares the key, so a key that finds its view at an end moves no other
  /// pane. It then goes to the first in sight that declares it, in that order, and to
  /// those that hold that one, so it never passes on from one sibling to the next. While a
  /// view has focus they are offered it only when `scrollsAway`. A fallback out of sight is
  /// offered nothing.
  private func offered(
    _ found: [ProgramKeyNode], for key: Key? = nil, scrollsAway: Bool
  ) -> [OfferedKeys] {
    guard !found.isEmpty else {
      return []
    }
    var path: [RuntimeNode] = []
    var node = self.node
    while let current = node {
      path.append(current)
      node = current.parent
    }
    func holdsFocus(_ node: RuntimeNode) -> Bool {
      path.contains { $0 === node }
    }
    func keys(of view: any _ProgramKeyView) -> [KeyDeclaration] {
      guard let key else {
        return view.programKeys
      }
      return view.programKeys.first { $0.key.matches(key) }.map { [$0] } ?? []
    }
    let program = found.filter { !$0.view.keysAreFallback }
    let fallback = found.filter { $0.view.keysAreFallback && $0.node.isVisible }
      .map { (node: $0.node, view: $0.view, keys: keys(of: $0.view)) }
    var result = program.filter { holdsFocus($0.node) }
      .map { (node: $0.node, view: $0.view, keys: keys(of: $0.view)) }
    result += program.filter { !holdsFocus($0.node) && !$0.view.isFocusScoped }
      .map { (node: $0.node, view: $0.view, keys: keys(of: $0.view)) }
    let near = fallback.filter { holdsFocus($0.node) }
    result += near
    guard self.node == nil || scrollsAway else {
      return result
    }
    let away = fallback.filter { !holdsFocus($0.node) }
    for (node, view, keys) in away {
      let offered = keys.filter { declaration in
        func isDeclared(by other: OfferedKeys) -> Bool {
          other.keys.contains { $0.key == declaration.key }
        }
        return !near.contains(where: isDeclared)
          && away.first(where: isDeclared)?.node.isWithin(node) == true
      }
      if !offered.isEmpty {
        result.append((node, view, offered))
      }
    }
    return result
  }

  private func programs(of holders: [RuntimeNode]) -> [ProgramKeyNode] {
    holders.compactMap { node in
      (node.view as? any _ProgramKeyView).map { (node, $0) }
    }
  }

  /// Whether the graph answers `key` before any program's key is offered: Tab and Shift-Tab
  /// move focus while the focus order holds a view, and a view on the focus chain that takes
  /// `key` as typed text has an event for it. Such a key is never a program's, and the
  /// legend does not list it.
  private func isAnsweredBeforeProgram(
    _ key: KeyPattern, chain: [(node: RuntimeNode, view: any DescribedView)]
  ) -> Bool {
    if !tabOrder.isEmpty,
      key == KeyPattern(.tab) || key == KeyPattern(.tab, modifiers: .shift)
    {
      return true
    }
    return isTyped(key, chain: chain[...])
  }

  /// Whether a view of `chain` takes text, so that `key`, a letter it left, is still one
  /// the user typed.
  private func takesText(
    _ key: Key, chain: [(node: RuntimeNode, view: any DescribedView)]
  ) -> Bool {
    chain.contains { _, view in
      view.describedEvent(for: .paste("a")) != nil
        || (Self.declaration(of: view, for: key) == nil
          && view.describedEvent(for: .key(key)) != nil)
    }
  }

  /// Whether a view of `chain` takes `key` as typed text.
  private func isTyped(
    _ key: KeyPattern, chain: ArraySlice<(node: RuntimeNode, view: any DescribedView)>
  ) -> Bool {
    let pressed = InputEvent.key(Key(code: key.code, modifiers: key.modifiers))
    return chain.contains { $0.view.describedEvent(for: pressed) != nil }
  }

  /// The focused node and each ancestor whose view is described, innermost first, up to
  /// ``chainEnd``.
  private func focusChain() -> [(node: RuntimeNode, view: any DescribedView)] {
    described(from: node, to: chainEnd)
  }

  /// `node` and each ancestor whose view is described, innermost first, up to `end`, or to
  /// the root when that is `nil`.
  private func described(
    from node: RuntimeNode?, to end: RuntimeNode?
  ) -> [(node: RuntimeNode, view: any DescribedView)] {
    var chain: [(node: RuntimeNode, view: any DescribedView)] = []
    var node = node
    while let current = node {
      if let view = current.view as? any DescribedView {
        chain.append((current, view))
      }
      if current === end {
        break
      }
      node = current.parent
    }
    return chain
  }
}

extension FocusRouter {
  /// The keys a companion layer is offered before the focused view; every other is that
  /// view's, unless the layer's owner has the focus and a view in the layer declares it,
  /// and so is a page key no view in the layer takes.
  private static let companionKeys = [
    KeyPattern(.up), KeyPattern(.down), KeyPattern(.pageUp), KeyPattern(.pageDown),
    KeyPattern(.enter), KeyPattern(.tab), KeyPattern(.escape),
  ]

  /// Whether `key` closes a layer that no view in it keeps open: a press of Escape alone.
  static func closesLayer(_ key: Key) -> Bool {
    key.kind == .press && KeyPattern(.escape).matches(key)
  }

  /// `buttons`, scrolled out of sight, those of a ``CopyNotingView`` that is itself in
  /// sight before the rest, so `c` copies what is on screen over what is not.
  private static func shownHoldersFirst(
    _ buttons: [(node: RuntimeNode, view: any DescribedView)]
  ) -> [(node: RuntimeNode, view: any DescribedView)] {
    func isOfShownHolder(_ node: RuntimeNode) -> Bool {
      var holder = node.parent
      while let current = holder, !(current.view is any CopyNotingView) {
        holder = current.parent
      }
      return holder?.isVisible == true
    }
    return buttons.filter { isOfShownHolder($0.node) }
      + buttons.filter { !isOfShownHolder($0.node) }
  }

  /// The first key `view` declares that `key` matches, fallbacks left out.
  private static func declaration(
    of view: any DescribedView, for key: Key
  ) -> KeyDeclaration? {
    view.declaredKeys.first { !$0.isFallback && $0.key.matches(key) }
  }

  /// What `event`, a press of `key` or a repeat of it, sends `view`, and whether that acts
  /// once a press, as ``KeyDeclaration/actsOnce`` says. A key that does sends nothing for a
  /// repeat, whose press went to `taker`: the repeats of its own press come to no view.
  private static func sentEvent(
    of view: any View, for event: InputEvent, _ key: Key?,
    repeatsPressOf taker: HeldKeys.Taker?
  ) -> (event: DescribedEvent?, actsOnce: Bool) {
    guard let view = view as? any DescribedView else {
      return (nil, false)
    }
    // A view may make its own event of a key it declares, as one does that takes keys from
    // the text typed into it; the declaration still says how often the key acts.
    let described = view.describedEvent(for: event)
    let declared = key.flatMap { declaration(of: view, for: $0) }
    guard let declared, declared.actsOnce else {
      return (described ?? declared?.event, false)
    }
    return taker == nil ? (described ?? declared.event, true) : (nil, false)
  }

  /// Whether `event` would scroll the view of `node` while none of it is in sight, where
  /// nobody would see it move.
  private static func scrollsUnseen(_ event: DescribedEvent, _ node: RuntimeNode) -> Bool
  {
    event.isScroll && !node.isVisible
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
  /// key leaves to the application to quit on.
  static func isReservedFromCapture(_ key: Key) -> Bool {
    let key = key.standard
    return key.code == .character("c") && key.modifiers.contains(.control)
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

  /// The node the described tree has in place of `node`, the node of a view that holds the
  /// program's keys, since the tree looks through the view and a record of routing names
  /// only nodes the tree has.
  ///
  /// That is the first node below it that is a described view or draws cells of its own,
  /// found through a chain of single children. Where the chain ends at a view the tree has
  /// no node for, such as a collection of several children, the nearest described view
  /// around it stands in, and the graph's root where there is none.
  static func standIn(for node: RuntimeNode) -> RuntimeNode {
    func isInTree(_ node: RuntimeNode) -> Bool {
      node.isDescribedInTree || node.leafStorage != nil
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
      if above.isDescribedInTree {
        return above
      }
    }
    return above
  }
}

extension RuntimeNode {
  /// How many nodes are above this one.
  var depth: Int {
    var depth = 0
    var node = parent
    while let current = node {
      depth += 1
      node = current.parent
    }
    return depth
  }

  /// The room this node has with the clips of the scroll ports above it undone, as
  /// ``room(in:)`` says, found from the root down.
  var roomUnderScrollPorts: Rect {
    room(in: parent?.childRoomUnderScrollPorts)
  }

  private var childRoomUnderScrollPorts: Rect? {
    let portRoom = parent?.childRoomUnderScrollPorts
    return childRoom(room: room(in: portRoom), portRoom: portRoom)
  }

  /// Whether this node, out of sight, stands after what is in sight in reading order:
  /// below the viewport of the outermost scroll port that does not show it, or beside it on
  /// the right.
  var isPastSight: Bool {
    var isPast = false
    var ancestor = parent
    while let portNode = ancestor {
      ancestor = portNode.parent
      guard portNode.holdsScrollPort,
        let port = (portNode.view as? any _ScrollPortView)?.port,
        let seen = portNode.clip.intersection(
          Rect(origin: portNode.frame.origin, size: port.viewportSize)),
        frame.intersection(seen) == nil
      else {
        continue
      }
      let endRow = seen.origin.row + seen.size.rows
      isPast =
        frame.origin.row >= endRow
        || frame.origin.row + frame.size.rows > seen.origin.row
          && frame.origin.column >= seen.origin.column + seen.size.columns
    }
    return isPast
  }

  /// Whether this node comes after `other` in document order, on the same surface and with
  /// neither inside the other.
  fileprivate func follows(_ other: RuntimeNode) -> Bool {
    var (node, other) = (self, other)
    var levels = node.depth - other.depth
    while levels > 0, let parent = node.parent {
      node = parent
      levels -= 1
    }
    while levels < 0, let parent = other.parent {
      other = parent
      levels += 1
    }
    while node !== other, let parent = node.parent, let otherParent = other.parent {
      if parent === otherParent {
        return parent.children.first { $0 === node || $0 === other } === other
      }
      (node, other) = (parent, otherParent)
    }
    return false
  }

  /// Whether this node is `ancestor` or below it.
  func isWithin(_ ancestor: RuntimeNode) -> Bool {
    var node: RuntimeNode? = self
    while let current = node, current !== ancestor {
      node = current.parent
    }
    return node != nil
  }

  /// The room this node has with the clips of the scroll ports above it undone: its own
  /// clip when no scroll port holds it, and otherwise its frame within `portRoom`, the room
  /// of its parent, and within the clip the layout that placed it asked for, which is
  /// empty when they share no cell.
  func room(in portRoom: Rect?) -> Rect {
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
  /// scroll ports above them undone, or `nil` when no scroll port holds them. `root` is
  /// where the walk began; `portRoom` is the room of this node's parent; `reached` says
  /// whether the walk reached it as a visible view or one on the focus chain.
  ///
  /// A view that keeps its keys while scrolled away is offered when it was not reached, its
  /// room is not empty, and no view above it answers for it: a button group's buttons are
  /// offered once, through the group, and those inside a confirmation, a menu bar, or a
  /// status bar are not offered at all. The Copy button of a ``CopyNotingView`` is offered
  /// like any other, though that view declares `c` too: its declaration is for while it
  /// has focus, and does not stand in for the button while focus is elsewhere.
  fileprivate func offerIfScrolledAway(
    under root: RuntimeNode,
    reached: Bool,
    portRoom: Rect?,
    _ scrolledAway: (RuntimeNode, any DescribedView) -> Void
  ) -> Rect? {
    let room = room(in: portRoom)
    if !reached, !room.isEmpty, isDescribed, let view = view as? any DescribedView,
      view.keepsKeysWhileScrolledAway, !isAnsweredForAbove(within: root)
    {
      scrolledAway(self, view)
    }
    return childRoom(room: room, portRoom: portRoom)
  }

  /// Whether a view above this node, no higher than `root`, answers for the keys of what it
  /// holds, in sight or not: it declares keys, captures input, or keeps its own keys while
  /// scrolled away.
  ///
  /// The keys a ``CopyNotingView`` declares do not count. It does not bind its Copy
  /// button's key on the button's behalf: it takes `c` for itself while it has focus or is
  /// in sight, and out of focus and with the button out of sight only the button is left to
  /// answer.
  private func isAnsweredForAbove(within root: RuntimeNode) -> Bool {
    var below = self
    while below !== root, let current = below.parent {
      if current.isDescribed, let view = current.view as? any DescribedView,
        view.keepsKeysWhileScrolledAway || view.capturesInput
          || !view.declaredKeys.isEmpty && !(current.view is any CopyNotingView)
      {
        return true
      }
      below = current
    }
    return false
  }

  /// The room this node's children have with the clips of the scroll ports above them
  /// undone, given `room`, the room of this node, and `portRoom`, that of its parent; `nil`
  /// when no scroll port holds them.
  ///
  /// A scroll port that has room gives its children what its scrolling can bring into the
  /// part of its viewport that can be seen: that part, stretched on each axis by the
  /// port's largest offset and moved back by the offset drawn. So a viewport cut by the
  /// screen or a frame reaches less than its content, and the cells its marks take hold
  /// none of it.
  func childRoom(room: Rect, portRoom: Rect?) -> Rect? {
    guard holdsScrollPort, !room.isEmpty, let port = (view as? any _ScrollPortView)?.port
    else {
      return portRoom == nil ? nil : room
    }
    guard
      let seen = room.intersection(Rect(origin: frame.origin, size: port.viewportSize))
    else {
      return Rect(origin: room.origin, size: TerminalSize(columns: 0, rows: 0))
    }
    let maximum = port.maximumOffset
    return Rect(
      column: seen.origin.column - port.offset.column,
      row: seen.origin.row - port.offset.row,
      columns: seen.size.columns + maximum.column,
      rows: seen.size.rows + maximum.row
    )
  }

}
