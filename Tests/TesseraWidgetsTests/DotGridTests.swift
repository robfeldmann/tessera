import CustomDump
import InlineSnapshotTesting
import SnapshotTesting
import Testing

@testable import TesseraWidgets

struct DotGridTests {
  @Test
  func `fourteen values are stroked as the drawing has them, row for row`() {
    let values: [Double] = [
      61, 78, 118, 105, 96, 127, 186, 114, 84, 70, 92, 130, 148, 142,
    ]
    var grid = DotGrid(columns: 49, rows: 7)
    stroke(values.map { $0 / 200 * 27 }, on: &grid)

    // The drawing's last cell is under the mark of the last value.
    assertInlineSnapshot(of: picture(grid, columns: 48), as: .lines) {
      """
                            ⡠⡀
                          ⡠⠊ ⠘⢄                   ⢀⣀⣀⡀
             ⢀⡀        ⢀⠤⠊     ⠣⡀             ⡠⠒⠒⠉⠁  ⠈
          ⢀⠤⠊⠁⠈⠉⠑⠒⠒⠢⠤⠔⠊⠁        ⠉⠒⠤⣀      ⢀⣀⠔⠉
      ⡠⠤⠒⠊⠁                         ⠉⠉⠒⠢⠒⠉⠁


      """
    }
  }

  @Test
  func `a missing value leaves the points on either side of it apart`() {
    var grid = DotGrid(columns: 5, rows: 2)
    stroke([0, 2, nil, 5, 7], on: &grid)

    assertInlineSnapshot(of: picture(grid), as: .lines) {
      """
         ⠠⠊
      ⡠⠂
      """
    }
  }

  @Test
  func `a single point is one dot at the left edge`() {
    var grid = DotGrid(columns: 3, rows: 2)
    stroke([5], on: &grid)

    assertInlineSnapshot(of: picture(grid), as: .lines) {
      """
      ⠄

      """
    }
  }

  @Test
  func `the ends of the range and beyond stay on the plot's edge rows`() {
    var held = DotGrid(columns: 4, rows: 2)
    stroke([-10, 7, 20, 0], on: &held)
    var within = DotGrid(columns: 4, rows: 2)
    stroke([0, 7, 7, 0], on: &within)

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
    stroke([3, 3, 3], on: &grid)

    assertInlineSnapshot(of: picture(grid), as: .lines) {
      """

      ⠉⠉⠉⠉⠉⠉
      """
    }
  }

  @Test
  func `a step across the plot's height is filled in the later column`() {
    var grid = DotGrid(columns: 1, rows: 3)
    grid.startLine(series: 0)
    grid.addPoint(dotColumn: 0, height: 0)
    grid.addPoint(dotColumn: 1, height: 11)

    assertInlineSnapshot(of: picture(grid), as: .lines) {
      """
      ⢸
      ⢸
      ⡸
      """
    }
  }

  @Test
  func `points that share a dot column keep the whole of a spike`() {
    var grid = DotGrid(columns: 1, rows: 2)
    grid.startLine(series: 0)
    for height in [0.0, 7, 0] {
      grid.addPoint(dotColumn: 0, height: height)
    }

    expectNoDifference(picture(grid), "⡇\n⡇")
  }

  @Test
  func `lines that cross keep the dots of both and take the later colour`() {
    var grid = DotGrid(columns: 4, rows: 1)
    stroke([0, 3], series: 0, on: &grid)
    stroke([3, 0], series: 1, on: &grid)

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
    stroke([0, 0], series: 0, on: &grid)
    grid.startLine(series: 1)
    grid.addPoint(dotColumn: 3, height: 3)

    expectNoDifference(grid.cell(column: 0, row: 0)?.series, 0)
    expectNoDifference(grid.cell(column: 1, row: 0)?.series, 1)
  }

  @Test
  func `a reset grid holds nothing of the frame before`() {
    var grid = DotGrid(columns: 4, rows: 2)
    stroke([0, 7], on: &grid)
    grid.reset(columns: 3, rows: 1)

    expectNoDifference(picture(grid), "")

    stroke([0, 0], on: &grid)
    expectNoDifference(picture(grid), "⣀⣀⣀")
  }

  /// The cells as text, a space where no line passes.
  private func picture(_ grid: DotGrid, columns: Int? = nil) -> String {
    (0..<grid.rows).map { row in
      var line = String(
        (0..<(columns ?? grid.columns)).map {
          grid.cell(column: $0, row: row)?.glyph ?? " "
        }
      )
      while line.last == " " { line.removeLast() }
      return line
    }
    .joined(separator: "\n")
  }

  private func stroke(_ heights: [Double?], series: UInt8 = 0, on grid: inout DotGrid) {
    grid.startLine(series: series)
    for (index, height) in heights.enumerated() {
      grid.addPoint(
        dotColumn: grid.dotColumn(ofPoint: index, count: heights.count),
        height: height
      )
    }
  }
}
