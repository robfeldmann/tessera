import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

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
/// words, the open note, the rows in view, and the draft while they edit.
///
/// Every place in the source is in its UTF-16 units. The rows come from the drawing, which
/// hands them over with `layOut(_:)` after each layout; keys and presses only look words up
/// in them. While `editing` is not `nil` the drawing shows the source instead, says with
/// `layOutSource(in:)` what room it has, and sends keys, pastes and presses on it as the
/// events of `event(for:)`, `pressEvent(row:column:by:)` and `dragEvent(row:column:by:)`.
package struct DocState: Equatable, Sendable {
  private static let noDrafts = Unanswered<DocDraft>(limit: 1_000)

  /// The source that shows: what the program stated, or the draft a person made of it,
  /// which stays when the editing ends, until the program states another text.
  private(set) var source = ""
  /// What `source` reads as. While a person edits, this and what is found in it are of the
  /// source as it was before.
  private(set) var document = MarkdownDocument()
  /// The words of the document, for the drawing to lay out; none in a document only to be
  /// read, which has nothing to do at a word, unless the editing of it just ended.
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
  /// `nil` while the document is read.
  private(set) var editing: DocEditing?

  private(set) var layout = DocLayout()
  private var scroll = ListScroll()

  private var isEditable = false
  private var isCommentable = false
  /// The text the program last stated.
  private var stated = ""
  /// The drafts the program has not answered. A person types faster than some programs
  /// answer, so many are kept.
  private var unanswered = Self.noDrafts
  /// The comments the program last stated, those that cannot be drawn too.
  private var statedComments: [DocMarginComment] = []
  /// Where those stand in the source, or in the draft.
  private var places: [DocCommentPlace] = []
  /// Whether `document` is that of the source.
  private var isRead = true
  /// Whether `words` are those of the source.
  private var hasWords = false
  private var hasFocus = false
  /// The place in the source the reader is at, `nil` until the document has had the focus
  /// with words to be at.
  private var position: Int?
  /// Whether the reading position was in sight when it or the rows in view last changed, so
  /// that a new layout keeps it there.
  private var followsPosition = false
  /// The row in view that the next layout puts the position on, once the editing has ended.
  private var keptRow: Int?
  /// The word the last press on the body was on, where a drag starts.
  private var pressed: Range<Int>?
  private var jump: DocHeadingJump?
  /// The number of the last jump that found its heading.
  private var lastJump: Int?

  /// The first row in view.
  var offset: Int { editing?.offset ?? scroll.offset }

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
  ///
  /// The same text as before answers nothing, and a draft that comes back is no news: both
  /// leave the draft as it is. Any other text takes its place. Editing goes on in it, or
  /// ends when `edit` is off, which is then what this returns to be reported.
  @discardableResult
  mutating func reconcile(with doc: Doc) -> DocReport? {
    isEditable = doc.isEditable
    isCommentable = doc.isCommentable
    statedComments = doc.comments
    jump = doc.jump
    let text = doc.text ?? ""
    if !text.hasSameBytes(as: stated) {
      stated = text
      let isAnswer = !unanswered.values.isEmpty && unanswered.answers(DocDraft(text))
      if !isAnswer, !text.hasSameBytes(as: source) {
        replaceSource(with: text)
      }
    }
    guard editing != nil else {
      forgetAnsweredDrafts()
      read()
      return nil
    }
    guard isEditable else {
      return endEditing()
    }
    placeComments(isNewSource: false)
    return nil
  }

  /// Forgets the drafts once the program's text is the one that shows, so that what it says
  /// next is its own, and no late answer. Not for while a person edits: a draft may be the
  /// same as an earlier one, whose answer then has those of later drafts behind it.
  private mutating func forgetAnsweredDrafts() {
    if !unanswered.values.isEmpty, stated.hasSameBytes(as: source) {
      unanswered = Self.noDrafts
    }
  }

  /// Puts the program's `text` in the place of the source, or of the draft.
  private mutating func replaceSource(with text: String) {
    if case .words = note?.subject {
      note = note?.following(from: source, to: text)
      sourcePasses += 1
    }
    source = text
    // The places the program gives are those of its own text.
    places = []
    isRead = false
    layout = DocLayout()
    position = position.map { min($0, text.utf16.count) }
    selection = nil
    pressed = nil
    editing?.follow(text)
  }

  /// Reads the source unless that is done, finds its words and its comments, and closes
  /// what cannot stay open.
  private mutating func read() {
    let isNewSource = !isRead
    if isNewSource {
      document = MarkdownDocument(source)
      sourcePasses += 1
      words = []
      hasWords = false
      isRead = true
    }
    if hasUseForWords || keptRow != nil, !hasWords {
      words = document.words(in: source)
      sourcePasses += 1
      hasWords = true
    }
    placeComments(isNewSource: isNewSource)
    if !isCommentable {
      selection = nil
      note = nil
    }
  }

  /// Finds the comments the program stated. Those whose quote and place it stated before are
  /// where the person's edits took them. The others are looked for, and so are those whose
  /// words the edits changed.
  private mutating func placeComments(isNewSource: Bool) {
    let isSame = statedComments.elementsEqual(places) {
      $1.holds(for: $0) && $0 == $1.comment
    }
    guard isNewSource || !isSame else {
      return
    }
    let known = Dictionary(places.map { ($0.comment.id, $0) }) { first, _ in first }
    places = statedComments.map { comment in
      if var place = known[comment.id], place.holds(for: comment) {
        place.comment = comment
        guard isNewSource else {
          return place
        }
        place.range = place.range.flatMap {
          source.range(ofQuote: comment.quote, within: $0)
        }
        if place.range != nil {
          return place
        }
      }
      sourcePasses += 1
      return DocCommentPlace(comment, in: source)
    }
    comments = DocAnchoredComment.numbered(places)
    note = note?.reconciled(with: comments)
  }

  /// Takes the rows the drawing laid out, or the same ones again: it is due after every
  /// `reconcile(with:)`, which leaves to it a jump, and a position for a reader who has the
  /// focus and none yet.
  ///
  /// The row offset is clamped to them, a reading position that was in sight stays so, and
  /// a jump with a new number goes to its heading once that is there. After editing, the
  /// word at the position comes to the row the caret was on, as far as the rows go. While
  /// the source shows, this does nothing.
  mutating func layOut(_ layout: DocLayout) {
    guard editing == nil else {
      return
    }
    self.layout = layout
    if let keptRow, let position, let word = layout.word(at: position) {
      scroll = ListScroll(offset: word.row - keptRow)
    }
    keptRow = nil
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

  /// Gives the focus up, which ends the editing; that is then what this returns to be
  /// reported. The position stays for when the focus comes back.
  @discardableResult
  mutating func blur() -> DocReport? {
    hasFocus = false
    return endEditing()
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
  /// document only to be read it does nothing else. While the source is edited they are
  /// the draft's.
  mutating func move(_ move: DocMove, isSelecting: Bool = false) -> DocOutcome {
    guard editing == nil, note == nil, isCommentable || !isSelecting else {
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

  /// Saves the open note; otherwise opens one for the selected words or for the comment the
  /// reader is at. On other words it starts editing, or opens a new note for the word when
  /// the source cannot be edited. A source without words is edited from its start.
  mutating func enter() -> DocOutcome {
    guard editing == nil, hasUseForWords else {
      return .passed
    }
    guard note == nil else {
      return save()
    }
    guard selection != nil || word != nil else {
      return isEditable && words.isEmpty ? startEditing(at: 0, row: 0) : .passed
    }
    revealPosition()
    if let selection {
      openNote(for: selection.range)
    } else if let word {
      if isCommentable, let comment = comment(on: word.range) {
        note = DocNote(comment)
      } else if isEditable {
        return startEditing(at: word.range.lowerBound, row: word.row)
      } else {
        openNote(for: word.range)
      }
    }
    return .handled()
  }

  /// Ends the editing, closes the open note without saving, or else empties the selection.
  mutating func escape() -> DocOutcome {
    if let report = endEditing() {
      return .handled(report)
    }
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

// MARK: - Editing

extension DocState {
  /// Shows the source with the caret at `place`, on the row of the view that `row` of the
  /// document has now.
  private mutating func startEditing(at place: Int, row: Int) -> DocOutcome {
    editing = DocEditing(source, at: place, keeping: row - offset)
    hasFocus = true
    note = nil
    selection = nil
    pressed = nil
    layout = DocLayout()
    followsPosition = false
    keptRow = nil
    return .handled(.editing(true))
  }

  /// Shows the draft as a document again, with the position on the word the caret touches.
  /// Every edit was reported when it was made, so only the end is left to report; `nil`
  /// when nothing was being edited.
  private mutating func endEditing() -> DocReport? {
    guard let editing else {
      return nil
    }
    keptRow = editing.caretRow(in: source)
    scroll = ListScroll(offset: editing.offset)
    self.editing = nil
    forgetAnsweredDrafts()
    read()
    position = placeOfWord(touching: editing.caret(in: source))
    return .editing(false)
  }

  /// The start of the word that ends at `caret`, when the caret touches no word after it.
  /// Otherwise `caret`, which is in a word, before one, or in none.
  private func placeOfWord(touching caret: Int) -> Int {
    let index = words.partitioningIndex { $0.upperBound >= caret }
    guard index < words.count, words[index].upperBound == caret else {
      return caret
    }
    let isBeforeNext = index + 1 < words.count && words[index + 1].lowerBound == caret
    return isBeforeNext ? caret : words[index].lowerBound
  }

  /// Takes the room the drawing has for the source, due after every `reconcile(with:)`
  /// while it is edited. The first time, the caret comes to the row its word was on, as far
  /// as the rows go; after that it stays in sight.
  mutating func layOutSource(in room: DocSourceRoom) {
    editing?.layOut(source, in: room)
  }

  /// The event a key or a paste sends the draft: `nil` when it is not the draft's, as with
  /// Escape and Tab, and while nothing is edited.
  func event(for input: InputEvent) -> DescribedEvent? {
    editing?.event(for: input, in: source)
  }

  /// The event of a press on the draft, `row` and `column` counted from its first cell.
  func pressEvent(row: Int, column: Int, by pointer: PointerEvent) -> DescribedEvent? {
    editing?.pressEvent(
      at: TerminalPosition(column: column, row: row), by: pointer, in: source)
  }

  /// The event of a drag that a press on the draft began, `row` and `column` counted from
  /// its first cell.
  func dragEvent(row: Int, column: Int, by pointer: PointerEvent) -> DescribedEvent? {
    editing?.dragEvent(
      at: TerminalPosition(column: column, row: row), by: pointer, in: source)
  }

  /// Takes the comments along through the person's edit of the source to `draft`, made with
  /// the caret or the end of the selection at the byte `caret`.
  private mutating func moveComments(to draft: String, editedAt caret: Int) {
    guard !places.isEmpty else {
      return
    }
    let edit = TextEditChange(from: source, to: draft)
      .endingDeletion(at: caret, in: source)
      .inUTF16(from: source, to: draft)
    for index in places.indices {
      places[index].follow(edit)
    }
  }

  /// Does what one of the draft's events says, and reports the draft when it is another
  /// than before.
  mutating func receive(
    _ event: DescribedEvent, asking host: inout HostRequests
  ) -> DocOutcome {
    guard let caret = editing?.text.edit.selection.upperBound,
      let outcome = editing?.receive(event, in: source, asking: &host)
    else {
      return .passed
    }
    switch outcome {
    case .changed(let draft):
      guard !draft.hasSameBytes(as: source) else {
        return .handled()
      }
      moveComments(to: draft, editedAt: caret)
      source = draft
      isRead = false
      unanswered.ask(DocDraft(draft))
      return .handled(.change(draft))
    case .handled:
      return .handled()
    case .ignored, .submitted:
      return .passed
    }
  }
}

// MARK: - Mouse

extension DocState {
  /// A click on the body, or the press that starts a drag there. `row` and `column` count
  /// from the document's first cell, not from the first in view.
  ///
  /// It gives the focus to a document that takes it. It closes a note without changes, and
  /// leaves one with changes as it is. A press on the source that is edited is not one of
  /// these.
  mutating func press(row: Int, column: Int) -> DocOutcome {
    guard editing == nil else {
      return .passed
    }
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

  /// The second press of a double-click on the body, whose first was a
  /// `press(row:column:)`. With `edit` on it starts editing at `place`, where the pressed
  /// character stands in the source, or at the nearest word when the cell shows none of the
  /// source, as on a blank row. Without `edit` it is a press like the first.
  mutating func doublePress(row: Int, column: Int, at place: Int?) -> DocOutcome {
    guard isEditable, editing == nil else {
      return press(row: row, column: column)
    }
    guard note?.isChanged != true else {
      return .handled()
    }
    if let place {
      return startEditing(at: place, row: row)
    }
    let word = layout.word(row: row, nearest: column) ?? layout.firstWord(from: row)
    return startEditing(at: word?.range.lowerBound ?? 0, row: word?.row ?? row)
  }

  /// A drag that a press on the body started has come to this cell, whose row comes into
  /// sight. On a row without words the selection stays as it is.
  mutating func drag(row: Int, column: Int) -> DocOutcome {
    guard editing == nil, isCommentable else {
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
  /// under it. The source that is edited has no comments beside it.
  mutating func pressComment(_ id: String) -> DocOutcome {
    guard editing == nil, isCommentable,
      let comment = comments.first(where: { $0.comment.id == id })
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

  /// A press outside of the document. It ends the editing, closes a note without changes,
  /// and always goes on to what was pressed.
  mutating func pressOutside() -> DocOutcome {
    if let report = endEditing() {
      return DocOutcome(report: report, isHandled: false)
    }
    if note?.isChanged == false {
      note = nil
    }
    return .passed
  }

  /// A turn of the wheel by `rows`, down when positive. The reading position stays where it
  /// is, in sight or not, and so does the caret.
  mutating func wheel(by rows: Int) -> DocOutcome {
    guard editing == nil else {
      return editing?.scroll(by: rows, in: source) == true ? .handled() : .passed
    }
    return scroll(to: offset + rows)
  }
}
