import TesseraTerminalANSI
import TesseraTerminalCore

/// An image the terminal has, and the cell its upper left corner is placed at.
package struct PlacedImage: Equatable, Sendable {
  package let placement: KittyGraphicsPlacement
  package let position: TerminalPosition
}

/// A rectangular terminal buffer backed by flat row-major cell storage.
public struct Buffer: Equatable, Sendable {
  public let size: TerminalSize
  private var cells: [Cell]
  /// The images placed below the cells, in the order they were drawn.
  ///
  /// They lie beside the cells because a write replaces what a cell carries, and a view
  /// may draw over any cell of the image, its first one too.
  package private(set) var placedImages: [PlacedImage] = []

  public init(size: TerminalSize, fill: Cell = .blank) {
    self.size = size
    self.cells = Array(repeating: fill, count: size.columns * size.rows)
  }

  public mutating func clear(fill: Cell = .blank) {
    cells = Array(repeating: fill, count: size.columns * size.rows)
    placedImages = []
  }

  /// Places the image `id` in the cells of `rect`, which lie inside the buffer, below their
  /// text and their backgrounds. `source` is the part of it shown, or `nil` for all of it.
  ///
  /// The placement's id is its number among those of this image in the frame, so an image
  /// that moves keeps its id and one that is no longer drawn leaves a last id to delete.
  package mutating func place(
    _ id: KittyImageID, source: KittyImageSource?, in rect: Rect
  ) {
    let number = placedImages.count { $0.placement.id == id } + 1
    var placement = KittyGraphicsPlacement(
      id: id,
      placement: KittyPlacementID(rawValue: UInt32(number)),
      columns: rect.size.columns,
      rows: rect.size.rows,
      // Below half the lowest number an image lies under the backgrounds of cells too.
      zIndex: Int32.min / 2 - 1)
    placement.source = source
    placedImages.append(PlacedImage(placement: placement, position: rect.origin))
  }

  public mutating func write(
    _ string: String,
    at position: TerminalPosition,
    style: Style = Style()
  ) {
    guard position.row >= 0, position.row < size.rows else {
      return
    }

    var column = position.column
    for character in string {
      let grapheme = String(character)
      guard let width = storedCellWidth(of: grapheme) else {
        continue
      }

      guard column >= 0 else {
        column += width
        continue
      }

      let result = write(
        grapheme: grapheme,
        ofWidth: width,
        at: TerminalPosition(column: column, row: position.row),
        style: style
      )

      switch result {
      case .clipped:
        return
      case .unsupported:
        continue
      case .written(let nextColumn):
        column = nextColumn
      }
    }
  }

  /// Writes one printable grapheme and reports how the write advanced.
  public mutating func write(
    grapheme: String,
    at position: TerminalPosition,
    style: Style = Style()
  ) -> GraphemeWriteResult {
    guard let width = storedCellWidth(of: grapheme) else {
      return .unsupported
    }
    return write(grapheme: grapheme, ofWidth: width, at: position, style: style)
  }

  /// Writes `grapheme`, whose ``storedCellWidth(of:)`` is `width`.
  @discardableResult
  package mutating func write(
    grapheme: String,
    ofWidth width: Int,
    at position: TerminalPosition,
    style: Style
  ) -> GraphemeWriteResult {
    guard contains(row: position.row, column: position.column),
      position.column + width <= size.columns
    else {
      return .clipped
    }

    // Clearing every touched cluster prevents stale wide or raw content from surviving
    // beneath the newly written grapheme. A blank cell is part of no cluster.
    for column in position.column..<(position.column + width)
    where self[position.row, column].content != .blank {
      clearCluster(atRow: position.row, column: column)
    }

    uncheckedSet(
      Cell(content: .grapheme(grapheme), style: style),
      row: position.row,
      column: position.column
    )

    if width == 2 {
      uncheckedSet(
        Cell(content: .continuation, style: style),
        row: position.row,
        column: position.column + 1
      )
    }

    return .written(nextColumn: position.column + width)
  }

  public mutating func writeRaw(
    _ payload: RawTerminalPayload,
    at position: TerminalPosition,
    occupying occupied: Rect,
    repaintPolicy: CellDiffPolicy = .alwaysRepaint
  ) {
    let clippedRegion = occupied.clipped(to: size)

    if let clippedRegion {
      clearClusters(in: clippedRegion)
    }
    clearCluster(atRow: position.row, column: position.column)

    // Zero-width raw payloads are anchored and emitted without advancing the cursor;
    // anchoring replaces any previous visible content at the cell.
    if contains(row: position.row, column: position.column) {
      uncheckedSet(
        Cell(content: .raw(payload), diffPolicy: repaintPolicy),
        row: position.row,
        column: position.column
      )
    }

    guard let clippedRegion else {
      return
    }

    for row in clippedRegion.rowRange {
      for column in clippedRegion.columnRange
      where row != position.row || column != position.column {
        uncheckedSet(
          Cell(content: .continuation, diffPolicy: repaintPolicy),
          row: row,
          column: column
        )
      }
    }
  }

  public mutating func markOpaque(_ region: Rect) {
    guard let clippedRegion = region.clipped(to: size) else {
      return
    }

    for row in clippedRegion.rowRange {
      for column in clippedRegion.columnRange {
        let cell = self[row, column]
        if cell.content == .continuation || cell.width != 1 {
          clearCluster(atRow: row, column: column)
        }

        var opaqueCell = self[row, column]
        opaqueCell.diffPolicy = .opaque
        uncheckedSet(opaqueCell, row: row, column: column)
      }
    }
  }

