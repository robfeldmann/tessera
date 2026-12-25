// MARK: - State

/// The words a person selected.
struct DocSelection: Equatable, Sendable {
  /// The word the selection started from.
  var anchor: Range<Int>
  /// The word at the end that moves, before or after the anchor.
  var end: Range<Int>

  /// From the start of the first word to the end of the last, in UTF-16 units of the
  /// source.
  var range: Range<Int> {
    min(anchor.lowerBound, end.lowerBound)..<max(anchor.upperBound, end.upperBound)
  }
}

/// What a ``Doc`` keeps between frames: the document its source reads as, where the
/// comments stand in it, and what the reader is doing: the reading position, the selected
/// words, the open note, and the rows in view.
///
/// Every place in the source is in its UTF-16 units. The rows come from the drawing, which
/// hands them over with `layOut(_:)` after each layout; keys and presses only look words up
/// in them.
///
/// Editing the source is not part of this yet: with `edit` on, Enter away from a comment
/// is passed on, and a double-click has no function.
package struct DocState: Equatable, Sendable {
  private(set) var source = ""
  private(set) var document = MarkdownDocument()
  /// The words of the document, for the drawing to lay out.
  private(set) var words: [Range<Int>] = []
  /// The comments that can be drawn, in the order of their numbers.
  private(set) var comments: [DocAnchoredComment] = []
  /// How often the whole source was gone through, to read it or to look for the quote of a
  /// comment: the measure of the work that grows with the source.
  private(set) var sourcePasses = 0

  /// `nil` without selected words. It takes the place of the reading position, which stays
  /// on the end that moves.
  private(set) var selection: DocSelection?
  private(set) var note: DocNote?

  private(set) var layout = DocLayout()
  private var scroll = ListScroll()

  private var isEditable = false
  private var isCommentable = false
  /// The comments the program last stated.
  private var stated: [DocMarginComment] = []
  /// The place in the source the reader is at, `nil` until the document has had the focus.
  private var position: Int?
  /// Whether the reading position was in sight when it or the rows in view last changed, so
  /// that a new layout keeps it there.
  private var followsPosition = false
  /// The word the last press on the body was on, where a drag starts.
  private var pressed: Range<Int>?
  private var jump: DocHeadingJump?
  /// The number of the last jump, whether or not its heading was there.
  private var lastJump: Int?

  /// The first row in view.
  var offset: Int { scroll.offset }

  /// The word the reader is at: the one at the kept place, or the nearest after it that is
  /// drawn. `nil` in a document only to be read, and before it has had the focus.
  var word: DocLayout.Word? {
    guard isEditable || isCommentable, let position else {
      return nil
    }
    return layout.word(at: position)
  }

  /// Whether the document takes the focus: always when there is something to do at a word,
  /// and otherwise while rows are out of sight.
  var isFocusStop: Bool {
    isEditable || isCommentable || layout.rowCount > layout.height
  }

  private var isPositionInSight: Bool {
    word.map { (offset..<offset + layout.height).contains($0.row) } ?? false
  }

  package init() {}

  /// Brings the state in line with what the program now says of `doc`.
  ///
  /// A new source keeps the reading position's place, clamped to the end, empties the
  /// selection, and leaves no rows until the next layout. The open note closes without
  /// saving when its comment or its words are gone, or `comment` is off.
  mutating func reconcile(with doc: Doc) {
    let text = doc.text ?? ""
    let isNewSource = !text.hasSameBytes(as: source)
    if isNewSource {
      source = text
      document = MarkdownDocument(text)
      words = document.words(in: text)
      sourcePasses += 1
      layout = DocLayout()
      position = position.map { min($0, text.utf16.count) }
      selection = nil
      pressed = nil
    }
    if isNewSource || doc.comments != stated {
      stated = doc.comments
      comments = DocAnchoredComment.anchored(stated, in: source)
      sourcePasses += stated.count
      note = note?.reconciled(with: source, comments)
    }
    isEditable = doc.isEditable
    isCommentable = doc.isCommentable
    if !isCommentable {
      selection = nil
      note = nil
    }
    jump = doc.jump
  }

  /// Takes the rows the drawing laid out, or the same ones again: it is due after every
  /// `reconcile(with:)`, which leaves a jump to it.
  ///
  /// The row offset is clamped to them, a reading position that was in sight stays so, and
  /// a jump with a new number goes to its heading.
  mutating func layOut(_ layout: DocLayout) {
    self.layout = layout
    scroll = scroll.clamped(count: layout.rowCount, visible: layout.height)
    if followsPosition {
      revealPosition()
    }
    guard let jump, jump.n != lastJump else {
      return
    }
    lastJump = jump.n
    if layout.headings.indices.contains(jump.heading) {
      _ = scroll(to: layout.headings[jump.heading])
    }
  }

  /// Takes the focus that Tab or the program gave: the reader is at the first word in view,
  /// or where they left it, which comes into sight. A press gives the focus with
  /// `press(row:column:)`, on rows that must not move under it.
  mutating func focus() {
    settlePosition()
    revealPosition()
  }

  /// Puts a reader without a position at the first word in view.
  private mutating func settlePosition() {
    if position == nil {
      position = layout.firstWord(from: offset)?.range.lowerBound
    }
  }

  private mutating func revealPosition() {
    guard let word else {
      return
    }
    scroll = scroll.revealing(word.row, count: layout.rowCount, visible: layout.height)
    followsPosition = isPositionInSight
  }

  /// Moves the rows so that `row` is the first in view, as far as they go. Passed on when
  /// they do not move.
  private mutating func scroll(to row: Int) -> DocOutcome {
    let moved = ListScroll(offset: row)
      .clamped(count: layout.rowCount, visible: layout.height)
    guard moved != scroll else {
      return .passed
    }
    scroll = moved
    followsPosition = isPositionInSight
    return .handled()
  }
}

