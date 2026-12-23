import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The drawing of a ``DateView``'s one row.
struct DateFieldLeaf: Equatable, LeafView {
  /// What the field's value says.
  enum Shown: Equatable {
    case placeholder(String)
    case day(CalendarDay)
    /// A range's ends; no second end while it waits for one.
    case range(CalendarDay, CalendarDay?)
  }

  /// The cells of a field with a short value.
  private static let columns = 24

  /// The cells a field shrinks to: a day is still whole.
  private static let fewestColumns = 16

  var shown: Shown
  /// The program's value while a range's first day stands in its place, so that picking it
  /// does not narrow the field.
  var held: Shown?
  var isReadOnly: Bool
  var isDisabled: Bool

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let ascii = environment.charset == .ascii
    var natural = max(Self.columns, cellWidth(of: text(of: shown, ascii: ascii)) + 4)
    if let held {
      natural = max(natural, cellWidth(of: text(of: held, ascii: ascii)) + 4)
    }
    let columns = proposal.width.map { max(min($0, natural), Self.fewestColumns) }
    return TerminalSize(columns: columns ?? natural, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let roles = environment.styleRoles
    let charset = environment.charset
    let isFocused = environment.isFocused && !isReadOnly && !isDisabled
    let isInvalid = environment.isFieldInvalid && !isReadOnly && !isDisabled
    let surface = roles[.surface]
    // With no fill to show where the field is, as under `NO_COLOR`, the edges show it.
    let hasFill = surface.background != .default
    // A disabled field is an input's: its fill, greyed, and the edges an input draws.
    var status = TextEntryStatus()
    status.isDisabled = isDisabled && !isReadOnly
    let disabled = status.isDisabled ? TextEntryLook(status, in: environment) : nil
    let fill = disabled?.blank ?? (isReadOnly || isFocused ? Style() : surface)
    if fill != Style() {
      region.write(
        String(repeating: " ", count: columns), at: TerminalPosition(column: 0, row: 0),
        style: fill)
    }

    if !isReadOnly {
      func edges(_ leading: String, _ trailing: String, _ style: Style) {
        region.write(leading, at: TerminalPosition(column: 0, row: 0), style: style)
        region.write(
          trailing, at: TerminalPosition(column: columns - 1, row: 0), style: style)
      }
      let rail = GlyphMark.rail.glyph(in: charset).text
      if let disabled {
        edges(
          disabled.edges.leading, disabled.edges.trailing, fill.merging(disabled.edge))
      } else if isFocused {
        let heavy = charset == .ascii ? "|" : "┃"
        edges(
          heavy, heavy,
          roles[isInvalid ? .error : .focus].merging(Style(attributes: .bold)))
      } else if isInvalid {
        edges(rail, rail, fill.merging(roles[.error]))
      } else if !hasFill {
        edges(rail, rail, Style())
      }
    }

    let ink: StyleRole =
      if isDisabled {
        .disabled
      } else if case .placeholder = shown {
        .secondary
      } else {
        .primary
      }
    // The value stands one cell in, and leaves a blank, the chevron and the edge after it.
    let room = columns - (isReadOnly ? 2 : 4)
    let value = CellText.cut(
      text(of: shown, ascii: charset == .ascii), to: room, mark: charset.truncationMark)
    let start = TerminalPosition(column: 1, row: 0)
    // A fill takes the text's colour between its words too; with none, those cells keep
    // what is behind them.
    if fill == Style() {
      region.writeWords(value, at: start, style: roles[ink])
    } else {
      region.write(value, at: start, style: fill.merging(roles[ink]))
    }
    if !isReadOnly {
      region.write(
        GlyphMark.dropdown.glyph(in: charset).text,
        at: TerminalPosition(column: columns - 2, row: 0),
        style: fill.merging(roles[isDisabled ? .disabled : .secondary]))
    }
  }

  private func text(of shown: Shown, ascii: Bool) -> String {
    let dash = ascii ? " - " : " – "
    let ellipsis = ascii ? "..." : "…"
    func written(_ day: CalendarDay) -> String {
      "\(day.month.shortName) \(day.day), \(day.month.year)"
    }
    switch shown {
    case .placeholder(let words):
      return words
    case .day(let day):
      return written(day)
    case .range(let from, nil):
      return written(from) + dash + ellipsis
    case .range(let from, let to?):
      // A year both ends share is named once, after them.
      let title = CalendarText.title(of: from...to, ascii: ascii)
      return from.month.year == to.month.year ? "\(title), \(to.month.year)" : title
    }
  }
}

/// The weeks of its month a calendar shows in a short window.
struct CalendarWindow: Equatable {
  var weeks: Range<Int>
  var tallWeeks: Bool
}

