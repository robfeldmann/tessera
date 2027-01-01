import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Where bars and a sparkline stand: a column of cells an entry, or the largest of the
/// entries that share it.
struct ChartColumnsPlan {
  /// The most labels under the bars.
  private static let labelCap = 8

  private let chart: Chart
  private let bars: [ChartBar]
  private let isSpark: Bool
  private let scale: ChartScale
  /// The rows a full bar covers.
  private let rows: Int
  private let barWidth: Int
  private let gap: Int
  /// The columns of bars.
  private let count: Int
  /// The figures over the columns, in a row reserved for the tallest bar. The list is empty
  /// for a sparkline and where the bars stand too close for the widest figure, and a bar has
  /// no figure when its value is not finite or it would crowd a neighbour.
  private var values: [ChartLabel] = []
  private var labels: [ChartLabel] = []
  private let labelRow: Int?
  private let summaryRow: Int?
  private(set) var size = TerminalSize(columns: 0, rows: 0)

  /// The rows above the plot.
  private var top: Int {
    values.isEmpty ? 0 : 1
  }

  /// The columns from the first bar to the end of the last.
  private var formWidth: Int {
    count * (barWidth + gap) - gap
  }

  /// The column after the last bar and after the value on it, which may be the wider.
  private var plotEnd: Int {
    guard let last = values.last, !last.text.isEmpty else {
      return formWidth
    }
    return max(formWidth, last.column + cellWidth(of: last.text))
  }

  /// The row a reading takes: the labels', else the summary's. A sparkline has no labels.
  private var readingRow: Int? {
    labelRow ?? summaryRow
  }

  init(
    _ chart: Chart, bars: [ChartBar], isSpark: Bool, width: Int?, charset: Charset,
    wording: Wording
  ) {
    self.chart = chart
    self.bars = bars
    self.isSpark = isSpark
    self.scale = .columns(
      bars.lazy.map(\.value), marks: chart.marks, min: chart.min, max: chart.max)
    let rows: Int
    switch chart.controlSize ?? .md {
    case _ where isSpark: rows = 1
    case .lg: rows = 8
    case .md: rows = 4
    case .sm, .xs: rows = 2
    }
    self.rows = rows

    // A value stands on its bar and on the blanks after it, four cells at the most.
    var texts: [String] = []
    var widest = 0
    if !isSpark && width.map({ 2 * bars.count - 1 <= $0 }) ?? true {
      texts.reserveCapacity(bars.count)
      for bar in bars where widest <= 4 {
        let text =
          bar.value.isFinite
          ? ChartNumber.text(bar.value, unit: chart.unit, in: charset, wording: wording)
          : ""
        widest = max(widest, cellWidth(of: text))
        texts.append(text)
      }
    }

    var layout = (barWidth: 1, gap: 0, count: bars.count)
    if !isSpark && !bars.isEmpty {
      // The widest bars with a blank between them that fit, else bare ones. A value of four
      // cells gets a second blank, without which it would touch its neighbour.
      for (barWidth, gap) in [(3, 2), (3, 1), (2, 1), (1, 1), (1, 0)]
      where (gap < 2 || widest == 4)
        && (width.map({ bars.count * (barWidth + gap) - gap <= $0 }) ?? true)
      {
        layout = (barWidth, gap, bars.count)
        break
      }
    }
    if let width, layout.count * (layout.barWidth + layout.gap) - layout.gap > width {
      layout = (1, 0, width)
    }
    (barWidth, gap, count) = layout

    let room = barWidth + gap
    if gap > 0 && count == texts.count && widest <= min(room, width ?? room) {
      values.reserveCapacity(count)
      for (column, text) in texts.enumerated() {
        let spare = barWidth - cellWidth(of: text)
        // A value wider than its bar starts at its left edge, into the blank after it, and
        // one that would pass the width ends at it instead.
        var start = column * room + max(spare / 2, 0)
        if let width {
          start = max(min(start, width - cellWidth(of: text)), 0)
        }
        values.append(ChartLabel(column: start, text: text))
      }
      // Where two values would touch, every second bar that has one keeps it, or every
      // third, or as few as keep them apart, counted back from the last.
      let present =
        values.contains(where: \.text.isEmpty)
        ? values.filter { !$0.text.isEmpty } : values
      let every = ChartLabel.spacing(of: present, blanks: 1, cap: .max)
      if every > 1 {
        var later = 0
        for column in values.indices.reversed() where !values[column].text.isEmpty {
          if !later.isMultiple(of: every) {
            values[column] = ChartLabel(column: values[column].column, text: "")
          }
          later += 1
        }
      }
    }
    let hasLabels = !isSpark && bars.contains { !($0.label ?? "").isEmpty }
    let plotRows = (values.isEmpty ? 0 : 1) + rows
    self.labelRow = hasLabels ? plotRows : nil
    let summaryRow = chart.summary == nil ? nil : plotRows + (hasLabels ? 1 : 0)
    self.summaryRow = summaryRow

    if hasLabels {
      var labelled: [ChartLabel] = []
      for column in 0..<count {
        if let text = bar(at: column).label, !text.isEmpty {
          // A label that would pass the width ends at it instead.
          let end = width.map { $0 - cellWidth(of: text) } ?? .max
          labelled.append(
            ChartLabel(column: max(min(column * (barWidth + gap), end), 0), text: text))
        }
      }
      labels = ChartLabel.thinned(labelled, blanks: 1, cap: Self.labelCap)
    }
    var columns = plotEnd
    if bars.isEmpty {
      columns = width ?? chart.widthCap
    } else {
      for label in labels {
        columns = max(columns, label.column + cellWidth(of: label.text))
      }
      if let titled = markTitleEnd(within: width) {
        columns = max(columns, titled)
      }
      if let summary = chart.summary {
        columns = max(columns, ChartInk.width(of: summary, in: charset, wording: wording))
      }
      if readingRow != nil {
        columns = max(columns, widestReading(in: charset, wording: wording))
      }
    }
    size = TerminalSize(
      columns: max(min(columns, width ?? columns), 0),
      rows: summaryRow.map { $0 + 1 } ?? plotRows + (hasLabels ? 1 : 0))
  }

