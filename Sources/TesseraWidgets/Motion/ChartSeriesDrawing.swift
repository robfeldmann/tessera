import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a plot builds its cells in, kept from frame to frame so that drawing allocates
/// nothing for them.
struct ChartScratch {
  /// The dots of the lines.
  var dots = DotGrid()
  /// The value of each series of an area in each column of the plot, by series and then
  /// column; not a number where it has none.
  var values: [Double] = []
}

// MARK: - Lines

extension ChartPlotPlan {
  /// The least columns between two marks on one of several lines.
  private static var markSpacing: Int { 4 }

  /// Draws every line, the later over the earlier, then the marks on its points: on a value
  /// with none beside it, which would otherwise be a single dot; and, where neither colour
  /// nor dots tell several lines apart, at intervals along each.
  func drawLines(
    with ink: ChartInk, dots: inout DotGrid, in region: inout RenderRegion
  ) {
    if isBraille {
      dots.reset(columns: width, rows: rows)
    }
    for index in series.indices {
      drawStroke(series[index].values, of: index, with: ink, dots: &dots, in: &region)
    }
    if isBraille {
      for row in 0..<rows {
        for column in 0..<width {
          if let cell = dots.cell(column: column, row: row) {
            ink.write(
              String(cell.glyph), column: left + column, row: top + row,
              hue(of: Int(cell.series)), in: &region)
          }
        }
      }
    }
    for index in series.indices where width > 0 {
      drawLoneMarks(of: index, with: ink, in: &region)
      if isMulti && (ink.isASCII || ink.isMonochrome) {
        drawSpacedMarks(of: index, with: ink, in: &region)
      }
    }
  }

  /// Draws the stroke through `points`, the line of the series at `index`: its braille dots
  /// into `dots`, which are written once every line is in them, or its cells at once where
  /// it has corners or is in ASCII.
  private func drawStroke(
    _ points: [ChartValue], of index: Int, with ink: ChartInk, dots: inout DotGrid,
    in region: inout RenderRegion
  ) {
    if isJoined {
      drawCorners(points, of: index, with: ink, in: &region)
      return
    }
    guard isBraille else {
      let style = ink.style(hue(of: index))
      var last: (column: Int, row: Int)?
      walk(points, across: width) { column, value in
        // One height a column: `_` in the lower half of its row and `-` in the upper.
        let height = scale.quarters(of: value, rows: rows)
        let row = rows - 1 - height / 4
        if let last, last.column == column - 1, abs(row - last.row) > 1 {
          for between in (min(row, last.row) + 1)..<max(row, last.row) {
            ink.write(
              "|", column: left + column, row: top + between, style: style, in: &region)
          }
        }
        ink.write(
          height % 4 < 2 ? "_" : "-", column: left + column, row: top + row, style: style,
          in: &region)
        last = (column, row)
      }
      return
    }
    let highest = 4 * rows - 1
    dots.addLine(
      (0..<pointCount).lazy.map { point in
        finiteValue(at: point, of: points).map { scale.height(of: $0, highest: highest) }
      }, series: UInt8(truncatingIfNeeded: index))
  }

  /// Draws the line through `points` one row high: level in a column, and where its row
  /// changes, turning in the later column.
  private func drawCorners(
    _ points: [ChartValue], of index: Int, with ink: ChartInk,
    in region: inout RenderRegion
  ) {
    let style = ink.style(hue(of: index))
    var last: (column: Int, row: Int)?
    walk(points, across: width) { column, value in
      let row = lineRow(of: value)
      let x = left + column
      var glyph = "─"
      if let last, last.column == column - 1, row != last.row {
        let isRise = row < last.row
        ink.write(
          isRise ? "╯" : "╮", column: x, row: top + last.row, style: style, in: &region)
        for between in (min(row, last.row) + 1)..<max(row, last.row) {
          ink.write("│", column: x, row: top + between, style: style, in: &region)
        }
        glyph = isRise ? "╭" : "╰"
      }
      ink.write(glyph, column: x, row: top + row, style: style, in: &region)
      last = (column, row)
    }
  }

  private func drawLoneMarks(
    of index: Int, with ink: ChartInk, in region: inout RenderRegion
  ) {
    var last: (column: Int, value: Double)?
    var isJoined = false
    func markLast() {
      guard let last, !isJoined else {
        return
      }
      drawMark(
        of: index, column: isBraille ? last.column / 2 : last.column, value: last.value,
        with: ink, in: &region)
    }
    walk(series[index].values, across: strokeColumns) { column, value in
      if let last, last.column == column - 1 {
        isJoined = true
      } else {
        markLast()
        isJoined = false
      }
      last = (column, value)
    }
    markLast()
  }

