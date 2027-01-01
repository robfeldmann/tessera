import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A calendar on the page (`calendar`), for choosing one date or a span of them. It shows
/// either a whole month as a grid or a single week, with the shortcuts the program gives, if
/// any, in a list beside it.
package struct CalendarControl: InteractiveKind, StatefulView, StyledView {
  package static var role: String { "calendarView" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("selection", \.selection),
      KindProp("range", \.isRange),
      KindProp("month", \.month),
      KindProp("today", \.today),
      KindProp("earliest", \.earliest),
      KindProp("latest", \.latest),
      KindProp("weekStart", \.describedWeekStart),
      KindProp("marks", \.marks),
      KindProp("cursor", \.cursor),
      KindProp("presets", \.presets),
      KindProp("preset", \.preset),
      KindProp("note", \.note),
    ]
  }

  /// Whether the calendar shows one week instead of a month's grid.
  package var isWeek = false
  /// The selected day, or the ends of the selected range.
  package var selection: CalendarValue?
  /// Whether the calendar picks a range of two days instead of one.
  package var isRange = false
  /// The month shown, `YYYY-MM`.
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
  /// The date the arrow keys currently point at. Its ring shows only while the calendar is
  /// focused, except on a read-only calendar, which always shows it.
  package var cursor: String?
  /// The presets in the week form's column; none hides the column.
  package var presets: [CalendarPreset] = []
  /// The id of the active preset.
  package var preset: String?
  /// A quiet remark below the calendar's days.
  package var note: String?
  /// Whether every day and step is drawn closed, as the limits close one: how a calendar
  /// that is disabled looks. A host is told of it only as a calendar that takes no change.
  var isClosed = false
  /// Whether the month opened on is one with a day to pick, when the value lies outside the
  /// limits. A date field sets it, whose row already shows the value.
  var opensInsideLimits = false

  private var changeAction: ((CalendarValue) -> Void)?
  private var selectAction: ((String) -> Void)?
  private var monthAction: ((String) -> Void)?

  package var viewState = CalendarState()
  /// The words of the environment the view sits in.
  var wording = Wording()
  /// The weeks of the month drawn: all six, or the ones a date field's short layer shows.
  var weeks = 0..<CalendarMonth.gridWeeks

  /// What the calendar is sent as, `nil` for the month.
  package var variant: CalendarVariant? {
    isWeek ? .week : nil
  }

  package var takesFocus: Bool {
    changeAction != nil
  }

  /// A calendar that nothing can change is still the control of the field around it: it
  /// takes the field's name, and a press on the field's label goes to no other control.
  package var isControl: Bool { true }

  package var pointerEvents: PointerInterest {
    changeAction == nil ? [] : [.presses, .hover]
  }

  package var body: some View {
    leaf
  }

  /// The calendar's drawing.
  var leaf: CalendarLeaf {
    CalendarLeaf(
      days: days(viewState), month: viewState.month, isWeek: isWeek,
      weekStart: firstWeekday, presets: presets, preset: preset, note: note,
      isReadOnly: changeAction == nil, weeks: weeks)
  }

  /// A calendar whose selection is `selection`.
  package init(_ selection: CalendarValue? = nil) {
    self.selection = selection
  }

  /// This calendar showing one week in a line instead of a month's grid. The two offer
  /// different days, so the choice is not a style.
  package func week(_ week: Bool = true) -> Self {
    setting(\.isWeek, week)
  }

  /// This week calendar with `presets` in the column beside its strip; an empty list hides
  /// the column.
  package func presets(_ presets: [CalendarPreset]) -> Self {
    setting(\.presets, presets)
  }

  /// This calendar with the preset whose id is `id` active.
  package func preset(_ id: String?) -> Self {
    setting(\.preset, id)
  }

  /// This calendar choosing a range of two days instead of one.
  package func range(_ range: Bool = true) -> Self {
    setting(\.isRange, range)
  }

  /// This calendar showing `month`, `YYYY-MM`.
  package func month(_ month: String) -> Self {
    setting(\.month, month)
  }

  /// This calendar ringing `day` as today. The key `t` moves the cursor to it, unless the
  /// limits or a week's strip leave it out.
  package func today(_ day: String) -> Self {
    setting(\.today, day)
  }

  /// This calendar refusing days before `day`, which it dims.
  package func earliest(_ day: String?) -> Self {
    setting(\.earliest, day)
  }

  /// This calendar refusing days after `day`, which it dims.
  package func latest(_ day: String?) -> Self {
    setting(\.latest, day)
  }

  /// This calendar's month grid starting its weeks on `day`.
  package func weekStart(_ day: Wording.Weekday) -> Self {
    setting(\.weekStart, day)
  }

  /// This calendar with a dot on each of `marks`.
  package func marks(_ marks: [CalendarMark]) -> Self {
    setting(\.marks, marks)
  }

  /// This calendar with its keyboard position at `day`, ringed whenever the calendar is
  /// focused. Without input the position never moves: a read-only calendar rings `day` at
  /// all times, and rings nothing if none was passed.
  package func cursor(_ day: String) -> Self {
    setting(\.cursor, day)
  }

  /// This calendar with `note` as a muted line under its days.
  package func note(_ note: String) -> Self {
    setting(\.note, note)
  }

  /// This calendar reporting a day or a range a person picked to `action`. A calendar with
  /// no such action is read-only: it takes no focus and no input. The value drawn changes
  /// when the program sets it.
  package func onChange(_ action: @escaping (CalendarValue) -> Void) -> Self {
    var calendar = self
    calendar.changeAction = action
    return calendar
  }

  /// This calendar reporting the id of another preset a person chose to `action`.
  package func onSelect(_ action: @escaping (String) -> Void) -> Self {
    var calendar = self
    calendar.selectAction = action
    return calendar
  }

  /// This calendar reporting the month, `YYYY-MM`, that a step, a key or the cursor turned
  /// it to. The calendar turns the page whether or not `action` sets ``month``.
  package func onMonth(_ action: @escaping (String) -> Void) -> Self {
    var calendar = self
    calendar.monthAction = action
    return calendar
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }
}

