@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// What a ``DocumentView`` takes and how its rows are placed in that, as it is drawn.
struct DocumentScreen: Equatable, Sendable {
  var size: TerminalSize
  /// `nil` while the source is edited.
  var plan: DocumentPlan?
  var rowCount: Int
  /// Whether the last column is the scroll mark's.
  var hasScrollMark: Bool
}

/// The field of the open note and where it stands.
struct DocumentNoteField: Equatable, Sendable {
  private var rows = EditorRows()
  var text: TextEntryState
  /// The number of its comment; `nil` for a new note.
  var label: String?
  /// Whether the number stands on a row above, with what says that the words are gone.
  var isUnderMark = false
  /// The cells of a row, the caret's after the last character included.
  private(set) var columns = 1
  private(set) var rowCount = 1

  /// The first cell of the text, from the rail on.
  var lead: Int { 2 + (label.map { cellWidth(of: $0) + 1 } ?? 0) }

  init(_ note: String) {
    text = TextEntryState(Self.entry(note))
  }

  static func entry(_ note: String) -> TextEntry {
    var entry = TextEntry(note)
    entry.copies = true
    entry.rules = TextEditRules(lines: .multiple, enter: .submits)
    return entry
  }

  /// Lays `note` out in a comment of `width` cells.
  mutating func layOut(_ note: String, width: Int) {
    columns = max(width - lead, 1)
    let layout = rows.layout(of: note, lines: .wrapped(columns: columns))
    rowCount = layout.rowCount
  }

  /// Takes the text the program put in the note's place.
  mutating func follow(_ note: String) {
    Self.entry(note).settle(&text)
  }

  func caret(in note: String) -> TerminalPosition {
    var rows = rows
    return rows.layout(of: note, lines: .wrapped(columns: columns)).position(
      of: text.edit)
  }

  func drawing(of note: String) -> TextEntryDrawing {
    var rows = rows
    return TextEntryDrawing(
      Self.entry(note), state: text,
      size: TerminalSize(columns: columns, rows: rowCount),
      layout: rows.layout(of: note, lines: .wrapped(columns: columns)))
  }

  /// Does what `event` says to `note`.
  mutating func receive(
    _ event: DescribedEvent, in note: String, asking host: inout HostRequests
  ) -> TextEntry.Outcome {
    var entry = Self.entry(note)
    let copied = entry.clipboard(event, state: &text, asking: &host) { _ in
      DecoratedText(note, decorations: [])
    }
    if case .edit(.move) = TextEntryEvent(event) {
      entry.rules.lines = .wrapped(columns: columns)
      entry.rules.visibleRows = rowCount
    }
    let outcome = copied ?? entry.receive(event, state: &text)
    if case .changed(let changed) = outcome {
      Self.entry(changed).settle(&text)
    }
    return outcome
  }
}

/// What of the open note a layout keeps in sight.
enum DocumentKeptOfNote: Equatable, Sendable {
  case caret
  /// The field with its buttons, and the caret first.
  case whole
}

