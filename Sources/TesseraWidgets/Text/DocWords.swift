// MARK: - Words

extension MarkdownDocument {
  /// The words of the text, in order, as ranges of UTF-16 units in `source`, which this
  /// document was read from.
  ///
  /// A word is what a double click selects in a field, and may have marks inside, as in
  /// `**un**done`. A rule has no words, and neither has an image that is a block of its
  /// own. The description of an image inside a line does.
  func words(in source: String) -> [Range<Int>] {
    var reader = DocWordReader(source)
    for block in blocks {
      reader.read(block)
    }
    return reader.words
  }
}

/// Collects the words of blocks.
private struct DocWordReader {
  private(set) var words: [Range<Int>] = []

  private let source: String
  /// The place converted last, from which the next one is counted.
  private var last: (index: String.Index, offset: Int)

  init(_ source: String) {
    self.source = source
    last = (source.startIndex, 0)
  }

  mutating func read(_ block: MarkdownBlock) {
    switch block.content {
    case .callout(_, let blocks), .quote(let blocks):
      for block in blocks {
        read(block)
      }
    case .code(let code):
      read(code.text, from: code.origin)
    case .heading(_, let spans), .paragraph(let spans):
      read(spans)
    case .html(let span), .math(let span):
      read(span.text, from: span.origin)
    case .image, .rule:
      break
    case .list(let list):
      for item in list.items {
        for block in item.blocks {
          read(block)
        }
      }
    case .table(let table):
      for row in [table.header] + table.rows {
        for cell in row {
          read(cell.spans)
        }
      }
    }
  }

  /// Reads the spans as one text, since a word may go on from one to the next.
  private mutating func read(_ spans: [MarkdownSpan]) {
    guard var (text, origin) = spans.first.map({ ($0.text, $0.origin) }) else {
      return
    }
    for span in spans.dropFirst() {
      text += span.text
      origin.append(0..<span.text.utf8.count, of: span.origin)
    }
    read(text, from: origin)
  }

  private mutating func read(_ text: String, from origin: MarkdownOrigin) {
    for word in text.words(in: 0..<text.utf8.count) {
      let place = origin.source(of: word)
      // A link without text draws an address that no words of the source stand for.
      guard !place.isEmpty else {
        continue
      }
      let start = utf16Offset(place.lowerBound)
      words.append(start..<utf16Offset(place.upperBound))
    }
  }

  private mutating func utf16Offset(_ utf8Offset: Int) -> Int {
    let index = source.index(atUTF8: utf8Offset)
    last.offset += source.utf16.distance(from: last.index, to: index)
    last.index = index
    return last.offset
  }
}

// MARK: - Layout

/// Where the words of a document stand once it is laid out, which its drawing works out.
///
/// Rows and columns count from the first cell of the whole document, in view or not.
struct DocLayout: Equatable, Sendable {
  /// A word, or the part of it on one row when it is broken over several.
  struct Word: Equatable, Sendable {
    /// The whole word, as ``MarkdownDocument/words(in:)`` gives it.
    var range: Range<Int>
    var row: Int
    var columns: Range<Int>
  }

  /// The words that are drawn, in the order of the source and so from the top. One that is
  /// not, as in a table's hidden column, is left out, and no key goes to it.
  var words: [Word] = []
  /// Every row, those without words and those of comments too.
  var rowCount = 0
  /// The first row of each heading.
  var headings: [Int] = []
  /// How many rows the document has room for: all of them at its full height.
  var height = 0
  /// Which of those rows a person sees, counted from the first one drawn: all of `height`,
  /// or fewer when a view around the document shows only a part, as at the full height.
  var rowsInView = 0..<0

  /// The rows a page key moves.
  var pageRows: Int { max(1, rowsInView.count - 1) }

  /// The first part of the last word.
  private var lastWord: Word? {
    guard let last = words.last else {
      return nil
    }
    return words[words.partitioningIndex { $0.range.lowerBound >= last.range.lowerBound }]
  }

  private static func distance(_ column: Int, _ columns: Range<Int>) -> Int {
    max(columns.lowerBound - column, column - columns.upperBound + 1, 0)
  }

  /// The word at `offset` of the source, else the next one, else the last.
  func word(at offset: Int) -> Word? {
    let index = words.partitioningIndex { $0.range.upperBound > offset }
    return index < words.count ? words[index] : lastWord
  }

  /// The first word at or under `row`, else the last.
  func firstWord(from row: Int) -> Word? {
    let index = words.partitioningIndex { $0.row >= row }
    return index < words.count ? words[index] : lastWord
  }

  /// The word nearest to `column` among those on `row` but `other`: the one there, or the
  /// one the fewest cells away, the left of two.
  func word(row: Int, nearest column: Int, except other: Range<Int>? = nil) -> Word? {
    let start = words.partitioningIndex { $0.row >= row }
    let end = words.partitioningIndex { $0.row > row }
    return words[start..<end].lazy.filter { $0.range != other }.min { left, right in
      Self.distance(column, left.columns) < Self.distance(column, right.columns)
    }
  }

  /// The word `move` leads to from `word`; `nil` when there is none that way.
  func word(_ move: DocMove, from word: Word) -> Word? {
    let after = words.partitioningIndex { $0.range.lowerBound >= word.range.upperBound }
    let start = words.partitioningIndex { $0.range.upperBound > word.range.lowerBound }
    let before = start - 1
    switch move {
    case .down:
      return self.word(rows: 1, below: word, after: after)
    case .end:
      return after < words.count ? lastWord : nil
    case .home:
      return before >= 0 ? words[0] : nil
    case .left:
      return before >= 0 ? self.word(at: words[before].range.lowerBound) : nil
    case .pageDown:
      return self.word(rows: pageRows, below: word, after: after)
    case .pageUp:
      return self.word(rows: pageRows, above: word, before: before)
    case .right:
      return after < words.count ? words[after] : nil
    case .up:
      return self.word(rows: 1, above: word, before: before)
    }
  }

  /// The nearest word `rows` rows under `word`. When that row has none it is on the last
  /// one before it that has, or the first after. `after` is the index of the next word.
  private func word(rows: Int, below word: Word, after: Int) -> Word? {
    let first = max(after, words.partitioningIndex { $0.row > word.row })
    guard first < words.count else {
      return nil
    }
    let last = words.partitioningIndex { $0.row > word.row + rows } - 1
    return self.word(
      row: words[max(first, last)].row, nearest: word.columns.lowerBound,
      except: word.range)
  }

  /// As ``word(rows:below:after:)``, upwards. `before` is the index of the word before.
  private func word(rows: Int, above word: Word, before: Int) -> Word? {
    let last = min(before, words.partitioningIndex { $0.row >= word.row } - 1)
    guard last >= 0 else {
      return nil
    }
    let first = words.partitioningIndex { $0.row >= word.row - rows }
    return self.word(
      row: words[min(first, last)].row, nearest: word.columns.lowerBound,
      except: word.range)
  }
}

/// Where a key takes the reading position.
enum DocMove: CaseIterable, Equatable, Sendable {
  case down
  case end
  case home
  case left
  case pageDown
  case pageUp
  case right
  case up
}
