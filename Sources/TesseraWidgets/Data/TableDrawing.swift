@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a press on a drawn table lands on.
enum TableTarget: Equatable, Sendable {
  /// The button at this index of the selection bar.
  case bar(Int)
  /// The button cell of a column in a row.
  case button(row: String, column: String)
  /// `Clear` in the selection bar.
  case clear
  /// The head of a sortable column.
  case head(String)
  /// A row that takes presses.
  case row(String)
}

/// A press target and the cells it covers.
struct TableHit: Equatable, Sendable {
  var row: Int
  var columns: Range<Int>
  var target: TableTarget
}

/// The rows a table draws at a width, and what each part of them answers to.
struct TableFrame: Equatable, Sendable {
  var lines: [RowLine]
  /// The targets, a button or a head ahead of the row it sits on.
  var hits: [TableHit]
  /// The head of every column, sortable or not, as `.head` targets; empty without a header.
  var heads: [TableHit] = []
  /// Every row of the table in view, disabled or not, with the line it is drawn on.
  var rowLines: [TableRowLine] = []
}

/// A row of the table and the line it is drawn on.
struct TableRowLine: Equatable, Sendable {
  var row: Int
  var id: String
  var isDisabled: Bool
}

/// A table's rows drawn in a state: the header, the rules, a row for each item in view, and
/// the selection bar.
///
/// Given a height its rows do not fit, the table draws the rows from its offset under the
/// header, with a scroll mark in its last column beside them, and the selection bar below.
struct TableDrawing: Equatable, Sendable {
  /// The columns that show, with their widths and where each starts.
  private struct Layout {
    var indices: [Int] = []
    var widths: [Int] = []
    var starts: [Int] = []
    var total = 0
  }

  /// A cell drawn, and the cells its column keeps for it.
  private struct CellArt {
    var line: RowLine
    var natural: Int
    /// The column the cell's text starts at, after its dot and icon.
    var textStart = 0
  }

  /// The cells between two columns.
  static let gap = 2
  /// The cells a meter or a sparkline takes by itself.
  static let figureCells = 8

  /// The cells the columns give up while the rows overflow: the scroll mark's column, and
  /// the row's own last cell before it, which the row fills as it fills its gutter.
  static let markCells = 2

  let columns: [TableColumn]
  let rows: [TableRow]
  let isSelectable: Bool
  let selected: String?
  let empty: Spans?
  let sort: TableSort?
  let isMulti: Bool
  let picked: [String]
  let bar: [TableButton]
  /// The look of the buttons that name none. The drawing takes it from the table, so a
  /// button is as wide where a click is found as where it is drawn.
  let buttonStyle: ButtonStyle
  let hint: Spans?
  let cursor: String?
  let isFocused: Bool
  /// The index of the first row in view, as the table last scrolled it.
  let offset: Int
  /// Whether the rows scroll to bring the cursor into view: the cursor moved since the
  /// table last showed it.
  let revealsCursor: Bool
  /// Whether the wheel moved the rows last, which may leave the cursor out of view; any
  /// other change of the frame scrolls the rows to show it.
  let wheeled: Bool

  /// The cells on the left that carry the bar and the pick mark: two for a table whose
  /// rows are selected, three when rows are picked, none otherwise.
  var gutter: Int {
    isMulti ? 3 : (isSelectable || selected != nil ? 2 : 0)
  }

  private var hasHead: Bool {
    columns.contains { $0.head != nil }
  }

  /// The ids of the picked rows that show, in row order.
  var pickedRows: [String] {
    isMulti ? rows.map(\.id).filter(picked.contains) : []
  }

  /// The index of the cursor row.
  var cursorIndex: Int? {
    cursor.flatMap { id in rows.firstIndex { $0.id == id } }
  }

  /// The lines above the first row: the header and its rule, when some column has a head.
  var headLines: Int {
    hasHead ? 2 : 0
  }

