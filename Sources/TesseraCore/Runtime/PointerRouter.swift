import TesseraTerminalCore
import TesseraTerminalInput

/// The focusable view a primary press is meant for, and when the press gives it focus.
private struct PressTarget {
  /// The node of the view.
  let node: RuntimeNode
  /// The nodes under the pointer that are in the view, innermost first.
  let held: ArraySlice<RuntimeNode>
  /// Whether the view asks for no presses, so any press on it gives it focus.
  let asksNoPresses: Bool

  /// Whether a press `taker` took, or no view when it is `nil`, gives the view focus.
  func takesFocus(whenTakenBy taker: RuntimeNode?) -> Bool {
    asksNoPresses || taker === node || holds(taker)
  }

  /// Whether `taker` is a view inside the view.
  func holds(_ taker: RuntimeNode?) -> Bool {
    held.contains { $0 === taker }
  }
}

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
  /// user turns to the keyboard, as
  /// ``ScrollSettler/revealFocus(identity:node:isLayerOwner:isHeld:part:)`` says.
  var holdsReveal = true
  /// For a press that reached the taker from a label, the node that holds the labels and
  /// the taker.
  let labelled: RuntimeNode?

  /// The capture of a press of `button` by `node` with `clickCount`, which sent the node
  /// `pressEvent`.
  init(
    node: RuntimeNode, button: MouseButton, clickCount: Int, pressEvent: DescribedEvent?,
    labelled: RuntimeNode? = nil
  ) {
    self.node = node
    self.button = button
    self.clickCount = clickCount
    self.pressEvent = pressEvent
    self.labelled = labelled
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
  /// The ``RuntimeNode/serial`` of the newest node there was at the press.
  let newestSerial: Int

  /// Whether `other` is the cell of the press or one that touches it.
  func isNear(_ other: TerminalPosition) -> Bool {
    abs(other.column - position.column) <= 1 && abs(other.row - position.row) <= 1
  }
}

/// The part of a view the pointer rests on, which the view draws otherwise.
private struct HoveredPart {
  /// The node of the view.
  let node: RuntimeNode
  /// The part, as the view's ``DescribedView/hoverPart(at:)`` names it.
  let part: Int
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
  /// Whether the press comes soon after another, as ``PointerEvent/isSoonAfterPress`` says.
  var isSoonAfterPress = false
  /// Whether it is beside that other as well, as ``PointerEvent/isNearLastPress`` says.
  var isNearLastPress = false

  func count(for node: RuntimeNode) -> Int {
    node === taker ? previous + 1 : 1
  }
}

/// The views a pointer event at one cell can reach, which the graph knows and the router
/// does not: the page's, those of an open layer over it, or fewer.
enum PointerSurface {
  /// No view: an open layer keeps the cell from what is drawn there.
  case covered
  /// The view of this node alone, which owns the open layer the pointer is outside of.
  case owner(RuntimeNode)
  /// The views at and below this node, the root of a layer that a press on it closes when
  /// no view under the press takes it. A view that asks for presses outside it is not
  /// offered one here.
  case passive(RuntimeNode)
  /// The views at and below this node, the root of the page or of a layer.
  case views(RuntimeNode)
}

/// Holds the press being held, the pointer input the views ask for and the part of a view
/// the pointer rests on, and routes mouse events by them and by the hit targets the last
/// layout left on the nodes.
///
/// It reads the tree from the surface it is handed, which it never keeps. Hit testing
/// writes nothing to the tree; what the pointer rests on marks the nodes whose drawing it
/// changes, and a turn of the wheel moves the scroll view that takes it.
final class PointerRouter {
  /// What one walk over the current frames collects for the pointer.
  struct Targets {
    /// The pointer input the visible views ask for together, the wheel for a scroll view
    /// whose content overflows it, and presses for a layer that one closes. When empty, a
    /// held press is dropped, since the terminal then reports no release.
    fileprivate var interest: PointerInterest = []
    /// The visible views that ask for presses or the wheel outside them, or to watch the
    /// presses, in document order. Routing asks the last first, so a view drawn over
    /// another comes before it.
    fileprivate var outside: [RuntimeNode] = []

    /// Whether a view would ask for ``PointerInterest/hover`` were it not inside
    /// ``View/hoverEffectDisabled(_:)``, which a program can undo under a still pointer.
    fileprivate var isHoverDisabled = false

    /// Collects `node`, whose visible view asks for `interest`.
    mutating func collect(_ node: RuntimeNode, asking interest: PointerInterest) {
      self.interest.formUnion(interest)
      if !interest.isDisjoint(with: [.outsidePresses, .outsideWheel, .watchedPresses]) {
        outside.append(node)
      }
      noteDisabledHover(of: node)
    }

    /// Collects `node`, which a scroll view or a frame clips away entirely or an open layer
    /// keeps from input: a view that draws what is under the pointer asks for its movements
    /// all the same, so where the pointer is stays known until the view is in reach again.
    mutating func collectUnseen(_ node: RuntimeNode) {
      if node.isDescribed, let view = node.view as? any DescribedView,
        view.pointerInterest(in: node.environment).contains(.hover)
      {
        interest.insert(.hover)
      }
      noteDisabledHover(of: node)
    }

    private mutating func noteDisabledHover(of node: RuntimeNode) {
      if !isHoverDisabled, node.environment.isHoverEffectDisabled, node.isDescribed,
        let view = node.view as? any DescribedView, view.pointerInterest.contains(.hover)
      {
        isHoverDisabled = true
      }
    }

    /// Collects an open layer that a press outside it closes.
    mutating func noteLayer() {
      interest.insert(.presses)
    }

    /// Collects a scroll view that a turn of the wheel can move.
    mutating func noteWheel() {
      interest.insert(.wheel)
    }
  }

  /// The longest time between two presses of one button on one cell that makes the
  /// second continue the first as a double click.
  static let multiClickInterval: Duration = .milliseconds(500)

