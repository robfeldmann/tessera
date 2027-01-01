import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

/// How the text of an editable field is divided into rows.
package enum TextEditLines: Equatable, Sendable {
  /// Each source line is one row, as long as it needs to be; the field scrolls sideways.
  case multiple
  /// The whole text is one row, and a line break in it draws as a space.
  case single
  /// Each source line wraps to a field this many cells wide, as ``TextRows`` wraps it.
  ///
  /// The text wraps one cell short of the field, so a caret at the end of a full row has a
  /// cell of its own.
  case wrapped(columns: Int)
}

/// One source line of an editable text: what it draws, and where each of its characters and
/// rows stands in it.
///
/// Every offset is a count of UTF-8 bytes from the start of the line, and every column a
/// count of cells from the start of its row.
package struct TextEditLine: Equatable, Sendable {
  /// A character of the line: where it starts in the source and in the drawn string, and the
  /// cells before it when the line is laid out as one row.
  fileprivate struct Stop: Equatable {
    var offset: Int
    var drawnOffset: Int
    var cell: Int
  }

  /// A row of the line. Its characters run to the start of the next row, so they include the
  /// spaces dropped at the wrap; `drawn` are the ones that take cells.
  fileprivate struct Row: Equatable {
    var characters: Range<Int>
    var drawn: Range<Int>
  }

  /// The cells between two tab stops. They are counted from the start of the source line,
  /// so a tab is as wide after a wrap as before one.
  package static let tabWidth = 4

  /// The bytes of the line in the source, its line break included.
  fileprivate let byteCount: Int
  /// The line as it draws: a tab as spaces, a line break of a single-row text as a space,
  /// and any other control character as U+FFFD.
  fileprivate let drawn: String
  /// The line's characters, then its end.
  fileprivate let stops: [Stop]
  fileprivate var rows: [Row]
  /// The most cells a caret may stand from the start of a row.
  fileprivate var caretLimit: Int

  /// The number of rows the line takes, at least one.
  package var rowCount: Int { rows.count }

  /// The offset of the line's end, before its line break.
  package var end: Int { stops[stops.count - 1].offset }

  /// The cells of the line's widest row.
  fileprivate var width: Int {
    rows.reduce(0) {
      max($0, stops[$1.drawn.upperBound].cell - stops[$1.drawn.lowerBound].cell)
    }
  }

  /// Lays out `source`, one source line without its line break, which takes `breakBytes`.
  /// Every character draws as `mask` when there is one.
  fileprivate init(
    _ source: Substring, breakBytes: Int, lines: TextEditLines, mask: Character? = nil
  ) {
    var drawn = ""
    var stops: [Stop] = []
    var offset = 0
    var cell = 0
    var followsSpaces = false
    for sourceCharacter in source {
      let character = mask ?? sourceCharacter
      // A mark that stood apart after a tab would join the space drawn for the tab.
      if followsSpaces, " \(character)".count == 1 {
        drawn.append("\u{200B}")
      }
      stops.append(Stop(offset: offset, drawnOffset: drawn.utf8.count, cell: cell))
      offset += sourceCharacter.utf8.count
      if character == "\t" || character.isLineFeed {
        let width = character == "\t" ? Self.tabWidth - cell % Self.tabWidth : 1
        drawn.append(contentsOf: repeatElement(" ", count: width))
        cell += width
        followsSpaces = true
        continue
      }
      // Such as a lone carriage return, which no cell stores and which ends no line here.
      if character.unicodeScalars.first?.isControl == true {
        drawn.append("\u{FFFD}")
        cell += 1
        followsSpaces = true
        continue
      }
      followsSpaces = false
      // An editor ends a line only at a line feed, so a line or paragraph separator goes to
      // the wrap as a tab: a space of no cells.
      drawn.append(character.endsTextLine ? "\t" : character)
      let grapheme = String(character)
      cell += storedCellWidth(of: grapheme) ?? 0
    }
    stops.append(Stop(offset: offset, drawnOffset: drawn.utf8.count, cell: cell))

    byteCount = offset + breakBytes
    self.drawn = drawn
    self.stops = stops
    rows = []
    caretLimit = .max
    wrap(to: lines)
  }

  /// Divides the line's characters into the rows of `lines`.
  fileprivate mutating func wrap(to lines: TextEditLines) {
    let characters = 0..<(stops.count - 1)
    guard case .wrapped(let columns) = lines else {
      caretLimit = .max
      rows = [Row(characters: characters, drawn: characters)]
      return
    }

    caretLimit = max(columns - 1, 1)
    guard stops[stops.count - 1].cell > caretLimit else {
      rows = [Row(characters: characters, drawn: characters)]
      return
    }
    let parts = TextRows(drawn).wrappedRows(in: caretLimit).map { range in
      let start = drawn.utf8.distance(from: drawn.startIndex, to: range.lowerBound)
      let end = drawn.utf8.distance(from: drawn.startIndex, to: range.upperBound)
      return stops.partitioningIndex {
        $0.drawnOffset >= start
      }..<stops.partitioningIndex { $0.drawnOffset >= end }
    }
    // Text drops a line's leading spaces when its first word does not fit after them. A
    // person typing them must see them and the caret behind them, so here they take a row.
    // What draws no cell, such as a zero width space, takes none.
    let dropped = parts.first?.lowerBound ?? 0
    let indent = dropped > 0 && stops[dropped].cell > 0 ? dropped : 0
    rows = parts.indices.map { index in
      let start = index == 0 ? indent : parts[index].lowerBound
      let end =
        index == parts.count - 1 ? characters.upperBound : parts[index + 1].lowerBound
      return Row(characters: start..<end, drawn: parts[index])
    }
    if indent > 0 {
      let shown = stops.partitioningIndex { $0.cell > caretLimit } - 1
      rows.insert(Row(characters: 0..<indent, drawn: 0..<min(indent, shown)), at: 0)
    }
  }

  /// The offsets a caret can take on `row`. The upper one is the start of the next row too,
  /// when the line has one.
  package func offsets(ofRow row: Int) -> ClosedRange<Int> {
    stops[rows[row].characters.lowerBound]
      .offset...stops[rows[row].characters.upperBound].offset
  }

  /// The row a caret at `offset` stands on. An offset where one row ends and the next begins
  /// is on the later row, unless `holdsRowEnd`.
  package func row(of offset: Int, holdsRowEnd: Bool) -> Int {
    let next = rows.partitioningIndex { stops[$0.characters.lowerBound].offset > offset }
    let row = max(next - 1, 0)
    return holdsRowEnd && row > 0
      && stops[rows[row].characters.lowerBound].offset == offset
      ? row - 1 : row
  }

  /// The column of a caret at `offset` on `row`.
  ///
  /// A caret in the spaces dropped at a wrap stands after the row's last cell, no further
  /// than the wrap.
  package func column(of offset: Int, row: Int) -> Int {
    let stop = stops.partitioningIndex { $0.offset >= offset }
    return min(
      max(stops[stop].cell - stops[rows[row].drawn.lowerBound].cell, 0), caretLimit)
  }

  /// The offset on `row` nearest to `column`: before a character when the column is in its
  /// first half, after it when it is in the second, and never inside it.
  package func offset(nearest column: Int, row: Int) -> Int {
    let (start, end, cell) = character(at: column, row: row)
    return (cell - start.cell) * 2 >= end.cell - start.cell ? end.offset : start.offset
  }

  /// The offset of the character of `row` drawn at `column`, or of the row's end when the
  /// column is past it.
  fileprivate func offset(at column: Int, row: Int) -> Int {
    let (start, end, cell) = character(at: column, row: row)
    return cell < end.cell ? start.offset : end.offset
  }

  /// The stops around `column` on `row`, and the column as a cell of the line. The two are one
  /// before the first character, and they are those of the last one after it.
  private func character(at column: Int, row: Int) -> (start: Stop, end: Stop, cell: Int)
  {
    let row = rows[row]
    let cell = stops[row.drawn.lowerBound].cell + max(column, 0)
    let next = stops[row.characters].partitioningIndex { $0.cell > cell }
    let start = max(next - 1, row.drawn.lowerBound)
    return (stops[start], stops[max(next, row.drawn.lowerBound)], cell)
  }

  /// The cells of the character a caret at `offset` stands on, or one where it stands on none.
  fileprivate func cells(under offset: Int, row: Int) -> Int {
    let stop = stops.partitioningIndex { $0.offset >= offset }
    guard stop < rows[row].drawn.upperBound else {
      return 1
    }
    return max(stops[stop + 1].cell - stops[stop].cell, 1)
  }
}

