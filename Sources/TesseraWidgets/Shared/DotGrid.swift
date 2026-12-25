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

  /// Calls `body` with each of `columns` columns a line through `heights` passes, left to
  /// right, and the height it has there: in the column of a point the largest of the
  /// heights that share it, and straight between two neighbours. A height that is `nil` or
  /// not a number counts for nothing, and a column whose points have no height breaks the
  /// line, so that no column given before it is beside one given after it.
  package static func walk(
    _ heights: some Collection<Double?>, across columns: Int,
    _ body: (_ column: Int, _ height: Double) -> Void
  ) {
    guard columns > 0 else {
      return
    }
    let count = heights.count
    var previous: (column: Int, height: Double)?
    var current = 0
    var largest: Double?
    func pass() {
      guard let height = largest else {
        // No point of this column has a height, or none was in it yet.
        previous = nil
        return
      }
      if let previous {
        let rise = height - previous.height
        let span = Double(current - previous.column)
        for between in (previous.column + 1)..<current {
          let step = Double(between - previous.column)
          // Two heights as far apart as numbers go have a rise past every number.
          body(
            between,
            rise.isFinite
              ? previous.height + rise / span * step
              : previous.height * (1 - step / span) + height * (step / span))
        }
      }
      body(current, height)
      previous = (current, height)
    }
    for (index, height) in heights.enumerated() {
      let next = column(ofPoint: index, count: count, in: columns)
      if index > 0 && next != current {
        pass()
        largest = nil
      }
      current = next
      if let height, !height.isNaN {
        largest = largest.map { max($0, height) } ?? height
      }
    }
    pass()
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
    let highest = Double(dotRows - 1)
    let held = heights.lazy.map { height in
      height.flatMap { $0.isNaN ? nil : min(max($0, 0), highest) }
    }
    // The dot set last and its column, from which the next step is filled.
    var last: (column: Int, dot: Int)?
    Self.walk(held, across: dotColumns) { column, height in
      let dot = Int(height.rounded())
      if let last, last.column == column - 1 {
        fill(dotColumn: column, from: last.dot, to: dot, series: series)
      } else {
        set(dotColumn: column, height: dot, series: series)
      }
      last = (column, dot)
    }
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
