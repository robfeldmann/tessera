import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Where a line or area chart stands: the names of its series over a plot between its scale
/// and its last value, with the labels of its points under it.
///
/// A cell of the plot is named by its column from the plot's left and its row from the
/// plot's top. What is drawn in the plot goes, from back to front: grid lines, mark lines,
/// the marks of the last values, the hairline of a reading.
struct ChartPlotPlan {
  /// The narrowest plot with its scale beside it.
  private static let scaledWidth = 24
  /// The narrowest plot with words right of it.
  private static let wordedWidth = 16
  /// The most labels under a plot.
  private static let labelCap = 8
  private static let asciiMarks = ["*", "o", "x", "+", "#", "@", "%", "&"]
  private static let marks = ["●", "■", "▲", "◆", "○", "□", "△", "◇"]

  let chart: Chart
  let series: [ChartSeries]
  let isArea: Bool
  /// Whether the series are lines of braille dots, two to a column.
  let isBraille: Bool
  /// Whether the series are lines one row high, with a corner at every step.
  let isJoined: Bool
  let scale: ChartScale
  /// The points of the longest series.
  let pointCount: Int
  /// The rows of the plot.
  let rows: Int
  /// The row of the plot's first row, under the names of the series.
  private(set) var top = 0
  /// The column of the plot's first column, right of the scale.
  private(set) var left = 0
  /// The columns of the plot.
  private(set) var width = 0
  /// The numbers of the scale, by row of the plot.
  private var numbers: [(row: Int, text: String)] = []
  /// The values the scale has a number for.
  private var scaleValues: [Double] = []
  private(set) var gridRows: [Int] = []
  /// The significant digits the scale, the last value and a reading are written in.
  private var digits = 3
  /// Whether the last value, or what replaces it, stands right of the plot.
  private var showsLast = false
  private var showsTitles = true
  /// Where each name of a series starts, when there are several.
  private var names: [TerminalPosition] = []
  private var labels: [ChartLabel] = []
  private var labelRow: Int?
  private var summaryRow: Int?
  private(set) var size = TerminalSize(columns: 0, rows: 0)

  /// The row a reading takes: the labels', else the summary's.
  private var readingRow: Int? {
    labelRow ?? summaryRow
  }

  var isMulti: Bool {
    series.count > 1
  }

  /// The columns a value is placed in: two dot columns a cell for a braille line.
  var strokeColumns: Int {
    isBraille ? 2 * width : width
  }

  /// Whether the unit is written on the scale's top number for want of a last value.
  private var unitsTheScale: Bool {
    isMulti || chart.lastValue == .show(false)
  }

  init(
    _ chart: Chart, series: [ChartSeries], isArea: Bool, width offered: Int?,
    charset: Charset, wording: Wording, lineStyle: ChartLineStyle
  ) {
    self.chart = chart
    self.series = series
    self.isArea = isArea
    let isDotsOrCorners = !isArea && charset != .ascii
    self.isBraille = isDotsOrCorners && lineStyle == .braille
    self.isJoined = isDotsOrCorners && lineStyle == .joined
    let values = series.lazy.flatMap { $0.values.lazy.compactMap(\.value) }
    self.scale = .plot(values, marks: chart.marks, min: chart.min, max: chart.max)
    self.pointCount = series.map(\.values.count).max() ?? 0
    switch chart.controlSize ?? .md {
    case .lg: self.rows = 11
    case .md: self.rows = 7
    case .sm, .xs: self.rows = 3
    }

    let total = offered ?? chart.widthCap
    let hasValues = values.contains(where: \.isFinite)
    layOutScale(hasValues: hasValues, charset: charset, wording: wording)
    layOutColumns(within: total, hasValues: hasValues, charset: charset, wording: wording)
    layOutNames(within: total, charset: charset)
    size = TerminalSize(columns: total, rows: layOutRows())
  }

  /// The column of the plot the point at `index` stands in; a point alone is in the last.
  func column(of index: Int) -> Int {
    let column = DotGrid.column(ofPoint: index, count: pointCount, in: strokeColumns)
    return isBraille ? column / 2 : column
  }

  /// The column of the plot at `position`, when there is a row for its reading.
  func part(at position: TerminalPosition) -> Int? {
    let column = position.column - left
    guard readingRow != nil, pointCount > 0, column >= 0, column < width,
      position.row >= top, position.row < top + rows + (labelRow == nil ? 0 : 1)
    else {
      return nil
    }
    return column
  }

