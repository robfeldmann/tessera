import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The cells of a ``Picker``'s sheet: its ring and all in it but the preview.
struct PickerCells: Equatable, LeafView {
  typealias Body = Never

  let face: PickerFace

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let rows = PickerPlan.rows(of: face)
    let most: Int? =
      switch face.size {
      case .md: PickerPlan.narrowColumns
      case .lg: PickerPlan.wideColumns
      case .screen: nil
      }
    let columns =
      proposal.width.map { min($0, most ?? $0) } ?? most ?? PickerPlan.wideColumns
    return TerminalSize(
      columns: columns,
      rows: face.size == .md
        ? min(rows, proposal.height ?? rows) : proposal.height ?? rows)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    guard size.columns > 2, size.rows > 1 else {
      return
    }
    let plan = PickerPlan(face, size: size, environment: environment)
    var painter = PickerPainter(plan)
    painter.paint()
    painter.canvas.render(in: &region, base: environment.defaultStyle)
    guard let query = face.query, let row = plan.queryRow else {
      return
    }
    let room = plan.queryColumns
    let split = query.split(room.count)
    query.render(
      in: &region, column: room.lowerBound, row: row, columns: split.columns,
      fill: Style(), roles: environment.styleRoles,
      showsCaret: face.focus == .list && face.confirm == nil)
    if split.showsCount {
      region.write(
        query.count,
        at: TerminalPosition(
          column: room.upperBound - cellWidth(of: query.count), row: row),
        style: environment.defaultStyle.merging(environment.styleRoles[.secondary]))
    }
  }
}

/// Puts a ``PickerPlan`` on a canvas.
struct PickerPainter {
  /// The most chips a row shows before it counts the rest.
  private static let mostChips = 3
  /// The cells a detail is worth drawing in.
  private static let fewestDetailColumns = 6

  let plan: PickerPlan
  let roles: StyleRoles
  let charset: Charset
  var canvas: CellCanvas

  private var face: PickerFace { plan.face }
  private var environment: EnvironmentValues { plan.environment }

  /// The part under the pointer.
  private var hovered: Int? { plan.environment.hoveredPart }

  init(_ plan: PickerPlan) {
    self.plan = plan
    roles = plan.environment.styleRoles
    charset = plan.charset
    canvas = CellCanvas(columns: plan.size.columns, rows: plan.size.rows)
  }

  mutating func paint() {
    paintRing()
    switch face.state {
    case .loading:
      paintSkeleton()
    case .error:
      paintMessage(isError: true)
    case .ready:
      if face.listing.rows.isEmpty {
        paintMessage(isError: false)
      } else {
        paintHeadLine()
        paintRows()
      }
    }
    paintBar()
  }

  private mutating func put(_ line: RowLine, column: Int, row: Int) {
    var column = column
    for run in line.runs {
      canvas.put(run.text, column: column, row: row, style: run.style)
      column += cellWidth(of: run.text)
    }
  }
}

// MARK: - Ring

extension PickerPainter {
  private mutating func paintRing() {
    let glyphs = BorderStyle.rounded.glyphs(in: charset)
    let border = roles[.border]
    let (last, bottom) = (plan.size.columns - 1, plan.size.rows - 1)
    func across(_ start: String, _ end: String) -> String {
      start + String(repeating: glyphs.horizontal, count: max(last - 1, 0)) + end
    }
    canvas.put(
      across("\(glyphs.topLeading)", "\(glyphs.topTrailing)"), column: 0, row: 0,
      style: border)
    for row in 1..<max(bottom, 1) {
      // The page behind would show through a cell nothing is drawn in.
      canvas.blank(1..<max(last, 1), row: row, style: Style())
      canvas.put("\(glyphs.vertical)", column: 0, row: row, style: border)
      canvas.put("\(glyphs.vertical)", column: last, row: row, style: border)
    }
    canvas.put(
      across("\(glyphs.bottomLeading)", "\(glyphs.bottomTrailing)"), column: 0,
      row: bottom, style: border)
    let isPlain = charset == .ascii
    for row in plan.rules {
      canvas.put(
        across(isPlain ? "+" : "├", isPlain ? "+" : "┤"), column: 0, row: row,
        style: border)
    }
    paintTitle()
    if let escape = plan.escape {
      canvas.put(" esc ", column: escape.lowerBound - 1, row: 0, style: roles[.secondary])
    }
  }

