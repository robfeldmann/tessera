import Testing

@_spi(Kinds) @testable import TesseraWidgets

@Suite(.timeLimit(.minutes(1)))
struct RowCursorTests {
  /// Five rows, the third of which cannot be chosen.
  private let enabled = [true, true, false, true, true]

  @Test
  func `a move skips the rows that cannot be chosen`() {
    #expect(RowCursor.target(.next, from: 1, enabled: enabled) == 3)
    #expect(RowCursor.target(.previous, from: 3, enabled: enabled) == 1)
    #expect(RowCursor.target(.first, from: 4, enabled: enabled) == 0)
    #expect(RowCursor.target(.last, from: 0, enabled: enabled) == 4)
  }

  @Test
  func `a move past either end goes nowhere`() {
    #expect(RowCursor.target(.next, from: 4, enabled: enabled) == nil)
    #expect(RowCursor.target(.previous, from: 0, enabled: enabled) == nil)
    #expect(RowCursor.target(.last, from: 4, enabled: enabled) == nil)
    #expect(RowCursor.target(.next, from: 0, enabled: [true, false, false]) == nil)
    #expect(RowCursor.target(.first, from: nil, enabled: [false, false]) == nil)
  }

  @Test
  func `with no current row, next and first take the first row that can be chosen`() {
    #expect(RowCursor.target(.next, from: nil, enabled: [false, true, true]) == 1)
    #expect(RowCursor.target(.first, from: nil, enabled: [false, true, true]) == 1)
    #expect(RowCursor.target(.previous, from: nil, enabled: enabled) == nil)
    #expect(RowCursor.target(.pageDown(2), from: nil, enabled: enabled) == 1)
  }

  @Test
  func `a page moves a view's worth and clamps to the first or the last row`() {
    let rows = Array(repeating: true, count: 10)
    #expect(RowCursor.target(.pageDown(4), from: 1, enabled: rows) == 5)
    #expect(RowCursor.target(.pageDown(4), from: 8, enabled: rows) == 9)
    #expect(RowCursor.target(.pageUp(4), from: 6, enabled: rows) == 2)
    #expect(RowCursor.target(.pageUp(4), from: 2, enabled: rows) == 0)
    #expect(RowCursor.target(.pageDown(2), from: 0, enabled: enabled) == 3)
    #expect(RowCursor.target(.pageUp(1), from: 3, enabled: enabled) == 1)
  }

  @Test
  func `a scroll reveals a row by the least distance`() {
    let top = ListScroll()
    #expect(top.revealing(3, count: 5, visible: 4) == top)
    #expect(top.revealing(4, count: 5, visible: 4) == ListScroll(offset: 1))
    #expect(ListScroll(offset: 1).revealing(0, count: 5, visible: 4) == top)
    #expect(ListScroll(offset: 1).revealing(2, count: 5, visible: 4).offset == 1)
    #expect(top.revealing(9, count: 5, visible: 4) == top)
  }

  @Test
  func `a scroll clamps to the rows and the wheel moves it three rows`() {
    #expect(
      ListScroll().scrolled(by: ListScroll.wheelRows, count: 20, visible: 4).offset == 3)
    #expect(ListScroll(offset: 3).scrolled(by: 99, count: 20, visible: 4).offset == 16)
    #expect(ListScroll(offset: 1).scrolled(by: -3, count: 20, visible: 4).offset == 0)
    #expect(ListScroll(offset: 16).clamped(count: 10, visible: 4).offset == 6)
    #expect(ListScroll(offset: 5).clamped(count: 3, visible: 4).offset == 0)
  }

  @Test
  func `a thumb is its share of the track and touches both ends`() {
    #expect(ScrollThumb(track: 4, content: 5, viewport: 4, offset: 0) == thumb(0, 3))
    #expect(ScrollThumb(track: 4, content: 5, viewport: 4, offset: 1) == thumb(1, 3))
    #expect(ScrollThumb(track: 10, content: 40, viewport: 10, offset: 15) == thumb(4, 2))
    #expect(ScrollThumb(track: 4, content: 400, viewport: 4, offset: 396) == thumb(3, 1))
    #expect(ScrollThumb(track: 0, content: 5, viewport: 4, offset: 0) == thumb(0, 0))
  }

  private func thumb(_ start: Int, _ length: Int) -> ScrollThumb {
    ScrollThumb(start: start, length: length)
  }
}
