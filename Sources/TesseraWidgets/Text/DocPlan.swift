import Synchronization
@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalCore

// MARK: - Frame

/// How a width is shared between a document's body and its margin.
struct DocFrame: Equatable, Sendable {
  static let marginWidth = 26
  /// The blank cells between the body and the margin.
  static let gap = 2
  /// The least width with a margin. Under it the comments fold into the body.
  static let leastWidth = 64
  /// The room of a block no width is offered for, which is more than any line takes.
  private static let unbounded = 1 << 20

  /// The cells offered; `nil` when the document may be as wide as it is.
  var width: Int?
  var hasMargin: Bool
  var body: DocBodyRoom

  /// The cells of a comment: the margin's, or the whole row under a block.
  var noteWidth: Int { hasMargin ? Self.marginWidth : body.blocks }

  init(width: Int?, readable: Int, hasNotes: Bool, hasScrollMark: Bool) {
    self.width = width
    let hasMargin = hasNotes && width.map { $0 >= Self.leastWidth } ?? true
    self.hasMargin = hasMargin
    let room = width.map { width in
      let cells = hasScrollMark ? width - 1 : width
      return max(hasMargin ? cells - Self.gap - Self.marginWidth : cells, 1)
    }
    body = DocBodyRoom(
      prose: min(readable, room ?? readable), blocks: room ?? Self.unbounded)
  }
}

// MARK: - Notes

/// A row of what stands beside or under the body.
enum DocNotePart: Equatable, Sendable {
  /// The button that comments on the selected words.
  case button
  /// A row of the note of the comment at an index.
  case comment(Int, line: Int)
  /// A row with the buttons of the open note.
  case controls(line: Int)
  /// A row of the open note's field.
  case field(line: Int)
  /// A row that says of the comment at an index that its words are gone.
  case mark(Int, line: Int)
}

/// A comment or the open note, and the words it is about.
struct DocNoteItem: Equatable, Sendable {
  /// What stands over the note of a comment that lost its words.
  struct Mark: Equatable, Sendable {
    /// The comment's index.
    var index: Int
    /// The rows of what it says.
    var lines: [String]
  }

  enum Content: Equatable, Sendable {
    /// The comment at an index, with the rows of its note.
    case comment(Int, lines: [String])
    /// The open note, with how many rows its field and its buttons take.
    case open(rows: Int, controls: Int)
  }

  /// In UTF-8 units of the source.
  var words: Range<Int>
  /// `nil` for a comment with its words, and for a new note.
  var mark: Mark?
  var content: Content

  var parts: [DocNotePart] {
    let marks = mark.map { mark in
      mark.lines.indices.map { DocNotePart.mark(mark.index, line: $0) }
    }
    let note: [DocNotePart] =
      switch content {
      case .comment(let index, let lines):
        lines.indices.map { .comment(index, line: $0) }
      case .open(let rows, let controls):
        (0..<rows).map { .field(line: $0) } + (0..<controls).map { .controls(line: $0) }
      }
    return (marks ?? []) + note
  }

  /// The rows of a note in `width` cells, one at least.
  static func lines(of note: String, width: Int) -> [String] {
    let paragraphs = note.split(
      omittingEmptySubsequences: false, whereSeparator: \.isNewline)
    return paragraphs.flatMap { paragraph -> [String] in
      let paragraph = String(paragraph)
      let rows = TextRows(paragraph).wrappedRows(in: max(width, 1))
      return rows.isEmpty ? [""] : rows.map { String(paragraph[$0]) }
    }
  }
}

// MARK: - Plan

/// What a plan is made from.
struct DocPlanParts: Equatable, Sendable {
  let body: DocBody
  /// The comments and the open note, in the order they stand.
  var items: [DocNoteItem]
  /// The words the Comment button is for, in UTF-8 units of the source; `nil` without it.
  var selected: Range<Int>?
  var hasMargin: Bool
  /// Whether a document without rows has one, so that there is somewhere to start.
  var keepsRow: Bool
}

/// Every row of a document: those of its body, and the comments beside or between them.
final class DocPlan: Equatable, Sendable {
  struct Row: Equatable, Sendable {
    /// The row of the body.
    var body: Int?
    var note: DocNotePart?
  }

  let parts: DocPlanParts
  let rows: [Row]
  /// Where the words are, with every row in view.
  let layout: DocLayout
  /// The first row of the open note's field.
  let fieldRow: Int?
  /// The rows of each block of code or table, with the bar under it.
  let blockRows: [Range<Int>]

  var body: DocBody { parts.body }

  /// The first cell of the comments.
  var noteColumn: Int { parts.hasMargin ? body.width + DocFrame.gap : 0 }

