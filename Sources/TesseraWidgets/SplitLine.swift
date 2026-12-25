import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Draws the straight lines of a split, its dividers and the ring around its panes, and
/// their joints with the lines that end beside them.
///
/// Each cell draws in the strongest ``_LineInk`` of what meets there: the line itself, the
/// edge of the pane that holds focus, and the lines that end at the cell. A joint is heavy
/// when any of its lines is.
struct SplitLinePen {
  let environment: EnvironmentValues
  /// Where the region's first cell stands on the screen.
  let origin: TerminalPosition
  let around: _LinesAround

  private var isASCII: Bool {
    environment.charset == .ascii
  }

  func style(_ ink: _LineInk) -> Style {
    let roles = environment.styleRoles
    let style =
      switch ink {
      case .rest: roles[.border]
      case .stuck: roles[.disabled]
      case .focusedPane: environment.focusWithinRingStyle
      case .hovered: roles[.accent]
      case .held: roles[.focus].merging(Style(attributes: .bold))
      }
    return environment.defaultStyle.merging(style)
  }

  /// `ink`, or that of the edge of the pane that holds focus where `cell` stands on it.
  func ink(_ ink: _LineInk, at cell: TerminalPosition) -> _LineInk {
    let isEdge = around.isFocusEdge(
      column: origin.column + cell.column, row: origin.row + cell.row)
    return isEdge ? max(ink, .focusedPane) : ink
  }

  /// Draws `length` cells of a line from `start`, down or to the right, and its joints.
  func draw(
    in region: inout RenderRegion, from start: TerminalPosition, length: Int,
    isUpright: Bool, ink: _LineInk
  ) {
    func position(of cell: Int) -> TerminalPosition {
      TerminalPosition(
        column: start.column + (isUpright ? 0 : cell),
        row: start.row + (isUpright ? cell : 0))
    }
    for cell in 0..<max(length, 0) {
      let position = position(of: cell)
      let ink = self.ink(ink, at: position)
      region.write(
        glyph(isUpright: isUpright, isHeavy: ink == .held), at: position,
        style: style(ink))
    }

    // Most lines in the panes end elsewhere, and are left out before the joint of a cell
    // reads them all.
    let before =
      isUpright ? origin.column + start.column - 1 : origin.row + start.row - 1
    for line in around.lines
    where line.joins && line.isUpright != isUpright
      && (line.reaches(before) || line.reaches(before + 2))
    {
      let cell =
        isUpright
        ? line.cells.origin.row - origin.row - start.row
        : line.cells.origin.column - origin.column - start.column
      guard cell >= 0, cell < length else {
        continue
      }
      let position = position(of: cell)
      let joint = SplitLineJoint(
        of: around.lines, isUpright: isUpright,
        at: TerminalPosition(
          column: origin.column + position.column, row: origin.row + position.row))
      if let joint {
        let ink = max(self.ink(ink, at: position), joint.ink)
        region.write(
          isASCII ? "+" : joint.glyph(isUpright: isUpright, isHeavy: ink == .held),
          at: position, style: style(ink))
      }
    }
  }

  /// Draws on `row` the tip of each upright line `isShown` accepts, a text on each side of
  /// the line and `gap` cells from it. A tip that does not fit between `columns`, or has a
  /// text over columns that are not `isFree`, is left out.
  func drawTips(
    in region: inout RenderRegion, row: Int, columns: Range<Int>, gap: Int,
    of isShown: (_DrawnLine) -> Bool, over isFree: (Range<Int>) -> Bool = { _ in true }
  ) {
    for line in around.lines where line.isUpright && isShown(line) {
      guard let tip = line.tip else {
        continue
      }
      let column = line.cells.origin.column - origin.column
      // The texts are digits, blanks and a percent sign, a cell each.
      let leading = column - gap - tip.before.count
      let trailing = column + 1 + gap
      if leading >= columns.lowerBound, trailing + tip.after.count <= columns.upperBound,
        isFree(leading..<(leading + tip.before.count)),
        isFree(trailing..<(trailing + tip.after.count))
      {
        region.write(
          tip.before, at: TerminalPosition(column: leading, row: row), style: style(.held)
        )
        region.write(
          tip.after, at: TerminalPosition(column: trailing, row: row), style: style(.held)
        )
      }
    }
  }

  /// Whether an upright line ends beside one of the cells `columns` of the line on `row`.
  func hasJoint(in columns: Range<Int>, row: Int) -> Bool {
    let row = origin.row + row
    return around.lines.contains {
      $0.joins && $0.isUpright && ($0.reaches(row - 1) || $0.reaches(row + 1))
        && columns.contains($0.cells.origin.column - origin.column)
    }
  }

  /// The one of `cells` of a line that is upright or not nearest to `middle` that no line
  /// ends beside, the one before it first, or `nil` when a line ends beside each.
  func cellWithoutJoint(
    in cells: Range<Int>, nearest middle: Int, isUpright: Bool
  ) -> Int? {
    func isFree(_ cell: Int) -> Bool {
      let position = TerminalPosition(
        column: origin.column + (isUpright ? 0 : cell),
        row: origin.row + (isUpright ? cell : 0))
      return cells.contains(cell)
        && SplitLineJoint(of: around.lines, isUpright: isUpright, at: position) == nil
    }
    for distance in 0..<cells.count {
      if isFree(middle - distance) {
        return middle - distance
      }
      if isFree(middle + distance) {
        return middle + distance
      }
    }
    return nil
  }

  private func glyph(isUpright: Bool, isHeavy: Bool) -> String {
    if isUpright {
      isASCII ? "|" : isHeavy ? "┃" : "│"
    } else {
      isASCII ? "-" : isHeavy ? "━" : "─"
    }
  }
}

/// What ends beside one cell of a line: the lines on the side before it and after it.
private struct SplitLineJoint {
  private var meetsBefore = false
  private var meetsAfter = false
  /// The strongest ink of the lines that end there.
  private(set) var ink = _LineInk.rest

  /// The joint at `cell`, a cell of a line that is upright or not, or `nil` when none of
  /// `lines` ends beside it.
  init?(of lines: ArraySlice<_DrawnLine>, isUpright: Bool, at cell: TerminalPosition) {
    let columns = isUpright ? 1 : 0
    let rows = 1 - columns
    for line in lines where line.joins && line.isUpright != isUpright {
      let isBefore = line.cells.contains(
        column: cell.column - columns, row: cell.row - rows)
      let isAfter = line.cells.contains(
        column: cell.column + columns, row: cell.row + rows)
      meetsBefore = meetsBefore || isBefore
      meetsAfter = meetsAfter || isAfter
      if isBefore || isAfter {
        ink = max(ink, line.ink)
      }
    }
    if !meetsBefore, !meetsAfter {
      return nil
    }
  }

  func glyph(isUpright: Bool, isHeavy: Bool) -> String {
    switch (meetsBefore, meetsAfter) {
    case (true, true): isHeavy ? "╋" : "┼"
    case (true, false):
      isUpright ? (isHeavy ? "┫" : "┤") : (isHeavy ? "┻" : "┴")
    default:
      isUpright ? (isHeavy ? "┣" : "├") : (isHeavy ? "┳" : "┬")
    }
  }
}
