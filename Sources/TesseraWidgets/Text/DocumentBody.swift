import TesseraCore
import TesseraLayout
import TesseraTerminalCore

// MARK: - Rows

/// A stretch of text on a row and where it stands in the source.
struct DocumentPlacedRun: Sendable {
  var text: String
  var origin: MarkdownOrigin
  /// The cells the text takes, counted from the first cell after the row's prefix.
  var columns: Range<Int>

  /// The cells of the text that comes from `source`, UTF-8 units of the source; `nil` when
  /// none does.
  func columns(of source: Range<Int>) -> Range<Int>? {
    let part = origin.text(of: source)
    guard !part.isEmpty else {
      return nil
    }
    if part == 0..<text.utf8.count {
      return columns
    }
    let start = columns.lowerBound + cellWidth(of: text.utf8Slice(0..<part.lowerBound))
    return start..<start + cellWidth(of: text.utf8Slice(part))
  }
}

extension String {
  /// The text at `range`, UTF-8 units whose ends are at characters.
  fileprivate func utf8Slice(_ range: Range<Int>) -> String {
    let start = utf8.index(utf8.startIndex, offsetBy: range.lowerBound)
    return String(self[start..<utf8.index(start, offsetBy: range.count)])
  }
}

/// A row of a document's body.
struct DocumentRow: Sendable {
  enum Content: Sendable {
    /// The bar under the block of code or table at an index of ``DocumentBody/blocks``.
    case bar(Int)
    /// A line of the block of code at an index of ``DocumentBody/blocks``.
    case code(Int, line: Int)
    case prose([MarkdownRun])
    case rule
    /// A line of the table at an index of ``DocumentBody/blocks``.
    case table(Int, MarkdownTableWrap.Line)
  }

  var prefix: [MarkdownPrefix]
  /// The cells of the prefix.
  var lead: Int
  var content: Content
  /// The number of the block the row belongs to; `nil` for the blank row between two.
  var number: Int?
  /// The text that stands in the source, from the leading edge.
  var runs: [DocumentPlacedRun] = []

  /// The index of the block of code or table the row is of.
  var block: Int? {
    switch content {
    case .bar(let index), .code(let index, _), .table(let index, _): index
    case .prose, .rule: nil
    }
  }
}

/// A block of code or a table, which keeps its lines whole and scrolls sideways where they
/// have no room.
struct DocumentWideBlock: Sendable {
  enum Content: Sendable {
    case code(CodeState)
    case table(MarkdownTableWrap)
  }

  var content: Content
  /// The cells of its longest line.
  var total: Int
  /// The cells there are for them.
  var room: Int
  /// Its rows in the body, with the bar under it.
  var rows: Range<Int>
  /// The cells of a row with its prefix and the numbers after it.
  var width: Int

  /// The cells in view.
  var shown: Int { min(total, room) }
}

// MARK: - Body

/// The number of a comment and the words it stands after, in UTF-8 units of the source.
struct DocumentNumber: Equatable, Sendable {
  var words: Range<Int>
  var label: String
}

/// The widths a body is laid out at.
struct DocumentBodyRoom: Equatable, Sendable {
  /// The most cells of a row of prose.
  var prose: Int
  /// The most cells of a line of code or of a table.
  var blocks: Int
}

/// The body of a document laid out at one width: its rows, where the text of each stands in
/// the source, and where the words are.
final class DocumentBody: Sendable {
  /// A stretch of text in the order of the source.
  private struct Place: Sendable {
    var source: Range<Int>
    var row: Int
  }

  let rows: [DocumentRow]
  let blocks: [DocumentWideBlock]
  /// Where the words are in the rows of the body alone. Columns count from the leading
  /// edge, with every block scrolled to its start.
  let layout: DocumentLayout
  /// The cells the body takes: those of its prose, or of its widest block.
  let width: Int
  /// The labels at the end of a row of code or of a table, by row.
  let rowLabels: [Int: [String]]
  /// Every stretch of text, in the order of the source.
  private let places: [Place]
  /// The last row of each numbered block.
  private let lastRows: [Int: Int]