  /// The cells of a comment, from ``noteColumn``.
  var noteWidth: Int { width - noteColumn }

  /// The cells of the widest row.
  var width: Int {
    parts.hasMargin ? noteColumn + DocFrame.marginWidth : body.width
  }

  init(_ parts: DocPlanParts) {
    self.parts = parts
    var rows = parts.hasMargin ? Self.beside(parts) : Self.folded(parts)
    if rows.isEmpty, parts.keepsRow {
      rows = [Row()]
    }
    self.rows = rows
    fieldRow = rows.firstIndex { $0.note == .field(line: 0) }
    var layout = parts.body.layout
    var blockRows = parts.body.blocks.map(\.rows)
    if !parts.hasMargin, rows.count > parts.body.rows.count, !parts.body.rows.isEmpty {
      let places = rows.indices.filter { rows[$0].body != nil }
      layout = Self.moved(layout, to: places)
      // No comment stands between two rows of a block.
      blockRows = blockRows.map { block in
        let first = places[block.lowerBound]
        return first..<first + block.count
      }
    }
    self.blockRows = blockRows
    layout.rowCount = rows.count
    self.layout = layout
  }

  static func == (lhs: DocPlan, rhs: DocPlan) -> Bool {
    lhs === rhs || lhs.parts == rhs.parts
  }

  private static func beside(_ parts: DocPlanParts) -> [Row] {
    let body = parts.body
    var rows = body.rows.indices.map { Row(body: $0) }
    func put(_ part: DocNotePart, at row: Int) {
      while rows.count <= row {
        rows.append(Row())
      }
      rows[row].note = part
    }
    var next = 0
    for item in parts.items {
      let first = max(body.firstRow(of: item.words), next)
      let notes = item.parts
      for (index, part) in notes.enumerated() {
        put(part, at: first + index)
      }
      next = first + notes.count + 1
    }
    if let selected = parts.selected {
      // Beside a comment the button goes under it, so that no comment moves.
      var row = body.firstRow(of: selected)
      while row < rows.count, rows[row].note != nil {
        row += 1
      }
      put(.button, at: row)
    }
    return rows
  }

  private static func folded(_ parts: DocPlanParts) -> [Row] {
    let body = parts.body
    var under: [Int: [DocNotePart]] = [:]
    for item in parts.items {
      under[body.blockEnd(of: item.words), default: []] += item.parts
    }
    if let selected = parts.selected {
      under[body.blockEnd(of: selected), default: []].append(.button)
    }
    guard !under.isEmpty else {
      return body.rows.indices.map { Row(body: $0) }
    }
    guard !body.rows.isEmpty else {
      return (parts.keepsRow ? [Row()] : []) + (under[0] ?? []).map { Row(note: $0) }
    }
    var rows: [Row] = []
    for row in body.rows.indices {
      rows.append(Row(body: row))
      rows += (under[row] ?? []).map { Row(note: $0) }
    }
    return rows
  }

  /// `layout` with every row of the body at its place in `places`.
  private static func moved(_ layout: DocLayout, to places: [Int]) -> DocLayout {
    DocLayout(
      words: layout.words.map { word in
        var word = word
        word.row = places[word.row]
        return word
      }, headings: layout.headings.map { places[$0] })
  }
}

extension DocBody: Equatable {
  static func == (lhs: DocBody, rhs: DocBody) -> Bool { lhs === rhs }
}

// MARK: - Cache

extension DocNumber {
  /// The number as it is drawn: `①` to `⑳`, and in brackets after those and in ASCII.
  static func label(_ number: Int, in charset: Charset) -> String {
    guard charset != .ascii, (1...20).contains(number),
      let circled = Unicode.Scalar(0x2460 + number - 1)
    else {
      return "[\(number)]"
    }
    return String(circled)
  }
}

/// The bodies and plans of a document laid out last, so that a document is wrapped once for
/// a width and not again for each key.
///
/// The view's state and what draws it share one.
final class DocCache: Sendable {
  private struct BodyKey: Equatable {
    var room: DocBodyRoom
    var charset: Charset
    var numbers: [DocNumber]
    var hasWords: Bool
  }

  private struct Storage {
    var source = ""
    var isRead = false
    var pieces: [MarkdownPiece] = []
    var codes: [CodeViewState] = []
    var words: [(range: Range<Int>, bytes: Range<Int>)] = []
    var hasWords = false
    var bodies: [(key: BodyKey, body: DocBody)] = []
    var plans: [DocPlan] = []
    var marks: (source: String, ranges: [Range<Int>])?

