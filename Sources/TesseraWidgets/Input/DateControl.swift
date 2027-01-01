import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A field for a date or a span of dates, chosen in a calendar it pops up (`date`).
///
/// The field shows the value. Enter, Space, the down arrow and a click open the month of a
/// ``CalendarControl`` in a layer beside it, which closes on the pick, on Escape and on a press
/// outside. A field with no ``onChange(_:)`` is read-only, and a disabled one is dimmed and
/// inert.
///
/// ```swift
/// DateControl(expires)
///   .today("2026-10-21")
///   .onChange { expires = $0 }
/// ```
package struct DateControl: Disablable, InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "dateView" }

  package static var cells: KindCells { .drawn }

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
      KindProp("weekStart", \.describedWeekStart),
      KindProp("marks", \.marks),
      KindProp("cursor", \.cursor),
      KindProp("note", \.note),
      KindProp("disabled", \.disabled),
    ]
  }

  /// The selected day, or the ends of the selected range.
  package var selection: CalendarValue?
  /// Whether the field picks a range of two days instead of one.
  package var isRange = false
  /// Whether the popover shows.
  package var isOpen = false
  /// What the popover opens and closes with, when the program keeps that.
  private var openBinding: Binding<Bool>?
  /// What the field reads while no date is chosen.
  package var placeholder: String?
  /// The month the popover shows, `YYYY-MM`.
  package var month: String?
  /// The date shown as today, written `YYYY-MM-DD`.
  package var today: String?
  /// Dates before this one cannot be chosen.
  package var earliest: String?
  /// Dates after this one cannot be chosen.
  package var latest: String?
  /// The weekday that heads the leftmost column of the grid.
  package var weekStart: Wording.Weekday?
  /// The days carrying a dot.
  package var marks: [CalendarMark] = []
  /// The date the arrow keys point at in the open month, marked with a ring.
  package var cursor: String?
  /// A quiet remark below the calendar's days.
  package var note: String?

  /// Whether the field is dimmed and inert, and why.
  package var disabled: Disabling?

  private var changeAction: ((CalendarValue) -> Void)?
  private var toggleAction: ((Bool) -> Void)?
  private var monthAction: ((String) -> Void)?

  package var viewState = DateState()
  /// The words of the environment the view sits in.
  var wording = Wording()
  package var laidOut: LaidOutGeometry?

  package var takesFocus: Bool {
    changeAction != nil
  }

  /// A field that nothing can change is still the control of the field around it, as a
  /// ``Slider`` is.
  package var isControl: Bool { true }

  package var pointerEvents: PointerInterest {
    changeAction == nil ? [] : [.presses]
  }

  package var body: some View {
    EnvironmentReader { environment in
      let drawn = disabled(in: environment)
      let isDisabled = drawn.disabled != nil
      DateFieldLeaf(
        shown: shown, held: isHalfPicked ? value : nil, isReadOnly: changeAction == nil,
        isDisabled: isDisabled
      )
      .layer(
        // Before its first layout `reconcile` cannot tell that the views around disable it.
        isOpen: viewState.isOpen && !isDisabled, policy: .exclusive,
        placement: .besideOwner(.below), coversAnchorWhenShort: true,
        closeEvent: { _ in DescribedEvent(name: "close") },
        content: {
          DatePopover(calendar: calendar(viewState.calendar))
            // The field holds the keys its calendar takes, so the cursor shows.
            .environment(\.isFocused, true)
        }
      )
      .reasoned(drawn.disabled)
    }
  }

  /// A date field whose selection is `selection`.
  package init(_ selection: CalendarValue? = nil) {
    self.selection = selection
  }

  /// This date field with its popover showing when `on` is true. The field opens and closes
  /// the popover itself, and takes `on` whenever it changes.
  package func open(_ on: Bool = true) -> Self {
    setting(\.isOpen, on)
  }

  /// This date field with its popover showing while `open` is true, and writing to it when a
  /// person opens or closes the popover. One that cannot open yet does once it can.
  package func open(_ open: Binding<Bool>) -> Self {
    var field = self
    field.openBinding = open
    field.isOpen = open.wrappedValue
    return field
  }

  /// This date field showing `placeholder` without a selection.
  package func placeholder(_ placeholder: String) -> Self {
    setting(\.placeholder, placeholder)
  }

  /// This date field choosing a range of two days instead of one.
  package func range(_ range: Bool = true) -> Self {
    setting(\.isRange, range)
  }

  /// This date field showing `month`, `YYYY-MM`.
  package func month(_ month: String) -> Self {
    setting(\.month, month)
  }

  /// This date field ringing `day` as today. In the open calendar the key `t` moves the
  /// cursor to it, where the limits leave it open.
  ///
  /// The calendar opens on ``month``, else on the month of the value, of the cursor, of
  /// today, of ``earliest`` or of ``latest``, in that order. A field with none of them has
  /// no month to show: it does not open, and takes no Enter, Space or down arrow; a press
  /// only focuses it. A field that can be empty, with no month or limit of its own, needs
  /// today, which the program owns.
  package func today(_ day: String) -> Self {
    setting(\.today, day)
  }

  /// This date field refusing days before `day`, which it dims.
  package func earliest(_ day: String?) -> Self {
    setting(\.earliest, day)
  }

  /// This date field refusing days after `day`, which it dims.
  package func latest(_ day: String?) -> Self {
    setting(\.latest, day)
  }

  /// This date field's month grid starting its weeks on `day`.
  package func weekStart(_ day: Wording.Weekday) -> Self {
    setting(\.weekStart, day)
  }

  /// This date field with a dot on each of `marks`.
  package func marks(_ marks: [CalendarMark]) -> Self {
    setting(\.marks, marks)
  }

  /// This date field dimmed and inert when `disabled` is true. A calendar it had open
  /// closes.
  package func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This date field dimmed and inert, with `reason` in italics under it, within its width.
  package func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  /// This date field with the keyboard position of its month at `day`, marked with a ring.
  package func cursor(_ day: String) -> Self {
    setting(\.cursor, day)
  }

  /// This date field with `note` as a muted line under its days.
  package func note(_ note: String) -> Self {
    setting(\.note, note)
  }

  /// This date field reporting a day or a range a person picked to `action`. A field with
  /// no such action is read-only: it takes no focus and no input. The value shown changes
  /// when the program sets it.
  package func onChange(_ action: @escaping (CalendarValue) -> Void) -> Self {
    var field = self
    field.changeAction = action
    return field
  }

  /// This date field telling `action` that a key, a press or a pick showed its calendar,
  /// with `false`, or closed it, with `true`. The field opens and closes whether or not
  /// `action` sets ``isOpen``.
  package func onToggle(_ action: @escaping (Bool) -> Void) -> Self {
    var field = self
    field.toggleAction = action
    return field
  }

  /// This date field reporting the month, `YYYY-MM`, its calendar was turned to.
  package func onMonth(_ action: @escaping (String) -> Void) -> Self {
    var field = self
    field.monthAction = action
    return field
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }
}