  func draw(
    reading part: Int?, with ink: ChartInk, scratch: inout ChartScratch,
    in region: inout RenderRegion
  ) {
    let part = part.flatMap {
      $0 < width && pointCount > 0 && readingRow != nil ? $0 : nil
    }
    drawNames(with: ink, in: &region)
    drawScale(with: ink, in: &region)
    drawMarkLines(with: ink, in: &region)
    if isArea {
      drawFill(with: ink, values: &scratch.values, in: &region)
    } else {
      drawLines(with: ink, dots: &scratch.dots, in: &region)
    }
    drawLastValues(with: ink, in: &region)
    if let labelRow, part == nil {
      for label in labels {
        ink.write(
          label.text, column: label.column, row: labelRow, .secondary, in: &region)
      }
    }
    if let summaryRow, let summary = chart.summary, part == nil || labelRow != nil {
      ink.write(summary, column: 0, row: summaryRow, .secondary, in: &region)
    }
    if let part {
      drawReading(at: part, with: ink, values: scratch.values, in: &region)
    }
  }

  func hue(of index: Int) -> StyleRole {
    chart.hue(at: index, token: series[index].token)
  }

  /// The mark of the series at `index`.
  func mark(of index: Int, with ink: ChartInk) -> String {
    if isArea && isMulti {
      return ink.partGlyph(at: index, otherwise: "■")
    }
    let marks = ink.isASCII ? Self.asciiMarks : Self.marks
    return marks[index % marks.count]
  }

  /// The row of the plot the mark of `value` stands in: that of its height, or the one the
  /// fill of an area ends in.
  func row(of value: Double) -> Int {
    isArea
      ? rows - 1 - (scale.eighths(of: value, rows: rows) - 1) / 8 : lineRow(of: value)
  }

  /// The row of the plot a line, a grid line or a mark line at `value` stands in: the one
  /// that holds its height in quarter rows, or where a line has one height a row the
  /// nearest to the value.
  func lineRow(of value: Double) -> Int {
    let level =
      isJoined
      ? Int(scale.height(of: value, highest: rows - 1).rounded())
      : scale.quarters(of: value, rows: rows) / 4
    return rows - 1 - level
  }

  /// The last point of the series at `index` that has a value.
  func lastPoint(of index: Int) -> (index: Int, value: Double)? {
    let values = series[index].values
    for point in values.indices.reversed() {
      if let value = values[point].value, value.isFinite {
        return (point, value)
      }
    }
    return nil
  }

  private mutating func layOutNames(within total: Int, charset: Charset) {
    guard isMulti else {
      return
    }
    var column = left
    for entry in series {
      let length = 2 + cellWidth(of: entry.label ?? "")
      if column > left && column + length > total && top == 0 {
        top = 1
        column = left
      }
      names.append(TerminalPosition(column: column, row: top))
      column += length + 3
    }
    top += 1
  }

  private mutating func layOutScale(hasValues: Bool, charset: Charset, wording: Wording) {
    let hasDomain =
      hasValues || (chart.min?.isFinite ?? false && chart.max?.isFinite ?? false)
    let middle = rows > 3 ? (rows - 1) / 2 : nil
    guard hasDomain else {
      gridRows = [0, middle, rows - 1].compactMap(\.self)
      return
    }
    var written: [(row: Int, value: Double, unit: String?)] = [(rows - 1, scale.min, nil)]
    if scale.max > scale.min {
      written.append((0, scale.max, unitsTheScale ? chart.unit : nil))
      if middle != nil {
        // Zero where the scale runs below it, else halfway.
        let value =
          scale.min < 0 && scale.max > 0 ? 0 : scale.min / 2 + scale.max / 2
        let row = lineRow(of: value)
        // On the row of an end of the scale it would write over that number.
        if row > 0 && row < rows - 1 {
          written.append((row, value, nil))
        }
      }
    }
    scaleValues = written.map(\.value)
    digits = ChartNumber.digits(
      telling: scaleValues, over: scale.max - scale.min, in: charset, wording: wording)
    numbers = written.map { number in
      (
        number.row,
        ChartNumber.text(
          number.value, unit: number.unit, digits: digits, in: charset, wording: wording)
      )
    }
    gridRows = numbers.map(\.row)
  }

