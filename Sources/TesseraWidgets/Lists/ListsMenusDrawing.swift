import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

// MARK: - Cells

/// Styled text placed on a grid of cells, in the order it was put.
///
/// The menu bar, the tab bar and the breadcrumb each lay their cells out once on a canvas and
/// then render it, so the drawing and the hit geometry come from one plan.
struct CellCanvas: Equatable {
  /// A piece of text at a cell.
  struct Run: Equatable {
    var column: Int
    var row: Int
    var text: String
    var style: Style
  }

  /// The grid's size.
  var size: TerminalSize
  /// What was put, first to last.
  private(set) var runs: [Run] = []

  init(columns: Int, rows: Int) {
    size = TerminalSize(columns: max(columns, 0), rows: max(rows, 0))
  }

  /// Puts `text` with its first cell at `column`, `row`.
  mutating func put(_ text: String, column: Int, row: Int, style: Style = Style()) {
    guard !text.isEmpty else {
      return
    }
    runs.append(Run(column: column, row: row, text: text, style: style))
  }

  /// Puts blank cells over `columns` of `row`.
  mutating func blank(_ columns: Range<Int>, row: Int, style: Style) {
    guard !columns.isEmpty else {
      return
    }
    put(
      String(repeating: " ", count: columns.count), column: columns.lowerBound, row: row,
      style: style)
  }

  /// Writes the runs into `region` over `base`, the style the environment gives text.
  func render(in region: inout RenderRegion, base: Style) {
    for run in runs {
      region.write(
        run.text, at: TerminalPosition(column: run.column, row: run.row),
        style: base.merging(run.style))
    }
  }
}

/// Widths and cuts of text measured in cells.
enum CellText {
  /// `text` cut to `limit` cells at its end, with `mark` where it was cut.
  static func cut(_ text: String, to limit: Int, mark: String) -> String {
    guard cellWidth(of: text) > limit else {
      return text
    }
    let room = limit - cellWidth(of: mark)
    guard room > 0 else {
      return limit > 0 ? String(mark.prefix(limit)) : ""
    }
    return prefix(text, cells: room) + mark
  }

  /// `text` cut to `limit` cells in the middle, with `mark` where it was cut.
  static func cutMiddle(_ text: String, to limit: Int, mark: String) -> String {
    guard cellWidth(of: text) > limit else {
      return text
    }
    let room = limit - cellWidth(of: mark)
    guard room > 0 else {
      return limit > 0 ? String(mark.prefix(limit)) : ""
    }
    let head = (room + 1) / 2
    return prefix(text, cells: head) + mark + suffix(text, cells: room - head)
  }

  /// The leading characters of `text` that fit `cells`.
  private static func prefix(_ text: String, cells: Int) -> String {
    var used = 0
    var result = ""
    for character in text {
      let next = terminalCellWidth(of: String(character))
      guard used + next <= cells else {
        break
      }
      used += next
      result.append(character)
    }
    return result
  }

  /// The trailing characters of `text` that fit `cells`.
  private static func suffix(_ text: String, cells: Int) -> String {
    var used = 0
    var result: [Character] = []
    for character in text.reversed() {
      let next = terminalCellWidth(of: String(character))
      guard used + next <= cells else {
        break
      }
      used += next
      result.append(character)
    }
    return String(result.reversed())
  }
}

extension Charset {
  /// The mark that shows text was cut: one cell.
  var cutMark: String {
    self == .ascii ? "~" : "…"
  }

  /// The mark that shows a trail's folded crumbs.
  var foldMark: String {
    self == .ascii ? "..." : "…"
  }

  /// The mark of a checked menu row.
  var checkMark: String {
    self == .ascii ? "x" : "✔"
  }
}

// MARK: - Popover

/// A piece of a menu row's text with its style.
struct PopoverText: Equatable {
  var text: String
  var style: Style
  var width: Int

  init(_ text: String, _ style: Style) {
    self.text = text
    self.style = style
    width = cellWidth(of: text)
  }
}

/// A row of a popover: a line of runs, or the separator.
struct PopoverRow: Equatable {
  /// The separator between groups.
  static var separator: Self {
    Self(isSeparator: true)
  }