  /// How a key draws in a button: a character as written, a name by the key table, a chord
  /// of those joined.
  private static func keyLabel(
    _ key: String, in charset: Charset, wording: Wording
  ) -> String {
    if key.count == 1 {
      return key
    }
    return key.split(separator: "+", omittingEmptySubsequences: false)
      .map { KeyGlyph.label(String($0), in: charset, wording: wording) }
      .joined(separator: charset == .ascii ? "-" : "")
  }

  /// The rows in view at `width` cells and `height` lines; every row when `height` is
  /// `nil` or the rows fit.
  func window(width: Int, height: Int?, in environment: EnvironmentValues) -> RowWindow {
    window(height: height, barLines: barFrame(width: width, in: environment)?.lines.count)
  }

  private func window(height: Int?, barLines: Int?) -> RowWindow {
    RowWindow(
      count: rows.count,
      room: height.map { max($0 - headLines - (barLines.map { $0 + 1 } ?? 0), 0) },
      scroll: ListScroll(offset: offset), cursor: cursorIndex,
      revealsCursor: revealsCursor || !wheeled)
  }

  /// The index of the row drawn at `position` of a table of `size`; `nil` over the header,
  /// the selection bar and the scroll mark's column.
  func row(
    at position: TerminalPosition, in size: TerminalSize, environment: EnvironmentValues
  ) -> Int? {
    let window = window(width: size.columns, height: size.rows, in: environment)
    let width = marks(window, width: size.columns) ? size.columns - 1 : size.columns
    let line = position.row - headLines
    guard (0..<window.count).contains(line), (0..<width).contains(position.column) else {
      return nil
    }
    return window.first + line
  }

  /// The lines the table takes at `width` cells: with every row in view, and at the fewest,
  /// with one. Both count its header, the selection bar and the empty line, whichever it
  /// has.
  func heights(width: Int, in environment: EnvironmentValues) -> (
    natural: Int, minimum: Int
  ) {
    let bar = barFrame(width: width, in: environment).map { $0.lines.count + 1 } ?? 0
    let around = headLines + bar
    guard !rows.isEmpty else {
      let height = around + (empty == nil ? 0 : 1)
      return (height, height)
    }
    return (around + rows.count, around + 1)
  }

  /// The rows of the table in view, its view: the rows drawn at `size` that fall in
  /// `visible`, the part of its frame on screen.
  func viewRows(in visible: Rect, size: TerminalSize, in environment: EnvironmentValues)
    -> Int
  {
    let window = window(width: size.columns, height: size.rows, in: environment)
    let first = max(visible.origin.row, headLines)
    let last = min(visible.origin.row + visible.size.rows, headLines + window.count)
    return max(last - first, 0)
  }

  func naturalWidth(in environment: EnvironmentValues) -> Int {
    let layout = layout(width: nil, in: environment)
    return gutter + layout.total
  }

  /// The ids of the columns drawn at `size` that overlap `visible`, the columns on screen,
  /// at least in part: the same fit the drawing keeps.
  func shownColumns(
    size: TerminalSize, visible: Range<Int>, in environment: EnvironmentValues
  ) -> Set<String> {
    let window = window(width: size.columns, height: size.rows, in: environment)
    let layout = layout(
      width: columnsWidth(size.columns, marked: marks(window, width: size.columns)),
      in: environment)
    var shown: Set<String> = []
    for (position, index) in layout.indices.enumerated() {
      let span =
        layout.starts[position]..<(layout.starts[position] + layout.widths[position])
      if span.overlaps(visible) {
        shown.insert(columns[index].id)
      }
    }
    return shown
  }

  // MARK: Layout