  /// Shares the columns between the scale, the plot and the words right of it: the scale
  /// gives way first, then the labels of the marks, then the last value.
  private mutating func layOutColumns(
    within total: Int, hasValues: Bool, charset: Charset, wording: Wording
  ) {
    var scaleWidth = 0
    for number in numbers {
      scaleWidth = max(scaleWidth, cellWidth(of: number.text) + 1)
    }
    var lastWidth = 0
    if !isMulti && !series.isEmpty {
      switch chart.lastValue {
      case .show(false):
        break
      case .text(let text):
        lastWidth = ChartInk.width(of: text, in: charset, wording: wording)
      case nil, .show(true):
        lastWidth = hasValues ? 0 : 1
        // The cells the unit adds to a number.
        let unitWidth =
          cellWidth(
            of: ChartNumber.text(0, unit: chart.unit, in: charset, wording: wording)) - 1
        let markWidth = cellWidth(of: wording.decimalSeparator) - 1
        for point in series[0].values {
          if let value = point.value, value.isFinite {
            // Most values are too short to widen the column, which is cheaper to know
            // than to write them out.
            if digits == 3,
              let bound = ChartNumber.widthBound(value, mark: markWidth),
              bound + unitWidth <= lastWidth
            {
              continue
            }
            lastWidth = max(
              lastWidth,
              cellWidth(
                of:
                  ChartNumber.text(
                    value, unit: chart.unit, digits: digits, in: charset, wording: wording
                  )))
          }
        }
        // Room for a value as long as the top of the scale, so that the first ones move
        // nothing. In more than three digits a value between two ends can be longer than
        // either, so there the widest number of the scale is kept.
        if scale.max > scale.min {
          for value in digits > 3 ? scaleValues : [scale.max] {
            lastWidth = max(
              lastWidth,
              cellWidth(
                of: ChartNumber.text(
                  value, unit: chart.unit, digits: digits, in: charset, wording: wording))
            )
          }
        }
      }
    }
    var titleWidth = 0
    for mark in chart.marks where mark.value.isFinite {
      titleWidth = max(titleWidth, cellWidth(of: mark.label ?? ""))
    }

    showsLast = lastWidth > 0
    var right = max(lastWidth, titleWidth)
    right += right == 0 ? 0 : 1
    if total - scaleWidth - right < Self.scaledWidth {
      scaleWidth = 0
      numbers = []
    }
    if total - scaleWidth - right < Self.wordedWidth {
      showsTitles = false
      right = lastWidth == 0 ? 0 : lastWidth + 1
    }
    if total - scaleWidth - right < Self.wordedWidth {
      showsLast = false
      right = 0
    }
    left = scaleWidth
    width = max(total - scaleWidth - right, 0)
  }

  /// Places the labels under the plot and the summary under them, and answers the rows the
  /// chart takes.
  private mutating func layOutRows() -> Int {
    var labelled: [ChartLabel] = []
    for index in 0..<pointCount {
      let text: String?
      if chart.labels.isEmpty {
        text = point(index, of: 0)?.label
      } else {
        text = chart.labels.indices.contains(index) ? chart.labels[index] : nil
      }
      guard let text, !text.isEmpty else {
        continue
      }
      // The first point's label starts at the plot's left and the last's ends at its
      // right; the others are centred under their point.
      let length = cellWidth(of: text)
      let start: Int
      if index == 0 && pointCount > 1 {
        start = 0
      } else if index == pointCount - 1 {
        start = width - length
      } else {
        start = min(column(of: index) - length / 2, width - length)
      }
      labelled.append(ChartLabel(column: left + max(start, 0), text: text))
    }
    var row = top + rows
    if !labelled.isEmpty {
      labels = ChartLabel.thinned(labelled, blanks: 2, cap: Self.labelCap)
      labelRow = row
      row += 1
    }
    if chart.summary != nil {
      summaryRow = row
      row += 1
    }
    return row
  }

  private func point(_ index: Int, of entry: Int) -> ChartValue? {
    guard series.indices.contains(entry), series[entry].values.indices.contains(index)
    else {
      return nil
    }
    return series[entry].values[index]
  }

  private func drawNames(with ink: ChartInk, in region: inout RenderRegion) {
    for (index, start) in names.enumerated() {
      ink.write(
        mark(of: index, with: ink), column: start.column, row: start.row, hue(of: index),
        in: &region)
      ink.write(
        series[index].label ?? "", column: start.column + 2, row: start.row, .secondary,
        in: &region)
    }
  }

  private func drawScale(with ink: ChartInk, in region: inout RenderRegion) {
    let line = String(repeating: ink.gridGlyph, count: width)
    for row in gridRows {
      ink.write(line, column: left, row: top + row, .border, in: &region)
    }
    for number in numbers where left > 0 {
      ink.write(
        number.text, column: left - 1 - cellWidth(of: number.text), row: top + number.row,
        .secondary, in: &region)
    }
  }