/// What a ``DocumentView`` keeps: what the reader is doing, and how that was last laid out.
package struct DocumentViewState: Equatable, Sendable {
  /// How long the keys must rest before the Comment button shows.
  private static let rest = Duration.milliseconds(300)

  var document = DocumentState()
  /// The field of ``DocumentState/note``.
  private(set) var field: DocumentNoteField?
  /// How far each block of code or table is scrolled.
  private(set) var sideways: [SidewaysScroll] = []
  private(set) var screen: DocumentScreen?
  /// What ``DocumentView/reconcile(_:isFocused:in:)`` found and the program is not told yet.
  var owed: DocumentReport?
  /// What of the open note the layout keeps in sight.
  var keptOfNote: DocumentKeptOfNote?
  /// Whether the button of the selected words shows.
  private(set) var showsButton = false
  /// When the keys have rested long enough for the button.
  private(set) var restsAt: Duration?
  private var isDragging = false
  private var wasFocused = false
  /// The word its block was last scrolled to, or that was pressed where it stood.
  private var shownWord: Range<Int>?
  private let cache = DocumentCache()

  /// The blocks that scroll sideways on their own, each with the cells it takes, counted
  /// from the first in view. A document with a position scrolls the block that is in.
  var stops: [DocumentBlockStop] {
    guard !document.hasUseForWords, let plan = screen?.plan else {
      return []
    }
    return plan.body.blocks.indices.filter { sideways[$0].canMove }.map { index in
      let rows = plan.blockRows[index]
      return DocumentBlockStop(
        index: index, plan: plan,
        cells: Rect(
          column: 0, row: rows.lowerBound - document.offset,
          columns: plan.body.blocks[index].width, rows: rows.count))
    }
  }

  package init() {}

  /// The caches say nothing about what a document shows, so they are not compared.
  package static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.document == rhs.document && lhs.field == rhs.field && lhs.sideways == rhs.sideways
      && lhs.screen == rhs.screen && lhs.owed == rhs.owed
      && lhs.keptOfNote == rhs.keptOfNote && lhs.showsButton == rhs.showsButton
      && lhs.restsAt == rhs.restsAt && lhs.isDragging == rhs.isDragging
      && lhs.wasFocused == rhs.wasFocused && lhs.shownWord == rhs.shownWord
  }

  // MARK: Frame

  /// The document is drawn, which ends what the cache counts as one frame's asking.
  func endFrame() {
    cache.endFrame()
  }

  // MARK: Focus

  mutating func takeFocus(_ isFocused: Bool) {
    field?.text.isFocused = isFocused
    guard isFocused != wasFocused else {
      return
    }
    wasFocused = isFocused
    if !isFocused {
      owed = document.blur() ?? owed
    } else if !document.hasFocus {
      document.focus()
    }
  }

  // MARK: Button

  /// Takes the time, which is what the button waits for after a key.
  mutating func settleButton(at now: Duration) {
    guard document.selection != nil, document.note == nil else {
      showsButton = false
      restsAt = nil
      isDragging = false
      return
    }
    guard !showsButton, !isDragging else {
      return
    }
    let time = restsAt ?? now + Self.rest
    showsButton = now >= time
    restsAt = showsButton ? nil : time
  }

  mutating func selectedByKey() {
    showsButton = false
    restsAt = nil
    // A drag whose release was lost is over with the next key.
    isDragging = false
  }

  mutating func dragged() {
    showsButton = false
    restsAt = nil
    isDragging = true
    keepBlockStill()
  }

  /// The pointer was let go, which is when the button shows for what it selected.
  mutating func letGo() {
    isDragging = false
    showsButton = document.selection != nil
  }

  // MARK: Note

  /// Has a field for the note just opened, or none.
  mutating func openField() {
    field = document.note.map { DocumentNoteField($0.text) }
    keptOfNote = field == nil ? nil : .whole
  }

  /// Has a field for the note the program opened, or its text in the field of the one that
  /// was open, where the caret stays with its letters. `before` is that note.
  mutating func followNote(from before: DocumentNote?) {
    guard let note = document.note, note.text != before?.text else {
      return
    }
    guard field != nil, before?.target == note.target else {
      openField()
      return
    }
    field?.follow(note.text)
  }

  mutating func receiveInNote(
    _ event: DescribedEvent, asking host: inout HostRequests
  ) -> DocumentOutcome {
    guard let note = document.note,
      let outcome = field?.receive(event, in: note.text, asking: &host)
    else {
      return .passed
    }
    // Only a press comes without the focus, which it gives.
    if !document.hasFocus {
      document.focusFromPress(on: .field)
    }
    switch outcome {
    case .changed(let text):
      document.write(text)
    case .handled:
      break
    case .ignored:
      return .passed
    case .submitted:
      defer { openField() }
      return document.save()
    }
    switch TextEntryEvent(event) {
    case .place, .span:
      document.lastPress = .field
      // The caret is under the pointer, where the rest of the note must not move it.
      keptOfNote = .caret
    default:
      keptOfNote = .whole
    }
    return .handled()
  }

  // MARK: Blocks

  /// Leaves the block of the word at the position where it is: the word was pressed there.
  mutating func keepBlockStill() {
    shownWord = document.word?.range
  }

  mutating func scrollBlock(_ index: Int, by cells: Int) -> Bool {
    sideways.indices.contains(index) && sideways[index].move(by: cells)
  }

  private mutating func fitBlocks(of body: DocumentBody) {
    if sideways.count != body.blocks.count {
      sideways = body.blocks.map { _ in SidewaysScroll() }
    }
    for (index, block) in body.blocks.enumerated() {
      sideways[index].fit(content: block.total, viewport: block.shown)
    }
  }

  /// Scrolls the block of the word at the position until the word shows.
  private mutating func revealWord(in plan: DocumentPlan) {
    let word = document.word
    guard word?.range != shownWord else {
      return
    }
    shownWord = word?.range
    guard let word, let row = plan.rows[word.row].body.map({ plan.body.rows[$0] }),
      let block = row.block
    else {
      return
    }
    let columns = word.columns.lowerBound - row.lead..<word.columns.upperBound - row.lead
    let shown = plan.body.blocks[block].shown
    let offset = sideways[block].offset
    if columns.lowerBound < offset || columns.count > shown {
      _ = sideways[block].move(by: columns.lowerBound - offset)
    } else if columns.upperBound > offset + shown {
      _ = sideways[block].move(by: columns.upperBound - shown - offset)
    }
  }
}

