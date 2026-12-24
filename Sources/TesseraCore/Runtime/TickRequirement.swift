/// When a view asks to be brought up to date by the passing of time.
///
/// Every instant is a time of the graph's clock, counted from the program's first frame.
/// A view declares one, and the graph asks its host for the earliest instant of the views
/// in sight; none of them holds a timer. A view derives what it draws from the time it
/// reads, so an instant that is met late, or missed with others, costs one evaluation.
///
/// A view is in sight while a cell of it is. A view with a body whose own frame has no
/// cells, such as one that is empty until its instant or one that only holds a layer open,
/// has nothing to clip away, so it is heeded while nothing hides it; a leaf of no cells is
/// not, since time never changes its size. A view with cells that are all clipped or
/// scrolled away is not asked for until it comes back.
public enum TickRequirement: Equatable, Sendable {
  /// One instant.
  case at(Duration)

  /// Beats at the whole multiples of an interval, counted from time zero, up to and
  /// including `until` when it is given.
  ///
  /// Views with the same interval beat together, whenever each of them appeared. An
  /// interval of zero or less never beats.
  ///
  /// No interval is too short to ask for. A live program draws once a beat, so an interval
  /// shorter than a frame a person can see costs processor time for nothing.
  case every(Duration, until: Duration? = nil)

  /// The view draws the same whatever the time.
  case none

  /// Whether the instants asked for come to an end, so that waiting for them does too.
  package var isBounded: Bool {
    switch self {
    case .at, .none: true
    case .every(_, let end): end != nil
    }
  }

  /// The first instant asked for that is later than `now`, or `nil` when none is left.
  package func next(after now: Duration) -> Duration? {
    switch self {
    case .at(let instant):
      return instant > now ? instant : nil
    case .every(let interval, let end):
      guard interval > .zero else {
        return nil
      }
      let elapsed = now.attoseconds
      let length = interval.attoseconds
      let beat = Duration(attoseconds: elapsed - elapsed % length + length)
      if let end, beat > end {
        return nil
      }
      return beat
    case .none:
      return nil
    }
  }

  /// This requirement for a view that moves for looks alone, such as a spinner:
  /// ``none`` on a described surface, which animates such views itself, and where motion
  /// is reduced, where such a view stays still.
  package func decorative(in environment: EnvironmentValues) -> Self {
    environment.surfaceKind == .described || environment.reducesMotion ? .none : self
  }
}

private enum ReducesMotionKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether nothing moves for looks alone: a view that moves so draws its still state and
  /// asks for no ticks. A view whose change is its content, such as a running timer, goes
  /// on as before.
  package var reducesMotion: Bool {
    get { self[ReducesMotionKey.self] }
    set { self[ReducesMotionKey.self] = newValue }
  }
}