  private func drawMarkLines(with ink: ChartInk, in region: inout RenderRegion) {
    guard !chart.marks.isEmpty else {
      return
    }
    let line = String(repeating: ink.markGlyph, count: width)
    // The rows that have words right of the plot, a bit a row: the one of the last value
    // or of the dash for none, then one for each label written.
    let lastRow = showsLast ? drawnEnd(of: 0).map { row(of: $0.value) } ?? rows - 1 : nil
    var worded: UInt64 = lastRow.map { 1 << $0 } ?? 0
    for mark in chart.marks where mark.value.isFinite {
      let row = lineRow(of: mark.value)
      ink.write(line, column: left, row: top + row, mark.role, in: &region)
      if let title = mark.label, showsTitles, worded & 1 << row == 0 {
        worded |= 1 << row
        ink.write(
          title, column: left + width + 1, row: top + row, .secondary, in: &region)
      }
    }
  }

  /// Marks the end of each line and writes the last value, or what replaces it, right of
  /// the plot; a dash on the lowest row stands for a value not yet there.
  private func drawLastValues(with ink: ChartInk, in region: inout RenderRegion) {
    var lastRow = rows - 1
    var lastValue: Double?
    for index in series.indices where width > 0 {
      guard let point = lastPoint(of: index), let end = drawnEnd(of: index) else {
        continue
      }
      lastRow = row(of: end.value)
      lastValue = point.value
      if !isArea {
        ink.write(
          mark(of: index, with: ink), column: left + end.column,
          row: top + lastRow, hue(of: index), in: &region)
      }
    }
    guard showsLast else {
      return
    }
    let column = left + width + 1
    if case .text(let text) = chart.lastValue {
      ink.write(
        text, column: column, row: top + lastRow, .primary, bold: true, in: &region)
    } else {
      ink.write(
        ChartNumber.text(
          lastValue ?? .nan, unit: chart.unit, digits: digits, in: ink.charset,
          wording: ink.wording),
        column: column,
        row: top + lastRow, .primary, bold: true, in: &region)
    }
  }

  /// The points the column `column` of the plot reads: those of the nearest column that has
  /// any, the right one of two as near.
  private func points(at column: Int) -> Range<Int> {
    var start = firstPoint(from: column)
    if start == pointCount
      || (start > 0
        && column - self.column(of: start - 1) < self.column(of: start) - column)
    {
      start -= 1
    }
    let nearest = self.column(of: start)
    return firstPoint(from: nearest)..<firstPoint(from: nearest + 1)
  }

  /// The first point at or right of `column`, or ``pointCount`` when every one is left of it.
  private func firstPoint(from column: Int) -> Int {
    var low = 0
    var high = pointCount
    while low < high {
      let middle = (low + high) / 2
      if self.column(of: middle) < column {
        low = middle + 1
      } else {
        high = middle
      }
    }
    return low
  }

  /// The value of the series at `entry` over `points`, the largest where there are several,
  /// with the point it is at.
  private func largest(
    of entry: Int, over points: Range<Int>
  ) -> (index: Int, value: Double)? {
    var largest: (index: Int, value: Double)?
    for index in points {
      if let value = point(index, of: entry)?.value, value.isFinite,
        value >= largest?.value ?? value
      {
        largest = (index, value)
      }
    }
    return largest
  }

  /// Draws the hairline of the reading of `part`, the marks on it, and the reading in the
  /// place of the labels.
  private func drawReading(
    at part: Int, with ink: ChartInk, values fills: [Double],
    in region: inout RenderRegion
  ) {
    let points = points(at: part)
    let x = column(of: points.lowerBound)
    drawHairline(column: x, with: ink, values: fills, in: &region)
    var read = points.lowerBound
    var values: [String] = []
    var help: String?
    for index in series.indices {
      let found = largest(of: index, over: points)
      if let found {
        read = found.index
        ink.write(
          mark(of: index, with: ink), column: left + x, row: top + row(of: found.value),
          hue(of: index), in: &region)
      }
      help = help ?? point(found?.index ?? points.lowerBound, of: index)?.help
      let value = ChartNumber.text(
        found?.value ?? .nan, unit: chart.unit, digits: digits, in: ink.charset,
        wording: ink.wording)
      values.append(
        isMulti ? "\(series[index].label ?? "") \(value)" : value)
    }
    guard let readingRow else {
      return
    }
    var label = chart.labels.indices.contains(read) ? chart.labels[read] : ""
    if chart.labels.isEmpty {
      label = point(read, of: 0)?.label ?? ""
    }
    var text = values.joined(separator: ink.separator)
    if !label.isEmpty {
      text = label + ink.separator + text
    }
    ink.writeReading(
      help ?? text, center: left + x, row: readingRow, width: size.columns,
      in: &region)
  }
}