/// What a date field holds of its own.
package struct DateState: Equatable, Sendable {
  var isOpen = false
  /// The `open` prop the state was last brought in line with.
  var openProp: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The calendar's view state, which starts afresh each time it opens.
  var calendar = CalendarState()
}

// MARK: The calendar

extension DateControl {
  /// Whether the calendar holds the first day of a range, which the field shows.
  private var isHalfPicked: Bool {
    viewState.isOpen && viewState.calendar.firstEnd != nil
  }

  /// The day a week starts on as a host is told: `nil` for a Monday nobody asked for.
  private var describedWeekStart: Wording.Weekday? {
    weekStart ?? wording.dates.describedFirstWeekday
  }

  /// What the field's one row shows.
  private var shown: DateFieldLeaf.Shown {
    if viewState.isOpen, let first = viewState.calendar.firstEnd {
      return .range(first, nil)
    }
    return value
  }

  /// The program's value as the field words it.
  private var value: DateFieldLeaf.Shown {
    switch selection {
    case .day(let text):
      if let day = CalendarDay(text) {
        return .day(day)
      }
    case .range(let from, let to):
      if let from = CalendarDay(from) {
        guard let to = CalendarDay(to) else {
          return .range(from, nil)
        }
        return .range(min(from, to), max(from, to))
      }
    case nil:
      break
    }
    return .placeholder(
      placeholder ?? (isRange ? wording.dates.pickDates : wording.dates.pickDate))
  }

  /// Whether there is a month to open on.
  private var canOpen: Bool {
    calendar(CalendarState()).hasMonth
  }

