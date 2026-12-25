import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A picture drawn in cells, two rows of pixels in each.
///
/// The colours are the picture's own, in 24 bits. The renderer turns each into the nearest
/// one the terminal has.
package struct PictureRaster: Equatable, Sendable {
  private let size: TerminalSize
  /// The upper and the lower pixels of each row of cells in turn, a clear one as `nil`.
  private let pixels: [PixelBuffer.RGB?]

  package init(_ picture: PixelBuffer, fit: PictureFit) {
    size = fit.drawn
    var pixels = picture.scaled(width: fit.drawn.columns, height: fit.pixelRows)
    if !fit.pixelRows.isMultiple(of: 2) {
      pixels.append(contentsOf: repeatElement(nil, count: fit.drawn.columns))
    }
    self.pixels = pixels
  }

  /// Draws the picture from the upper left corner of `region`. A cell with two clear pixels
  /// is left as it is, and one with a clear pixel keeps the background it has.
  package func draw(in region: inout RenderRegion, charset: Charset) {
    for row in 0..<min(size.rows, region.bounds.size.rows) {
      for column in 0..<min(size.columns, region.bounds.size.columns) {
        let position = TerminalPosition(column: column, row: row)
        guard let below = region.cell(at: position)?.style.background,
          let cell = cell(at: position, over: below, charset: charset)
        else {
          continue
        }
        region.setCell(cell, at: position)
      }
    }
  }

  private func cell(
    at position: TerminalPosition, over below: Color, charset: Charset
  ) -> Cell? {
    let index = position.row * 2 * size.columns + position.column
    let upper = pixels[index]
    let lower = pixels[index + size.columns]
    guard let ink = upper ?? lower else {
      return nil
    }
    if charset == .ascii {
      return Cell(
        content: .grapheme("#"),
        style: Style(foreground: .mean(ink, lower ?? ink), background: below))
    }
    let glyph = upper == nil ? "▄" : upper == lower ? "█" : "▀"
    let background = upper == nil || upper == lower ? nil : lower.map(Color.init)
    return Cell(
      content: .grapheme(glyph),
      style: Style(foreground: Color(ink), background: background ?? below))
  }
}

extension Color {
  fileprivate init(_ pixel: PixelBuffer.RGB) {
    self = .rgb(pixel.red, pixel.green, pixel.blue)
  }

  /// The colour half way between two pixels, for a glyph that shows both as one.
  fileprivate static func mean(_ first: PixelBuffer.RGB, _ second: PixelBuffer.RGB)
    -> Self
  {
    func mean(_ first: UInt8, _ second: UInt8) -> UInt8 {
      UInt8((Int(first) + Int(second)) / 2)
    }
    return .rgb(
      mean(first.red, second.red), mean(first.green, second.green),
      mean(first.blue, second.blue))
  }
}
