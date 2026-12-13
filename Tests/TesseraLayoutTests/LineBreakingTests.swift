import Testing

@testable import TesseraLayout

@Suite
struct `Line breaking` {
  @Test
  func `a child joins the line while it still fits after the spacing`() {
    #expect(
      LineBreaking.ranges(widths: [3, 3, 3], spacing: 1, available: 7) == [0..<2, 2..<3])
    #expect(LineBreaking.ranges(widths: [3, 3, 3], spacing: 1, available: 11) == [0..<3])
    #expect(
      LineBreaking.ranges(widths: [3, 3, 3], spacing: 1, available: 6) == [
        0..<1, 1..<2, 2..<3,
      ])
  }

  @Test
  func `a line always takes its first child and nothing is limited without a width`() {
    #expect(
      LineBreaking.ranges(widths: [9, 1], spacing: 0, available: 4) == [0..<1, 1..<2])
    #expect(
      LineBreaking.ranges(widths: [9, 9, 9], spacing: 2, available: nil) == [0..<3])
    #expect(LineBreaking.ranges(widths: [], spacing: 2, available: 4).isEmpty)
  }

  @Test
  func `a layout's own measure of a line decides who joins`() {
    // Lines of at most two children, whatever their widths.
    let ranges = LineBreaking.ranges(
      count: 5, empty: 0, joins: { _, count in count < 2 },
      add: { _, count in count += 1 })
    #expect(ranges == [0..<2, 2..<4, 4..<5])
  }
}
