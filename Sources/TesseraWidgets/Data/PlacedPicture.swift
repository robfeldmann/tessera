import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A picture the terminal already has, drawn by its Kitty graphics image id in the cells
/// half blocks would take.
///
/// Whoever made the view sent the picture before, with the same size in pixels, and sends
/// it again when the terminal has dropped it: the view knows neither.
package struct PlacedPicture: LeafView {
  package var id: KittyImageID
  /// The size of the picture in pixels, both sides at least 1.
  package var width: Int
  package var height: Int

  package init(id: KittyImageID, width: Int, height: Int) {
    self.id = id
    self.width = width
    self.height = height
  }

  package func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    PictureFit(width: width, height: height, in: proposal).reserved
  }

  package func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let fit = PictureFit(
      width: width, height: height,
      in: ProposedSize(width: size.columns, height: size.rows))
    region.placeImage(
      id, width: width, height: height,
      in: Rect(origin: TerminalPosition(column: 0, row: 0), size: fit.drawn))
  }
}
