import TesseraCore
import TesseraTerminalCore
import Testing

private struct Row: CustomTestStringConvertible, Sendable {
  let testDescription: String
  var placement = LayerPlacement.besideOwner(.below)
  var anchor: Rect? = Rect(column: 4, row: 2, columns: 6, rows: 1)
  var size = TerminalSize(columns: 10, rows: 4)
  var surface = Rect(column: 0, row: 0, columns: 20, rows: 10)
  var coversAnchorWhenShort = false
  var avoiding: Rect?
  let expected: LayerFrame?

  func check() {
    let frame = placement.frame(
      size: size,
      anchor: anchor,
      surface: surface,
      coversAnchorWhenShort: coversAnchorWhenShort,
      avoiding: avoiding
    )
    #expect(frame == expected)
  }
}

private func below(_ column: Int, _ row: Int, _ columns: Int, _ rows: Int) -> LayerFrame {
  LayerFrame(
    rect: Rect(column: column, row: row, columns: columns, rows: rows), side: .below)
}

private func above(_ column: Int, _ row: Int, _ columns: Int, _ rows: Int) -> LayerFrame {
  LayerFrame(
    rect: Rect(column: column, row: row, columns: columns, rows: rows), side: .above)
}

/// A frame on neither side of an anchor.
private func free(_ column: Int, _ row: Int, _ columns: Int, _ rows: Int) -> LayerFrame {
  LayerFrame(
    rect: Rect(column: column, row: row, columns: columns, rows: rows), side: nil)
}

private let besideRows: [Row] = [
  Row(testDescription: "below, level with the left edge", expected: below(4, 3, 10, 4)),
  Row(
    testDescription: "moved left to fit",
    anchor: Rect(column: 14, row: 2, columns: 6, rows: 1),
    expected: below(10, 3, 10, 4)
  ),
  Row(
    testDescription: "level with the right edge",
    placement: .besideOwner(.below, alignment: .trailing),
    anchor: Rect(column: 12, row: 2, columns: 6, rows: 1),
    expected: below(8, 3, 10, 4)
  ),
  Row(
    testDescription: "level with the right edge, moved right to fit",
    placement: .besideOwner(.below, alignment: .trailing),
    expected: below(0, 3, 10, 4)
  ),
  Row(
    testDescription: "level with the right edge at the edge of the surface, above",
    placement: .besideOwner(.above, alignment: .trailing),
    anchor: Rect(column: 16, row: 7, columns: 8, rows: 1),
    expected: above(10, 3, 10, 4)
  ),
  Row(
    testDescription: "below while it fits, though there is more room above",
    anchor: Rect(column: 4, row: 5, columns: 6, rows: 1),
    expected: below(4, 6, 10, 4)
  ),
  Row(
    testDescription: "above when it does not fit below",
    anchor: Rect(column: 4, row: 7, columns: 6, rows: 1),
    expected: above(4, 3, 10, 4)
  ),
  Row(
    testDescription: "asked for above",
    placement: .beside(anchor: "field", .above),
    anchor: Rect(column: 4, row: 5, columns: 6, rows: 1),
    expected: above(4, 1, 10, 4)
  ),
  Row(
    testDescription: "asked for above without the room",
    placement: .beside(anchor: "field", .above),
    expected: below(4, 3, 10, 4)
  ),
  Row(
    testDescription: "at a caret, below first",
    placement: .atCaret(anchor: "editor", .below),
    anchor: Rect(column: 4, row: 5, columns: 1, rows: 1),
    expected: below(4, 6, 10, 4)
  ),
  Row(
    testDescription: "at a caret, asked for above",
    placement: .atCaret(anchor: "editor", .above),
    anchor: Rect(column: 4, row: 5, columns: 1, rows: 1),
    expected: above(4, 1, 10, 4)
  ),
  Row(
    testDescription: "at a caret, asked for above without the room",
    placement: .atCaret(anchor: "editor", .above),
    anchor: Rect(column: 4, row: 2, columns: 1, rows: 1),
    expected: below(4, 3, 10, 4)
  ),
  Row(
    testDescription: "shorter below",
    anchor: Rect(column: 4, row: 3, columns: 6, rows: 1),
    size: TerminalSize(columns: 10, rows: 8),
    expected: below(4, 4, 10, 6)
  ),
  Row(
    testDescription: "shorter above",
    anchor: Rect(column: 4, row: 6, columns: 6, rows: 1),
    size: TerminalSize(columns: 10, rows: 8),
    expected: above(4, 0, 10, 6)
  ),
  Row(
    testDescription: "shorter on the side asked for when both have the same room",
    anchor: Rect(column: 4, row: 4, columns: 6, rows: 2),
    size: TerminalSize(columns: 10, rows: 8),
    expected: below(4, 6, 10, 4)
  ),
  Row(
    testDescription: "one row",
    anchor: Rect(column: 4, row: 1, columns: 6, rows: 8),
    expected: below(4, 9, 10, 1)
  ),
  Row(
    testDescription: "no row on either side",
    anchor: Rect(column: 4, row: 0, columns: 6, rows: 10),
    expected: nil
  ),
  Row(
    testDescription: "over the field, whole, when neither side has the rows",
    anchor: Rect(column: 4, row: 4, columns: 6, rows: 1),
    size: TerminalSize(columns: 10, rows: 8),
    coversAnchorWhenShort: true,
    expected: free(4, 2, 10, 8)
  ),
  Row(
    testDescription: "over the field, clamped to the surface",
    size: TerminalSize(columns: 10, rows: 14),
    coversAnchorWhenShort: true,
    expected: free(4, 0, 10, 10)
  ),
  Row(
    testDescription: "beside the field while a side has the rows",
    coversAnchorWhenShort: true,
    expected: below(4, 3, 10, 4)
  ),
  Row(
    testDescription: "out of sight",
    anchor: Rect(column: 4, row: 12, columns: 6, rows: 1),
    expected: nil
  ),
  Row(testDescription: "no anchor", anchor: nil, expected: nil),
  Row(
    testDescription: "partly in sight past the top left corner",
    anchor: Rect(column: -3, row: -1, columns: 8, rows: 3),
    expected: below(0, 2, 10, 4)
  ),
  Row(
    testDescription: "partly in sight past the bottom",
    anchor: Rect(column: 4, row: 9, columns: 6, rows: 3),
    expected: above(4, 5, 10, 4)
  ),
  Row(
    testDescription: "wider than the surface",
    size: TerminalSize(columns: 30, rows: 4),
    expected: below(0, 3, 20, 4)
  ),
  Row(
    testDescription: "a surface that starts part way down",
    anchor: Rect(column: 4, row: 12, columns: 6, rows: 1),
    size: TerminalSize(columns: 30, rows: 8),
    surface: Rect(column: 2, row: 6, columns: 16, rows: 10),
    expected: above(2, 6, 16, 6)
  ),
]

