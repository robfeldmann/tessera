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
  /// The words of the document, for the drawing to lay out; none in a document only to be
  /// read, which has nothing to do at a word.
  private(set) var words: [Range<Int>] = []
  /// The comments that can be drawn, in the order of their numbers.
  private(set) var comments: [DocAnchoredComment] = []
  /// How often the whole source was gone through, to read it, to collect its words, or to
  /// look for the words of a comment or a note: the measure of the work that grows with the
  /// source.
  private(set) var sourcePasses = 0

  /// `nil` without selected words. It takes the place of the reading position, which stays
  /// on the end that moves.
  private(set) var selection: DocSelection?
  private(set) var note: DocNote?

  private(set) var layout = DocLayout()
  private var scroll = ListScroll()

  private var isEditable = false
  private var isCommentable = false
  /// The comments the program last stated, those that cannot be drawn too.
  private var places: [DocCommentPlace] = []
  /// Whether `words` are those of the source.
  private var hasWords = false
  private var hasFocus = false
  /// The place in the source the reader is at, `nil` until the document has had the focus
  /// with words to be at.
  private var position: Int?
  /// Whether the reading position was in sight when it or the rows in view last changed, so
  /// that a new layout keeps it there.
  private var followsPosition = false
  /// The word the last press on the body was on, where a drag starts.
  private var pressed: Range<Int>?
  private var jump: DocHeadingJump?
  /// The number of the last jump that found its heading.
  private var lastJump: Int?

  /// The first row in view.
  var offset: Int { scroll.offset }

  /// The word the reader is at: the one at the kept place, or the nearest after it that is
  /// drawn. `nil` in a document only to be read, and before it has had the focus.
  var word: DocLayout.Word? {
    guard hasUseForWords, let position else {
      return nil
    }
    return layout.word(at: position)
  }

  /// Whether the document takes the focus: always when there is something to do at a word,
  /// and otherwise while rows are out of sight.
  var isFocusStop: Bool {
    hasUseForWords || layout.rowCount > layout.height
  }

  /// Whether there is something to do at a word, so that the reader has a position.
  private var hasUseForWords: Bool { isEditable || isCommentable }

  private var isPositionInSight: Bool {
    word.map { (offset..<offset + layout.height).contains($0.row) } ?? false
  }

  package init() {}

  /// Brings the state in line with what the program now says of `doc`.
  ///
  /// A new source keeps the reading position's place, clamped to the end, empties the
  /// selection, and leaves no rows until the next layout. An open new note goes along with
  /// its words. The open note closes without saving when its comment or its words are gone,
  /// or `comment` is off.
  mutating func reconcile(with doc: Doc) {
    isEditable = doc.isEditable
    isCommentable = doc.isCommentable
    let text = doc.text ?? ""
    let isNewSource = !text.hasSameBytes(as: source)
    if isNewSource {
      if case .words = note?.subject {
        note = note?.following(from: source, to: text)
        sourcePasses += 1
      }
      source = text
      document = MarkdownDocument(text)
      sourcePasses += 1
      words = []
      hasWords = false
      layout = DocLayout()
      position = position.map { min($0, text.utf16.count) }
      selection = nil
      pressed = nil
    }
    if hasUseForWords, !hasWords {
      words = document.words(in: source)
      sourcePasses += 1
      hasWords = true
    }
    placeComments(doc.comments, isNewSource: isNewSource)
    if !isCommentable {
      selection = nil
      note = nil
    }
    jump = doc.jump
  }

  /// Takes the comments the program states. In the same source, only those whose quote or
  /// place is new are looked for.
  private mutating func placeComments(_ stated: [DocMarginComment], isNewSource: Bool) {
    let isSame = stated.elementsEqual(places) { $1.holds(for: $0) && $0 == $1.comment }
    guard isNewSource || !isSame else {
      return
    }
    let known =
      isNewSource
      ? [:] : Dictionary(places.map { ($0.comment.id, $0) }) { first, _ in first }
    places = stated.map { comment in
      guard var place = known[comment.id], place.holds(for: comment) else {
        sourcePasses += 1
        return DocCommentPlace(comment, in: source)
      }
      place.comment = comment
      return place
    }
    comments = DocAnchoredComment.numbered(places)
    note = note?.reconciled(with: comments)
  }

  /// Takes the rows the drawing laid out, or the same ones again: it is due after every
  /// `reconcile(with:)`, which leaves to it a jump, and a position for a reader who has the
  /// focus and none yet.
  ///
  /// The row offset is clamped to them, a reading position that was in sight stays so, and
  /// a jump with a new number goes to its heading once that is there.
  mutating func layOut(_ layout: DocLayout) {
    self.layout = layout
    scroll = scroll.clamped(count: layout.rowCount, visible: layout.height)
    if followsPosition {
      revealPosition()
    }
    if let jump, jump.n != lastJump, layout.headings.indices.contains(jump.heading) {
      lastJump = jump.n
      _ = scroll(to: layout.headings[jump.heading])
    }
    if hasFocus {
      settlePosition()
    }
    followsPosition = isPositionInSight
  }

  /// Takes the focus that Tab or the program gave: the reader is at the first word in view,
  /// or where they left it, which comes into sight. A press gives the focus with
  /// `press(row:column:)`, on rows that must not move under it.
  mutating func focus() {
    hasFocus = true
    settlePosition()
    revealPosition()
  }

  /// Gives the focus up. The position stays for when it comes back.
  mutating func blur() {
    hasFocus = false
  }

  /// Puts a reader without a position at the first word in view, when there is something to
  /// do at one.
  private mutating func settlePosition() {
    if hasUseForWords, position == nil {
      let row = offset + layout.rowsInView.lowerBound
      position = layout.firstWord(from: row)?.range.lowerBound
    }
  }

  private mutating func revealPosition() {
    if let word {
      reveal(word.row)
    }
  }

  private mutating func reveal(_ row: Int) {
    scroll = scroll.revealing(row, count: layout.rowCount, visible: layout.height)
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
  /// It gives the focus to a document that takes it. It closes a note without changes, and
  /// leaves one with changes as it is.
  mutating func press(row: Int, column: Int) -> DocOutcome {
    if isFocusStop {
      hasFocus = true
    }
    guard hasUseForWords else {
      return .passed
    }
    pressed = nil
    guard note?.isChanged != true else {
      return .handled()
    }
    note = nil
    selection = nil
    let word = layout.word(row: row, nearest: column)
    pressed = word?.range
    if let word {
      position = word.range.lowerBound
    } else {
      settlePosition()
    }
    followsPosition = isPositionInSight
    return .handled()
  }

  /// A drag that a press on the body started has come to this cell, whose row comes into
  /// sight. On a row without words the selection stays as it is.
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
    // The word may start on a row above. Showing that one would move the rows under the
    // pointer.
    reveal(row)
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

  /// A click on the comment with this id. It takes the focus, on rows that must not move
  /// under it.
  mutating func pressComment(_ id: String) -> DocOutcome {
    guard isCommentable, let comment = comments.first(where: { $0.comment.id == id })
    else {
      return .passed
    }
    hasFocus = true
    settlePosition()
    followsPosition = isPositionInSight
    if note?.isChanged != true {
      note = DocNote(comment.comment)
    }
    return .handled()
  }

  /// Enter in the open note, or a click on its Save. A comment whose note the reader emptied
  /// is deleted. A note that was empty before, as a new one is, only closes.
  mutating func save() -> DocOutcome {
    guard let note else {
      return .passed
    }
    self.note = nil
    if case .words = note.subject {
      selection = nil
    }
    guard note.text.isEmpty else {
      return .handled(.comment(note.subject, note: note.text))
    }
    return note.isChanged ? delete(note) : .handled()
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