  // swiftformat:sort:begin
  /// The press being held and the view that took it, or `nil` when no press is held.
  private var capture: PointerCapture?
  /// The first event a view declined on the chain, or under the capture, of the mouse event
  /// being routed; `nil` between events.
  private var declined: (event: DescribedEvent, node: RuntimeNode)?
  private let focus: FocusRouter
  /// The part of a view the pointer rests on, or `nil` when it rests on none.
  private var hovered: HoveredPart?
  /// The views that ask for ``PointerInterest/hoverWithin`` and hold the pointer.
  private var hoveredWithin: [RuntimeNode] = []
  /// The pointer input the views ask for together, as of the last collection: the visible
  /// ones, and for ``PointerInterest/hover`` those scrolled out of sight too.
  private(set) var interest: PointerInterest = []
  /// Whether a view would ask for hover were it not disabled, as of the last collection.
  private var isHoverDisabled = false
  /// Whether typing took the hover away, as ``dismissHover()`` says, so nothing is hovered
  /// wherever the pointer is until the terminal reports it again.
  private var isHoverDismissed = false
  /// The buttons whose last press was made under an open layer, as ``keepPress(of:)`` says,
  /// and that were not let go since.
  private var keptButtons: Set<MouseButton> = []
  /// The last press, which the next one continues as a double or triple click.
  private var lastPress: PressRecord?
  /// The program's focus values, which name where a press moves focus.
  private let names: FocusValueSettler
  /// The visible views that ask for presses or the wheel outside them, or to watch the
  /// presses, in document order, as of the last collection.
  private var outside: [RuntimeNode] = []
  /// Where the pointer last was, from the first move on while a view asks for
  /// ``PointerInterest/hover`` or would were it not disabled; `nil` before that, and once it
  /// is known to have left.
  ///
  /// A press alone does not set it: a terminal that reports no movement would leave what
  /// was last pressed drawn as under the pointer for good.
  private var pointer: TerminalPosition?
  /// Whether the program asked its host for every movement of the pointer itself, so a move
  /// no view takes goes on to it; otherwise such a move reached the graph only because a
  /// view asks for ``PointerInterest/hover``, and the graph keeps it.
  var programReadsMoves = false
  private let scrolling: ScrollSettler
  /// The nodes the pointer came to or left since they were last taken, which draw
  /// otherwise now.
  private var settlingNodes: [RuntimeNode] = []
  /// The nodes the hit test has entered.
  private(set) var walkVisits = 0
  // swiftformat:sort:end

  /// The view that took the press being held, or `nil` when no press is held.
  var captureIdentity: NodeIdentity? {
    capture?.node.identity
  }

  /// Whether ``takeSettlingNodes()`` has a node to give.
  var hasSettlingNodes: Bool {
    !settlingNodes.isEmpty
  }

  /// Whether where the pointer is stays known: while a view asks for hover, and while one
  /// would were it not disabled, so that enabling it shows what a still pointer rests on.
  private var followsPointer: Bool { interest.contains(.hover) || isHoverDisabled }

  /// The button of the press being held, or `nil` when no press is held.
  var heldButton: MouseButton? {
    capture?.button
  }

  /// Whether a held press keeps the focused view from being brought into sight.
  var holdsReveal: Bool {
    capture?.holdsReveal == true
  }

  /// Creates a router whose presses move `focus` and whose turns of the wheel are noted in
  /// `focus` and `scrolling`.
  init(focus: FocusRouter, names: FocusValueSettler, scrolling: ScrollSettler) {
    self.focus = focus
    self.names = names
    self.scrolling = scrolling
  }
}

extension PointerRouter {
  /// Takes `targets`, what a walk over the input targets collected, and finds again what
  /// the pointer rests on, since the layout may have moved another view under it.
  ///
  /// `surface` says which views an event at a position can reach. It is asked only where
  /// the pointer is, and not at all while that is not known.
  func adopt(_ targets: Targets, surface: (TerminalPosition) -> PointerSurface) {
    interest = targets.interest
    outside = targets.outside
    if targets.interest.isEmpty {
      // The host stops the terminal reporting the pointer, so the release never comes.
      capture = nil
    }
    isHoverDisabled = targets.isHoverDisabled
    if !followsPointer {
      // The terminal may report no movement from now on, so where the pointer is grows old.
      pointer = nil
    }
    settleHover(surface: surface)
  }

  /// Lets go of the held press when `canHold` says the view that took it can hold it no
  /// longer; that view is told nothing, and what follows the press reaches no view.
  func releaseHold(unless canHold: (RuntimeNode) -> Bool) {
    if let capture, !canHold(capture.node) {
      self.capture = nil
    }
  }

  /// Ends the held press's hold on the reveal of the focused view; the press stays held.
  func endRevealHold() {
    capture?.holdsReveal = false
  }

  /// Lets go of the press being held and forgets it, so that a press on the same cell
  /// does not continue its click: a layer it closed is not there for a second one.
  func dropPress() {
    capture = nil
    lastPress = nil
  }

  /// Notes a press of `button` made under an open layer, so that the drags and the release
  /// that follow it are kept from the program when no view takes them, even once the layer
  /// has closed.
  func keepPress(of button: MouseButton) {
    keptButtons.insert(button)
  }

  /// Whether `kind` follows a press made under an open layer. A release ends what follows
  /// the press, one that names no button that of every press, and so does another press of
  /// the button, whose release was lost.
  func followsKeptPress(_ kind: MouseEventKind) -> Bool {
    guard !keptButtons.isEmpty else {
      return false
    }
    switch kind {
    case .drag(let button):
      return keptButtons.contains(button)
    case .press(let button):
      keptButtons.remove(button)
      return false
    case .release(let button?):
      return keptButtons.remove(button) != nil
    case .release(nil):
      keptButtons.removeAll()
      return true
    case .move, .scroll:
      return false
    }
  }