// MARK: - Keys

extension DocState {
  /// An arrow, a page key, Home or End; `isSelecting` with Shift.
  ///
  /// While a note is open these are its field's. Where there is no word that way, the key
  /// scrolls to the rows that are out of sight, such as those of a picture, and in a
  /// document only to be read it does nothing else.
  mutating func move(_ move: DocMove, isSelecting: Bool = false) -> DocOutcome {
    guard note == nil, isCommentable || !isSelecting else {
      return .passed
    }
    settlePosition()
    guard let word, let target = layout.word(move, from: word) else {
      guard !isSelecting else {
        return .passed
      }
      guard selection == nil else {
        selection = nil
        revealPosition()
        return .handled()
      }
      return scroll(move)
    }
    selection =
      isSelecting
      ? DocSelection(anchor: selection?.anchor ?? word.range, end: target.range) : nil
    position = target.range.lowerBound
    if move == .pageDown || move == .pageUp {
      _ = scroll(move)
    }
    revealPosition()
    return .handled()
  }

  private mutating func scroll(_ move: DocMove) -> DocOutcome {
    switch move {
    case .down: scroll(to: offset + 1)
    case .end: scroll(to: layout.rowCount)
    case .home: scroll(to: 0)
    case .left, .right: .passed
    case .pageDown: scroll(to: offset + layout.pageRows)
    case .pageUp: scroll(to: offset - layout.pageRows)
    case .up: scroll(to: offset - 1)
    }
  }

  /// Saves the open note; otherwise opens one: a new one for the selected words, that of
  /// the comment the reader is at, or a new one for the word.
  mutating func enter() -> DocOutcome {
    guard note == nil else {
      return save()
    }
    guard isCommentable else {
      return .passed
    }
    settlePosition()
    if let selection {
      openNote(for: selection.range)
    } else if let word {
      if let comment = comment(on: word.range) {
        note = DocNote(comment)
      } else if isEditable {
        return .passed
      } else {
        openNote(for: word.range)
      }
    } else {
      return .passed
    }
    revealPosition()
    return .handled()
  }

