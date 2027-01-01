import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

// MARK: - State

/// The words a person selected.
struct DocumentSelection: Equatable, Sendable {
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

/// Where a second press of a click starts the editing, as the first press found it.
struct DocumentEditStart: Equatable, Sendable {
  /// The place in the source, in UTF-16 units.
  var place: Int
  /// The row it was on, counted from the first in view. The first press may have closed a
  /// note above, so the row of the document is another by the second.
  var rowInView: Int
}

/// What the last press on a ``DocumentView`` was on. The rows may have moved by the next press of the
/// same click, which is then not for what came up under the pointer.
enum DocumentPressed: Equatable, Sendable {
  /// On the body, and where the second press of the click starts the editing; `nil` when
  /// nothing can be edited there, or the source is another since.
  case body(DocumentEditStart?)
  case button(DocumentButton)
  case comment
  /// In the field of the open note.
  case field
}

/// What a ``DocumentView`` keeps between frames: the document its source reads as, where the
/// comments stand in it, and what the reader is doing: the reading position, the selected
/// words, the open note, the rows in view, and the draft while they edit.
///
/// Every place in the source is in its UTF-16 units. The rows come from the drawing, which
/// hands them over with `layOut(_:)` after each layout; keys and presses only look words up
/// in them. While `editing` is not `nil` the drawing shows the source instead, says with
/// `layOutSource(in:)` what room it has, and sends keys, pastes and presses on it as the
/// events of `event(for:)`, `pressEvent(row:column:by:)` and `dragEvent(row:column:by:)`.
package struct DocumentState: Equatable, Sendable {
  private static let noDrafts = Unanswered<DocumentDraft>(
    limit: DocumentPlaces.draftLimit)
  private static let noNotes = Unanswered<[DocumentCommentDraft]>(limit: 100)

  /// The source that shows: what the program stated, or the draft a person made of it,
  /// which stays when the editing ends, until the program states another text.
  private(set) var source = ""
  /// What ``source`` is written in.
  private(set) var format = DocumentFormat.markdown
  /// What `source` reads as. While a person edits, this and what is found in it are of the
  /// source as it was before.
  private(set) var document = MarkdownDocument()
  /// The words of the document, for the drawing to lay out; none in a document only to be
  /// read, which has nothing to do at a word, unless the editing of it just ended.
  private(set) var words: [Range<Int>] = []
  /// The comments, in the order of their numbers.
  private(set) var comments: [DocumentAnchoredComment] = []
  /// How often the whole source was gone through, to read it, to collect its words, or to
  /// look for the words of a comment or a note: the measure of the work that grows with the
  /// source.
  var sourcePasses: Int { ownPasses + places.passes }

  /// `nil` without selected words. It takes the place of the reading position, which stays
  /// on the end that moves.
  private(set) var selection: DocumentSelection?
  private(set) var note: DocumentNote?
  /// The comment whose note Escape closed last, while the reader is still where they were.
  private var leftComment: String?
  /// The notes that Escape closed with text that is not saved, which comes back when the
  /// same note is opened again.
  private var keptNotes: [DocumentNote] = []
  /// Where the words of each of `keptNotes` are in the draft, `nil` for the note of a
  /// comment. Empty while nothing is edited.
  private var keptPlaces: [DocumentPlace?] = []
  /// The unsaved notes the program last stated.
  private var statedNotes: [DocumentCommentDraft] = []
  /// The unsaved notes the program knows of: those it was told last, or its own since.
  private var knownNotes: [DocumentCommentDraft] = []
  /// The drafts whose words or comment are not in the document. They wait for them.
  private var waitingDrafts: [DocumentCommentDraft] = []
  /// Whether the program states any comment.
  private var statesComments = false
  /// The unsaved notes it was told of and has not stated back.
  private var unansweredNotes = Self.noNotes
  /// `nil` while the document is read.
  private(set) var editing: DocumentEditing?

  private(set) var layout = DocumentLayout()
  private var scroll = ListScroll()

  private(set) var isEditable = false
  private var isStartingAtEnd = false
  private(set) var isCommentable = false
  /// Whether an open comment can be deleted.
  private(set) var isDeletable = false
  /// The text the program last stated.
  private var stated = ""
  /// The drafts the program has not answered. A person types faster than some programs
  /// answer, so many are kept.
  private var unanswered = Self.noDrafts
  /// The comments the program last stated, and where they stand in the source, or in the
  /// draft.
  private var places = DocumentPlaces()
  /// Whether `comments` are those of `places`.
  private var hasComments = true
  /// The passes made here, without those `places` made.
  private var ownPasses = 0
  /// Whether `document` is that of the source.
  private var isRead = true
  /// Whether `words` are those of the source.
  private var hasWords = false
  private(set) var hasFocus = false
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
  /// `nil` before a press, and once the editing has started.
  var lastPress: DocumentPressed?
  private var jump: DocumentHeadingJump?
  /// The number of the last jump that found its heading.
  private var lastJump: Int?

  /// The first row in view.
  var offset: Int { editing?.offset ?? scroll.offset }

  /// The word the reader is at: the one at the kept place, or the nearest after it that is
  /// drawn. `nil` in a document only to be read, and before it has had the focus.
  var word: DocumentLayout.Word? {
    guard hasUseForWords, let position else {
      return nil
    }
    return layout.word(at: position)
  }

  /// Whether the document takes the focus: always when there is something to do at a word,
  /// and otherwise while rows are out of sight.
  var isFocusStop: Bool { hasUseForWords || isScrollable }

  /// Whether rows are out of sight.
  var isScrollable: Bool { layout.rowCount > layout.height }

  /// Whether there is something to do at a word, so that the reader has a position.
  var hasUseForWords: Bool { isEditable || canOpenComments }

  /// Whether a comment opens: to write it, or to delete it.
  var canOpenComments: Bool { isCommentable || (isDeletable && statesComments) }

  /// Whether the source has words for a position to stand on.
  var hasWordPlaces: Bool { hasUseForWords && !words.isEmpty }

  private var isPositionInSight: Bool {
    word.map { (offset..<offset + layout.height).contains($0.row) } ?? false
  }

  package init() {}

  /// Brings the state in line with what the program now says of `doc`.
  ///
  /// A new source keeps the reading position's place, clamped to the end, empties the
  /// selection, and leaves no rows until the next layout. An open new note goes along with
  /// its words. The open note closes without saving when its comment is gone, or the words
  /// of a new one, or when `comment` is off.
  ///
  /// The same text as before answers nothing, and a draft that comes back is no news: both
  /// leave the draft as it is. Any other text takes its place. Editing goes on in it, or
  /// ends when `edit` is off, which is then what this returns to be reported.
  @discardableResult
  mutating func reconcile(with document: DocumentView) -> DocumentReport? {
    isEditable = document.isEditable
    isStartingAtEnd = document.isStartingAtEnd
    isCommentable = document.isCommentable
    isDeletable = document.hearsDeletion
    statesComments = !document.comments.isEmpty
    jump = document.jump
    if format != document.format {
      format = document.format
      forgetReading()
    }
    let bound = document.boundText
    let text = bound ?? document.text ?? ""
    // A binding answers each edit at once; a program without one answers in its own time.
    if bound != nil {
      stated = text
      if !text.hasSameBytes(as: source) {
        replaceSource(with: text)
      }
    } else if !text.hasSameBytes(as: stated) {
      stated = text
      let isAnswer = !unanswered.values.isEmpty && unanswered.answers(DocumentDraft(text))
      if !isAnswer, !text.hasSameBytes(as: source) {
        replaceSource(with: text)
      }
    }
    if places.take(document.comments, of: stated, in: source) {
      hasComments = false
    }
    guard editing != nil else {
      read()
      if isCommentable {
        take(document.commentDrafts)
      }
      return nil
    }
    if isCommentable {
      take(document.commentDrafts)
    }
    return isEditable ? nil : endEditing()
  }

  /// Forgets the drafts once the program's text is the one that shows, so that what it says
  /// next is its own, and no late answer. Not for while a person edits: a draft may be the
  /// same as an earlier one, whose answer then has those of later drafts behind it.
  private mutating func forgetAnsweredDrafts() {
    if stated.hasSameBytes(as: source) {
      unanswered = Self.noDrafts
      places.forgetDrafts()
    }
  }

  /// Puts the program's `text` in the place of the source, or of the draft.
  private mutating func replaceSource(with text: String) {
    if let open = note, case .quote = open.target {
      ownPasses += 1
      note = found([open.following(from: source, to: text)], of: [open]).first
    }
    settleKeptNotes()
    let followed = keptNotes.map { kept in
      guard case .quote = kept.target else {
        return Optional(kept)
      }
      ownPasses += 1
      return kept.following(from: source, to: text)
    }
    keptNotes = found(followed, of: keptNotes)
    if editing != nil {
      keptPlaces = keptNotes.map(\.place)
    }
    places.restart(from: source, to: text)
    source = text
    position = position.map { min($0, text.utf16.count) }
    forgetReading()
    editing?.follow(text)
  }

  /// Forgets what was read of the source and laid out from it, which the next ``read()``
  /// and drawing make anew.
  private mutating func forgetReading() {
    hasComments = false
    isRead = false
    layout = DocumentLayout()
    selection = nil
    pressed = nil
    leftComment = nil
    if case .body = lastPress {
      lastPress = .body(nil)
    }
  }

  /// Puts each kept note on its words as the editing left them. One whose words are gone
  /// waits for them as a draft.
  private mutating func settleKeptNotes() {
    guard !keptPlaces.isEmpty else {
      return
    }
    let settled = zip(keptNotes, keptPlaces).map { kept, place in
      guard let place else {
        return Optional(kept)
      }
      ownPasses += 1
      return kept.settled(at: place, in: source)
    }
    keptNotes = found(settled, of: keptNotes)
    keptPlaces = []
  }

  /// The notes of `found`, which stand for `notes` one for one. One that was not found and
  /// has text that is not saved waits as a draft.
  private mutating func found(
    _ found: [DocumentNote?], of notes: [DocumentNote]
  ) -> [DocumentNote] {
    for (note, found) in zip(notes, found) where found == nil && note.isUnsaved {
      waitingDrafts.append(
        DocumentCommentDraft(note.target, text: note.text, isOpen: false))
    }
    return found.compactMap(\.self)
  }

  /// Reads the source unless that is done, finds its words and its comments, and closes
  /// what cannot stay open.
  private mutating func read() {
    let isNew = !isRead || !hasComments
    if !isRead {
      document = format == .markdown ? MarkdownDocument(source) : MarkdownDocument()
      ownPasses += 1
      words = []
      hasWords = false
      isRead = true
    }
    if !hasComments {
      places.settle(in: source)
    }
    if hasUseForWords || keptRow != nil || places.hasLost, !hasWords {
      words =
        format == .markdown ? document.words(in: source) : source.plainTextWords()
      ownPasses += 1
      hasWords = true
    }
    if !hasComments {
      comments = DocumentAnchoredComment.numbered(
        places.comments, at: places.places, words: words, in: source)
      if let open = note {
        note = found([open.reconciled(with: comments)], of: [open]).first
      }
      keptNotes = found(keptNotes.map { $0.reconciled(with: comments) }, of: keptNotes)
      hasComments = true
    }
    forgetAnsweredDrafts()
    if !isCommentable {
      selection = nil
      if canOpenComments, let open = note, case .comment = open.target {
        note?.text = open.saved
      } else {
        note = nil
      }
      keptNotes = []
      // The program's are its own to keep, and are taken anew with the next note.
      waitingDrafts = []
      statedNotes = []
      knownNotes = []
      unansweredNotes = Self.noNotes
    } else if isNew {
      placeWaitingDrafts()
    }
  }

  /// Puts each draft that waited on its words or comment, where those are there now. One the
  /// program says is open opens when no note is.
  private mutating func placeWaitingDrafts() {
    let waiting = waitingDrafts
    waitingDrafts = []
    for draft in waiting {
      guard let placed = placed(draft) else {
        waitingDrafts.append(draft)
        continue
      }
      if draft.isOpen && note == nil {
        show(placed)
      } else {
        keptNotes.append(placed)
      }
    }
  }

  /// Takes the rows the drawing laid out, or the same ones again: it is due after every
  /// `reconcile(with:)`, which leaves to it a jump, and a position for a reader who has the
  /// focus and none yet.
  ///
  /// The row offset is clamped to them, a reading position that was in sight stays so, and
  /// a jump with a new number goes to its heading once that is there. After editing, the
  /// word at the position comes to the row the caret was on, as far as the rows go. While
  /// the source shows, this does nothing.
  mutating func layOut(_ layout: DocumentLayout) {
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

  /// Takes the focus that a press on a comment, on a button or in the open note gives. The
  /// rows stay as they are under the pointer.
  mutating func focusFromPress(on part: DocumentPressed) {
    lastPress = part
    hasFocus = true
    settlePosition()
    followsPosition = isPositionInSight
  }

  /// Gives the focus up, which ends the editing; that is then what this returns to be
  /// reported. The position stays for when the focus comes back.
  @discardableResult
  mutating func blur() -> DocumentReport? {
    hasFocus = false
    return endEditing()
  }

  /// Puts a reader without a position at the first word in view, or at the last word of a
  /// document that starts at its end, when there is something to do at one.
  private mutating func settlePosition() {
    if hasUseForWords, position == nil {
      let row = offset + layout.rowsInView.lowerBound
      let word = isStartingAtEnd ? layout.words.last : layout.firstWord(from: row)
      position = word?.range.lowerBound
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

  /// Brings `rows` into sight, and of more than there is room for the ones from `first` on.
  mutating func reveal(_ rows: Range<Int>, from first: Int) {
    guard !rows.isEmpty else {
      return
    }
    reveal(rows.upperBound - 1)
    reveal(rows.lowerBound)
    reveal(first)
  }

  /// Moves the rows so that `row` is the first in view, as far as they go. Passed on when
  /// they do not move.
  private mutating func scroll(to row: Int) -> DocumentOutcome {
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

extension DocumentState {
  /// The comment whose note Enter opens at the position; `nil` when it does something else
  /// there.
  var commentAtPosition: DocumentComment? {
    guard canOpenComments, selection == nil, word != nil || words.isEmpty else {
      return nil
    }
    let here = word.map { comments(on: $0.range) } ?? comments.filter(\.isLost)
    guard let left = here.firstIndex(where: { $0.comment.id == leftComment }),
      here.contains(where: \.isLost)
    else {
      return here.first?.comment
    }
    if left + 1 < here.count {
      return here[left + 1].comment
    }
    // What was left unsaved is not left behind for the editing, and without words and
    // without `edit` there is nothing else to do.
    let isKept = keptNotes.contains { $0.target == .comment(here[left].comment.id) }
    return isKept || word == nil && !isEditable ? here.first?.comment : nil
  }

  /// An arrow, a page key, Home or End; `isSelecting` with Shift.
  ///
  /// While a note is open these are its field's. Where there is no word that way, the key
  /// scrolls to the rows that are out of sight, such as those of a picture, and in a
  /// document only to be read it does nothing else. While the source is edited they are
  /// the draft's.
  mutating func move(_ move: DocumentMove, isSelecting: Bool = false) -> DocumentOutcome {
    guard editing == nil, note == nil || !isCommentable, isCommentable || !isSelecting
    else {
      return .passed
    }
    // A note that takes no text has no caret for the keys, which scroll to the rest of it.
    if note != nil {
      return scroll(move)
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
    leftComment = nil
    selection =
      isSelecting
      ? DocumentSelection(anchor: selection?.anchor ?? word.range, end: target.range)
      : nil
    position = target.range.lowerBound
    if move == .pageDown || move == .pageUp {
      _ = scroll(move)
    }
    revealPosition()
    return .handled()
  }

  private mutating func scroll(_ move: DocumentMove) -> DocumentOutcome {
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

  /// Saves the open note; otherwise opens one for the selected words, for the comment the
  /// reader is at, or else a new note that was closed there before it was saved. On other
  /// words it starts editing, or opens a new note for the word when the source cannot be
  /// edited. A source without words is edited from its start.
  ///
  /// Where a comment stands that lost its words, Enter goes on from the note that Escape
  /// closed: to the next comment there, and after the last to what it does on other words.
  mutating func enter() -> DocumentOutcome {
    guard editing == nil, hasUseForWords else {
      return .passed
    }
    guard note == nil else {
      return isCommentable ? save() : .passed
    }
    if let comment = commentAtPosition {
      revealPosition()
      open(DocumentNote(comment))
      return .handled()
    }
    guard selection != nil || word != nil else {
      return isEditable && words.isEmpty ? startEditing(at: 0, row: 0) : .passed
    }
    revealPosition()
    if let selection {
      openNote(for: selection.range)
    } else if let word {
      if isCommentable, let kept = keptNewNote(on: word.range) {
        open(kept)
      } else if isEditable {
        let isAtEnd = isStartingAtEnd && word.range == layout.words.last?.range
        return startEditing(
          at: isAtEnd ? source.utf16.count : word.range.lowerBound, row: word.row)
      } else if isCommentable {
        openNote(for: word.range)
      } else {
        return .passed
      }
    }
    return .handled()
  }

  /// Ends the editing, closes the open note without saving, or else empties the selection.
  /// The text of the note is kept for when it is opened again.
  mutating func escape() -> DocumentOutcome {
    if let report = endEditing() {
      return .handled(report)
    }
    if let note {
      if note.isUnsaved {
        keptNotes.append(note)
      }
      self.note = nil
      if case .comment(let id) = note.target {
        leftComment = id
      }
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

  /// The comments that Enter opens on `range`, in turn. Of several with their words there
  /// it is the one whose words start last, and of those that start together the first,
  /// which ends first. Then come all those that lost their words.
  private func comments(on range: Range<Int>) -> [DocumentAnchoredComment] {
    let touching = comments.filter { $0.range.overlaps(range) }
    let whole = touching.filter { !$0.isLost }
    let start = whole.last?.range.lowerBound
    let last = whole.first { $0.range.lowerBound == start }
    return (last.map { [$0] } ?? []) + touching.filter(\.isLost)
  }

  /// Opens `note`, with the text it was closed with when that was not saved.
  private mutating func open(_ note: DocumentNote) {
    leftComment = nil
    if let index = keptNotes.firstIndex(where: { $0.target == note.target }) {
      self.note = keptNotes.remove(at: index)
    } else {
      self.note = note
    }
  }

  /// The new note on words that `range` is in or touches, closed before it was saved.
  func keptNewNote(on range: Range<Int>) -> DocumentNote? {
    keptNotes.last { note in
      guard case .quote(let quote, let start) = note.target else {
        return false
      }
      return (start..<start + quote.utf16.count).overlaps(range)
    }
  }

  private mutating func openNote(for range: Range<Int>) {
    let start = String.Index(utf16Offset: range.lowerBound, in: source)
    let end = String.Index(utf16Offset: range.upperBound, in: source)
    open(DocumentNote(quote: String(source[start..<end]), at: range.lowerBound))
  }
}

// MARK: - Unsaved notes

extension DocumentState {
  /// The notes with text that is not saved: those that wait for their words or comment, then
  /// the closed ones, then the open one.
  var commentDrafts: [DocumentCommentDraft] {
    var notes = waitingDrafts
    notes += keptNotes.map {
      DocumentCommentDraft($0.target, text: $0.text, isOpen: false)
    }
    if let note, note.isUnsaved {
      notes.append(DocumentCommentDraft(note.target, text: note.text))
    }
    return notes
  }

  /// Whether the program does not know the unsaved notes as they are.
  var owesCommentDrafts: Bool { commentDrafts != knownNotes }

  /// The program is told of the unsaved notes as they are.
  mutating func tellCommentDrafts() {
    knownNotes = commentDrafts
    unansweredNotes.ask(knownNotes)
  }

  /// Takes the unsaved notes the program states. What it was told and states back is no news,
  /// late or not, and so are those it stated before. Other notes take the place of the ones
  /// here. Those whose words or comment are not there wait for them.
  private mutating func take(_ notes: [DocumentCommentDraft]) {
    guard notes != statedNotes else {
      return
    }
    statedNotes = notes
    guard notes != commentDrafts else {
      unansweredNotes = Self.noNotes
      return
    }
    guard !unansweredNotes.answers(notes) else {
      return
    }
    knownNotes = notes
    keptNotes = []
    keptPlaces = []
    waitingDrafts = []
    // While the source is edited its words are not read, so the list waits for the end.
    guard editing == nil else {
      waitingDrafts = notes
      hasComments = false
      return
    }
    var opened: DocumentNote?
    for stated in notes {
      guard let note = placed(stated) else {
        waitingDrafts.append(stated)
        continue
      }
      if stated.isOpen {
        keptNotes += opened.map { [$0] } ?? []
        opened = note
      } else {
        keptNotes.append(note)
      }
    }
    if let opened {
      show(opened)
    } else if note?.isUnsaved == true {
      note = nil
    }
  }

  /// `unsaved` on its comment or its words here; `nil` when they are gone.
  private func placed(_ unsaved: DocumentCommentDraft) -> DocumentNote? {
    var note: DocumentNote
    switch unsaved.target {
    case .comment(let id):
      guard let comment = comments.first(where: { $0.comment.id == id }) else {
        return nil
      }
      note = DocumentNote(comment.comment)
    case .quote(let quote, let start):
      guard let place = source.start(of: quote, nearest: start) else {
        return nil
      }
      note = DocumentNote(quote: quote, at: place)
    }
    note.text = unsaved.text
    return note
  }

  /// Opens `opened` for the program, and brings its words in sight.
  private mutating func show(_ opened: DocumentNote) {
    guard note != opened else {
      return
    }
    note = opened
    selection = nil
    switch opened.target {
    case .comment(let id):
      position = comments.first { $0.comment.id == id }?.range.lowerBound ?? position
    case .quote(_, let start):
      position = start
    }
    followsPosition = true
  }
}

// MARK: - Editing

extension DocumentState {
  /// Shows the source with the caret at `place`, on the row of the view that `row` of the
  /// document has now.
  private mutating func startEditing(at place: Int, row: Int) -> DocumentOutcome {
    editing = DocumentEditing(source, at: place, keeping: row - offset)
    keptPlaces = keptNotes.map(\.place)
    hasFocus = true
    note = nil
    leftComment = nil
    selection = nil
    pressed = nil
    lastPress = nil
    layout = DocumentLayout()
    followsPosition = false
    keptRow = nil
    return .handled(.editing(true))
  }

  /// Shows the draft as a document again, with the position on the word the caret touches.
  /// Every edit was reported when it was made, so only the end is left to report; `nil`
  /// when nothing was being edited.
  private mutating func endEditing() -> DocumentReport? {
    guard let editing else {
      return nil
    }
    keptRow = editing.caretRow(in: source)
    scroll = ListScroll(offset: editing.offset)
    self.editing = nil
    settleKeptNotes()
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

  /// How many rows the source takes at `columns`.
  mutating func sourceRowCount(columns: Int) -> Int {
    editing?.rowCount(of: source, columns: columns) ?? 0
  }

  /// Takes the room the drawing has for the source, due after every `reconcile(with:)`
  /// while it is edited. The first time, the caret comes to the row its word was on, as far
  /// as the rows go; after that it stays in sight.
  mutating func layOutSource(in room: DocumentSourceRoom) {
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

  /// Does what one of the draft's events says, and reports the draft when it is another
  /// than before.
  mutating func receive(
    _ event: DescribedEvent, asking host: inout HostRequests
  ) -> DocumentOutcome {
    guard let outcome = editing?.receive(event, in: source, asking: &host) else {
      return .passed
    }
    switch outcome {
    case .changed(let draft, let replaced, let key):
      guard !draft.hasSameBytes(as: source) else {
        return .handled()
      }
      let sent = DocumentDraft(draft)
      let edit = places.follow(
        from: source, to: draft, replacing: replaced, as: sent, by: key)
      for index in keptPlaces.indices {
        _ = keptPlaces[index]?.follow(edit)
        if let place = keptPlaces[index], place.isWhole {
          keptNotes[index].move(to: place.range.lowerBound)
        }
      }
      hasComments = false
      source = draft
      isRead = false
      unanswered.ask(sent)
      return .handled(.change(draft))
    case .handled:
      return .handled()
    case .ignored:
      return .passed
    }
  }
}

// MARK: - Mouse

extension DocumentState {
  /// A click on the body, or the press that starts a drag there. `row` and `column` count
  /// from the document's first cell, not from the first in view, and `place` is where the
  /// pressed character stands in the source, `nil` on a cell that shows none of it.
  ///
  /// It gives the focus to a document that takes it. It closes a note without changes, and
  /// leaves one with changes as it is. A press on the source that is edited is not one of
  /// these.
  mutating func press(row: Int, column: Int, at place: Int? = nil) -> DocumentOutcome {
    guard editing == nil else {
      return .passed
    }
    lastPress = .body(nil)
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
    leftComment = nil
    selection = nil
    let word = layout.word(row: row, nearest: column)
    pressed = word?.range
    if isEditable {
      let start = word ?? layout.firstWord(from: row)
      lastPress = .body(
        place.map { DocumentEditStart(place: $0, rowInView: row - offset) }
          ?? DocumentEditStart(
            place: start?.range.lowerBound ?? 0, rowInView: (start?.row ?? row) - offset))
    }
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
  mutating func doublePress(row: Int, column: Int, at place: Int?) -> DocumentOutcome {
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
  mutating func drag(row: Int, column: Int) -> DocumentOutcome {
    guard editing == nil, isCommentable else {
      return .passed
    }
    guard note == nil else {
      return .handled()
    }
    // The word may start on a row above. Showing that one would move the rows under the
    // pointer.
    reveal(row)
    guard let word = layout.word(row: row, nearest: column) else {
      return .handled()
    }
    let anchor = pressed ?? word.range
    pressed = anchor
    selection = DocumentSelection(anchor: anchor, end: word.range)
    position = word.range.lowerBound
    followsPosition = isPositionInSight
    return .handled()
  }

  /// A click on the button that comments on the selected words.
  mutating func pressCommentButton() -> DocumentOutcome {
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
  mutating func pressComment(_ id: String) -> DocumentOutcome {
    guard editing == nil, canOpenComments,
      let comment = comments.first(where: { $0.comment.id == id })
    else {
      return .passed
    }
    focusFromPress(on: .comment)
    if note?.isChanged != true {
      open(DocumentNote(comment.comment))
    }
    return .handled()
  }

  /// Enter in the open note, or a click on its Save. A comment whose note the reader emptied
  /// is deleted, when the program hears that. A note that was empty before, as a new one
  /// is, only closes.
  mutating func save() -> DocumentOutcome {
    guard let note else {
      return .passed
    }
    self.note = nil
    if case .quote = note.target {
      selection = nil
    }
    guard note.text.isEmpty else {
      return .handled(.comment(note.target, note: note.text))
    }
    return note.isChanged && isDeletable ? delete(note) : .handled()
  }

  /// A click on the open note's Delete, which a new note does not have.
  mutating func delete() -> DocumentOutcome {
    guard isDeletable, let note, case .comment = note.target else {
      return .passed
    }
    self.note = nil
    return delete(note)
  }

  private func delete(_ note: DocumentNote) -> DocumentOutcome {
    guard case .comment(let id) = note.target else {
      return .passed
    }
    return .handled(.uncomment(id: id))
  }

  /// A press outside of the document. It ends the editing, closes a note without changes,
  /// and always goes on to what was pressed.
  mutating func pressOutside() -> DocumentOutcome {
    if let report = endEditing() {
      return DocumentOutcome(report: report, isHandled: false)
    }
    if note?.isChanged == false {
      note = nil
    }
    return .passed
  }

  /// A turn of the wheel by `rows`, down when positive. The reading position stays where it
  /// is, in sight or not, and so does the caret.
  mutating func wheel(by rows: Int) -> DocumentOutcome {
    guard editing == nil else {
      return editing?.scroll(by: rows, in: source) == true ? .handled() : .passed
    }
    return scroll(to: offset + rows)
  }
}
