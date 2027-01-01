import TesseraCore

/// A choice of a day, or of a range of days, in a month.
///
/// ```swift
/// DatePicker("Opens", selection: $day, in: today...)
///   .today(today)
/// ```
///
/// The type of the binding says what a person chooses: a ``CalendarDay``, one that may be
/// missing, or a range of days that may be missing. The first day picked of a range waits
/// for the second, and the two are written at once, the earlier first, whichever was
/// picked first. Nothing in the date picker sets a missing day or range back to `nil`. Over
/// a constant binding it shows its date and takes no focus, key or press.
///
/// A date outside the limits is shown as it is, and changes only when a person picks
/// another. The month on the page opens on that date; a field opens on the nearest day
/// that can be picked.
///
/// How it looks comes from the nearest ``TesseraCore/View/datePickerStyle(_:)``, on the date
/// picker itself or on any view around it. With none set, it is one row with the date, which
/// Enter, Space, the down arrow or a click opens a month under. The open month takes every
/// key, and closes on a pick, on Escape and on a press outside it.
/// ``DatePickerStyle/calendar`` puts the month on the page.
///
/// In the month the arrows move by a day and a week, Home and End go to the ends of the
/// week, Page Up and Page Down turn the month, `t` goes to today, and Enter, Space or a
/// click picks.
///
/// The names of months and days, the order of a date, and the day a week starts on are
/// `Wording.dates`, in English until the program sets them. The `TesseraLocales` product has
/// them for a `Locale`.
///
/// The label is that of a ``Field`` around the date picker, which
/// ``TesseraCore/View/fieldStyle(_:)`` places. In a ``Field`` of your own, which can also say
/// what is wrong with the date, leave the label out.
public struct DatePicker: View {
  private let label: String?
  private let selection: Selection
  private let earliest: CalendarDay?
  private let latest: CalendarDay?
  private var today: CalendarDay?
  private var marks: [CalendarDay: Tone] = [:]
  private var note: String?
  private var placeholder: String?
  private var month: Binding<CalendarMonth>?
  private var isOpen: Binding<Bool>?
  private var disabled: Disabling?

  public var body: some View {
    EnvironmentReader { environment in
      if let label {
        Field(label) {
          control(in: environment)
        }
        .disabled(disabled != nil)
      } else {
        control(in: environment)
      }
    }
  }

  /// A date picker named `label` that shows and changes the day `selection`. Days outside
  /// `limits` cannot be picked.
  public init(
    _ label: String? = nil, selection: Binding<CalendarDay>,
    in limits: ClosedRange<CalendarDay>? = nil
  ) {
    self.init(
      label, Selection(selection), from: limits?.lowerBound, through: limits?.upperBound)
  }

  /// A date picker named `label` that shows and changes the day `selection`. Days before
  /// `limits` cannot be picked.
  public init(
    _ label: String? = nil, selection: Binding<CalendarDay>,
    in limits: PartialRangeFrom<CalendarDay>
  ) {
    self.init(label, Selection(selection), from: limits.lowerBound)
  }

  /// A date picker named `label` that shows and changes the day `selection`. Days after
  /// `limits` cannot be picked.
  public init(
    _ label: String? = nil, selection: Binding<CalendarDay>,
    in limits: PartialRangeThrough<CalendarDay>
  ) {
    self.init(label, Selection(selection), through: limits.upperBound)
  }

  /// A date picker named `label` that shows and changes the day `selection`, which is `nil`
  /// until one is picked. Days outside `limits` cannot be picked.
  public init(
    _ label: String? = nil, selection: Binding<CalendarDay?>,
    in limits: ClosedRange<CalendarDay>? = nil
  ) {
    self.init(
      label, Selection(selection), from: limits?.lowerBound, through: limits?.upperBound)
  }