  /// Lays out `pieces`, with `numbers` after their words, at `room`.
  ///
  /// - Parameters:
  ///   - codes: The state of each block of code, in order.
  ///   - words: The words to place, in order, in UTF-16 and in UTF-8 units.
  init(
    _ pieces: [MarkdownPiece], numbers: [DocumentNumber], codes: [CodeState],
    words: [(range: Range<Int>, bytes: Range<Int>)], room: DocumentBodyRoom,
    charset: Charset
  ) {
    var builder = DocumentBodyBuilder(room: room, charset: charset)
    let ends = DocumentNumberPlaces(pieces, numbers: numbers)
    var codes = codes[...]
    for (index, piece) in pieces.enumerated() {
      switch piece {
      case .prose(let lines):
        builder.prose(ends.numbered(lines, in: index))
      case .code(let code, let prefix, let number):
        builder.code(
          code, state: codes.removeFirst(), prefix: prefix, number: number,
          numbers: ends.blockNumbers[index] ?? [])
      case .table(let grid, let prefix, let number):
        builder.table(
          grid, prefix: prefix, number: number,
          numbers: ends.blockNumbers[index] ?? [])
      }
    }
    let rows = builder.rows
    self.rows = rows
    blocks = builder.blocks
    var places: [Place] = []
    var lastRows: [Int: Int] = [:]
    for (index, row) in rows.enumerated() {
      places += row.runs.map { Place(source: $0.origin.range, row: index) }
      if let number = row.number {
        lastRows[number] = index
      }
    }
    // Stable by row where two have one start, as a run without marks inside does not.
    places.sort { ($0.source.lowerBound, $0.row) < ($1.source.lowerBound, $1.row) }
    self.places = places
    self.lastRows = lastRows
    rowLabels = builder.rowLabels
    width = builder.blocks.reduce(room.prose) { max($0, $1.width) }
    layout = DocumentLayout(
      words: Self.words(words, on: rows), rowCount: rows.count,
      headings: builder.headings)
  }

  private static func words(
    _ words: [(range: Range<Int>, bytes: Range<Int>)], on rows: [DocumentRow]
  ) -> [DocumentLayout.Word] {
    var parts: [DocumentLayout.Word] = []
    parts.reserveCapacity(words.count)
    for (row, content) in rows.enumerated() {
      for run in content.runs {
        let source = run.origin.range
        var index = words.partitioningIndex { $0.bytes.upperBound > source.lowerBound }
        while index < words.count, words[index].bytes.lowerBound < source.upperBound {
          let word = words[index]
          index += 1
          guard let columns = run.columns(of: word.bytes) else {
            continue
          }
          let start = content.lead + columns.lowerBound
          let end = content.lead + columns.upperBound
          if let last = parts.last, last.range == word.range, last.row == row {
            parts[parts.count - 1].columns = last.columns.lowerBound..<end
          } else {
            parts.append(
              DocumentLayout.Word(range: word.range, row: row, columns: start..<end))
          }
        }
      }
    }
    return parts.sorted {
      ($0.range.lowerBound, $0.row) < ($1.range.lowerBound, $1.row)
    }
  }

  private static func lastRow(of source: Range<Int>, in places: [Place]) -> Int? {
    let end = places.partitioningIndex { $0.source.lowerBound >= source.upperBound }
    return end > 0 ? places[end - 1].row : nil
  }

  /// The row the text at `source`, in UTF-8 units, starts on: the first after it when that
  /// has no row, else the last.
  func firstRow(of source: Range<Int>) -> Int {
    // A cell of a table may go on under a later one, but the text of each is in order.
    let start = places.partitioningIndex { $0.source.lowerBound > source.lowerBound }
    if start > 0, places[start - 1].source.upperBound > source.lowerBound {
      return places[start - 1].row
    }
    return start < places.count ? places[start].row : max(rows.count - 1, 0)
  }

  /// The last row of the block in which the text at `source` ends.
  func blockEnd(of source: Range<Int>) -> Int {
    guard let row = Self.lastRow(of: source, in: places) else {
      return max(rows.count - 1, 0)
    }
    return rows[row].number.flatMap { lastRows[$0] } ?? row
  }
}

// MARK: - Numbers

/// Which run each number stands after.
private struct DocumentNumberPlaces {
  private struct Entry {
    var source: Range<Int>
    var piece: Int
    /// The line and the run, in prose.
    var run: (line: Int, index: Int)?
    var origin: MarkdownOrigin
  }

  /// A number in a run of prose, after `offset` UTF-8 units of its text.
  private struct Insertion {
    var line: Int
    var run: Int
    var offset: Int
    var label: String
  }

  /// The numbers whose words end in a block of code or a table, in order, by piece.
  private(set) var blockNumbers: [Int: [DocumentNumber]] = [:]
  private var insertions: [Int: [Insertion]] = [:]

