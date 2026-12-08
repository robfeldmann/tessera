import TesseraCore

/// A field that opens a calendar to pick a day or a range from (`date`).
@_spi(Kinds) public struct DateView: KindView {
  package static var role: String { "dateView" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("selection", \.selection),
      KindProp("range", \.isRange),
      KindProp("open", \.isOpen),
      KindProp("placeholder", \.placeholder),
      KindProp("month", \.month),
      KindProp("today", \.today),
      KindProp("earliest", \.earliest),
      KindProp("latest", \.latest),
      KindProp("weekStart", \.weekStart),
      KindProp("marks", \.marks),
      KindProp("cursor", \.cursor),
      KindProp("note", \.note),
    ]
  }

  /// The selected day, or the ends of the selected range.
  public var selection: CalendarValue?
  /// Whether the field picks a range of two days instead of one.
  public var isRange = false
  /// Whether the popover shows.
  public var isOpen = false
  /// The text shown in the field without a selection.
  public var placeholder: String?
  /// The month the popover shows, `YYYY-MM`.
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
  /// A muted line under the days.
  public var note: String?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A date field whose selection is `selection`.
  public init(_ selection: CalendarValue? = nil) {
    self.selection = selection
  }

  /// This date field with its popover showing when `on` is true.
  public func open(_ on: Bool = true) -> Self {
    setting(\.isOpen, on)
  }

  /// This date field showing `placeholder` without a selection.
  public func placeholder(_ placeholder: String) -> Self {
    setting(\.placeholder, placeholder)
  }

  /// This date field choosing a range of two days instead of one.
  public func range(_ range: Bool = true) -> Self {
    setting(\.isRange, range)
  }

  /// This date field showing `month`, `YYYY-MM`.
  public func month(_ month: String) -> Self {
    setting(\.month, month)
  }

  /// This date field ringing `day` as today.
  public func today(_ day: String) -> Self {
    setting(\.today, day)
  }

  /// This date field refusing days before `day`, which it dims.
  public func earliest(_ day: String?) -> Self {
    setting(\.earliest, day)
  }

  /// This date field refusing days after `day`, which it dims.
  public func latest(_ day: String?) -> Self {
    setting(\.latest, day)
  }

  /// This date field's month grid starting its weeks on `day`.
  public func weekStart(_ day: CalendarWeekStart) -> Self {
    setting(\.weekStart, day)
  }

  /// This date field with a dot on each of `marks`.
  public func marks(_ marks: [CalendarMark]) -> Self {
    setting(\.marks, marks)
  }

  /// This date field with `cursor` as the day its keys are on, drawn with a focus ring.
  public func cursor(_ day: String) -> Self {
    setting(\.cursor, day)
  }

  /// This date field with `note` as a muted line under its days.
  public func note(_ note: String) -> Self {
    setting(\.note, note)
  }
}
