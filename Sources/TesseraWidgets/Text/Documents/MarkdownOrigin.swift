/// Where the characters of a text stand in the source it was read from.
///
/// Offsets count UTF-8 units: those in the text from its start, and those in the source
/// from the start of the whole source. The text keeps the order of the source, which may
/// hold marks, escapes, and indents between two of its characters, and a longer spelling
/// of one, such as `&amp;`.
///
/// `String` converts an offset to UTF-16 units and back without a table of its own:
///
/// ```swift
/// let index = source.utf8.index(source.startIndex, offsetBy: offset)
/// let place = source.utf16.distance(from: source.startIndex, to: index)
/// ```
package struct MarkdownOrigin: Equatable, Sendable {
  /// A part of the text that stands in one place. It is there letter for letter when
  /// both have the same length, and otherwise all of it stands for all of its source.
  private struct Piece: Equatable, Sendable {
    /// Where the piece starts in the text; it ends where the next one starts.
    var text: Int
    var source: Range<Int>
  }

  /// The source from the text's first character to its last.
  package private(set) var range: Range<Int>

  private var length = 0
  /// The parts of the text, or none when the text is all one part.
  private var pieces: [Piece] = []

  /// The parts of the source the text stands for, in order.
  var sources: [Range<Int>] {
    pieces.isEmpty ? [range] : pieces.map(\.source)
  }

  /// The origin of a text without characters, which would stand at `offset`.
  package init(at offset: Int = 0) {
    range = offset..<offset
  }

  /// The source of the characters in `text`, with the marks between them and without
  /// those around them. A range without characters gives the place of the character
  /// after it.
  package func source(of text: Range<Int>) -> Range<Int> {
    let text = text.clamped(to: 0..<length)
    guard text.lowerBound < length else {
      return range.upperBound..<range.upperBound
    }
    let first = piece(pieceIndex(at: text.lowerBound))
    let start = first.source(from: text.lowerBound)
    guard !text.isEmpty else {
      return start..<start
    }
    let last = piece(pieceIndex(at: text.upperBound - 1))
    return start..<last.source(upTo: text.upperBound)
  }

  /// The characters that came from `source`; none when it holds only marks, or lies
  /// outside of the text. A range without source gives the place in the text where the
  /// next character stands.
  package func text(of source: Range<Int>) -> Range<Int> {
    let source = source.clamped(to: range)
    let first = firstPiece { $0.upperBound > source.lowerBound }
    guard first < max(1, pieces.count), range.upperBound > source.lowerBound else {
      return length..<length
    }
    let start = piece(first).text(from: source.lowerBound)
    let last = firstPiece { $0.lowerBound >= source.upperBound } - 1
    guard !source.isEmpty, last >= first else {
      return start..<start
    }
    return start..<max(start, piece(last).text(upTo: source.upperBound))
  }

  /// Adds `count` units of text that stand for `source`, which follows the source so far.
  mutating func append(_ count: Int, from source: Range<Int>) {
    guard count > 0 else {
      return
    }
    defer { length += count }
    guard length > 0 else {
      range = source
      pieces = count == source.count ? [] : [Piece(text: 0, source: source)]
      return
    }
    let last = piece(max(1, pieces.count) - 1)
    let goesOn =
      count == source.count && last.isExact && last.source.upperBound == source.lowerBound
    if !goesOn {
      if pieces.isEmpty {
        pieces.append(Piece(text: 0, source: range))
      }
      pieces.append(Piece(text: length, source: source))
    } else if !pieces.isEmpty {
      pieces[pieces.count - 1].source = last.source.lowerBound..<source.upperBound
    }
    range = range.lowerBound..<source.upperBound
  }

  /// Adds the characters `text` of another text.
  mutating func append(_ text: Range<Int>, of other: Self) {
    guard !text.isEmpty else {
      return
    }
    var index = other.pieceIndex(at: text.lowerBound)
    var start = text.lowerBound
    while start < text.upperBound {
      let piece = other.piece(index)
      let end = min(piece.text.upperBound, text.upperBound)
      append(end - start, from: piece.source(from: start)..<piece.source(upTo: end))
      start = end
      index += 1
    }
  }

  private func piece(_ index: Int) -> MarkdownOriginPart {
    guard !pieces.isEmpty else {
      return MarkdownOriginPart(text: 0..<length, source: range)
    }
    let end = index + 1 < pieces.count ? pieces[index + 1].text : length
    return MarkdownOriginPart(
      text: pieces[index].text..<end, source: pieces[index].source)
  }

  /// The index of the piece that holds the character at `offset`.
  private func pieceIndex(at offset: Int) -> Int {
    max(0, pieces.partitioningIndex { $0.text > offset } - 1)
  }

  /// The index of the first piece whose source `isPast` accepts, as it does every later.
  private func firstPiece(where isPast: (Range<Int>) -> Bool) -> Int {
    guard !pieces.isEmpty else {
      return isPast(range) ? 0 : 1
    }
    return pieces.partitioningIndex { isPast($0.source) }
  }

  /// The origin of the characters `text` alone.
  subscript(text: Range<Int>) -> Self {
    guard !text.isEmpty else {
      return Self(at: source(of: text).lowerBound)
    }
    var part = Self()
    part.append(text, of: self)
    return part
  }
}

/// A part of a text and the source it stands for.
private struct MarkdownOriginPart {
  var text: Range<Int>
  var source: Range<Int>

  /// Whether the text is in the source letter for letter.
  var isExact: Bool {
    text.count == source.count
  }

  func source(from offset: Int) -> Int {
    isExact ? source.lowerBound + offset - text.lowerBound : source.lowerBound
  }

  func source(upTo offset: Int) -> Int {
    isExact ? source.lowerBound + offset - text.lowerBound : source.upperBound
  }

  func text(from offset: Int) -> Int {
    isExact ? text.lowerBound + max(0, offset - source.lowerBound) : text.lowerBound
  }

  func text(upTo offset: Int) -> Int {
    isExact
      ? min(text.upperBound, text.lowerBound + offset - source.lowerBound)
      : text.upperBound
  }
}

extension Array {
  /// The index of the first element `isPast` accepts, when it accepts every one after it.
  func partitioningIndex(where isPast: (Element) -> Bool) -> Int {
    var low = 0
    var high = count
    while low < high {
      let middle = (low + high) / 2
      if isPast(self[middle]) {
        high = middle
      } else {
        low = middle + 1
      }
    }
    return low
  }
}
