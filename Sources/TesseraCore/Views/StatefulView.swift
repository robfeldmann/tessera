import TesseraTerminalCore

/// A described view that holds state of its own, which the graph keeps for its node rather
/// than the app: a list's cursor, a tree's open rows, a menu bar's open menu.
///
/// The view stores the state in ``viewState``, and the graph writes the node's current
/// state there before anything reads the view, so the body, ``DescribedView/isFocusable``,
/// ``DescribedView/declaredKeys``, ``DescribedView/pointerInterest``, both
/// `describedEvent(for:)` methods and ``DescribedView/viewDescription`` all read it as a
/// stored property. The value the app builds holds a placeholder that no reader sees.
///
/// A node starts with ``makeViewState()``, keeps its state across updates while it lives,
/// including while it is hidden or unfocused, and drops it when it leaves the graph or its
/// view changes type. ``receive(_:state:)`` is where an event changes the state; a change
/// brings that node alone up to date before the graph next lays out, evaluating its body
/// again without evaluating the app's root or any other view's body, except that a change
/// that starts or ends a capture of input also evaluates the focused view's body, which
/// draws unfocused while another view captures. Before every body
/// evaluation the graph hands the state to ``reconcile(_:isFocused:in:)`` with the current
/// value of the view, so the view can clamp a cursor to rows that shrank or drop an open
/// id that is gone.
package protocol StatefulView: DescribedView {
  /// The view's own state: a value with transition functions, compared to tell a change.
  associatedtype ViewState: Equatable, Sendable

  /// The node's current state, which the graph writes before it reads the view.
  var viewState: ViewState { get set }

  /// Named values of the state for tools, such as a cursor and the open rows, in the
  /// description's value type; empty unless the view says otherwise.
  var stateDescription: [String: DescriptionValue] { get }

  /// The described event the view sends itself once ``reconcile(_:isFocused:in:)`` found
  /// something the program has to be told, such as that an edit ended with the focus;
  /// `nil`, unless the view says otherwise, when there is nothing to tell.
  ///
  /// Reconciling must not run the program, so the view keeps in its state what it owes.
  /// The graph reads this after each reconcile of a node that was there before, and hands
  /// the event to ``receive(_:state:asking:)`` once the graph has settled. The view tells
  /// the program there and answers `nil` here afterwards.
  var owedEvent: DescribedEvent? { get }

  /// Whether a graph that routes no input, under a described surface, sends the
  /// ``owedEvent`` too, as it does for one that comes of time or of the program and not of
  /// the focus such a graph does not have; `false` unless the view says otherwise.
  var owesWithoutInput: Bool { get }

  /// The state a new node of this view starts with, computed from the view's value;
  /// ``viewState`` as the view was built unless the view says otherwise.
  func makeViewState() -> ViewState

  /// Brings `state` in line with this value of the view, before the body reads it.
  ///
  /// The graph calls this only when it is about to evaluate the node's body: a new node,
  /// a value of the view unequal to the last, a change of environment or focus, and a
  /// change ``receive(_:state:)`` made. A value equal to the last costs no call; a view
  /// holding closures is never equal to the last unless its `==` leaves them out, so
  /// keep this cheap. The view this
  /// is called on already holds `state` as ``viewState``, so what it derives from the
  /// state, such as a tree's visible rows, is current. `isFocused` is whether the view
  /// holds the graph's focus, so a view can close what it opened when focus leaves it; a
  /// graph that routes no input, under a described surface, always says `false`, so a view
  /// must not read that as focus leaving. It must be idempotent; it does nothing unless
  /// the view says so.
  func reconcile(_ state: inout ViewState, isFocused: Bool)

  /// Brings `state` in line as ``reconcile(_:isFocused:)`` does, and may read the view's
  /// `environment`, such as the time in ``EnvironmentValues/now``, to keep when it
  /// appeared.
  ///
  /// This is what the graph calls. A view that reads its environment implements this in
  /// place of ``reconcile(_:isFocused:)``, which it calls by default.
  func reconcile(
    _ state: inout ViewState, isFocused: Bool, in environment: EnvironmentValues
  )

  /// When the view's body is to be evaluated again as time passes, as
  /// ``DescribedView/tickRequirement(in:)`` says, for the node's current `state`; never,
  /// unless the view says so.
  func tickRequirement(
    state: ViewState, in environment: EnvironmentValues
  ) -> TickRequirement

  /// Takes a described event, as ``DescribedView/receive(_:)`` does, and may change
  /// `state` as well as report to the app through its closures and bindings.
  ///
  /// The graph keeps a changed `state` whatever the answer. Unless the view says
  /// otherwise this calls ``DescribedView/receive(_:)`` and changes nothing.
  func receive(_ event: DescribedEvent, state: inout ViewState) -> EventDisposition

  /// Takes a described event as ``receive(_:state:)`` does, and may ask something of the
  /// host, as ``DescribedView/receive(_:asking:)`` says.
  ///
  /// This is what the graph calls for a stateful view. A kind that asks something of the
  /// host implements this in place of ``receive(_:state:)``; by default it calls
  /// ``receive(_:state:)`` and asks nothing. A stateful view's
  /// ``DescribedView/receive(_:asking:)`` is never called: ``receive(_:state:)`` comes
  /// between the two and has no request to pass on.
  func receive(
    _ event: DescribedEvent, state: inout ViewState, asking host: inout HostRequests
  ) -> EventDisposition
}

