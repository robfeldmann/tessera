import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A picture the program has decoded, for an ``Image`` to draw under its blob name.
///
/// Tessera decodes nothing. The pixels draw the picture in cells; a terminal that draws
/// pictures itself gets the PNG when there is one, and the pixels otherwise.
@_spi(Kinds) public struct Picture: Equatable, Sendable {
  package let pixels: PixelBuffer
  /// The same picture as a PNG; empty when the program has none.
  package let png: [UInt8]

  /// The width in pixels.
  public var width: Int { pixels.width }
  /// The height in pixels.
  public var height: Int { pixels.height }

  /// A picture of `width` by `height` pixels, or `nil` when it has no pixel or `rgba`
  /// does not hold four bytes for each.
  ///
  /// - Parameters:
  ///   - width: The pixels in a row.
  ///   - height: The rows.
  ///   - rgba: Red, green, blue and alpha of each pixel, row after row from the upper
  ///     left, not multiplied by the alpha.
  ///   - png: The bytes of a PNG of the same pixels.
  public init?(width: Int, height: Int, rgba: [UInt8], png: [UInt8] = []) {
    guard let pixels = PixelBuffer(width: width, height: height, rgba: rgba) else {
      return nil
    }
    self.pixels = pixels
    self.png = png
  }

  /// The image the terminal is sent for the picture named `name`: its id, and the data.
  package func transmission(named name: String) -> KittyGraphicsTransmission {
    // FNV-1a. A blob name stands for its content, so one name is one image, whichever
    // view draws it first.
    var hash: UInt32 = 0x811C_9DC5
    for byte in name.utf8 {
      hash = (hash ^ UInt32(byte)) &* 0x0100_0193
    }
    return KittyGraphicsTransmission(
      id: KittyImageID(rawValue: max(hash, 1)),
      format: png.isEmpty ? .rgba(width: width, height: height) : .png,
      data: png.isEmpty ? pixels.rgba : png)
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