  /// Gives every grapheme `style` in place of its own, and every blank cell and space, which
  /// have no ink to colour, the default style, so no fill is left. A cell with a
  /// ``Style/fillEnd`` draws what that says. Raw and opaque cells stay as they are.
  package mutating func restyle(_ style: Style) {
    let bold = style.keptAsBold
    for index in cells.indices {
      restyleCell(at: index, style, bold: bold)
    }
  }

  /// ``restyle(_:)`` for the glyphs that start inside `region`, each keeping its link. A
  /// glyph two cells wide changes as a whole or not at all, as its first cell lies.
  package mutating func restyle(_ style: Style, in region: Rect) {
    guard let region = region.clipped(to: size) else {
      return
    }
    let bold = style.keptAsBold
    for row in region.rowRange {
      let rowStart = row * size.columns
      for column in region.columnRange {
        var index = rowStart + column
        // A second cell goes with its first, in the region or past its edge.
        guard cells[index].content != .continuation else {
          continue
        }
        repeat {
          let link = cells[index].style.hyperlink
          restyleCell(at: index, style, bold: bold)
          cells[index].style.hyperlink = link
          index += 1
        } while index < rowStart + size.columns && cells[index].content == .continuation
      }
    }
  }

  private mutating func restyleCell(at index: Int, _ style: Style, bold: Style) {
    guard cells[index].diffPolicy == .normal else {
      return
    }
    switch cells[index].content {
    case .blank:
      cells[index].style = Style()
    case .grapheme(let glyph):
      switch cells[index].style.fillEnd {
      case nil:
        cells[index].style = glyph == " " ? Style() : style
      case .bold:
        cells[index].style = bold
      case .blank:
        cells[index] = .blank
      case .openingBracket:
        cells[index] = Cell(content: .grapheme("["), style: style)
      case .closingBracket:
        cells[index] = Cell(content: .grapheme("]"), style: style)
      }
    case .continuation:
      cells[index].style = cells[index].style.fillEnd == .bold ? bold : style
    case .raw:
      break
    }
  }

  private mutating func clearClusters(in region: Rect) {
    for row in region.rowRange {
      for column in region.columnRange {
        clearCluster(atRow: row, column: column)
      }
    }
  }

  package mutating func clearCluster(atRow row: Int, column: Int) {
    guard contains(row: row, column: column),
      let leadingColumn = leadingColumnForCluster(atRow: row, column: column)
    else {
      return
    }

    let width = self[row, leadingColumn].width
    guard width > 0 else {
      uncheckedSet(.blank, row: row, column: column)
      return
    }

    for clearColumn in leadingColumn..<min(leadingColumn + width, size.columns) {
      uncheckedSet(.blank, row: row, column: clearColumn)
    }
  }

  private func leadingColumnForCluster(atRow row: Int, column: Int) -> Int? {
    guard contains(row: row, column: column) else {
      return nil
    }

    if self[row, column].content != .continuation {
      return column
    }

    var candidate = column - 1
    while candidate >= 0 {
      let cell = self[row, candidate]
      if cell.content != .continuation {
        return candidate + cell.width > column ? candidate : column
      }
      candidate -= 1
    }

    return column
  }

  private func index(row: Int, column: Int) -> Int {
    row * size.columns + column
  }

  private func contains(row: Int, column: Int) -> Bool {
    row >= 0 && row < size.rows && column >= 0 && column < size.columns
  }

  private mutating func uncheckedSet(_ cell: Cell, row: Int, column: Int) {
    cells[index(row: row, column: column)] = cell
  }

  public func cell(row: Int, column: Int) -> Cell? {
    guard contains(row: row, column: column) else {
      return nil
    }

    return cells[index(row: row, column: column)]
  }

  package mutating func set(_ cell: Cell, row: Int, column: Int) throws {
    guard contains(row: row, column: column) else {
      throw BufferBoundsError(row: row, column: column, size: size)
    }

    clearCluster(atRow: row, column: column)
    uncheckedSet(cell, row: row, column: column)
  }

  package mutating func setClusterCell(
    _ cell: Cell,
    row: Int,
    column: Int
  ) {
    guard contains(row: row, column: column) else {
      return
    }

    let contentWidth: Int
    switch cell.content {
    case .blank, .continuation:
      contentWidth = 1
    case .grapheme(let grapheme):
      guard let width = storedCellWidth(of: grapheme) else {
        return
      }
      contentWidth = width
    case .raw(let payload):
      guard let declaredWidth = payload.declaredWidth else {
        contentWidth = 0
        break
      }
      guard let exactWidth = Int(exactly: declaredWidth) else {
        return
      }
      contentWidth = exactWidth
    }
    let width = max(contentWidth, 1)
    let (endColumn, overflow) = column.addingReportingOverflow(width)
    guard !overflow, endColumn <= size.columns else {
      return
    }

    for targetColumn in column..<endColumn {
      clearCluster(atRow: row, column: targetColumn)
    }
    uncheckedSet(cell, row: row, column: column)

    guard width > 1 else {
      return
    }
    for continuationColumn in (column + 1)..<(column + width) {
      uncheckedSet(
        Cell(
          content: .continuation,
          style: cell.style,
          diffPolicy: cell.diffPolicy
        ),
        row: row,
        column: continuationColumn
      )
    }
  }

  public subscript(row: Int, column: Int) -> Cell {
    guard let cell = cell(row: row, column: column) else {
      preconditionFailure("Buffer cell position is out of bounds")
    }

    return cell
  }
}

extension Style {
  /// This style as a cell whose ``Style/fillEnd`` is ``FillEnd/bold`` takes it.
  fileprivate var keptAsBold: Style {
    // The mark stays on the cell, so a second layer over the first one keeps the weight.
    var bold = self
    bold.attributes.insert(.bold)
    bold.fillEnd = .bold
    return bold
  }
}
