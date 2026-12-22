import TesseraTerminalCore

/// The caret, the selection and the scroll of a field that edits a text it does not own.
///
/// The text belongs to the application, so every call is given it, and the state keeps none.
/// A field performs commands with ``perform(_:on:rules:)``, calls ``follow(_:from:)`` when the
/// application changed the text, and calls ``revealCaret(in:size:)`` when either changed
/// anything or its size did.
///
/// Positions are counts of UTF-8 bytes, which find their place in a text at once however long
/// it is, and always stand between two characters as a reader counts them.
package struct TextEditState: Equatable, Sendable {
  /// Where a movement takes the caret.
  private struct Target {
    var offset: Int
    var holdsRowEnd = false
    var wantedColumn: Int?
  }

  /// Where the caret stands: the end of the selection that moves.
  package private(set) var cursor: Int
  /// The end of the selection that stays, which is ``cursor`` when nothing is selected.
  package private(set) var anchor: Int
  /// The first row and the first cell of the text that the field shows.
  package private(set) var reveal = TerminalPosition(column: 0, row: 0)
  /// Whether the caret stands at the end of a wrapped row and not at the start of the next,
  /// which is the same place in the text.
  package private(set) var holdsRowEnd = false
  /// The column the caret goes back to on a row long enough, while it moves up and down.
  private var wantedColumn: Int?

  /// The selected bytes, empty when nothing is selected.
  package var selection: Range<Int> { min(cursor, anchor)..<max(cursor, anchor) }

  /// Places the caret at the end of `text`.
  package init(text: String) {
    cursor = text.utf8.count
    anchor = cursor
  }

  /// Puts the caret at `cursor` and the other end of the selection at `anchor`, each moved to
  /// the end of the character of `text` it falls inside and into the text's bounds.
  package mutating func select(anchor: Int, cursor: Int, in text: String) {
    place(at: text.boundary(atOrAfter: cursor))
    self.anchor = text.boundary(atOrAfter: anchor)
  }

  // MARK: Commands

  /// Does `command` to `text`, which must be the text the state last saw.
  ///
  /// The caret, the selection and the text change together; the scroll does not, so call
  /// ``revealCaret(in:size:)`` after.
  package mutating func perform(
    _ command: TextEditCommand, on text: inout String, rules: TextEditRules
  ) -> TextEditOutcome {
    switch command {
    case .delete(let movement):
      return delete(movement, from: &text, rules: rules)
    case .insert(let typed):
      return insert(typed, into: &text, rules: rules)
    case .move(let movement, let extending):
      return move(movement, extending: extending, in: text, rules: rules)
    case .paste(let pasted):
      if rules.overwrites {
        var whole = Self(text: text)
        whole.anchor = 0
        let outcome = whole.insert(pasted, into: &text, rules: rules)
        if outcome == .edited {
          place(at: whole.cursor)
        }
        return outcome
      }
      return insert(pasted, into: &text, rules: rules)
    case .submit:
      return .submitted
    }
  }

  private mutating func insert(
    _ inserted: String, into text: inout String, rules: TextEditRules
  ) -> TextEditOutcome {
    var inserted = rules.lines.normalizingBreaks(in: inserted)
    var replaced = selection
    if rules.overwrites, replaced.isEmpty {
      let start = text.index(atUTF8: cursor)
      let end = text.index(start, offsetBy: inserted.count, limitedBy: text.endIndex)
      replaced = cursor..<text.offset(of: end ?? text.endIndex)
    }
    if case .caps(let limit) = rules.limit {
      let kept = text.count - text[text.range(replaced)].count
      inserted = String(inserted.prefix(max(limit - kept, 0)))
    }
    guard !inserted.isEmpty else {
      return .handled
    }

    replace(replaced, in: &text, with: inserted)
    return .edited
  }

  private mutating func delete(
    _ movement: TextEditMovement, from text: inout String, rules: TextEditRules
  ) -> TextEditOutcome {
    var deleted = selection
    if deleted.isEmpty {
      let standsOnCharacter = rules.overwrites && cursor < text.utf8.count
      let movement =
        movement == .characterBack && standsOnCharacter ? .characterForward : movement
      let target = target(of: movement, in: text, lines: rules.lines)?.offset ?? cursor
      deleted = min(cursor, target)..<max(cursor, target)
    }
    guard !deleted.isEmpty else {
      return .ignored
    }

    replace(deleted, in: &text, with: "")
    return .edited
  }

  private mutating func move(
    _ movement: TextEditMovement, extending: Bool, in text: String, rules: TextEditRules
  ) -> TextEditOutcome {
    if !extending, !selection.isEmpty {
      // Leaving a selection by one character goes to its edge.
      switch movement {
      case .characterBack:
        place(at: selection.lowerBound)
        return .handled
      case .characterForward:
        place(at: selection.upperBound)
        return .handled
      default:
        break
      }
    }
    guard let target = target(of: movement, in: text, lines: rules.lines) else {
      return .ignored
    }
    let anchor = anchor
    place(at: target.offset, holdsRowEnd: target.holdsRowEnd)
    wantedColumn = target.wantedColumn
    if extending {
      self.anchor = anchor
    }
    return .handled
  }

  /// Puts `inserted` in place of the bytes in `range` and the caret after it.
  private mutating func replace(
    _ range: Range<Int>, in text: inout String, with inserted: String
  ) {
    text.replaceSubrange(text.range(range), with: inserted)
    place(at: text.boundary(atOrAfter: range.lowerBound + inserted.utf8.count))
  }

  private mutating func place(at offset: Int, holdsRowEnd: Bool = false) {
    cursor = offset
    anchor = offset
    self.holdsRowEnd = holdsRowEnd
    wantedColumn = nil
  }

  // MARK: Movement

  /// Where `movement` takes the caret, or `nil` when there is no row that way.
  private func target(
    of movement: TextEditMovement, in text: String, lines: TextEditLines
  ) -> Target? {
    let caret = text.index(atUTF8: cursor)
    switch movement {
    case .characterBack:
      return Target(
        offset: cursor == 0 ? 0 : text.offset(of: text.index(before: caret)))
    case .characterForward:
      return Target(
        offset: cursor == text.utf8.count
          ? cursor : text.offset(of: text.index(after: caret)))
    case .lineEnd:
      return Target(offset: lines.sourceLine(at: cursor, in: text).end)
    case .lineStart:
      return Target(offset: lines.sourceLine(at: cursor, in: text).start)
    case .rowDown, .rowUp:
      return rowTarget(down: movement == .rowDown, in: text, lines: lines)
    case .rowEnd, .rowStart:
      let source = lines.sourceLine(at: cursor, in: text)
      let line = TextEditLine(source, in: text, lines: lines)
      let row = line.row(of: cursor - source.start, holdsRowEnd: holdsRowEnd)
      let offsets = line.offsets(ofRow: row)
      return movement == .rowStart
        ? Target(offset: source.start + offsets.lowerBound)
        : Target(
          offset: source.start + offsets.upperBound, holdsRowEnd: row < line.rowCount - 1)
    case .textEnd:
      return Target(offset: text.utf8.count)
    case .textStart:
      return Target(offset: 0)
    case .wordBack:
      return Target(offset: wordStart(before: cursor, in: text, lines: lines))
    case .wordForward:
      return Target(offset: wordEnd(after: cursor, in: text, lines: lines))
    }
  }

  /// The place on the next or the previous row nearest to the wanted column. Only the caret's
  /// source line, and the one beside it when the row is there, are laid out.
  private func rowTarget(down: Bool, in text: String, lines: TextEditLines) -> Target? {
    var source = lines.sourceLine(at: cursor, in: text)
    var line = TextEditLine(source, in: text, lines: lines)
    let row = line.row(of: cursor - source.start, holdsRowEnd: holdsRowEnd)
    let column = wantedColumn ?? line.column(of: cursor - source.start, row: row)
    var next = down ? row + 1 : row - 1
    if !(0..<line.rowCount).contains(next) {
      guard down ? source.next > source.end : source.start > 0 else {
        return nil
      }
      source = lines.sourceLine(at: down ? source.next : source.start - 1, in: text)
      line = TextEditLine(source, in: text, lines: lines)
      next = down ? 0 : line.rowCount - 1
    }
    let offset = line.offset(nearest: column, row: next)
    return Target(
      offset: source.start + offset,
      holdsRowEnd: line.row(of: offset, holdsRowEnd: false) != next,
      wantedColumn: column)
  }

  // MARK: Words

  private func wordStart(before offset: Int, in text: String, lines: TextEditLines) -> Int
  {
    var line = lines.sourceLine(at: offset, in: text)
    while true {
      let words = text.words(in: line.start..<line.end)
      if let word = words.last(where: { $0.lowerBound < offset }) {
        return word.lowerBound
      }
      guard line.start > 0 else {
        return 0
      }
      line = lines.sourceLine(at: line.start - 1, in: text)
    }
  }

  private func wordEnd(after offset: Int, in text: String, lines: TextEditLines) -> Int {
    var line = lines.sourceLine(at: offset, in: text)
    while true {
      let words = text.words(in: line.start..<line.end)
      if let word = words.first(where: { $0.upperBound > offset }) {
        return word.upperBound
      }
      guard line.next > line.end else {
        return text.utf8.count
      }
      line = lines.sourceLine(at: line.next, in: text)
    }
  }

  // MARK: The application's changes

  /// Keeps the caret and the selection in place when the application made `old` into `text`.
  ///
  /// What stands before the first difference stays, and what stands after the last one moves
  /// with the text around it. A caret inside the part that changed stays as many characters
  /// into it, or goes to its end when it is shorter now, so a field that turns what is typed
  /// into capitals keeps the caret where it was. A caret at the end of the text stays at the
  /// end.
  package mutating func follow(_ text: String, from old: String) {
    let change = TextEditChange(from: old, to: text)
    guard !change.isEmpty else {
      return
    }
    let cursor = change.offset(cursor, from: old, to: text)
    let anchor = change.offset(anchor, from: old, to: text)
    place(at: cursor)
    self.anchor = anchor
  }

  // MARK: Pointer and scroll

  /// Places the caret at the place in `layout` nearest to a cell of the field, the cell at
  /// the field's top leading corner being the origin.
  package mutating func place(
    at cell: TerminalPosition, in layout: TextEditLayout, extending: Bool = false
  ) {
    let anchor = anchor
    let place = layout.offset(
      nearest: TerminalPosition(
        column: reveal.column + cell.column, row: reveal.row + cell.row))
    self.place(at: place.offset, holdsRowEnd: place.holdsRowEnd)
    if extending {
      self.anchor = anchor
    }
  }

  /// Scrolls by the least that shows the caret in a field of `size`.
  package mutating func revealCaret(in layout: TextEditLayout, size: TerminalSize) {
    reveal = layout.reveal(reveal, showing: self, in: size)
  }

  /// The cell of a field of `size` that the caret stands on, or `nil` when none shows it.
  package func caret(in layout: TextEditLayout, size: TerminalSize) -> TerminalPosition? {
    let position = layout.position(of: self)
    let column = position.column - reveal.column
    let row = position.row - reveal.row
    guard (0..<max(size.columns, 0)).contains(column),
      (0..<max(size.rows, 0)).contains(row)
    else {
      return nil
    }
    return TerminalPosition(column: column, row: row)
  }
}