extension StatefulView {
  /// No named values.
  package var stateDescription: [String: DescriptionValue] {
    [:]
  }

  /// Nothing to tell the program.
  package var owedEvent: DescribedEvent? { nil }

  /// An event of the focus.
  package var owesWithoutInput: Bool { false }

  /// The state the view was built with.
  package func makeViewState() -> ViewState {
    viewState
  }

  /// Leaves the state as it is.
  package func reconcile(_ state: inout ViewState, isFocused: Bool) {}

  /// Hands the state to ``reconcile(_:isFocused:)`` and reads nothing of the environment.
  package func reconcile(
    _ state: inout ViewState, isFocused: Bool, in environment: EnvironmentValues
  ) {
    reconcile(&state, isFocused: isFocused)
  }

  /// A view that draws the same whatever the time.
  package func tickRequirement(
    state: ViewState, in environment: EnvironmentValues
  ) -> TickRequirement {
    .none
  }

  /// What ``tickRequirement(state:in:)`` answers for the state the view holds.
  package func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    tickRequirement(state: viewState, in: environment)
  }

  /// Hands the event to ``DescribedView/receive(_:)`` and changes no state.
  package func receive(
    _ event: DescribedEvent,
    state: inout ViewState
  ) -> EventDisposition {
    receive(event)
  }

  /// Hands the event to ``receive(_:state:)`` and asks nothing of the host.
  package func receive(
    _ event: DescribedEvent, state: inout ViewState, asking host: inout HostRequests
  ) -> EventDisposition {
    receive(event, state: &state)
  }

  /// This value holding the state of `old` when it is a value of the same view, or a new
  /// state otherwise.
  func _adoptingViewState(from old: (any View)?) -> Self {
    var copy = self
    copy.viewState = (old as? Self)?.viewState ?? makeViewState()
    return copy
  }

  /// This value, which already holds the node's state, with that state reconciled with
  /// it, so what ``reconcile(_:isFocused:in:)`` reads through ``viewState`` is current.
  func _reconciled(isFocused: Bool, in environment: EnvironmentValues) -> Self {
    // The reconciled state is kept even where it equals the old one. It may share storage
    // with what the view was built from, which its next comparison then answers at once.
    var copy = self
    reconcile(&copy.viewState, isFocused: isFocused, in: environment)
    return copy
  }

  /// Hands `event` to ``receive(_:state:asking:)`` with the current state, and answers this
  /// value holding the new state, or `nil` when the state did not change.
  func _receiving(
    _ event: DescribedEvent,
    disposition: inout EventDisposition,
    asking host: inout HostRequests
  ) -> (any StatefulView)? {
    var state = viewState
    disposition = receive(event, state: &state, asking: &host)
    guard state != viewState else {
      return nil
    }
    var copy = self
    copy.viewState = state
    return copy
  }
}

/// A view that counts from when what it opens was first in sight: a toast, whose time starts
/// then.
///
/// The graph tells it in the walk that follows each layout, once a layer it opened was given
/// a frame. Under a described surface, which finds the place itself, it is enough that the
/// layout does not hide the view. Nothing is evaluated for it, so only the view's tick
/// requirement, its ``hasLeft(at:)`` and a later evaluation may depend on it.
package protocol SightAwareView: DescribedView {
  /// Notes that what the view opens is in sight at `now`. The graph calls this after every
  /// layout, so all calls but the first change nothing.
  func see(at now: Duration)

  /// Whether what the view shows has left by `now`, so that a described surface is sent
  /// its page without it. It asks for no tick: the next page sent leaves it out.
  func hasLeft(at now: Duration) -> Bool
}

