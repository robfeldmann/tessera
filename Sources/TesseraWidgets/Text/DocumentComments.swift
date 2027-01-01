import Foundation

// MARK: - Comments

/// A comment and where it stands in the source.
struct DocumentAnchoredComment: Equatable, Sendable {
  var comment: DocumentComment
  /// The comment's number, counted from 1 in the order of the words.
  var number: Int
  /// The commented words, in UTF-16 units of the source. For a comment that lost them, the
  /// words that stand in their place or nearest to it; empty in a source without words.
  var range: Range<Int>
  /// Whether the commented words are not in the source.
  var isLost = false

  /// `comments` at their `places` in `source`, whose words are `words`, in the order of
  /// the words: by where they start, then by where they end, then as the program lists them.
  static func numbered(
    _ comments: [DocumentComment], at places: [DocumentPlace?], words: [Range<Int>],
    in source: String
  ) -> [Self] {
    zip(comments, places)
      .compactMap { comment, place in
        place.map { place in
          (
            comment,
            place.isWhole
              ? place.range : standIn(for: place.range, among: words, in: source),
            !place.isWhole
          )
        }
      }
      .enumerated()
      .sorted { left, right in
        let (a, b) = (left.element.1, right.element.1)
        return (a.lowerBound, a.upperBound, left.offset)
          < (b.lowerBound, b.upperBound, right.offset)
      }
      .enumerated()
      .map { place, entry in
        Self(
          comment: entry.element.0, number: place + 1, range: entry.element.1,
          isLost: entry.element.2)
      }
  }

  /// The words of `source` that a comment stands at whose own are gone from `place`: those
  /// there now, on one line of the source, or else the nearest. A word on the same line
  /// is nearer than any on another.
  private static func standIn(
    for place: Range<Int>, among words: [Range<Int>], in source: String
  ) -> Range<Int> {
    func isOneLine(_ start: Int, _ end: Int) -> Bool {
      let units = source.utf16
      let first = units.index(units.startIndex, offsetBy: start)
      return !units[first...].prefix(end - start).contains { $0 == 0x0A || $0 == 0x0D }
    }
    let next = words.partitioningIndex { $0.upperBound > place.lowerBound }
    if next < words.count,
      words[next].lowerBound < max(place.upperBound, place.lowerBound + 1)
    {
      var last = next
      while last + 1 < words.count, words[last + 1].lowerBound < place.upperBound,
        isOneLine(words[last].upperBound, words[last + 1].lowerBound)
      {
        last += 1
      }
      return words[next].lowerBound..<words[last].upperBound
    }
    guard next > 0 else {
      return words.first ?? place
    }
    let before = words[next - 1]
    guard next < words.count else {
      return before
    }
    let after = words[next]
    let isBeforeOnLine = isOneLine(before.upperBound, place.lowerBound)
    if isBeforeOnLine != isOneLine(place.upperBound, after.lowerBound) {
      return isBeforeOnLine ? before : after
    }
    return place.lowerBound - before.upperBound <= after.lowerBound - place.upperBound
      ? before : after
  }
}

// MARK: - Search

/// The quotes to look for in a text, found by their first two bytes.
private struct DocumentQuotes {
  private static let buckets = 4_096

  /// The bytes of each quote once, however many comments have it.
  private(set) var bytes: [[UInt8]] = []
  /// Which of them each quote given is; `nil` for an empty one.
  private(set) var kinds: [Int?] = []
  /// The first of ``bytes`` of each bucket, and after each the next in its bucket; -1 for
  /// none.
  private var heads = [Int](repeating: -1, count: buckets)
  private var following: [Int] = []
  /// Those of one byte, by that byte.
  private var single = [Int](repeating: -1, count: 256)

  init(_ quotes: [String]) {
    var known: [[UInt8]: Int] = [:]
    for quote in quotes {
      let quote = Array(quote.utf8)
      guard let first = quote.first else {
        kinds.append(nil)
        continue
      }
      if let kind = known[quote] {
        kinds.append(kind)
        continue
      }
      let kind = bytes.count
      known[quote] = kind
      kinds.append(kind)
      bytes.append(quote)
      following.append(-1)
      if quote.count == 1 {
        single[Int(first)] = kind
      } else {
        let bucket = Self.bucket(first, quote[1])
        following[kind] = heads[bucket]
        heads[bucket] = kind
      }
    }
  }

