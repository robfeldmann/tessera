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
/// ``offset(ofCharacter:in:)`` and ``characters(before:in:)`` turn a count of characters into
/// a position and back.
///
/// A move by a word or between wrapped rows reads the source lines it crosses whole, so its
/// cost grows with the length of a line and not with that of the text.
package struct TextEditState: Equatable, Sendable {
  /// Where a movement takes the caret.
  private struct Target {
    var offset: Int
    var holdsRowEnd = false
    var wantedColumn: Int?
  }

  /// The source lines one movement reads, each laid out once however often it is asked for.
  private struct LaidOutLines {
    let lines: TextEditLines
    let text: String
    private var laidOut: [Int: TextEditLine] = [:]

    init(_ lines: TextEditLines, in text: String) {
      self.lines = lines
      self.text = text
    }

    /// Whether the text takes more than `count` rows. No more of it is laid out than those
    /// take.
    mutating func hasRows(moreThan count: Int) -> Bool {
      var rows = 0
      var source = lines.sourceLine(at: 0, in: text)
      while true {
        rows += line(source).rowCount
        guard rows <= count, source.next > source.end else {
          return rows > count
        }
        source = lines.sourceLine(at: source.next, in: text)
      }
    }

    mutating func line(_ source: (start: Int, end: Int, next: Int)) -> TextEditLine {
      if let line = laidOut[source.start] {
        return line
      }
      let line = TextEditLine(source, in: text, lines: lines)
      laidOut[source.start] = line
      return line
    }
  }

  /// Where the caret stands: the end of the selection that moves.
  package private(set) var cursor: Int
  /// The end of the selection that stays, which is ``cursor`` when nothing is selected.
  package private(set) var anchor: Int
  /// The word or the line a press selected, which a drag from it extends the selection from.
  /// Whatever puts the caret somewhere forgets it.
  package internal(set) var pressed: Range<Int>?
  /// The first row and the first cell of the text that the field shows.
  package private(set) var reveal = TerminalPosition(column: 0, row: 0)
  /// Whether the caret stands at the end of a wrapped row and not at the start of the next,
  /// which is the same place in the text.
  package private(set) var holdsRowEnd = false
  /// Whether the field was scrolled since the caret last moved, so the caret may be out of
  /// sight.
  package private(set) var isScrolledAway = false
  /// The column the caret goes back to on a row long enough, while it moves up and down.
  private var wantedColumn: Int?

  /// The selected bytes, empty when nothing is selected.
  package var selection: Range<Int> { min(cursor, anchor)..<max(cursor, anchor) }

  /// Places the caret at the end of `text`.
  package init(text: String) {
    cursor = text.utf8.count
    anchor = cursor
  }

  /// The position after `count` characters of `text`, or the end of the text when it has
  /// fewer.
  package static func offset(ofCharacter count: Int, in text: String) -> Int {
    let index = text.index(
      text.startIndex, offsetBy: max(count, 0), limitedBy: text.endIndex)
    return text.offset(of: index ?? text.endIndex)
  }

  /// The number of characters of `text` before the position `offset`.
  package static func characters(before offset: Int, in text: String) -> Int {
    text[text.range(0..<min(offset, text.utf8.count))].count
  }

  /// Puts the caret at `cursor` and the other end of the selection at `anchor`, each moved to
  /// the end of the character of `text` it falls inside and into the text's bounds.
  ///
  /// `holdsRowEnd` keeps a caret between two wrapped rows at the end of the first.
  package mutating func select(
    anchor: Int, cursor: Int, in text: String, holdsRowEnd: Bool = false
  ) {
    place(at: text.boundary(atOrAfter: cursor), holdsRowEnd: holdsRowEnd)
    self.anchor = text.boundary(atOrAfter: anchor)
  }

  /// This state with every place it holds in the text moved by `map`: the state of the same
  /// field over a text that differs from its own by what it leaves out or adds.
  package func mapped(_ map: (Int) -> Int) -> Self {
    var mapped = self
    mapped.cursor = map(cursor)
    mapped.anchor = map(anchor)
    mapped.pressed = pressed.map { map($0.lowerBound)..<map($0.upperBound) }
    return mapped
  }

  /// This state with the places it holds in the text being those of `other`, and everything
  /// else as it is.
  package func placed(as other: Self) -> Self {
    var placed = self
    placed.cursor = other.cursor
    placed.anchor = other.anchor
    placed.pressed = other.pressed
    return placed
  }

  /// Puts the caret and the selection where those of `other` stand, and leaves the scroll.
  mutating func takeCaret(of other: Self) {
    cursor = other.cursor
    anchor = other.anchor
    pressed = other.pressed
    holdsRowEnd = other.holdsRowEnd
    wantedColumn = other.wantedColumn
    isScrolledAway = false
  }

  // MARK: Commands

  /// Does `command` to `text`, which must be the text the state last saw.
  ///
  /// The caret, the selection and the text change together; the scroll does not, so call
  /// ``revealCaret(in:size:)`` after.
  package mutating func perform(
    _ command: TextEditCommand, on text: inout String, rules: TextEditRules
  ) -> TextEditOutcome {
    if let length = rules.codeLength {
      return performOnCode(command, on: &text, length: length)
    }
    switch command {
    case .delete(let movement):
      return delete(movement, from: &text, rules: rules)
    case .insert(let inserted), .paste(let inserted):
      return insert(inserted, into: &text, rules: rules)
    case .move(let movement, let extending):
      return move(movement, extending: extending, in: text, rules: rules)
    case .submit:
      return .submitted
    }
  }

  /// Makes all of `text` into `new`, as a surface with a field of its own reports it, as far
  /// as `rules` let a person type it: a code keeps its letters and digits, a break is what
  /// the rows take, and what is put in past a limit is dropped.
  package mutating func replaceAll(
    of text: inout String, with new: String, rules: TextEditRules
  ) -> TextEditOutcome {
    guard new != text else {
      return .handled
    }
    if let length = rules.codeLength {
      let code = String(new.lazy.compactMap(\.codeCharacter).prefix(length))
      guard code != text else {
        return .handled
      }
      let whole = 0..<text.utf8.count
      text = code
      activate(cell: code.count, in: text, length: length)
      return .edited(replacing: whole)
    }

    let new = rules.lines.normalizingBreaks(in: new)
    if case .caps(let limit) = rules.limit, new.count > max(limit, text.count) {
      let before = self
      let change = TextEditChange(from: text, to: new).wideningToCharacters(
        from: text, to: new)
      select(anchor: change.old.lowerBound, cursor: change.old.upperBound, in: text)
      let outcome = insert(String(new[new.range(change.new)]), into: &text, rules: rules)
      if outcome == .handled {
        self = before
      }
      return outcome
    }
    let change = TextEditChange(from: text, to: new).wideningToScalars(
      from: text, to: new)
    follow(new, from: text)
    text = new
    return .edited(replacing: change.old)
  }

  private mutating func insert(
    _ inserted: String, into text: inout String, rules: TextEditRules
  ) -> TextEditOutcome {
    var inserted = rules.lines.normalizingBreaks(in: inserted)
    if case .caps(let limit) = rules.limit {
      let replaced = text.range(selection)
      let head = text[..<replaced.lowerBound]
      let tail = text[replaced.upperBound...]
      // An accent or half a flag joins the character beside it, so what is inserted can add
      // up to two characters fewer than it holds, one at each end.
      let room = limit - head.count - tail.count + 2
      inserted = String(inserted.prefix(max(room, 0)))
      while !inserted.isEmpty, (head + inserted + tail).count > limit {
        inserted.removeLast()
      }
    }
    guard !inserted.isEmpty else {
      return .handled
    }

    return replace(selection, in: &text, with: inserted)
  }

  private mutating func delete(
    _ movement: TextEditMovement, from text: inout String, rules: TextEditRules
  ) -> TextEditOutcome {
    let deleted = deletion(by: movement, in: text, rules: rules)
    guard !deleted.isEmpty else {
      return .handled
    }

    return replace(deleted, in: &text, with: "")
  }

  /// The bytes a deletion by `movement` takes out of `text`: the selection, or what lies
  /// between the caret and where the movement goes.
  func deletion(
    by movement: TextEditMovement, in text: String, rules: TextEditRules
  ) -> Range<Int> {
    guard selection.isEmpty else {
      return selection
    }
    let target =
      target(of: movement, extending: false, in: text, rules: rules)?.offset ?? cursor
    return min(cursor, target)..<max(cursor, target)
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
    guard
      let target = target(of: movement, extending: extending, in: text, rules: rules)
    else {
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
  ) -> TextEditOutcome {
    text.replaceSubrange(text.range(range), with: inserted)
    place(at: text.boundary(atOrAfter: range.lowerBound + inserted.utf8.count))
    return .edited(replacing: range)
  }

  /// Puts the caret at `offset`, with nothing selected.
  mutating func place(at offset: Int, holdsRowEnd: Bool = false) {
    cursor = offset
    anchor = offset
    pressed = nil
    self.holdsRowEnd = holdsRowEnd
    wantedColumn = nil
    isScrolledAway = false
  }

  // MARK: Movement

  /// Where `movement` takes the caret, or `nil` when there is no row that way. A selection
  /// that extends past the first or the last row goes to that end of the text.
  private func target(
    of movement: TextEditMovement, extending: Bool, in text: String, rules: TextEditRules
  ) -> Target? {
    let lines = rules.lines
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
    case .pageDown, .pageUp:
      var laidOut = LaidOutLines(lines, in: text)
      guard let visibleRows = rules.visibleRows, laidOut.hasRows(moreThan: visibleRows)
      else {
        return nil
      }
      let rows = max(visibleRows - 1, 1)
      let (target, isOnSameRow) = rowTarget(
        by: movement == .pageDown ? rows : -rows, in: &laidOut)
      return isOnSameRow
        ? Target(offset: cursor, holdsRowEnd: holdsRowEnd, wantedColumn: wantedColumn)
        : target
    case .rowDown, .rowUp:
      let isDown = movement == .rowDown
      var laidOut = LaidOutLines(lines, in: text)
      let (target, isOnSameRow) = rowTarget(by: isDown ? 1 : -1, in: &laidOut)
      guard isOnSameRow else {
        return target
      }
      return extending
        ? Target(
          offset: isDown ? text.utf8.count : 0, wantedColumn: target.wantedColumn)
        : nil
    case .rowEnd, .rowStart:
      let source = lines.sourceLine(at: cursor, in: text)
      guard case .wrapped = lines else {
        return Target(offset: movement == .rowStart ? source.start : source.end)
      }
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

  /// The place nearest to the wanted column `rows` rows down, or up when negative, and on the
  /// last row that way when there are fewer; and whether that is the row the caret is on.
  private func rowTarget(
    by rows: Int, in laidOut: inout LaidOutLines
  ) -> (target: Target, isOnSameRow: Bool) {
    let lines = laidOut.lines
    let text = laidOut.text
    let caretLine = lines.sourceLine(at: cursor, in: text)
    var source = caretLine
    var line = laidOut.line(source)
    let caretRow = line.row(of: cursor - source.start, holdsRowEnd: holdsRowEnd)
    let column = wantedColumn ?? line.column(of: cursor - source.start, row: caretRow)
    var row = caretRow + rows
    while row < 0, source.start > 0 {
      source = lines.sourceLine(at: source.start - 1, in: text)
      line = laidOut.line(source)
      row += line.rowCount
    }
    while row >= line.rowCount, source.next > source.end {
      row -= line.rowCount
      source = lines.sourceLine(at: source.next, in: text)
      line = laidOut.line(source)
    }
    row = min(max(row, 0), line.rowCount - 1)
    let offset = line.offset(nearest: column, row: row)
    let target = Target(
      offset: source.start + offset,
      holdsRowEnd: line.row(of: offset, holdsRowEnd: false) != row,
      wantedColumn: column)
    return (target, source.start == caretLine.start && row == caretRow)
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
  /// with the text around it. A caret inside the part that changed keeps as many letters and
  /// digits of it before it, so a field that turns what is typed into capitals, or groups the
  /// digits of a number, keeps the caret where it was. A part with fewer of them now keeps
  /// the caret as many characters into it, or at its end. A caret at the end of the text
  /// with nothing selected stays at the end. A field scrolled away from its caret stays so.
  package mutating func follow(_ text: String, from old: String) {
    let change = TextEditChange(from: old, to: text).endingDeletion(at: cursor, in: old)
    guard !change.isEmpty else {
      return
    }
    // Text can go or come at both ends at once, which one part does not tell.
    let shift = change.shift(from: old, to: text)
    func moved(_ offset: Int) -> Int {
      if let shift {
        return text.boundary(atOrAfter: offset + shift)
      }
      return change.offset(offset, from: old, to: text)
    }
    // A caret alone stays at the end as text is appended. The ends of a selection, and the
    // word or line a drag goes on from, stay with their characters.
    let isCaretAtEnd =
      self.anchor == self.cursor && self.pressed == nil && self.cursor >= old.utf8.count
    let cursor = isCaretAtEnd ? text.utf8.count : moved(self.cursor)
    let anchor = isCaretAtEnd ? cursor : moved(self.anchor)
    let pressed = self.pressed.map { pressed in
      let start = moved(pressed.lowerBound)
      return start..<max(start, moved(pressed.upperBound))
    }
    let isScrolledAway = isScrolledAway
    place(at: cursor)
    self.anchor = anchor
    self.pressed = pressed
    self.isScrolledAway = isScrolledAway
  }

  // MARK: Pointer and scroll

  /// Places the caret at the character of `layout` drawn on a cell of the field, or at the end
  /// of its row when the cell is past it. The cell at the field's top leading corner is the
  /// origin.
  package mutating func place(at cell: TerminalPosition, in layout: TextEditLayout) {
    let place = layout.offset(
      at: TerminalPosition(
        column: reveal.column + cell.column, row: reveal.row + cell.row))
    self.place(at: place.offset, holdsRowEnd: place.holdsRowEnd)
  }

  /// Scrolls by the least that shows the caret in a field of `size`.
  ///
  /// Call it whenever the text, the caret or the size changed. After ``scroll(byRows:in:size:)``
  /// or ``scroll(toRow:in:size:)`` it only keeps the scroll within the text, until the caret
  /// moves or an edit is made.
  package mutating func revealCaret(in layout: TextEditLayout, size: TerminalSize) {
    reveal =
      isScrolledAway
      ? layout.clamped(reveal, in: size) : layout.reveal(reveal, showing: self, in: size)
  }

  /// Keeps the scroll within the text, which may have become shorter.
  package mutating func clampScroll(in layout: TextEditLayout, size: TerminalSize) {
    reveal = layout.clamped(reveal, in: size)
  }

  /// Scrolls to the text's first row and column, as a field that is not being edited reads.
  package mutating func scrollToStart() {
    reveal = TerminalPosition(column: 0, row: 0)
    isScrolledAway = false
  }

  /// Scrolls down by `rows`, or up when negative, and leaves the caret where it is in the
  /// text. Returns whether anything moved: at the first or the last row nothing does, and the
  /// wheel belongs to whatever holds the field.
  package mutating func scroll(
    byRows rows: Int, in layout: TextEditLayout, size: TerminalSize
  ) -> Bool {
    let scrolled = layout.clamped(
      TerminalPosition(column: reveal.column, row: reveal.row + rows), in: size)
    guard scrolled.row != reveal.row else {
      return false
    }
    reveal = scrolled
    isScrolledAway = true
    return true
  }

  /// Makes `row` the first one shown, or the nearest to it that leaves no row blank after the
  /// text. ``TextEditLayout/firstRow(ofLine:)`` gives the row of a source line.
  ///
  /// A field whose scroll the application owns calls this, and one that does not follow its
  /// caret calls it with the row it shows, where another calls ``revealCaret(in:size:)``.
  package mutating func scroll(
    toRow row: Int, in layout: TextEditLayout, size: TerminalSize
  ) {
    reveal = layout.clamped(TerminalPosition(column: reveal.column, row: row), in: size)
    isScrolledAway = true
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