// MARK: - Layout

extension DocumentViewState {
  /// Lays the document out in the cells offered, as many as it likes where one is `nil`.
  /// Of its rows a person sees `inView`, counted from the first drawn, or all.
  mutating func layOut(
    width: Int?, height: Int?, inView: Range<Int>? = nil,
    in environment: EnvironmentValues
  ) {
    guard document.editing == nil else {
      field = nil
      layOutSource(width: width, height: height, inView: inView, in: environment)
      return
    }
    if document.note == nil {
      field = nil
    }
    var (plan, frame) = plan(width: width, hasScrollMark: false, in: environment)
    let hasScrollMark = height.map { plan.rows.count > $0 } ?? false
    if hasScrollMark {
      (plan, frame) = self.plan(width: width, hasScrollMark: true, in: environment)
    }
    let mark = hasScrollMark ? 1 : 0
    // At its own width a document with a margin must have it again.
    let natural = max(plan.width + mark, frame.hasMargin ? DocumentFrame.leastWidth : 0)
    let rows = min(plan.rows.count, height ?? .max)
    var layout = plan.layout
    layout.height = height ?? plan.rows.count
    layout.rowsInView = inView ?? 0..<rows
    document.layOut(layout)
    fitBlocks(of: plan.body)
    revealWord(in: plan)
    if let keptOfNote, let field, let note = document.note, let first = plan.fieldRow {
      let end = plan.rows[first...].firstIndex {
        switch $0.note {
        case .controls, .field: false
        default: true
        }
      }
      let caret = first + field.caret(in: note.text).row
      let marks = plan.rows[..<first].reversed().prefix {
        if case .mark = $0.note { true } else { false }
      }
      let whole = first - marks.count..<(end ?? plan.rows.count)
      let kept = keptOfNote == .caret ? caret..<caret + 1 : whole
      // A note that takes no text is read from its start.
      document.reveal(kept, from: document.isCommentable ? caret : whole.lowerBound)
    }
    screen = DocumentScreen(
      size: TerminalSize(columns: width.map { min($0, natural) } ?? natural, rows: rows),
      plan: plan, rowCount: plan.rows.count, hasScrollMark: hasScrollMark)
  }

  private mutating func plan(
    width: Int?, hasScrollMark: Bool, in environment: EnvironmentValues
  ) -> (DocumentPlan, DocumentFrame) {
    let source = document.source
    let comments = document.comments.map { comment in
      (
        comment: comment, words: source.utf8Range(ofUTF16: comment.range),
        label: DocumentNumber.label(comment.number, in: environment.charset)
      )
    }
    let frame = DocumentFrame(
      width: width, readable: environment.readableWidth,
      hasNotes: document.isCommentable || !comments.isEmpty, hasScrollMark: hasScrollMark)
    let body = cache.body(
      of: document,
      numbers: comments.filter { !$0.comment.isLost }.map {
        DocumentNumber(words: $0.words, label: $0.label)
      },
      room: frame.body, in: environment)

    var items = comments.enumerated().map { index, comment in
      let room = frame.noteWidth - 3 - cellWidth(of: comment.label)
      return DocumentNoteItem(
        words: comment.words,
        mark: comment.comment.isLost
          ? DocumentNoteItem.Mark(
            index: index,
            lines: DocumentNoteItem.lines(
              of: environment.wording.documentView.wordsGone, width: room))
          : nil,
        content: .comment(
          index,
          lines: DocumentNoteItem.lines(of: comment.comment.comment.note, width: room)))
    }
    if let note = document.note, field != nil {
      let (index, words): (Int?, Range<Int>)
      switch note.target {
      case .comment(let id):
        index = comments.firstIndex { $0.comment.comment.id == id }
        words = index.map { comments[$0].words } ?? 0..<0
      case .quote(let quote, let start):
        index = nil
        words = source.utf8Range(ofUTF16: start..<start + quote.utf16.count)
      }
      let mark = index.flatMap { items[$0].mark }
      field?.label = index.map { comments[$0].label }
      field?.isUnderMark = mark != nil
      field?.layOut(note.text, width: frame.noteWidth)
      let buttons = DocumentButton.note(
        note, isCommentable: document.isCommentable, isDeletable: document.isDeletable)
      let item = DocumentNoteItem(
        words: words,
        mark: mark,
        content: .open(
          rows: field?.rowCount ?? 1,
          controls: DocumentButton.places(
            buttons, width: frame.noteWidth - 2, in: environment
          ).last.map { $0.row + 1 } ?? 0))
      if let index {
        items[index] = item
      } else {
        let place = items.partitioningIndex { $0.words.lowerBound > words.lowerBound }
        items.insert(item, at: place)
      }
    }
    let selected = showsButton && document.isCommentable ? document.selection : nil
    let plan = cache.plan(
      DocumentPlanParts(
        body: body, items: items,
        selected: selected.map { source.utf8Range(ofUTF16: $0.range) },
        hasMargin: frame.hasMargin, keepsRow: document.isEditable))
    return (plan, frame)
  }