  /// Lets go of a press `node`, which leaves the graph, holds, and of the pointer's rest
  /// on it.
  func forget(_ node: RuntimeNode) {
    if node === capture?.node {
      capture = nil
    }
    if node === hovered?.node {
      hovered = nil
    }
    if !hoveredWithin.isEmpty {
      hoveredWithin.removeAll { $0 === node }
    }
    if !settlingNodes.isEmpty {
      settlingNodes.removeAll { $0 === node }
    }
  }
}

// MARK: - Hover

extension PointerRouter {
  /// Whether the pointer rests on a part of some view.
  var isHovering: Bool {
    hovered != nil || !hoveredWithin.isEmpty
  }

  /// Whether `event` is typing, which takes the hover away: a key pressed or repeating, or
  /// pasted text. Letting a key go is not, nor is a modifier or a lock key alone.
  static func isTyping(_ event: InputEvent) -> Bool {
    switch event {
    case .key(let key):
      switch key.code {
      case .capsLock, .modifier, .numLock, .scrollLock: false
      default: key.kind != .release
      }
    case .paste: true
    default: false
    }
  }

  /// The part of `node`'s view the pointer rests on, or `nil` when it rests on none.
  func hoveredPart(of node: RuntimeNode) -> Int? {
    if let hovered, hovered.node === node {
      return hovered.part
    }
    return hoveredWithin.contains { $0 === node } ? -1 : nil
  }

  /// The nodes to bring up to date in place so they draw whether the pointer rests on
  /// them, in no order, which are then no longer kept.
  func takeSettlingNodes() -> [RuntimeNode] {
    var nodes: [RuntimeNode] = []
    swap(&nodes, &settlingNodes)
    return nodes
  }

  /// Takes the hover away for a key or a paste: a terminal may hide the pointer while its
  /// user types, so what rests under it would be lit for no cause in sight. The position
  /// stays known, and the next report of the pointer hovers what is under it again, though
  /// it names the same cell. The held press is left alone.
  func dismissHover() {
    isHoverDismissed = true
    hover(nil, within: [])
  }

  /// Forgets where the pointer is, as when the terminal loses focus and reports it no more.
  func pointerLeft() {
    pointer = nil
    hover(nil, within: [])
  }

  /// Notes where `mouse`, which an open layer keeps from every view, puts the pointer.
  func follow(_ mouse: MouseEvent) {
    follow(mouse, along: [], on: .covered)
  }

  /// Notes where a turn of the wheel puts a pointer whose position is known, and finds
  /// what it rests on there. What the turn scrolls under it is found again after the
  /// layout.
  ///
  /// A turn reaches other views than the pointer does, through a passive layer and past
  /// the grab cells beside a divider, so the hover is found among the views `surface` says
  /// the pointer itself reaches.
  func followWheel(
    _ mouse: MouseEvent, surface: (TerminalPosition) -> PointerSurface
  ) {
    guard followsPointer, pointer != nil else {
      return
    }
    pointer = mouse.position
    isHoverDismissed = false
    settleHover(surface: surface)
  }

  /// Notes where `mouse` puts the pointer, and finds what it rests on now along `chain`,
  /// the hit chain there.
  ///
  /// Only a movement makes the position known: a press, a drag or a release only moves a
  /// known one. A turn of the wheel is followed by ``followWheel(_:surface:)``.
  private func follow(
    _ mouse: MouseEvent, along chain: [RuntimeNode], on surface: PointerSurface
  ) {
    guard followsPointer else {
      return
    }
    switch mouse.kind {
    case .move:
      pointer = mouse.position
    case .drag, .press, .release:
      guard pointer != nil else {
        return
      }
      pointer = mouse.position
    case .scroll:
      return
    }
    isHoverDismissed = false
    hover(at: mouse.position, along: chain, on: surface)
  }

  /// Finds what the pointer rests on again, among the views `surface` says are in reach.
  private func settleHover(surface: (TerminalPosition) -> PointerSurface) {
    guard let pointer, !isHoverDismissed else {
      hover(nil, within: [])
      return
    }
    let surface = surface(pointer)
    let chain = hitChain(at: pointer, on: surface)
    hover(at: pointer, along: chain, on: surface)
  }

  /// Takes what a pointer at `position` rests on in `chain`, the hit chain there.
  private func hover(
    at position: TerminalPosition, along chain: [RuntimeNode], on surface: PointerSurface
  ) {
    guard !isHoverHeldOff(along: chain, on: surface) else {
      hover(nil, within: [])
      return
    }
    hover(
      hoverTarget(at: position, along: chain),
      within: viewsHoveredWithin(along: chain))
  }

  /// Takes `target` as what the pointer rests on and `within` as the views it rests
  /// somewhere on, and marks the views it came to and left to be brought up to date when
  /// that changed.
  private func hover(_ target: HoveredPart?, within: [RuntimeNode]) {
    for node in hoveredWithin where !within.contains(where: { $0 === node }) {
      markSettling(node)
    }
    for node in within where !hoveredWithin.contains(where: { $0 === node }) {
      markSettling(node)
    }
    hoveredWithin = within
    let previous = hovered
    guard previous?.node !== target?.node || previous?.part != target?.part else {
      return
    }
    hovered = target
    markSettling(previous?.node)
    if previous?.node !== target?.node {
      markSettling(target?.node)
    }
  }

  private func markSettling(_ node: RuntimeNode?) {
    guard let node else {
      return
    }
    node.needsFocusUpdate = true
    settlingNodes.append(node)
  }

  /// The views of `chain` that ask to know the pointer rests somewhere on them, none
  /// while the pointer is down on a view outside them.
  private func viewsHoveredWithin(along chain: [RuntimeNode]) -> [RuntimeNode] {
    guard interest.contains(.hoverWithin) else {
      return []
    }
    return chain.filter { node in
      guard let view = node.view as? any DescribedView,
        view.pointerInterest(in: node.environment).contains(.hoverWithin)
      else {
        return false
      }
      return capture.map { capture in
        sequence(first: capture.node) { $0.parent }.contains { $0 === node }
      } ?? true
    }
  }

