/// Reads the text of one block into spans.
///
/// The source becomes a flat list of pieces. Emphasis, links, and images are ranges of
/// pieces, noted on the piece they start and end at, so nesting costs nothing and
/// ``MarkdownSpanBuilder`` lays them all over the text in one pass.
struct MarkdownInlineParser {
  struct Piece {
    enum Form {
      case code
      case hardBreak
      case html
      case math
      case softBreak
      case text
    }

    var form: Form
    /// The piece's text in `buffer`.
    var text: Range<Int>
    /// The part of `bytes` the text is or stands for.
    var source: Range<Int>
    /// How many more ranges of each trait cover this piece than the one before it.
    var emphasis: Int32 = 0
    var strikethrough: Int32 = 0
    var strong: Int32 = 0
    /// The target in `targets` of the link or image that starts here.
    var target: Int?
  }

  /// A link or an image that covers pieces.
  struct Target {
    var end: Int
    var destination: String?
    var title: String?
    var isImage = false
    var isAddress = false
  }

  struct Delimiter {
    var piece: Int
    var mark: UInt8
    /// The marks no emphasis has used, and the marks the run was written with.
    var unused: Int
    var length: Int
    var canOpen: Bool
    var canClose: Bool
    var previous: Int?
    var next: Int?
  }

  struct Bracket {
    var piece: Int
    /// The index after the bracket.
    var start: Int
    var isImage: Bool
    /// The last delimiter before the bracket.
    var delimiter: Int?
    /// Whether another bracket opens inside this one, which leaves it no label.
    var hasBracket = false
  }

  /// The bytes that may be more than text.
  private static let marks: [Bool] = {
    var marks = [Bool](repeating: false, count: 256)
    for byte in "\n\\`*_~[]!<&$:w@".utf8 {
      marks[Int(byte)] = true
    }
    return marks
  }()

  let bytes: [UInt8]
  let origin: MarkdownOrigin
  let isOpen: Bool
  let definitions: [String: MarkdownDefinition]
  /// The labels that name no definition.
  var missing: Set<String> = []

  var buffer: [UInt8] = []
  var pieces: [Piece] = []
  var targets: [Target] = []
  var delimiters: [Delimiter] = []
  var lastDelimiter: Int?
  var brackets: [Bracket] = []
  /// The number of brackets that opened before a link, which cannot hold another.
  var spentBracketCount = 0
  /// Where the text starts that is in no piece yet.
  var textStart = 0
  /// The closing marks known to stand nowhere further on, by their first byte and length.
  var absent: Set<Int> = []
  /// The starts of the runs of backticks, by length.
  var backtickRuns: [Int: [Int]] = [:]

  /// Reads `prose`. When it is open, a mark at its end that has no partner yet is held
  /// back, and one before it reaches to the end.
  init(_ prose: MarkdownDraft.Prose, definitions: [String: MarkdownDefinition]) {
    var bytes = prose.text.bytes
    origin = prose.text.origin
    isOpen = prose.isOpen
    if isOpen {
      bytes.removeSubrange(Self.heldBack(bytes)...)
    }
    while let last = bytes.last, MarkdownByte.isWhitespace(last) {
      bytes.removeLast()
    }
    self.bytes = bytes
    self.definitions = definitions
    buffer.reserveCapacity(bytes.count)
  }

  /// The start of the run of marks at the end of `bytes` that may be the start of a
  /// longer one, or of emphasis.
  private static func heldBack(_ bytes: [UInt8]) -> Int {
    guard let last = bytes.last,
      last == MarkdownByte.star || last == MarkdownByte.underscore
        || last == MarkdownByte.tilde || last == MarkdownByte.backtick
    else {
      return bytes.count
    }
    var start = bytes.count
    while start > 0, bytes[start - 1] == last {
      start -= 1
    }
    var escapes = 0
    while start > escapes, bytes[start - escapes - 1] == MarkdownByte.backslash {
      escapes += 1
    }
    return escapes.isMultiple(of: 2) ? start : start + 1
  }

