import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Where a heatmap stands: a cell of one to three columns a value, the newest columns where
/// not all of them fit.
struct ChartHeatmapPlan {
  /// The glyph of a cell, from a value of nothing to a full one.
  private static let asciiLevels = [".", "-", "+", "*", "#"]
  private static let levels = ["·", "░", "▒", "▓", "█"]

  private let chart: Chart
  private let cells: [[Double?]]
  /// The columns of data: those of the longest row.
  private let columnCount: Int
  private let cellWidth: Int
  /// The columns before the grid, for the labels of its rows.
  private let gutter: Int
  /// The column of data the grid starts with.
  private let first: Int
  /// The row of the grid's first row, under the labels of its columns.
  private let top: Int
  private let summaryRow: Int?
  private(set) var size = TerminalSize(columns: 0, rows: 0)

  init(
    _ chart: Chart, cells: [[Double?]], width: Int?, charset: Charset, wording: Wording
  ) {
    self.chart = chart
    self.cells = cells
    let columnCount = cells.reduce(0) { max($0, $1.count) }
    self.columnCount = columnCount
    var labelWidth = 0
    for label in chart.rows.prefix(cells.count) {
      labelWidth = max(labelWidth, TesseraWidgets.cellWidth(of: label))
    }
    let gutter = labelWidth == 0 ? 0 : labelWidth + 1
    self.gutter = gutter

    var cellWidth: Int
    switch chart.controlSize ?? .md {
    case .lg: cellWidth = 3
    case .md: cellWidth = 2
    case .sm, .xs: cellWidth = 1
    }
    var visible = columnCount
    if let width {
      let room = max(width - gutter, 0)
      while cellWidth > 1 && columnCount * cellWidth > room {
        cellWidth -= 1
      }
      visible = min(columnCount, room / cellWidth)
    }
    self.cellWidth = cellWidth
    self.first = columnCount - visible

    let top = chart.columns.isEmpty || cells.isEmpty ? 0 : 1
    self.top = top
    let summaryRow = chart.summary == nil ? nil : top + cells.count
    self.summaryRow = summaryRow

    var columns = visible == 0 ? 0 : gutter + visible * cellWidth
    if let summary = chart.summary {
      columns = max(columns, ChartInk.width(of: summary, in: charset, wording: wording))
      // The tips are read on the summary's row, which the pointer must not cut short.
      for row in chart.tips?.rows ?? [] {
        for tip in row {
          columns = max(columns, tip.map { TesseraWidgets.cellWidth(of: $0) } ?? 0)
        }
      }
    }
    if top > 0 {
      forEachColumnLabel { column, label in
        columns = max(columns, column + TesseraWidgets.cellWidth(of: label))
      }
    }
    size = TerminalSize(
      columns: max(min(columns, width ?? columns), 0),
      rows: summaryRow.map { $0 + 1 } ?? top + cells.count)
  }

  /// The cell at `position`, when it has a tip and there is a summary row to read it on.
  func part(at position: TerminalPosition) -> Int? {
    let row = position.row - top
    guard summaryRow != nil, cells.indices.contains(row), position.column >= gutter else {
      return nil
    }
    let column = first + (position.column - gutter) / cellWidth
    guard column < columnCount else {
      return nil
    }
    let part = row * columnCount + column
    return tip(of: part) == nil ? nil : part
  }

  func draw(reading part: Int?, with ink: ChartInk, in region: inout RenderRegion) {
    if top > 0 {
      forEachColumnLabel { column, label in
        ink.write(label, column: column, row: 0, .secondary, in: &region)
      }
    }
    let glyphs = (ink.isASCII ? Self.asciiLevels : Self.levels)
      .map { String(repeating: $0, count: cellWidth) }
    for (index, row) in cells.enumerated() {
      let line = top + index
      if index < chart.rows.count && gutter > 0 {
        ink.write(chart.rows[index], column: 0, row: line, .secondary, in: &region)
      }
      for column in first..<max(row.count, first) {
        guard let value = row[column], value.isFinite else {
          continue
        }
        let level = value <= 0 ? 0 : Int(min((value * 4).rounded(.up), 4))
        ink.write(
          glyphs[level], column: gutter + (column - first) * cellWidth, row: line,
          level == 0 ? .border : chart.hue, in: &region)
      }
    }
    guard let summaryRow else {
      return
    }
    if let part, let tip = tip(of: part) {
      let column = gutter + (part % columnCount - first) * cellWidth
      ink.writeReading(
        tip, center: column + (cellWidth - 1) / 2, row: summaryRow,
        width: size.columns, in: &region)
    } else if let summary = chart.summary {
      ink.write(summary, column: 0, row: summaryRow, .secondary, in: &region)
    }
  }

  /// The tip of the cell `part`, numbered row by row, if the grid shows it and it has one.
  private func tip(of part: Int) -> String? {
    guard columnCount > 0, let tips = chart.tips?.rows else {
      return nil
    }
    let (row, column) = part.quotientAndRemainder(dividingBy: columnCount)
    guard column >= first, tips.indices.contains(row), tips[row].indices.contains(column)
    else {
      return nil
    }
    return tips[row][column]
  }

  /// Calls `body` with the cell and the text of each column label shown: those of the
  /// columns in the grid that leave a blank after the one before.
  private func forEachColumnLabel(_ body: (Int, String) -> Void) {
    var end = -1
    for label in chart.columns where label.at >= first && label.at < columnCount {
      let column = gutter + (label.at - first) * cellWidth
      if column > end {
        body(column, label.label)
        end = column + TesseraWidgets.cellWidth(of: label.label)
      }
    }
  }
}