  init(_ pieces: [MarkdownPiece], numbers: [DocumentNumber]) {
    guard !numbers.isEmpty else {
      return
    }
    let entries = Self.entries(of: pieces)
    for number in numbers {
      var end = entries.partitioningIndex {
        $0.source.lowerBound >= number.words.upperBound
      }
      while end > 0, entries[end - 1].origin.text(of: number.words).isEmpty,
        entries[end - 1].source.lowerBound > number.words.lowerBound
      {
        end -= 1
      }
      guard end > 0 else {
        continue
      }
      let entry = entries[end - 1]
      let text = entry.origin.text(of: number.words)
      if let run = entry.run {
        insertions[entry.piece, default: []].append(
          Insertion(
            line: run.line, run: run.index, offset: text.upperBound, label: number.label))
      } else {
        blockNumbers[entry.piece, default: []].append(number)
      }
    }
  }

  private static func entries(of pieces: [MarkdownPiece]) -> [Entry] {
    var entries: [Entry] = []
    func add(_ origin: MarkdownOrigin?, piece: Int, run: (Int, Int)? = nil) {
      if let origin {
        entries.append(
          Entry(source: origin.range, piece: piece, run: run, origin: origin))
      }
    }
    for (piece, content) in pieces.enumerated() {
      switch content {
      case .code(let code, _, _):
        add(code.origin, piece: piece)
      case .prose(let lines):
        for (line, content) in lines.enumerated() {
          for (index, run) in content.runs.enumerated() {
            add(run.origin, piece: piece, run: (line, index))
          }
        }
      case .table(let grid, _, _):
        for run in grid.rows.joined().flatMap(\.runs) {
          add(run.origin, piece: piece)
        }
      }
    }
    return entries
  }

  /// `lines` with each number after its words.
  func numbered(_ lines: [MarkdownPageLine], in piece: Int) -> [MarkdownPageLine] {
    guard let insertions = insertions[piece] else {
      return lines
    }
    var lines = lines
    // From the end, so that the places before stay. Numbers at one place keep their order.
    let sorted = insertions.enumerated().sorted {
      ($0.element.line, $0.element.run, $0.element.offset, $0.offset)
        > ($1.element.line, $1.element.run, $1.element.offset, $1.offset)
    }
    for (_, insertion) in sorted {
      let run = lines[insertion.line].runs[insertion.run]
      let label = MarkdownRun(text: insertion.label, look: MarkdownLook(role: .accent))
      var parts = [run.slice(0..<insertion.offset), label]
      if insertion.offset < run.text.utf8.count {
        parts.append(run.slice(insertion.offset..<run.text.utf8.count))
      }
      lines[insertion.line].runs.replaceSubrange(
        insertion.run...insertion.run, with: parts)
    }
    return lines
  }
}

extension MarkdownRun {
  fileprivate func slice(_ range: Range<Int>) -> Self {
    MarkdownRun(text: text.utf8Slice(range), look: look, origin: origin?[range])
  }
}

// MARK: - Builder

/// The numbers at the ends of the rows of a block.
private struct DocumentRowLabels {
  /// The labels of a row, by its line in the block.
  private(set) var labels: [Int: [String]] = [:]
  /// The cells of the row with the widest.
  private(set) var width = 0

  /// Puts each of `numbers` on the last line that its words are on. `lines` has the text of
  /// each line of the block.
  init(_ numbers: [DocumentNumber], on lines: [[DocumentPlacedRun]]) {
    guard !numbers.isEmpty else {
      return
    }
    // The text of a table is not in the order of its lines.
    let starts = lines.enumerated().flatMap { line, runs in
      runs.map { (source: $0.origin.range.lowerBound, line: line) }
    }.sorted { ($0.source, $0.line) < ($1.source, $1.line) }
    for number in numbers {
      let end = starts.partitioningIndex { $0.source >= number.words.upperBound }
      labels[end > 0 ? starts[end - 1].line : 0, default: []].append(number.label)
    }
    width = labels.values.reduce(0) { max($0, cellWidth(of: $1.joined())) }
  }
}

/// Collects the rows of a body, piece by piece.
private struct DocumentBodyBuilder {
  let room: DocumentBodyRoom
  let charset: Charset
  private(set) var rows: [DocumentRow] = []
  private(set) var blocks: [DocumentWideBlock] = []
  private(set) var headings: [Int] = []
  /// The labels at the end of a row of a block, by row.
  private(set) var rowLabels: [Int: [String]] = [:]

  init(room: DocumentBodyRoom, charset: Charset) {
    self.room = room
    self.charset = charset
  }

  private static func placed(_ runs: [MarkdownRun], from column: Int)
    -> [DocumentPlacedRun]
  {
    var column = column
    return runs.compactMap { run in
      let start = column
      column += cellWidth(of: run.text)
      return run.origin.map {
        DocumentPlacedRun(text: run.text, origin: $0, columns: start..<column)
      }
    }
  }

