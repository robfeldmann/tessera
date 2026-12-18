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
/// again without evaluating the app's root or any other view's body. Before every body
/// evaluation the graph hands the state to ``reconcile(_:isFocused:)`` with the current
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

  /// Takes a described event, as ``DescribedView/receive(_:)`` does, and may change
  /// `state` as well as report to the app through its closures and bindings.
  ///
  /// The graph keeps a changed `state` whatever the answer. Unless the view says
  /// otherwise this calls ``DescribedView/receive(_:)`` and changes nothing.
  func receive(_ event: DescribedEvent, state: inout ViewState) -> EventDisposition
}

extension StatefulView {
  /// No named values.
  package var stateDescription: [String: DescriptionValue] {
    [:]
  }

  /// The state the view was built with.
  package func makeViewState() -> ViewState {
    viewState
  }

  /// Leaves the state as it is.
  package func reconcile(_ state: inout ViewState, isFocused: Bool) {}

  /// Hands the event to ``DescribedView/receive(_:)`` and changes no state.
  package func receive(
    _ event: DescribedEvent,
    state: inout ViewState
  ) -> EventDisposition {
    receive(event)
  }

  /// This value holding the state of `old` when it is a value of the same view, or a new
  /// state otherwise.
  func _adoptingViewState(from old: (any View)?) -> Self {
    var copy = self
    copy.viewState = (old as? Self)?.viewState ?? makeViewState()
    return copy
  }

  /// This value, which already holds the node's state, with that state reconciled with
  /// it, so what ``reconcile(_:isFocused:)`` reads through ``viewState`` is current.
  func _reconciled(isFocused: Bool) -> Self {
    var state = viewState
    reconcile(&state, isFocused: isFocused)
    guard state != viewState else {
      return self
    }
    var copy = self
    copy.viewState = state
    return copy
  }

  /// Hands `event` to ``receive(_:state:)`` with the current state, and answers this
  /// value holding the new state, or `nil` when the state did not change.
  func _receiving(
    _ event: DescribedEvent,
    disposition: inout EventDisposition
  ) -> (any StatefulView)? {
    var state = viewState
    disposition = receive(event, state: &state)
    guard state != viewState else {
      return nil
    }
    var copy = self
    copy.viewState = state
    return copy
  }
}