  /// A date picker named `label` that shows and changes the day `selection`, which is `nil`
  /// until one is picked. Days before `limits` cannot be picked.
  public init(
    _ label: String? = nil, selection: Binding<CalendarDay?>,
    in limits: PartialRangeFrom<CalendarDay>
  ) {
    self.init(label, Selection(selection), from: limits.lowerBound)
  }

  /// A date picker named `label` that shows and changes the day `selection`, which is `nil`
  /// until one is picked. Days after `limits` cannot be picked.
  public init(
    _ label: String? = nil, selection: Binding<CalendarDay?>,
    in limits: PartialRangeThrough<CalendarDay>
  ) {
    self.init(label, Selection(selection), through: limits.upperBound)
  }

  /// A date picker named `label` that shows and changes the range of days `selection`, which
  /// is `nil` until both its ends are picked. Days outside `limits` cannot be picked.
  public init(
    _ label: String? = nil, selection: Binding<ClosedRange<CalendarDay>?>,
    in limits: ClosedRange<CalendarDay>? = nil
  ) {
    self.init(
      label, Selection(selection), from: limits?.lowerBound, through: limits?.upperBound)
  }

  /// A date picker named `label` that shows and changes the range of days `selection`, which
  /// is `nil` until both its ends are picked. Days before `limits` cannot be picked.
  public init(
    _ label: String? = nil, selection: Binding<ClosedRange<CalendarDay>?>,
    in limits: PartialRangeFrom<CalendarDay>
  ) {
    self.init(label, Selection(selection), from: limits.lowerBound)
  }

  /// A date picker named `label` that shows and changes the range of days `selection`, which
  /// is `nil` until both its ends are picked. Days after `limits` cannot be picked.
  public init(
    _ label: String? = nil, selection: Binding<ClosedRange<CalendarDay>?>,
    in limits: PartialRangeThrough<CalendarDay>
  ) {
    self.init(label, Selection(selection), through: limits.upperBound)
  }

  private init(
    _ label: String?, _ selection: Selection, from earliest: CalendarDay? = nil,
    through latest: CalendarDay? = nil
  ) {
    self.label = label
    self.selection = selection
    self.earliest = earliest
    self.latest = latest
  }

  /// This date picker marking `day` as today, which the key `t` goes to.
  ///
  /// Tessera reads no clock, so without this no day is today. The month shown first is the
  /// one of ``month(_:)``, else that of the date, of today, or of the first or the last of
  /// the limits. A date picker with none of them has no month to show: its field does not
  /// open, and on the page it shows no days. Give one that starts without a date its `today`.
  public func today(_ day: CalendarDay?) -> Self {
    setting(\.today, day)
  }

  /// This date picker with a mark beside each day of `marks`: a dot for
  /// ``Tone/accent``, and for a tone that has a sign of its own, such as
  /// ``Tone/warning``, that sign.
  public func marks(_ marks: [CalendarDay: Tone]) -> Self {
    setting(\.marks, marks)
  }

  /// This date picker with `note` as a muted line under the days of its month.
  public func note(_ note: String?) -> Self {
    setting(\.note, note)
  }

  /// This date picker's field showing `placeholder` while nothing is chosen, in place of
  /// the words of `Wording.dates`. A month on the page does not draw it.
  public func placeholder(_ placeholder: String) -> Self {
    setting(\.placeholder, placeholder)
  }

  /// This date picker showing `month`, and writing to it the month a person turns to.
  ///
  /// The month shown follows `month` whenever that changes, and no longer turns to a date the
  /// program sets. A person can turn it whether or not the program keeps what is written, so
  /// a constant binding only says where the month starts.
  public func month(_ month: Binding<CalendarMonth>) -> Self {
    setting(\.month, month)
  }

  /// This date picker's field with its month open while `open` is true, and writing to it
  /// when a person opens or closes the month. A field that is disabled or has no month to
  /// show does not open while `open` is true; it opens once it can. A month on the page is
  /// always in sight.
  public func open(_ open: Binding<Bool>) -> Self {
    setting(\.isOpen, open)
  }