extension TextEditLines {
  /// `text` with each line break as a field of these rows holds it: a line feed, or a space
  /// where there is one row.
  fileprivate func normalizingBreaks(in text: String) -> String {
    let hasBreaks = text.utf8.contains { byte in
      byte == UInt8(ascii: "\r") || (self == .single && byte == UInt8(ascii: "\n"))
    }
    guard hasBreaks else {
      return text
    }
    let lineBreak: Character = self == .single ? " " : "\n"
    return String(
      text.map { character in
        character == "\n" || character == "\r\n" || character == "\r"
          ? lineBreak : character
      })
  }
}

/// The part of a text that differs from the text it was: `old` in the one, `new` in the other.
///
/// The texts are compared as bytes. Two spellings of one accented letter are equal as strings,
/// and a caret after the letter stands at a different byte of each.
struct TextEditChange {
  let old: Range<Int>
  let new: Range<Int>

  /// Whether the two texts are the same bytes.
  var isEmpty: Bool { old.isEmpty && new.isEmpty }

  init(from old: String, to new: String) {
    // A string that is contiguous already, as every native one is, is not copied.
    var old = old
    var new = new
    (self.old, self.new) = old.withUTF8 { old in
      new.withUTF8 { new in
        let shorter = min(old.count, new.count)
        var prefix = 0
        while prefix < shorter, old[prefix] == new[prefix] {
          prefix += 1
        }
        var suffix = 0
        while suffix < shorter - prefix,
          old[old.count - suffix - 1] == new[new.count - suffix - 1]
        {
          suffix += 1
        }
        return (prefix..<(old.count - suffix), prefix..<(new.count - suffix))
      }
    }
  }