  private static func bucket(_ first: UInt8, _ second: UInt8) -> Int {
    (Int(first) << 4 ^ Int(second)) & (buckets - 1)
  }

  /// Calls `body` with each place in `range` of `text` that has the bytes of a quote, and
  /// with which quote, until it returns `false`.
  func forEach(
    in text: UnsafeBufferPointer<UInt8>, _ range: Range<Int>, _ body: (Int, Int) -> Bool
  ) {
    guard let base = text.baseAddress, !bytes.isEmpty else {
      return
    }
    heads.withUnsafeBufferPointer { heads in
      single.withUnsafeBufferPointer { single in
        var place = range.lowerBound
        while place < range.upperBound {
          let first = base[place]
          let one = single[Int(first)]
          if one >= 0, !body(one, place) {
            return
          }
          guard place + 1 < range.upperBound else {
            return
          }
          var kind = heads[Self.bucket(first, base[place + 1])]
          while kind >= 0 {
            let quote = bytes[kind]
            if place + quote.count <= range.upperBound,
              memcmp(base + place, quote, quote.count) == 0, !body(kind, place)
            {
              return
            }
            kind = following[kind]
          }
          place += 1
        }
      }
    }
  }
}

extension [Int] {
  /// The one of these places nearest to `offset`, and the first when `offset` is `nil`.
  func nearest(to offset: Int?) -> Int? {
    guard let offset else {
      return first
    }
    // A place is never negative, so no distance from here overflows.
    let target = Swift.max(offset, 0)
    return self.min { ($0 - target).magnitude < ($1 - target).magnitude }
  }
}

extension String {
  /// Where each of `quotes` stands as whole characters, in UTF-16 units and in order; none
  /// for an empty quote. `bytes` is the part of the text to look in, all of it when `nil`.
  /// With `isFirstEnough` there is no more than one place of each.
  ///
  /// The text is gone through once for all quotes. They are compared byte for byte, so
  /// another spelling of an accented letter is another quote.
  func starts(
    of quotes: [String], in bytes: Range<Int>? = nil, isFirstEnough: Bool = false
  ) -> [[Int]] {
    let quotes = DocumentQuotes(quotes)
    var starts = [[Int]](repeating: [], count: quotes.bytes.count)
    var missing = quotes.bytes.count
    var text = self
    text.withUTF8 { buffer in
      quotes.forEach(in: buffer, bytes ?? 0..<buffer.count) { kind, place in
        guard !isFirstEnough || starts[kind].isEmpty,
          isCharacterBoundary(place, in: buffer),
          isCharacterBoundary(place + quotes.bytes[kind].count, in: buffer)
        else {
          return true
        }
        if starts[kind].isEmpty {
          missing -= 1
        }
        starts[kind].append(utf16.distance(from: startIndex, to: index(atUTF8: place)))
        return !isFirstEnough || missing > 0
      }
    }
    return quotes.kinds.map { $0.map { starts[$0] } ?? [] }
  }

  /// Whether a character starts or the text ends at the byte `offset` of `bytes`, which are
  /// this text's.
  private func isCharacterBoundary(
    _ offset: Int, in bytes: UnsafeBufferPointer<UInt8>
  ) -> Bool {
    guard offset > 0, offset < bytes.count else {
      return true
    }
    let (before, after) = (bytes[offset - 1], bytes[offset])
    if before < 0x80, after < 0x80 {
      return before != 0x0D || after != 0x0A
    }
    return Index(index(atUTF8: offset), within: self) != nil
  }

  /// Where `quote` stands as whole characters nearest to `offset`, in UTF-16 units.
  func start(of quote: String, nearest offset: Int) -> Int? {
    holds(quote, at: offset) ? offset : starts(of: [quote])[0].nearest(to: offset)
  }

  /// Whether `quote` stands at `offset` as whole characters, in UTF-16 units.
  func holds(_ quote: String, at offset: Int) -> Bool {
    guard offset >= 0,
      let place = utf16.index(startIndex, offsetBy: offset, limitedBy: endIndex),
      let start = place.samePosition(in: utf8)
    else {
      return false
    }
    guard utf8[start...].starts(with: quote.utf8) else {
      return false
    }
    let end = utf8.index(start, offsetBy: quote.utf8.count)
    return Index(start, within: self) != nil && Index(end, within: self) != nil
  }
}

