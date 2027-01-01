@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The cells of a ``SearchPanelControl``'s sheet: its ring and all in it but the preview.
struct SearchPanelCells: Equatable, LeafView {
  typealias Body = Never

  /// The face, its focus as the picker has it: what has room is found as it is drawn.
  let face: SearchPanelFace
  /// Reads the scroll view of the preview as the frame is drawn.
  let ride: (() -> _ScrollEdgeRide?)?

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.face == rhs.face
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let most: Int? =
      switch face.size {
      case .md: SearchPanelFrame.narrowColumns
      case .lg: SearchPanelFrame.wideColumns
      case .screen: nil
      }
    let columns =
      proposal.width.map { min($0, most ?? $0) } ?? most ?? SearchPanelFrame.wideColumns
    let rows = SearchPanelFrame.rows(of: face, columns: columns)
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
    let ride = ride?()
    let face = face.shown(in: size, previewScrolls: ride?.rows.isEmpty == false)
    let plan = SearchPanelPlan(face, size: size, environment: environment)
    var painter = SearchPanelPainter(plan)
    painter.paint()
    painter.paintPreviewThumb(ride)
    painter.canvas.render(in: &region, base: environment.defaultStyle)
    guard let query = face.query, let row = plan.frame.queryRow else {
      return
    }
    let room = plan.queryColumns
    query.render(
      in: &region, column: room.lowerBound, row: row, room: room.count,
      fill: environment.defaultStyle, roles: environment.styleRoles,
      showsCaret: face.focus == .list && face.confirm == nil)
  }
}

/// Puts a ``SearchPanelPlan`` on a canvas.
struct SearchPanelPainter {
  /// The most chips a row shows before it counts the rest.
  private static let mostChips = 3
  /// The cells a detail is worth drawing in.
  private static let fewestDetailColumns = 6

  let plan: SearchPanelPlan
  let roles: StyleRoles
  let charset: Charset
  var canvas: CellCanvas

  var face: SearchPanelFace { plan.face }
  var environment: EnvironmentValues { plan.environment }

  /// The part under the pointer.
  var hovered: Int? { plan.environment.hoveredPart }

  init(_ plan: SearchPanelPlan) {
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
    case .failed:
      paintMessage(isError: true)
    case .ready:
      if face.listing.rows.isEmpty {
        paintMessage(isError: false)
      } else {
        paintHeadLine()
        paintRows()
      }
    }
    paintScopes()
    paintTabs()
    paintStrip()
    paintBar()
  }

  mutating func put(_ line: RowLine, column: Int, row: Int) {
    var column = column
    for run in line.runs {
      canvas.put(run.text, column: column, row: row, style: run.style)
      column += cellWidth(of: run.text)
    }
  }
}

// MARK: - Preview

extension SearchPanelPainter {
  /// The thumb of a preview that scrolls, on the ring beside it: heavy and in the accent
  /// while the preview has focus, light and quiet when not.
  mutating func paintPreviewThumb(_ ride: _ScrollEdgeRide?) {
    guard face.previewScrolls, let ride, let port = ride.rider.scrollPort else {
      return
    }
    let isFocused = face.focus == .preview && face.confirm == nil
    RowRing.drawThumb(
      in: &canvas, column: plan.size.columns - 1, row: ride.rows.lowerBound,
      count: port.contentSize.rows, visible: ride.rows.count, offset: port.offset.row,
      style: roles[isFocused ? .accent : .secondary], charset: charset,
      glyph: isFocused ? nil : charset == .ascii ? ":" : "┃")
  }
}

// MARK: - Ring