  private func layout(width: Int?, in environment: EnvironmentValues) -> Layout {
    let natural = columns.map { naturalWidth(of: $0, in: environment) }
    let fit = ColumnFit.resolve(
      columns.indices.map { index in
        ColumnFitColumn(
          width: natural[index], priority: columns[index].priority ?? 0,
          grow: columns[index].grow ?? 0)
      },
      gap: Self.gap, available: width.map { max($0 - gutter, 0) })
    var layout = Layout(total: fit.total)
    var start = gutter
    for (index, kept) in fit.widths.enumerated() {
      guard let kept else {
        continue
      }
      layout.indices.append(index)
      layout.widths.append(kept)
      layout.starts.append(start)
      start += kept + Self.gap
    }
    return layout
  }

  private func naturalWidth(of column: TableColumn, in environment: EnvironmentValues)
    -> Int
  {
    var width = head(of: column, in: environment).width
    for row in rows {
      if let cell = row.cells[column.id] {
        width = max(width, art(of: cell, in: column, width: nil, environment).natural)
      }
    }
    return width
  }

  // MARK: Drawing

  /// Whether the scroll mark shows beside the rows in `window` at `width` cells: the rows
  /// overflow, and the width leaves a cell beside them.
  private func marks(_ window: RowWindow, width: Int) -> Bool {
    window.overflows && width >= Self.markCells
  }

  /// The width the columns are laid out at in `width` cells, less what the scroll mark
  /// takes when `marked`.
  private func columnsWidth(_ width: Int, marked: Bool) -> Int {
    marked ? width - Self.markCells : width
  }

  /// The rows at `width` cells and `height` lines with the targets they answer to: every
  /// row when `height` is `nil` or they fit, else the rows in view and the scroll mark in
  /// the last column beside them, when the width leaves a cell for it.
  func frame(width: Int, height: Int? = nil, in environment: EnvironmentValues)
    -> TableFrame
  {
    let roles = environment.styleRoles
    let charset = environment.charset
    let bar = barFrame(width: width, in: environment)
    let window = window(height: height, barLines: bar?.lines.count)
    let marked = marks(window, width: width)
    let rowsWidth = marked ? width - 1 : width
    let layout = layout(width: columnsWidth(width, marked: marked), in: environment)
    let border = roles[.border]
    let rule = RowLine([
      RowRun(
        text: String(
          repeating: GlyphMark.hairline.glyph(in: charset).text, count: width),
        style: border)
    ])
    var frame = TableFrame(lines: [], hits: [])

    if hasHead {
      var cells: [RowLine] = []
      for (position, index) in layout.indices.enumerated() {
        let column = columns[index]
        let start = layout.starts[position]
        let room = layout.widths[position]
        cells.append(
          aligned(head(of: column, in: environment), in: room, column, charset).line)
        frame.heads.append(
          TableHit(
            row: frame.lines.count, columns: start..<start + room,
            target: .head(column.id)))
        if column.sortable {
          frame.hits.append(
            TableHit(
              row: frame.lines.count, columns: start..<start + room,
              target: .head(column.id)))
        }
      }
      frame.lines.append(
        RowLine([RowRun(text: String(repeating: " ", count: gutter), style: Style())])
          + joined(cells))
      frame.lines.append(rule)
    }

    appendRows(
      window.first..<(window.first + window.count), to: &frame, layout: layout,
      width: rowsWidth, in: environment)
    if marked {
      let indicator = ScrollIndicator(
        axis: .vertical, contentExtent: rows.count, viewportExtent: window.count,
        effectiveOffset: window.first)
      let thumb = indicator.thumb(track: window.count)
      for row in 0..<window.count {
        let index = headLines + row
        // The rows are drawn on no fill but their own, and the bar with them.
        let mark = indicator.cell(row, of: thumb, on: .default, in: environment)
        var line = frame.lines[index]
        line = line.width > rowsWidth ? line.cropped(to: rowsWidth) : line
        frame.lines[index] =
          line.padded(to: rowsWidth)
          + RowLine([
            RowRun(text: mark.text, style: mark.style)
          ])
      }
    }

    if rows.isEmpty, let empty {
      let line = empty.rowLine(base: roles[.secondary], in: environment)
        .truncated(to: width, mark: charset.truncationMark)
      let lead = max((width - line.width) / 2, 0)
      var centred = RowLine()
      centred.append(String(repeating: " ", count: lead))
      centred.append(line)
      frame.lines.append(centred)
    }

    if let bar {
      frame.lines.append(rule)
      let start = frame.lines.count
      frame.lines += bar.lines
      frame.hits += bar.hits.map { hit in
        var hit = hit
        hit.row += start
        return hit
      }
    }
    frame.lines = frame.lines.map { $0.width > width ? $0.cropped(to: width) : $0 }
    return frame
  }

