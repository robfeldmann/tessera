import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The days a calendar draws, worked out from its props and its view state.
struct CalendarDays: Equatable {
  /// The cells of the grid: six weeks of a month with `nil` outside it, or the seven days of
  /// a week strip.
  var grid: [CalendarDay?] = []
  /// The days that are chosen: a day, the ends of a range, or a range's first end.
  var chosen: [CalendarDay] = []
  /// The days from the first chosen end to the last, one day for a single chosen day.
  var span: ClosedRange<CalendarDay>?
  /// The day drawn under the cursor.
  var cursor: CalendarDay?
  var today: CalendarDay?
  var earliest: CalendarDay?
  var latest: CalendarDay?
  var marks: [CalendarDay: Tone?] = [:]

  /// The six weeks of `month`, for weeks that start on the weekday `weekStart`.
  static func weeks(of month: CalendarMonth, weekStart: Int) -> [CalendarDay?] {
    let lead = month.leadingBlanks(weekStart: weekStart)
    return (0..<CalendarMonth.gridWeeks * 7).map {
      CalendarDay(month: month, day: $0 - lead + 1)
    }
  }

  /// The seven days that end on `last`.
  static func week(endingOn last: CalendarDay?) -> [CalendarDay?] {
    (-6...0).map { last?.adding(days: $0) }
  }

  /// Whether the limits leave `day` open.
  func isAllowed(_ day: CalendarDay) -> Bool {
    (earliest.map { day >= $0 } ?? true) && (latest.map { day <= $0 } ?? true)
  }

  /// Whether a day the limits leave open lies anywhere from `month` towards `other`.
  func leads(from month: CalendarMonth, to other: CalendarMonth) -> Bool {
    if let earliest, let latest, earliest > latest {
      return false
    }
    if other < month {
      return earliest.map { $0 < month.first } ?? true
    }
    return other > month && (latest.map { $0 > month.last } ?? true)
  }

  /// The month `offset` months from `month`, or `nil` when no open day lies that way.
  func month(_ offset: Int, from month: CalendarMonth) -> CalendarMonth? {
    month.adding(months: offset).flatMap { leads(from: month, to: $0) ? $0 : nil }
  }
}

/// Where a calendar puts its parts in a width: the one geometry the measuring, the drawing,
/// the pointer and the described parts share.
struct CalendarLayout: Equatable {
  /// The cells of a day: a lead, two digits and a trail.
  static let dayColumns = 4
  /// The cells of a week.
  static let weekColumns = 7 * dayColumns
  /// The cells a step takes a press on.
  static let stepColumns = 4
  /// The blank cells between the presets and the strip beside them.
  private static let gutter = 3

  let size: TerminalSize
  /// The row of the title, above the weekdays' row and the days.
  let titleRow: Int
  /// The column of the first day's cell.
  let gridColumn: Int
  /// The row of the first week.
  let gridRow: Int
  /// The rows from one week to the next.
  let rowStride: Int
  /// The rows the weeks take, the blank ones between them included.
  let gridRows: Int
  /// Whether the title's row ends in the steps to the other months.
  let hasSteps: Bool
  /// The presets, one to a row from row 0.
  let presetCount: Int
  /// The cells a preset's row takes: its bar, its label and a blank.
  let presetColumns: Int
  /// The note, wrapped, on the rows under the days.
  let note: [String]
  /// The weeks of the grid that are drawn; a month's six unless a short window scrolls
  /// them.
  let weeks: Range<Int>

  init(
    variant: CalendarVariant?,
    presets: [CalendarPreset],
    note: String?,
    tallWeeks: Bool,
    width proposal: Int?,
    weeks: Range<Int> = 0..<CalendarMonth.gridWeeks
  ) {
    self.weeks = weeks
    let isWeek = variant == .week
    presetCount = isWeek ? presets.count : 0
    presetColumns =
      presetCount == 0
      ? 0 : (presets.map { cellWidth(of: $0.label ?? $0.id) }.max() ?? 0) + 2
    let besideColumn = presetColumns + Self.gutter
    let isBeside =
      presetCount > 0 && proposal.map { $0 >= besideColumn + Self.weekColumns } ?? true
    let isStacked = presetCount > 0 && !isBeside
    gridColumn = isBeside ? besideColumn : 0
    titleRow = isStacked ? presetCount + 1 : 0
    gridRow = titleRow + 2
    rowStride = !isWeek && tallWeeks ? 2 : 1
    gridRows = isWeek ? 1 : (weeks.count - 1) * rowStride + 1
    hasSteps = !isWeek

    let base = gridColumn + Self.weekColumns
    let noteColumn = gridColumn + 1
    let natural = max(
      base,
      note.map { noteColumn + CalendarText.widest($0) } ?? 0,
      isStacked ? presetColumns : 0)
    // A width under the month's cuts the calendar at the edge, note and all, so the note
    // wraps only where the month itself fits.
    let columns = proposal.map { $0 < base ? natural : min($0, natural) } ?? natural
    self.note = note.map { CalendarText.wrap($0, width: columns - noteColumn) } ?? []
    let block = gridRows + 2 + self.note.count
    size = TerminalSize(
      columns: columns, rows: isStacked ? titleRow + block : max(presetCount, block))
  }

