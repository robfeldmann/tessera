import TesseraCore

/// A calendar to pick a day or a range from (`calendar`): a month grid, or presets beside
/// a week strip.
@_spi(Kinds) public struct CalendarView: KindView {
  package static var role: String { "calendarView" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("selection", \.selection),
      KindProp("range", \.isRange),
      KindProp("month", \.month),
      KindProp("today", \.today),
      KindProp("earliest", \.earliest),
      KindProp("latest", \.latest),
      KindProp("weekStart", \.weekStart),
      KindProp("marks", \.marks),
      KindProp("cursor", \.cursor),
      KindProp("presets", \.presets),
      KindProp("preset", \.preset),
      KindProp("note", \.note),
    ]
  }

  /// The calendar's look.
  public var variant: CalendarVariant?
  /// The selected day, or the ends of the selected range.
  public var selection: CalendarValue?
  /// Whether the calendar picks a range of two days instead of one.
  public var isRange = false
  /// The month shown, `YYYY-MM`.
  public var month: String?
  /// The day ringed as today, `YYYY-MM-DD`.
  public var today: String?
  /// The first day that can be picked.
  public var earliest: String?
  /// The last day that can be picked.
  public var latest: String?
  /// The first column of the month grid.
  public var weekStart: CalendarWeekStart?
  /// The days carrying a dot.
  public var marks: [CalendarMark] = []
  /// The day the keys are on, drawn with a focus ring.
  public var cursor: String?
  /// The presets in the week look's column; none hides the column.
  public var presets: [CalendarPreset] = []
  /// The id of the active preset.
  public var preset: String?
  /// A muted line under the days.
  public var note: String?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A calendar whose selection is `selection`.
  public init(_ selection: CalendarValue? = nil) {
    self.selection = selection
  }

  /// This calendar's look.
  public func variant(_ variant: CalendarVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This week calendar with `presets` in the column beside its strip; an empty list hides
  /// the column.
  public func presets(_ presets: [CalendarPreset]) -> Self {
    setting(\.presets, presets)
  }

  /// This calendar with the preset whose id is `id` active.
  public func preset(_ id: String?) -> Self {
    setting(\.preset, id)
  }

  /// This calendar choosing a range of two days instead of one.
  public func range(_ range: Bool = true) -> Self {
    setting(\.isRange, range)
  }

  /// This calendar showing `month`, `YYYY-MM`.
  public func month(_ month: String) -> Self {
    setting(\.month, month)
  }

  /// This calendar ringing `day` as today.
  public func today(_ day: String) -> Self {
    setting(\.today, day)
  }

  /// This calendar refusing days before `day`, which it dims.
  public func earliest(_ day: String?) -> Self {
    setting(\.earliest, day)
  }

  /// This calendar refusing days after `day`, which it dims.
  public func latest(_ day: String?) -> Self {
    setting(\.latest, day)
  }

  /// This calendar's month grid starting its weeks on `day`.
  public func weekStart(_ day: CalendarWeekStart) -> Self {
    setting(\.weekStart, day)
  }

  /// This calendar with a dot on each of `marks`.
  public func marks(_ marks: [CalendarMark]) -> Self {
    setting(\.marks, marks)
  }

  /// This calendar with `cursor` as the day its keys are on, drawn with a focus ring.
  public func cursor(_ day: String) -> Self {
    setting(\.cursor, day)
  }

  /// This calendar with `note` as a muted line under its days.
  public func note(_ note: String) -> Self {
    setting(\.note, note)
  }
}
