import CustomDump
import InlineSnapshotTesting
import SnapshotTesting
import Testing

@testable import TesseraWidgets

struct DotGridTests {
  @Test
  func `a missing value leaves the points on either side of it apart`() {
    var grid = DotGrid(columns: 5, rows: 2)
    grid.addLine([0, 2, nil, 5, 7], series: 0)

    assertInlineSnapshot(of: picture(grid), as: .lines) {
      """
         ⠠⠊
      ⡠⠂
      """
    }
  }

  @Test
  func `a point alone is one dot in the last dot column`() {
    var grid = DotGrid(columns: 10, rows: 1)

    expectNoDifference(grid.dotColumn(ofPoint: 0, count: 1), 19)

    grid.reset(columns: 3, rows: 2)
    grid.addLine([5], series: 0)

    assertInlineSnapshot(of: picture(grid), as: .lines) {
      """
        ⠠

      """
    }
  }

  @Test
  func `a height that is not a number is a missing value`() {
    var grid = DotGrid(columns: 5, rows: 2)
    grid.addLine([0, 2, .nan, 5, 7], series: 0)
    var missing = DotGrid(columns: 5, rows: 2)
    missing.addLine([0, 2, nil, 5, 7], series: 0)

    expectNoDifference(picture(grid), picture(missing))
  }

  @Test
  func `a grid with no cells takes a line and draws nothing`() {
    for size in [(columns: 0, rows: 4), (columns: 4, rows: 0), (columns: -1, rows: -1)] {
      var grid = DotGrid(columns: size.columns, rows: size.rows)
      grid.addLine([1], series: 0)
      grid.addLine([1, 2, 3], series: 0)

      expectNoDifference(picture(grid).filter { $0 != "\n" }, "")
    }
  }

  @Test
  func `the ends of the range and beyond stay on the plot's edge rows`() {
    var held = DotGrid(columns: 4, rows: 2)
    held.addLine([-10, 7, 20, 0], series: 0)
    var within = DotGrid(columns: 4, rows: 2)
    within.addLine([0, 7, 7, 0], series: 0)

    expectNoDifference(picture(held), picture(within))
    assertInlineSnapshot(of: picture(within), as: .lines) {
      """
      ⢀⠏⠉⡆
      ⡸  ⢸
      """
    }
  }

  @Test
  func `a flat line is one row of dots without holes`() {
    var grid = DotGrid(columns: 6, rows: 2)
    grid.addLine([3, 3, 3], series: 0)

    assertInlineSnapshot(of: picture(grid), as: .lines) {
      """

      ⠉⠉⠉⠉⠉⠉
      """
    }
  }

  @Test
  func `a step across the plot's height is filled in the later column`() {
    var grid = DotGrid(columns: 1, rows: 3)
    grid.addLine([0, 11], series: 0)

    assertInlineSnapshot(of: picture(grid), as: .lines) {
      """
      ⢸
      ⢸
      ⡸
      """
    }
  }

  @Test
  func `more points than dot columns share them out from the first`() {
    let grid = DotGrid(columns: 2, rows: 1)

    expectNoDifference(
      (0..<10).map { grid.dotColumn(ofPoint: $0, count: 10) },
      [0, 0, 0, 1, 1, 2, 2, 2, 3, 3]
    )
  }

  @Test
  func `points that share a dot column draw the largest value among them`() {
    // Four dot columns take 3, 2, 3 and 2 of the ten points: a spike, a column
    // with one value beside missing ones, a column with none, and a last pair.
    var grid = DotGrid(columns: 2, rows: 2)
    grid.addLine([1, 7, 2, .nan, 3, nil, .nan, nil, 5, 4], series: 0)
    var largest = DotGrid(columns: 2, rows: 2)
    largest.addLine([7, 3, nil, 5], series: 0)

    expectNoDifference(picture(grid), picture(largest))
  }

  @Test
  func `lines that cross keep the dots of both and take the later colour`() {
    var grid = DotGrid(columns: 4, rows: 1)
    grid.addLine([0, 3], series: 0)
    grid.addLine([3, 0], series: 1)

    assertInlineSnapshot(of: picture(grid), as: .lines) {
      """
      ⣉⠶⠶⣉
      """
    }
    expectNoDifference(
      (0..<4).map { grid.cell(column: $0, row: 0)?.series },
      [1, 1, 1, 1]
    )
  }

  @Test
  func `a cell only the earlier line passes keeps its colour`() {
    var grid = DotGrid(columns: 2, rows: 1)
    grid.addLine([0, 0], series: 0)
    grid.addLine([3], series: 1)

    expectNoDifference(grid.cell(column: 0, row: 0)?.series, 0)
    expectNoDifference(grid.cell(column: 1, row: 0)?.series, 1)
  }

  @Test
  func `a reset grid holds nothing of the frame before`() {
    var grid = DotGrid(columns: 4, rows: 2)
    grid.addLine([0, 7], series: 0)
    grid.reset(columns: 3, rows: 1)

    expectNoDifference(picture(grid), "")

    grid.addLine([0, 0], series: 0)
    expectNoDifference(picture(grid), "⣀⣀⣀")
  }

  /// The cells as text, a space where no line passes.
  private func picture(_ grid: DotGrid) -> String {
    (0..<grid.rows).map { row in
      var line = String(
        (0..<grid.columns).map { grid.cell(column: $0, row: row)?.glyph ?? " " }
      )
      while line.last == " " { line.removeLast() }
      return line
    }
    .joined(separator: "\n")
  }
}
