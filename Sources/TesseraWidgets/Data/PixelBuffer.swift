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

  /// The pixels, of `length`, that the one at `index` of `count` stands for.
  private static func block(_ index: Int, of count: Int, in length: Int) -> Range<Int> {
    let start = index * length / count
    return start..<max(start + 1, (index + 1) * length / count)
  }

  /// The picture at `width` by `height` pixels, row after row, a clear pixel as `nil`.
  ///
  /// Each pixel is the mean of the block of pixels it stands for, each weighted by its
  /// alpha, so a clear pixel gives no colour. An enlarged picture repeats its pixels. A
  /// pixel whose block is at least half opaque takes that colour in full and any other is
  /// clear: a cell has no partial ink, and what lies below it is not known here.
  package func scaled(width targetWidth: Int, height targetHeight: Int) -> [RGB?] {
    var pixels: [RGB?] = []
    pixels.reserveCapacity(targetWidth * targetHeight)
    for row in 0..<targetHeight {
      let rows = Self.block(row, of: targetHeight, in: height)
      for column in 0..<targetWidth {
        pixels.append(
          mean(columns: Self.block(column, of: targetWidth, in: width), rows: rows))
      }
    }
    return pixels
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
