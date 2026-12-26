import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A picture's pixels at the size it is drawn at, which a leaf keeps from one frame to the
/// next: scaling reads every pixel of the picture.
package struct ScaledPicture {
  private var picture: PixelBuffer?
  private var size: TerminalSize?
  private var pixels: [PixelBuffer.RGB?] = []

  package init() {}

  /// Scales `picture` to `size` pixels, unless it is held at that size already, and returns
  /// whether it had to be.
  @discardableResult
  package mutating func scale(_ picture: PixelBuffer, to size: TerminalSize) -> Bool {
    // The same picture in the same storage, which is the usual case, compares no pixels.
    guard size != self.size || picture != self.picture else {
      return false
    }
    self.picture = picture
    self.size = size
    pixels.removeAll(keepingCapacity: true)
    pixels.reserveCapacity(size.columns * size.rows)
    for row in 0..<size.rows {
      for column in 0..<size.columns {
        pixels.append(
          picture.pixel(column: column, row: row, at: (size.columns, size.rows)))
      }
    }
    return true
  }

  /// The pixel at `column` and `row` of the size last asked for, or `nil` for a clear one.
  fileprivate subscript(column column: Int, row row: Int) -> PixelBuffer.RGB? {
    pixels[row * (size?.columns ?? 0) + column]
  }
}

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
  package func draw(
    in region: inout RenderRegion, charset: Charset, scaled: inout ScaledPicture
  ) {
    let box = Rect(origin: TerminalPosition(column: 0, row: 0), size: fit.drawn)
    guard let visible = region.visibleBounds?.intersection(box) else {
      return
    }
    region.notePicture(in: box)
    scaled.scale(
      picture, to: TerminalSize(columns: fit.drawn.columns, rows: fit.pixelRows))
    for row in visible.rowRange {
      for column in visible.columnRange {
        let position = TerminalPosition(column: column, row: row)
        guard let below = region.cell(at: position),
          let cell = cell(at: position, of: scaled, over: below, charset: charset)
        else {
          continue
        }
        region.setCell(cell, at: position)
      }
    }
  }

  /// The cell drawn at `position` over `below`, or `nil` for one to leave as it is.
  private func cell(
    at position: TerminalPosition, of scaled: ScaledPicture, over below: Cell,
    charset: Charset
  ) -> Cell? {
    let row = position.row * 2
    let upper = scaled[column: position.column, row: row]
    let lower =
      row + 1 < fit.pixelRows ? scaled[column: position.column, row: row + 1] : nil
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
