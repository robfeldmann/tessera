/// Lines drawn in the braille dots of a plot: `columns` by `rows` cells hold
/// ``dotColumns`` by ``dotRows`` dots, two across and four down in each cell.
///
/// A line is drawn whole, left to right: each point is in the dot column
/// ``dotColumn(ofPoint:count:)`` gives, and a column that holds several points
/// takes the largest of them. Between two columns the height runs straight and
/// is rounded in each dot column, and where it steps by more than one dot the
/// later column is filled, so a line has no holes. A cell keeps the dots of
/// every line through it and belongs to the series that drew there last.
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

  /// The column of point `index` of `count` among `columns`, by the rule of
  /// ``dotColumn(ofPoint:count:)``, for what is placed in whole cells.
  package static func column(ofPoint index: Int, count: Int, in columns: Int) -> Int {
    if count > columns {
      return index * columns / count
    }
    guard count > 1 else {
      return columns - 1
    }
    return Int((Double(index * (columns - 1)) / Double(count - 1)).rounded())
  }

  /// Clears every dot and sizes the grid to `columns` by `rows` cells, keeping
  /// the buffer.
  package mutating func reset(columns: Int, rows: Int) {
    self.columns = max(columns, 0)
    self.rows = max(rows, 0)
    cells.removeAll(keepingCapacity: true)
    cells.append(contentsOf: repeatElement(Cell(), count: self.columns * self.rows))
  }

  /// The dot column of point `index` of `count`.
  ///
  /// Up to one point a dot column, the first point is at the left edge, the last
  /// at the right one, and a point alone is at the right one. Beyond that, the
  /// points are shared out in order, as many to each column as to any other or
  /// one more.
  package func dotColumn(ofPoint index: Int, count: Int) -> Int {
    Self.column(ofPoint: index, count: count, in: dotColumns)
  }

  /// Draws the line of `series` through its points, one height each, in dots
  /// above the bottom row.
  ///
  /// A height outside the plot is held at its edge. A `nil` height, or one that
  /// is not a number, is a missing value: it counts for nothing among the points
  /// of its dot column, and nothing joins the columns on either side of one that
  /// has no value at all.
  package mutating func addLine(_ heights: some Collection<Double?>, series: UInt8) {
    guard !cells.isEmpty else {
      return
    }
    let count = heights.count
    var pen: Pen?
    var column = 0
    var largest: Double?
    for (index, height) in heights.enumerated() {
      let next = dotColumn(ofPoint: index, count: count)
      if next != column {
        draw(&pen, to: column, height: largest, series: series)
        column = next
        largest = nil
      }
      if let height, !height.isNaN {
        largest = largest.map { max($0, height) } ?? height
      }
    }
    draw(&pen, to: column, height: largest, series: series)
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

  /// Draws `pen`'s line on to `dotColumn`, at `height`; a `nil` height lifts the
  /// pen.
  private mutating func draw(
    _ pen: inout Pen?, to dotColumn: Int, height: Double?, series: UInt8
  ) {
    guard let height else {
      pen = nil
      return
    }
    let held = min(max(height, 0), Double(dotRows - 1))
    let target = Int(held.rounded())
    if var last = pen {
      let slope = (held - last.height) / Double(dotColumn - last.column)
      for column in (last.column + 1)...dotColumn {
        let dot =
          column == dotColumn
          ? target
          : Int((last.height + slope * Double(column - last.column)).rounded())
        fill(dotColumn: column, from: last.dot, to: dot, series: series)
        last.dot = dot
      }
    } else {
      set(dotColumn: dotColumn, height: target, series: series)
    }
    pen = Pen(column: dotColumn, height: held, dot: target)
  }

  /// Sets the dots of one column from the one beside `previous` to `dot`.
  private mutating func fill(
    dotColumn: Int, from previous: Int, to dot: Int, series: UInt8
  ) {
    guard abs(dot - previous) > 1 else {
      set(dotColumn: dotColumn, height: dot, series: series)
      return
    }
    let first = dot > previous ? previous + 1 : dot
    let last = dot > previous ? dot : previous - 1
    for height in first...last {
      set(dotColumn: dotColumn, height: height, series: series)
    }
  }

  private mutating func set(dotColumn: Int, height: Int, series: UInt8) {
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
