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
  /// into `dots`, which are written once every line is in them, or in ASCII its cells at
  /// once.
  private func drawStroke(
    _ points: [ChartValue], of index: Int, with ink: ChartInk, dots: inout DotGrid,
    in region: inout RenderRegion
  ) {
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

  /// Fills every area from the plot's lowest row, the one with the smallest value in front.
  ///
  /// A cell a front fill ends in shows the fill behind it as its background, where that one
  /// covers at least as much of the rest of the cell as it leaves bare. Where a cell cannot hold two
  /// fills, in ASCII or with several areas and no colour, the plot is filled in whole
  /// cells: each by a fill that covers half of it or more, and in the lowest row by any.
  /// A whole cell gives way to the mark lines of `marked`, a bit a row, and to the zero
  /// line.
  func drawFill(
    with ink: ChartInk, marked: UInt64, values: inout [Double],
    in region: inout RenderRegion
  ) {
    values.removeAll(keepingCapacity: true)
    values.append(contentsOf: repeatElement(.nan, count: series.count * width))
    for index in series.indices {
      walk(series[index].values, across: width) { column, value in
        values[index * width + column] = value
      }
    }
    let isWhole = ink.isASCII || (isMulti && ink.isMonochrome)
    let ramp = Ramp.eighths.steps(in: ink.charset)
    let zeroRow = zeroRow
    // A single area is soft, and its shade is derived once.
    let soft = isMulti || series.isEmpty ? nil : ink.soft(hue(of: 0))

    /// The eighths of the row `level` the series at `index` covers in `column`.
    func cover(_ index: Int, _ column: Int, _ level: Int) -> (
      eighths: Int, value: Double
    )? {
      let value = values[index * width + column]
      guard !value.isNaN else {
        return nil
      }
      let eighths = min(8, scale.eighths(of: value, rows: rows) - 8 * level)
      return eighths > 0 ? (eighths, value) : nil
    }

    for row in 0..<rows {
      let level = rows - 1 - row
      let least = isWhole && level > 0 ? 4 : 1
      for column in 0..<width {
        var front: (index: Int, eighths: Int, value: Double)?
        for index in series.indices {
          guard let cover = cover(index, column, level), cover.eighths >= least else {
            continue
          }
          if let front, (front.eighths, front.value) < cover {
            continue
          }
          front = (index, cover.eighths, cover.value)
        }
        guard let front else {
          continue
        }
        let x = left + column
        if isWhole || front.eighths == 8 {
          if marked & (1 << row) != 0 {
            continue
          }
          if row == zeroRow {
            ink.write(
              ink.isASCII ? "." : "┈", column: x, row: top + row,
              style: ink.over(hue(of: front.index), isSoft: !isMulti), in: &region)
          } else {
            ink.write(
              ink.partGlyph(at: front.index, otherwise: "█"), column: x, row: top + row,
              style: soft ?? ink.style(hue(of: front.index)), in: &region)
          }
          continue
        }
        var style = soft ?? ink.style(hue(of: front.index))
        var behind: (index: Int, eighths: Int)?
        for index in series.indices where isMulti {
          guard let eighths = cover(index, column, level)?.eighths,
            eighths > front.eighths, 2 * eighths >= 8 + front.eighths,
            eighths < behind?.eighths ?? 9
          else {
            continue
          }
          behind = (index, eighths)
        }
        if let behind {
          style.background = ink.style(hue(of: behind.index)).foreground
        }
        ink.write(
          ramp[front.eighths - 1].text, column: x, row: top + row, style: style,
          in: &region)
      }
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
  /// right, and the value it has there: in the column of a point the largest of the values
  /// that share it, and straight between two neighbours. A column whose points have no
  /// value breaks the line.
  private func walk(
    _ points: [ChartValue], across columns: Int, _ body: (Int, Double) -> Void
  ) {
    var previous: (column: Int, value: Double)?
    var column = 0
    var largest: Double?
    func pass() {
      guard let value = largest else {
        // No point of this column has a value, or none was in it yet.
        previous = nil
        return
      }
      if let previous {
        let rise = value - previous.value
        let span = Double(column - previous.column)
        for between in (previous.column + 1)..<column {
          let step = Double(between - previous.column)
          // Two values as far apart as numbers go have a rise past every number.
          body(
            between,
            rise.isFinite
              ? previous.value + rise / span * step
              : previous.value * (1 - step / span) + value * (step / span))
        }
      }
      body(column, value)
      previous = (column, value)
    }
    for index in 0..<pointCount where columns > 0 {
      let next = DotGrid.column(ofPoint: index, count: pointCount, in: columns)
      if index > 0 && next != column {
        pass()
        largest = nil
      }
      column = next
      if let value = finiteValue(at: index, of: points) {
        largest = max(value, largest ?? value)
      }
    }
    pass()
  }
}