  /// Where a caret at `offset` of the old text stands in the new one.
  func offset(_ offset: Int, from oldText: String, to newText: String) -> Int {
    if offset >= oldText.utf8.count {
      return newText.utf8.count
    }
    if offset <= old.lowerBound {
      return newText.boundary(atOrAfter: offset)
    }
    if offset >= old.upperBound {
      return newText.boundary(atOrAfter: offset - old.upperBound + new.upperBound)
    }
    // The change may start inside a character that both texts begin alike.
    let start = min(
      oldText.boundary(atOrBefore: old.lowerBound),
      newText.boundary(atOrBefore: new.lowerBound))
    let characters = oldText[oldText.range(start..<offset)].count
    let place = newText.index(
      newText.index(atUTF8: start), offsetBy: characters, limitedBy: newText.endIndex)
    let end = newText.boundary(atOrAfter: new.upperBound)
    return min(place.map(newText.offset(of:)) ?? end, end)
  }
}

extension String {
  /// The count of UTF-8 bytes before `index`.
  fileprivate func offset(of index: Index) -> Int {
    utf8.distance(from: startIndex, to: index)
  }

  /// The indices of a range of UTF-8 bytes.
  fileprivate func range(_ bytes: Range<Int>) -> Range<Index> {
    index(atUTF8: bytes.lowerBound)..<index(atUTF8: bytes.upperBound)
  }

