import TesseraCore
import TesseraTerminalCore

/// The columns of a key and value grid, from what its keys and values ask for and the width
/// it is offered.
///
/// Every key sits in one column as wide as the widest key, and every value starts one `gap`
/// after it, so the values line up. A value wraps within the room that is left. When that room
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
    for index in 0..<(subviews.count / 2) {
      let heights = rowHeights(index, columns: columns, subviews: subviews)
      rows +=
        columns.stacked ? heights.key + heights.value : max(heights.key, heights.value)
    }
    return TerminalSize(columns: columns.width, rows: rows)
  }

  package func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews)
  {
    let count = subviews.count / 2
    let columns = resolve(
      ProposedSize(width: bounds.size.columns, height: nil), subviews: subviews)
    var row = bounds.origin.row
    let valueColumn = bounds.origin.column + columns.key + gap
    for index in 0..<count {
      let heights = rowHeights(index, columns: columns, subviews: subviews)
      let key = subviews[index]
      let value = subviews[count + index]
      if columns.stacked {
        key.place(
          at: TerminalPosition(column: bounds.origin.column, row: row),
          proposal: ProposedSize(width: columns.value, height: heights.key))
        value.place(
          at: TerminalPosition(column: bounds.origin.column, row: row + heights.key),
          proposal: ProposedSize(width: columns.value, height: heights.value))
        row += heights.key + heights.value
      } else {
        key.place(
          at: TerminalPosition(column: bounds.origin.column, row: row),
          proposal: ProposedSize(width: columns.key, height: heights.key))
        value.place(
          at: TerminalPosition(column: valueColumn, row: row),
          proposal: ProposedSize(width: columns.value, height: heights.value))
        row += max(heights.key, heights.value)
      }
    }
  }

  private func resolve(_ proposal: ProposedSize, subviews: Subviews) -> KeyValueColumns {
    let count = subviews.count / 2
    let ideal = ProposedSize(width: nil, height: nil)
    return KeyValueColumns.resolve(
      keys: (0..<count).map { subviews[$0].sizeThatFits(ideal).columns },
      values: (0..<count).map { subviews[count + $0].sizeThatFits(ideal).columns },
      gap: gap, minimumValue: minimumValue, available: proposal.width)
  }

  private func rowHeights(_ index: Int, columns: KeyValueColumns, subviews: Subviews)
    -> (key: Int, value: Int)
  {
    let count = subviews.count / 2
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
