import TesseraCore

/// The times a ``TimelineView`` hands its content, each counted from the program's first frame.
public struct TimelineContext: Equatable, Sendable {
  /// The time since the program's first frame.
  public let now: Duration

  /// The time at which the timeline view appeared.
  ///
  /// It stays for as long as the view does, through every beat and update, and starts again
  /// when the view gets a new `id(_:)`.
  public let appeared: Duration
}

/// A view whose content is a function of the time, evaluated at each beat of a schedule.
///
/// This is how a program reads time. The content gets the time together with the ticks, so
/// no view draws a time that stands still:
///
/// ```swift
/// TimelineView(.every(.seconds(1))) { context in
///   Text("\((context.now - context.appeared).components.seconds) s since the retry")
/// }
/// .id(attempt)
/// ```
///
/// The schedule is a `TickRequirement`: `every(_:until:)` beats at the whole multiples of an
/// interval, counted from the program's first frame, and once more at its end, so the
/// finished state is always drawn; `at(_:)` beats once, and `none` never. A beat evaluates
/// the content alone, not the program's root, and a program that wakes late evaluates it
/// once, for the present. The content is also evaluated, with the time then, whenever a
/// change of the program's own evaluates the view, which may give it another schedule.
///
/// ``TimelineContext/appeared`` is when the view appeared, so the time since something
/// happened needs no timer in the model: it is `now - appeared` under an `id(_:)` that
/// changes when it happens. The views in the content keep their state from beat to beat.
///
/// While the view is hidden, or its cells are all scrolled or clipped out of sight, it asks
/// for no ticks, and it is brought up to date when it comes back. Content that is empty has
/// no cells to clip away, so the view keeps asking while nothing hides it. A described
/// surface is sent what the content holds, and ticks for it as a terminal does, since here
/// the change is the content.
public struct TimelineView<Content: View>: View {
  private let content: (TimelineContext) -> Content
  private let schedule: TickRequirement

  /// When the view appeared, which its node keeps.
  package var viewState: Duration?

  /// The content, evaluated with the time it is read at.
  public var body: some View {
    EnvironmentReader { [content, appeared = viewState] environment in
      let now = environment.now
      return content(TimelineContext(now: now, appeared: appeared ?? now))
    }
  }

  /// Creates a view that evaluates `content` at each beat of `schedule`.
  public init(
    _ schedule: TickRequirement,
    @ViewBuilder content: @escaping (TimelineContext) -> Content
  ) {
    self.schedule = schedule
    self.content = content
  }
}

/// A described view for its state and its ticks, and no node of the described tree: its
/// content stands in its place there.
extension TimelineView: _DescriptionWalkable, StatefulView {
  package var _descriptionWalkTreatment: _DescriptionWalkTreatment {
    .passThrough
  }

  package var viewDescription: ViewDescription {
    ViewDescription(role: "timeline")
  }

  package func reconcile(
    _ state: inout Duration?, isFocused: Bool, in environment: EnvironmentValues
  ) {
    if state == nil {
      state = environment.now
    }
  }

  package func tickRequirement(
    state: Duration?, in environment: EnvironmentValues
  ) -> TickRequirement {
    environment.surfaceKind == .described && environment.isStyleDrawing ? .none : schedule
  }
}

private enum IsStyleDrawingKey: EnvironmentKey {
  static var defaultValue: Bool { false }
}

extension EnvironmentValues {
  /// Whether the views here are what a program's style draws of a control. A described
  /// surface draws the control itself and is sent none of them, so none ticks there.
  var isStyleDrawing: Bool {
    get { self[IsStyleDrawingKey.self] }
    set { self[IsStyleDrawingKey.self] = newValue }
  }
}