  mutating func spans() -> [MarkdownSpan] {
    let marks = Self.marks
    var index = 0
    while index < bytes.count {
      if marks[Int(bytes[index])] {
        index = readMark(at: index) ?? index + 1
      } else {
        index += 1
      }
    }
    flushText(upTo: bytes.count)
    matchDelimiters(after: nil)
    if isOpen {
      reachToEnd()
    }
    return MarkdownSpanBuilder(
      pieces: pieces, targets: targets, buffer: buffer, origin: origin
    ).build()
  }

  /// Reads what the byte at `start` marks, and returns the index after it; `nil` when the
  /// byte is text.
  private mutating func readMark(at start: Int) -> Int? {
    switch bytes[start] {
    case MarkdownByte.newline:
      return readLineBreak(at: start)
    case MarkdownByte.backslash:
      return readEscape(at: start)
    case MarkdownByte.backtick:
      return readCode(at: start)
    case MarkdownByte.star, MarkdownByte.underscore, MarkdownByte.tilde:
      return readDelimiters(at: start)
    case MarkdownByte.openBracket:
      return openBracket(at: start, isImage: false)
    case MarkdownByte.bang:
      return start + 1 < bytes.count && bytes[start + 1] == MarkdownByte.openBracket
        ? openBracket(at: start, isImage: true) : nil
    case MarkdownByte.closeBracket:
      return closeBracket(at: start)
    case MarkdownByte.openAngle:
      return readAngle(at: start)
    case MarkdownByte.ampersand:
      guard let reference = MarkdownEntities.reference(in: bytes, at: start) else {
        return nil
      }
      flushText(upTo: start)
      let from = buffer.count
      buffer.append(contentsOf: UTF8.encode(reference.scalar) ?? .init())
      pieces.append(
        Piece(form: .text, text: from..<buffer.count, source: start..<reference.end))
      textStart = reference.end
      return reference.end
    case MarkdownByte.dollar:
      return readDollar(at: start)
    case MarkdownByte.colon:
      return readAddress(aroundColon: start)
    case MarkdownByte.at:
      return readAddress(aroundAt: start)
    default:
      return readAddress(atHost: start)
    }
  }

  // MARK: Pieces

  /// Makes the text before `end` that is in no piece yet a piece.
  mutating func flushText(upTo end: Int) {
    if end > textStart {
      appendPiece(.text, textStart..<end)
    }
  }

  /// Appends the source `range` as a piece, and reads on after it.
  private mutating func appendPiece(_ form: Piece.Form, _ range: Range<Int>) {
    let start = buffer.count
    buffer.append(contentsOf: bytes[range])
    pieces.append(Piece(form: form, text: start..<buffer.count, source: range))
    textStart = range.upperBound
  }

  /// Appends the text before `range`, then `range` as a piece, and returns the index
  /// after it.
  @discardableResult
  mutating func read(_ form: Piece.Form, _ range: Range<Int>) -> Int {
    flushText(upTo: range.lowerBound)
    appendPiece(form, range)
    return range.upperBound
  }

  /// Appends the text before `range`, then `range` as a link to `destination`.
  mutating func readAddress(_ range: Range<Int>, to destination: String) -> Int {
    read(.text, range)
    pieces[pieces.count - 1].target = targets.count
    targets.append(Target(end: pieces.count, destination: destination, isAddress: true))
    return range.upperBound
  }

  private mutating func readLineBreak(at start: Int) -> Int {
    var end = start
    while end > textStart, MarkdownByte.isBlank(bytes[end - 1]) {
      end -= 1
    }
    let isHard = start - end >= 2 && !bytes[end..<start].contains(MarkdownByte.tab)
    flushText(upTo: end)
    appendPiece(isHard ? .hardBreak : .softBreak, start..<start + 1)
    return start + 1
  }

