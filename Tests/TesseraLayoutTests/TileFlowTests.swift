import Testing

@testable import TesseraLayout

@Suite
struct `Tile flow` {
  @Test
  func `tiles that fit one row stay on it`() {
    #expect(TileFlow.rows(widths: [14, 17, 14], gap: 5, available: 80) == [0..<3])
    #expect(TileFlow.rows(widths: [14, 17, 14], gap: 5, available: nil) == [0..<3])
  }

  @Test
  func `a tile that does not fit after its gap starts the next row whole`() {
    // 14 + 5 + 17 = 36 fits 40, and a third tile would need 36 + 5 + 14 = 55.
    #expect(
      TileFlow.rows(widths: [14, 17, 14], gap: 5, available: 40) == [0..<2, 2..<3])
    #expect(TileFlow.rows(widths: [14, 17], gap: 5, available: 36) == [0..<2])
    #expect(TileFlow.rows(widths: [14, 17], gap: 5, available: 35) == [0..<1, 1..<2])
  }

  @Test
  func `a tile wider than the row is alone on its row`() {
    #expect(
      TileFlow.rows(widths: [50, 14, 14], gap: 5, available: 40) == [0..<1, 1..<3])
  }

  @Test
  func `no tiles make no rows`() {
    #expect(TileFlow.rows(widths: [], gap: 5, available: 40).isEmpty)
  }
}