  /// The hovered part of the preset `row` rows down: the parts before these are the days,
  /// by their index on the grid.
  static func part(ofPreset row: Int) -> Int {
    CalendarMonth.gridWeeks * 7 + row
  }

  /// Whether the week of the day at `index` of the grid is drawn.
  func shows(_ index: Int) -> Bool {
    weeks.contains(index / 7)
  }

  /// The first cell of the day at `index` of the grid.
  func position(ofDay index: Int) -> TerminalPosition {
    TerminalPosition(
      column: gridColumn + index % 7 * Self.dayColumns,
      row: gridRow + (index / 7 - weeks.lowerBound) * rowStride)
  }

  /// The index of the grid's cell at `position`. A blank row under a week is that week's.
  func day(at position: TerminalPosition) -> Int? {
    let column = position.column - gridColumn
    let row = position.row - gridRow
    guard (0..<Self.weekColumns).contains(column), (0..<gridRows).contains(row) else {
      return nil
    }
    return (row / rowStride + weeks.lowerBound) * 7 + column / Self.dayColumns
  }

  /// The first cell of the step `offset` months away, -1 or 1.
  func position(ofStep offset: Int) -> TerminalPosition {
    TerminalPosition(
      column: gridColumn + Self.weekColumns - Self.stepColumns * (offset < 0 ? 2 : 1),
      row: 0)
  }

  /// The months the step at `position` leads away, -1 or 1.
  func step(at position: TerminalPosition) -> Int? {
    guard hasSteps, position.row == 0 else {
      return nil
    }
    return [-1, 1].first { offset in
      let start = self.position(ofStep: offset).column
      return (start..<start + Self.stepColumns).contains(position.column)
    }
  }

  /// The index of the preset whose row holds `position`.
  func preset(at position: TerminalPosition) -> Int? {
    guard (0..<presetColumns).contains(position.column),
      (0..<presetCount).contains(position.row)
    else {
      return nil
    }
    return position.row
  }
}

/// The words of a calendar's text.
enum CalendarText {
  static func widest(_ text: String) -> Int {
    text.split(separator: "\n", omittingEmptySubsequences: false)
      .map { cellWidth(of: String($0)) }
      .max() ?? 0
  }

  /// `text` broken into lines of `width` cells: between words where it can be, inside a word
  /// that is wider than a line.
  static func wrap(_ text: String, width: Int) -> [String] {
    let width = max(width, 1)
    var lines: [String] = []
    for paragraph in text.split(separator: "\n", omittingEmptySubsequences: false) {
      var line = ""
      var used = 0
      for word in paragraph.split(separator: " ") {
        let wordWidth = cellWidth(of: String(word))
        if used > 0, used + 1 + wordWidth <= width {
          line += " " + word
          used += 1 + wordWidth
          continue
        }
        if used > 0 {
          lines.append(line)
          line = ""
          used = 0
        }
        for character in word {
          let characterWidth = cellWidth(of: String(character))
          if used > 0, used + characterWidth > width {
            lines.append(line)
            line = ""
            used = 0
          }
          line.append(character)
          used += characterWidth
        }
      }
      lines.append(line)
    }
    return lines
  }

  /// The words of a week calendar's title for `span`, with the years when it crosses one.
  static func title(of span: ClosedRange<CalendarDay>, ascii: Bool) -> String {
    let first = span.lowerBound
    let last = span.upperBound
    let dash = ascii ? " - " : " – "
    var text = "\(first.month.shortName) \(first.day)"
    if first.month.year != last.month.year {
      text += ", \(first.month.year)" + dash
      text += "\(last.month.shortName) \(last.day), \(last.month.year)"
    } else if first != last {
      text += dash
      if first.month != last.month {
        text += last.month.shortName + " "
      }
      text += String(last.day)
    }
    return text
  }
}

/// The drawing of a ``CalendarView``.
struct CalendarLeaf: Equatable, LeafView {
  var days: CalendarDays
  var month: CalendarMonth?
  var variant: CalendarVariant?
  var weekStart: Int
  var presets: [CalendarPreset]
  var preset: String?
  var note: String?
  /// Whether the calendar takes no input, so its cursor is the program's and always drawn.
  var isReadOnly = false
  /// The weeks drawn.
  var weeks = 0..<CalendarMonth.gridWeeks