  /// The columns the longest reading takes, so that the pointer never cuts one short of the
  /// width the chart is offered.
  private func widestReading(in charset: Charset, wording: Wording) -> Int {
    var widest = 0
    for column in 0..<count {
      let bar = bar(at: column)
      if let help = bar.help {
        widest = max(widest, cellWidth(of: help))
      } else if let label = bar.label, !label.isEmpty {
        let value = ChartNumber.text(
          bar.value, unit: chart.unit, in: charset, wording: wording)
        widest = max(widest, cellWidth(of: label) + 3 + cellWidth(of: value))
      }
    }
    return widest
  }

  /// The column of bars at `position`, when it has a reading and there is a row for it.
  func part(at position: TerminalPosition) -> Int? {
    guard readingRow != nil, position.row < (summaryRow ?? size.rows),
      position.column >= 0,
      position.column < formWidth, position.column % (barWidth + gap) < barWidth
    else {
      return nil
    }
    let column = position.column / (barWidth + gap)
    let bar = bar(at: column)
    return bar.help != nil || !(bar.label ?? "").isEmpty ? column : nil
  }

  func draw(reading part: Int?, with ink: ChartInk, in region: inout RenderRegion) {
    let part = part.flatMap { $0 < count && readingRow != nil ? $0 : nil }
    if bars.isEmpty {
      let grid = String(repeating: ink.gridGlyph, count: size.columns)
      ink.write(grid, column: 0, row: rows - 1, .border, in: &region)
    }
    drawBars(with: ink, in: &region)
    if !isSpark {
      drawMarks(with: ink, in: &region)
      drawValues(with: ink, in: &region)
    }
    if let labelRow, part == nil {
      for label in labels {
        ink.write(
          label.text, column: label.column, row: labelRow, .secondary, in: &region)
      }
    }
    if let summaryRow, let summary = chart.summary, part == nil || labelRow != nil {
      ink.write(summary, column: 0, row: summaryRow, .secondary, in: &region)
    }
    if let part, let row = readingRow {
      let bar = bar(at: part)
      let text =
        bar.help
        ?? (bar.label ?? "") + ink.separator
        + ChartNumber.text(
          bar.value, unit: chart.unit, in: ink.charset, wording: ink.wording)
      ink.writeReading(
        text, center: part * (barWidth + gap) + (barWidth - 1) / 2, row: row,
        width: size.columns, in: &region)
    }
  }

  /// The bar `column` draws: its own, or of those that share it the one with the largest
  /// value.
  private func bar(at column: Int) -> ChartBar {
    guard count < bars.count else {
      return bars[column]
    }
    let start = (column * bars.count + count - 1) / count
    let end = ((column + 1) * bars.count + count - 1) / count
    var largest = bars[start]
    for bar in bars[(start + 1)..<max(end, start + 1)]
    where bar.value.isFinite && !(largest.value >= bar.value && largest.value.isFinite) {
      largest = bar
    }
    return largest
  }