/// A ``StatefulView`` with something that only one view in sight has at a time: the right to
/// draw the toasts of an app.
///
/// After each layout the graph tells the views the layout hides, and then the others, so a
/// view that comes into sight finds free what one that left it had. The body of a view that
/// says so is evaluated again in the same frame.
package protocol SightClaimingView: StatefulView {
  /// Takes what there is one of, when it is free and the view is in sight, and gives it up
  /// when the layout hides the view, and when the view is gone. `now` is the time of the
  /// graph. Answers whether that puts the body out of date.
  func claim(
    _ state: inout ViewState, isInSight: Bool, at now: Duration,
    in environment: EnvironmentValues
  ) -> Bool
}

extension SightClaimingView {
  /// This value after ``claim(_:isInSight:at:in:)``, and what that answered.
  func _claiming(
    isInSight: Bool, at now: Duration, in environment: EnvironmentValues
  ) -> (view: Self, isOutdated: Bool) {
    var copy = self
    let isOutdated = claim(
      &copy.viewState, isInSight: isInSight, at: now, in: environment)
    return (copy, isOutdated)
  }
}

/// Where a node was last laid out: the size of its frame, the part of that frame that is
/// on screen, and the environment it is drawn in.
package struct LaidOutGeometry: Equatable {
  /// The size of the node's frame, which is the size of its content: a view in a scroll
  /// view or one that overflows its parent has the whole frame here, not what shows.
  package var size: TerminalSize

  /// The node's frame cut by its clip, in the node's own coordinates: its origin is the
  /// first column and row of the view that shows, and `(0, 0)` when the whole view does.
  /// It is empty, with its origin at `(0, 0)`, when none of the view shows.
  package var visible: Rect

  /// The node's environment: a view whose layout depends on what it reads there, such as
  /// the charset or a look, plans it again the way it was drawn.
  package var environment: EnvironmentValues

  /// The charset in the node's environment, the one its cells are drawn in.
  package var charset: Charset { environment.charset }

  /// The geometry of a node drawn in an environment that says nothing but `charset`.
  package init(size: TerminalSize, visible: Rect, charset: Charset) {
    self.size = size
    self.visible = visible
    environment = EnvironmentValues()
    environment.charset = charset
  }

  /// The geometry of a node placed at `frame`, clipped to `clip`, both in the graph's
  /// coordinates, and drawn in `environment`.
  init(frame: Rect, clip: Rect, environment: EnvironmentValues) {
    self.environment = environment
    size = frame.size
    if let shown = frame.intersection(clip) {
      visible = Rect(
        column: shown.origin.column - frame.origin.column,
        row: shown.origin.row - frame.origin.row,
        columns: shown.size.columns,
        rows: shown.size.rows
      )
    } else {
      visible = Rect(column: 0, row: 0, columns: 0, rows: 0)
    }
  }

  package static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.size == rhs.size && lhs.visible == rhs.visible
      && lhs.environment._hasEqualValues(as: rhs.environment)
  }
}