  /// The selection bar at `width` cells, its targets on its own lines; none while no row is
  /// picked.
  private func barFrame(width: Int, in environment: EnvironmentValues) -> TableFrame? {
    guard !pickedRows.isEmpty else {
      return nil
    }
    var frame = TableFrame(lines: [], hits: [])
    appendBar(to: &frame, width: width, in: environment)
    return frame
  }

  private func appendRows(
    _ shown: Range<Int>, to frame: inout TableFrame, layout: Layout, width: Int,
    in environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let charset = environment.charset
    let fill = roles.currentRowFill(isFocused: isFocused)
    let accent = roles[.accent]
    let picks = Set(pickedRows)
    for rowIndex in shown {
      let row = rows[rowIndex]
      let isDisabled = row.disabled != nil
      let isCursor = row.id == cursor
      let isPicked = picks.contains(row.id)
      let isHovered =
        rowIndex == environment.hoveredPart && !isDisabled && !isCursor && !isPicked
      // Whether the row's first text, which the pointer underlines, is still to come.
      var awaitsLabel = isHovered
      var cells: [RowLine] = []
      for (position, index) in layout.indices.enumerated() {
        let column = columns[index]
        let room = layout.widths[position]
        guard let cell = row.cells[column.id] else {
          cells.append(RowLine().padded(to: room))
          continue
        }
        // A button in a disabled row draws as a disabled button, in brackets with no fill;
        // any other cell is dimmed.
        var art: CellArt
        var isChip = false
        if isDisabled, case .button(var button) = cell.content {
          button.disabled = true
          let line = chip(button, in: environment)
          art = CellArt(line: line, natural: line.width)
          isChip = true
        } else {
          art = self.art(of: cell, in: column, width: room, environment)
        }
        if awaitsLabel, cell.isText {
          art.line = art.line.restyled(
            roles.hovered(Style(), isLabel: true), from: art.textStart)
          awaitsLabel = false
        }
        let placed = aligned(art.line, in: room, column, charset)
        var line = placed.line
        if isDisabled {
          if !isChip {
            line = line.recolored(roles[.disabled])
          }
        } else if case .button = cell.content {
          // A disabled button keeps its cells, so a press on it reaches no row.
          let start = layout.starts[position] + placed.lead
          frame.hits.append(
            TableHit(
              row: frame.lines.count,
              columns: start..<start + min(art.line.width, room),
              target: .button(row: row.id, column: column.id)))
        }
        cells.append(line)
      }
      var line = RowLine()
      if gutter > 0 {
        line.append(
          isCursor ? GlyphMark.selectionBar.glyph(in: charset).text : " ",
          isCursor ? roles.currentRowBar(isFocused: isFocused) : Style())
        if isMulti {
          line.append(
            isPicked ? GlyphMark.selectionMember.glyph(in: charset).text : " ",
            isPicked ? accent : Style())
        }
        line.append(" ")
      }
      line.append(joined(cells))
      if isCursor || isPicked {
        line = line.filled(fill, from: 1, to: width)
      } else if isHovered {
        line = line.hovered(to: width, roles: roles)
      }
      if !isDisabled {
        frame.hits.append(
          TableHit(row: frame.lines.count, columns: 0..<width, target: .row(row.id)))
      }
      frame.rowLines.append(
        TableRowLine(row: frame.lines.count, id: row.id, isDisabled: isDisabled))
      frame.lines.append(line)
    }
  }

