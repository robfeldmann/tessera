/// Lines drawn in the braille dots of a plot: `columns` by `rows` cells hold
/// ``dotColumns`` by ``dotRows`` dots, two across and four down in each cell.
///
/// A line is drawn point by point, left to right. Between two points the height
/// runs straight and is rounded in each dot column, and where it steps by more
/// than one dot the later column is filled, so a line has no holes. A cell
/// keeps the dots of every line through it and belongs to the series that drew
/// there last.
///
/// The cells are one buffer, which ``reset(columns:rows:)`` reuses for the next
/// frame.
package struct DotGrid: Sendable {
  private struct Cell {
    /// The dots, as the low byte of the braille code point.
    var dots: UInt8 = 0
    var series: UInt8 = 0
  }

  /// Where the line being drawn has got to.
  private struct Pen {
    var column: Int
    /// The height as given, which the next segment starts from.
    var height: Double
    /// The dot set last, which the next step is filled from.
    var dot: Int
  }

  /// The width of the plot, in cells.
  package private(set) var columns = 0
  /// The height of the plot, in cells.
  package private(set) var rows = 0

  private var cells: [Cell] = []
  private var pen: Pen?
  private var series: UInt8 = 0

  /// The width of the plot, in dots.
  package var dotColumns: Int { columns * 2 }

  /// The height of the plot, in dots.
  package var dotRows: Int { rows * 4 }

  /// A grid with no cells, to be sized by ``reset(columns:rows:)``.
  package init() {}

  /// An empty grid of `columns` by `rows` cells.
  package init(columns: Int, rows: Int) {
    reset(columns: columns, rows: rows)
  }

  /// Clears every dot and sizes the grid to `columns` by `rows` cells, keeping
  /// the buffer.
  package mutating func reset(columns: Int, rows: Int) {
    self.columns = max(columns, 0)
    self.rows = max(rows, 0)
    pen = nil
    series = 0
    cells.removeAll(keepingCapacity: true)
    cells.append(contentsOf: repeatElement(Cell(), count: self.columns * self.rows))
  }

  /// The dot column of point `index` of `count`: the first is at the left edge
  /// and the last at the right one. A single point is at the left edge.
  package func dotColumn(ofPoint index: Int, count: Int) -> Int {
    guard count > 1 else {
      return 0
    }
    return Int((Double(index * (dotColumns - 1)) / Double(count - 1)).rounded())
  }

  /// Ends the line being drawn and starts one for `series`.
  package mutating func startLine(series: UInt8) {
    pen = nil
    self.series = series
  }

  /// Draws the line on to `dotColumn`, at `height` dots above the bottom row.
  ///
  /// A height outside the plot is held at its edge. A `nil` height is a missing
  /// value: nothing joins the points on either side of it.
  ///
  /// - Precondition: `dotColumn` is inside the grid and not left of the line's
  ///   last point.
  package mutating func addPoint(dotColumn: Int, height: Double?) {
    guard let height, rows > 0 else {
      pen = nil
      return
    }
    precondition(dotColumn >= 0 && dotColumn < dotColumns, "dot column outside the grid")
    let top = Double(dotRows - 1)
    let held = min(max(height, 0), top)
    let target = Int(held.rounded())
    guard var pen else {
      set(dotColumn: dotColumn, height: target)
      self.pen = Pen(column: dotColumn, height: held, dot: target)
      return
    }
    precondition(dotColumn >= pen.column, "a line runs left to right")
    if dotColumn == pen.column {
      fill(dotColumn: dotColumn, from: pen.dot, to: target)
      pen.dot = target
    } else {
      let slope = (held - pen.height) / Double(dotColumn - pen.column)
      for column in (pen.column + 1)...dotColumn {
        let dot =
          column == dotColumn
          ? target
          : Int((pen.height + slope * Double(column - pen.column)).rounded())
        fill(dotColumn: column, from: pen.dot, to: dot)
        pen.dot = dot
      }
    }
    pen.column = dotColumn
    pen.height = held
    self.pen = pen
  }

  /// The braille character of the cell at `column` and `row`, row 0 at the top,
  /// and the series whose colour it takes; `nil` where no line passes.
  package func cell(column: Int, row: Int) -> (glyph: Character, series: UInt8)? {
    let cell = cells[row * columns + column]
    guard cell.dots != 0, let scalar = Unicode.Scalar(0x2800 + UInt32(cell.dots)) else {
      return nil
    }
    return (Character(scalar), cell.series)
  }

  /// Sets the dots of one column from the one beside `previous` to `dot`.
  private mutating func fill(dotColumn: Int, from previous: Int, to dot: Int) {
    guard abs(dot - previous) > 1 else {
      set(dotColumn: dotColumn, height: dot)
      return
    }
    let first = dot > previous ? previous + 1 : dot
    let last = dot > previous ? dot : previous - 1
    for height in first...last {
      set(dotColumn: dotColumn, height: height)
    }
  }

  private mutating func set(dotColumn: Int, height: Int) {
    let fromTop = dotRows - 1 - height
    let index = (fromTop / 4) * columns + dotColumn / 2
    // Braille numbers dots 1 to 3 down each column, then the fourth row's two.
    let line = fromTop % 4
    let right = dotColumn % 2
    let bit = line < 3 ? line + 3 * right : 6 + right
    cells[index].dots |= 1 << bit
    cells[index].series = series
  }
}