// MARK: - Note

/// The note a reader has open for writing.
struct DocumentNote: Equatable, Sendable {
  /// The comment whose note is changed, or the words that have none yet.
  var target: DocumentCommentTarget
  var text: String
  /// The text the program holds, empty for a new note.
  var saved: String

  /// Whether the note has text that is not saved, or none where the program holds some.
  var isChanged: Bool { text != saved }
  /// Whether something written would be lost with the note.
  var isUnsaved: Bool { isChanged && !text.isEmpty }

  /// Whether saving the note deletes its comment: the reader emptied a saved comment's note.
  var deletes: Bool { place == nil && isChanged && text.isEmpty }

  /// The place of a new note's words; `nil` for the note of a comment.
  var place: DocumentPlace? {
    guard case .quote(let quote, let offset) = target else {
      return nil
    }
    return DocumentPlace(offset..<offset + quote.utf16.count)
  }

  init(_ comment: DocumentComment) {
    target = .comment(comment.id)
    text = comment.note
    saved = comment.note
  }

  init(quote: String, at offset: Int) {
    target = .quote(quote, at: offset)
    text = ""
    saved = ""
  }

  /// Brings the note of a comment in line with the `comments` that are now in the source;
  /// `nil` when its own is gone. A new note stays as it is.
  func reconciled(with comments: [DocumentAnchoredComment]) -> Self? {
    guard case .comment(let id) = target else {
      return self
    }
    guard let now = comments.first(where: { $0.comment.id == id })?.comment else {
      return nil
    }
    var note = self
    if !isChanged {
      note.text = now.note
    }
    note.saved = now.note
    return note
  }

  /// Takes a new note along from the source `old` to `new`; `nil` when its words are gone.
  /// The note of a comment stays as it is.
  ///
  /// Words that end before the part that changed stay where they are, and others move by
  /// what the source grew. Where the words are not there, the first place that has them is
  /// taken.
  func following(from old: String, to new: String) -> Self? {
    guard case .quote(let quote, let offset) = target else {
      return self
    }
    let end = String.Index(utf16Offset: offset + quote.utf16.count, in: old)
    let isBefore =
      old.utf8.distance(from: old.startIndex, to: end)
      <= TextEditChange(from: old, to: new).old.lowerBound
    let moved = isBefore ? offset : offset + new.utf16.count - old.utf16.count
    guard let start = new.start(of: quote, nearest: moved) else {
      return nil
    }
    var note = self
    note.move(to: start)
    return note
  }

  /// Takes a new note to its words in `source`, where a person's edits left them at `place`;
  /// `nil` when they are gone.
  ///
  /// Words that were broken and are whole again are looked for in what became of them, and
  /// then in the whole source.
  func settled(at place: DocumentPlace, in source: String) -> Self? {
    guard case .quote(let quote, _) = target else {
      return self
    }
    var start = place.range.lowerBound
    if !place.isWhole || !source.holds(quote, at: start) {
      let starts = source.starts(of: [quote])[0]
      let nearest = place.nearest(
        to: place.broken?.home ?? start, in: starts, length: quote.utf16.count)
      guard let found = nearest ?? starts.first else {
        return nil
      }
      start = found
    }
    var note = self
    note.move(to: start)
    return note
  }

  /// Puts a new note on its words at `offset`.
  mutating func move(to offset: Int) {
    if case .quote(let quote, _) = target {
      target = .quote(quote, at: offset)
    }
  }
}

// MARK: - Events

/// What a document tells its program.
enum DocumentReport: Equatable, Sendable {
  /// The person made the source this one.
  case change(String)
  /// The person saved this note.
  case comment(DocumentCommentTarget, note: String)
  /// The person started to edit the source, or the editing ended.
  case editing(Bool)
  /// The person deleted the comment with this id.
  case uncomment(id: String)
}

/// What a key or the pointer did to a document: what it reports, and whether the document
/// took it.
struct DocumentOutcome: Equatable, Sendable {
  static let passed = Self(report: nil, isHandled: false)

  var report: DocumentReport?
  var isHandled: Bool

  static func handled(_ report: DocumentReport? = nil) -> Self {
    Self(report: report, isHandled: true)
  }
}