/// What a calendar holds of its own: the month it shows, the day its keys are on, and the
/// first end of a range being picked.
package struct CalendarState: Equatable, Sendable {
  /// The props the state was last brought in line with.
  struct Seen: Equatable, Sendable {
    var month: String?
    var cursor: String?
    var value: CalendarValue?
  }

  var month: CalendarMonth?
  var cursor: CalendarDay?
  var firstEnd: CalendarDay?
  var unanswered = Unanswered<CalendarValue>()
  var seen: Seen?
  var isFocused = false
}

// MARK: The days

extension CalendarControl {
  /// The weekday a week starts on, 0 for Monday.
  var firstWeekday: Int {
    (weekStart ?? wording.dates.firstWeekday).daysAfterMonday
  }

  /// The day a week starts on as a host is told: `nil` for a Monday nobody asked for.
  private var describedWeekStart: Wording.Weekday? {
    weekStart ?? wording.dates.describedFirstWeekday
  }

  /// The days of the value the program holds, earlier first.
  private var valueDays: [CalendarDay] {
    switch selection {
    case .day(let day): [CalendarDay(day)].compactMap(\.self)
    case .range(let from, let to):
      [CalendarDay(from), CalendarDay(to)].compactMap(\.self).sorted()
    case nil: []
    }
  }

  /// The end a range of the program's waits from.
  private var waitingEnd: CalendarDay? {
    guard case .range(let from, nil) = selection else {
      return nil
    }
    return CalendarDay(from)
  }

  /// The last day of the week strip.
  private var stripEnd: CalendarDay? {
    valueDays.last
      ?? (CalendarDay(today) ?? CalendarDay(cursor))?
      .clamped(earliest: CalendarDay(earliest), latest: CalendarDay(latest))
  }

