/// How much of a text a press selects, and a drag that follows it extends by.
package enum TextEditUnit: String, Equatable, Sendable {
  /// What lies between two places.
  case character
  /// Whole source lines, without their breaks.
  case line
  /// Whole words, as the word keys have them, and whole runs of what lies between them.
  case word

  /// The unit of a press that is the `clickCount`th in a row.
  package init(clickCount: Int) {
    self = clickCount < 2 ? .character : clickCount == 2 ? .word : .line
  }

  /// The bytes of the unit at the position `offset` of `text`, the one that starts there
  /// where two meet, and the last of its line at the end of the line.
  fileprivate func bytes(
    at offset: Int, in text: String, lines: TextEditLines
  ) -> Range<Int> {
    let source = lines.sourceLine(at: offset, in: text)
    guard self == .word, source.start < source.end else {
      return source.start..<source.end
    }
    let offset =
      offset < source.end
      ? offset : text.offset(of: text.index(before: text.index(atUTF8: source.end)))
    let words = text.words(in: source.start..<source.end)
    if let word = words.first(where: { $0.contains(offset) }) {
      return word
    }
    let start = words.last { $0.upperBound <= offset }?.upperBound ?? source.start
    let end = words.first { $0.lowerBound > offset }?.lowerBound ?? source.end
    return start..<end
  }
}

/// What a press on a text, or a drag that follows one, asks to select. Its places count the
/// characters of the program's text as a reader counts them.
package struct TextEditSpan: Equatable, Sendable {
  /// Where a press was, or `nil` for a drag, or a press with Shift, which goes on from what
  /// is selected.
  package var anchor: Int?
  /// Where the pointer is.
  package var head: Int
  package var unit: TextEditUnit
  /// Whether ``head`` is at the end of a wrapped row and not at the start of the next.
  package var holdsRowEnd = false

  package init(anchor: Int?, head: Int, unit: TextEditUnit, holdsRowEnd: Bool = false) {
    self.anchor = anchor
    self.head = head
    self.unit = unit
    self.holdsRowEnd = holdsRowEnd
  }
}

extension TextEditState {
  /// Selects from the position `anchor` to the position `head` in whole units: all of the
  /// unit at each, with the caret on the side of the head.
  ///
  /// With no `anchor` the selection goes on: characters from its own anchor, and words and
  /// lines from the unit ``pressed``.
  package mutating func select(
    from anchor: Int?, to head: Int, by unit: TextEditUnit, in text: String,
    lines: TextEditLines, holdsRowEnd: Bool = false
  ) {
    guard unit != .character else {
      select(
        anchor: anchor ?? self.anchor, cursor: head, in: text, holdsRowEnd: holdsRowEnd)
      return
    }
    let first =
      anchor.map { unit.bytes(at: $0, in: text, lines: lines) }
      ?? pressed ?? self.anchor..<self.anchor
    let last = unit.bytes(at: head, in: text, lines: lines)
    let isBackward = last.lowerBound < first.lowerBound
    select(
      anchor: isBackward ? first.upperBound : first.lowerBound,
      cursor: isBackward ? last.lowerBound : last.upperBound, in: text)
    pressed = first
  }
}