extension SearchPanelPainter {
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
    // A rule that ends at a divider is drawn over it.
    let isWhole = { (rule: SearchPanelFrame.Rule) in rule.columns == 0...max(last, 1) }
    for rule in plan.frame.rules where isWhole(rule) {
      paintRule(rule)
    }
    paintDividers()
    for rule in plan.frame.rules where !isWhole(rule) {
      paintRule(rule)
    }
    let title = title().line
    if title.width > 0 {
      canvas.blank(2..<title.width + 4, row: 0, style: Style())
      put(title, column: 3, row: 0)
    }
    if let escape = plan.escape {
      canvas.blank(escape.lowerBound - 1..<escape.upperBound + 1, row: 0, style: Style())
      canvas.put(
        face.wording.keys.escape, column: escape.lowerBound, row: 0,
        style: HeadClose.style(
          roles, isHovered: hovered == SearchPanelTarget.escape.hoverPart(in: face)))
    }
  }

  private mutating func paintRule(_ rule: SearchPanelFrame.Rule) {
    let isPlain = charset == .ascii
    let (first, last) = (rule.columns.lowerBound, rule.columns.upperBound)
    canvas.put(isPlain ? "+" : "├", column: first, row: rule.row, style: roles[.border])
    canvas.put(
      String(repeating: isPlain ? "-" : "─", count: max(last - first - 1, 0)),
      column: first + 1, row: rule.row, style: roles[.border])
    canvas.put(isPlain ? "+" : "┤", column: last, row: rule.row, style: roles[.border])
  }

  private mutating func paintDividers() {
    let isPlain = charset == .ascii
    let rows = plan.frame.dividerRows
    for column in plan.frame.dividers {
      canvas.put(
        isPlain ? "+" : "┬", column: column, row: rows.lowerBound, style: roles[.border])
      for row in rows.dropFirst().dropLast() {
        canvas.put(
          isPlain ? "|" : "│", column: column, row: row, style: roles[.border])
      }
      canvas.put(
        isPlain ? "+" : "┴", column: column, row: rows.upperBound, style: roles[.border])
    }
  }

  /// The icon, the title, the control that opens a menu and the subtitle, as they
  /// stand in the top edge from its fourth column, and the columns of the control.
  func title() -> (line: RowLine, control: Range<Int>?) {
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
    let end = plan.escape.map { $0.lowerBound - 2 } ?? plan.size.columns - 2
    let room = end - 4
    guard room > 1 else {
      return (RowLine(), nil)
    }
    let mark = charset.truncationMark
    var columns: Range<Int>?
    if plan.frame.hasControl {
      let control = headControl(room: room)
      let gap = line.width > 0 ? 2 : 0
      line = line.truncated(to: max(room - control.width - gap, 0), mark: mark)
      if line.width > 0 {
        line.append("  ")
      }
      columns = 3 + line.width..<3 + line.width + control.width
      line.append(control)
    }
    if let subtitle = face.subtitle, plan.size.columns >= SearchPanelFrame.narrowColumns {
      if line.width > 0 {
        line.append("  ")
      }
      line.append(subtitle.rowLine(base: roles[.secondary], in: environment))
    }
    return (line.truncated(to: room, mark: mark), columns)
  }

  /// The control that opens a menu, with its mark, and the count of the chips that are on
  /// while they are in the menu.
  private func headControl(room: Int) -> RowLine {
    let count = face.chipsOn(plan.frame)
    let tail =
      (count > 0 ? " +\(count)" : "") + " " + GlyphMark.dropdown.glyph(in: charset).text
    let text =
      CellText.cut(
        face.controlText(plan.frame, in: charset),
        to: max(room - cellWidth(of: tail) - 2, 0),
        mark: charset.truncationMark) + tail
    let isHovered = hovered == SearchPanelTarget.control.hoverPart(in: face)
    let label = RowLine([
      RowRun(text: text, style: roles[.surface].underlined(if: isHovered))
    ])
    guard face.focus == plan.frame.controlPart, face.confirm == nil else {
      var line = RowLine()
      line.append(" ", roles[.surface])
      line.append(label)
      line.append(" ", roles[.surface])
      return line
    }
    return Self.focused(label, fill: roles[.surface], in: environment)
  }
}

extension Style {
  /// This style with its text underlined, as a label under the pointer is.
  fileprivate func underlined(if isUnderlined: Bool) -> Style {
    isUnderlined ? merging(Style(underlineStyle: .single)) : self
  }
}

// MARK: - List

