import Testing

@testable import TesseraHarness

struct CellGeometryTests {
  @Test
  func `every box-drawing and block-element glyph and Powerline separator is geometry`() {
    let scalars = Array(0x2500...0x259F) + Array(0xE0B0...0xE0B7)
    let missing = scalars.filter {
      Unicode.Scalar($0).flatMap(CellGeometry.drawing(of:)) == nil
    }

    #expect(missing.isEmpty)
  }

  @Test
  func `no drawing reaches outside its cell`() {
    for value in Array(0x2500...0x259F) {
      let drawing = Unicode.Scalar(value).flatMap(CellGeometry.drawing(of:))
      for ink in drawing?.inks ?? [] {
        let rect = ink.rect
        #expect(rect.minX >= 0 && rect.minY >= 0, "U+\(String(value, radix: 16))")
        #expect(rect.maxX <= CellGeometry.width, "U+\(String(value, radix: 16))")
        #expect(rect.maxY <= CellGeometry.height, "U+\(String(value, radix: 16))")
        #expect(rect.minX < rect.maxX && rect.minY < rect.maxY)
      }
    }
  }

  @Test
  func `text that is not a cell filler has no drawing`() {
    #expect(CellGeometry.drawing(of: "a") == nil)
    #expect(CellGeometry.drawing(of: "↻") == nil)
    #expect(CellGeometry.drawing(of: "東") == nil)
  }
}
