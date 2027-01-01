import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

// MARK: - What a list tells its rows

/// What a list tells the row it holds, as the row draws it: whether it is the selected one,
/// whether it is enabled, and the query whose first match in its label it marks.
package struct ListRowContext: Equatable, Sendable {
  /// Whether the row can be selected, as a row that begins with a disabled item cannot.
  package var isEnabled: Bool

  /// Whether the row is the list's selected row.
  package var isSelected: Bool

  /// The query the list marks in each label.
  package var filter: String?

  package init(isEnabled: Bool, isSelected: Bool, filter: String?) {
    self.isEnabled = isEnabled
    self.isSelected = isSelected
    self.filter = filter
  }
}

private enum ListRowKey: EnvironmentKey {
  static let defaultValue: ListRowContext? = nil
}

extension EnvironmentValues {
  /// What the list holding this view tells it, or `nil` for a view outside a list.
  package var listRow: ListRowContext? {
    get { self[ListRowKey.self] }
    set { self[ListRowKey.self] = newValue }
  }
}

// MARK: - One row

/// The values a row draws from its item.
package struct ItemRow: Equatable, Sendable {
  package var label: Spans
  package var detail: Spans?
  package var value: Spans?
  package var icon: IconName?
  package var hint: [String]
  package var isDisabled: Bool

  package init(
    label: Spans, detail: Spans? = nil, value: Spans? = nil, icon: IconName? = nil,
    hint: [String] = [], isDisabled: Bool = false
  ) {
    self.label = label
    self.detail = detail
    self.value = value
    self.icon = icon
    self.hint = hint
    self.isDisabled = isDisabled
  }
}

/// One cell of styled text: a grapheme, its width, and its style; `isIcon` when it belongs
/// to an icon span or the gap after one.
private struct StyledCell {
  var text: String
  var width: Int
  var style: Style
  var isIcon = false
}

/// A line of styled graphemes, as the row's label, detail and value are.
private struct StyledLine {
  var cells: [StyledCell] = []

  var width: Int {
    cells.reduce(0) { $0 + $1.width }
  }

  init() {}

  /// The graphemes of `spans` as they draw in `charset`, each in its span's style over
  /// `base`; with `flatten`, in `base` alone.
  init(
    _ spans: Spans, roles: StyleRoles, charset: Charset, wording: Wording, base: Style,
    flatten: Bool
  ) {
    for span in spans.runs.drawnInRow(in: charset, wording: wording) {
      let style = flatten ? base : base.merging(span.resolvedStyle(in: roles))
      for grapheme in span.content {
        let text = String(grapheme)
        cells.append(
          StyledCell(
            text: text, width: terminalCellWidth(of: text), style: style,
            isIcon: span.form == .icon))
      }
    }
  }

  /// The indices of the cells that hold the first match of `query` in the text of the
  /// cells no icon owns; the match may straddle an icon, whose cells are left out of it.
  func matchedCells(of query: String) -> [Int] {
    let indices = cells.indices.filter { !cells[$0].isIcon }
    let text = indices.map { cells[$0].text }.joined()
    guard !query.isEmpty, let found = text.range(of: query, options: [.caseInsensitive])
    else {
      return []
    }
    let start = text.distance(from: text.startIndex, to: found.lowerBound)
    let length = text.distance(from: found.lowerBound, to: found.upperBound)
    return Array(indices[start..<(start + length)])
  }

  /// This line with `change` merged over the cells at `indices`.
  mutating func restyle(_ indices: [Int], by change: Style) {
    for index in indices {
      cells[index].style = cells[index].style.merging(change)
    }
  }

  /// This line held to `limit` cells, ending in `mark` where it was cut.
  func truncated(to limit: Int, mark: String) -> Self {
    guard width > limit else {
      return self
    }
    var cut = Self()
    guard limit > 0 else {
      return cut
    }
    var used = 0
    for cell in cells where used + cell.width <= limit - 1 {
      cut.cells.append(cell)
      used += cell.width
    }
    var style = cut.cells.last?.style ?? cells.first?.style ?? Style()
    // The mark is text: it ends no fill.
    style.fillEnd = nil
    cut.cells.append(StyledCell(text: mark, width: 1, style: style))
    return cut
  }
}

extension ItemRow {
  /// What a keycap for the hint `key` shows: a one-letter key lower case, as typed.
  private func hintLabel(
    _ key: String, in charset: Charset, wording: Wording
  ) -> String {
    let label = KeyGlyph.label(key, in: charset, wording: wording)
    return key.count == 1 && label == key.uppercased() ? key.lowercased() : label
  }

  /// The cells the row needs to show everything it holds, the gutter and the blank cell
  /// after the content included.
  func idealWidth(in environment: EnvironmentValues) -> Int {
    let charset = environment.charset
    var width = 2
    if let icon {
      width += iconWidth(of: icon.glyph(in: charset))
    }
    func drawnWidth(_ spans: Spans) -> Int {
      StyledLine(
        spans, roles: environment.styleRoles, charset: charset,
        wording: environment.wording,
        base: Style(),
        flatten: true
      )
      .width
    }
    width += drawnWidth(label)
    if let detail {
      width += 2 + drawnWidth(detail)
    }
    var right = 0
    if let value {
      right += drawnWidth(value)
    }
    if !hint.isEmpty {
      right += (right > 0 ? 2 : 0) + hintWidth(in: charset, wording: environment.wording)
    }
    return width + (right > 0 ? 2 + right : 0) + 1
  }

