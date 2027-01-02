import Foundation
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore

/// Encodes damage-tracked terminal buffer frames.
package struct Renderer {
  private var currentStyle: Style?
  private var currentHyperlink: Hyperlink?
  private var eraseBeforeNextRepaint = false
  private var believedCursorPosition: TerminalPosition?
  /// The column after those that a terminal may have drawn over in the run being encoded.
  /// What is written before it may join what covers it, and leave the cursor in place.
  private var unsureBeforeColumn = 0
  /// The images sent since the last frame, which lost their placements with the old data.
  private var imagesSentAnew: Set<KittyImageID> = []
  private var sentImages: SentImages

  /// How often the pixels of two pictures have been compared to tell whether the terminal
  /// has one.
  package var imageComparisons: Int { sentImages.comparisons }

  /// - Parameter imageBudget: The bytes of pictures off the screen left in the terminal.
  package init(imageBudget: Int = 64 << 20) {
    sentImages = SentImages(budget: imageBudget)
  }

  package static func render(
    _ buffer: Buffer,
    colorCapability: ColorCapability = .truecolor,
    underlineRendering: UnderlineRenderingPolicy = .extended
  ) -> [UInt8] {
    render(
      previous: nil,
      current: buffer,
      colorCapability: colorCapability,
      underlineRendering: underlineRendering
    )
  }

  package static func render(
    previous: Buffer?,
    current: Buffer,
    colorCapability: ColorCapability = .truecolor,
    underlineRendering: UnderlineRenderingPolicy = .extended
  ) -> [UInt8] {
    var renderer = Self()
    var bytes: [UInt8] = []
    renderer.encodeFrame(
      previous: previous,
      current: current,
      wrapInSynchronizedOutput: false,
      colorCapability: colorCapability,
      underlineRendering: underlineRendering,
      renderHyperlinks: true,
      into: &bytes
    )
    return bytes
  }

  /// `images` with each placement numbered among those of its image: two pictures drawn
  /// under one id may be sent under two, and one picture under two.
  private static func numbered(_ images: [PlacedImage]) -> [PlacedImage] {
    var images = images
    for index in images.indices {
      let id = images[index].placement.id
      let number = images[..<index].count { $0.placement.id == id } + 1
      images[index].placement.placement = KittyPlacementID(rawValue: UInt32(number))
    }
    return images
  }

  package mutating func encodeFrame(
    previous: Buffer?,
    current: Buffer,
    wrapInSynchronizedOutput: Bool,
    colorCapability: ColorCapability,
    underlineRendering: UnderlineRenderingPolicy = .extended,
    renderHyperlinks: Bool = true,
    terminalClustersGraphemes: Bool = true,
    into bytes: inout [UInt8]
  ) {
    if wrapInSynchronizedOutput {
      ControlSequence.enterSynchronizedOutput.encode(into: &bytes)
    }

    // Whoever owns the terminal moves its cursor between frames, to a text field's caret
    // for one, so each frame places it anew.
    believedCursorPosition = nil

    let shouldErase =
      eraseBeforeNextRepaint || previous == nil || previous?.size != current.size
    if shouldErase {
      closeCurrentHyperlink(into: &bytes)
      ControlSequence.eraseInDisplay(.all).encode(into: &bytes)
      currentStyle = nil
      currentHyperlink = nil
      // The erase takes placements, and in some terminals the images' data with them, so
      // the pictures are sent anew; a terminal that kept the data is told to delete it.
      deleteImages(sentImages.removeAll(), into: &bytes)
    }

    let damagePrevious = shouldErase ? nil : previous
    let encoding = CellEncoding(
      colorCapability: colorCapability,
      underlineRendering: underlineRendering,
      renderHyperlinks: renderHyperlinks,
      terminalClustersGraphemes: terminalClustersGraphemes
    )
    for run in BufferDiff.damageRuns(previous: damagePrevious, current: current) {
      encode(
        run: run, from: current, over: damagePrevious, encoding: encoding, into: &bytes)
    }
    encodePlacedImages(
      previous: damagePrevious?.placedImages ?? [], current: current.placedImages,
      into: &bytes)

    closeCurrentHyperlink(into: &bytes)
    ControlSequence.resetAttributes.encode(into: &bytes)
    currentStyle = Style()
    currentHyperlink = nil
    eraseBeforeNextRepaint = false

    if wrapInSynchronizedOutput {
      ControlSequence.exitSynchronizedOutput.encode(into: &bytes)
    }
  }

  package mutating func invalidate() {
    currentStyle = nil
    currentHyperlink = nil
    eraseBeforeNextRepaint = true
  }

  /// Has the next frame place the image `id` again wherever it shows it: a terminal drops
  /// the placements of an image when it is sent anew.
  package mutating func noteImageSent(_ id: KittyImageID) {
    imagesSentAnew.insert(id)
  }

  /// Forgets the pictures sent, for a terminal that has deleted its images: the next frame
  /// sends those it places again.
  package mutating func forgetImages() {
    _ = sentImages.removeAll()
  }

  /// Deletes the placements that are gone, sends the data of pictures the terminal does not
  /// have, places the images that are new, moved, or sent anew, and deletes the data of
  /// pictures long off the screen. The erase of a full repaint has deleted the placements.
  ///
  /// A placement that stays is not sent again: a terminal that has lost the image answers
  /// each one with an error, and the frame drawn for that answer would ask for the next.
  private mutating func encodePlacedImages(
    previous: [PlacedImage], current: [PlacedImage], into bytes: inout [UInt8]
  ) {
    defer { imagesSentAnew.removeAll() }
    sentImages.startFrame()
    let previous = Self.numbered(previous.map { sentImages.known($0) })
    let current = Self.numbered(
      current.map { placed in
        let (image, transmission) = sentImages.place(placed)
        if let transmission {
          ControlSequence.kittyGraphics(.transmit(transmission)).encode(into: &bytes)
          imagesSentAnew.insert(transmission.id)
        }
        return image
      })
    for image in previous {
      let placement = image.placement
      guard let id = placement.placement,
        !current.contains(where: {
          $0.placement.id == placement.id && $0.placement.placement == id
        })
      else {
        continue
      }
      ControlSequence.kittyGraphics(.delete(.placement(placement.id, id)))
        .encode(into: &bytes)
    }
    for image in current
    where imagesSentAnew.contains(image.placement.id) || !previous.contains(image) {
      ControlSequence.cursorPosition(image.position).encode(into: &bytes)
      ControlSequence.kittyGraphics(.place(image.placement)).encode(into: &bytes)
    }
    deleteImages(sentImages.expire(), into: &bytes)
  }

  private func deleteImages(_ ids: [KittyImageID], into bytes: inout [UInt8]) {
    for id in ids {
      ControlSequence.kittyGraphics(.delete(.image(id))).encode(into: &bytes)
    }
  }

  private mutating func encode(
    run: RowDamageRun,
    from buffer: Buffer,
    over previousBuffer: Buffer?,
    encoding: CellEncoding,
    into bytes: inout [UInt8]
  ) {
    var column = run.columns.lowerBound
    var end = run.columns.upperBound
    unsureBeforeColumn = 0
    // A terminal may draw a grapheme past its cells, over those to its right. The run
    // starts at one that reaches into it, and covers what one drawn before it reached.
    if let left = (max(0, column - 5)..<column).first(where: {
      buffer.reach(row: run.row, column: $0) > run.columns.lowerBound
    }) {
      column = left
    }
    if let previousBuffer {
      for left in max(0, end - 5)..<run.columns.upperBound {
        end = max(
          end, min(previousBuffer.reach(row: run.row, column: left), buffer.size.columns))
      }
    }
    // The cell written last, if a grapheme after it might join it.
    var previous: WrittenGrapheme?
    // Whether the cell written last holds ASCII or box drawing, which take no box drawing
    // after them into their cluster.
    var isAfterPlain = false
    while column < end {
      let current = column
      column += 1
      let cell = buffer[run.row, current]
      guard cell.content != .continuation else {
        continue
      }
      if current >= run.columns.upperBound, cell.diffPolicy == .opaque || cell.isRaw {
        break
      }

      if let grapheme = cell.joinableGrapheme, !(isAfterPlain && grapheme.isBoxDrawing) {
        isAfterPlain = grapheme.isBoxDrawing
        if let next = encodeGroup(
          grapheme, at: current, after: &previous, row: run.row,
          from: buffer,
          end: &end, encoding: encoding, into: &bytes)
        {
          column = next
          continue
        }
      } else {
        previous = nil
        isAfterPlain = !cell.isRaw
      }

      encode(
        cell: cell, at: TerminalPosition(column: current, row: run.row),
        columnCount: buffer.size.columns, end: &end, encoding: encoding, into: &bytes)
    }
  }

  /// Writes the group of cells that holds the grapheme at `current`, if a terminal would
  /// join it to a neighbour, and returns the column after the group. Otherwise it records
  /// the grapheme in `previous`, to be written next by the caller.
  ///
  /// Only the cell before is compared: a group that starts at the cell written last is
  /// found here, at its second cell, and that cell's bytes are taken back.
  @inline(never)
  private mutating func encodeGroup(
    _ grapheme: String,
    at current: Int,
    after previous: inout WrittenGrapheme?,
    row: Int,
    from buffer: Buffer,
    end: inout Int,
    encoding: CellEncoding,
    into bytes: inout [UInt8]
  ) -> Int? {
    var first = current
    if let previous {
      // The cell before this one is the one written last.
      if encoding.mayJoin(previous.grapheme, grapheme),
        previous.column + terminalCellWidth(of: previous.grapheme) == current
      {
        first = previous.column
        bytes.removeSubrange(previous.byteCount...)
        currentStyle = previous.style
        currentHyperlink = previous.hyperlink
        believedCursorPosition = previous.cursorPosition
      }
    } else {
      // The cells left of this one are on the screen, written by an earlier frame or by this
      // run.
      while let left = buffer.leadingColumn(before: first, row: row),
        encoding.mayJoin(buffer, row: row, left, first),
        left + buffer[row, left].width == first
      {
        first = left
      }
    }
    guard first < current else {
      previous = WrittenGrapheme(
        column: current, grapheme: grapheme, byteCount: bytes.count, style: currentStyle,
        hyperlink: currentHyperlink, cursorPosition: believedCursorPosition)
      return nil
    }
    previous = nil

    var last = current
    while let next = buffer.leadingColumn(after: last, row: row, before: end),
      encoding.mayJoin(buffer, row: row, last, next),
      last + buffer[row, last].width == next
    {
      last = next
    }
    encode(
      joining: first...last, row: row, from: buffer, end: &end, encoding: encoding,
      into: &bytes)
    // A terminal that compares with the cell last written, not the one before the cursor,
    // holds the first cell of the group for the next one.
    if let next = buffer.leadingColumn(after: last, row: row, before: end),
      encoding.mayJoin(buffer, row: row, first, next)
    {
      erase(1, from: TerminalPosition(column: next, row: row), into: &bytes)
    }
    return last + 1
  }

  /// Writes neighbouring cells whose graphemes a terminal would join if it received them
  /// one after the other, so that each stays in its own.
  ///
  /// A terminal that clusters compares a character with the cell before the cursor, so
  /// placing the cursor between the two is not enough. The cells are written from the
  /// last to the first, each while the cell before it is empty. Erased cells are needed,
  /// not spaces: a space takes a skin tone or a mark.
  private mutating func encode(
    joining columns: ClosedRange<Int>,
    row: Int,
    from buffer: Buffer,
    end: inout Int,
    encoding: CellEncoding,
    into bytes: inout [UInt8]
  ) {
    var column = columns.upperBound
    erase(
      column - columns.lowerBound,
      from: TerminalPosition(column: columns.lowerBound, row: row), into: &bytes)
    while true {
      let position = TerminalPosition(column: column, row: row)
      encode(
        cell: buffer[row, column], at: position, columnCount: buffer.size.columns,
        end: &end,
        encoding: encoding, into: &bytes)
      guard column > columns.lowerBound,
        let previous = buffer.leadingColumn(before: column, row: row)
      else {
        return
      }
      column = previous
      erase(1, from: TerminalPosition(column: column, row: row), into: &bytes)
    }
  }

  /// Empties `count` cells from `position` and leaves the cursor there. The space written
  /// first makes an empty cell the last one written, for a terminal that compares a
  /// character with that one.
  private mutating func erase(
    _ count: Int, from position: TerminalPosition, into bytes: inout [UInt8]
  ) {
    if believedCursorPosition != position {
      ControlSequence.cursorPosition(position).encode(into: &bytes)
    }
    ControlSequence.text(" ").encode(into: &bytes)
    ControlSequence.cursorPosition(position).encode(into: &bytes)
    ControlSequence.eraseCharacters(count).encode(into: &bytes)
    believedCursorPosition = position
  }

  /// Writes one cell. A grapheme drawn past its own cells raises `end`, so that what it
  /// covered is written again.
  private mutating func encode(
    cell: Cell,
    at position: TerminalPosition,
    columnCount: Int,
    end: inout Int,
    encoding: CellEncoding,
    into bytes: inout [UInt8]
  ) {
    if believedCursorPosition != position {
      ControlSequence.cursorPosition(position).encode(into: &bytes)
      believedCursorPosition = position
    }

    let hyperlink = encoding.renderHyperlinks ? cell.style.hyperlink : nil
    hyperlinkDelta(to: hyperlink, into: &bytes)
    sgrDelta(
      from: currentStyle,
      to: cell.style,
      colorCapability: encoding.colorCapability,
      underlineRendering: encoding.underlineRendering,
      into: &bytes
    )
    currentStyle = cell.style
    currentHyperlink = hyperlink

    let current = position.column
    let row = position.row
    switch cell.content {
    case .blank:
      ControlSequence.text(" ").encode(into: &bytes)
      believedCursorPosition = TerminalPosition(column: current + 1, row: row)
    case .continuation:
      break
    case .raw(let payload):
      ControlSequence.raw(payload).encode(into: &bytes)
      believedCursorPosition = TerminalPosition(column: current + cell.width, row: row)
    case .grapheme(let grapheme):
      // Most of a screen is text that every terminal draws alike.
      if grapheme.utf8.count < 3 || grapheme.isBoxDrawing {
        ControlSequence.text(grapheme).encode(into: &bytes)
        believedCursorPosition =
          current < unsureBeforeColumn
          ? nil : TerminalPosition(column: current + cell.width, row: row)
        return
      }
      let text = terminalText(for: grapheme)
      let uncertain = uncertainAdvance(of: text, width: cell.width)
      if let uncertain, uncertain > cell.width {
        unsureBeforeColumn = max(unsureBeforeColumn, current + uncertain)
      }
      let isPerCodePoint =
        !encoding.terminalClustersGraphemes && text.unicodeScalars.count > 1
      if uncertain == nil, !isPerCodePoint {
        ControlSequence.text(text).encode(into: &bytes)
        believedCursorPosition =
          current < unsureBeforeColumn
          ? nil : TerminalPosition(column: current + cell.width, row: row)
        return
      }
      // A terminal that does not cluster advances by the width of each code point, not of
      // the grapheme, and terminals that do differ on a few graphemes. One that would carry
      // the cursor past the right margin is drawn as blanks, so the row neither wraps nor
      // scrolls the screen. Any other is drawn over blanks of its own cells, in case the
      // terminal draws it narrower than the buffer counts it, and the cells to its right
      // that it can reach are redrawn from the buffer whether they changed or not. The
      // cursor is then placed again.
      let advance = max(uncertain ?? 0, isPerCodePoint ? unclusteredAdvance(of: text) : 0)
      let blanks = ControlSequence.text(String(repeating: " ", count: cell.width))
      blanks.encode(into: &bytes)
      if current + advance > columnCount {
        believedCursorPosition = TerminalPosition(column: current + cell.width, row: row)
        return
      }
      ControlSequence.cursorPosition(position).encode(into: &bytes)
      ControlSequence.text(text).encode(into: &bytes)
      believedCursorPosition = nil
      end = max(end, min(current + max(advance, cell.width), columnCount))
    }
  }

  private mutating func hyperlinkDelta(to target: Hyperlink?, into bytes: inout [UInt8]) {
    guard currentHyperlink != target else {
      return
    }
    closeCurrentHyperlink(into: &bytes)
    if let target {
      ControlSequence.openHyperlink(target).encode(into: &bytes)
    }
  }

  private mutating func closeCurrentHyperlink(into bytes: inout [UInt8]) {
    guard currentHyperlink != nil else {
      return
    }
    ControlSequence.closeHyperlink.encode(into: &bytes)
    currentHyperlink = nil
  }

  private func terminalText(for grapheme: String) -> String {
    guard grapheme.unicodeScalars.count > 1 else {
      return grapheme
    }
    // Foundation composes some code points into a character that is not canonically the
    // same, such as a letter past U+FFFF into a Latin one; those are sent as they are.
    let composed = grapheme.precomposedStringWithCanonicalMapping
    return composed == grapheme ? composed : grapheme
  }
}

