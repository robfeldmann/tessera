import Testing

@testable import TesseraLayout

private struct ColumnCase: CustomTestStringConvertible, Sendable {
  let testDescription: String
  let columns: [ColumnFitColumn]
  let gap: Int
  let available: Int?
  let widths: [Int?]
  let total: Int
}

private func column(_ width: Int, priority: Int = 0, grow: Double = 0) -> ColumnFitColumn
{
  ColumnFitColumn(width: width, priority: priority, grow: grow)
}

/// The deploys table: Service grows, and Version hides first.
private let deploys = [
  column(13, priority: 4, grow: 1),
  column(8, priority: 2),
  column(10, priority: 1),
  column(6, priority: 3),
  column(6, priority: 3),
]

private let columnCases = [
  ColumnCase(
    testDescription: "deploys at 120 columns grows Service",
    columns: deploys, gap: 2, available: 120,
    widths: [82, 8, 10, 6, 6], total: 120
  ),
  ColumnCase(
    testDescription: "deploys at 80 columns grows Service",
    columns: deploys, gap: 2, available: 80,
    widths: [42, 8, 10, 6, 6], total: 80
  ),
  ColumnCase(
    testDescription: "deploys at 40 columns drops Version",
    columns: deploys, gap: 2, available: 40,
    widths: [14, 8, nil, 6, 6], total: 40
  ),
  ColumnCase(
    testDescription: "deploys beside the card at 31 columns drops State and Version",
    columns: deploys, gap: 2, available: 31,
    widths: [15, nil, nil, 6, 6], total: 31
  ),
  ColumnCase(
    testDescription: "deploys at 28 columns drops Errors after State",
    columns: deploys, gap: 2, available: 28,
    widths: [20, nil, nil, 6, nil], total: 28
  ),
  ColumnCase(
    testDescription: "a nil width drops, shrinks and grows nothing",
    columns: deploys, gap: 2, available: nil,
    widths: [13, 8, 10, 6, 6], total: 51
  ),
  ColumnCase(
    testDescription: "equal priorities hide the rightmost first",
    columns: [column(5), column(5), column(5)], gap: 1, available: 12,
    widths: [5, 5, nil], total: 11
  ),
  ColumnCase(
    testDescription: "a long growing column counts as 24 cells in the fit test",
    columns: [column(60, priority: 1, grow: 1), column(10, priority: 0)], gap: 1,
    available: 40,
    widths: [29, 10], total: 40
  ),
  ColumnCase(
    testDescription: "a long growing column gives up width before another column hides",
    columns: [column(60, grow: 1), column(10, priority: 1), column(4, priority: 1)],
    gap: 1, available: 40,
    widths: [24, 10, 4], total: 40
  ),
  ColumnCase(
    testDescription: "a long column that does not grow counts at its natural width",
    columns: [column(60, priority: 1), column(10, priority: 0)], gap: 1, available: 40,
    widths: [40, nil], total: 40
  ),
  ColumnCase(
    testDescription: "fractional grow shares the spare width in proportion",
    columns: [column(4, grow: 0.5), column(4, grow: 1.5), column(4)], gap: 0,
    available: 52,
    widths: [14, 34, 4], total: 52
  ),
  ColumnCase(
    testDescription: "an odd spare cell goes to the earliest growing column",
    columns: [column(4, grow: 1), column(4, grow: 1)], gap: 0, available: 11,
    widths: [6, 5], total: 11
  ),
  ColumnCase(
    testDescription: "every column growing shares the spare width by grow alone",
    columns: [column(2, grow: 1), column(6, grow: 2)], gap: 1, available: 31,
    widths: [10, 20], total: 31
  ),
  ColumnCase(
    testDescription: "spare width stays unused without a growing column",
    columns: [column(4), column(6)], gap: 1, available: 30,
    widths: [4, 6], total: 11
  ),
  ColumnCase(
    testDescription: "a single column wider than the width shrinks to it",
    columns: [column(30)], gap: 2, available: 12,
    widths: [12], total: 12
  ),
  ColumnCase(
    testDescription: "a width of 0 leaves the last column standing at 0",
    columns: [column(5, priority: 1), column(5)], gap: 1, available: 0,
    widths: [0, nil], total: 0
  ),
  ColumnCase(
    testDescription: "a lone growing column narrows below 24 rather than hiding",
    columns: [column(60, grow: 1)], gap: 0, available: 10,
    widths: [10], total: 10
  ),
  ColumnCase(
    testDescription:
      "overflowing growing columns give up width in proportion to their room",
    columns: [column(60, grow: 1), column(40, grow: 1)], gap: 0, available: 70,
    widths: [39, 31], total: 70
  ),
  ColumnCase(
    testDescription: "the overflow ignores grow and spares a column that does not grow",
    columns: [column(50, grow: 1), column(34, grow: 3), column(10)], gap: 1,
    available: 70,
    widths: [31, 27, 10], total: 70
  ),
  ColumnCase(
    testDescription: "tiny grow weights keep their proportion",
    columns: [column(0, grow: 0.0001), column(0, grow: 0.0004)], gap: 0, available: 50,
    widths: [10, 40], total: 50
  ),
  ColumnCase(
    testDescription: "huge grow weights keep their proportion",
    columns: [column(0, grow: 1e6), column(0, grow: 2e6)], gap: 0, available: 30,
    widths: [10, 20], total: 30
  ),
  ColumnCase(
    testDescription: "a negative or non-finite grow does not grow",
    columns: [column(4, grow: -1), column(4, grow: .nan), column(4, grow: 1)], gap: 0,
    available: 20,
    widths: [4, 4, 12], total: 20
  ),
  ColumnCase(
    testDescription: "no columns total 0",
    columns: [], gap: 2, available: 10,
    widths: [], total: 0
  ),
]

@Test(arguments: columnCases)
private func `column fit hides whole columns, then grows and shrinks the rest`(
  _ fixture: ColumnCase
) {
  let resolution = ColumnFit.resolve(
    fixture.columns, gap: fixture.gap, available: fixture.available)
  #expect(
    resolution == PriorityFitResolution(widths: fixture.widths, total: fixture.total))
}