  func days(_ state: CalendarState) -> CalendarDays {
    var days = CalendarDays()
    days.today = CalendarDay(today)
    days.isClosed = isClosed
    days.earliest = CalendarDay(earliest)
    days.latest = CalendarDay(latest)
    days.marks = Dictionary(
      marks.compactMap { mark in CalendarDay(mark.date).map { ($0, mark.tone) } }
    ) { _, last in last }
    days.cursor = changeAction == nil ? CalendarDay(cursor) : state.cursor
    if isWeek {
      days.grid = CalendarDays.week(endingOn: stripEnd)
    } else if let month = state.month {
      days.grid = CalendarDays.weeks(of: month, weekStart: firstWeekday)
    }
    if let first = state.firstEnd {
      let other = state.cursor ?? first
      days.chosen = [first]
      days.span = min(first, other)...max(first, other)
    } else {
      days.chosen = valueDays
      if let first = days.chosen.first, let last = days.chosen.last {
        days.span = first...last
      }
    }
    return days
  }
}

// MARK: State

extension CalendarControl {
  package var stateDescription: [String: DescriptionValue] {
    var values: [String: DescriptionValue] = [:]
    if let month = viewState.month, !isWeek {
      values["month"] = .string(month.text)
    }
    if let day = viewState.cursor {
      values["cursor"] = .string(day.text)
    }
    if let day = viewState.firstEnd {
      values["firstEnd"] = .string(day.text)
    }
    return values
  }

  /// The day and the month the calendar opens on. The day is that of its cursor, else of its
  /// value, else of today. The cursor and today are moved inside the limits; the value is
  /// not, so that it shows, except in a week and with ``opensInsideLimits``. The month is
  /// ``month``, else the value's, else that day's, else that of the first limit, else of the
  /// last.
  private var opening: (day: CalendarDay?, month: CalendarMonth?) {
    let last = valueDays.last.map { isWeek || opensInsideLimits ? clamped($0) : $0 }
    let day = CalendarDay(cursor).map(clamped) ?? last ?? CalendarDay(today).map(clamped)
    return (
      day,
      CalendarMonth(month) ?? last?.calendarMonth ?? day?.calendarMonth
        ?? CalendarDay(earliest)?.calendarMonth ?? CalendarDay(latest)?.calendarMonth
    )
  }

  /// Whether the props give a month to open on.
  var hasMonth: Bool {
    opening.month != nil
  }

  package func reconcile(_ state: inout CalendarState, isFocused: Bool) {
    let seen = CalendarState.Seen(month: month, cursor: cursor, value: selection)
    if state.month == nil {
      open(&state)
    } else if let previous = state.seen, previous != seen {
      follow(seen, after: previous, in: &state)
    }
    state.seen = seen
    if isWeek {
      let strip = CalendarDays.week(endingOn: stripEnd).compactMap(\.self)
      let day = state.cursor.flatMap { strip.contains($0) ? $0 : nil } ?? strip.last
      state.cursor = day.map(clamped).flatMap { strip.contains($0) ? $0 : nil } ?? day
    } else if let shown = state.month {
      // The cursor is always in the month shown, inside the limits where the month has a
      // day there.
      let day = (state.cursor ?? shown.first).moved(to: shown)
      state.cursor = clamped(day).calendarMonth == shown ? clamped(day) : day
    }
    if let first = state.firstEnd, clamped(first) != first {
      state.firstEnd = nil
    }
    if !isRange || (state.isFocused && !isFocused) {
      state.firstEnd = nil
    }
    state.isFocused = isFocused
  }

  /// Opens on ``opening``. With nothing to choose by, the calendar waits for a prop that
  /// gives it a month.
  private func open(_ state: inout CalendarState) {
    (state.cursor, state.month) = opening
  }

  /// Makes `state` that of a calendar out of sight, which starts afresh the next time it
  /// shows. It keeps only what the program has yet to answer, so that an answer that comes
  /// back later is not taken for a value of the program's own.
  func settle(_ state: inout CalendarState) {
    var settled = CalendarState()
    if let seen = state.seen, !state.unanswered.values.isEmpty {
      settled.unanswered = state.unanswered
      if seen.value != selection {
        _ = settled.unanswered.answers(selection)
      }
      settled.seen = CalendarState.Seen(month: month, cursor: cursor, value: selection)
    }
    state = settled
  }

  /// The day inside the limits nearest to `day`.
  private func clamped(_ day: CalendarDay) -> CalendarDay {
    day.clamped(earliest: CalendarDay(earliest), latest: CalendarDay(latest))
  }