  /// Closes the open note without saving, or else empties the selection.
  mutating func escape() -> DocOutcome {
    if note != nil {
      note = nil
    } else if selection != nil {
      selection = nil
    } else {
      return .passed
    }
    return .handled()
  }

  /// Takes the text of the open note's field after any edit in it, line breaks included.
  mutating func write(_ text: String) {
    note?.text = text
  }

  /// The comment on `range`, and of several the one whose words start last. Of those that
  /// start together it is the first, which ends first.
  private func comment(on range: Range<Int>) -> DocMarginComment? {
    let touching = comments.filter { $0.range.overlaps(range) }
    let start = touching.last?.range.lowerBound
    return touching.first { $0.range.lowerBound == start }?.comment
  }

  private mutating func openNote(for range: Range<Int>) {
    let start = String.Index(utf16Offset: range.lowerBound, in: source)
    let end = String.Index(utf16Offset: range.upperBound, in: source)
    note = DocNote(quote: String(source[start..<end]), at: range.lowerBound)
  }
}

// MARK: - Mouse

extension DocState {
  /// A click on the body, or the press that starts a drag there. `row` and `column` count
  /// from the document's first cell, not from the first in view.
  ///
  /// It closes a note without changes, and leaves one with changes as it is.
  mutating func press(row: Int, column: Int) -> DocOutcome {
    guard isEditable || isCommentable else {
      return .passed
    }
    guard note?.isChanged != true else {
      return .handled()
    }
    note = nil
    selection = nil
    let word = layout.word(row: row, nearest: column)
    pressed = word?.range
    if let word {
      position = word.range.lowerBound
      followsPosition = isPositionInSight
    } else {
      settlePosition()
    }
    return .handled()
  }

  /// A drag that a press on the body started has come to this cell. On a row without words
  /// the selection stays as it is.
  mutating func drag(row: Int, column: Int) -> DocOutcome {
    guard isCommentable else {
      return .passed
    }
    guard note == nil, let word = layout.word(row: row, nearest: column) else {
      return .handled()
    }
    let anchor = pressed ?? word.range
    pressed = anchor
    selection = DocSelection(anchor: anchor, end: word.range)
    position = word.range.lowerBound
    revealPosition()
    return .handled()
  }

  /// A click on the button that comments on the selected words.
  mutating func pressCommentButton() -> DocOutcome {
    guard note?.isChanged != true else {
      return .handled()
    }
    guard let selection else {
      return .passed
    }
    openNote(for: selection.range)
    return .handled()
  }

  /// A click on the comment with this id.
  mutating func pressComment(_ id: String) -> DocOutcome {
    guard isCommentable, let comment = comments.first(where: { $0.comment.id == id })
    else {
      return .passed
    }
    if note?.isChanged != true {
      note = DocNote(comment.comment)
    }
    return .handled()
  }

  /// Enter in the open note, or a click on its Save. A comment left without a note is
  /// deleted, and an empty new note is dropped.
  mutating func save() -> DocOutcome {
    guard let note else {
      return .passed
    }
    self.note = nil
    if case .words = note.subject {
      selection = nil
    } else if note.text.isEmpty {
      return delete(note)
    }
    return .handled(note.text.isEmpty ? nil : .comment(note.subject, note: note.text))
  }

  /// A click on the open note's Delete, which a new note does not have.
  mutating func delete() -> DocOutcome {
    guard let note, case .comment = note.subject else {
      return .passed
    }
    self.note = nil
    return delete(note)
  }

  private func delete(_ note: DocNote) -> DocOutcome {
    guard case .comment(let id) = note.subject else {
      return .passed
    }
    return .handled(.uncomment(id: id))
  }

  /// A press outside of the document. It closes a note without changes, and always goes on
  /// to what was pressed.
  mutating func pressOutside() -> DocOutcome {
    if note?.isChanged == false {
      note = nil
    }
    return .passed
  }

  /// A turn of the wheel by `rows`, down when positive. The reading position stays where it
  /// is, in sight or not.
  mutating func wheel(by rows: Int) -> DocOutcome {
    scroll(to: offset + rows)
  }
}
