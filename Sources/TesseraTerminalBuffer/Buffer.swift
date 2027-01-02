import TesseraTerminalANSI
import TesseraTerminalCore

/// A rectangular terminal buffer backed by flat row-major cell storage.
public struct Buffer: Equatable, Sendable {
  public let size: TerminalSize
  private(set) var cells: [Cell]
  /// The pictures in the cells, in the order they were drawn.
  ///
  /// They lie beside the cells because a write replaces what a cell carries, and a view
  /// may draw over any cell of a picture, its first one too.
  private var pictures: [DrawnPicture] = []

  /// The images to place below the cells, in the order they were drawn, each in as many
  /// parts as the layers over it leave.
  ///
  /// The id of a placement is its number among those of its image, so an image that moves
  /// keeps its id and one that is no longer drawn leaves a last id to delete.
  package var placedImages: [PlacedImage] {
    var placed: [PlacedImage] = []
    for (index, picture) in pictures.enumerated() {
      guard let image = picture.image else {
        continue
      }
      for part in picture.visible {
        let number = placed.count { $0.placement.id == image.id } + 1
        var placement = KittyGraphicsPlacement(
          id: image.id,
          placement: KittyPlacementID(rawValue: UInt32(number)),
          columns: part.size.columns,
          rows: part.size.rows,
          // Below half the lowest number an image lies under the backgrounds of cells too.
          // At equal depth a terminal orders images by their ids.
          zIndex: Int32.min + Int32(index))
        placement.source = picture.source(of: image, in: part)
        placed.append(
          PlacedImage(
            placement: placement, position: part.origin, transmission: image.transmission,
            storedBytes: image.transmission == nil ? 0 : 4 * image.width * image.height))
      }
    }
    return placed
  }

  /// A buffer of `size` with `fill` written over all of it.
  ///
  /// The fill is stored as any write stores a cell: content that no cell holds, such as a
  /// control character, leaves the buffer blank, and a fill wider than one column covers its
  /// columns, a last column too narrow for it staying blank.
  public init(size: TerminalSize, fill: Cell = .blank) {
    self.size = size
    let count = size.columns * size.rows
    let width = Self.columns(of: fill.content)
    self.cells = Self.cells(repeating: width == 1 ? fill : .blank, count: count)
    guard width != 1 else {
      return
    }
    guard let width else {
      return
    }
    for row in 0..<size.rows {
      for column in stride(from: 0, through: size.columns - width, by: width) {
        setClusterCell(fill, row: row, column: column)
      }
    }
  }

  /// `count` copies of `cell` in memory that was zero before.
  ///
  /// The bytes between a cell's fields keep what the memory held. Zeroing them first makes
  /// it likely that two equal cells have the same bytes, which is how
  /// ``changedColumns(inRow:since:)`` passes over an unchanged row. It is no promise: an
  /// optimized build may copy what the stack held into those bytes, and such a row is then
  /// compared field by field.
  private static func cells(repeating cell: Cell, count: Int) -> [Cell] {
    Array(unsafeUninitializedCapacity: count) { cells, initializedCount in
      // Through the raw memory, so that each step binds it to the type it writes.
      let memory = UnsafeMutableRawBufferPointer(
        UnsafeMutableBufferPointer(rebasing: cells[..<count]))
      memory.initializeMemory(as: UInt8.self, repeating: 0)
      memory.initializeMemory(as: Cell.self, repeating: cell)
      initializedCount = count
    }
  }

  /// The columns a cell of `content` takes, `nil` for content that no cell holds.
  private static func columns(of content: Cell.Content) -> Int? {
    switch content {
    case .blank, .continuation:
      return 1
    case .grapheme(let grapheme):
      return storedCellWidth(of: grapheme)
    case .raw(let payload):
      return Int(exactly: payload.declaredWidth ?? 0).map { max($0, 1) }
    }
  }

  /// Replaces every cell with `fill`, stored as ``Buffer/init(size:fill:)`` stores it, and
  /// drops every picture.
  public mutating func clear(fill: Cell = .blank) {
    self = Self(size: size, fill: fill)
  }

  /// Adds `picture` over what is drawn so far.
  mutating func add(_ picture: DrawnPicture) {
    pictures.append(picture)
  }