  /// The icon, the title and the subtitle in the top edge, a blank before and after them.
  private mutating func paintTitle() {
    var title = roles[.primary]
    title.attributes.insert(.bold)
    var line = RowLine()
    if charset != .ascii, let icon = face.icon?.glyph(in: charset), !icon.isNone {
      line.append(icon.beforeLabel, roles[.accent])
    }
    if let text = face.title {
      line.append(text.rowLine(base: title, in: environment))
    }
    if face.state == .loading {
      line.append("  " + charset.truncationMark, roles[.secondary])
    }
    if let subtitle = face.subtitle, plan.size.columns >= PickerPlan.narrowColumns {
      line.append("  ")
      line.append(subtitle.rowLine(base: roles[.secondary], in: environment))
    }
    let end = plan.escape.map { $0.lowerBound - 2 } ?? plan.size.columns - 2
    guard line.width > 0, end > 5 else {
      return
    }
    line = line.truncated(to: end - 4, mark: charset.truncationMark)
    canvas.blank(2..<line.width + 4, row: 0, style: Style())
    put(line, column: 3, row: 0)
  }
}

// MARK: - List

extension PickerPainter {
  private mutating func paintSkeleton() {
    let start = plan.list.columns.lowerBound + 2
    for (index, row) in plan.list.rows.enumerated().prefix(
      PickerPlan.skeletonColumns.count)
    {
      let end = min(
        start + PickerPlan.skeletonColumns[index], plan.list.columns.upperBound - 1)
      let surface = roles[.surface].background
      // A surface that paints nothing would leave the sheet empty.
      let bar = charset == .ascii ? "-" : surface == .default ? "░" : "█"
      canvas.put(
        String(repeating: bar, count: max(end - start, 0)), column: start, row: row,
        style: surface == .default ? roles[.secondary] : Style(foreground: surface))
    }
  }

  private mutating func paintMessage(isError: Bool) {
    guard let message = face.message, !plan.list.rows.isEmpty else {
      return
    }
    var line = RowLine()
    if isError {
      line.append(charset == .ascii ? "! " : "✘ ", roles[.error])
    }
    line.append(
      message.rowLine(
        base: isError ? roles[.primary] : roles[.secondary], in: environment))
    put(
      line.truncated(to: plan.list.columns.count - 2, mark: charset.truncationMark),
      column: plan.list.columns.lowerBound + 1, row: plan.list.rows.lowerBound)
  }

  /// The line over the rows: the group the first of them stands in, and the heads.
  private mutating func paintHeadLine() {
    guard plan.hasHeadLine, !plan.list.rows.isEmpty else {
      return
    }
    let row = plan.list.rows.lowerBound
    if let group = face.listing.group(over: plan.linesInSight.lowerBound) {
      paintGroup(group, row: row, end: plan.labelEnd)
    }
    for fact in plan.facts {
      let column = face.listing.catalog.columns[fact.index]
      let head = column.head ?? ""
      canvas.put(
        head,
        column: column.isLeading
          ? fact.columns.lowerBound : fact.columns.upperBound - cellWidth(of: head),
        row: row, style: roles[.secondary])
    }
  }

  private mutating func paintGroup(_ group: PickerListing.Group, row: Int, end: Int) {
    let start = plan.list.columns.lowerBound + 2
    let count = " \(PagerFigures.grouped(group.count))"
    let label = CellText.cut(
      group.label, to: end - start - cellWidth(of: count), mark: charset.truncationMark)
    canvas.put(label + count, column: start, row: row, style: roles[.secondary])
  }

  private mutating func paintRows() {
    let sight = plan.linesInSight
    for index in sight {
      let row = plan.lineRows.lowerBound + index - sight.lowerBound
      let line = face.listing.lines[index]
      switch line.content {
      case .group(let group):
        paintGroup(
          face.listing.groups[group], row: row, end: plan.list.columns.upperBound - 1)
      case .row(let place, let part):
        if row == plan.confirmRow {
          paintConfirm(row: row)
        } else {
          put(
            rowLine(at: place, part: part).line, column: plan.list.columns.lowerBound,
            row: row)
        }
      }
    }
    RowRing.drawThumb(
      in: &canvas, column: plan.size.columns - 1, row: plan.lineRows.lowerBound,
      count: face.listing.lines.count, visible: plan.lineRows.count,
      offset: sight.lowerBound, style: roles[.accent], charset: charset)
  }

