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
    var rows: [Range<Int>] = []
    var start = 0
    var used = 0
    for (index, width) in widths.enumerated() {
      if index > start, let available, used + gap + width > available {
        rows.append(start..<index)
        start = index
        used = 0
      }
      used += (index > start ? gap : 0) + width
    }
    if start < widths.count {
      rows.append(start..<widths.count)
    }
    return rows
  }
}

/// Lays out tiles in rows that wrap whole, with a separator between neighbours on a row.
///
/// The children are the first tile, then for every later tile its separator and the tile:
/// the separator before a tile is left out when that tile starts a row, so no row starts or
/// ends with one, and a tile with its separator is one contiguous group.
/// A tile is as wide as it asks and at least `minimumTile` cells, and no wider than the row;
/// neighbours are `gap` cells apart, with the separator `gap / 2` cells in, one cell wide and
/// as tall as the row. A wrapped row follows the one above after `rowGap` blank rows, and
/// every tile of a row is offered that row's height, the tallest of them.
package struct TileFlowLayout: Equatable, Layout {
  package var gap: Int
  package var rowGap: Int
  package var minimumTile: Int

  package init(gap: Int, rowGap: Int, minimumTile: Int) {
    self.gap = gap
    self.rowGap = rowGap
    self.minimumTile = minimumTile
  }

  package func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize
  {
    let widths = tileWidths(proposal.width, subviews: subviews)
    let rows = TileFlow.rows(widths: widths, gap: gap, available: proposal.width)
    var width = 0
    var height = 0
    for row in rows {
      width = max(width, widths[row].reduce(0, +) + gap * (row.count - 1))
      height += rowHeight(row, widths: widths, subviews: subviews)
    }
    return TerminalSize(columns: width, rows: height + rowGap * max(rows.count - 1, 0))
  }

  package func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews)
  {
    let widths = tileWidths(bounds.size.columns, subviews: subviews)
    var top = bounds.origin.row
    for row in TileFlow.rows(widths: widths, gap: gap, available: bounds.size.columns) {
      let height = rowHeight(row, widths: widths, subviews: subviews)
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