  /// Whether a view that is not under the pointer asks for the presses outside it, so a
  /// press would only close it and nothing is hovered; a passive layer is reached first.
  private func isHoverHeldOff(
    along chain: [RuntimeNode], on surface: PointerSurface
  ) -> Bool {
    if case .passive = surface {
      return false
    }
    return outside.contains { node in
      (node.view as? any DescribedView)?.pointerInterest.contains(.outsidePresses) == true
        && !chain.contains { $0 === node }
    }
  }

  /// The part of a view that a pointer resting at `position` is over, where `chain` is the
  /// hit chain: what the view that a press there goes to names, so what draws as under the
  /// pointer is what a press would act on.
  ///
  /// The innermost view that asks for presses or for hover settles it, so a card draws
  /// nothing while the pointer is on a button or a field in it. While a view that is not
  /// under the pointer asks for the presses outside it, as an open menu does, a press only
  /// closes that view, so nothing is hovered, but for the views of a passive layer, which a
  /// press reaches first. While a press is held, everything the pointer does goes to the
  /// view that took it, so only that view can be hovered, or one in it that leaves its
  /// presses to it, as a list's row does: a button keeps its look while the pointer is on
  /// it and loses it when the pointer leaves, which is when a release would do nothing.
  private func hoverTarget(
    at position: TerminalPosition, along chain: [RuntimeNode]
  ) -> HoveredPart? {
    if let (control, holder) = labelledControl(along: chain, at: position) {
      return labelHover(control, holder: holder)
    }
    for node in chain where node.isDescribed {
      guard let view = node.view as? any DescribedView else {
        continue
      }
      let interest = view.pointerInterest(in: node.environment)
      if interest.contains(.hover),
        let part = view.hoverPart(
          at: Self.pointerEvent(MouseEvent(kind: .move, position: position), at: node))
      {
        if let capture {
          let taker = chain.first {
            ($0.view as? any DescribedView)?.pointerInterest.contains(.presses) == true
          }
          guard taker === capture.node else {
            return nil
          }
        }
        return HoveredPart(node: node, part: part)
      }
      if interest.contains(.presses) {
        return nil
      }
    }
    return nil
  }

  /// What the pointer lights on a label of `holder`: `control`, which a press there acts
  /// on, as at its first cell, and never a view around the label.
  private func labelHover(_ control: RuntimeNode, holder: RuntimeNode) -> HoveredPart? {
    if let capture, capture.node !== control || capture.labelled !== holder {
      return nil
    }
    guard let view = control.view as? any DescribedView, view.actsOnLabelPress,
      view.pointerInterest(in: control.environment).contains(.hover),
      let part = view.hoverPart(
        at: Self.pointerEvent(
          MouseEvent(kind: .move, position: control.frame.origin), at: control))
    else {
      return nil
    }
    return HoveredPart(node: control, part: part)
  }
}

// MARK: - Routing

extension PointerRouter {
  /// Offers `mouse`, the mouse event of `event`, to the views of `surface` where the
  /// pointer is, handing it to each with `receive`, and records what became of it.
  ///
  /// While a press is held, its drags, its release, and presses of other buttons go only
  /// to the view that took it, wherever the pointer is and whatever `surface` is there,
  /// which only decides whether the release is on that view; with none held, drags and
  /// releases reach no view. The held button's release, or a release that names no
  /// button, ends the hold, and so does another press of that button, whose release was
  /// lost, which is then routed as a new press. A new press reaches no view when it
  /// continues a click whose taker was under the pointer, acted for the app as
  /// ``DescribedView/activates(by:)`` says (a button's click does not), and no longer is;
  /// otherwise ``routePress`` routes it. A move goes to the views under the pointer,
  /// innermost first, and a turn of the wheel first to the views that ask for it outside
  /// them, then to those under the pointer; a held press changes neither.
  ///
  /// `newestSerial` is the ``RuntimeNode/serial`` of the last node the graph has built,
  /// which tells a view that came after a press from one that was there.
  func route(
    _ event: InputEvent, _ mouse: MouseEvent, at time: Duration?,
    on surface: PointerSurface, newestSerial: Int,
    receive: EventReceiver,
    handDown: LayerHandDown
  ) -> DispatchRecord {
    let isWheel = if case .scroll = mouse.kind { true } else { false }
    let chain = hitChain(at: mouse.position, on: surface, wheel: isWheel)
    // After the event, which can begin or end a held press.
    defer {
      declined = nil
      follow(mouse, along: chain, on: surface)
    }
    var record = DispatchRecord(
      event: event, disposition: .ignored, hitPath: chain.map(\.identity))
    switch mouse.kind {
    case .press(let button):
      let recent = recentPress(of: button, before: time)
      let continued = recent?.position == mouse.position ? recent : nil
      let clicks = ClickCount(
        taker: continued?.taker, previous: continued?.clickCount ?? 0,
        isSoonAfterPress: recent != nil,
        isNearLastPress: recent.map { $0.isNear(mouse.position) } ?? false)
      let taker: RuntimeNode?
      if let capture, capture.button != button {
        taker = offerCaptured(
          mouse, clickCount: clicks.count(for: capture.node), to: &record,
          receive: receive)
      } else {
        // A press of the button that holds the capture means its release was lost.
        capture = nil
        scrolling.notePressBegan()
        if let continued, let time, continued.wasUnder, continued.activated,
          !chain.contains(where: { $0 === continued.taker })
        {
          // The press continues a click whose taker was under it, acted for the app as
          // `activates(by:)` says (a button's click does not), and no longer is, as when
          // the first press of a double press opened a card over the row: what is under it
          // now was not pressed, so the press reaches no view, and a later press of the
          // same click neither. A view that `keepsClick` and only moved or shrank from
          // under the pointer still takes it, unless a layer or a view that came since is
          // there. One that still has the cell is covered there by another view.
          if let taker = continued.taker, case .views(let root) = surface,
            (taker.view as? any DescribedView)?.keepsClick == true,
            !taker.clip.contains(mouse.position),
            chain.first.map({ $0.serial <= continued.newestSerial }) ?? true,
            Self.isInReach(taker, under: root)
          {
            offer(
              mouse, clicks: clicks, along: [taker], asking: .presses,
              to: &record, receive: receive)
          }
          lastPress = PressRecord(
            button: button, position: mouse.position, time: time, taker: continued.taker,
            clickCount: continued.clickCount + 1, wasUnder: true, activated: true,
            newestSerial: continued.newestSerial)
          return record
        }
        taker = routePress(
          mouse, button: button, clicks: clicks, along: chain, to: &record,
          on: surface, receive: receive, handDown: handDown)
        offerWatched(
          mouse, clicks: clicks, taker: taker, along: chain, to: &record,
          on: surface, receive: receive)
      }
      if record.describedEvent?.isTooSoon == true {
        // A refused press leaves the last one as it was.
      } else if let time, let taker {
        let count = clicks.count(for: taker)
        lastPress = PressRecord(
          button: button, position: mouse.position, time: time, taker: taker,
          clickCount: count, wasUnder: chain.contains { $0 === taker },
          activated: activates(taker, by: record)
            || (count > 1 && continued?.activated == true),
          newestSerial: newestSerial)
      } else {
        lastPress = nil
      }
    case .drag, .release:
      guard let capture else {
        return record
      }
      // A drag of a press on a label started on no cell of the view, so it moves nothing.
      if capture.labelled != nil, case .drag = mouse.kind {
        return record
      }
      var isOnPressedView = false
      if case .release = mouse.kind {
        isOnPressedView =
          (chain.first.map {
            isLabel($0, under: capture.labelled) && labelsPress($0, at: mouse.position)
          } ?? false)
          || pressReaches(capture.node, at: mouse.position, along: chain, on: surface)
      }
      offerCaptured(
        mouse, clickCount: capture.clickCount, following: true,
        isOnPressedView: isOnPressedView, to: &record, receive: receive)
      handDownDeclined(to: &record, with: handDown)
      if case .release = mouse.kind, lastPress?.taker === capture.node,
        activates(capture.node, by: record)
      {
        lastPress?.activated = true
      }
      if case .release(let button) = mouse.kind, button == nil || button == capture.button
      {
        self.capture = nil
      }
    case .move:
      offer(mouse, along: chain, asking: .motion, to: &record, receive: receive)
      handDownDeclined(to: &record, with: handDown)
      if record.disposition == .ignored, interest.contains(.hover), !programReadsMoves {
        record.disposition = .handled
        record.stage = .hover
      }
    case .scroll:
      let outside = offerOutside(
        mouse, clicks: .single, skipping: chain, on: surface, asking: .outsideWheel,
        to: &record, receive: receive)
      if outside == nil, case .scroll(let direction) = mouse.kind {
        offerWheel(mouse, direction, along: chain, to: &record, receive: receive)
        handDownDeclined(to: &record, with: handDown)
      }
      if record.disposition == .handled {
        scrolling.noteWheelTurn()
      }
    }
    return record
  }