  private mutating func paintConfirm(row: Int) {
    guard let confirm = face.confirm else {
      return
    }
    let start = plan.list.columns.lowerBound
    canvas.put(
      GlyphMark.selectionBar.glyph(in: charset).text, column: start, row: row,
      style: roles.currentRowBar(isFocused: true))
    let end =
      plan.buttons.first { $0.target == .confirm(isOK: false) }?.columns.lowerBound
      ?? plan.list.columns.upperBound
    var style = roles[.primary]
    style.attributes.insert(.bold)
    canvas.put(
      CellText.cut(confirm.text, to: end - start - 3, mark: charset.truncationMark),
      column: start + 2, row: row, style: style)
  }
}

extension PickerColumn {
  /// Whether its facts stand at the left of the column, as text does.
  var isLeading: Bool {
    format == .text || format == nil
  }
}

// MARK: - Row

extension PickerPainter {
  /// The styles of one row.
  private struct Ink {
    var label: Style
    var secondary: Style
    var accent: Style
    /// The matched letters; `nil` where a row marks none.
    var match: Style?
    /// Whether reverse video paints the row, on which no chip can be reversed again.
    var isReversed = false
  }

  /// The cells of one line of the row at `place`, from side to side, and whether it says
  /// in full why the row is disabled.
  func rowLine(at place: Int, part: Int) -> (line: RowLine, showsReason: Bool) {
    let item = face.listing.row(at: place)
    let isSelected = item.id == face.selected
    let isFocused = face.focus == .list
    let isDisabled = item.disabled != nil
    let fill = isSelected ? roles.currentRowFill(isFocused: isFocused) : Style()
    let isHovered = !isSelected && !isDisabled && hovered == place
    var ink = Ink(
      label: Style(), secondary: roles[.secondary],
      accent: roles[isSelected && !isFocused ? .secondary : .accent],
      isReversed: fill.attributes.contains(.reverse))
    if isDisabled {
      ink.label = roles[.disabled]
      ink.secondary = roles[.disabled]
      ink.accent = roles[.disabled]
    } else {
      var match = roles[.accent]
      match.attributes.insert(.bold)
      ink.match = match
    }
    if isHovered {
      ink.label = roles.hovered(ink.label, isLabel: true)
    }
    let start = plan.list.columns.lowerBound
    let width = plan.list.columns.count
    var line = RowLine()
    line.append(
      isSelected ? GlyphMark.selectionBar.glyph(in: charset).text : " ",
      isSelected ? roles.currentRowBar(isFocused: isFocused) : Style())
    line.append(" ")
    if plan.labelStart - start > 2 {
      line.append(lead(of: item, ink: ink))
    }
    let body = body(of: item, index: face.listing.rows[place], ink: ink)
    line.append(body.line)
    for fact in plan.facts {
      line = line.padded(to: fact.columns.lowerBound - start)
      line.append(self.fact(fact, of: item, ink: ink))
    }
    if isSelected {
      line = line.filled(fill, from: ink.isReversed ? 1 : 0, to: width)
    } else if isHovered {
      line = line.hovered(to: width, roles: roles)
    }
    return (line, body.showsReason)
  }

  /// The two cells before a label: the check of a row in use, else its icon or its dot.
  private func lead(of item: PickerItem, ink: Ink) -> RowLine {
    var line = RowLine()
    if face.current.contains(item.id) {
      line.append(charset.checkMark, ink.accent)
    } else if charset != .ascii {
      if let icon = item.icon?.glyph(in: charset), !icon.isNone {
        let tone = item.disabled == nil ? item.tone.map { roles[$0.role] } : nil
        line.append(icon.text, tone ?? ink.accent)
      } else if let dot = item.dot {
        line.append("●", item.disabled == nil ? roles[dot.role] : ink.accent)
      }
    }
    return line.padded(to: 2)
  }

