import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Where a donut stands: its total over one bar cut into the shares of its segments, and a
/// legend row for each of them.
struct ChartDonutPlan {
  private let chart: Chart
  private let charset: Charset
  private let segments: [ChartSegment]
  /// The columns of the bar and of the legend rows.
  private let extent: Int
  private let barRows: Int
  /// The largest value of a segment, which the others are measured against so that no sum
  /// of them overflows.
  private let largest: Double
  /// The sum of the positive values over ``largest``.
  private let sum: Double
  private(set) var size = TerminalSize(columns: 0, rows: 0)

  /// The row of the first legend row, under the total and the bar.
  private var legendRow: Int {
    1 + barRows
  }

  /// The total as written: the chart's own, else the sum of the segments.
  private var totalText: Spans {
    chart.total
      ?? Spans([
        TextSpan(ChartNumber.text(largest * sum, unit: chart.unit, in: charset))
      ])
  }

  init(_ chart: Chart, segments: [ChartSegment], width: Int?, charset: Charset) {
    self.chart = chart
    self.charset = charset
    self.segments = segments
    let extent = min(chart.widthCap, width ?? chart.widthCap)
    self.extent = extent
    self.barRows = chart.size == .lg ? 2 : 1
    var largest = 0.0
    for segment in segments where segment.value.isFinite && segment.value > largest {
      largest = segment.value
    }
    self.largest = largest
    var sum = 0.0
    for segment in segments where segment.value.isFinite && segment.value > 0 {
      sum += segment.value / largest
    }
    self.sum = sum

    var columns = max(extent, ChartInk.width(of: totalText, in: charset))
    if let caption = chart.caption {
      columns = max(
        columns,
        ChartInk.width(of: totalText, in: charset) + 2
          + ChartInk.width(of: caption, in: charset))
    }
    if let summary = chart.summary {
      columns = max(columns, ChartInk.width(of: summary, in: charset))
    }
    size = TerminalSize(
      columns: max(min(columns, width ?? columns), 0),
      rows: 1 + barRows + segments.count + (chart.summary == nil ? 0 : 1))
  }

  /// The segment whose part of the bar, or whose legend row, is at `position`.
  func part(at position: TerminalPosition) -> Int? {
    if segments.indices.contains(position.row - legendRow) {
      return position.column < extent ? position.row - legendRow : nil
    }
    guard position.row >= 1, position.row < legendRow else {
      return nil
    }
    var part: Int?
    forEachShare { index, start, end in
      if position.column >= start && position.column < end {
        part = index
      }
    }
    return part
  }

  func draw(reading part: Int?, with ink: ChartInk, in region: inout RenderRegion) {
    // The data may have lost the segment under the pointer since it got there.
    let part = part.flatMap { segments.indices.contains($0) ? $0 : nil }
    let total = totalText
    ink.write(total, column: 0, row: 0, .primary, bold: true, in: &region)
    if let caption = chart.caption {
      ink.write(
        caption, column: ChartInk.width(of: total, in: ink.charset) + 2, row: 0,
        .secondary, in: &region)
    }
    if sum > 0 {
      forEachShare { index, start, end in
        fill(
          ink.partGlyph(at: index, otherwise: "█"), columns: start..<end,
          hue(of: index), with: ink, in: &region)
      }
    } else {
      fill(
        ink.isASCII ? "." : "░", columns: 0..<extent, .border, with: ink, in: &region)
    }
    drawLegend(reading: part, with: ink, in: &region)
    if let summary = chart.summary {
      ink.write(
        summary, column: 0, row: legendRow + segments.count, .secondary, in: &region)
    }
  }

  private func hue(of index: Int) -> StyleRole {
    chart.hue(at: index, token: segments[index].token)
  }

  private func fill(
    _ glyph: String, columns: Range<Int>, _ role: StyleRole, with ink: ChartInk,
    in region: inout RenderRegion
  ) {
    let text = String(repeating: glyph, count: columns.count)
    for row in 1..<legendRow {
      ink.write(text, column: columns.lowerBound, row: row, role, in: &region)
    }
  }

  /// Calls `body` with each segment that takes columns of the bar, and the columns.
  private func forEachShare(_ body: (_ index: Int, _ start: Int, _ end: Int) -> Void) {
    var before = 0.0
    for (index, segment) in segments.enumerated()
    where segment.value.isFinite && segment.value > 0 {
      let start = Int((Double(extent) * (before / sum)).rounded())
      before += segment.value / largest
      let end = Int((Double(extent) * (before / sum)).rounded())
      if start < end {
        body(index, start, end)
      }
    }
  }

  private func drawLegend(
    reading part: Int?, with ink: ChartInk, in region: inout RenderRegion
  ) {
    let values = segments.map {
      ChartNumber.text($0.value, unit: chart.unit, in: ink.charset)
    }
    var valueWidth = 0
    for value in values {
      valueWidth = max(valueWidth, cellWidth(of: value))
    }
    // The mark and its blank, the label and its blank, the value, and two blanks before
    // four columns of share.
    let labelWidth = max(extent - valueWidth - 9, 0)
    for (index, segment) in segments.enumerated() {
      let row = legendRow + index
      let isRead = part == index
      let role: StyleRole = part == nil || isRead ? .primary : .secondary
      ink.write(
        ink.partGlyph(at: index, otherwise: "■"), column: 0, row: row, hue(of: index),
        in: &region)
      if isRead, let title = segment.title {
        ink.write(
          cut(title, to: extent - 2, with: ink), column: 2, row: row, role, bold: true,
          in: &region)
        continue
      }
      let label = cut(segment.label ?? "", to: labelWidth, with: ink)
      var share = "0%"
      if segment.value.isFinite && segment.value > 0 {
        share = ChartNumber.share(segment.value / largest, of: sum)
      }
      let text =
        label + String(repeating: " ", count: max(labelWidth - cellWidth(of: label), 0))
        + " "
        + String(
          repeating: " ", count: max(valueWidth - cellWidth(of: values[index]), 0))
        + values[index] + String(repeating: " ", count: max(6 - share.count, 2))
      ink.write(text, column: 2, row: row, role, bold: isRead, in: &region)
      ink.write(
        share, column: 2 + cellWidth(of: text), row: row, .secondary, bold: isRead,
        in: &region)
    }
  }

  /// `label`, or its start and the mark of what was cut where it is over `width` columns.
  private func cut(_ label: String, to width: Int, with ink: ChartInk) -> String {
    guard cellWidth(of: label) > width else {
      return label
    }
    guard width > 0 else {
      return ""
    }
    var kept = ""
    var used = 0
    for character in label {
      let next = cellWidth(of: String(character))
      guard used + next < width else {
        break
      }
      kept.append(character)
      used += next
    }
    return kept + (ink.isASCII ? "~" : "…")
  }
}
