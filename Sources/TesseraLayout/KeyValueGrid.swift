import TesseraCore
import TesseraTerminalCore

/// The columns of a key and value grid, from what its keys and values ask for and the width
/// it is offered.
///
/// Keys share a single column sized to the longest one, and values begin one `gap` past it,
/// which aligns them. A value wraps within the room that is left. When that room
/// is narrower than `minimumValue` cells, and narrower than the widest value, a row stacks: its
/// key takes a line of its own and its value starts at column 0, both within the whole width.
package struct KeyValueColumns: Equatable, Sendable {
  /// The width of the key column.
  package var key: Int
  /// The width each value is offered; with `stacked`, the width of the whole grid.
  package var value: Int
  /// Whether each row puts its value under its key.
  package var stacked: Bool
  /// The width the grid takes.
  package var width: Int

  /// The columns for keys that ask for `keys` and values that ask for `values` cells,
  /// `gap` cells apart, in `available` cells (`nil` for as many as they ask).
  package static func resolve(
    keys: [Int], values: [Int], gap: Int, minimumValue: Int, available: Int?
  ) -> Self {
    guard let key = keys.max() else {
      return Self(key: 0, value: 0, stacked: false, width: 0)
    }
    let widest = values.max() ?? 0
    guard let available else {
      return Self(key: key, value: widest, stacked: false, width: key + gap + widest)
    }
    let room = available - key - gap
    if room < min(minimumValue, widest) {
      let width = min(available, max(key, widest))
      return Self(key: key, value: max(available, 0), stacked: true, width: width)
    }
    let value = min(widest, room)
    return Self(key: key, value: value, stacked: false, width: key + gap + value)
  }
}

/// Lays out a list of keys then the list of their values as a grid with one key column.
///
/// The children are the keys in order, then the values in the same order; the layout reads
/// ``KeyValueColumns`` for the column widths. A row is as tall as the taller of its key and its
/// value, and rows follow each other with nothing between them; a stacked row is its key's
/// lines then its value's.
///
/// After the values comes one child more, the mark of a cut, placed over a stacked key
/// whose value has no row.
///
/// The least height of the grid, its answer to no height, is a row for each pair, or two
/// when its value is stacked under its key, so a stack shrinks it no further while there
/// is room for that. Short of its full height, every pair gets its least rows first and the
/// rows to spare go from the top, so that each text ends its own cut with a mark. A pair
/// with no row left is not placed.
package struct KeyValueGridLayout: Equatable, Layout {
  package var gap: Int
  package var minimumValue: Int

  package init(gap: Int, minimumValue: Int) {
    self.gap = gap
    self.minimumValue = minimumValue
  }

  package func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize
  {
    let columns = resolve(proposal, subviews: subviews)
    var rows = 0
    var least = 0
    for index in 0..<pairCount(subviews) {
      let heights = rowHeights(index, columns: columns, subviews: subviews)
      rows += pairRows(heights, columns: columns)
      least += leastRows(heights, columns: columns)
    }
    // Offered no height, the answer is the least one.
    let offered = proposal.height.map { $0 > 0 ? $0 : least }
    return TerminalSize(columns: columns.width, rows: min(rows, offered ?? rows))
  }

  package func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews)
  {
    let count = pairCount(subviews)
    let columns = resolve(
      ProposedSize(width: bounds.size.columns, height: nil), subviews: subviews)
    let heights = (0..<count).map {
      rowHeights($0, columns: columns, subviews: subviews)
    }
    var spare = max(
      heights.reduce(bounds.size.rows) { $0 - leastRows($1, columns: columns) }, 0)
    var row = bounds.origin.row
    let valueColumn = bounds.origin.column + columns.key + gap
    for index in 0..<count {
      let left = bounds.origin.row + bounds.size.rows - row
      guard left > 0 else { break }
      let height = heights[index]
      let least = leastRows(height, columns: columns)
      let extra = min(spare, pairRows(height, columns: columns) - least)
      spare -= extra
      let rows = min(least + extra, left)
      // A stacked value keeps a row from its key, whose first row comes before it.
      let keyRows =
        columns.stacked
        ? min(height.key, max(rows - min(height.value, 1), 1)) : min(height.key, rows)
      let valueRows = min(height.value, columns.stacked ? rows - keyRows : rows)
      let keyPosition = TerminalPosition(column: bounds.origin.column, row: row)
      let keyProposal = ProposedSize(
        width: columns.stacked ? columns.value : columns.key, height: keyRows)
      subviews[index].place(at: keyPosition, proposal: keyProposal)
      if valueRows > 0 {
        subviews[count + index].place(
          at: TerminalPosition(
            column: columns.stacked ? bounds.origin.column : valueColumn,
            row: columns.stacked ? row + keyRows : row),
          proposal: ProposedSize(width: columns.value, height: valueRows))
      } else if columns.stacked, height.value > 0, keyRows > 0 {
        subviews[2 * count].place(at: keyPosition, proposal: keyProposal)
      }
      row += rows
    }
  }

  private func pairCount(_ subviews: Subviews) -> Int {
    subviews.count / 2
  }

  private func pairRows(_ heights: (key: Int, value: Int), columns: KeyValueColumns)
    -> Int
  {
    columns.stacked ? heights.key + heights.value : max(heights.key, heights.value)
  }

  private func leastRows(
    _ heights: (key: Int, value: Int), columns: KeyValueColumns
  ) -> Int {
    columns.stacked
      ? min(heights.key, 1) + min(heights.value, 1)
      : min(max(heights.key, heights.value), 1)
  }

  private func resolve(_ proposal: ProposedSize, subviews: Subviews) -> KeyValueColumns {
    let count = pairCount(subviews)
    let ideal = ProposedSize(width: nil, height: nil)
    return KeyValueColumns.resolve(
      keys: (0..<count).map { subviews[$0].sizeThatFits(ideal).columns },
      values: (0..<count).map { subviews[count + $0].sizeThatFits(ideal).columns },
      gap: gap, minimumValue: minimumValue, available: proposal.width)
  }

  private func rowHeights(_ index: Int, columns: KeyValueColumns, subviews: Subviews)
    -> (key: Int, value: Int)
  {
    let count = pairCount(subviews)
    let keyWidth = columns.stacked ? columns.value : columns.key
    return (
      subviews[index].sizeThatFits(ProposedSize(width: keyWidth, height: nil)).rows,
      subviews[count + index].sizeThatFits(
        ProposedSize(width: columns.value, height: nil)
      )
      .rows
    )
  }
}