private let screenRows: [Row] = [
  Row(
    testDescription: "center", placement: .screen(.center), expected: free(5, 3, 10, 4)),
  Row(testDescription: "top", placement: .screen(.top), expected: free(5, 0, 10, 4)),
  Row(
    testDescription: "bottom", placement: .screen(.bottom), expected: free(5, 6, 10, 4)),
  Row(
    testDescription: "leading",
    placement: .screen(.leading),
    expected: free(0, 3, 10, 4)
  ),
  Row(
    testDescription: "trailing",
    placement: .screen(.trailing),
    expected: free(10, 3, 10, 4)
  ),
  Row(
    testDescription: "no anchor needed",
    placement: .screen(.center),
    anchor: nil,
    expected: free(5, 3, 10, 4)
  ),
  Row(
    testDescription: "larger than the surface",
    placement: .screen(.center),
    size: TerminalSize(columns: 30, rows: 14),
    expected: free(0, 0, 20, 10)
  ),
  Row(
    testDescription: "bottom of the surface above a dock",
    placement: .screen(.bottom),
    surface: Rect(column: 0, row: 1, columns: 20, rows: 7),
    avoiding: Rect(column: 0, row: 2, columns: 20, rows: 1),
    expected: free(5, 4, 10, 4)
  ),
  Row(
    testDescription: "to the top when the avoided cells are under the bottom",
    placement: .screen(.bottom),
    surface: Rect(column: 0, row: 1, columns: 20, rows: 7),
    avoiding: Rect(column: 14, row: 7, columns: 3, rows: 1),
    expected: free(5, 1, 10, 4)
  ),
]

private let nothingToDrawRows: [Row] = [
  Row(
    testDescription: "empty surface, beside",
    surface: Rect(column: 0, row: 0, columns: 0, rows: 0),
    expected: nil
  ),
  Row(
    testDescription: "empty surface, on the screen",
    placement: .screen(.center),
    surface: Rect(column: 0, row: 0, columns: 0, rows: 0),
    expected: nil
  ),
  Row(
    testDescription: "a layer without columns",
    placement: .screen(.center),
    size: TerminalSize(columns: 0, rows: 4),
    expected: nil
  ),
  Row(
    testDescription: "a layer without rows",
    size: TerminalSize(columns: 10, rows: 0),
    expected: nil
  ),
]