/// What a date field's layer has room for in a window of some rows: the note goes first,
/// then the ring, and under that the weeks scroll.
struct DatePopoverFit: Equatable {
  /// The columns of the month inside the ring.
  static let monthColumns = CalendarLayout.weekColumns

  let hasRing: Bool

  /// The weeks in sight.
  let weeks: Int

  /// The rows the layer takes.
  let rows: Int

  /// The blank cells between the layer's edge and the month.
  var inset: Int {
    hasRing ? 1 : 0
  }

  var columns: Int {
    Self.monthColumns + 2 * inset
  }

  init(rows room: Int?, tallWeeks: Bool, noteRows: Int) {
    let stride = tallWeeks ? 2 : 1
    let allWeeks = CalendarMonth.gridWeeks
    // The title and the weekdays' names stand above the weeks.
    let month = 2 + (allWeeks - 1) * stride + 1
    let whole = month + 2 + noteRows
    guard let room, room < whole else {
      (hasRing, weeks, rows) = (true, allWeeks, whole)
      return
    }
    if room >= month + 2 {
      (hasRing, weeks, rows) = (true, allWeeks, month + 2)
    } else if room >= month {
      (hasRing, weeks, rows) = (false, allWeeks, month)
    } else {
      // Every week that starts in the rows under the names.
      let fitting = max((room - 2 + stride - 1) / stride, 1)
      (hasRing, weeks, rows) = (false, fitting, 2 + (fitting - 1) * stride + 1)
    }
  }

  /// The weeks in sight after those from `first`: moved no further than keeps the week
  /// `cursor` among them, and never past the `count` weeks of the month.
  func shownWeeks(after first: Int, cursor: Int?, of count: Int) -> Range<Int> {
    var start = min(first, max(count - weeks, 0))
    if let cursor {
      start = max(cursor - weeks + 1, min(start, cursor))
    }
    start = max(start, 0)
    return start..<start + weeks
  }
}

/// The layer of a ``DateView``: its calendar in a ring. Its state is the first week in sight.
struct DatePopover: DescribedView, StatefulView, SizeAwareView {
  var calendar: CalendarView
  var tallWeeks: Bool
  var viewState = 0
  var laidOut: LaidOutGeometry?

  var viewDescription: ViewDescription {
    ViewDescription(role: "datePopover")
  }

  var pointerInterest: PointerInterest {
    [.presses, .hover]
  }

  var body: some View {
    DatePopoverLeaf(
      calendar: calendar.leaf, tallWeeks: tallWeeks, noteRows: noteRows,
      firstWeek: viewState, cursorWeek: cursorWeek(of: days),
      weekCount: weekCount(of: days)
    )
  }

  private var days: CalendarDays {
    calendar.days(calendar.viewState)
  }

  private var noteRows: Int {
    calendar.note.map {
      CalendarText.wrap($0, width: DatePopoverFit.monthColumns - 1).count
    } ?? 0
  }

  func reconcile(_ state: inout Int, isFocused: Bool) {
    if let size = laidOutSize {
      state = shownWeeks(in: fit(rows: size.rows), after: state).lowerBound
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    // The field keeps the calendar's state, so what the pointer asks for is its to take.
    .ignored
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let fit = fit(rows: pointer.size.rows)
    let calendar = calendar(in: fit)
    let event = calendar.describedEvent(for: inside(pointer, fit: fit))
    guard case .drag = pointer.kind, fit.weeks < weekCount(of: days), let event,
      let day = dayBeyond(event, in: calendar.window?.weeks ?? 0..<fit.weeks)
    else {
      return event
    }
    return DescribedEvent(name: event.name, value: .string(day.text))
  }

  func hoverPart(at pointer: PointerEvent) -> Int? {
    let fit = fit(rows: pointer.size.rows)
    return calendar(in: fit).hoverPart(at: inside(pointer, fit: fit))
  }

  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart] {
    let fit = fit(rows: size.rows)
    let inset = fit.inset
    return calendar(in: fit)
      .describedParts(in: inside(size, fit: fit), charset: charset)
      .map { part in
        var part = part
        part.rect = Rect(
          column: part.rect.origin.column + inset, row: part.rect.origin.row + inset,
          columns: part.rect.size.columns, rows: part.rect.size.rows)
        return part
      }
  }

  private func cursorWeek(of days: CalendarDays) -> Int? {
    days.cursor.flatMap { days.grid.firstIndex(of: $0) }.map { $0 / 7 }
  }

  /// The weeks of the month that hold a day.
  private func weekCount(of days: CalendarDays) -> Int {
    days.grid.lastIndex { $0 != nil }.map { $0 / 7 + 1 } ?? CalendarMonth.gridWeeks
  }