  /// The runs from the third cell on: the icon or mark column, the label.
  var left: [PopoverText] = []
  /// The runs at the right edge: keys, a detail.
  var right: [PopoverText] = []
  /// Whether the row is the separator between groups.
  var isSeparator = false
  /// Whether the cursor is on the row.
  var isCurrent = false
  /// Whether the cursor's row is in a part without focus, as the row of a submenu the
  /// cursor is inside: its bar and fill are dim.
  var isCurrentInactive = false

  var leftWidth: Int {
    left.reduce(0) { $0 + $1.width }
  }

  var rightWidth: Int {
    right.reduce(0) { $0 + $1.width }
  }

  /// The glyph of `icon` as a menu's row shows it before its label: `nil` for no icon, in
  /// ASCII, where an icon's name would not fit, and for a glyph that with its gap does not
  /// take exactly two cells, which would push the labels out of line.
  static func shownGlyph(_ icon: IconName?, charset: Charset) -> Glyph? {
    guard charset != .ascii, let glyph = icon?.glyph(in: charset),
      glyph.cells + (glyph.endsInGap ? 0 : 1) == 2
    else {
      return nil
    }
    return glyph
  }

  /// Whether a menu keeps an icon's two cells before every label: one of its rows' `icons`
  /// shows.
  static func hasIcons(_ icons: some Sequence<IconName?>, charset: Charset) -> Bool {
    icons.contains { shownGlyph($0, charset: charset) != nil }
  }

  /// The two cells before a row's label that hold `icon` in its `style`: its glyph and the
  /// gap after it, or blanks for a row with no icon and for an icon that does not show.
  static func iconCells(
    _ icon: IconName?, charset: Charset, style: (IconName) -> Style
  ) -> [PopoverText] {
    guard let icon, let glyph = shownGlyph(icon, charset: charset) else {
      return [PopoverText("  ", Style())]
    }
    let mark = PopoverText(glyph.text, style(icon))
    return glyph.endsInGap ? [mark] : [mark, PopoverText(" ", Style())]
  }
}

/// The menu a menu bar, a nav group or a breadcrumb's fold opens: a rounded ring of rows.
///
/// A row is the bar's cell and a blank, its left runs, and its right runs at the edge with
/// one blank before the ring; the current row has the fill from the bar to the ring.
struct Popover: Equatable {
  /// The cells a row spends before its runs: the bar and a blank.
  static let gutter = 2

  var rows: [PopoverRow]
  /// The cells between the ring's sides.
  var innerWidth: Int

  /// The ring's height.
  var height: Int {
    rows.count + 2
  }

  /// The ring's width.
  var width: Int {
    innerWidth + 2
  }

  /// A popover of `rows` as wide as its rows are.
  init(rows: [PopoverRow]) {
    self.rows = rows
    innerWidth = Self.naturalInnerWidth(of: rows)
  }

  /// A popover of `rows` with `innerWidth` cells inside its ring.
  init(rows: [PopoverRow], innerWidth: Int) {
    self.rows = rows
    self.innerWidth = innerWidth
  }

  /// The inner width that holds every row: the gutter, the widest left runs, two cells
  /// clear of the widest right runs if any, and the blank before the ring.
  static func naturalInnerWidth(of rows: [PopoverRow]) -> Int {
    let left = rows.map(\.leftWidth).max() ?? 0
    let right = rows.map(\.rightWidth).max() ?? 0
    return gutter + left + (right > 0 ? 2 + right : 0) + 1
  }

  /// The tee at a separator's end: `├` and `┤`, `+` in ASCII.
  private static func tee(_ glyphs: BorderGlyphs, _ charset: Charset, leading: Bool)
    -> String
  {
    guard charset != .ascii else {
      return "+"
    }
    return leading ? "├" : "┤"
  }

  /// Whether the cell `column`, `row` lies on the ring whose top-left cell is `origin`,
  /// its border included.
  func covers(column: Int, row: Int, origin: (column: Int, row: Int)) -> Bool {
    (origin.column..<origin.column + width).contains(column)
      && (origin.row..<origin.row + height).contains(row)
  }

