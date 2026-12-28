import TesseraTerminalANSI
import TesseraTerminalCore

/// An image the terminal has, and the cell its upper left corner is placed at.
package struct PlacedImage: Equatable, Sendable {
  package var placement: KittyGraphicsPlacement
  package let position: TerminalPosition
  /// The image's data, for the frame that places it to send when the terminal does not
  /// have it yet; `nil` for an image whose owner sends it.
  package var transmission: KittyGraphicsTransmission?
  /// The bytes its pixels take in the terminal, four each, where `transmission` has them.
  package var storedBytes = 0
}

/// A picture in the cells of a buffer: an image of the terminal below them, or one drawn
/// with the cells themselves.
struct DrawnPicture: Equatable, Sendable {
  /// An image the terminal has, with its size in pixels.
  struct Image: Equatable, Sendable {
    let id: KittyImageID
    let width: Int
    let height: Int
    var transmission: KittyGraphicsTransmission?
  }

  /// The image placed, or `nil` where the cells draw the picture.
  let image: Image?
  /// The cells of the whole picture, which may lie outside the buffer.
  let box: Rect
  /// The cells left of it, inside the buffer and apart from each other.
  private(set) var visible: [Rect]

  init(image: Image?, box: Rect, visible: Rect) {
    self.image = image
    self.box = box
    self.visible = [visible]
  }

  func contains(_ position: TerminalPosition) -> Bool {
    visible.contains { $0.contains(position) }
  }

  /// Takes the cells of `rect` from the picture. Each rectangle they lie in leaves up to
  /// four around them: those above and below as wide as it was, and one at each side.
  mutating func cut(under rect: Rect) {
    guard visible.contains(where: { $0.intersection(rect) != nil }) else {
      return
    }
    visible = visible.flatMap { part -> [Rect] in
      guard let hole = part.intersection(rect) else {
        return [part]
      }
      return [
        Rect(
          column: part.origin.column, row: part.origin.row,
          columns: part.size.columns, rows: hole.origin.row - part.origin.row),
        Rect(
          column: part.origin.column, row: hole.origin.row,
          columns: hole.origin.column - part.origin.column, rows: hole.size.rows),
        Rect(
          column: hole.maxColumn, row: hole.origin.row,
          columns: part.maxColumn - hole.maxColumn, rows: hole.size.rows),
        Rect(
          column: part.origin.column, row: hole.maxRow,
          columns: part.size.columns, rows: part.maxRow - hole.maxRow),
      ].filter { !$0.isEmpty }
    }
  }

  /// The part of `image` that belongs to the cells of `part`, or `nil` for the whole of it.
  /// It is worked out from the whole box, so the pixels of parts side by side follow each
  /// other. Where an enlarged pixel lies in both parts, a whole one goes to the second, or
  /// to both when the first has no other.
  func source(of image: Image, in part: Rect) -> KittyImageSource? {
    guard part.size != box.size else {
      return nil
    }
    let columns = Range(
      pixelsOf: image.width, under: part.origin.column - box.origin.column,
      count: part.size.columns, of: box.size.columns)
    let rows = Range(
      pixelsOf: image.height, under: part.origin.row - box.origin.row,
      count: part.size.rows, of: box.size.rows)
    return KittyImageSource(
      x: columns.lowerBound, y: rows.lowerBound, width: columns.count, height: rows.count)
  }
}

extension Range<Int> {
  /// The pixels, of `length`, that `count` cells from the one at `start` show when `cells`
  /// cells show all of them: at least one, and rounded down to whole ones.
  package init(pixelsOf length: Int, under start: Int, count: Int, of cells: Int) {
    let first = Self.pixels(length, before: start, of: cells)
    let end = Self.pixels(length, before: start + count, of: cells)
    self = first..<Swift.max(first + 1, end)
  }

  private static func pixels(_ length: Int, before cell: Int, of cells: Int) -> Int {
    let (product, overflow) = cell.multipliedReportingOverflow(by: length)
    // The quotient is at most `length`, so it fits where the product does not.
    return overflow
      ? cells.dividingFullWidth(cell.multipliedFullWidth(by: length)).quotient
      : product / cells
  }
}