/// What decides the bytes of a frame's cells, apart from the cells.
private struct CellEncoding {
  var colorCapability: ColorCapability
  var underlineRendering: UnderlineRenderingPolicy
  var renderHyperlinks: Bool
  var terminalClustersGraphemes: Bool

  /// Whether the terminal would join `right`, the grapheme of the cell after that of
  /// `left`, to it.
  func mayJoin(_ left: String, _ right: String) -> Bool {
    // A terminal that does not cluster draws a grapheme of several code points over the
    // cells after it, which are written after it, so it cannot be written after them.
    guard graphemesMayJoin(left, right) else {
      return false
    }
    let width = terminalCellWidth(of: left)
    return (uncertainAdvance(of: left, width: width) ?? width) <= width
      && (terminalClustersGraphemes
        || left.unicodeScalars.count < 2
        || unclusteredAdvance(of: left) <= width)
  }

  /// Whether the terminal would join the cells of `row` at the columns `left` and `right`,
  /// neighbours that the renderer may both write.
  func mayJoin(_ buffer: Buffer, row: Int, _ left: Int, _ right: Int) -> Bool {
    let first = buffer[row, left]
    let second = buffer[row, right]
    guard first.diffPolicy != .opaque, second.diffPolicy != .opaque,
      // A blank cell is written as a space, which takes a mark.
      let firstGrapheme = first.writtenGrapheme,
      case .grapheme(let secondGrapheme) = second.content
    else {
      return false
    }
    return mayJoin(firstGrapheme, secondGrapheme)
  }
}

