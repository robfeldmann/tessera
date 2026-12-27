/// A ``StatefulView`` that keeps when it last copied, to say so for a while: a block
/// with a button over its source.
///
/// The graph tells it of each copy the host accepts from it, and of one from a
/// ``CopyForwardingView`` that it holds, so it learns of a copy whichever of its views
/// took the event.
package protocol CopyNotingView: StatefulView {
  /// Notes in `state` that a copy was sent to the host at `now`.
  func noteCopy(_ state: inout ViewState, at now: Duration)
}

/// A view that copies on behalf of the nearest ``CopyNotingView`` around it, as the
/// button over a block does.
package protocol CopyForwardingView: View {}

extension CopyNotingView {
  /// This value holding the state that noted the copy, or `nil` when it did not change.
  func _notingCopy(at now: Duration) -> (any StatefulView)? {
    var state = viewState
    noteCopy(&state, at: now)
    guard state != viewState else {
      return nil
    }
    var copy = self
    copy.viewState = state
    return copy
  }
}