extension SearchPanelPainter {
  private mutating func paintSkeleton() {
    let start = plan.list.columns.lowerBound + 2
    for (index, row) in plan.list.rows.enumerated().prefix(
      SearchPanelPlan.skeletonColumns.count)
    {
      let end = min(
        start + SearchPanelPlan.skeletonColumns[index], plan.list.columns.upperBound - 1)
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

  private mutating func paintGroup(_ group: SearchPanelListing.Group, row: Int, end: Int)
  {
    let start = plan.list.columns.lowerBound + 2
    let count = " \(plan.face.wording.searchPanel.count(group.count))"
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
      in: &canvas, column: plan.list.columns.upperBound, row: plan.lineRows.lowerBound,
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
      style: roles[face.isConfirmDanger ? .destructive : .accent])
    let end =
      plan.buttons.first { $0.target == .confirm(isOK: false) }?.columns.lowerBound
      ?? plan.list.columns.upperBound
    var style = roles[.primary]
    style.attributes.insert(.bold)
    canvas.put(
      CellText.cut(confirm.text, to: end - start - 3, mark: charset.truncationMark),
      column: start + 2, row: row, style: style)
    if let answer = face.answer,
      let button = plan.buttons.first(where: {
        $0.target == .confirm(isOK: answer == .yes)
      })
    {
      canvas.put(
        GlyphMark.cursor.glyph(in: charset).text, column: button.columns.lowerBound - 1,
        row: row, style: roles[.focus])
    }
  }
}

extension SearchPanelColumnRecord {
  /// Whether its facts stand at the left of the column, as text does.
  var isLeading: Bool {
    format == .text || format == nil
  }
}

// MARK: - Row

extension SearchPanelPainter {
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
    // The first line of a card in question is the question, on no fill.
    let fill =
      isSelected && item.id != face.questioned
      ? roles.currentRowFill(isFocused: isFocused) : Style()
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
    let labelStart = plan.labelStart(at: place)
    let showsReason: Bool
    if part > 0 {
      line = line.padded(to: labelStart - start)
      let note = note(of: item, room: width - 1 - line.width, ink: ink)
      line.append(note.line)
      showsReason = note.showsReason
    } else {
      if face.listing.shape.layout == .tree {
        line.append(guides(at: place, ink: ink))
      }
      if labelStart - start - line.width > 0 {
        line.append(lead(at: place, item, ink: ink))
      }
      line = line.padded(to: labelStart - start)
      let body = body(at: place, item, ink: ink)
      line.append(body.line)
      showsReason = body.showsReason
      for fact in plan.facts {
        line = line.padded(to: fact.columns.lowerBound - start)
        line.append(self.fact(fact, of: item, ink: ink))
      }
    }
    if isSelected {
      line = line.filled(fill, from: ink.isReversed ? 1 : 0, to: width)
    } else if isHovered {
      line = line.hovered(to: width, roles: roles)
    }
    return (line, showsReason)
  }

  /// The guides of the folders the row at `place` stands in; that of the folder the
  /// selected row is in stands out.
  private func guides(at place: Int, ink: Ink) -> RowLine {
    let listing = face.listing
    let parent = listing.place(of: face.selected).flatMap(listing.parent(of:))
    var folder = listing.parent(of: place)
    while let last = folder, last != parent {
      folder = listing.parent(of: last)
    }
    let marked = folder.map { listing.row(at: $0).level }
    var line = RowLine()
    for level in 0..<listing.row(at: place).level {
      line.append(
        charset == .ascii ? "| " : "│ ", level == marked ? roles[.accent] : roles[.border]
      )
    }
    return line
  }

  /// What stands before a label: the tile of a card; the mark of a folder; else the check
  /// of a row in use, who acted, the row's icon or its dot.
  private func lead(at place: Int, _ item: SearchPanelRow, ink: Ink) -> RowLine {
    let layout = face.listing.shape.layout
    var line = RowLine()
    if layout == .cards, face.listing.catalog.hasTiles {
      if let mark = item.mark {
        let tile = AvatarFace.person(text: mark.text, icon: mark.icon).content(
          in: charset)
        line.append(
          .capped(
            tile.text, fill: .faint(.secondary), role: .secondary, in: environment))
      }
      return line
    }
    if let isOpen = face.listing.isOpen(at: place) {
      let mark: GlyphMark = isOpen ? .disclosureExpanded : .disclosureCollapsed
      line.append(mark.glyph(in: charset).text, ink.secondary)
    } else if face.current.contains(item.id) {
      line.append(charset.checkMark, ink.accent)
    } else if layout == .timeline, let node = item.node, node != .tool {
      let isUser = node == .user
      line.append(
        charset == .ascii ? (isUser ? "*" : "o") : isUser ? "●" : "○",
        isUser ? ink.accent : ink.secondary)
    } else if charset != .ascii {
      if let icon = PopoverRow.shownGlyph(item.icon, charset: charset) {
        let tone = item.disabled == nil ? item.tone.map { roles[$0.role] } : nil
        line.append(icon.text, tone ?? ink.accent)
      } else if layout != .cards, let dot = item.dot {
        line.append("●", item.disabled == nil ? roles[dot.role] : ink.accent)
      }
    }
    return line
  }

  /// Whether the check of the row at `place` stands after its label, a mark of another kind
  /// leading.
  private func trailsCheck(at place: Int, _ item: SearchPanelRow) -> Bool {
    let listing = face.listing
    return face.current.contains(item.id)
      && (listing.isOpen(at: place) != nil
        || listing.shape.layout == .cards && listing.catalog.hasTiles)
  }

  /// Whether the dot of the row at `place` stands after its label, another mark leading. A
  /// card has it on its second line.
  private func trailsDot(at place: Int, _ item: SearchPanelRow) -> Bool {
    guard charset != .ascii, item.dot != nil, face.listing.shape.layout != .cards else {
      return false
    }
    return face.current.contains(item.id) || face.listing.isOpen(at: place) != nil
      || face.listing.shape.layout == .timeline && item.node != nil
      || PopoverRow.shownGlyph(item.icon, charset: charset) != nil
  }