  private static func mark(_ tone: Tone?, in charset: Charset) -> String {
    let plain = charset == .ascii ? "*" : "•"
    let glyph: String? =
      switch tone {
      case .error: charset == .ascii ? "x" : IconName.x.glyph(in: .unicode).text
      case .info: charset == .ascii ? "i" : IconName.info.glyph(in: .unicode).text
      case .success: charset == .ascii ? "+" : IconName.check.glyph(in: .unicode).text
      case .warning: charset == .ascii ? "!" : IconName.warn.glyph(in: .unicode).text
      case .accent, .muted, .neutral, .pending, .user, nil: nil
      }
    return glyph ?? plain
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    layout(width: proposal.width, environment: environment).size
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let layout = layout(width: region.bounds.size.columns, environment: environment)
    let roles = environment.styleRoles
    drawPresets(layout, environment: environment, in: &region)
    drawTitle(layout, environment: environment, in: &region)

    let names = CalendarWeekdays.names
    for index in 0..<7 {
      // A week strip ends on any day, so its columns are named by the days in them.
      let strip =
        variant == .week && days.grid.indices.contains(index) ? days.grid[index] : nil
      region.write(
        names[strip?.weekday ?? (weekStart + index) % 7],
        at: TerminalPosition(
          column: layout.gridColumn + index * CalendarLayout.dayColumns + 1,
          row: layout.titleRow + 1),
        style: roles[.secondary])
    }

    // A read-only calendar asks for no movements, so what an outer view hovers is not its.
    let hovered = isReadOnly ? nil : environment.hoveredPart
    for (index, day) in days.grid.enumerated() {
      if let day, layout.shows(index) {
        draw(
          day, at: layout.position(ofDay: index), isUnderPointer: index == hovered,
          environment: environment, in: &region)
      }
    }

    for (index, line) in layout.note.enumerated() {
      region.writeWords(
        line,
        at: TerminalPosition(
          column: layout.gridColumn + 1, row: layout.gridRow + layout.gridRows + index),
        style: roles[.secondary])
    }
  }

  private func layout(width: Int?, environment: EnvironmentValues) -> CalendarLayout {
    CalendarLayout(
      variant: variant, presets: presets, note: note,
      tallWeeks: environment.kindLooks.calendarWeek == .twoRows, width: width,
      weeks: weeks)
  }

  private func drawPresets(
    _ layout: CalendarLayout, environment: EnvironmentValues,
    in region: inout RenderRegion
  ) {
    let roles = environment.styleRoles
    let isFocused = environment.isFocused
    for (row, item) in presets.prefix(layout.presetCount).enumerated() {
      var fill = Style()
      if item.id == preset {
        fill = roles.currentRowFill(isFocused: isFocused)
        region.write(
          String(repeating: " ", count: layout.presetColumns - 1),
          at: TerminalPosition(column: 1, row: row), style: fill)
        // The bar's cell takes a fill that is a colour, and never a reversed one.
        let bar = roles.currentRowBar(isFocused: isFocused)
        region.write(
          GlyphMark.presetBar.glyph(in: environment.charset).text,
          at: TerminalPosition(column: 0, row: row),
          style: fill.attributes.contains(.reverse) ? bar : fill.merging(bar))
      }
      let label = item.label ?? item.id
      var style = fill.merging(roles[.primary])
      let isHovered =
        !isReadOnly && item.id != preset
        && environment.hoveredPart == CalendarLayout.part(ofPreset: row)
      if isHovered {
        style = roles.hovered(style, isLabel: true)
        if roles[.hover].background != .default {
          region.write(
            String(repeating: " ", count: layout.presetColumns - 1),
            at: TerminalPosition(column: 1, row: row), style: roles.hovered(Style()))
        }
      }
      if item.id == preset || isHovered {
        region.write(label, at: TerminalPosition(column: 1, row: row), style: style)
      } else {
        region.writeWords(label, at: TerminalPosition(column: 1, row: row), style: style)
      }
    }
  }

  private func drawTitle(
    _ layout: CalendarLayout, environment: EnvironmentValues,
    in region: inout RenderRegion
  ) {
    let roles = environment.styleRoles
    let isAscii = environment.charset == .ascii
    let title: String? =
      variant == .week
      ? days.span.map { CalendarText.title(of: $0, ascii: isAscii) }
      : month.map { "\($0.name) \($0.year)" }
    if let title {
      region.writeWords(
        title, at: TerminalPosition(column: layout.gridColumn + 1, row: layout.titleRow),
        style: roles[.primary].merging(Style(attributes: .bold)))
    }
    guard layout.hasSteps, let month else {
      return
    }
    for offset in [-1, 1] {
      let isEnabled = days.month(offset, from: month) != nil
      let glyph = offset < 0 ? (isAscii ? "<" : "◂") : (isAscii ? ">" : "▸")
      let step = layout.position(ofStep: offset)
      region.write(
        glyph, at: TerminalPosition(column: step.column + 2, row: step.row),
        style: roles[isEnabled ? .secondary : .disabled])
    }
  }

