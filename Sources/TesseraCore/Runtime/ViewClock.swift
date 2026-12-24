/// The time a graph's views read, which stands still until the graph's host advances it.
///
/// The environment holds the clock itself, equal only to itself, so a new time makes no
/// environment unequal to the last and invalidates nothing. A view is brought up to date
/// at a time only when it asks for it with a ``TickRequirement``.
package final class ViewClock: Equatable {
  /// The time since the program's first frame.
  package private(set) var now: Duration = .zero

  package static func == (lhs: ViewClock, rhs: ViewClock) -> Bool {
    lhs === rhs
  }

  /// Moves the clock on to `time`, which is later than ``now``.
  func advance(to time: Duration) {
    assert(time > now, "A view's clock only moves on.")
    now = time
  }
}

private enum ViewClockKey: EnvironmentKey {
  static var defaultValue: ViewClock? { nil }
}

extension EnvironmentValues {
  /// The clock of the graph that draws the view.
  var viewClock: ViewClock? {
    get { self[ViewClockKey.self] }
    set { self[ViewClockKey.self] = newValue }
  }

  /// The time on the graph's clock at the moment of the call, counted from the program's
  /// first frame; zero outside a graph.
  ///
  /// Reading it subscribes to nothing. A view that draws from it declares when it is next
  /// to be brought up to date, in its `tickRequirement`, or it draws a time that stands
  /// still.
  package var now: Duration {
    viewClock?.now ?? .zero
  }
}