/// The rows of an editable text, and the places a caret can stand in them.
///
/// A layout is derived from the text it was made for and can be made again at any time. One
/// that is kept and given each new text by ``update(to:)`` measures and wraps only the source
/// lines that changed. Each of those is laid out whole, so the cost of a key grows with the
/// length of its line: a line of ten thousand characters takes milliseconds, and one of a
/// hundred thousand most of the time between two repeats of a held key.
package struct TextEditLayout: Equatable, Sendable {
  /// The cells of one row that show through a viewport.
  package struct VisibleRow: Equatable {
    /// The cells from the viewport's leading edge to the first character shown whole: a
    /// character the edge would cut in half is left out, and its cells stay blank.
    package var column: Int
    /// The characters shown, as they draw: a tab is spaces.
    package var content: Substring
    /// Where those characters are in the text, in UTF-8 bytes.
    package var range: Range<Int>
  }

  /// The text the rows were made for.
  package private(set) var text: String
  /// How the text is divided into rows.
  package private(set) var lines: TextEditLines
  /// The number of rows, at least one.
  package private(set) var rowCount = 0
  /// The cells of the widest row.
  package private(set) var width = 0
  /// The character every one of the text's draws as, when the text is a secret.
  private let mask: Character?
  private var sourceLines: [TextEditLine]

  /// The number of source lines, at least one.
  package var lineCount: Int { sourceLines.count }

  /// Lays out all of `text`.
  package init(_ text: String, lines: TextEditLines) {
    self.init(text, lines: lines, mask: nil)
  }

  /// Lays out `text` as one row that draws `mask` for each character and tells nothing of it
  /// but their number. A masked text has one row, so the caret never moves between rows it
  /// draws differently.
  package init(masking text: String, with mask: Character) {
    self.init(text, lines: .single, mask: mask)
  }

  private init(_ text: String, lines: TextEditLines, mask: Character?) {
    self.text = text
    self.lines = lines
    self.mask = mask
    sourceLines = Self.lay(
      out: text, bytes: 0..<text.utf8.count, lines: lines, mask: mask)
    measure()
  }

  /// Lays out the source lines whose bytes are `bytes`, which end after a line break or at
  /// the end of the text.
  private static func lay(
    out text: String, bytes: Range<Int>, lines: TextEditLines, mask: Character?
  ) -> [TextEditLine] {
    var laidOut: [TextEditLine] = []
    var start = bytes.lowerBound
    while start < bytes.upperBound || (start == text.utf8.count && laidOut.isEmpty) {
      let line = lines.sourceLine(at: start, in: text)
      laidOut.append(TextEditLine(line, in: text, lines: lines, mask: mask))
      guard line.next > line.end else {
        return laidOut
      }
      start = line.next
    }
    if start == text.utf8.count {
      laidOut.append(TextEditLine("", breakBytes: 0, lines: lines))
    }
    return laidOut
  }

  /// This text in the rows of `lines`, its lines' characters shared with this layout, which
  /// reads none of them again. Nothing when the two differ in more than where rows end.
  package func rewrapped(to lines: TextEditLines) -> Self? {
    guard mask == nil, self.lines != .single, lines != .single else {
      return nil
    }
    var layout = self
    layout.lines = lines
    for index in layout.sourceLines.indices {
      layout.sourceLines[index].wrap(to: lines)
    }
    layout.measure()
    return layout
  }

  /// Makes the rows those of `text`, laying out only the source lines the change touches.
  ///
  /// The two texts are compared byte by byte and the untouched lines are kept, so an edit
  /// costs its own line, and a comparison of memory for the rest.
  ///
  /// Returns the number of source lines it laid out.
  @discardableResult
  package mutating func update(to text: String) -> Int {
    // The layout is asked for many times between two edits, and comparing a long text with
    // itself byte by byte is most of what a key would then cost.
    if self.text.hasSameBytes(as: text) {
      return 0
    }
    let change = TextEditChange(from: self.text, to: text)
    guard !change.isEmpty else {
      return 0
    }

    var first = 0
    var start = 0
    while start + sourceLines[first].byteCount <= change.old.lowerBound,
      first < sourceLines.count - 1
    {
      start += sourceLines[first].byteCount
      first += 1
    }
    var end = start
    var last = first
    while end + sourceLines[last].byteCount <= change.old.upperBound,
      last < sourceLines.count - 1
    {
      end += sourceLines[last].byteCount
      last += 1
    }
    end += sourceLines[last].byteCount
    let bytes = start..<(end + text.utf8.count - self.text.utf8.count)
    let isLastLine = last == sourceLines.count - 1
    var laidOut = Self.lay(out: text, bytes: bytes, lines: lines, mask: mask)
    if !isLastLine, bytes.upperBound == text.utf8.count {
      // The empty line after the text's last line break is one of the lines kept.
      laidOut.removeLast()
    }
    sourceLines.replaceSubrange(first...last, with: laidOut)
    self.text = text
    measure()
    return laidOut.count
  }

  /// The source line that `row` shows, or the last one for a row past the end: its place
  /// among the lines, its first row, the rows it takes, and the cells its last row fills.
  package func line(
    atRow row: Int
  ) -> (index: Int, firstRow: Int, rowCount: Int, endColumn: Int) {
    var index = 0
    var firstRow = 0
    while row >= firstRow + sourceLines[index].rowCount, index < sourceLines.count - 1 {
      firstRow += sourceLines[index].rowCount
      index += 1
    }
    let line = sourceLines[index]
    let endColumn = line.column(of: line.end, row: line.rowCount - 1)
    return (index, firstRow, line.rowCount, endColumn)
  }

  private mutating func measure() {
    rowCount = 0
    width = 0
    for line in sourceLines {
      rowCount += line.rowCount
      width = max(width, line.width)
    }
  }

  /// Where the caret of `state` stands, in cells from the text's first row and column.
  package func position(of state: TextEditState) -> TerminalPosition {
    let place = place(of: state)
    let line = sourceLines[place.line]
    return TerminalPosition(
      column: line.column(of: place.offset, row: place.row),
      row: place.firstRow + place.row)
  }

  /// The first row of the source line at `index`, counted from zero, or of the last one when
  /// there are fewer.
  package func firstRow(ofLine index: Int) -> Int {
    sourceLines.prefix(min(max(index, 0), sourceLines.count - 1))
      .reduce(0) { $0 + $1.rowCount }
  }

  /// The characters of `row` that show in `columns` cells after the first `reveal` ones.
  package func visible(row: Int, reveal: Int, columns: Int) -> VisibleRow {
    var line = 0
    var start = 0
    var rest = row
    while rest >= sourceLines[line].rowCount, line < sourceLines.count - 1 {
      rest -= sourceLines[line].rowCount
      start += sourceLines[line].byteCount
      line += 1
    }
    let source = sourceLines[line]
    let drawn = source.rows[min(rest, source.rowCount - 1)].drawn
    let stops = source.stops
    let leading = stops[drawn.lowerBound].cell + reveal
    let trailing = leading + max(columns, 0)
    let shown = stops[drawn.lowerBound...drawn.upperBound]
    let first = min(shown.partitioningIndex { $0.cell >= leading }, drawn.upperBound)
    // The last stop at or before the trailing edge ends the last character that fits whole.
    let last = max(shown.partitioningIndex { $0.cell > trailing } - 1, first)
    let utf8 = source.drawn.utf8
    let from = utf8.index(utf8.startIndex, offsetBy: stops[first].drawnOffset)
    let to = utf8.index(utf8.startIndex, offsetBy: stops[last].drawnOffset)
    return VisibleRow(
      column: min(max(stops[first].cell - leading, 0), max(columns, 0)),
      content: source.drawn[from..<to],
      range: (start + stops[first].offset)..<(start + stops[last].offset))
  }

  /// What the characters of `range`, all on one row, draw as, and the cell from the start of
  /// that row where the first one does.
  package func drawn(_ range: Range<Int>) -> (text: String, column: Int) {
    var start = 0
    for line in sourceLines {
      guard range.lowerBound >= start + line.byteCount, line != sourceLines.last else {
        let stops = line.stops
        let first = stops.partitioningIndex { $0.offset >= range.lowerBound - start }
        let last = stops.partitioningIndex { $0.offset >= range.upperBound - start }
        guard first < last, last < stops.count else {
          return ("", 0)
        }
        let row = line.rows.last { $0.drawn.lowerBound <= first }
        let utf8 = line.drawn.utf8
        let from = utf8.index(utf8.startIndex, offsetBy: stops[first].drawnOffset)
        let to = utf8.index(utf8.startIndex, offsetBy: stops[last].drawnOffset)
        return (
          String(line.drawn[from..<to]),
          stops[first].cell - stops[row?.drawn.lowerBound ?? 0].cell
        )
      }
      start += line.byteCount
    }
    return ("", 0)
  }

  /// The offset in the text of the character drawn at `position`, or of its row's end when it
  /// is past it, and whether that is the end of a row that goes on, which is the start of the
  /// next row as well. A position past the last row is on the last one.
  package func offset(at position: TerminalPosition) -> (offset: Int, holdsRowEnd: Bool) {
    var start = 0
    var rest = max(position.row, 0)
    for (index, line) in sourceLines.enumerated() {
      if rest < line.rowCount || index == sourceLines.count - 1 {
        let row = min(rest, line.rowCount - 1)
        let offset = line.offset(at: position.column, row: row)
        return (start + offset, line.row(of: offset, holdsRowEnd: false) != row)
      }
      rest -= line.rowCount
      start += line.byteCount
    }
    return (start, false)
  }

  /// The scroll nearest to `reveal` that a viewport of `size` allows: never past the last row,
  /// or past the cell after the widest row. A viewport with no cells keeps `reveal`.
  package func clamped(
    _ reveal: TerminalPosition, in size: TerminalSize
  ) -> TerminalPosition {
    guard size.columns > 0, size.rows > 0 else {
      return reveal
    }
    let row = min(max(reveal.row, 0), max(rowCount - size.rows, 0))
    if case .wrapped = lines {
      return TerminalPosition(column: 0, row: row)
    }
    let column = min(max(reveal.column, 0), max(width + 1 - size.columns, 0))
    return TerminalPosition(column: column, row: row)
  }

  /// The least change of `reveal` that shows the caret of `state` in a viewport of `size`.
  ///
  /// The viewport scrolls no further than ``clamped(_:in:)`` allows. Its leading edge may halve
  /// a wide character, which ``visible(row:reveal:columns:)`` leaves out. A viewport with no
  /// cells reveals nothing and keeps `reveal`.
  package func reveal(
    _ reveal: TerminalPosition, showing state: TextEditState, in size: TerminalSize
  ) -> TerminalPosition {
    guard size.columns > 0, size.rows > 0 else {
      return reveal
    }

    let place = place(of: state)
    let line = sourceLines[place.line]
    let caret = position(of: state)
    let clamped = clamped(reveal, in: size)
    let row = min(max(clamped.row, caret.row - size.rows + 1), caret.row)
    if case .wrapped = lines {
      return TerminalPosition(column: 0, row: row)
    }

    let under = min(line.cells(under: place.offset, row: place.row), size.columns)
    let column = min(
      max(clamped.column, caret.column + under - size.columns), caret.column)
    return TerminalPosition(column: column, row: row)
  }

  private func place(
    of state: TextEditState
  ) -> (line: Int, firstRow: Int, row: Int, offset: Int) {
    var line = 0
    var firstRow = 0
    var offset = state.cursor
    while offset >= sourceLines[line].byteCount, line < sourceLines.count - 1 {
      offset -= sourceLines[line].byteCount
      firstRow += sourceLines[line].rowCount
      line += 1
    }
    let row = sourceLines[line].row(of: offset, holdsRowEnd: state.holdsRowEnd)
    return (line, firstRow, row, offset)
  }
}