  /// Draws the ring with its top-left cell at `column`, `row` of `canvas`.
  func draw(
    in canvas: inout CellCanvas, column: Int, row: Int, roles: StyleRoles,
    charset: Charset
  ) {
    let glyphs = BorderStyle.rounded.glyphs(in: charset)
    let border = roles[.border]
    let selection = roles[.selectionFill]
    let bar = GlyphMark.selectionBar.glyph(in: charset).text
    let rule = String(repeating: String(glyphs.horizontal), count: innerWidth)
    canvas.put(
      String(glyphs.topLeading) + rule + String(glyphs.topTrailing), column: column,
      row: row, style: border)
    for (index, line) in rows.enumerated() {
      let y = row + 1 + index
      if line.isSeparator {
        canvas.put(
          Self.tee(glyphs, charset, leading: true) + rule
            + Self.tee(glyphs, charset, leading: false),
          column: column, row: y, style: border)
        continue
      }
      canvas.put(String(glyphs.vertical), column: column, row: y, style: border)
      canvas.put(
        String(glyphs.vertical), column: column + innerWidth + 1, row: y, style: border)
      let inner = column + 1
      canvas.blank(inner..<(inner + innerWidth), row: y, style: Style())
      var onFill = Style()
      if line.isCurrent {
        let fill = line.isCurrentInactive ? roles[.selectionInactive] : selection
        let mark = roles[line.isCurrentInactive ? .secondary : .accent]
        let reversed = fill.attributes.contains(.reverse)
        let end = inner + innerWidth
        canvas.blank((reversed ? min(inner + 1, end) : inner)..<end, row: y, style: fill)
        if innerWidth > 0 {
          canvas.put(
            bar, column: inner, row: y, style: reversed ? mark : mark.merging(fill))
        }
        onFill = fill
      }
      var x = inner + Self.gutter
      var room =
        innerWidth - Self.gutter - 1
        - (line.rightWidth > 0 ? line.rightWidth + 2 : 0)
      for piece in line.left where room > 0 {
        let text =
          piece.width > room
          ? CellText.cut(piece.text, to: room, mark: charset.cutMark) : piece.text
        canvas.put(text, column: x, row: y, style: piece.style.merging(onFill))
        x += piece.width
        room -= piece.width
      }
      x = inner + innerWidth - 1 - line.rightWidth
      for piece in line.right {
        canvas.put(piece.text, column: x, row: y, style: piece.style.merging(onFill))
        x += piece.width
      }
    }
    canvas.put(
      String(glyphs.bottomLeading) + rule + String(glyphs.bottomTrailing),
      column: column, row: row + rows.count + 1, style: border)
  }
}

// MARK: - Cursor

/// Which row of a menu the kind's own cursor is on. Moves skip the rows that cannot be
/// chosen and stop at the first and the last.
struct MenuCursor: Equatable, Sendable {
  /// Where a move goes.
  enum Step: Equatable, Sendable {
    case first
    case last
    case next
    case previous
  }

  /// The row's index, `nil` when no row can be chosen.
  var row: Int?

  /// The cursor on `preferred` when that row can be chosen, else on the first that can.
  static func start(on preferred: Int?, enabled: [Bool]) -> Self {
    if let preferred, enabled.indices.contains(preferred), enabled[preferred] {
      return Self(row: preferred)
    }
    return Self(row: enabled.firstIndex(of: true))
  }

  /// This cursor after `step`; it stays where it is when no row lies that way.
  func moved(_ step: Step, enabled: [Bool]) -> Self {
    let current = Self.start(on: row, enabled: enabled).row
    let move: RowMove =
      switch step {
      case .first: .first
      case .last: .last
      case .next: .next
      case .previous: .previous
      }
    return RowCursor.target(move, from: current, enabled: enabled).map { Self(row: $0) }
      ?? Self(row: current)
  }

  /// This cursor on `target`, or where it is when that row cannot be chosen.
  func pointed(at target: Int, enabled: [Bool]) -> Self {
    enabled.indices.contains(target) && enabled[target] ? Self(row: target) : self
  }
}

// MARK: - Events

/// What a menu-opening kind reports to its program: an act and the menu closing, or the
/// menu a title names opening or closing.
enum MenuReport: Equatable, Sendable {
  case action(String)
  case toggle(String, open: Bool)
}
