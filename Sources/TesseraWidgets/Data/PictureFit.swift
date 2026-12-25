import TesseraCore
import TesseraTerminalCore

/// The cells a picture reserves and the ones it is drawn in, with its shape kept.
///
/// A cell counts as one pixel wide and two high, in half blocks and in Kitty graphics
/// alike. The picture is as wide as the proposal, or one cell for each of its pixels where
/// none is proposed, and a height it would pass narrows it. It sits in the upper left
/// corner of the reserved cells.
package struct PictureFit: Equatable, Sendable {
  /// The cells reserved: both sides as proposed, or as drawn where one is not.
  package let reserved: TerminalSize
  /// The cells drawn, at least one, which the reserved ones may cut.
  package let drawn: TerminalSize
  /// The rows of pixels drawn, two to a cell. The last cell holds one where they are odd.
  package let pixelRows: Int

  /// The fit of a picture of `width` by `height` pixels, both at least 1, in `proposal`.
  package init(width: Int, height: Int, in proposal: ProposedSize) {
    var columns = max(proposal.width ?? width, 1)
    var pixelRows = max(Self.scaled(height, by: columns, over: width), 1)
    if let rows = proposal.height.map({ max($0, 1) }), pixelRows > Self.doubled(rows) {
      let limit = Self.doubled(rows)
      columns = min(max(Self.scaled(width, by: limit, over: height), 1), columns)
      // A width rounded down makes the picture lower, so a second fit in the drawn cells
      // gives the same ones.
      pixelRows = min(max(Self.scaled(height, by: columns, over: width), 1), limit)
    }
    let rows = pixelRows / 2 + pixelRows % 2
    self.pixelRows = pixelRows
    drawn = TerminalSize(columns: columns, rows: rows)
    // A height without a width is the most the picture may take, so a lower one takes less.
    let isBox = proposal.width != nil
    reserved = TerminalSize(
      columns: proposal.width ?? columns,
      rows: proposal.height.map { isBox ? $0 : min(rows, $0) } ?? rows)
  }

  /// `length` × `factor` / `divisor`, rounded to the nearest, or the highest number where
  /// the product passes it.
  private static func scaled(_ length: Int, by factor: Int, over divisor: Int) -> Int {
    let (product, overflow) = length.multipliedReportingOverflow(by: factor)
    guard !overflow else {
      return .max
    }
    let (quotient, remainder) = product.quotientAndRemainder(dividingBy: divisor)
    return remainder >= divisor - remainder ? quotient + 1 : quotient
  }

  private static func doubled(_ rows: Int) -> Int {
    let (pixels, overflow) = rows.multipliedReportingOverflow(by: 2)
    return overflow ? .max : pixels
  }
}