  /// Whether `node` took the event `record` dispatched and acted for the app by it.
  private func activates(_ node: RuntimeNode, by record: DispatchRecord) -> Bool {
    guard record.disposition == .handled,
      let event = record.describedEvent, let view = node.view as? any DescribedView
    else {
      return false
    }
    return view.activates(by: event)
  }

  /// Routes a press with no press held: to the views that ask for presses outside them,
  /// then, for a primary press on a label, to what it labels, then along `chain`, then, for a primary press, to the view that takes it from the blank
  /// row beside it; the view that takes it captures what follows, and a primary press
  /// focuses the view it is meant for, which the program's focus values say by the time a
  /// view the press is offered to runs the program. Answers the node of the view that took
  /// the press.
  private func routePress(
    _ mouse: MouseEvent, button: MouseButton, clicks: ClickCount,
    along chain: [RuntimeNode], to record: inout DispatchRecord,
    on surface: PointerSurface, receive: EventReceiver, handDown: LayerHandDown
  ) -> RuntimeNode? {
    if let taker = offerOutside(
      mouse, clicks: clicks, skipping: chain, on: surface, asking: .outsidePresses,
      to: &record, receive: receive)
    {
      capture = PointerCapture(
        node: taker, button: button, clickCount: clicks.count(for: taker),
        pressEvent: record.describedEvent)
      return taker
    }
    if button == .left,
      let (control, holder) = labelledControl(along: chain, at: mouse.position),
      let taker = pressLabelled(
        mouse, clicks: clicks, control: control, holder: holder, to: &record,
        receive: receive)
    {
      names.endPress(at: focus.identity, focus)
      return taker
    }
    var chain = chain
    let target = button == .left ? pressTarget(along: chain) : nil
    var taker = offer(
      mouse, clicks: clicks, along: chain, asking: .presses, focusing: target,
      to: &record, receive: receive)
    if taker == nil, button == .left,
      let near = nearTarget(at: mouse.position, on: surface)
    {
      taker = offer(
        mouse, clicks: clicks, along: [near.node], asking: .presses,
        focusing: pressTarget(along: near.chain), to: &record, receive: receive)
      if taker != nil {
        record.stage = .near
        chain = near.chain
      }
    }
    if taker == nil {
      taker = handDownDeclined(to: &record, focusing: target, with: handDown)
    }
    if let taker {
      capture = PointerCapture(
        node: taker, button: button, clickCount: clicks.count(for: taker),
        pressEvent: record.describedEvent)
    }
    focusOnPress(button: button, taker: taker, along: chain, to: &record)
    // When no view took the press where its focus would be, focus stayed.
    names.endPress(at: focus.identity, focus)
    return taker
  }

