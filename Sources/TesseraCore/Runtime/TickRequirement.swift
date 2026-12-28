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

  /// Beats at the whole multiples of an interval, counted from time zero. When `until` is
  /// given they end there, with one last beat at that instant, on a multiple or not.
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
      guard let end, beat > end else {
        return beat
      }
      return end > now ? end : nil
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

  /// Whether the environment variables `variables` turn motion off, as a
  /// `TESSERA_REDUCE_MOTION` that is not empty does. A host reads them as it starts and
  /// sets ``reducesMotion`` for its whole tree.
  package static func reducesMotion(variables: [String: String]) -> Bool {
    variables["TESSERA_REDUCE_MOTION"]?.isEmpty == false
  }
}

extension View {
  /// This view with motion turned off, or with `false` turned on, whatever the person
  /// running the program set in `TESSERA_REDUCE_MOTION`.
  ///
  /// With motion off nothing in the view moves for looks alone: a spinner keeps its first
  /// frame, a shimmer has no band, a skeleton neither sweeps nor pulses, and a rate goes to
  /// a new value at once, and none of them asks for a tick. What changes is content goes on
  /// as before: a running timer counts, a `TimelineView` follows its schedule, and a toast
  /// leaves when its time is up. A described surface animates these views itself, so this
  /// changes nothing there.
  ///
  /// ```swift
  /// Spinner("Syncing").reducesMotion()
  /// ```
  ///
  /// - Parameter reducesMotion: Whether motion is off in the view and the views in it:
  ///   `true` by default.
  public func reducesMotion(_ reducesMotion: Bool = true) -> some View {
    environment(\.reducesMotion, reducesMotion)
  }
}