/// A submenu's measures: a cell past its item, a row above it, a cell inside its edge.
private let flyout = LayerPlacement.alongsideOwner(
  id: "item", clearance: 1, raised: 1, inset: 1)

/// A part of 8 columns on the fourth row of a surface of 30 by 10.
private func alongside(
  _ description: String,
  part: Rect? = Rect(column: 8, row: 3, columns: 8, rows: 1),
  size: TerminalSize = TerminalSize(columns: 6, rows: 4),
  surface: Rect = Rect(column: 0, row: 0, columns: 30, rows: 10),
  expected: LayerFrame?
) -> Row {
  Row(
    testDescription: description, placement: flyout, anchor: part, size: size,
    surface: surface, expected: expected)
}

private let alongsideRows: [Row] = [
  alongside("past the trailing side, a row up", expected: free(17, 2, 6, 4)),
  alongside(
    "past the trailing side, an exact fit",
    part: Rect(column: 15, row: 3, columns: 8, rows: 1),
    expected: free(24, 2, 6, 4)
  ),
  alongside(
    "a cell short on the trailing side, past the leading side",
    part: Rect(column: 16, row: 3, columns: 8, rows: 1),
    expected: free(9, 2, 6, 4)
  ),
  alongside(
    "past the leading side, an exact fit",
    part: Rect(column: 7, row: 3, columns: 8, rows: 1),
    surface: Rect(column: 0, row: 0, columns: 18, rows: 10),
    expected: free(0, 2, 6, 4)
  ),
  alongside(
    "a cell short on both sides, over the part, ending inside its edge",
    part: Rect(column: 6, row: 2, columns: 8, rows: 1),
    surface: Rect(column: 0, row: 0, columns: 20, rows: 10),
    expected: below(7, 3, 6, 4)
  ),
  alongside(
    "over the part, above it where the rows above are more",
    part: Rect(column: 6, row: 7, columns: 8, rows: 1),
    surface: Rect(column: 0, row: 0, columns: 20, rows: 10),
    expected: above(7, 3, 6, 4)
  ),
  alongside(
    "over the part and too tall for either side, shorter on the roomier one",
    part: Rect(column: 6, row: 5, columns: 8, rows: 1),
    size: TerminalSize(columns: 6, rows: 8),
    surface: Rect(column: 0, row: 0, columns: 20, rows: 10),
    expected: above(7, 0, 6, 5)
  ),
  alongside(
    "beside a part on the top row",
    part: Rect(column: 8, row: 0, columns: 8, rows: 1),
    expected: free(17, 0, 6, 4)
  ),
  alongside(
    "beside a part on the last row, moved up",
    part: Rect(column: 8, row: 9, columns: 8, rows: 1),
    expected: free(17, 6, 6, 4)
  ),
  alongside(
    "beside a part and taller than the surface",
    size: TerminalSize(columns: 6, rows: 14),
    expected: free(17, 0, 6, 10)
  ),
  alongside(
    "a surface narrower than the layer",
    part: Rect(column: 0, row: 2, columns: 5, rows: 1),
    size: TerminalSize(columns: 12, rows: 4),
    surface: Rect(column: 0, row: 0, columns: 9, rows: 10),
    expected: below(0, 3, 9, 4)
  ),
  alongside(
    "a third level, beside a part of the second on the leading side",
    part: Rect(column: 18, row: 4, columns: 4, rows: 1),
    size: TerminalSize(columns: 8, rows: 4),
    surface: Rect(column: 0, row: 0, columns: 24, rows: 10),
    expected: free(9, 3, 8, 4)
  ),
  alongside("a part that is gone", part: nil, expected: nil),
  alongside(
    "a part out of sight",
    part: Rect(column: 8, row: 12, columns: 8, rows: 1),
    expected: nil
  ),
]

@Test(arguments: alongsideRows)
private func `a layer beside an item keeps the item in sight`(_ row: Row) {
  row.check()
}

@Test(arguments: besideRows)
private func `a layer beside a control opens where it fits`(_ row: Row) {
  row.check()
}

@Test(arguments: screenRows)
private func `a layer on the screen stands at its edge of the surface`(_ row: Row) {
  row.check()
}

@Test(arguments: nothingToDrawRows)
private func `a layer with no cell to draw has no frame`(_ row: Row) {
  row.check()
}