  /// Takes the props the program changed into `state`.
  private func follow(
    _ seen: CalendarState.Seen, after previous: CalendarState.Seen,
    in state: inout CalendarState
  ) {
    if seen.month != previous.month, let month = CalendarMonth(seen.month) {
      state.month = month
    }
    if seen.value != previous.value {
      // A value the calendar sent, coming back, is old news to the person, who may have
      // gone on since. Any other is the program's own, and overrides what is still unanswered.
      if !state.unanswered.answers(seen.value) {
        state.firstEnd = nil
        follow(valueDays, shownIsFixed: seen.month != nil, in: &state)
      }
    }
    if seen.cursor != previous.cursor, let day = CalendarDay(seen.cursor) {
      state.cursor = day
      if seen.month == nil {
        state.month = day.calendarMonth
      }
    }
  }

  /// Moves the cursor after the ends of a new value. It stays on an end it is on, else it
  /// goes to the last end the page shows. A value with no end there turns the page to its
  /// last one, unless the program fixes the month.
  private func follow(
    _ ends: [CalendarDay], shownIsFixed: Bool, in state: inout CalendarState
  ) {
    guard let last = ends.last, state.cursor.map(ends.contains) != true else {
      return
    }
    if isWeek {
      state.cursor = last
    } else if let shown = ends.last(where: { $0.calendarMonth == state.month }) {
      state.cursor = shown
    } else if !shownIsFixed {
      state.month = last.calendarMonth
      state.cursor = last
    }
  }
}

// MARK: Keys

extension CalendarControl {
  package var keyBindings: [KeyDeclaration] {
    guard changeAction != nil else {
      return []
    }
    let days = days(viewState)
    let current = viewState.cursor
    let strip = isWeek ? days.grid.compactMap(\.self) : []

    func move(to target: (CalendarDay) -> CalendarDay?) -> DescribedEvent {
      guard let current, let target = target(current) else {
        return RowCursor.stay
      }
      var day = target.clamped(earliest: days.earliest, latest: days.latest)
      if let first = strip.first, let last = strip.last {
        day = day.clamped(earliest: first, latest: last)
      }
      guard day != current, days.isAllowed(day) else {
        return RowCursor.stay
      }
      return DescribedEvent(name: "cursor", value: .string(day.text))
    }
    func key(
      _ code: KeyCode, _ label: String, _ event: DescribedEvent,
      priority: KeyLegendPriority,
      isListed: Bool = true
    ) -> [KeyDeclaration] {
      RowKeys.declarations(
        code, label: label, event: event, priority: priority, isListed: isListed)
    }

    var keys =
      key(.left, wording.legend.day, move { $0.adding(days: -1) }, priority: 540)
      + key(.right, wording.legend.day, move { $0.adding(days: 1) }, priority: 540)
    if !isWeek {
      func turn(by offset: Int) -> DescribedEvent {
        guard let month = viewState.month.flatMap({ days.month(offset, from: $0) })
        else {
          return RowCursor.stay
        }
        return Self.turn(to: month)
      }
      keys += key(.up, wording.legend.week, move { $0.adding(days: -7) }, priority: 540)
      keys += key(.down, wording.legend.week, move { $0.adding(days: 7) }, priority: 540)
      keys += key(.pageUp, wording.legend.month, turn(by: -1), priority: 520)
      keys += key(.pageDown, wording.legend.month, turn(by: 1), priority: 520)
    } else if !presets.isEmpty {
      keys += key(.up, wording.legend.preset, choice(-1), priority: 540)
      keys += key(.down, wording.legend.preset, choice(1), priority: 540)
    }
    // Home and End go to the ends of the cursor's week, and no further than its month.
    let toStart = move { day in
      strip.first
        ?? day.adding(days: -((day.weekday - firstWeekday + 7) % 7))
        .map { max($0, day.calendarMonth.first) }
        ?? day.calendarMonth.first
    }
    let toEnd = move { day in
      strip.last
        ?? day.adding(days: 6 - (day.weekday - firstWeekday + 7) % 7)
        .map { min($0, day.calendarMonth.last) }
        ?? day.calendarMonth.last
    }
    let pick =
      current.flatMap { day in
        days.isAllowed(day) ? DescribedEvent(name: "pick", value: .string(day.text)) : nil
      } ?? RowCursor.stay
    keys += key(.home, "start", toStart, priority: 510, isListed: false)
    keys += key(.end, "end", toEnd, priority: 510, isListed: false)
    keys += key(.enter, wording.legend.pickDay, pick, priority: 550)
    keys += key(
      .character(" "), wording.legend.pickDay, pick, priority: 550, isListed: false)
    if let today = days.today, days.isAllowed(today),
      !isWeek || days.grid.contains(today)
    {
      keys += key(
        .character("t"), wording.legend.today, move { _ in today }, priority: 510)
    }
    if viewState.firstEnd != nil {
      keys += key(
        .escape, wording.legend.cancel, DescribedEvent(name: "cancel"), priority: 530)
    }
    return keys
  }

