import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

// MARK: - Room

/// The room a document has for its source while a person edits it.
struct DocumentSourceRoom: Equatable, Sendable {
  /// The cells of a row, with the one a caret after a full row takes.
  var columns: Int
  /// The most rows the source may take before it scrolls; `nil` at its full height.
  var maxRows: Int?
  /// The rows a person sees, as in ``DocumentLayout/rowsInView``.
  var rowsInView: Range<Int>
}

// MARK: - Editing

/// A document's source while a person edits it: the caret, the selection, the scroll and
/// the edits to take back.
///
/// The text is an ``Editor``'s ``TextEntry``, and its keys and presses do what they do
/// there. An editor waits for its program to answer an edit; here the draft is the
/// document's own, so it answers each edit itself and at once. The draft is not kept here
/// but handed to every function.
struct DocumentEditing: Equatable, Sendable {
  /// What an event did to the draft.
  enum Outcome {
    /// It made the draft this one, with something else in the place of these of its bytes.
    /// The key is the one that took an edit back or made it again.
    case changed(String, replacing: Range<Int>, by: TextEditHistoryKey?)
    /// The draft is as it was.
    case handled
    /// The event is not the draft's.
    case ignored
  }

  private(set) var text: TextEntryState
  private var rows = EditorRows()
  /// `nil` until the source is first laid out.
  private var room: DocumentSourceRoom?
  /// The row in view that the first layout puts the caret on.
  private var keptRow: Int?

  /// The first row in view.
  var offset: Int { text.edit.reveal.row }

  /// The editing of `draft` with the caret at `place`, in UTF-16 units, or after the
  /// character it falls inside. The caret is to stand on the row `row` of those in view.
  init(_ draft: String, at place: Int, keeping row: Int) {
    text = TextEntryState(Self.entry(draft))
    let caret = TextEntry.byteOffset(ofUTF16: place, in: draft)
    text.edit.select(anchor: caret, cursor: caret, in: draft)
    text.isFocused = true
    keptRow = row
  }

  /// `draft` as an editor holds it whose Enter breaks the line.
  static func entry(_ draft: String) -> TextEntry {
    var entry = TextEntry(draft)
    entry.copies = true
    entry.rules = TextEditRules(lines: .multiple, enter: .insertsLineBreak)
    return entry
  }

  /// Where the caret stands in `draft`, in UTF-16 units.
  func caret(in draft: String) -> Int {
    draft.utf16.distance(
      from: draft.startIndex, to: draft.index(atUTF8: text.edit.cursor))
  }

  /// The caret's row, counted from the first in view, and outside of them when the wheel
  /// took the caret out of sight.
  func caretRow(in draft: String) -> Int {
    var rows = rows
    guard keptRow == nil, let room else {
      return keptRow ?? 0
    }
    return rows.layout(of: draft, in: room).position(of: text.edit).row - offset
  }

  /// Where the caret stands, counted from the first row and not from the first in view.
  func caretPosition(in draft: String) -> TerminalPosition? {
    var rows = rows
    return room.map { rows.layout(of: draft, in: $0).position(of: text.edit) }
  }

  /// `draft` as it was last laid out.
  func drawing(of draft: String) -> TextEntryDrawing? {
    var rows = rows
    return room.map { room in
      let layout = rows.layout(of: draft, in: room)
      return TextEntryDrawing(
        Self.entry(draft), state: text, size: room.size(of: layout), layout: layout)
    }
  }

  // MARK: State

  /// How many rows `draft` takes at `columns`.
  mutating func rowCount(of draft: String, columns: Int) -> Int {
    rows.layout(of: draft, lines: .wrapped(columns: columns)).rowCount
  }

  /// Takes the text the program put in the draft's place. The caret stays with the letters
  /// around it and in sight, unless the wheel has scrolled away from it, and the edits of the
  /// old draft can no longer be taken back.
  mutating func follow(_ draft: String) {
    Self.entry(draft).settle(&text)
    reveal(in: draft)
  }

  /// Lays `draft` out in `room`, which it scrolls to show the caret, unless the wheel has
  /// scrolled away from it.
  mutating func layOut(_ draft: String, in room: DocumentSourceRoom) {
    self.room = room
    let layout = rows.layout(of: draft, in: room)
    rows.endRound()
    let size = room.size(of: layout)
    if let row = keptRow {
      keptRow = nil
      let caretRow = layout.position(of: text.edit).row
      text.edit.scroll(toRow: caretRow - row, in: layout, size: size)
      // This scroll is not the person's, so the caret stays in sight from now on.
      let placed = text.edit
      text.edit.takeCaret(of: placed)
    }
    text.edit.revealCaret(in: layout, size: size)
  }