/// A ``StatefulView`` that reads where its node was last laid out, where it declares keys
/// and takes events: a table that pages by the rows that show and binds a button cell's
/// key only while its column is drawn on screen, a row of buttons that binds only the keys
/// of the buttons its width left visible, a breadcrumb that folds what the width hides.
///
/// The graph writes ``laidOut`` right after each layout pass, in the walk that collects the
/// focus order, the pointer input and the declared keys, before it reads any of them, so
/// what the view declares and what its `receive` does match the layout the user sees;
/// routing lays the graph out before it dispatches, so an event meets the geometry of the
/// frame on screen. It holds the size of the frame and the part of it on screen, which
/// differ for a view in a scroll view or one that overflows its parent, and it is refreshed
/// when either changes: a scroll moves the visible part and leaves the size. It is `nil`
/// before the node's first layout, for a node that is hidden from the start, and always in
/// a graph that routes no input, under a described surface, where the terminal owns the
/// size. A node that is hidden keeps the geometry of its last layout and is told its new
/// one when it is shown. A node that is placed but wholly out of sight has an empty
/// ``LaidOutGeometry/visible``; it is not visible, so it asks for no pointer input until it
/// comes back, it is in the focus order only while a scroll view alone holds it out of
/// sight, and it declares no keys unless it has focus or holds the focused view, which
/// keeps focus and its keys out of sight.
///
/// The write is not a state change and costs no body evaluation: it happens in the walk
/// the graph already makes after a layout, only for a node whose geometry differs from the
/// one it holds. The graph then settles the views that read the declared keys, which
/// happens after every layout pass whenever one exists, so the legend follows a resize or a
/// scroll; the key offers and the projection are computed when asked. That settling is
/// capped at a few passes per layout, so keys that change the layout in a way that changes
/// the keys again, such as a legend that gets shorter when it shows a key and so gives the
/// view the room that removes it, can leave the last pass unsettled: what the reader draws
/// then is one layout behind the keys. A legend that grows with its keys, which is the usual
/// case, settles.
///
/// Only the view's key declarations and `receive` may depend on the geometry.
/// ``DescribedView/isFocusable``, ``DescribedView/pointerInterest`` and
/// ``DescribedView/capturesInput`` must not: focus, pointer input and capture are modes a
/// view enters through its state, never because it was resized. The graph asserts, in debug
/// builds, where it writes the geometry, that the view answers the first two the same with
/// and without it, and decides who captures from the view as it is before its first
/// layout. The body and ``StatefulView/reconcile(_:isFocused:)`` run before layout and see
/// the last geometry, in the environment the node has now, and the graph evaluates the body
/// again after layout only when the size changes, for a view whose ``bodyReadsLaidOutSize``
/// says so. A view never writes state while it is drawn or measured; it changes state only
/// in `reconcile` and `receive`.
///
/// Being told the geometry is opt-in (`SizeAwareView`), not a requirement of every
/// stateful view: a requirement would cost every view a write on each layout.
package protocol SizeAwareView: StatefulView {
  /// Whether the body is built from the size the node was last laid out at, as the rows of
  /// a layer can be: the graph then evaluates the body again after a layout that changed
  /// the size, never for a scroll or a move, and lays out again. Only what a layer of the
  /// view holds may depend on it, never the view's own size, which would answer the size
  /// it was built from with another; the passes of one layout are capped, so such a view
  /// ends a layout behind. It costs a pass, so it is `true` only while the body reads it. A
  /// graph that routes no input tells no size, and the body stays as before a first layout.
  var bodyReadsLaidOutSize: Bool { get }
  /// Whether it draws a control, takes focus, or declares keys by whether there are words
  /// to copy under it, which the graph then notes in its state.
  var readsMarkedWords: Bool { get }
  /// Whether the body is built from the part of the node that is on screen, so that the
  /// graph evaluates it again after a layout that changed that part, as a scroll does. It
  /// costs a pass each time, so it is `true` only while the body reads it, and nothing a
  /// body builds from it may change what is in sight.
  var bodyReadsLaidOutSight: Bool { get }
  /// Where the node was last laid out; `nil` before the first layout.
  var laidOut: LaidOutGeometry? { get set }
  /// Notes in `state` whether ``HostRequests/copyMarkedText()`` would find words under the
  /// node; told after each layout to a view whose ``readsMarkedWords`` is true. A change
  /// of `state` has the body evaluated and laid out again in the same frame.
  func noteMarkedWords(_ hasWords: Bool, in state: inout ViewState)
}

extension SizeAwareView {
  package var bodyReadsLaidOutSize: Bool {
    false
  }

  package var readsMarkedWords: Bool {
    false
  }

  package var bodyReadsLaidOutSight: Bool {
    false
  }

  /// The size of the node's frame at the last layout; `nil` before the first one.
  package var laidOutSize: TerminalSize? {
    laidOut?.size
  }

  /// The part of the node's frame that was on screen at the last layout, in the node's
  /// coordinates; `nil` before the first layout.
  package var visibleRect: Rect? {
    laidOut?.visible
  }

  /// This value holding the geometry of `old` when it is a value of the same view, as
  /// drawn in `environment`, the node's now.
  func _adoptingLaidOut(from old: (any View)?, in environment: EnvironmentValues) -> Self
  {
    var copy = self
    copy.laidOut = (old as? Self)?.laidOut
    copy.laidOut?.environment = environment
    return copy
  }

  /// This value holding the state that noted `hasWords`, or `nil` when it did not change.
  func _notingMarkedWords(_ hasWords: Bool) -> Self? {
    var state = viewState
    noteMarkedWords(hasWords, in: &state)
    guard state != viewState else {
      return nil
    }
    var copy = self
    copy.viewState = state
    return copy
  }

  /// This value holding `geometry`, or `nil` when it holds it already.
  func _laidOut(at geometry: LaidOutGeometry) -> Self? {
    guard laidOut != geometry else {
      return nil
    }
    var copy = self
    copy.laidOut = geometry
    return copy
  }

  /// Whether this value answers ``DescribedView/isFocusable`` and
  /// ``DescribedView/pointerInterest`` as it does without its geometry, which a kind must.
  func _ignoresLaidOutForFocusAndPointer() -> Bool {
    let plain = _withoutLaidOut()
    return isFocusable == plain.isFocusable && pointerInterest == plain.pointerInterest
  }

  /// This value as it is before its first layout, for the questions the graph asks without
  /// the geometry.
  func _withoutLaidOut() -> any DescribedView {
    var copy = self
    copy.laidOut = nil
    return copy
  }

  package func noteMarkedWords(_ hasWords: Bool, in state: inout ViewState) {}
}