  private func fit(rows: Int) -> DatePopoverFit {
    DatePopoverFit(rows: rows, tallWeeks: tallWeeks, noteRows: noteRows)
  }

  private func shownWeeks(in fit: DatePopoverFit, after first: Int) -> Range<Int> {
    let days = days
    return fit.shownWeeks(
      after: first, cursor: cursorWeek(of: days), of: weekCount(of: days))
  }

  /// The calendar as the layer shows it in `fit`.
  private func calendar(in fit: DatePopoverFit) -> CalendarView {
    var shown = calendar
    shown.window = CalendarWindow(
      weeks: shownWeeks(in: fit, after: viewState), tallWeeks: tallWeeks)
    return shown
  }

  private func inside(_ size: TerminalSize, fit: DatePopoverFit) -> TerminalSize {
    TerminalSize(
      columns: max(size.columns - 2 * fit.inset, 0),
      rows: max(size.rows - 2 * fit.inset, 0))
  }

  private func inside(_ pointer: PointerEvent, fit: DatePopoverFit) -> PointerEvent {
    var pointer = pointer
    pointer.position = TerminalPosition(
      column: pointer.position.column - fit.inset, row: pointer.position.row - fit.inset)
    pointer.size = inside(pointer.size, fit: fit)
    return pointer
  }

  /// The day a week past the one `event` puts the cursor on, when a drag has just come to
  /// the first or the last week in sight and the month has more that way.
  private func dayBeyond(_ event: DescribedEvent, in shown: Range<Int>) -> CalendarDay? {
    let days = days
    guard case .string(let text)? = event.value, let day = CalendarDay(text),
      let week = days.grid.firstIndex(of: day).map({ $0 / 7 }),
      week != cursorWeek(of: days)
    else {
      return nil
    }
    let step: Int
    if week == shown.upperBound - 1, week + 1 < weekCount(of: days) {
      step = 7
    } else if week == shown.lowerBound, week > 0 {
      step = -7
    } else {
      return nil
    }
    // A week that the month only starts in may not reach down to this column.
    let beyond = day.adding(days: step).flatMap { $0.month == day.month ? $0 : nil }
    let target = beyond ?? (step > 0 ? day.month.last : day.month.first)
    return days.isAllowed(target) ? target : nil
  }
}

/// The drawing of a ``DatePopover``.
struct DatePopoverLeaf: Equatable, LeafView {
  var calendar: CalendarLeaf
  var tallWeeks: Bool
  var noteRows: Int
  var firstWeek: Int
  var cursorWeek: Int?
  var weekCount: Int

  private func fit(rows: Int?) -> DatePopoverFit {
    DatePopoverFit(rows: rows, tallWeeks: tallWeeks, noteRows: noteRows)
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let fit = fit(rows: proposal.height)
    return TerminalSize(
      columns: proposal.width.map { min($0, fit.columns) } ?? fit.columns,
      rows: fit.rows)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let fit = fit(rows: size.rows)
    // The layer covers what its cells draw over, so every one is drawn.
    let blank = String(repeating: " ", count: size.columns)
    for row in 0..<size.rows {
      region.write(blank, at: TerminalPosition(column: 0, row: row), style: Style())
    }
    if fit.hasRing {
      drawRing(in: &region, size: size, environment: environment)
    }
    var month = calendar
    month.weeks = fit.shownWeeks(after: firstWeek, cursor: cursorWeek, of: weekCount)
    region.with(
      Rect(
        column: fit.inset, row: fit.inset,
        columns: max(size.columns - 2 * fit.inset, 0),
        rows: max(size.rows - 2 * fit.inset, 0))
    ) { inside in
      month.render(in: &inside, state: &state, environment: environment)
    }
  }

  private func drawRing(
    in region: inout RenderRegion, size: TerminalSize, environment: EnvironmentValues
  ) {
    let glyphs = BorderStyle.rounded.glyphs(in: environment.charset)
    let border = environment.styleRoles[.border]
    let rule = String(
      repeating: String(glyphs.horizontal), count: max(size.columns - 2, 0))
    region.write(
      String(glyphs.topLeading) + rule + String(glyphs.topTrailing),
      at: TerminalPosition(column: 0, row: 0), style: border)
    for row in 1..<max(size.rows - 1, 1) {
      for column in [0, size.columns - 1] {
        region.write(
          String(glyphs.vertical), at: TerminalPosition(column: column, row: row),
          style: border)
      }
    }
    region.write(
      String(glyphs.bottomLeading) + rule + String(glyphs.bottomTrailing),
      at: TerminalPosition(column: 0, row: size.rows - 1), style: border)
  }
}
