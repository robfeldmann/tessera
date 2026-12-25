// MARK: - Places

/// A comment whose words are in the source.
struct DocAnchoredComment: Equatable, Sendable {
  var comment: DocMarginComment
  /// The comment's number, counted from 1 in the order of the words.
  var number: Int
  /// The commented words, in UTF-16 units of the source.
  var range: Range<Int>

  /// Those of `comments` that `source` has the quote of, in the order of their words: by
  /// where they start, then by where they end, then as the program lists them.
  static func anchored(_ comments: [DocMarginComment], in source: String) -> [Self] {
    comments
      .compactMap { comment in
        source.range(ofQuote: comment.quote, at: comment.at).map { (comment, $0) }
      }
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

  /// Brings the note in line with the `source` and the `comments` the program now has;
  /// `nil` when what it is about is gone.
  func reconciled(with source: String, _ comments: [DocAnchoredComment]) -> Self? {
    var note = self
    switch subject {
    case .comment(let id):
      guard let now = comments.first(where: { $0.comment.id == id })?.comment else {
        return nil
      }
      if !isChanged {
        note.text = now.note
      }
      note.saved = now.note
    case .words(let quote, let offset):
      guard let range = source.range(ofQuote: quote, at: offset) else {
        return nil
      }
      note.subject = .words(quote: quote, at: range.lowerBound)
    }
    return note
  }
}

// MARK: - Events

/// What a document tells its program.
enum DocReport: Equatable, Sendable {
  /// The person saved this note.
  case comment(DocNote.Subject, note: String)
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
