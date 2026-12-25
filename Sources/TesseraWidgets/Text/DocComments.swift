// MARK: - Places

/// A comment the program states, and where its words are.
struct DocCommentPlace: Equatable, Sendable {
  var comment: DocMarginComment
  /// The commented words, in UTF-16 units of the source; `nil` when it does not have them.
  var range: Range<Int>?

  init(_ comment: DocMarginComment, in source: String) {
    self.comment = comment
    range = source.range(ofQuote: comment.quote, at: comment.at)
  }

  /// Whether `comment` has its words at the same place, whatever its note. The quotes are
  /// compared as bytes, as they are looked for.
  func holds(for comment: DocMarginComment) -> Bool {
    comment.at == self.comment.at && comment.quote.hasSameBytes(as: self.comment.quote)
  }
}

/// A comment whose words are in the source.
struct DocAnchoredComment: Equatable, Sendable {
  var comment: DocMarginComment
  /// The comment's number, counted from 1 in the order of the words.
  var number: Int
  /// The commented words, in UTF-16 units of the source.
  var range: Range<Int>

  /// Those of `places` whose words are in the source, in the order of the words: by where
  /// they start, then by where they end, then as the program lists them.
  static func numbered(_ places: [DocCommentPlace]) -> [Self] {
    places
      .compactMap { place in place.range.map { (place.comment, $0) } }
      .enumerated()
      .sorted { left, right in
        let (a, b) = (left.element.1, right.element.1)
        return (a.lowerBound, a.upperBound, left.offset)
          < (b.lowerBound, b.upperBound, right.offset)
      }
      .enumerated()
      .map { place, entry in
        Self(comment: entry.element.0, number: place + 1, range: entry.element.1)
      }
  }
}

extension String {
  /// Where `quote` stands, in UTF-16 units: at `offset` when it is there, else the first
  /// place that has it as whole characters. `nil` when there is none, as for an empty
  /// quote.
  ///
  /// The quote is compared byte for byte, so another spelling of an accented letter is
  /// another quote.
  func range(ofQuote quote: String, at offset: Int?) -> Range<Int>? {
    guard !quote.isEmpty else {
      return nil
    }
    let length = quote.utf16.count
    if let offset, offset >= 0,
      let place = utf16.index(startIndex, offsetBy: offset, limitedBy: endIndex),
      let start = place.samePosition(in: utf8),
      utf8[start...].starts(with: quote.utf8)
    {
      return offset..<offset + length
    }
    guard let start = firstPlace(of: quote) else {
      return nil
    }
    let offset = utf16.distance(from: startIndex, to: start)
    return offset..<offset + length
  }

  private func firstPlace(of quote: String) -> Index? {
    var (text, quote) = (self, quote)
    let length = quote.utf8.count
    var from = 0
    while from + length <= text.utf8.count {
      let found = text.withUTF8 { text in
        quote.withUTF8 { quote in
          TextEditChange.match(quote, in: UnsafeBufferPointer(rebasing: text[from...]))
        }
      }
      guard found.length == length else {
        return nil
      }
      let start = index(atUTF8: from + found.end - length)
      let end = index(atUTF8: from + found.end)
      if Index(start, within: self) != nil, Index(end, within: self) != nil {
        return start
      }
      from += found.end - length + 1
    }
    return nil
  }
}

// MARK: - Note

/// The note a reader has open for writing.
struct DocNote: Equatable, Sendable {
  /// What a note is about.
  enum Subject: Equatable, Sendable {
    /// The comment with this id, whose note is changed.
    case comment(id: String)
    /// Words without a comment yet: their source, and where it starts in UTF-16 units.
    case words(quote: String, at: Int)
  }

  var subject: Subject
  var text: String
  /// The text the program holds, empty for a new note.
  var saved: String

  /// Whether the note has text that is not saved.
  var isChanged: Bool { text != saved }

  init(_ comment: DocMarginComment) {
    subject = .comment(id: comment.id)
    text = comment.note
    saved = comment.note
  }

  init(quote: String, at offset: Int) {
    subject = .words(quote: quote, at: offset)
    text = ""
    saved = ""
  }

  /// Brings the note of a comment in line with the `comments` that are now in the source;
  /// `nil` when its own is gone. A new note stays as it is.
  func reconciled(with comments: [DocAnchoredComment]) -> Self? {
    guard case .comment(let id) = subject else {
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
    guard case .words(let quote, let offset) = subject else {
      return self
    }
    let end = String.Index(utf16Offset: offset + quote.utf16.count, in: old)
    let isBefore =
      old.utf8.distance(from: old.startIndex, to: end)
      <= TextEditChange(from: old, to: new).old.lowerBound
    let moved = isBefore ? offset : offset + new.utf16.count - old.utf16.count
    guard let range = new.range(ofQuote: quote, at: moved) else {
      return nil
    }
    var note = self
    note.subject = .words(quote: quote, at: range.lowerBound)
    return note
  }
}

// MARK: - Events

/// What a document tells its program.
enum DocReport: Equatable, Sendable {
  /// The person made the source this one.
  case change(String)
  /// The person saved this note.
  case comment(DocNote.Subject, note: String)
  /// The person started to edit the source, or the editing ended.
  case editing(Bool)
  /// The person deleted the comment with this id.
  case uncomment(id: String)
}

/// What a key or the pointer did to a document: what it reports, and whether the document
/// took it.
struct DocOutcome: Equatable, Sendable {
  static let passed = Self(report: nil, isHandled: false)

  var report: DocReport?
  var isHandled: Bool

  static func handled(_ report: DocReport? = nil) -> Self {
    Self(report: report, isHandled: true)
  }
}