  /// Takes the cells of `rect` from every picture drawn so far, for a layer that covers it.
  mutating func cutPictures(under rect: Rect) {
    for index in pictures.indices {
      pictures[index].cut(under: rect)
    }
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
  ///
  /// Over a picture a fill stays, with what is drawn on it in `style`: the picture keeps its
  /// colours, and it would show where the fill was.
  package mutating func restyle(_ style: Style) {
    let bold = style.keptAsBold
    let hasPictures = !pictures.isEmpty
    for index in cells.indices {
      if hasPictures, restyleOverPicture(at: index, style, bold: bold) {
        continue
      }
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
    let hasPictures = !pictures.isEmpty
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
          if !hasPictures || !restyleOverPicture(at: index, style, bold: bold) {
            restyleCell(at: index, style, bold: bold)
          }
          cells[index].style.hyperlink = link
          index += 1
        } while index < rowStart + size.columns && cells[index].content == .continuation
      }
    }
  }

  /// Gives each cell in `region` that has no fill of its own the fill of `style`, its
  /// background or its reverse video, and keeps the rest of the cell. Raw and opaque cells
  /// stay as they are, and so does a cell over a picture, which a fill would hide.
  package mutating func underfill(_ style: Style, in region: Rect) {
    guard let region = region.clipped(to: size) else {
      return
    }
    let hasPictures = !pictures.isEmpty
    for row in region.rowRange {
      for column in region.columnRange {
        let index = row * size.columns + column
        let own = cells[index].style
        guard cells[index].diffPolicy == .normal, own.background == .default,
          !own.attributes.contains(.reverse), !(hasPictures && isOverPicture(index))
        else {
          continue
        }
        cells[index].style = own.onFill(of: style)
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
      case .ink:
        // A blank one is the fill below a clear part of the picture.
        cells[index].style =
          glyph == " " ? Style() : cells[index].style.onFill(of: Style())
      case .picture:
        break
      }
    case .continuation:
      cells[index].style = cells[index].style.fillEnd == .bold ? bold : style
    case .raw:
      break
    }
  }

  /// Gives a cell drawn over a picture `style` on the fill it has, and leaves the end of a
  /// fill as it is. Returns `false` for any other cell: one with no fill, one of the picture
  /// itself, and one beside it.
  private mutating func restyleOverPicture(
    at index: Int, _ style: Style, bold: Style
  ) -> Bool {
    guard cells[index].diffPolicy == .normal, isOverPicture(index) else {
      return false
    }
    let own = cells[index].style
    switch own.fillEnd {
    case .ink, .picture:
      return false
    case .blank, .closingBracket, .openingBracket:
      cells[index].style.hyperlink = style.hyperlink
    case nil, .bold:
      guard own.hasFill else {
        return false
      }
      if cells[index].isFill {
        cells[index].style.hyperlink = style.hyperlink
      } else {
        cells[index].style = (own.fillEnd == .bold ? bold : style).onFill(of: own)
      }
    }
    return true
  }

  /// Whether the glyph with a cell at `index` starts over a picture.
  private func isOverPicture(_ index: Int) -> Bool {
    let row = index / size.columns
    var column = index % size.columns
    while column > 0, self[row, column].content == .continuation {
      column -= 1
    }
    let position = TerminalPosition(column: column, row: row)
    return pictures.contains { $0.contains(position) }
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

  /// The columns of `row` from the first to the last cell that differs from `previous`, a
  /// buffer of the same size, or that is always painted again; `nil` when there is none.
  package func changedColumns(inRow row: Int, since previous: Self) -> Range<Int>? {
    let start = index(row: row, column: 0)
    return cells.withUnsafeBufferPointer { new in
      previous.cells.withUnsafeBufferPointer { old in
        let newBytes = UnsafeRawBufferPointer(new)
        let oldBytes = UnsafeRawBufferPointer(old)
        let row = start..<(start + size.columns)
        if haveSameBytes(row, oldBytes, newBytes),
          !row.contains(where: { new[$0].diffPolicy == .alwaysRepaint })
        {
          return nil
        }
        func isChanged(_ column: Int) -> Bool {
          let index = start + column
          guard new[index].diffPolicy != .alwaysRepaint else {
            return true
          }
          return !haveSameBytes(index..<(index + 1), oldBytes, newBytes)
            && old[index] != new[index]
        }
        guard let first = (0..<size.columns).first(where: isChanged),
          let last = (first..<size.columns).last(where: isChanged)
        else {
          return nil
        }
        return first..<(last + 1)
      }
    }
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

    guard let width = Self.columns(of: cell.content) else {
      return
    }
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

extension Cell {
  /// Whether the cell shows its fill and nothing else.
  package var isFill: Bool {
    style.hasFill && (content == .blank || content == .grapheme(" "))
  }
}

extension Style {
  /// Whether a cell of this style has a background of its own, by its colour or by reverse
  /// video.
  fileprivate var hasFill: Bool {
    background != .default || attributes.contains(.reverse)
  }

  /// This style as a cell whose ``Style/fillEnd`` is ``FillEnd/bold`` takes it.
  fileprivate var keptAsBold: Style {
    // The mark stays on the cell, so a second layer over the first one keeps the weight.
    var bold = self
    bold.attributes.insert(.bold)
    bold.fillEnd = .bold
    return bold
  }

  /// This style on the fill of `other`, which is its background or, in reverse video, its
  /// foreground.
  fileprivate func onFill(of other: Style) -> Style {
    var filled = self
    if other.attributes.contains(.reverse) {
      filled.attributes.insert(.reverse)
      filled.foreground = other.foreground
      filled.background = foreground
    } else {
      filled.background = other.background
    }
    return filled
  }
}

/// Whether the cells at `indices` of two buffers of cells hold the same bytes, which makes
/// them equal; `false` says nothing. Most cells of a frame are as they were, and comparing
/// their fields copies them.
func haveSameBytes(
  _ indices: Range<Int>, _ lhs: UnsafeRawBufferPointer, _ rhs: UnsafeRawBufferPointer
) -> Bool {
  let cell = MemoryLayout<Cell>.stride
  let bytes = (indices.lowerBound * cell)..<(indices.upperBound * cell)
  let lhs = UnsafeRawBufferPointer(rebasing: lhs[bytes])
  let rhs = UnsafeRawBufferPointer(rebasing: rhs[bytes])
  var difference: UInt = 0
  var offset = 0
  // No branch and no overflow check in the loop, so that it compares many bytes at a time.
  // A cell holds a `String`, so on every target it is aligned for a `UInt`, and its stride
  // is a whole number of them.
  while offset < bytes.count {
    difference |=
      lhs.load(fromByteOffset: offset, as: UInt.self)
      ^ rhs.load(fromByteOffset: offset, as: UInt.self)
    offset &+= MemoryLayout<UInt>.stride
  }
  return difference == 0
}