  /// When no view took the event, hands the first one declined to the owner of the layer
  /// that holds its view, and answers that view when the owner took it: it took the press
  /// for what follows it.
  @discardableResult
  private func handDownDeclined(
    to record: inout DispatchRecord, focusing target: PressTarget? = nil,
    with handDown: LayerHandDown
  ) -> RuntimeNode? {
    guard record.disposition == .ignored, let declined else {
      return nil
    }
    let owner = handDown(declined.event, declined.node, &record.path) {
      foretellFocus(of: target, takenBy: declined.node)
    }
    guard let owner else {
      return nil
    }
    record.disposition = .handled
    record.handler = owner.identity
    record.stage = .layer
    record.describedEvent = declined.event
    return declined.node
  }

  /// Whether `node` is a label held by `holder`.
  private func isLabel(_ node: RuntimeNode, under holder: RuntimeNode?) -> Bool {
    holder != nil && node.parent === holder && node.view is any _PressLabelView
  }

  /// The control a press at `position` goes to from the label innermost on `chain`, with
  /// the view that holds both: the first control under it, while that one is in reach and
  /// takes presses or focus. `nil` anywhere else, where the press is the views' around.
  private func labelledControl(
    along chain: [RuntimeNode], at position: TerminalPosition
  ) -> (control: RuntimeNode, holder: RuntimeNode)? {
    guard let label = chain.first, let holder = label.parent,
      labelsPress(label, at: position),
      let control = Self.firstControl(under: holder),
      Self.isInReach(control, under: holder),
      let view = control.view as? any DescribedView,
      Self.isPressedByLabel(view) || focus.isInOrder(control)
    else {
      return nil
    }
    return (control, holder)
  }

  /// Whether `node` is a label whose cell at `position`, on the screen, takes a press.
  private func labelsPress(_ node: RuntimeNode, at position: TerminalPosition) -> Bool {
    guard let label = node.view as? any _PressLabelView else {
      return false
    }
    let cell = TerminalPosition(
      column: position.column - node.frame.origin.column,
      row: position.row - node.frame.origin.row)
    return label.labelsPress(
      at: cell, size: node.frame.size, environment: node.environment)
  }

  /// Offers the primary press `mouse`, on a label `holder` holds, to `control`, as
  /// ``_PressLabelView`` says; answers `control` when it took the press or the press is for
  /// its focus, and `nil` when it did not act.
  private func pressLabelled(
    _ mouse: MouseEvent, clicks: ClickCount, control: RuntimeNode, holder: RuntimeNode,
    to record: inout DispatchRecord, receive: EventReceiver
  ) -> RuntimeNode? {
    guard let view = control.view as? any DescribedView else {
      return nil
    }
    let chain = Array(sequence(first: control, next: \.parent))
    guard Self.isPressedByLabel(view) else {
      guard focus.isInOrder(control) else {
        return nil
      }
      if control.identity != focus.identity {
        focus.move(to: control, cause: .click)
        record.disposition = .handled
        record.stage = .focusMove
      }
      return control
    }
    record.path.append(control.identity)
    var press = mouse
    press.position = control.frame.origin
    let count = clicks.count(for: control)
    let pointer = Self.pointerEvent(
      press, at: control, clickCount: count)
    guard let described = view.describedEvent(for: pointer) else {
      return nil
    }
    foretellFocus(of: pressTarget(along: chain), takenBy: control)
    guard receive(described, control, view) == .handled else {
      return nil
    }
    record.disposition = .handled
    record.handler = control.identity
    record.stage = .label
    record.describedEvent = described
    capture = PointerCapture(
      node: control, button: .left, clickCount: count, pressEvent: described,
      labelled: holder)
    focusOnPress(button: .left, taker: control, along: chain, to: &record)
    return control
  }

  /// Focuses the innermost focusable view on `chain` with the cause `click` after a
  /// primary press, when it or a view inside it took the press or it asks for no presses.
  private func focusOnPress(
    button: MouseButton, taker: RuntimeNode?, along chain: [RuntimeNode],
    to record: inout DispatchRecord
  ) {
    guard button == .left, let target = pressTarget(along: chain),
      target.takesFocus(whenTakenBy: taker), target.node.identity != focus.identity
    else {
      return
    }
    focus.move(to: target.node, cause: .click)
    // A press a view inside it took, such as its copy button, says nothing to the target.
    if let view = target.node.view as? any _StaysUnderPress,
      target.holds(taker) || view.staysUnderPress
    {
      focus.arrivalPart = .pressed
    }
    if taker == nil {
      record.disposition = .handled
      record.stage = .focusMove
    }
  }

  /// The view a primary press on `chain` is meant for: the innermost focusable one.
  private func pressTarget(along chain: [RuntimeNode]) -> PressTarget? {
    guard let index = chain.firstIndex(where: focus.isInOrder),
      let view = chain[index].view as? any DescribedView
    else {
      return nil
    }
    return PressTarget(
      node: chain[index], held: chain[..<index],
      asksNoPresses: !view.pointerInterest.contains(.presses))
  }

  /// Has the program's focus values say where focus is once `taker`, which is about to be
  /// handed a press meant for `target`, has taken it, so that what it runs reads that and
  /// can set another name.
  private func foretellFocus(of target: PressTarget?, takenBy taker: RuntimeNode) {
    let moves = target?.takesFocus(whenTakenBy: taker) ?? false
    names.foretell(moves ? target?.node.identity : focus.identity, focus)
  }

  /// Whether a press of `button` at `time` is as soon after the last press a view took as
  /// ``PointerEvent/isSoonAfterPress`` says.
  func isSoonAfterPress(of button: MouseButton, at time: Duration?) -> Bool {
    recentPress(of: button, before: time) != nil
  }

  /// The last press a view took, when it was of `button` and no longer than
  /// ``multiClickInterval`` before `time`; otherwise none, as always with no time. A press on
  /// its cell continues it. Its taker is `nil` once that view has left the graph.
  private func recentPress(of button: MouseButton, before time: Duration?) -> PressRecord?
  {
    guard let time, let last = lastPress, last.button == button, last.time <= time,
      time - last.time <= Self.multiClickInterval
    else {
      return nil
    }
    return last
  }

