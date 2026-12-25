import TesseraTerminalBuffer

/// A decoded picture: its size in pixels and four bytes for each, red, green, blue, and
/// alpha, row after row from the upper left. The colours are not multiplied by the alpha.
package struct PixelBuffer: Equatable, Sendable {
  /// The colour of an opaque pixel.
  package struct RGB: Equatable, Sendable {
    package var red: UInt8
    package var green: UInt8
    package var blue: UInt8

    package init(red: UInt8, green: UInt8, blue: UInt8) {
      self.red = red
      self.green = green
      self.blue = blue
    }
  }

  package let width: Int
  package let height: Int
  package let rgba: [UInt8]

  /// A picture of `width` by `height` pixels, or `nil` when it has no pixel or `rgba` does
  /// not hold four bytes for each.
  package init?(width: Int, height: Int, rgba: [UInt8]) {
    guard width > 0, height > 0, rgba.count.isMultiple(of: 4) else {
      return nil
    }
    let (count, overflow) = width.multipliedReportingOverflow(by: height)
    guard !overflow, count == rgba.count / 4 else {
      return nil
    }
    self.width = width
    self.height = height
    self.rgba = rgba
  }

  /// The pixel at `column` and `row` of the picture drawn at `size` pixels, or `nil` for a
  /// clear one.
  ///
  /// It is the mean of the block of pixels it stands for, each weighted by its alpha, so a
  /// clear pixel gives no colour. An enlarged picture repeats its pixels. A pixel whose
  /// block is at least half opaque takes that colour in full and any other is clear: a cell
  /// has no partial ink, and what lies below it is not known here.
  package func pixel(column: Int, row: Int, at size: (width: Int, height: Int)) -> RGB? {
    mean(
      columns: Range(pixelsOf: width, under: column, count: 1, of: size.width),
      rows: Range(pixelsOf: height, under: row, count: 1, of: size.height))
  }

  private func mean(columns: Range<Int>, rows: Range<Int>) -> RGB? {
    var red = 0
    var green = 0
    var blue = 0
    var opacity = 0
    for row in rows {
      for column in columns {
        let index = (row * width + column) * 4
        let alpha = Int(rgba[index + 3])
        red += Int(rgba[index]) * alpha
        green += Int(rgba[index + 1]) * alpha
        blue += Int(rgba[index + 2]) * alpha
        opacity += alpha
      }
    }
    guard opacity * 2 >= columns.count * rows.count * 255 else {
      return nil
    }
    return RGB(
      red: UInt8(red / opacity), green: UInt8(green / opacity),
      blue: UInt8(blue / opacity))
  }
}
