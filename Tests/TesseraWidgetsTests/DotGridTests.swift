import CustomDump
import InlineSnapshotTesting
import SnapshotTesting
import Testing

@testable import TesseraWidgets

struct DotGridTests {
  /// The values of the chart page's "Crossing lines and a missing value".
  private static let latency: [Double?] = [
    62, 80, 118, 104, 96, 128, 188, 112, 84, 70, 92, 130, 148, 142,
  ]
  private static let read: [Double?] = [
    40, 66, 98, 120, nil, 110, 96, 84, 70, 58, 64, 82, 96, 104,
  ]
  private static let write: [Double?] = [
    150, 132, 112, 92, 84, 78, 88, 104, 128, 140, 122, 100, 84, 72,
  ]

  @Test
  func `one line of fourteen values is drawn as the chart page has it at 80 columns`() {
    assertInlineSnapshot(
      of: plot(columns: 69, scale: 200, lines: [("●", Self.latency)]),
      as: .lines
    ) {
      """
      ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⢀⠤⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                                  ⡠⠔⠁  ⠑⢄                           ⢀⣀⣀⣀⡀
                ⢀⣀            ⢀⣀⠤⠊       ⠑⢄                   ⣀⠤⠒⠒⠉⠉⠁   ⠈⠉●
      ┈┈┈┈┈┈⢀⡠⠔⠊⠁┈⠉⠉⠉⠒⠒⠒⠒⠤⠤⠤⠒⠉⠁┈┈┈┈┈┈┈┈┈┈┈┈⠉⠒⠢⢄⣀┈┈┈┈┈┈┈┈┈⣀⣀⠤⠒⠉┈┈┈┈┈┈┈┈┈┈┈┈┈
      ⡠⠤⠤⠒⠒⠉⠁                                   ⠉⠉⠑⠒⠒⠢⠒⠊⠉

      ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
      """
    }
  }

  @Test
  func `one line of fourteen values is drawn as the chart page has it at 40 columns`() {
    assertInlineSnapshot(
      of: plot(columns: 29, scale: 200, lines: [("●", Self.latency)]),
      as: .lines
    ) {
      """
      ┈┈┈┈┈┈┈┈┈┈┈┈┈⣄┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
                  ⡜⠈⢆           ⢀⣀
          ⢀     ⢀⠜  ⠈⢆       ⢀⠖⠉⠁ ●
      ┈┈⢀⠔⠁⠉⠑⠒⠤⠔⠁┈┈┈┈⠈⠢⡀┈┈┈⢀⡰⠁┈┈┈┈┈
      ⡠⠒⠁              ⠈⠑⠢⠊⠁

      ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
      """
    }
  }

  @Test
  func `crossing lines with a missing value are drawn as the chart page has them at 80`()
  {
    assertInlineSnapshot(
      of: plot(columns: 73, scale: 150, lines: [("●", Self.read), ("■", Self.write)]),
      as: .lines
    ) {
      """
      ⠉⠒⠒⠤⢄⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⣀⡠⠤⠤⢄⣀⡀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
            ⠉⠑⠒⠤⢄⣀⡀ ⣀⠤⠔           ⣀           ⣀⡠⠤⠒⠉⠉       ⠈⠉⠑⠒⠤⢄⡀
               ⣀⠤⠒⠊⠉⠒⠢⠤⣀⣀⣀⣀        ⠉⠉⠒⢒⣢⣤⢤⣤⣒⡒⠉                   ⠈⠉⠒⠢⢤⣄⣠⡤⠤⠒⠒⠒⠒●
      ┈┈┈┈┈⢀⡠⠔⠊┈┈┈┈┈┈┈┈┈┈┈┈⠉⠉⠉⠉⠉⠒⠒⠒⠊⠉⠉⠁┈┈┈┈┈⠈⠉⠑⠒⠒⠤⠤⣀⣀⡀┈┈┈┈┈┈┈┈⣀⣀⠤⠔⠒⠊⠉⠁┈┈⠈⠉⠉⠒⠒⠢■
      ⢀⣀⠤⠒⠉⠁                                         ⠈⠉⠉⠊⠉⠉⠉⠉⠉
      ⠁
      ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
      """
    }
  }

  @Test
  func `crossing lines with a missing value are drawn as the chart page has them at 40`()
  {
    assertInlineSnapshot(
      of: plot(columns: 33, scale: 150, lines: [("●", Self.read), ("■", Self.write)]),
      as: .lines
    ) {
      """
      ⠑⠢⣀┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈⣀⠤⢄┈┈┈┈┈┈┈┈┈
         ⠑⠢⡀⢀⠔    ⢀     ⣀⠔⠉   ⠉⠢⣀
          ⢀⠞⠑⠤⣀⡀   ⠉⠒⣤⣔⡊         ⠑⢤⣠⠔⠒●
      ┈┈⢀⠔⠁┈┈┈┈⠈⠉⠑⠒⠊⠉┈┈⠈⠑⠢⢄⡀┈┈┈⣀⠤⠊⠁┈⠉⠒■
      ⢀⠔⠁                  ⠈⠑⠉⠉
      ⠁
      ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈
      """
    }
  }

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

  /// A plot of seven rows as the chart page draws it: a grid line in the top,
  /// middle and bottom rows where no line passes, and each line's mark on the
  /// cell of its last value.
  private func plot(
    columns: Int, scale: Double, lines: [(mark: Character, values: [Double?])]
  ) -> String {
    var grid = DotGrid(columns: columns, rows: 7)
    let top = Double(grid.dotRows - 1)
    for (series, line) in lines.enumerated() {
      grid.addLine(line.values.map { $0.map { $0 / scale * top } }, series: UInt8(series))
    }
    var cells = (0..<grid.rows).map { row in
      (0..<columns).map { column in
        grid.cell(column: column, row: row)?.glyph ?? (row.isMultiple(of: 3) ? "┈" : " ")
      }
    }
    for line in lines {
      if let last = line.values.last, let value = last {
        let height = Int((value / scale * top).rounded())
        cells[(grid.dotRows - 1 - height) / 4][columns - 1] = line.mark
      }
    }
    return cells.map { cells in
      var line = String(cells)
      while line.last == " " { line.removeLast() }
      return line
    }
    .joined(separator: "\n")
  }
}