  /// The calendar the field opens, holding `state`.
  private func calendar(_ state: CalendarState) -> CalendarControl {
    var calendar = CalendarControl(selection)
    calendar.isRange = isRange
    calendar.month = month
    calendar.today = today
    calendar.earliest = earliest
    calendar.latest = latest
    calendar.weekStart = weekStart
    calendar.marks = marks
    calendar.cursor = cursor
    calendar.note = note
    calendar.wording = wording
    calendar.viewState = state
    calendar.opensInsideLimits = true
    // A calendar with no action is read-only; the field's own takes its place in
    // `receive`.
    return calendar.onChange { _ in }
  }
}

// MARK: State and input

extension DateControl {
  package var stateDescription: [String: DescriptionValue] {
    var values: [String: DescriptionValue] = [:]
    if viewState.isOpen {
      values = calendar(viewState.calendar).stateDescription
    }
    values["open"] = .bool(viewState.isOpen)
    return values
  }

  package var keyBindings: [KeyDeclaration] {
    guard changeAction != nil else {
      return []
    }
    let close = DescribedEvent(name: "close")
    guard viewState.isOpen else {
      guard canOpen else {
        return []
      }
      let open = DescribedEvent(name: "open")
      return [
        KeyDeclaration(
          KeyPattern(.enter), label: wording.legend.open, event: open, priority: 550),
        KeyDeclaration(
          KeyPattern(.character(" ")), label: wording.legend.open, event: open,
          priority: 550,
          isListed: false),
        KeyDeclaration(
          KeyPattern(.down), label: wording.legend.open, event: open, priority: 540,
          isListed: false),
      ]
    }
    // Escape closes the calendar, half a range or not.
    let escape = KeyPattern(.escape)
    return calendar(viewState.calendar).keyBindings.filter { $0.key != escape } + [
      KeyDeclaration(escape, label: wording.legend.close, event: close, priority: 530)
    ]
  }

  package func reconcile(_ state: inout DateState, isFocused: Bool) {
    // An `open` that there is no month for yet waits for one.
    let isWanted = openBinding?.wrappedValue ?? isOpen
    if openBinding != nil || state.openProp != isWanted, !isWanted || canOpen {
      state.openProp = isWanted
      state.isOpen = isWanted
    }
    let environment = laidOut?.environment ?? EnvironmentValues()
    if changeAction == nil || disabled(in: environment).disabled != nil {
      state.isOpen = false
    }
    if state.isOpen {
      calendar(state.calendar).reconcile(&state.calendar, isFocused: isFocused)
    } else if state.calendar.seen != nil {
      calendar(state.calendar).settle(&state.calendar)
    }
  }

  /// A click opens the calendar. While it is up the field takes no press, so a press on the
  /// field closes it as one anywhere outside does. With no month to open on, a press only
  /// focuses the field.
  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard !viewState.isOpen else {
      return nil
    }
    switch pointer.kind {
    case .press(.left):
      return DescribedEvent(name: "press")
    case .release(.left), .release(nil):
      return pointer.pressEvent?.name == "press" && pointer.isOnPressedView
        ? DescribedEvent(name: "open") : nil
    default:
      return nil
    }
  }

  package func receive(
    _ event: DescribedEvent, state: inout DateState
  ) -> EventDisposition {
    guard changeAction != nil else {
      return .ignored
    }
    switch event.name {
    case "press":
      return .handled
    case "open":
      if !state.isOpen {
        guard canOpen else {
          return .ignored
        }
        state.isOpen = true
        calendar(state.calendar).reconcile(&state.calendar, isFocused: true)
        tellToggled(isOpen: true)
      }
      return .handled
    case "close":
      guard state.isOpen else {
        return .ignored
      }
      close(&state)
      return .handled
    default:
      guard state.isOpen else {
        return .ignored
      }
      var picked = false
      var grid = calendar(state.calendar)
        .onChange {
          picked = true
          changeAction?($0)
        }
      if let monthAction {
        grid = grid.onMonth(monthAction)
      }
      let disposition = grid.receive(event, state: &state.calendar)
      if picked {
        close(&state)
      }
      return disposition
    }
  }

  private func close(_ state: inout DateState) {
    state.isOpen = false
    calendar(state.calendar).settle(&state.calendar)
    tellToggled(isOpen: false)
  }

  /// Tells the program that a person opened or closed the calendar. A host's `toggle` says
  /// whether it was open.
  private func tellToggled(isOpen: Bool) {
    openBinding?.wrappedValue = isOpen
    toggleAction?(!isOpen)
  }
}