  /// Marks the line of the series at `index` every few columns back from its last point,
  /// each mark on the largest value of its column.
  private func drawSpacedMarks(
    of index: Int, with ink: ChartInk, in region: inout RenderRegion
  ) {
    guard let end = lastPoint(of: index) else {
      return
    }
    let points = series[index].values
    var marked = column(of: end.index)
    var current = marked
    var largest: Double?
    func markCurrent() {
      guard current <= marked - Self.markSpacing, let largest else {
        return
      }
      drawMark(of: index, column: current, value: largest, with: ink, in: &region)
      marked = current
    }
    for point in (0..<end.index).reversed() {
      let column = column(of: point)
      if column != current {
        markCurrent()
        current = column
        largest = nil
      }
      if let value = finiteValue(at: point, of: points) {
        largest = max(value, largest ?? value)
      }
    }
    markCurrent()
  }

  private func drawMark(
    of index: Int, column: Int, value: Double, with ink: ChartInk,
    in region: inout RenderRegion
  ) {
    ink.write(
      mark(of: index, with: ink), column: left + column, row: top + row(of: value),
      hue(of: index), in: &region)
  }
}

// MARK: - Areas

extension ChartPlotPlan {
  /// The row of the plot the middle grid line stands in when it is at zero, through the
  /// fill of an area.
  private var zeroRow: Int? {
    guard scale.min < 0, scale.max > 0, gridRows.count > 2 else {
      return nil
    }
    return rows - 1 - scale.quarters(of: 0, rows: rows) / 4
  }

  /// Whether an area is filled in whole cells: in ASCII, and with several areas and no
  /// colour.
  private func fillsWholeCells(with ink: ChartInk) -> Bool {
    ink.isASCII || (isMulti && ink.isMonochrome)
  }

  /// The eighths of the row `level`, counted from the bottom, that the area at `index`
  /// covers in `column`, with its value there.
  private func cover(
    _ index: Int, column: Int, level: Int, values: [Double]
  ) -> (eighths: Int, value: Double)? {
    let value = values[index * width + column]
    guard !value.isNaN else {
      return nil
    }
    let eighths = min(8, scale.eighths(of: value, rows: rows) - 8 * level)
    return eighths > 0 ? (eighths, value) : nil
  }

  /// What a cell of the areas shows: the fill in front, the one with the smallest value of
  /// those that draw there, and the eighths of the cell it covers.
  ///
  /// A cell a front fill ends in shows the fill behind it as its background, where that one
  /// covers at least as much of the rest of the cell as it leaves bare. Where a cell cannot
  /// hold two fills, the plot is filled in whole cells: each by a fill that covers half of
  /// it or more, and in the lowest row by any.
  private func fill(
    column: Int, level: Int, isWhole: Bool, values: [Double]
  ) -> (front: Int, eighths: Int, behind: Int?)? {
    let least = isWhole && level > 0 ? 4 : 1
    var front: (index: Int, eighths: Int, value: Double)?
    for index in series.indices {
      guard let cover = cover(index, column: column, level: level, values: values),
        cover.eighths >= least
      else {
        continue
      }
      if let front, (front.eighths, front.value) < cover {
        continue
      }
      front = (index, cover.eighths, cover.value)
    }
    guard let front else {
      return nil
    }
    if isWhole || front.eighths == 8 {
      return (front.index, 8, nil)
    }
    var behind: (index: Int, eighths: Int)?
    for index in series.indices where isMulti {
      guard
        let eighths = cover(index, column: column, level: level, values: values)?.eighths,
        eighths > front.eighths, 2 * eighths >= 8 + front.eighths,
        eighths < behind?.eighths ?? 9
      else {
        continue
      }
      behind = (index, eighths)
    }
    return (front.index, front.eighths, behind?.index)
  }

  /// The rule across the fill on the row `row` of the plot: the last mark line on it, else
  /// the zero line.
  private func rule(
    onRow row: Int, with ink: ChartInk, zeroRow: Int?
  ) -> (glyph: String, ink: StyleRole)? {
    let mark = chart.marks.last { $0.value.isFinite && lineRow(of: $0.value) == row }
    if let mark {
      return (ink.markGlyph, mark.role)
    }
    return row == zeroRow ? (ink.gridGlyph, .border) : nil
  }