  /// Whether the dot of `item` stands after its label, its icon or its check leading.
  private func trailsDot(_ item: PickerItem) -> Bool {
    guard charset != .ascii, item.dot != nil else {
      return false
    }
    return face.current.contains(item.id)
      || item.icon.map { !$0.glyph(in: charset).isNone } == true
  }

  /// The label with what follows it up to the facts.
  private func body(
    of item: PickerItem, index: Int, ink: Ink
  ) -> (line: RowLine, showsReason: Bool) {
    let room = max(plan.labelEnd - plan.labelStart, 0)
    let label = label(of: item, index: index, room: room, ink: ink)
    var line = label.line
    let hasReason = item.reason != nil
    guard !label.isCut else {
      return (line, !hasReason)
    }
    if trailsDot(item), let dot = item.dot, line.width + 2 <= room {
      line.append(" ")
      line.append("●", roles[dot.role])
    }
    line.append(chips(of: item, room: room - line.width, ink: ink))
    let detail: RowLine
    if let reason = item.reason {
      var style = ink.secondary
      style.attributes.insert(.italic)
      detail = RowLine([RowRun(text: reason, style: style)])
    } else if let text = item.detail {
      detail = text.rowLine(base: ink.secondary, in: environment)
    } else {
      return (line, true)
    }
    let left = room - line.width - 2
    guard left >= min(Self.fewestDetailColumns, detail.width) else {
      return (line, !hasReason)
    }
    line.append("  ")
    line.append(detail.truncated(to: left, mark: charset.truncationMark))
    return (line, !hasReason || detail.width <= left)
  }

  /// The label of `item` in `room` cells. One in a fixed pitch with a `/` in it is cut
  /// before its last part, since that is what tells the rows apart.
  private func label(
    of item: PickerItem, index: Int, room: Int, ink: Ink
  ) -> (line: RowLine, isCut: Bool) {
    let mark = charset.truncationMark
    var line = item.label.rowLine(base: ink.label, in: environment)
    let text = item.label.plainText
    let tail = item.isMono ? text.lastIndex(of: "/") : nil
    let head = tail.map { text.distance(from: text.startIndex, to: $0) + 1 } ?? 0
    let marks = ink.match == nil ? [] : matches(of: item, index: index, text: text)
    if head > 0 || !marks.isEmpty {
      var cells = line.cells
      for place in cells.indices {
        if marks.contains(where: { $0.contains(place) }), let match = ink.match {
          cells[place].style = cells[place].style.merging(match)
        } else if place < head {
          cells[place].style = cells[place].style.merging(ink.secondary)
        }
      }
      line = RowLine(cells: cells)
      let rest = RowLine(cells: Array(cells.dropFirst(max(head - 1, 0))))
      if line.width > room, head > 1, room - rest.width >= 1 + cellWidth(of: mark) {
        let start = RowLine(cells: Array(cells.prefix(head - 1)))
        var cut = start.truncated(to: room - rest.width, mark: mark)
        cut.append(rest)
        return (cut, true)
      }
    }
    return (line.truncated(to: room, mark: mark), line.width > room)
  }

  /// The characters of the label the query matched.
  private func matches(of item: PickerItem, index: Int, text: String) -> [Range<Int>] {
    if face.listing.hasOwnMatches {
      return face.listing.matches[index].map { [$0] } ?? []
    }
    let units = text.utf16
    func character(_ unit: Int) -> Int {
      let place = units.index(
        units.startIndex, offsetBy: min(max(unit, 0), units.count))
      return text.distance(from: text.startIndex, to: place)
    }
    return (face.hits[item.id] ?? item.hits).compactMap { hit in
      let (start, end) = (character(hit.from), character(hit.to))
      return start < end ? start..<end : nil
    }
  }

  /// The badges and the chips there is room for, three at most, and how many more there are.
  private func chips(of item: PickerItem, room: Int, ink: Ink) -> RowLine {
    let count = item.badges.count + item.chips.count
    guard count > 0 else {
      return RowLine()
    }
    for shown in stride(from: min(count, Self.mostChips), through: 0, by: -1) {
      var line = RowLine()
      for place in 0..<shown {
        line.append(" ")
        line.append(chip(at: place, of: item, ink: ink))
      }
      if shown < count {
        line.append(" ")
        line.append(
          chip("+\(count - shown)", fill: .faint(.secondary), role: .secondary, ink: ink))
      }
      if line.width <= room {
        return line
      }
    }
    return RowLine()
  }