    mutating func read(_ state: DocState) {
      if !isRead || !source.hasSameBytes(as: state.source) {
        self = Self()
        isRead = true
        source = state.source
        pieces = [MarkdownPiece](state.document)
        codes = pieces.compactMap { piece in
          if case .code = piece { CodeViewState() } else { nil }
        }
      }
      if hasWords != !state.words.isEmpty {
        hasWords.toggle()
        words = state.words.inUTF8(of: source)
      }
    }

    /// Colours the blocks of code, and forgets the bodies when that changed one.
    mutating func colour(in environment: EnvironmentValues) {
      var index = 0
      for piece in pieces {
        guard case .code(let code, _, _) = piece else {
          continue
        }
        var view = codes[index]
        var kind = Code(code.text)
        kind.language = code.language
        kind.wording = environment.wording
        view.highlight(kind, with: environment.syntaxHighlighter)
        view.code.reconcile(
          with: kind, tokens: view.tokens,
          tabWidth: environment.codeTabWidth.cells(for: kind.grammar), width: 1 << 20,
          height: nil)
        if view != codes[index] {
          codes[index] = view
          bodies = []
        }
        index += 1
      }
    }
  }

  /// How many of each it keeps: a layout asks for a width with the scroll mark and one
  /// without, and the width changes under a drag.
  private static let limit = 3

  private let storage = Mutex(Storage())

  /// The body of `state`, whose comments have `numbers`, in `room`.
  func body(
    of state: DocState, numbers: [DocNumber], room: DocBodyRoom,
    in environment: EnvironmentValues
  ) -> DocBody {
    storage.withLock { storage in
      storage.read(state)
      storage.colour(in: environment)
      let key = BodyKey(
        room: room, charset: environment.charset, numbers: numbers,
        hasWords: storage.hasWords)
      if let kept = storage.bodies.first(where: { $0.key == key }) {
        return kept.body
      }
      Doc.onLayout?()
      let body = DocBody(
        storage.pieces, numbers: numbers, codes: storage.codes.map(\.code),
        words: storage.words, room: room, charset: environment.charset)
      storage.bodies = [(key, body)] + storage.bodies.prefix(Self.limit - 1)
      return body
    }
  }

  /// The UTF-8 units of `source` that no text of the document stands for, in order.
  func marks(of source: String) -> [Range<Int>] {
    storage.withLock { storage in
      if let marks = storage.marks, marks.source.hasSameBytes(as: source) {
        return marks.ranges
      }
      var ranges: [Range<Int>] = []
      var end = 0
      for text in [MarkdownPiece](MarkdownDocument(source)).sources + [
        source.utf8.count..<source.utf8.count
      ] {
        if text.lowerBound > end {
          ranges.append(end..<text.lowerBound)
        }
        end = max(end, text.upperBound)
      }
      storage.marks = (source, ranges)
      return ranges
    }
  }

  func plan(_ parts: DocPlanParts) -> DocPlan {
    storage.withLock { storage in
      if let kept = storage.plans.first(where: { $0.parts == parts }) {
        return kept
      }
      let plan = DocPlan(parts)
      storage.plans = [plan] + storage.plans.prefix(Self.limit - 1)
      return plan
    }
  }
}

extension [MarkdownPiece] {
  /// The UTF-8 units of the source the text of these stands for, in order.
  fileprivate var sources: [Range<Int>] {
    flatMap { piece -> [MarkdownOrigin] in
      switch piece {
      case .code(let code, _, _): [code.origin]
      case .prose(let lines): lines.flatMap { $0.runs.compactMap(\.origin) }
      case .table(let grid, _, _):
        grid.rows.flatMap { $0.flatMap { $0.runs.compactMap(\.origin) } }
      }
    }.flatMap(\.sources).sorted { $0.lowerBound < $1.lowerBound }
  }
}

extension [Range<Int>] {
  /// These ranges of UTF-16 units of `source`, in order, each with its UTF-8 units.
  fileprivate func inUTF8(
    of source: String
  ) -> [(range: Range<Int>, bytes: Range<Int>)] {
    var index = source.startIndex
    var units = 0
    var bytes = 0
    func offset(of place: Int) -> Int {
      let next = source.utf16.index(index, offsetBy: place - units)
      bytes += source.utf8.distance(from: index, to: next)
      index = next
      units = place
      return bytes
    }
    return map { range in
      let start = offset(of: range.lowerBound)
      return (range, start..<offset(of: range.upperBound))
    }
  }
}

extension String {
  /// The UTF-8 units of `range`, which counts UTF-16 units.
  func utf8Range(ofUTF16 range: Range<Int>) -> Range<Int> {
    TextEntry.byteOffset(
      ofUTF16: range.lowerBound, in: self)..<TextEntry.byteOffset(
        ofUTF16: range.upperBound, in: self)
  }
}
