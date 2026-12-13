import TesseraCore
import TesseraTerminalCore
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

  @Test
  func `a zero-width row gives every tile a row of its own`() {
    #expect(
      TileFlow.rows(widths: [0, 0, 0], gap: 5, available: 0) == [0..<1, 1..<2, 2..<3])
    #expect(TileFlow.rows(widths: [3, 3], gap: 5, available: 0) == [0..<1, 1..<2])
  }

  @Test
  func `one tile is one row and a tile of no width still spaces its neighbour`() {
    #expect(TileFlow.rows(widths: [9], gap: 5, available: 40) == [0..<1])
    #expect(TileFlow.rows(widths: [0, 4, 4], gap: 5, available: 14) == [0..<2, 2..<3])
  }
}

@MainActor
@Suite
struct `Tile flow layout` {
  private func tiles(gap: Int = 5, minimumTile: Int = 4, _ names: [String]) -> some View {
    TileFlowLayout(gap: gap, rowGap: 1, minimumTile: minimumTile) {
      ForEach(names.indices, id: \.self) { index in
        if index > 0 {
          Text("|")
        }
        Text(names[index])
      }
    }
  }

  @Test
  func `puts a separator in each gap and none at the start of a wrapped row`() {
    // Three 4-cell tiles: the third needs 4 + 5 + 4 + 5 + 4 = 22 cells, so it wraps.
    #expect(
      drawnRows(tiles(["aaaa", "bbbb", "cccc"]), columns: 20, rows: 3)
        == ["aaaa  |  bbbb", "", "cccc"])
  }

  @Test
  func `puts the separator gap minus one over two cells into the gap`() {
    #expect(
      drawnRows(tiles(gap: 4, ["aaaa", "bbbb"]), columns: 20, rows: 1) == ["aaaa |  bbbb"]
    )
    #expect(
      drawnRows(tiles(gap: 5, ["aaaa", "bbbb"]), columns: 20, rows: 1) == [
        "aaaa  |  bbbb"
      ])
    #expect(
      drawnRows(tiles(gap: 3, ["aaaa", "bbbb"]), columns: 20, rows: 1) == ["aaaa | bbbb"])
  }

  @Test
  func `measures one tile as itself and a row as its tiles and gaps`() {
    #expect(
      measuredSize(tiles(["aaaa"]), ProposedSize(width: 20, height: nil))
        == TerminalSize(columns: 4, rows: 1))
    #expect(
      measuredSize(tiles(["aaaa", "bbbb"]), ProposedSize(width: nil, height: nil))
        == TerminalSize(columns: 13, rows: 1))
    #expect(
      measuredSize(tiles(["aaaa", "bbbb", "cccc"]), ProposedSize(width: 20, height: nil))
        == TerminalSize(columns: 13, rows: 3))
  }

  @Test
  func `offered no width every tile takes a row of its own, cut to nothing`() {
    #expect(
      measuredSize(tiles(["aaaa", "bbbb"]), ProposedSize(width: 0, height: nil))
        == TerminalSize(columns: 0, rows: 3))
  }
}