  private func appendBar(
    to frame: inout TableFrame, width: Int, in environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let charset = environment.charset
    let secondary = roles[.secondary]
    var countStyle = roles[.primary]
    countStyle.attributes.insert(.bold)

    let words = environment.wording.table

    var count = RowLine()
    count.append(words.selected(pickedRows.count), countStyle)
    var first = count.blanksUnstyled()
    first.append(" ")
    first.append(GlyphMark.separator.glyph(in: charset).text, secondary)
    first.append(" ")
    if let hint {
      first.append(
        hint.rowLine(base: secondary, in: environment).blanksUnstyled())
    }
    first = first.truncated(to: width, mark: charset.truncationMark)

    var clear = RowLine()
    clear.append(words.clear, roles[.primary])
    clear.append(charset == .ascii ? "  " : " ")
    clear.append(
      Spans([TextSpan("esc", tokens: [.key])])
        .rowLine(base: roles[.primary], in: environment))

    let buttons = bar.map { chip($0, in: environment) }
    let buttonsWidth =
      buttons.reduce(0) { $0 + $1.width } + Self.gap * max(buttons.count - 1, 0)

    /// A row of `pieces` at their columns.
    func row(_ pieces: [(column: Int, line: RowLine, target: TableTarget?)]) {
      var line = RowLine()
      var used = 0
      for piece in pieces {
        line.append(String(repeating: " ", count: max(piece.column - used, 0)))
        line.append(piece.line)
        used = max(piece.column, used) + piece.line.width
        if let target = piece.target {
          frame.hits.append(
            TableHit(
              row: frame.lines.count,
              columns: piece.column..<piece.column + piece.line.width, target: target))
        }
      }
      frame.lines.append(line)
    }
    func buttonPieces(from start: Int) -> [(
      column: Int, line: RowLine, target: TableTarget?
    )] {
      var column = start
      var pieces: [(column: Int, line: RowLine, target: TableTarget?)] = []
      for (index, line) in buttons.enumerated() {
        pieces.append((column, line, bar[index].disabled ? nil : .bar(index)))
        column += line.width + Self.gap
      }
      return pieces
    }
    let clearPiece: (column: Int, line: RowLine, target: TableTarget?) = (
      width - clear.width, clear, .clear
    )

    let fitsOneRow =
      first.width + Self.gap + buttonsWidth + (buttons.isEmpty ? 0 : Self.gap)
      + clear.width <= width
    if fitsOneRow {
      row([(0, first, nil)] + buttonPieces(from: first.width + Self.gap) + [clearPiece])
      return
    }
    row([(0, first, nil)])
    if buttons.isEmpty {
      row([clearPiece])
    } else if buttonsWidth + Self.gap + clear.width <= width {
      row(buttonPieces(from: 0) + [clearPiece])
    } else {
      row(buttonPieces(from: 0))
      row([clearPiece])
    }
  }

  // MARK: Parts

  private func joined(_ cells: [RowLine]) -> RowLine {
    var line = RowLine()
    for (index, cell) in cells.enumerated() {
      if index > 0 {
        line.append(String(repeating: " ", count: Self.gap))
      }
      line.append(cell)
    }
    return line
  }

  /// `line` in `width` cells, cut where its column cuts it or set at its alignment.
  private func aligned(
    _ line: RowLine, in width: Int, _ column: TableColumn, _ charset: Charset
  ) -> (line: RowLine, lead: Int) {
    guard line.width <= width else {
      let cut: RowCut =
        switch column.truncation ?? .tail {
        case .tail, .clip: .end
        case .middle: .middle
        case .head: .start
        }
      let mark = column.truncation == .clip ? "" : charset.truncationMark
      return (line.truncated(to: width, mark: mark, cut: cut), 0)
    }
    let spare = width - line.width
    let lead =
      switch column.alignment {
      case .trailing: spare
      case .center: spare / 2
      default: 0
      }
    var placed = RowLine()
    placed.append(String(repeating: " ", count: lead))
    placed.append(line)
    placed.append(String(repeating: " ", count: spare - lead))
    return (placed, lead)
  }