  private mutating func readEscape(at start: Int) -> Int? {
    let next = start + 1
    guard next < bytes.count else {
      return nil
    }
    if bytes[next] == MarkdownByte.newline {
      flushText(upTo: start)
      appendPiece(.hardBreak, next..<next + 1)
      return next + 1
    }
    guard MarkdownByte.isPunctuation(bytes[next]) else {
      return nil
    }
    if bytes[next] == MarkdownByte.openParen, let end = end(of: "\\)", from: next + 1) {
      return read(.math, start..<end)
    }
    if bytes[next] == MarkdownByte.openBracket, let end = end(of: "\\]", from: next + 1) {
      return read(.math, start..<end)
    }
    flushText(upTo: start)
    appendPiece(.text, next..<next + 1)
    return next + 1
  }

  /// Reads a formula between single or double dollar signs. No letter or digit follows
  /// it, and a single sign has no blank inside it, so that prices and names of variables
  /// are text.
  private mutating func readDollar(at start: Int) -> Int? {
    if bytes.hasMarkdown("$$", at: start) {
      guard let end = end(of: "$$", from: start + 2), end > start + 4,
        !isAlphanumeric(at: end)
      else {
        return start + 2
      }
      return read(.math, start..<end)
    }
    guard start + 1 < bytes.count, !MarkdownByte.isWhitespace(bytes[start + 1]) else {
      return nil
    }
    var index = start + 1
    while index < bytes.count, bytes[index] != MarkdownByte.dollar {
      index += bytes[index] == MarkdownByte.backslash ? 2 : 1
    }
    guard index < bytes.count, !MarkdownByte.isWhitespace(bytes[index - 1]),
      !isAlphanumeric(at: index + 1)
    else {
      return nil
    }
    return read(.math, start..<index + 1)
  }

  private func isAlphanumeric(at index: Int) -> Bool {
    index < bytes.count && MarkdownByte.isAlphanumeric(bytes[index])
  }

  /// The index after the next `mark` from `start` on.
  mutating func end(of mark: StaticString, from start: Int) -> Int? {
    let count = mark.utf8CodeUnitCount
    let key = Int(mark.utf8Start[0]) << 16 | Int(mark.utf8Start[count - 1]) << 8 | count
    guard !absent.contains(key) else {
      return nil
    }
    var index = start
    while index + count <= bytes.count {
      if bytes.hasMarkdown(mark, at: index) {
        return index + count
      }
      index += 1
    }
    absent.insert(key)
    return nil
  }

  private mutating func readCode(at start: Int) -> Int {
    let contentStart = bytes.skippingMarkdown(from: start) { $0 == MarkdownByte.backtick }
    let count = contentStart - start
    if backtickRuns.isEmpty {
      findBacktickRuns(from: start)
    }
    let runs = backtickRuns[count] ?? []
    let run = runs.partitioningIndex { $0 >= contentStart }
    guard run < runs.count || isOpen else {
      return contentStart
    }
    let close = run < runs.count ? runs[run] : bytes.count
    var content = contentStart..<close
    if content.count > 2, isCodeBlank(content.lowerBound),
      isCodeBlank(content.upperBound - 1),
      !content.allSatisfy(isCodeBlank)
    {
      content = content.lowerBound + 1..<content.upperBound - 1
    }
    flushText(upTo: start)
    appendPiece(.code, content)
    textStart = min(bytes.count, close + count)
    return textStart
  }

  private func isCodeBlank(_ index: Int) -> Bool {
    bytes[index] == MarkdownByte.space || bytes[index] == MarkdownByte.newline
  }

  private mutating func findBacktickRuns(from start: Int) {
    var runs: [Int: [Int]] = [:]
    var index = start
    while index < bytes.count {
      let end = bytes.skippingMarkdown(from: index) { $0 == MarkdownByte.backtick }
      if end > index {
        runs[end - index, default: []].append(index)
      }
      index = end + 1
    }
    backtickRuns = runs
  }
}