  // MARK: Events

  /// The event a key or a paste sends the draft, or `nil` when it is not the draft's.
  func event(for input: InputEvent, in draft: String) -> DescribedEvent? {
    Self.entry(draft).event(for: input, state: text)
  }

  /// The event of a press on the draft's cell at `position`, counted from its first row.
  func pressEvent(
    at position: TerminalPosition, by pointer: PointerEvent, in draft: String
  ) -> DescribedEvent? {
    guard let place = character(at: position, in: draft) else {
      return nil
    }
    return Self.entry(draft).press(
      at: place.count, holdsRowEnd: place.holdsRowEnd, by: pointer,
      in: DecoratedText(draft, decorations: []))
  }

  /// The event of a drag to the draft's cell at `position`, counted from its first row.
  func dragEvent(
    at position: TerminalPosition, by pointer: PointerEvent, in draft: String
  ) -> DescribedEvent? {
    guard let place = character(at: position, in: draft) else {
      return nil
    }
    return Self.entry(draft).drag(
      to: place.count, holdsRowEnd: place.holdsRowEnd, following: pointer.pressEvent,
      in: DecoratedText(draft, decorations: []))
  }

  /// How many characters stand before the cell at `position`.
  private func character(
    at position: TerminalPosition, in draft: String
  ) -> (count: Int, holdsRowEnd: Bool)? {
    guard let room else {
      return nil
    }
    var rows = rows
    let place = rows.layout(of: draft, in: room).offset(at: position)
    return (
      TextEditState.characters(before: place.offset, in: draft), place.holdsRowEnd
    )
  }

  /// Does what `event` says to `draft` and scrolls to the caret. Moves by a row or a page
  /// go over the rows of the last layout.
  mutating func receive(
    _ event: DescribedEvent, in draft: String, asking host: inout HostRequests
  ) -> Outcome {
    var entry = Self.entry(draft)
    let copied = entry.clipboard(event, state: &text, asking: &host) { _ in
      DecoratedText(draft, decorations: [])
    }
    if case .edit(.move) = TextEntryEvent(event), let room {
      entry.rules.lines = room.lines
      entry.rules.visibleRows = room.rowsInView.count
    }
    let outcome = copied ?? entry.receive(event, state: &text)
    if case .changed(let changed) = outcome, let sent = text.sent {
      follow(changed)
      return .changed(changed, replacing: sent.replaced, by: sent.historyKey)
    }
    guard outcome == .handled else {
      return .ignored
    }
    reveal(in: draft)
    return .handled
  }

  /// Turns the wheel by `rows`; the caret stays where it is. Answers whether they moved.
  mutating func scroll(by turn: Int, in draft: String) -> Bool {
    guard let room else {
      return false
    }
    let layout = rows.layout(of: draft, in: room)
    return text.edit.scroll(byRows: turn, in: layout, size: room.size(of: layout))
  }

  private mutating func reveal(in draft: String) {
    guard let room else {
      return
    }
    let layout = rows.layout(of: draft, in: room)
    text.edit.revealCaret(in: layout, size: room.size(of: layout))
  }
}

extension DocumentSourceRoom {
  fileprivate var lines: TextEditLines { .wrapped(columns: columns) }

  fileprivate func size(of layout: TextEditLayout) -> TerminalSize {
    TerminalSize(
      columns: columns, rows: min(maxRows ?? layout.rowCount, layout.rowCount))
  }
}

extension EditorRows {
  fileprivate mutating func layout(
    of draft: String, in room: DocumentSourceRoom
  ) -> TextEditLayout {
    layout(of: draft, lines: room.lines)
  }
}

// MARK: - Drafts

/// What stands for a draft that was sent to the program: its length and a hash of its
/// bytes, so that many are kept of a long source.
struct DocumentDraft: Hashable, Sendable {
  private let count: Int
  private let hash: Int

  init(_ draft: String) {
    var draft = draft
    count = draft.utf8.count
    hash = draft.withUTF8 { bytes in
      var hasher = Hasher()
      hasher.combine(bytes: UnsafeRawBufferPointer(bytes))
      return hasher.finalize()
    }
  }
}