  /// A column's head: its label, and where the sort arrow goes or would go.
  private func head(of column: TableColumn, in environment: EnvironmentValues) -> RowLine
  {
    let roles = environment.styleRoles
    let charset = environment.charset
    var label =
      column.head?.rowLine(base: roles[.secondary], in: environment) ?? RowLine()
    let sorted = sort.flatMap { $0.column == column.id ? $0 : nil }
    let accent = roles[.accent]
    if sorted != nil {
      var bold = accent
      bold.attributes.insert(.bold)
      label = label.recolored(bold)
    }
    guard column.sortable || sorted != nil else {
      return label
    }
    var arrow = RowLine()
    if let sorted {
      let mark: GlyphMark =
        sorted.direction == .ascending ? .sortAscending : .sortDescending
      arrow.append(mark.glyph(in: charset).text, accent)
    } else {
      arrow.append(" ")
    }
    var line = RowLine()
    if column.alignment == .trailing {
      line.append(arrow)
      line.append(" ")
      line.append(label)
    } else {
      line.append(label)
      line.append(" ")
      line.append(arrow)
    }
    return line
  }

  // MARK: Cells

  /// `cell` drawn for a column `width` cells wide, or at its natural width without one.
  private func art(
    of cell: TableCell, in column: TableColumn, width: Int?,
    _ environment: EnvironmentValues
  ) -> CellArt {
    let roles = environment.styleRoles
    let charset = environment.charset
    switch cell.content {
    case .plain(let spans):
      let line = spans.rowLine(base: roles[.primary], in: environment)
      return CellArt(line: line, natural: line.width)
    case .text(let spans, let dot, let icon, let tone, _):
      var line = RowLine()
      if let dot {
        line.append(GlyphMark.selectionMember.glyph(in: charset).text, roles[dot.role])
        line.append(" ")
      }
      if let icon {
        let glyph = icon.glyph(in: charset)
        line.append(glyph.text, roles[tone?.role ?? .accent])
        line.append(String(glyph.beforeLabel.dropFirst(glyph.text.count)))
      }
      let textStart = line.width
      line.append(spans.rowLine(base: roles[tone?.role ?? .primary], in: environment))
      return CellArt(line: line, natural: line.width, textStart: textStart)
    case .badge(let text, let tone, _):
      let line = RowLine.capped(
        text, fill: .solid(tone?.role ?? .primary), role: tone?.role ?? .primary,
        in: environment)
      return CellArt(line: line, natural: line.width)
    case .button(let button):
      let line = chip(button, in: environment)
      return CellArt(line: line, natural: line.width)
    case .spark(let values, let tone, let low, let high, _):
      let line = spark(values, tone: tone, min: low, max: high, in: environment)
      return CellArt(line: line, natural: max(line.width, Self.figureCells))
    case .meter(let value, let parts, let tone, let thresholds, _):
      return meter(
        value, parts: parts, tone: tone, thresholds: thresholds,
        width: width, grows: (column.grow ?? 0) > 0, in: environment)
    }
  }

  /// A small button: its label, icon and keys between caps in its variant's fill, or bare
  /// when quiet, and as a ``Button`` draws a disabled one when disabled.
  private func chip(_ button: TableButton, in environment: EnvironmentValues) -> RowLine {
    let roles = environment.styleRoles
    let charset = environment.charset
    var label = button.icon?.glyph(in: charset).beforeLabel ?? ""
    label += button.text ?? ""
    var keys = button.keys.map {
      Self.keyLabel($0, in: charset, wording: environment.wording)
    }.joined(separator: " ")
    if !keys.isEmpty {
      keys = "  " + keys
    }
    let variant = button.variant(in: buttonStyle)
    if button.disabled || environment.kindLooks.tableButton == .palette {
      return paletteChip(button, label: label, keys: keys, in: environment)
    }
    if variant == .quiet {
      var line = RowLine()
      line.append(label, roles[.primary])
      line.append(keys, roles[.secondary])
      return line
    }
    let fill: RoleFill
    let role: StyleRole
    switch variant {
    case .primary: (fill, role) = (.solid(.accent), .accent)
    case .danger: (fill, role) = (.faint(.destructive), .destructive)
    case .default, .quiet, nil: (fill, role) = (.faint(.accent), .accent)
    }
    // Behind a modal layer a button ends in brackets, as every ``Button`` does.
    return .capped(
      label + keys, fill: fill, role: role, isChosen: true, in: environment)
  }