/// A grapheme just written, and the renderer's state before its bytes.
private struct WrittenGrapheme {
  var column: Int
  var grapheme: String
  var byteCount: Int
  var style: Style?
  var hyperlink: Hyperlink?
  var cursorPosition: TerminalPosition?
}

/// The cells a terminal that does not cluster advances while drawing one grapheme: each
/// code point moves the cursor by its own width.
private func unclusteredAdvance(of text: String) -> Int {
  text.unicodeScalars.reduce(0) { total, scalar in
    total + terminalAdvance(of: scalar)
  }
}

extension Buffer {
  /// The column after the last one that a terminal may draw the grapheme at `column` in,
  /// when terminals differ on it, or 0.
  fileprivate func reach(row: Int, column: Int) -> Int {
    guard case .grapheme(let grapheme) = self[row, column].content,
      let advance = uncertainAdvance(of: grapheme, width: self[row, column].width)
    else {
      return 0
    }
    return column + advance
  }

  /// The column of the cell left of `column` that holds content of its own.
  fileprivate func leadingColumn(before column: Int, row: Int) -> Int? {
    var previous = column - 1
    while previous >= 0 {
      if self[row, previous].content != .continuation {
        return previous
      }
      previous -= 1
    }
    return nil
  }

  /// The column of the cell right of `column` and before `end` that holds content of its
  /// own.
  fileprivate func leadingColumn(after column: Int, row: Int, before end: Int) -> Int? {
    var next = column + 1
    while next < end {
      if self[row, next].content != .continuation {
        return next
      }
      next += 1
    }
    return nil
  }
}

extension Cell {
  /// The grapheme this holds, if it may join a neighbour: one of one byte is ASCII and
  /// joins nothing.
  fileprivate var joinableGrapheme: String? {
    guard case .grapheme(let grapheme) = content, grapheme.utf8.count > 1 else {
      return nil
    }
    return grapheme
  }

  /// The text the renderer writes for this cell, `nil` for a raw or covered one.
  fileprivate var writtenGrapheme: String? {
    switch content {
    case .blank:
      " "
    case .grapheme(let grapheme):
      grapheme
    case .continuation, .raw:
      nil
    }
  }

  fileprivate var isRaw: Bool {
    if case .raw = content {
      return true
    }
    return false
  }
}
