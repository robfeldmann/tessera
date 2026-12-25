import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A picture drawn in cells, two rows of pixels in each.
///
/// The colours are the picture's own, in 24 bits. The renderer turns each into the nearest
/// one the terminal has.
package struct PictureRaster: Equatable, Sendable {
  private let picture: PixelBuffer
  private let fit: PictureFit

  package init(_ picture: PixelBuffer, fit: PictureFit) {
    self.picture = picture
    self.fit = fit
  }

  /// Draws the picture from the upper left corner of `region`, as far as it is in sight. A
  /// cell with two clear pixels looks as it did, and one with a clear pixel keeps the
  /// background it has.
  package func draw(in region: inout RenderRegion, charset: Charset) {
    let box = Rect(origin: TerminalPosition(column: 0, row: 0), size: fit.drawn)
    guard let visible = region.visibleBounds?.intersection(box) else {
      return
    }
    region.notePicture(in: box)
    for row in visible.rowRange {
      for column in visible.columnRange {
        let position = TerminalPosition(column: column, row: row)
        guard let below = region.cell(at: position),
          let cell = cell(at: position, over: below, charset: charset)
        else {
          continue
        }
        region.setCell(cell, at: position)
      }
    }
  }

  /// The cell drawn at `position` over `below`, or `nil` for one to leave as it is.
  private func cell(
    at position: TerminalPosition, over below: Cell, charset: Charset
  ) -> Cell? {
    let size = (width: fit.drawn.columns, height: fit.pixelRows)
    let row = position.row * 2
    let upper = picture.pixel(column: position.column, row: row, at: size)
    let lower =
      row + 1 < fit.pixelRows
      ? picture.pixel(column: position.column, row: row + 1, at: size) : nil
    guard let ink = upper ?? lower else {
      guard below.isFill else {
        return nil
      }
      // The page's own fill, which goes with the page, unlike one drawn over the picture.
      var fill = below
      fill.style.fillEnd = .ink
      return fill
    }
    if charset == .ascii {
      return drawn("#", .mean(ink, lower ?? ink), on: below.style.background)
    }
    guard let upper else {
      return drawn("▄", Color(ink), on: below.style.background)
    }
    guard let lower, lower != upper else {
      return drawn(lower == nil ? "▀" : "█", Color(ink), on: below.style.background)
    }
    var style = Style(foreground: Color(upper), background: Color(lower))
    style.fillEnd = .picture
    return Cell(content: .grapheme("▀"), style: style)
  }

  /// A cell with one colour of the picture, which leaves the background it had.
  private func drawn(_ glyph: String, _ ink: Color, on background: Color) -> Cell {
    var style = Style(foreground: ink, background: background)
    style.fillEnd = .ink
    return Cell(content: .grapheme(glyph), style: style)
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
