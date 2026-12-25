import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A picture drawn by the terminal's Kitty graphics, in the cells half blocks would take.
///
/// The frame sends the picture's data with its first placement, and again after the screen
/// is erased. A view made without data places an image its maker has sent.
package struct PlacedPicture: LeafView {
  package var id: KittyImageID
  /// The size of the picture's data in pixels, both sides at least 1.
  package var width: Int
  package var height: Int
  package var transmission: KittyGraphicsTransmission?
  /// The size in pixels the picture is fitted by, when it is not that of its data.
  package var natural: PictureSize?

  private var fitted: PictureSize {
    natural ?? PictureSize(width: width, height: height)
  }

  /// The picture `transmission` sends, `width` by `height` pixels.
  package init(
    _ transmission: KittyGraphicsTransmission, width: Int, height: Int,
    natural: PictureSize? = nil
  ) {
    self.init(
      id: transmission.id, width: width, height: height, transmission: transmission,
      natural: natural)
  }

  package init(
    id: KittyImageID, width: Int, height: Int,
    transmission: KittyGraphicsTransmission? = nil, natural: PictureSize? = nil
  ) {
    self.id = id
    self.width = width
    self.height = height
    self.transmission = transmission
    self.natural = natural
  }

  package func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    PictureFit(width: fitted.width, height: fitted.height, in: proposal).reserved
  }

  package func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let fit = PictureFit(
      width: fitted.width, height: fitted.height,
      in: ProposedSize(width: size.columns, height: size.rows))
    region.placeImage(
      id, width: width, height: height, transmission: transmission,
      in: Rect(origin: TerminalPosition(column: 0, row: 0), size: fit.drawn))
  }
}