  /// The text of a row of code, apart at each tab, whose cells are not those of its text.
  private static func placed(
    row: Int, of state: CodeState, starts: [Int], origin: MarkdownOrigin
  ) -> [DocumentPlacedRun] {
    guard case .line(let line, _) = state.row(at: row), line < starts.count else {
      return []
    }
    var runs: [DocumentPlacedRun] = []
    var text = ""
    var first = 0
    var columns = 0..<0
    func end() {
      if !text.isEmpty {
        runs.append(
          DocumentPlacedRun(
            text: text, origin: origin[first..<first + text.utf8.count], columns: columns)
        )
      }
      text = ""
    }
    state.forEachGlyph(inRow: row) { glyph in
      guard let offset = glyph.offset else {
        return
      }
      let isPlain = glyph.character != "\t"
      if !isPlain {
        end()
      }
      if text.isEmpty {
        first = starts[line] + offset
        columns = glyph.column..<glyph.column
      }
      text.append(glyph.character)
      columns = columns.lowerBound..<glyph.column + glyph.cells
      if !isPlain {
        end()
      }
    }
    end()
    return runs
  }

  mutating func prose(_ lines: [MarkdownPageLine]) {
    var last: Int?
    for row in MarkdownWrap(lines, width: room.prose, charset: charset).rows {
      if row.line != last, lines[row.line].isHeading {
        headings.append(rows.count)
      }
      last = row.line
      let lead = row.prefix.cells(in: charset)
      rows.append(
        DocumentRow(
          prefix: row.prefix, lead: lead, content: row.isRule ? .rule : .prose(row.runs),
          number: lines[row.line].block, runs: Self.placed(row.runs, from: 0)))
    }
  }

  mutating func code(
    _ code: MarkdownCode, state: CodeState, prefix: [MarkdownPrefix], number: Int,
    numbers: [DocumentNumber]
  ) {
    var starts = [0]
    for (offset, byte) in code.text.utf8.enumerated() where byte == 0x0A {
      starts.append(offset + 1)
    }
    let runs = (0..<state.rowCount).map {
      Self.placed(row: $0, of: state, starts: starts, origin: code.origin)
    }
    block(
      .code(state), total: max(state.longest, 1), runs: runs, prefix: prefix,
      number: number, labels: DocumentRowLabels(numbers, on: runs)
    ) { .code($0, line: $1) }
  }

  mutating func table(
    _ grid: MarkdownGrid, prefix: [MarkdownPrefix], number: Int, numbers: [DocumentNumber]
  ) {
    let lead = prefix.fitting(room.blocks - 2, in: charset).cells(in: charset)
    // Which numbers share a row is known once the table is wrapped, and the room they leave
    // is what it is wrapped in. More room for them wraps it again, until they have it.
    var reserved = numbers.reduce(0) { max($0, cellWidth(of: $1.label)) }
    while true {
      let columns = grid.columns(fitting: max(room.blocks - lead - reserved, 1))
      let wrap = MarkdownTableWrap(grid, widths: columns.widths, total: columns.total)
      let runs = wrap.lines.map { line in
        wrap.cells(of: line).flatMap {
          Self.placed($0.runs, from: $0.column + ($0.badge == nil ? 0 : 1))
        }
      }
      let labels = DocumentRowLabels(numbers, on: runs)
      if labels.width <= reserved {
        block(
          .table(wrap), total: wrap.total, runs: runs, prefix: prefix, number: number,
          labels: labels
        ) { .table($0, wrap.lines[$1]) }
        return
      }
      reserved = labels.width
    }
  }

  /// Adds the rows of a block, each with its `runs` and what `row` gives for the block's
  /// index and the line, and the bar under one that is too wide.
  private mutating func block(
    _ content: DocumentWideBlock.Content, total: Int, runs: [[DocumentPlacedRun]],
    prefix: [MarkdownPrefix], number: Int, labels: DocumentRowLabels,
    row: (_ index: Int, _ line: Int) -> DocumentRow.Content
  ) {
    var prefix = prefix.fitting(room.blocks - 2, in: charset)
    let lead = prefix.cells(in: charset)
    let first = rows.count
    let index = blocks.count
    for (line, runs) in runs.enumerated() {
      rowLabels[rows.count] = labels.labels[line]
      rows.append(
        DocumentRow(
          prefix: prefix, lead: lead, content: row(index, line), number: number,
          runs: runs))
      prefix = prefix.map(\.continued)
    }
    let room = max(room.blocks - lead - labels.width, 1)
    if total > room {
      rows.append(
        DocumentRow(prefix: prefix, lead: lead, content: .bar(index), number: number))
    }
    blocks.append(
      DocumentWideBlock(
        content: content, total: total, room: room, rows: first..<rows.count,
        width: lead + min(total, room) + labels.width))
  }
}