  /// This date picker dimmed and inert when `disabled` is true.
  ///
  /// The last `disabled` written on the control wins; one on a view around it always
  /// holds.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This date picker dimmed and inert, with `reason` in italic under it.
  ///
  /// The last `disabled` written on the control wins; one on a view around it always
  /// holds.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<Self, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

// MARK: - The controls

extension DatePicker {
  /// The marks as the controls take them, in the order of their days. A dot needs no tone.
  private var dayMarks: [CalendarMark] {
    marks.sorted { $0.key < $1.key }.map { day, tone in
      CalendarMark(day.text, tone: tone == .accent ? nil : tone)
    }
  }

  /// What a turn of the month does; `nil` when the program does not keep the month.
  private var monthChange: ((String) -> Void)? {
    month.map { month in
      { text in
        if let turned = CalendarMonth(text) {
          month.wrappedValue = turned
        }
      }
    }
  }

  private var field: DateControl {
    var field = DateControl(selection.value())
    field.isRange = selection.isRange
    field.placeholder = placeholder
    field.month = month?.wrappedValue.text
    field.today = today?.text
    field.earliest = earliest?.text
    field.latest = latest?.text
    field.marks = dayMarks
    field.note = note
    field.disabled = disabled
    if let isOpen {
      field = field.open(isOpen)
    }
    if let monthChange {
      field = field.onMonth(monthChange)
    }
    if let write = selection.write {
      field = field.onChange(write)
    }
    return field
  }

  @ViewBuilder
  private func control(in environment: EnvironmentValues) -> some View {
    switch environment.datePickerStyle.look {
    case .automatic, .field:
      field
    case .calendar:
      let disabled = environment.disabling(disabled)
      calendar(isDisabled: disabled != nil).reasoned(disabled)
    }
  }

  private func calendar(isDisabled: Bool) -> CalendarControl {
    var calendar = CalendarControl(selection.value())
    calendar.isRange = selection.isRange
    calendar.month = month?.wrappedValue.text
    calendar.today = today?.text
    calendar.earliest = earliest?.text
    calendar.latest = latest?.text
    calendar.marks = dayMarks
    calendar.note = note
    calendar.isClosed = isDisabled
    if let monthChange {
      calendar = calendar.onMonth(monthChange)
    }
    if let write = selection.write, !isDisabled {
      calendar = calendar.onChange(write)
    }
    return calendar
  }
}

/// What a date picker shows and changes, whatever the type of its binding.
private struct Selection {
  let isRange: Bool
  /// Reads the program's value.
  let value: () -> CalendarValue?
  /// What writes the value a person picks; `nil` when nothing can change it.
  let write: ((CalendarValue) -> Void)?

  init(_ day: Binding<CalendarDay>) {
    isRange = false
    value = { .day(day.wrappedValue.text) }
    write = day.isConstant ? nil : { Self.day($0).map { Self.write($0, to: day) } }
  }

  init(_ day: Binding<CalendarDay?>) {
    isRange = false
    value = { day.wrappedValue.map { .day($0.text) } }
    write = day.isConstant ? nil : { Self.day($0).map { Self.write($0, to: day) } }
  }

  init(_ days: Binding<ClosedRange<CalendarDay>?>) {
    isRange = true
    value = {
      days.wrappedValue.map { .range($0.lowerBound.text, $0.upperBound.text) }
    }
    write =
      days.isConstant
      ? nil
      : { picked in
        if case .range(let first, let last) = picked, let first = CalendarDay(first),
          let last = CalendarDay(last)
        {
          Self.write(min(first, last)...max(first, last), to: days)
        }
      }
  }

  /// Writes `value`, unless the program has it already.
  private static func write<Value: Equatable>(_ value: Value, to binding: Binding<Value>)
  {
    if binding.wrappedValue != value {
      binding.wrappedValue = value
    }
  }

  private static func day(_ picked: CalendarValue) -> CalendarDay? {
    guard case .day(let text) = picked else {
      return nil
    }
    return CalendarDay(text)
  }
}
