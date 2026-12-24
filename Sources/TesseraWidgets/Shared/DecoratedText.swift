/// A field's text as it is drawn, which is the program's less the ranges `decor` hides, and
/// the way between places in the two.
///
/// A caret never stops inside hidden text, so a field that hides some moves its caret over
/// ``text`` and writes to ``source``: a place in a hidden range is drawn at its start, and
/// a place where a range was hidden is after that range in the program's text.
package struct DecoratedText: Equatable, Sendable {
  /// A styled range of the drawn text, in UTF-16 offsets.
  package struct Styled: Equatable, Sendable {
    package var range: Range<Int>
    package var tokens: [SpanToken]
  }

  /// A range that is not drawn, in the offsets of each encoding.
  private struct Hidden: Equatable, Sendable {
    var units: Range<Int>
    var bytes: Range<Int>
  }

  /// The program's text.
  package let source: String
  /// The text drawn.
  package let text: String
  /// The styles of the drawn text, the hidden ranges left out.
  package let styles: [Styled]
  private let hidden: [Hidden]

  /// The ranges of ``source`` that are not drawn, in UTF-8 offsets, in order and apart.
  package var hiddenBytes: some RandomAccessCollection<Range<Int>> {
    hidden.lazy.map(\.bytes)
  }

  /// `source` as `decorations` have it drawn. A range past the text ends with it.
  package init(_ source: String, decorations: [EditorDecor]) {
    self.source = source
    guard !decorations.isEmpty else {
      text = source
      styles = []
      hidden = []
      return
    }
    let count = source.utf16.count
    func clamped(_ decoration: EditorDecor) -> Range<Int> {
      let lower = min(max(decoration.from, 0), count)
      return lower..<max(min(decoration.to, count), lower)
    }
    var hidden: [Hidden] = []
    let ranges = decorations.filter { $0.style.contains(.hide) }.map(clamped)
      .filter { !$0.isEmpty }
      .sorted { $0.lowerBound < $1.lowerBound }
    for range in ranges {
      // An offset inside a scalar is taken as its start.
      var lower = TextEntry.byteOffset(ofUTF16: range.lowerBound, in: source)
      var upper = TextEntry.byteOffset(ofUTF16: range.upperBound, in: source)
      // Ranges that touch or overlap are one.
      if let last = hidden.last, last.bytes.upperBound >= lower {
        lower = last.bytes.lowerBound
        upper = max(last.bytes.upperBound, upper)
        hidden.removeLast()
      }
      let units = { (bytes: Int) in
        let index = source.utf8.index(source.startIndex, offsetBy: bytes)
        return source.utf16.distance(from: source.startIndex, to: index)
      }
      if lower < upper {
        hidden.append(Hidden(units: units(lower)..<units(upper), bytes: lower..<upper))
      }
    }
    self.hidden = hidden

    var shown = source
    if !hidden.isEmpty {
      shown = ""
      var start = 0
      for range in hidden {
        shown += Substring(source.utf8.prefix(range.bytes.lowerBound).dropFirst(start))
        start = range.bytes.upperBound
      }
      shown += Substring(source.utf8.dropFirst(start))
    }
    text = shown

    let drawnUnits = { (offset: Int) -> Int in
      hidden.reduce(offset) { drawn, range in
        drawn
          - (min(max(offset, range.units.lowerBound), range.units.upperBound)
            - range.units.lowerBound)
      }
    }
    styles = decorations.compactMap { decoration in
      let range = clamped(decoration)
      let lower = drawnUnits(range.lowerBound)
      let upper = drawnUnits(range.upperBound)
      return lower < upper && !decoration.style.contains(.hide)
        ? Styled(range: lower..<upper, tokens: decoration.style) : nil
    }
  }

  /// The byte offset in ``text`` of the byte `offset` of ``source``, the start of a hidden
  /// range for a place inside it. Where what is hidden parted a letter from a mark, the two
  /// show as one character, and a place between them is after it.
  package func drawn(_ offset: Int) -> Int {
    text.boundary(atOrAfter: shownBytes(before: offset))
  }

  /// How many of the first `offset` bytes of ``source`` are drawn.
  private func shownBytes(before offset: Int) -> Int {
    hidden.reduce(offset) { drawn, range in
      drawn
        - (min(max(offset, range.bytes.lowerBound), range.bytes.upperBound)
          - range.bytes.lowerBound)
    }
  }

  /// The byte offset in ``source`` of the byte `offset` of ``text``, after a hidden range
  /// that lies there, and never past the end of ``text``.
  package func source(_ offset: Int) -> Int {
    var place = min(offset, text.utf8.count)
    for range in hidden where range.bytes.lowerBound <= place {
      place += range.bytes.count
    }
    return place
  }

  /// ``source`` without the bytes `range` of ``text``, what is hidden among them kept, and
  /// the bytes of ``source`` from the first of them to the last.
  func removing(_ range: Range<Int>) -> (text: String, replaced: Range<Int>) {
    let place = source(range.lowerBound)
    var removed: [Range<Int>] = []
    var start = place
    var count = range.count
    for hidden in hiddenBytes where hidden.lowerBound >= start && count > 0 {
      let end = min(start + count, hidden.lowerBound)
      removed.append(start..<end)
      count -= end - start
      start = hidden.upperBound
    }
    if count > 0 {
      removed.append(start..<(start + count))
    }

    var kept = source
    for range in removed.reversed() {
      kept.removeSubrange(kept.range(range))
    }
    return (kept, place..<(removed.last?.upperBound ?? place))
  }

  /// Where in ``source`` a character typed with the caret at `offset` goes: there, or at the
  /// end of the hidden range it lies inside, whose two ends are not inside it, or after the
  /// character of ``text`` it is drawn inside.
  func typingPlace(_ offset: Int) -> Int {
    let place = drawn(offset)
    guard place == shownBytes(before: offset) else {
      return source(place)
    }
    return hiddenBytes.first { $0.lowerBound < offset && offset < $0.upperBound }?
      .upperBound
      ?? offset
  }
}
