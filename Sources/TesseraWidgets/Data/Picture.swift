import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A picture the program has decoded, as red, green, blue and alpha for each pixel, for an
/// ``Image`` to draw.
///
/// Tessera decodes nothing. The pixels draw the picture in cells; a terminal that draws
/// pictures itself gets the PNG when there is one, and the pixels otherwise.
public struct Picture: Equatable, Sendable {
  package let pixels: PixelBuffer
  /// The same picture as a PNG; empty when the program has none.
  package let png: [UInt8]

  /// The width in pixels.
  public var width: Int { pixels.width }
  /// The height in pixels.
  public var height: Int { pixels.height }

  /// What a terminal that draws pictures is sent. The renderer sends each distinct picture
  /// under an id of its own, so the one here only stands for it in a frame.
  package var transmission: KittyGraphicsTransmission {
    KittyGraphicsTransmission(
      id: KittyImageID(rawValue: 1),
      format: png.isEmpty ? .rgba(width: width, height: height) : .png,
      data: png.isEmpty ? pixels.rgba : png)
  }

  /// A picture of `width` by `height` pixels, or `nil` when it has no pixel or `rgba`
  /// does not hold four bytes for each.
  ///
  /// - Parameters:
  ///   - width: The pixels in a row.
  ///   - height: The rows.
  ///   - rgba: Red, green, blue and alpha of each pixel, row after row from the upper
  ///     left, not multiplied by the alpha.
  ///   - png: The bytes of a PNG of the same pixels. A terminal that draws pictures is sent
  ///     these in place of `rgba` and they are not read here, so the program must give a
  ///     whole PNG of that size: a broken one, or one of other pixels, draws nothing or the
  ///     wrong picture.
  public init?(width: Int, height: Int, rgba: [UInt8], png: [UInt8] = []) {
    guard let pixels = PixelBuffer(width: width, height: height, rgba: rgba) else {
      return nil
    }
    self.pixels = pixels
    self.png = png
  }
}

private enum PicturesKey: EnvironmentKey {
  static var defaultValue: [String: Picture] { [:] }
}

extension EnvironmentValues {
  /// The pictures the program has handed over, by blob name.
  package var pictures: [String: Picture] {
    get { self[PicturesKey.self] }
    set { self[PicturesKey.self] = newValue }
  }
}

extension View {
  /// Hands the images in this view their pictures, by blob name.
  ///
  /// An ``Image`` draws the picture that the nearest `pictures(_:)` above it holds under
  /// its blob name, and a box with its name while there is none. A dictionary set further
  /// down replaces the one above it.
  ///
  /// ```swift
  /// Image(blob: harbour.id, alt: "Gull Quay at high tide")
  ///   .pictures([harbour.id: harbour.picture])
  /// ```
  @_spi(Kinds)
  public func pictures(_ pictures: [String: Picture]) -> some View {
    environment(\.pictures, pictures)
  }
}