  /// The second line of a card from the column of its label: the dot, then the reason it is
  /// disabled or its detail.
  private func note(
    of item: SearchPanelRow, room: Int, ink: Ink
  ) -> (line: RowLine, showsReason: Bool) {
    var line = RowLine()
    if charset != .ascii, let dot = item.dot {
      line.append("●", item.disabled == nil ? roles[dot.role] : ink.secondary)
      line.append(" ")
    }
    guard let detail = detail(of: item, ink: ink) else {
      return (line, true)
    }
    let left = room - line.width
    line.append(detail.truncated(to: max(left, 0), mark: charset.truncationMark))
    return (line, item.reason == nil || detail.width <= left)
  }

  /// Why `item` is disabled, else its detail.
  private func detail(of item: SearchPanelRow, ink: Ink) -> RowLine? {
    if let reason = item.reason {
      var style = ink.secondary
      style.attributes.insert(.italic)
      return RowLine([RowRun(text: reason, style: style)])
    }
    return item.detail?.rowLine(base: ink.secondary, in: environment)
  }

  /// The label with what follows it up to the facts.
  private func body(
    at place: Int, _ item: SearchPanelRow, ink: Ink
  ) -> (line: RowLine, showsReason: Bool) {
    let room = max(plan.labelEnd - plan.labelStart(at: place), 0)
    let label = label(of: item, index: face.listing.rows[place], room: room, ink: ink)
    var line = label.line
    let hasReason = item.reason != nil
    guard !label.isCut else {
      return (line, !hasReason)
    }
    if trailsCheck(at: place, item), line.width + 2 <= room {
      line.append(" ")
      line.append(charset.checkMark, ink.accent)
    }
    if trailsDot(at: place, item), let dot = item.dot, line.width + 2 <= room {
      line.append(" ")
      line.append("●", roles[dot.role])
    }
    line.append(chips(of: item, room: room - line.width, ink: ink))
    guard face.listing.shape.layout != .cards, let detail = detail(of: item, ink: ink)
    else {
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
    of item: SearchPanelRow, index: Int, room: Int, ink: Ink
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
  private func matches(of item: SearchPanelRow, index: Int, text: String) -> [Range<Int>]
  {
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
  private func chips(of item: SearchPanelRow, room: Int, ink: Ink) -> RowLine {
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

  private func chip(at place: Int, of item: SearchPanelRow, ink: Ink) -> RowLine {
    guard place >= item.badges.count else {
      let badge = item.badges[place]
      return chip(
        badge.text, fill: badge.tone.badgeFill, role: badge.tone?.role ?? .primary,
        ink: ink)
    }
    let chip = item.chips[place - item.badges.count]
    let role: StyleRole = chip.isOn ? .accent : .secondary
    let dot = charset == .ascii || chip.isOn ? nil : chip.dot
    return self.chip(
      chip.text, dot: dot, fill: .faint(role), role: role, isChosen: chip.isOn, ink: ink)
  }

  /// `text` between the squared caps. On a disabled row and on one painted by reverse video
  /// it stands in brackets, in the row's ink.
  private func chip(
    _ text: String, dot: SpanToken? = nil, fill: RoleFill, role: StyleRole,
    isChosen: Bool = false, ink: Ink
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
      (dot == nil ? "" : "● ") + text, fill: fill, role: role, isChosen: isChosen,
      in: environment)
    if let color = dot?.role {
      var cells = line.cells
      cells[1].style = cells[1].style.merging(Style(foreground: roles[color].foreground))
      line = RowLine(cells: cells)
    }
    return line
  }

  /// A fact in the cells of its column.
  private func fact(_ fact: SearchPanelPlan.Fact, of item: SearchPanelRow, ink: Ink)
    -> RowLine
  {
    let column = face.listing.catalog.columns[fact.index]
    let width = fact.columns.count
    var line = RowLine()
    guard let value = item.facts[column.id] else {
      return line
    }
    if column.format == .bar, case .number(let share) = value {
      let cells = SearchPanelFact.barColumns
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
      text = RowLine([
        RowRun(
          text: value.text(as: column.format, wording: face.wording), style: ink.secondary
        )
      ])
    }
    if !column.isLeading {
      line.append(String(repeating: " ", count: max(width - text.width, 0)))
    }
    line.append(text.truncated(to: width, mark: charset.truncationMark))
    return line.padded(to: width)
  }
}

// MARK: - Bar

extension SearchPanelPainter {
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
    guard let row = plan.frame.barRow, let reason = plan.barReason else {
      return
    }
    let start = plan.inner.lowerBound + 1
    let end =
      plan.buttons.filter { $0.row == row }.map(\.columns.lowerBound).min()
      ?? plan.inner.upperBound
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