  /// Whether `value` draws the stub of a bar with nothing to show.
  private func isStub(_ value: Double) -> Bool {
    !value.isFinite || value <= 0 || value <= scale.min
  }

  /// The eighths of the plot's rows the bar of `value` covers.
  private func eighths(of value: Double) -> Int {
    isStub(value) ? 1 : scale.eighths(of: value, rows: rows)
  }

  /// The row of the value on top of a bar covering `eighths`.
  private func valueRow(above eighths: Int) -> Int {
    top + rows - 1 - (eighths + 7) / 8
  }

  private func drawBars(with ink: ChartInk, in region: inout RenderRegion) {
    let steps = Ramp.eighths.steps(in: ink.charset)
    for column in 0..<count {
      let bar = bar(at: column)
      let start = column * (barWidth + gap)
      let eighths = eighths(of: bar.value)
      let isStub = isStub(bar.value)
      let role = isStub ? .border : bar.tone?.role ?? chart.hue
      for level in 0..<rows {
        let covered = min(8, eighths - 8 * level)
        guard covered > 0 else {
          break
        }
        let glyph: String
        if ink.isASCII && rows > 1 && !isStub {
          // A taller plot in ASCII has whole cells alone.
          guard level == 0 || covered >= 4 else {
            continue
          }
          glyph = "#"
        } else {
          glyph = steps[covered - 1].text
        }
        ink.write(
          String(repeating: glyph, count: barWidth), column: start,
          row: top + rows - 1 - level, role, in: &region)
      }
    }
  }

  /// Whether the value of the bars in `column` is written on top of them.
  private func writesValue(on column: Int) -> Bool {
    column < values.count && !values[column].text.isEmpty
  }

  private func drawValues(with ink: ChartInk, in region: inout RenderRegion) {
    for column in values.indices where writesValue(on: column) {
      ink.write(
        values[column].text, column: values[column].column,
        row: valueRow(above: eighths(of: bar(at: column).value)), .primary, in: &region)
    }
  }

  private func drawMarks(with ink: ChartInk, in region: inout RenderRegion) {
    // The levels that have a label beside them, a bit a level.
    var titled: UInt64 = 0
    for mark in chart.marks where mark.value.isFinite && !bars.isEmpty {
      let level = scale.quarters(of: mark.value, rows: rows) / 4
      let row = top + rows - 1 - level
      for x in 0..<formWidth {
        var style = ink.style(mark.role)
        if x % (barWidth + gap) < barWidth {
          let column = x / (barWidth + gap)
          let bar = bar(at: column)
          let eighths = eighths(of: bar.value)
          let covered = min(8, eighths - 8 * level)
          // A part of a cell stays, and so does the value on a bar. A taller plot in ASCII
          // has no parts above a stub.
          let isWholeCells = ink.isASCII && rows > 1 && !isStub(bar.value)
          let isPart = !isWholeCells && covered > 0 && covered < 8
          if isPart || (writesValue(on: column) && valueRow(above: eighths) == row) {
            continue
          }
          // Where the bar fills the cell, it stays behind the mark: in whole cells, where
          // the bar draws one, half covered or in the lowest row by any part.
          if covered >= (isWholeCells ? (level == 0 ? 1 : 4) : 8) {
            style = ink.across(bar.tone?.role ?? chart.hue, isSoft: false, ink: mark.role)
          }
        }
        ink.write(ink.markGlyph, column: x, row: row, style: style, in: &region)
      }
      if let title = mark.label, titled & 1 << level == 0,
        markTitleEnd(within: size.columns) != nil,
        plotEnd + 1 + cellWidth(of: title) <= size.columns
      {
        titled |= 1 << level
        ink.write(title, column: plotEnd + 1, row: row, .secondary, in: &region)
      }
    }
  }

  /// The column the longest label of a mark ends at, when the bars are wide enough to have
  /// labels beside them.
  private func markTitleEnd(within width: Int?) -> Int? {
    guard !isSpark, formWidth >= 16 else {
      return nil
    }
    var end: Int?
    for mark in chart.marks where mark.value.isFinite {
      if let title = mark.label {
        let titled = plotEnd + 1 + cellWidth(of: title)
        if titled <= width ?? titled {
          end = max(end ?? 0, titled)
        }
      }
    }
    return end
  }
}
