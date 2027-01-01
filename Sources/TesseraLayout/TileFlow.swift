import TesseraCore
import TesseraTerminalCore

/// How a flow of tiles breaks into rows: each tile joins the row it follows while it fits
/// after `gap` cells, and starts a row of its own when it does not.
package enum TileFlow {
  /// The rows of `widths`, each as the range of the tiles it holds; `available` is the width
  /// of a row, `nil` for no limit.
  ///
  /// A tile is never dropped or split: one wider than `available` is alone on its row.
  package static func rows(widths: [Int], gap: Int, available: Int?) -> [Range<Int>] {
    LineBreaking.ranges(widths: widths, spacing: gap, available: available)
  }

  /// The rows of `widths` laid out as a grid, and the width of each tile in it: the most
  /// columns whose widths fit `available` after `gap` cells between them, each column as
  /// wide as its widest tile across the rows, and every row that many tiles but the last.
  ///
  /// Tiles that fit one row keep their own widths, as ``rows(widths:gap:available:)`` lays
  /// them out; when no two columns fit, every tile is alone on its row.
  package static func grid<Widths: RandomAccessCollection<Int>>(
    widths: Widths, gap: Int, available: Int?
  ) -> (rows: [Range<Int>], widths: [Int]) where Widths.Index == Int {
    guard widths.count > 1 else {
      let widths = Array(widths)
      return (rows(widths: widths, gap: gap, available: available), widths)
    }
    // A column is at least as wide as its tile on the first row, so no more columns fit
    // than tiles fit that row. Counting down from there, not from every tile, keeps the
    // cost in step with the number of tiles.
    var count =
      available.map { available in
        var needed = 0
        var fit = 0
        while fit < widths.count {
          needed += widths[fit] + (fit == 0 ? 0 : gap)
          if needed > available { break }
          fit += 1
        }
        return max(fit, 1)
      } ?? widths.count
    var columns: [Int] = []
    while count > 1 {
      columns = (0..<count).map { column in
        stride(from: column, to: widths.count, by: count).map { widths[$0] }.max() ?? 0
      }
      let needed = columns.reduce(0, +) + gap * (count - 1)
      if available.map({ needed <= $0 }) ?? true { break }
      count -= 1
    }
    if count == 1 {
      columns = [widths.max() ?? 0]
    }
    let rows = stride(from: 0, to: widths.count, by: count).map {
      $0..<min($0 + count, widths.count)
    }
    return (rows, (0..<widths.count).map { columns[$0 % count] })
  }
}

/// Lays out tiles in rows that wrap whole, with a separator between neighbours on a row.
///
/// The children are the first tile, then for every later tile its separator and the tile:
/// the separator before a tile is left out when that tile starts a row, so no row starts or
/// ends with one, and a tile with its separator is one contiguous group.
/// A tile is as wide as it asks and at least `minimumTile` cells, and no wider than the row;
/// neighbours are `gap` cells apart, with the separator `(gap - 1) / 2` cells in, one cell
/// wide and as tall as the row. A wrapped row follows the one above after `rowGap` blank
/// rows, and every tile of a row is offered that row's height, the tallest of them.
///
/// With `sharesColumns`, wrapped rows share column widths, so the separators line up from
/// row to row (``TileFlow/grid(widths:gap:available:)``); tiles that fit one row are laid
/// out the same either way.
///
/// With `fitsHeight`, a flow's least height is a row for each row of tiles. Short of its
/// full height, every row of tiles gets one row first and the rows to spare go from the
/// top, so that text ends its own cut with a mark, and a row of tiles with no row left is
/// not placed. Without it, a flow keeps its full height and its parent clips it, so that a
/// tile loses whole rows.
package struct TileFlowLayout: Equatable, Layout {
  package var gap: Int
  package var rowGap: Int
  package var minimumTile: Int
  package var sharesColumns: Bool
  package var fitsHeight: Bool

  package init(
    gap: Int, rowGap: Int, minimumTile: Int, sharesColumns: Bool = false,
    fitsHeight: Bool = false
  ) {
    self.gap = gap
    self.rowGap = rowGap
    self.minimumTile = minimumTile
    self.sharesColumns = sharesColumns
    self.fitsHeight = fitsHeight
  }

  package func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize
  {
    let (rows, widths) = layout(proposal.width, subviews: subviews)
    var width = 0
    var height = 0
    var least = 0
    for row in rows {
      width = max(width, widths[row].reduce(0, +) + gap * (row.count - 1))
      let tall = rowHeight(row, widths: widths, subviews: subviews)
      height += tall
      least += min(tall, 1)
    }
    let gaps = rowGap * max(rows.count - 1, 0)
    height += gaps
    if fitsHeight, let offered = proposal.height {
      // Offered no height, the answer is the least one.
      height = min(height, offered > 0 ? offered : least + gaps)
    }
    return TerminalSize(columns: width, rows: height)
  }

  package func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews)
  {
    let (rows, widths) = layout(bounds.size.columns, subviews: subviews)
    let heights = rows.map { rowHeight($0, widths: widths, subviews: subviews) }
    let gaps = rowGap * max(rows.count - 1, 0)
    var spare = max(heights.reduce(bounds.size.rows - gaps) { $0 - min($1, 1) }, 0)
    var top = bounds.origin.row
    for (row, tall) in zip(rows, heights) {
      var height = tall
      if fitsHeight {
        let extra = min(spare, tall - min(tall, 1))
        spare -= extra
        let left = bounds.origin.row + bounds.size.rows - top
        guard left > 0 else { break }
        height = min(min(tall, 1) + extra, left)
      }
      var column = bounds.origin.column
      for index in row {
        if index > row.lowerBound {
          subviews[2 * index - 1].place(
            at: TerminalPosition(column: column + (gap - 1) / 2, row: top),
            proposal: ProposedSize(width: 1, height: height))
          column += gap
        }
        subviews[2 * index].place(
          at: TerminalPosition(column: column, row: top),
          proposal: ProposedSize(width: widths[index], height: height))
        column += widths[index]
      }
      top += height + rowGap
    }
  }

  /// The rows of the tiles in `available` cells, and the width each tile is placed at.
  private func layout(
    _ available: Int?, subviews: Subviews
  ) -> (rows: [Range<Int>], widths: [Int]) {
    let widths = tileWidths(available, subviews: subviews)
    if sharesColumns {
      return TileFlow.grid(widths: widths, gap: gap, available: available)
    }
    return (TileFlow.rows(widths: widths, gap: gap, available: available), widths)
  }

  private func tileCount(_ subviews: Subviews) -> Int {
    (subviews.count + 1) / 2
  }

  private func tileWidths(_ available: Int?, subviews: Subviews) -> [Int] {
    let ideal = ProposedSize(width: nil, height: nil)
    return (0..<tileCount(subviews)).map { index in
      let width = max(subviews[2 * index].sizeThatFits(ideal).columns, minimumTile)
      return available.map { min(width, max($0, 0)) } ?? width
    }
  }

  private func rowHeight(_ row: Range<Int>, widths: [Int], subviews: Subviews) -> Int {
    row.reduce(0) { height, index in
      max(
        height,
        subviews[2 * index].sizeThatFits(ProposedSize(width: widths[index], height: nil))
          .rows)
    }
  }
}