  /// Offers `mouse` to each described view on `chain` that asks for `interest`, innermost
  /// first, until one takes it; answers the node of the one that did. For a primary press,
  /// `target` is the view it is meant for.
  @discardableResult
  private func offer(
    _ mouse: MouseEvent, clicks: ClickCount = .single, along chain: [RuntimeNode],
    asking interest: PointerInterest, focusing target: PressTarget? = nil,
    to record: inout DispatchRecord, receive: EventReceiver
  ) -> RuntimeNode? {
    var offered = 0
    for node in chain {
      guard let view = node.view as? any DescribedView,
        view.pointerInterest(in: node.environment).contains(interest)
      else {
        continue
      }
      record.path.append(node.identity)
      offered += 1
      var pointer = Self.pointerEvent(
        mouse, at: node, clickCount: clicks.count(for: node))
      // The pointer is followed after the event, so this is what the last frame drew.
      pointer.hoveredPart = hoveredPart(of: node)
      pointer.isSoonAfterPress = clicks.isSoonAfterPress
      pointer.isNearLastPress = clicks.isNearLastPress
      guard let described = view.describedEvent(for: pointer) else {
        continue
      }
      foretellFocus(of: target, takenBy: node)
      guard receive(described, node, view) == .handled else {
        if declined == nil {
          declined = (described, node)
        }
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
  /// order, drawn on top, first; answers the node of the one that took it. Outside an
  /// open layer, and on a passive one, none is asked.
  private func offerOutside(
    _ mouse: MouseEvent, clicks: ClickCount, skipping chain: [RuntimeNode],
    on surface: PointerSurface, asking interest: PointerInterest,
    to record: inout DispatchRecord, receive: EventReceiver
  ) -> RuntimeNode? {
    guard case .views = surface else {
      return nil
    }
    for node in outside.reversed() where !chain.contains(where: { $0 === node }) {
      guard let view = node.view as? any DescribedView,
        view.pointerInterest.contains(interest)
      else {
        continue
      }
      record.path.append(node.identity)
      let pointer = Self.pointerEvent(
        mouse, at: node, clickCount: clicks.count(for: node))
      guard let described = view.describedEvent(for: pointer),
        receive(described, node, view) == .handled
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

  /// Tells each view that asks for ``PointerInterest/watchedPresses`` of the press `mouse`
  /// it was not offered: a view outside it, and a view around `taker`. What a view answers
  /// takes nothing.
  private func offerWatched(
    _ mouse: MouseEvent, clicks: ClickCount, taker: RuntimeNode?,
    along chain: [RuntimeNode],
    to record: inout DispatchRecord, on surface: PointerSurface, receive: EventReceiver
  ) {
    guard case .views = surface else {
      return
    }
    let around = sequence(first: taker?.parent) { $0?.parent }.compactMap(\.self)
    for node in outside.reversed() where node !== taker {
      guard let view = node.view as? any DescribedView,
        view.pointerInterest.contains(.watchedPresses),
        !chain.contains(where: { $0 === node })
          || around.contains(where: { $0 === node })
      else {
        continue
      }
      var pointer = Self.pointerEvent(
        mouse, at: node, clickCount: clicks.count(for: node))
      // A view the press is not on has no cell under it: what is pressed there may be a
      // view drawn over it.
      if !chain.contains(where: { $0 === node }) {
        pointer.position = TerminalPosition(column: -1, row: -1)
      }
      guard let described = view.describedEvent(for: pointer) else {
        continue
      }
      record.path.append(node.identity)
      _ = receive(described, node, view)
    }
  }

  /// Offers `mouse` to the view that holds the pointer capture; the event reaches no other
  /// view, and none when no press is held. `isOnPressedView` says
  /// whether a press where a release landed would go to that view. Answers the node of the
  /// view when it took the event.
  @discardableResult
  private func offerCaptured(
    _ mouse: MouseEvent, clickCount: Int, following: Bool = false,
    isOnPressedView: Bool = false, to record: inout DispatchRecord,
    receive: EventReceiver
  ) -> RuntimeNode? {
    guard let capture,
      let view = capture.node.view as? any DescribedView
    else {
      return nil
    }
    let node = capture.node
    record.path = [node.identity]
    let pointer = Self.pointerEvent(
      mouse, at: node, clickCount: clickCount, following: following ? capture : nil,
      isOnPressedView: isOnPressedView)
    guard let described = view.describedEvent(for: pointer) else {
      return nil
    }
    guard receive(described, node, view) == .handled else {
      declined = (described, node)
      return nil
    }
    record.disposition = .handled
    record.handler = node.identity
    record.stage = .captured
    record.describedEvent = described
    return node
  }

  /// Offers a turn of the wheel along `chain`, innermost first, until one takes it: to
  /// each described view that asks for the wheel, and to each scroll view, which moves
  /// unless it is at the end the turn leads past or its binding refuses the move.
  private func offerWheel(
    _ mouse: MouseEvent, _ direction: MouseScrollDirection, along chain: [RuntimeNode],
    to record: inout DispatchRecord, receive: EventReceiver
  ) {
    var isFirstOffer = true
    for node in chain {
      let offers = record.path.count
      if node.holdsScrollPort, let scroller = node.view as? any _ScrollPortView {
        record.path.append(node.identity)
        if scroller.wheel(direction) == .handled {
          focus.noteUserScroll(of: node)
          record.disposition = .handled
          record.handler = node.identity
        }
      } else {
        offer(mouse, along: [node], asking: .wheel, to: &record, receive: receive)
      }
      if record.disposition == .handled {
        record.stage = isFirstOffer ? .hit : .ancestor
        return
      }
      isFirstOffer = isFirstOffer && record.path.count == offers
    }
  }
}

extension PointerRouter {
  /// Calls `visit` with each control under `node` that no other control holds, in document
  /// order, for as long as it answers `true`. Answers whether it ran through them all.
  @discardableResult
  static func visitControls(under node: RuntimeNode, _ visit: (RuntimeNode) -> Bool)
    -> Bool
  {
    for child in node.children {
      if (child.view as? any DescribedView)?.isControl == true {
        if !visit(child) {
          return false
        }
      } else if !visitControls(under: child, visit) {
        return false
      }
    }
    return true
  }

  /// The first control under `node`, in document order.
  static func firstControl(under node: RuntimeNode) -> RuntimeNode? {
    var first: RuntimeNode?
    visitControls(under: node) { control in
      first = control
      return false
    }
    return first
  }

  /// Whether a press on `view`'s label is sent to it.
  private static func isPressedByLabel(_ view: any DescribedView) -> Bool {
    view.actsOnLabelPress && view.pointerInterest.contains(.presses)
  }

  /// Whether `node` is below `holder` and in sight, with neither it nor a view between them
  /// hidden or inert.
  private static func isInReach(_ node: RuntimeNode, under holder: RuntimeNode) -> Bool {
    guard !node.clip.isEmpty else {
      return false
    }
    var current: RuntimeNode? = node
    while let view = current, view !== holder {
      if view.isHidden || (view.view as? any _InertView)?.isInert == true {
        return false
      }
      current = view.parent
    }
    return current != nil
  }

  /// `mouse` as the view at `node` meets it: its position relative to the node's frame,
  /// for a drag or a release, the press it follows from `capture`, and for a release, whether
  /// a press there would go to the node's view, `isOnPressedView`.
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
}

// MARK: - Hit testing

extension PointerRouter {
  /// The nodes of `surface` under `position`, as ``ViewGraph/hitPath(at:)`` says.
  func hitPath(at position: TerminalPosition, on surface: PointerSurface)
    -> [NodeIdentity]
  {
    hitChain(at: position, on: surface).map(\.identity)
  }

  /// The described event a primary click at `position` would send to the view `identity`
  /// names, as ``ViewGraph/pressEvent(at:to:)`` says.
  func pressEvent(
    at position: TerminalPosition, to identity: NodeIdentity, on surface: PointerSurface
  ) -> DescribedEvent? {
    var node = hitChain(at: position, on: surface).first { $0.identity == identity }
    if node == nil, let near = nearTarget(at: position, on: surface)?.node,
      near.identity == identity
    {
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

  /// The view a primary press at `position` goes to from the blank row beside it, as
  /// ``ViewGraph/nearPress(at:)`` says.
  func nearPress(at position: TerminalPosition, on surface: PointerSurface)
    -> NodeIdentity?
  {
    guard let node = nearTarget(at: position, on: surface)?.node,
      (node.view as? any DescribedView)?.pointerInterest.contains(.presses) == true
    else {
      return nil
    }
    return node.identity
  }

  /// Whether a primary press at `position`, where `chain` is the hit chain, would be
  /// offered to `node` with no view taking it before, in the order
  /// ``routePress(_:button:clicks:along:to:on:receive:)`` offers a press, a view taking
  /// it when it has an event for it.
  private func pressReaches(
    _ node: RuntimeNode, at position: TerminalPosition, along chain: [RuntimeNode],
    on surface: PointerSurface
  ) -> Bool {
    guard case .views = surface else {
      return chain.contains { $0 === node }
    }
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
    let outside = self.outside.reversed().lazy.filter { candidate in
      !chain.contains { $0 === candidate }
    }
    if let taker = first(of: outside, asking: .outsidePresses)
      ?? first(of: chain, asking: .presses)
    {
      return taker === node
    }
    return nearTarget(at: position, on: surface)
      .flatMap { first(of: [$0.node], asking: .presses) } === node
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
    at position: TerminalPosition, on surface: PointerSurface
  ) -> (node: RuntimeNode, chain: [RuntimeNode])? {
    guard case .views(let root) = surface else {
      return nil
    }
    for row in [position.row + 1, position.row - 1] {
      let chain = hitChain(
        at: TerminalPosition(column: position.column, row: row), on: surface)
      for node in chain {
        guard let view = node.view as? any DescribedView else {
          continue
        }
        if view.takesNearPresses(in: node.environment) {
          return isRowBlank(position.row, across: node, root: root) ? (node, chain) : nil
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
  private func isRowBlank(
    _ row: Int, across node: RuntimeNode, root: RuntimeNode
  ) -> Bool {
    let columns = node.clip.origin.column..<node.clip.maxColumn
    return columns.allSatisfy { column in
      let position = TerminalPosition(column: column, row: row)
      guard root.hitBounds?.contains(position) == true,
        let hit = deepestTarget(at: position, in: root, passingBlanks: true)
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
  /// The owner of a layer the position is outside of is the only node on the chain.
  private func hitChain(
    at position: TerminalPosition, on surface: PointerSurface, wheel: Bool = false
  ) -> [RuntimeNode] {
    let root: RuntimeNode
    switch surface {
    case .covered:
      return []
    case .owner(let owner):
      return [owner]
    case .passive(let node), .views(let node):
      root = node
    }
    var chain: [RuntimeNode] = []
    var node =
      root.hitBounds?.contains(position) == true
      ? deepestTarget(at: position, in: root, wheel: wheel) : nil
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
    walkVisits += 1
    // The cells a child is grabbed by are its own, whatever its siblings draw there: the
    // one of them drawn at the position first, then one that reaches it from beside.
    if !wheel, node.holdsGrabClip,
      let grabbed = node.children.last(where: {
        !$0.isHidden && $0.grabClip != nil && $0.clip.contains(position)
      })
        ?? node.children.last(where: {
          !$0.isHidden && $0.grabClip?.contains(position) == true
        })
    {
      return grabbed
    }
    for child in node.children.reversed()
    where !child.isHidden && child.hitBounds?.contains(position) == true {
      if let hit = deepestTarget(
        at: position, in: child, wheel: wheel, passingBlanks: passingBlanks)
      {
        return hit
      }
    }
    let isTarget = node.isHitTarget || (wheel && node.takesWheel)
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
}