  private static func turn(to month: CalendarMonth) -> DescribedEvent {
    DescribedEvent(
      name: "action",
      value: .record(["act": .name("month"), "value": .string(month.text)]))
  }

  /// The `select` of the preset `offset` rows from the active one, stopping at the ends; with
  /// none active, the first for a step down and the last for a step up.
  private func choice(_ offset: Int) -> DescribedEvent {
    let active = presets.firstIndex { $0.id == preset }
    let index = active.map { $0 + offset } ?? (offset > 0 ? 0 : presets.count - 1)
    guard presets.indices.contains(index) else {
      return RowCursor.stay
    }
    return DescribedEvent(name: "select", value: .string(presets[index].id))
  }
}

// MARK: Events

extension CalendarControl {
  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let layout = layout(width: size.columns)
    let days = days(viewState)
    let isReadOnly = changeAction == nil
    func press(_ isEnabled: Bool) -> DescribedPart.Press {
      isEnabled && !isReadOnly ? .middle : .nowhere
    }
    var parts: [DescribedPart] = []
    for (row, item) in presets.prefix(layout.presetCount).enumerated() {
      parts.append(
        DescribedPart(
          role: "calendarPreset", label: item.label ?? item.id,
          rect: Rect(column: 0, row: row, columns: layout.presetColumns, rows: 1),
          props: ["id": .string(item.id), "active": .bool(item.id == preset)],
          press: press(true)))
    }
    if layout.hasSteps, let month = viewState.month {
      for offset in [-1, 1] {
        let isEnabled = days.month(offset, from: month) != nil
        let position = layout.position(ofStep: offset)
        parts.append(
          DescribedPart(
            role: "calendarStep",
            label: offset < 0 ? wording.dates.previousMonth : wording.dates.nextMonth,
            rect: Rect(
              column: position.column, row: position.row,
              columns: CalendarLayout.stepColumns, rows: 1),
            props: ["disabled": .bool(!isEnabled)], press: press(isEnabled)))
      }
    }
    for (index, day) in days.grid.enumerated() {
      guard let day, layout.shows(index) else {
        continue
      }
      let position = layout.position(ofDay: index)
      let isAllowed = days.isAllowed(day)
      parts.append(
        DescribedPart(
          role: "calendarDay", label: day.text,
          rect: Rect(
            column: position.column, row: position.row,
            columns: CalendarLayout.dayColumns, rows: 1),
          props: [
            "selected": .bool(days.chosen.contains(day)), "disabled": .bool(!isAllowed),
          ],
          press: press(isAllowed)))
    }
    return parts
  }

  /// A press on a day puts the cursor on it, the cursor follows a drag, and the release
  /// picks, so a finger a row off can slide before it picks. A press on a step or a preset
  /// acts at once.
  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let layout = layout(width: pointer.size.columns)
    let days = days(viewState)
    let day = openDay(at: pointer.position, of: days, in: layout)
      .flatMap { days.grid[$0] }
    let isOnDay = pointer.pressEvent?.name == "cursor"
    switch pointer.kind {
    case .press(.left):
      if let day {
        return DescribedEvent(name: "cursor", value: .string(day.text))
      }
      if let offset = layout.step(at: pointer.position),
        let month = viewState.month.flatMap({ days.month(offset, from: $0) })
      {
        return Self.turn(to: month)
      }
      if let row = layout.preset(at: pointer.position) {
        return DescribedEvent(name: "select", value: .string(presets[row].id))
      }
      return RowCursor.stay
    case .drag(.left):
      guard isOnDay, let day else {
        return RowCursor.stay
      }
      return DescribedEvent(name: "cursor", value: .string(day.text))
    case .release(.left), .release(nil):
      guard isOnDay, pointer.isOnPressedView, let day else {
        return RowCursor.stay
      }
      return DescribedEvent(name: "pick", value: .string(day.text))
    default:
      return nil
    }
  }

  /// What a press under the pointer would act on: a day that can be picked, or a preset's
  /// row. A step draws nothing under the pointer, as a button that is only a glyph does.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    let layout = layout(width: pointer.size.columns)
    if let row = layout.preset(at: pointer.position) {
      return CalendarLayout.part(ofPreset: row)
    }
    return openDay(at: pointer.position, of: days(viewState), in: layout)
  }

  private func layout(width: Int) -> CalendarLayout {
    CalendarLayout(
      isWeek: isWeek, presets: presets, note: note, width: width, weeks: weeks)
  }

  /// The index on the grid of the day at `position` that can be picked.
  private func openDay(
    at position: TerminalPosition, of days: CalendarDays, in layout: CalendarLayout
  ) -> Int? {
    layout.day(at: position).flatMap { index in
      days.grid.indices.contains(index) && days.grid[index].map(days.isAllowed) == true
        ? index : nil
    }
  }

  package func receive(
    _ event: DescribedEvent, state: inout CalendarState
  ) -> EventDisposition {
    guard changeAction != nil else {
      return .ignored
    }
    if let action = event.action {
      guard action.name == "month", !isWeek, case .string(let text)? = action.data,
        let month = CalendarMonth(text), let shown = state.month,
        days(state).leads(from: shown, to: month)
      else {
        return .ignored
      }
      state.month = month
      let day = (state.cursor ?? month.first).moved(to: month)
      let clamped = day.clamped(
        earliest: CalendarDay(earliest), latest: CalendarDay(latest))
      state.cursor = clamped.calendarMonth == month ? clamped : day
      monthAction?(month.text)
      return .handled
    }
    switch event.name {
    case "move":
      return .handled
    case "cancel":
      state.firstEnd = nil
      return .handled
    case "cursor", "pick":
      guard case .string(let text)? = event.value, let day = CalendarDay(text),
        isOpen(day)
      else {
        return .ignored
      }
      state.cursor = day
      if !isWeek, day.calendarMonth != state.month {
        state.month = day.calendarMonth
        monthAction?(day.calendarMonth.text)
      }
      if event.name == "pick" {
        pick(day, state: &state)
      }
      return .handled
    case "select":
      guard case .string(let id)? = event.value, presets.contains(where: { $0.id == id })
      else {
        return .ignored
      }
      if id != preset {
        selectAction?(id)
      }
      return .handled
    default:
      return .ignored
    }
  }

  /// Whether the cursor can go to `day`: inside the limits, and on the strip of a week.
  private func isOpen(_ day: CalendarDay) -> Bool {
    let days = days(viewState)
    return days.isAllowed(day) && (!isWeek || days.grid.contains(day))
  }

  /// Takes `day` as the value of a single day, or as the next end of a range: the first
  /// waits for the second, which sends both, earlier first.
  private func pick(_ day: CalendarDay, state: inout CalendarState) {
    guard isRange else {
      send(.day(day.text), state: &state)
      return
    }
    let open = waitingEnd.flatMap { clamped($0) == $0 ? $0 : nil }
    guard let first = state.firstEnd ?? open else {
      state.firstEnd = day
      return
    }
    state.firstEnd = nil
    send(.range(min(first, day).text, max(first, day).text), state: &state)
  }

  /// Sends `value` to the program and keeps it until the program answers with it.
  private func send(_ value: CalendarValue, state: inout CalendarState) {
    state.unanswered.ask(value)
    changeAction?(value)
  }
}