  /// The four cells of `day`, from `position`.
  private func draw(
    _ day: CalendarDay, at position: TerminalPosition, isUnderPointer: Bool,
    environment: EnvironmentValues, in region: inout RenderRegion
  ) {
    let roles = environment.styleRoles
    let charset = environment.charset
    let isBracketed = environment.kindLooks.calendarEnds == .brackets
    let isMonochrome = roles.resolution(of: .accent).tier == .monochrome
    let isChosen = days.chosen.contains(day)
    // A person's cursor shows only while the calendar has the focus.
    let isCursor = days.cursor == day && (isReadOnly || environment.isFocused)
    let isToday = days.today == day
    let isAllowed = days.isAllowed(day)

    // The band runs from the first chosen end to the last without a gap; a cap ends it.
    var bandsLead = false
    var bandsTrail = false
    if let span = days.span, span.lowerBound != span.upperBound, span.contains(day) {
      bandsLead = day != span.lowerBound || !isChosen
      bandsTrail = day != span.upperBound || !isChosen
    }
    let band = bandsLead || bandsTrail ? roles.faint(.accent) : Style()
    let inkOfCaps = isMonochrome ? Style() : roles[.accent]
    let paren = roles[isAllowed ? .primary : .disabled]
    let caps =
      isBracketed ? CapShape.squared.caps(in: .ascii) : CapShape.squared.caps(in: charset)
    let hasLeadCap = isChosen && (isBracketed || day == days.span?.lowerBound)
    let hasTrailCap = isChosen && (isBracketed || day == days.span?.upperBound)
    let hasParens = isToday && !isChosen && !isBracketed

    // A chosen day and a day inside the range keep their own fill under the pointer.
    let isHovered = isUnderPointer && !isChosen && !bandsLead && !bandsTrail
    func write(_ text: String, _ offset: Int, _ style: Style) {
      region.write(
        text, at: TerminalPosition(column: position.column + offset, row: position.row),
        style: isHovered ? roles.hovered(style) : style)
    }
    if isHovered, roles[.hover].background != .default {
      write("    ", 0, Style())
    }
    func blank(_ offset: Int, inBand: Bool) {
      if inBand {
        write(" ", offset, band)
      }
    }

    if isCursor {
      write(
        GlyphMark.cursor.glyph(in: charset).text, 0,
        (bandsLead ? band : Style())
          .merging(roles[.focus].merging(Style(attributes: .bold))))
    } else if hasLeadCap {
      write(caps.leading, 0, inkOfCaps)
    } else if hasParens {
      write("(", 0, bandsLead ? band.merging(paren) : paren)
    } else {
      blank(0, inBand: bandsLead)
    }

    if let tone = days.marks[day] {
      let ink =
        if let tone {
          roles[tone.role]
        } else {
          isMonochrome ? Style() : roles[.accent]
        }
      write(Self.mark(tone, in: charset), 3, bandsTrail ? band.merging(ink) : ink)
    } else if hasTrailCap {
      write(caps.trailing, 3, inkOfCaps)
    } else if hasParens {
      write(")", 3, bandsTrail ? band.merging(paren) : paren)
    } else {
      blank(3, inBand: bandsTrail)
    }

    // The digits keep their style whatever stands beside them.
    var style: Style
    var fill: Style?
    if isChosen {
      style = RoleFill.solid(.accent).style(in: roles)
      fill = style
    } else if isCursor {
      fill = bandsLead || bandsTrail ? band : nil
      style = (fill ?? Style()).merging(roles[.focus].merging(Style(attributes: .bold)))
    } else if bandsLead || bandsTrail {
      style = band
      fill = band
    } else {
      style = roles[isAllowed ? .primary : .disabled]
    }
    if isToday {
      style = style.merging(Style(underlineStyle: .single))
    }
    if isHovered {
      style = roles.hovered(style, isLabel: true)
    }
    let digits = String(day.day)
    if digits.count == 1, let fill {
      write(" ", 1, fill)
    }
    write(digits, 3 - digits.count, style)
  }

}

extension FrameRegion {
  /// Writes `text` word by word, so the cells between two words keep what is behind them.
  mutating func writeWords(
    _ text: String, at position: TerminalPosition, style: Style
  ) {
    var column = position.column
    for word in text.split(separator: " ", omittingEmptySubsequences: false) {
      if !word.isEmpty {
        let word = String(word)
        write(word, at: TerminalPosition(column: column, row: position.row), style: style)
        column += cellWidth(of: word)
      }
      column += 1
    }
  }
}