  /// A small button drawn as a ``Button`` draws itself: its palette, its caps in the
  /// squared shape, none when quiet.
  private func paletteChip(
    _ button: TableButton, label: String, keys: String, in environment: EnvironmentValues
  ) -> RowLine {
    let look: ButtonLook
    switch button.variant(in: buttonStyle) {
    case .quiet where button.disabled: look = .disabledQuiet
    case _ where button.disabled: look = .disabled
    case .danger: look = .danger
    case .primary: look = .primary
    case .quiet: look = .quiet
    case .default, nil: look = .standard
    }
    let palette = ButtonPalette.make(look, group: nil, roles: environment.styleRoles)
    var runs = [ButtonRun(text: label, style: palette.label)]
    if !keys.isEmpty {
      runs.append(ButtonRun(text: keys, style: palette.key))
    }
    if look.drawsCaps {
      let ends = palette.ends(in: environment.charset)
      runs =
        [ButtonRun(text: ends.caps.leading, style: ends.leading)] + runs
        + [ButtonRun(text: ends.caps.trailing, style: ends.trailing)]
    }
    return RowLine(runs.map { RowRun(text: $0.text, style: $0.style) })
  }

  /// One bar for each value, as high as the value stands between `min` and `max`.
  private func spark(
    _ values: [Double], tone: Tone?, min low: Double?, max high: Double?,
    in environment: EnvironmentValues
  ) -> RowLine {
    let ramp = Ramp.eighths
    let charset = environment.charset
    let floor = low ?? values.min() ?? 0
    let ceiling = high ?? values.max() ?? 0
    var text = ""
    for value in values {
      let fraction = ceiling > floor ? (value - floor) / (ceiling - floor) : 0
      text += ramp.step(fraction, in: charset).text
    }
    return RowLine([
      RowRun(text: text, style: environment.styleRoles[tone?.role ?? .accent])
    ])
  }

  /// A thin meter: a bar, and the mark of the level past a threshold.
  private func meter(
    _ value: Double?, parts: [MeterPart], tone: Tone?, thresholds: Thresholds?,
    width: Int?, grows: Bool, in environment: EnvironmentValues
  ) -> CellArt {
    let roles = environment.styleRoles
    let charset = environment.charset
    func isTrack(_ part: MeterPart) -> Bool {
      part.token?.name == "track"
    }
    let total =
      parts.isEmpty ? nil : parts.reduce(0) { $0 + (isTrack($1) ? 0 : $1.value) }
    var level: Tone?
    if tone == nil, let thresholds, let current = value ?? total {
      if let bad = thresholds.bad, current >= bad {
        level = .error
      } else if let warn = thresholds.warn, current >= warn {
        level = .warning
      }
    }
    var mark = ""
    if let level {
      let glyph = level.mark(in: charset)
      if !glyph.isNone {
        mark = " " + (glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text)
      }
    }
    let markWidth = cellWidth(of: mark)
    let natural = Self.figureCells + markWidth
    guard let width else {
      return CellArt(line: RowLine(), natural: natural)
    }
    let room = max(
      grows ? width - markWidth : min(Self.figureCells, width - markWidth), 0)

    let fill = tone?.role ?? level?.role ?? .accent
    let content: BarContent
    if value == nil && parts.isEmpty {
      content = .unknown
    } else if parts.isEmpty {
      content = .parts([BarPart(fraction: value ?? 0, role: fill)])
    } else {
      content = .parts(
        parts.map { part in
          var drawn = BarPart(fraction: part.value, role: fill, hatched: part.hatch)
          if isTrack(part) {
            drawn.gap = true
          } else if let role = part.token?.role {
            drawn.role = role
          }
          return drawn
        })
    }
    let cells = Bar(minimum: Self.figureCells, slim: true, content: content)
      .cells(columns: room, in: charset)
    var line = RowLine()
    for cell in cells.first ?? [] {
      line.append(cell.text, cell.role.map { roles[$0] } ?? Style())
    }
    if let level, !mark.isEmpty {
      line.append(" ", Style())
      line.append(String(mark.dropFirst()), roles[level.role])
    }
    return CellArt(line: line, natural: natural)
  }
}