  /// The cells of `glyph` and the gap after it, and those of a sign one cell wide for an
  /// icon the charset has no sign for, so that the label keeps its place.
  private func iconWidth(of glyph: Glyph) -> Int {
    glyph.isNone ? 2 : cellWidth(of: glyph.beforeLabel)
  }

  private func hintWidth(in charset: Charset, wording: Wording) -> Int {
    hint.reduce(0) {
      $0 + cellWidth(of: Keycap.padded(hintLabel($1, in: charset, wording: wording)))
    } + max(hint.count - 1, 0)
  }

  /// Draws the row across `region`: the gutter and the selection fill when it is the
  /// selected row of a list, or the hover fill when the pointer rests on another, then the
  /// icon, the label, the detail, and the value and the hint at the right edge, one cell in
  /// from it.
  func draw(
    in region: inout RenderRegion, context: ListRowContext?, isHovered: Bool,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let charset = environment.charset
    let width = region.bounds.size.columns
    guard width > 0 else {
      return
    }
    let tone = environment.commonProps.tone
    let dim = roles[.disabled]
    let mark = charset == .ascii ? "~" : "…"

    var fill = Style()
    // What the pointer over the row adds to its label.
    var labelMark = Style()
    if let context, context.isSelected {
      let isFocused = environment.isFocused || environment.rowsDrawAsFocused
      fill = roles.currentRowFill(isFocused: isFocused)
      region.write(
        String(repeating: " ", count: max(width - 1, 0)),
        at: TerminalPosition(column: 1, row: 0), style: fill)
      region.write(
        GlyphMark.selectionBar.glyph(in: charset).text,
        at: TerminalPosition(column: 0, row: 0),
        style: roles.currentRowBar(isFocused: isFocused))
    } else if isHovered {
      labelMark = roles.hovered(Style(), isLabel: true)
      fill = roles.hovered(Style())
      region.write(
        String(repeating: " ", count: width), at: TerminalPosition(column: 0, row: 0),
        style: fill)
    }
    func put(_ text: String, at column: Int, _ style: Style) {
      region.write(
        text, at: TerminalPosition(column: column, row: 0), style: fill.merging(style))
    }
    func put(_ line: StyledLine, at column: Int) {
      var column = column
      for cell in line.cells {
        put(cell.text, at: column, cell.style)
        column += cell.width
      }
    }

    // The label's column, after the icon.
    var column = 2
    if let glyph = icon?.glyph(in: charset) {
      if !glyph.isNone {
        let style = isDisabled ? dim : roles[tone?.role ?? .accent]
        put(glyph.text, at: column, style)
      }
      column += iconWidth(of: glyph)
    }
    let limit = width - 1

    var labelBase = Style()
    if isDisabled {
      labelBase = dim
    } else if let tone, icon == nil {
      labelBase = roles[tone.role]
    }
    var label = StyledLine(
      self.label, roles: roles, charset: charset, wording: environment.wording,
      base: labelBase, flatten: isDisabled)
    if !isDisabled, let query = context?.filter {
      label.restyle(
        label.matchedCells(of: query),
        by: Style(foreground: roles[.accent].foreground, attributes: .bold))
    }
    let secondary = isDisabled ? dim : roles[.secondary]
    let detail = detail.map {
      StyledLine(
        $0, roles: roles, charset: charset, wording: environment.wording,
        base: secondary, flatten: isDisabled)
    }
    let value = value.map {
      StyledLine(
        $0, roles: roles, charset: charset, wording: environment.wording,
        base: secondary, flatten: isDisabled)
    }
    let capStyle = isDisabled ? dim : roles.keycap
    let caps = hint.map {
      Keycap.padded(hintLabel($0, in: charset, wording: environment.wording))
    }
    let capsWidth =
      caps.reduce(0) { $0 + cellWidth(of: $1) } + max(caps.count - 1, 0)

    // The right part gives way to the label when the row is too narrow for both.
    var showValue = value != nil
    var showCaps = !caps.isEmpty
    func rightPart() -> Int {
      let valueWidth = showValue ? (value?.width ?? 0) : 0
      let capWidth = showCaps ? capsWidth : 0
      return valueWidth + capWidth + (showValue && showCaps ? 2 : 0)
    }
    if limit - column < 1 + rightPart() + 2 {
      showCaps = false
    }
    if limit - column < 1 + rightPart() + 2 {
      showValue = false
    }
    let rightWidth = rightPart()
    let rightStart = limit - rightWidth
    if showValue, let value {
      put(value, at: rightStart)
    }
    if showCaps {
      var capColumn = limit - capsWidth
      for (index, cap) in caps.enumerated() {
        put(cap, at: capColumn, capStyle)
        capColumn += cellWidth(of: cap)
        // A disabled row's Unicode keycaps are one run, gaps included, as the page draws
        // them; its ASCII keycaps leave the gaps plain.
        if isDisabled, charset != .ascii, index < caps.count - 1 {
          put(" ", at: capColumn, capStyle)
        }
        capColumn += 1
      }
    }

    let end = rightWidth > 0 ? rightStart - 2 : limit
    let room = max(end - column, 0)
    var detailLine: StyledLine?
    if var detail {
      let left = room - label.width - 2
      if label.width + 2 + detail.width <= room {
        detailLine = detail
      } else if left >= 4 {
        detail = detail.truncated(to: left, mark: mark)
        detailLine = detail
      }
    }
    label = label.truncated(to: room, mark: mark)
    if labelMark != Style() {
      label.restyle(Array(label.cells.indices), by: labelMark)
    }
    put(label, at: column)
    if let detailLine {
      put(detailLine, at: column + label.width + 2)
    }
  }
}