extension TextEditLines {
  /// The source line that holds the byte at `offset`: where it starts, where it ends before
  /// its line break, and where the next one starts, which is `end` for the last line.
  ///
  /// A line break is a line feed with the carriage return before it, if any; a text of one
  /// row is one line whatever it holds.
  package func sourceLine(
    at offset: Int, in text: String
  ) -> (start: Int, end: Int, next: Int) {
    let utf8 = text.utf8
    guard self != .single else {
      return (0, utf8.count, utf8.count)
    }

    let lineFeed = UInt8(ascii: "\n")
    let position = utf8.index(utf8.startIndex, offsetBy: offset)
    let before = utf8[..<position].lastIndex(of: lineFeed)
    let start = before.map { utf8.distance(from: utf8.startIndex, to: $0) + 1 } ?? 0
    guard let lineBreak = utf8[position...].firstIndex(of: lineFeed) else {
      return (start, utf8.count, utf8.count)
    }
    let end = utf8.distance(from: utf8.startIndex, to: lineBreak)
    let hasReturn =
      end > start && utf8[utf8.index(before: lineBreak)] == UInt8(ascii: "\r")
    return (start, hasReturn ? end - 1 : end, end + 1)
  }
}

extension TextEditLine {
  /// Lays out the line of `text` that ``TextEditLines/sourceLine(at:in:)`` found.
  package init(
    _ line: (start: Int, end: Int, next: Int), in text: String, lines: TextEditLines,
    mask: Character? = nil
  ) {
    self.init(
      text[text.index(atUTF8: line.start)..<text.index(atUTF8: line.end)],
      breakBytes: line.next - line.end, lines: lines, mask: mask)
  }
}

extension String {
  /// The index `offset` UTF-8 bytes into the string, found without a walk through it.
  func index(atUTF8 offset: Int) -> Index {
    utf8.index(startIndex, offsetBy: offset)
  }
}

extension Character {
  /// Whether the character is the line break that ends a source line.
  fileprivate var isLineFeed: Bool { self == "\n" || self == "\r\n" }
}

extension RandomAccessCollection where Index == Int {
  /// The first index whose element satisfies `predicate`, or the end, when every element that
  /// does comes after every one that does not.
  fileprivate func partitioningIndex(where predicate: (Element) -> Bool) -> Int {
    var low = startIndex
    var high = endIndex
    while low < high {
      let middle = low + (high - low) / 2
      if predicate(self[middle]) {
        high = middle
      } else {
        low = middle + 1
      }
    }
    return low
  }
}