extension TableDrawing {
  /// The drawing of `table` in `state`, focused or not.
  init(_ table: Table, state: TableState, isFocused: Bool) {
    let state = state.reconciled(with: table)
    self.init(
      columns: table.columns, rows: table.rows, isSelectable: table.isSelectable,
      selected: table.selected, empty: table.empty, sort: state.sort,
      isMulti: table.isMulti, picked: table.picked, bar: table.bar,
      buttonStyle: table.buttonStyle, hint: table.hint, cursor: state.cursor,
      isFocused: isFocused, offset: state.scroll.offset,
      revealsCursor: state.cursor != state.shown, wheeled: state.wheeled)
  }
}

extension EnvironmentValues {
  /// What a table is measured in away from the graph, for a surface that draws `charset`.
  /// Everything else is the default, so what a table reads from around it to measure by,
  /// such as the style of its buttons, its ``TableDrawing`` holds.
  init(charset: Charset) {
    self.init()
    self.charset = charset
  }
}

extension TableCell {
  /// Whether the cell is text, rather than a badge, a button or a figure.
  fileprivate var isText: Bool {
    switch content {
    case .plain, .text: true
    case .badge, .button, .meter, .spark: false
    }
  }
}

/// A table drawn in the cells it is given: the width it is offered, and the height it is
/// offered down to its header, a row and its selection bar, scrolling the rows that do not
/// fit.
struct TableLeaf: Equatable, LeafView {
  typealias Body = Never

  let drawing: TableDrawing

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let width = proposal.width ?? drawing.naturalWidth(in: environment)
    let heights = drawing.heights(width: width, in: environment)
    guard let height = proposal.height else {
      return TerminalSize(columns: width, rows: heights.natural)
    }
    return TerminalSize(
      columns: width, rows: max(min(heights.natural, height), heights.minimum))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let lines = drawing.frame(width: size.columns, height: size.rows, in: environment)
      .lines
    for (row, line) in lines.enumerated() where row < size.rows {
      var column = 0
      for run in line.runs {
        region.write(
          run.text, at: TerminalPosition(column: column, row: row), style: run.style)
        column += cellWidth(of: run.text)
      }
    }
  }
}

extension RowLine {
  /// A row with `left` followed by `right`.
  static func + (left: Self, right: Self) -> Self {
    var line = left
    line.append(right)
    return line
  }

  /// This row with every cell that is not a blank drawn in `style`.
  func recolored(_ style: Style) -> Self {
    Self(
      cells: cells.map { cell in
        RowCell(character: cell.character, style: cell.character == " " ? Style() : style)
      })
  }
}

extension RowLine {
  /// This line with the blanks between its words in the default style, where a run has no
  /// background: a blank draws nothing the style could change, and the pages draw it so.
  fileprivate func blanksUnstyled() -> Self {
    var line = Self()
    for run in runs {
      guard run.style.background == .default else {
        line.append(run.text, run.style)
        continue
      }
      for character in run.text {
        line.append(String(character), character == " " ? Style() : run.style)
      }
    }
    return line
  }
}