  private mutating func layOutSource(
    width: Int?, height: Int?, inView: Range<Int>?, in environment: EnvironmentValues
  ) {
    // The caret has a cell after a row that is full.
    var columns = min(environment.readableWidth + 1, max(width ?? .max, 1))
    var rows = document.sourceRowCount(columns: columns)
    let hasScrollMark = height.map { rows > $0 } ?? false
    if hasScrollMark, let width {
      columns = max(min(columns, width - 1), 1)
      rows = document.sourceRowCount(columns: columns)
    }
    let shown = min(rows, height ?? .max)
    document.layOutSource(
      in: DocumentSourceRoom(
        columns: columns, maxRows: height, rowsInView: inView ?? 0..<shown))
    // All the width offered, so that the document has it again when the editing ends.
    screen = DocumentScreen(
      size: TerminalSize(
        columns: width ?? columns + (hasScrollMark ? 1 : 0), rows: shown),
      rowCount: rows, hasScrollMark: hasScrollMark)
  }

  /// The UTF-8 units of the draft that are its Markdown marks.
  func sourceMarks() -> [Range<Int>] {
    document.format == .markdown ? cache.marks(of: document.source) : []
  }
}

// MARK: - Buttons

/// A button of a document.
enum DocumentButton: Int, Sendable {
  case comment = 0
  case delete = 2
  /// The Delete that stands where Save did, once a saved comment's note is emptied.
  case deleteByEnter = 3
  /// A new note's Save while nothing is written, which is disabled.
  case emptySave = 4
  case save = 1

  /// The key that presses Delete while its comment's note is open.
  static let deleteKey = KeyPattern(.character("d"), modifiers: .control)

  /// The buttons of the open `note`. A new note has nothing to delete, and saving an
  /// emptied one is deleting it, so one button says so.
  static func note(
    _ note: DocumentNote, isCommentable: Bool, isDeletable: Bool
  ) -> [Self] {
    guard note.place == nil else {
      return [note.text.isEmpty ? .emptySave : .save]
    }
    guard isCommentable else {
      return isDeletable ? [.delete] : []
    }
    guard isDeletable else {
      return [note.text.isEmpty ? .emptySave : .save]
    }
    return note.deletes ? [.deleteByEnter] : [.save, .delete]
  }

  /// Where each of `buttons` stands: beside each other, and the ones there is no room for
  /// on a row of their own.
  static func places(
    _ buttons: [Self], width: Int, in environment: EnvironmentValues
  ) -> [(button: Self, row: Int, columns: Range<Int>)] {
    var row = 0
    var column = 0
    return buttons.map { button in
      let cells = button.width(in: environment, room: width)
      if column > 0, column + cells > width {
        row += 1
        column = 0
      }
      defer { column += cells + 1 }
      return (button, row, column..<column + cells)
    }
  }

  func title(in words: Wording.DocumentView) -> String {
    switch self {
    case .comment: words.comment
    case .delete, .deleteByEnter: words.delete
    case .emptySave, .save: words.save
    }
  }

  /// The button's cells; ``ButtonCells/runs(fitting:)`` cuts a title there is no room for.
  func cells(in environment: EnvironmentValues) -> ButtonCells {
    let isDanger = self == .delete || self == .deleteByEnter
    let button = Button(
      title(in: environment.wording.documentView),
      role: isDanger ? .destructive : .primary
    ).cuttingLabel()
      .disabled(self == .emptySave)
    return
      (self == .delete
      ? button.keyboardShortcut("ctrl", "d") : button.keyboardShortcut("enter"))
      .cells(in: environment)
  }

  /// The cells the button takes of `room`, none where a narrow document leaves no room.
  func width(in environment: EnvironmentValues, room: Int) -> Int {
    min(cells(in: environment).runs.reduce(0) { $0 + $1.width }, max(room, 0))
  }
}