  private func chip(at place: Int, of item: PickerItem, ink: Ink) -> RowLine {
    guard place >= item.badges.count else {
      let badge = item.badges[place]
      return chip(
        badge.text, fill: badge.tone.badgeFill, role: badge.tone?.role ?? .primary,
        ink: ink)
    }
    let chip = item.chips[place - item.badges.count]
    let role: StyleRole = chip.isOn ? .accent : .secondary
    let dot = charset == .ascii || chip.isOn ? nil : chip.dot
    return self.chip(chip.text, dot: dot, fill: .faint(role), role: role, ink: ink)
  }

  /// `text` between the squared caps. On a disabled row and on one painted by reverse video
  /// it stands in brackets, in the row's ink.
  private func chip(
    _ text: String, dot: SpanToken? = nil, fill: RoleFill, role: StyleRole, ink: Ink
  ) -> RowLine {
    if ink.isReversed || ink.match == nil {
      let caps = CapShape.squared.caps(in: .ascii)
      return RowLine([
        RowRun(
          text: caps.leading + (dot == nil ? "" : "● ") + text + caps.trailing,
          style: ink.label)
      ])
    }
    var line = RowLine.capped(
      (dot == nil ? "" : "● ") + text, fill: fill, role: role, in: environment)
    if let color = dot?.role {
      var cells = line.cells
      cells[1].style = cells[1].style.merging(Style(foreground: roles[color].foreground))
      line = RowLine(cells: cells)
    }
    return line
  }

  /// A fact in the cells of its column.
  private func fact(_ fact: PickerPlan.Fact, of item: PickerItem, ink: Ink) -> RowLine {
    let column = face.listing.catalog.columns[fact.index]
    let width = fact.columns.count
    var line = RowLine()
    guard let value = item.facts[column.id] else {
      return line
    }
    if column.format == .bar, case .number(let share) = value {
      let cells = PickerFact.barColumns
      let filled = Int((min(max(share, 0), 1) * Double(cells)).rounded())
      line.append(String(repeating: " ", count: max(width - cells, 0)))
      line.append(
        String(repeating: charset == .ascii ? "#" : "█", count: filled), ink.accent)
      line.append(
        String(repeating: charset == .ascii ? "." : "░", count: cells - filled),
        ink.secondary)
      return line
    }
    let text: RowLine
    if case .text(let spans) = value {
      text = spans.rowLine(base: ink.secondary, in: environment)
    } else {
      text = RowLine([RowRun(text: value.text(as: column.format), style: ink.secondary)])
    }
    if !column.isLeading {
      line.append(String(repeating: " ", count: max(width - text.width, 0)))
    }
    line.append(text.truncated(to: width, mark: charset.truncationMark))
    return line.padded(to: width)
  }
}

// MARK: - Bar

extension PickerPainter {
  private mutating func paintBar() {
    for placed in plan.buttons {
      var environment = environment
      environment.hoveredPart = nil
      if let part = placed.target.hoverPart(in: face), part == hovered {
        environment.hoveredPart = 0
      }
      var column = placed.columns.lowerBound
      for run in placed.button.cells(in: environment).runs {
        canvas.put(run.text, column: column, row: placed.row, style: run.style)
        column += run.width
      }
    }
    paintReason()
  }

  /// Why the selected row is disabled, at the left of the bar when the row itself had no
  /// room to say it.
  private mutating func paintReason() {
    guard let row = plan.barRow, let reason = plan.barReason else {
      return
    }
    let start = plan.list.columns.lowerBound + 1
    let end =
      plan.buttons.filter { $0.row == row }.map(\.columns.lowerBound).min()
      ?? plan.list.columns.upperBound
    guard end - start - 1 >= Self.fewestDetailColumns else {
      return
    }
    var style = roles[.secondary]
    style.attributes.insert(.italic)
    canvas.put(
      CellText.cut(reason, to: end - start - 1, mark: charset.truncationMark),
      column: start, row: row, style: style)
  }
}