  /// Fills every area from the plot's lowest row, the one with the smallest value in front.
  ///
  /// Across a whole cell the mark lines and the zero line keep the fill behind them, so
  /// that an area stays one shape. Over a textured fill they take every second cell and
  /// leave the fill's glyph in the others, so that each area keeps its texture.
  func drawFill(
    with ink: ChartInk, values: inout [Double], in region: inout RenderRegion
  ) {
    values.removeAll(keepingCapacity: true)
    values.append(contentsOf: repeatElement(.nan, count: series.count * width))
    for index in series.indices {
      walk(series[index].values, across: width) { column, value in
        values[index * width + column] = value
      }
    }
    let isWhole = fillsWholeCells(with: ink)
    let ramp = Ramp.eighths.steps(in: ink.charset)
    let zeroRow = zeroRow
    // A single area is soft, and its shade is derived once.
    let soft = isMulti || series.isEmpty ? nil : ink.soft(hue(of: 0))

    for row in 0..<rows {
      let rule = rule(onRow: row, with: ink, zeroRow: zeroRow)
      let softRuled =
        soft == nil
        ? nil : rule.map { ink.across(hue(of: 0), isSoft: true, ink: $0.ink) }
      for column in 0..<width {
        guard
          let cell = fill(
            column: column, level: rows - 1 - row, isWhole: isWhole, values: values)
        else {
          continue
        }
        let x = left + column
        if cell.eighths == 8 {
          let isTextured = ink.isTextured(partAt: cell.front)
          if let rule, !isTextured || column.isMultiple(of: 2) {
            ink.write(
              rule.glyph, column: x, row: top + row,
              style: isTextured
                ? ink.style(rule.ink)
                : softRuled
                  ?? ink.across(hue(of: cell.front), isSoft: false, ink: rule.ink),
              in: &region)
          } else {
            ink.write(
              ink.partGlyph(at: cell.front, otherwise: "█"), column: x, row: top + row,
              style: soft ?? ink.style(hue(of: cell.front)), in: &region)
          }
          continue
        }
        var style = soft ?? ink.style(hue(of: cell.front))
        if let behind = cell.behind {
          style.background = ink.style(hue(of: behind)).foreground
        }
        ink.write(
          ramp[cell.eighths - 1].text, column: x, row: top + row, style: style,
          in: &region)
      }
    }
  }

  /// Draws the hairline of a reading down the column `column` of the plot. Across a cell an
  /// area covers, it keeps the fill behind it, and over a textured fill it takes every
  /// second row.
  func drawHairline(
    column: Int, with ink: ChartInk, values: [Double], in region: inout RenderRegion
  ) {
    let isWhole = fillsWholeCells(with: ink)
    for row in 0..<rows {
      var style = ink.style(.secondary)
      if isArea,
        let cell = fill(
          column: column, level: rows - 1 - row, isWhole: isWhole, values: values),
        let covering = cell.eighths == 8 ? cell.front : cell.behind
      {
        if !ink.isTextured(partAt: covering) {
          style = ink.across(hue(of: covering), isSoft: !isMulti, ink: .secondary)
        } else if !row.isMultiple(of: 2) {
          continue
        }
      }
      ink.write(
        ink.isASCII ? "|" : "│", column: left + column, row: top + row, style: style,
        in: &region)
    }
  }
}

// MARK: - Columns

extension ChartPlotPlan {
  /// Where the line of the series at `index` ends as it is drawn: the column of the plot of
  /// its last point, and the largest value of the points that share that point's column.
  func drawnEnd(of index: Int) -> (column: Int, value: Double)? {
    guard let last = lastPoint(of: index) else {
      return nil
    }
    let column = DotGrid.column(ofPoint: last.index, count: pointCount, in: strokeColumns)
    var largest = last.value
    for point in (0..<last.index).reversed() {
      guard
        DotGrid.column(ofPoint: point, count: pointCount, in: strokeColumns) == column
      else {
        break
      }
      largest = max(largest, finiteValue(at: point, of: series[index].values) ?? largest)
    }
    return (isBraille ? column / 2 : column, largest)
  }

  /// The value of the point at `index` of `points`, when it has one.
  private func finiteValue(at index: Int, of points: [ChartValue]) -> Double? {
    guard points.indices.contains(index), let value = points[index].value, value.isFinite
    else {
      return nil
    }
    return value
  }

  /// Calls `body` with each of `columns` columns the line through `points` passes, left to
  /// right, and the value it has there, by the rule of ``DotGrid/walk(_:across:_:)``.
  private func walk(
    _ points: [ChartValue], across columns: Int, _ body: (Int, Double) -> Void
  ) {
    DotGrid.walk(
      (0..<pointCount).lazy.map { finiteValue(at: $0, of: points) }, across: columns, body
    )
  }
}