  /// `offset`, or the end of the character it falls inside.
  fileprivate func boundary(atOrAfter offset: Int) -> Int {
    guard offset < utf8.count else {
      return utf8.count
    }
    let position = index(atUTF8: max(offset, 0))
    return Index(position, within: self) == nil
      ? self.offset(of: index(after: position)) : self.offset(of: position)
  }

  /// `offset`, or the start of the character it falls inside.
  fileprivate func boundary(atOrBefore offset: Int) -> Int {
    let after = boundary(atOrAfter: offset)
    return after == offset ? offset : self.offset(of: index(before: index(atUTF8: after)))
  }

  /// The words among the UTF-8 bytes in `bytes`, by the word boundaries Unicode defines.
  ///
  /// What stands between two boundaries is a word unless it is only space, punctuation and
  /// ASCII signs: `don't` and `3.14` are one word each, an emoji is one, and `-->` is none.
  fileprivate func words(in bytes: Range<Int>) -> [Range<Int>] {
    let line = self[range(bytes)]
    let boundaries = line.matches(of: /\b/).map(\.range.lowerBound)
    return zip(boundaries, boundaries.dropFirst()).compactMap { start, end in
      let isWord = line[start..<end].contains { character in
        !character.isWhitespace && !character.isPunctuation
          && !(character.isASCII && character.isSymbol)
      }
      return isWord ? offset(of: start)..<offset(of: end) : nil
    }
  }
}
