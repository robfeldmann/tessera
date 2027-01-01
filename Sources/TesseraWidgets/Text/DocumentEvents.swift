@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput

/// What a reader's key or press says to a ``DocumentView``. Rows and columns count from the first
/// cell of the document, in view or not.
private enum DocumentEvent: Equatable {
  /// A button was let go where it was pressed.
  case action(DocumentButton)
  case doublePress(row: Int, column: Int, at: Int?)
  case drag(row: Int, column: Int)
  case enter
  case escape
  /// A button is pressed, which does nothing yet.
  case hold(DocumentButton)
  case letGo
  case move(DocumentMove, isSelecting: Bool)
  /// A press on the comment with this id.
  case open(id: String)
  case outside
  case press(row: Int, column: Int, at: Int?)
  /// A later press of a click, on a button that was not under the first. It is taken, so
  /// that the click goes on to the next press, and does nothing.
  case refuse
  /// The view tells the program what it found while it was reconciled.
  case settle
  case sideways(block: Int, by: Int)
  case wheel(Int)

  var described: DescribedEvent {
    func at(
      _ row: Int, _ column: Int, _ place: Int? = nil
    ) -> [String: DescriptionValue] {
      var fields: [String: DescriptionValue] = [
        "row": .integer(row), "column": .integer(column),
      ]
      fields["at"] = place.map { .integer($0) }
      return fields
    }
    switch self {
    case .action(let button):
      return DescribedEvent(name: "docAct", value: .integer(button.rawValue))
    case .doublePress(let row, let column, let place):
      return DescribedEvent(
        name: "docDoublePress", value: .record(at(row, column, place)))
    case .drag(let row, let column):
      return DescribedEvent(name: "docDrag", value: .record(at(row, column)))
    case .enter:
      return DescribedEvent(name: "docEnter")
    case .escape:
      return DescribedEvent(name: "docEscape")
    case .hold(let button):
      return DescribedEvent(name: "docHold", value: .integer(button.rawValue))
    case .letGo:
      return DescribedEvent(name: "docLetGo")
    case .move(let move, let isSelecting):
      return DescribedEvent(
        name: isSelecting ? "docSelect" : "docMove", value: .name(move.rawValue))
    case .open(let id):
      return DescribedEvent(name: "docOpen", value: .string(id))
    case .outside:
      return DescribedEvent(name: "docOutside")
    case .press(let row, let column, let place):
      return DescribedEvent(name: "docPress", value: .record(at(row, column, place)))
    case .refuse:
      return DescribedEvent(name: "docRefuse")
    case .settle:
      return DescribedEvent(name: "docSettle")
    case .sideways(let block, let cells):
      return DescribedEvent(
        name: "docSideways",
        value: .record(["block": .integer(block), "by": .integer(cells)]))
    case .wheel(let rows):
      return DescribedEvent(name: "docWheel", value: .integer(rows))
    }
  }

  init?(_ event: DescribedEvent) {
    var fields: [String: DescriptionValue] = [:]
    if case .record(let record)? = event.value {
      fields = record
    }
    func integer(_ name: String) -> Int? {
      if case .integer(let value)? = fields[name] { value } else { nil }
    }
    switch (event.name, event.value) {
    case ("docAct", .integer(let part)?):
      guard let button = DocumentButton(rawValue: part) else {
        return nil
      }
      self = .action(button)
    case ("docDoublePress", _):
      guard let row = integer("row"), let column = integer("column") else {
        return nil
      }
      self = .doublePress(row: row, column: column, at: integer("at"))
    case ("docDrag", _):
      guard let row = integer("row"), let column = integer("column") else {
        return nil
      }
      self = .drag(row: row, column: column)
    case ("docEnter", _): self = .enter
    case ("docEscape", _): self = .escape
    case ("docHold", .integer(let part)?):
      guard let button = DocumentButton(rawValue: part) else {
        return nil
      }
      self = .hold(button)
    case ("docLetGo", _): self = .letGo
    case ("docMove", .name(let name)?), ("docSelect", .name(let name)?):
      guard let move = DocumentMove(rawValue: name) else {
        return nil
      }
      self = .move(move, isSelecting: event.name == "docSelect")
    case ("docOpen", .string(let id)?): self = .open(id: id)
    case ("docOutside", _): self = .outside
    case ("docPress", _):
      guard let row = integer("row"), let column = integer("column") else {
        return nil
      }
      self = .press(row: row, column: column, at: integer("at"))
    case ("docRefuse", _): self = .refuse
    case ("docSettle", _): self = .settle
    case ("docSideways", _):
      guard let block = integer("block"), let cells = integer("by") else {
        return nil
      }
      self = .sideways(block: block, by: cells)
    case ("docWheel", .integer(let rows)?): self = .wheel(rows)
    default: return nil
    }
  }
}

// MARK: - State

extension DocumentView {
  package var owedEvent: DescribedEvent? {
    viewState.owed == nil && !owesCommentDrafts(of: viewState.document)
      ? nil : DocumentEvent.settle.described
  }

  package func reconcile(
    _ state: inout DocumentViewState, isFocused: Bool, in environment: EnvironmentValues
  ) {
    let note = state.document.note
    state.owed = state.document.reconcile(with: self) ?? state.owed
    state.followNote(from: note)
    state.takeFocus(isFocused)
    state.settleButton(at: environment.now)
    guard let laidOut else {
      return
    }
    let visible = laidOut.visible
    state.layOut(
      width: laidOut.size.columns, height: laidOut.size.rows,
      inView: visible.origin.row..<visible.origin.row + max(visible.size.rows, 0),
      in: environment)
  }

  /// The Comment button shows once the keys have rested. A described surface has its own.
  package func tickRequirement(
    state: DocumentViewState, in environment: EnvironmentValues
  ) -> TickRequirement {
    guard let time = state.restsAt, environment.surfaceKind != .described else {
      return .none
    }
    return .at(time)
  }

  package func receive(
    _ event: DescribedEvent, state: inout DocumentViewState,
    asking host: inout HostRequests
  ) -> EventDisposition {
    let outcome: DocumentOutcome
    if let event = DocumentEvent(event) {
      outcome = take(event, state: &state)
    } else if state.document.editing != nil {
      outcome = state.document.receive(event, asking: &host)
    } else {
      outcome = state.receiveInNote(event, asking: &host)
    }
    if let report = outcome.report {
      send(report)
    }
    tellCommentDrafts(of: &state.document)
    guard !outcome.isHandled else {
      return .handled
    }
    return outcome.report == nil ? receiveReport(event) : .ignored
  }

  private func take(_ event: DocumentEvent, state: inout DocumentViewState)
    -> DocumentOutcome
  {
    // A note with text that is not saved stays as it is under every press.
    let keepsNote = state.document.note?.isChanged == true
    func pressed(_ outcome: DocumentOutcome) -> DocumentOutcome {
      state.keepBlockStill()
      if !keepsNote {
        state.openField()
      }
      // The press gives the focus, which needs it taken.
      return state.document.isFocusStop && !outcome.isHandled
        ? .handled(outcome.report) : outcome
    }
    switch event {
    case .action(let button):
      defer { state.openField() }
      switch button {
      case .comment: return state.document.pressCommentButton()
      case .delete, .deleteByEnter: return state.document.delete()
      case .save: return state.document.save()
      // Its presses are refused.
      case .emptySave: return .handled()
      }
    case .doublePress(let row, let column, let place):
      return pressed(state.document.doublePress(row: row, column: column, at: place))
    case .drag(let row, let column):
      let outcome = state.document.drag(row: row, column: column)
      state.dragged()
      return outcome
    case .enter:
      defer { state.openField() }
      return state.document.enter()
    case .escape:
      defer { state.openField() }
      return state.document.escape()
    case .hold(let button):
      state.document.focusFromPress(on: .button(button))
      return .handled()
    case .letGo:
      state.letGo()
      return .handled()
    case .move(let move, let isSelecting):
      state.selectedByKey()
      // As the wheel does, a key that moves leaves the open note where it scrolls to.
      state.keptOfNote = nil
      return state.document.move(move, isSelecting: isSelecting)
    case .open(let id):
      return pressed(state.document.pressComment(id))
    case .outside:
      defer {
        if !keepsNote {
          state.openField()
        }
      }
      return state.document.pressOutside()
    case .press(let row, let column, let place):
      return pressed(state.document.press(row: row, column: column, at: place))
    case .refuse:
      return .handled()
    case .settle:
      defer { state.owed = nil }
      return .handled(state.owed)
    case .sideways(let block, let cells):
      return state.scrollBlock(block, by: cells) ? .handled() : .passed
    case .wheel(let rows):
      state.keptOfNote = nil
      return state.document.wheel(by: rows)
    }
  }
}

// MARK: - Keys

extension DocumentView {
  private static let moves: [(code: KeyCode, move: DocumentMove)] = [
    (.up, .up), (.down, .down), (.left, .left), (.right, .right), (.pageUp, .pageUp),
    (.pageDown, .pageDown), (.home, .home), (.end, .end),
  ]

  private var isWriting: Bool {
    viewState.document.editing != nil || viewState.document.note != nil
  }

  package var takesFocus: Bool {
    viewState.document.isFocusStop || isWriting
  }

  package var keyBindings: [KeyDeclaration] {
    let document = viewState.document
    func escape(_ label: String) -> KeyDeclaration {
      KeyDeclaration(
        KeyPattern(.escape), label: label, event: DocumentEvent.escape.described,
        priority: 550)
    }
    if let note = document.note {
      let keys = DocumentNoteField.entry(note.text).keys(in: wording).map { key in
        guard key.key == KeyPattern(.enter) else {
          return key
        }
        var save = key
        save.label = wording.legend.buttonTitle(
          note.deletes && document.isDeletable
            ? wording.documentView.delete : wording.documentView.save)
        // Enter only closes a note with nothing in it that it cannot delete.
        save.isListed = !note.text.isEmpty || (note.place == nil && document.isDeletable)
        return save
      }
      // A note that only opens to be deleted has nothing to write, and scrolls instead.
      return (document.isCommentable ? keys : scrollKeys) + deleteKeys(note) + [
        escape(note.isUnsaved ? wording.legend.keep : wording.legend.cancel)
      ]
    }
    if document.editing != nil {
      return DocumentEditing.entry(document.source).keys(in: wording) + [
        escape(wording.legend.done)
      ]
    }
    guard document.hasWordPlaces else {
      return scrollKeys + enterKeys
    }
    return wordKeys + (document.selection == nil ? [] : [escape(wording.legend.cancel)])
  }

  /// Enter, where it opens a comment or starts the editing.
  private var enterKeys: [KeyDeclaration] {
    let document = viewState.document
    let opens = document.commentAtPosition != nil
    guard opens || document.isEditable else {
      return []
    }
    return [
      enterKey(opens ? wording.legend.comment : wording.legend.edit)
    ]
  }

  private var wordKeys: [KeyDeclaration] {
    let document = viewState.document
    var keys = Self.moves.map { code, move in
      KeyDeclaration(
        KeyPattern(code), label: wording.legend.move,
        event: DocumentEvent.move(move, isSelecting: false).described, priority: 530,
        isListed: [.up, .down, .left, .right].contains(move))
    }
    if document.isCommentable {
      keys += Self.moves.map { code, move in
        KeyDeclaration(
          KeyPattern(code, modifiers: .shift), label: wording.legend.select,
          event: DocumentEvent.move(move, isSelecting: true).described, priority: 510,
          isListed: move == .right)
      }
    }
    let comments =
      document.selection != nil || document.commentAtPosition != nil
      || !document.isEditable
      || document.word.map { document.keptNewNote(on: $0.range) != nil } == true
    // Where only deleting is heard, Enter has nothing to do but at a comment.
    if document.isCommentable || document.isEditable || document.commentAtPosition != nil
    {
      keys.append(
        enterKey(
          document.canOpenComments && comments
            ? wording.legend.comment : wording.legend.edit))
    }
    return keys
  }

  /// The keys of a document only to be read, which are those of a scroll view.
  private var scrollKeys: [KeyDeclaration] {
    guard viewState.document.isScrollable else {
      return []
    }
    return Self.moves.filter { $0.move != .left && $0.move != .right }
      .flatMap { code, move in
        RowKeys.declarations(
          code, label: wording.legend.scroll,
          event: DocumentEvent.move(move, isSelecting: false).described,
          priority: .standard, isListed: move == .pageDown)
      }
  }

  /// The caret while the reader writes, and otherwise the word at the position.
  package var revealRect: Rect? {
    let document = viewState.document
    var caret: TerminalPosition?
    if let note = document.note {
      if document.isCommentable, let field = viewState.field,
        let plan = viewState.screen?.plan,
        let row = plan.fieldRow
      {
        let place = field.caret(in: note.text)
        caret = TerminalPosition(
          column: plan.noteColumn + field.lead + place.column, row: row + place.row)
      }
    } else if let editing = document.editing {
      caret = editing.caretPosition(in: document.source)
    } else if let word = document.word {
      return Rect(
        column: word.columns.lowerBound, row: word.row - document.offset,
        columns: word.columns.count, rows: 1)
    }
    return caret.map {
      Rect(column: $0.column, row: $0.row - document.offset, columns: 1, rows: 1)
    }
  }

  package func describedEvent(for input: InputEvent) -> DescribedEvent? {
    let document = viewState.document
    if let note = document.note, let field = viewState.field {
      return document.isCommentable
        ? DocumentNoteField.entry(note.text).event(for: input, state: field.text) : nil
    }
    return document.event(for: input)
  }
}

// MARK: - Pointer

extension DocumentView {
  /// What is under the pointer.
  private enum Place {
    case body
    case button(DocumentButton)
    case comment(id: String)
    /// A cell of the open note's field, counted from its first.
    case field(TerminalPosition)
    case scrollMark
  }

  package var pointerEvents: PointerInterest {
    isWriting
      ? [.hover, .outsidePresses, .presses, .wheel] : [.hover, .presses, .wheel]
  }

  private func enterKey(_ label: String) -> KeyDeclaration {
    KeyDeclaration(
      KeyPattern(.enter), label: label, event: DocumentEvent.enter.described,
      priority: 550)
  }

  /// The key on the Delete button, which the note of a saved comment has. A button takes
  /// no focus, so its key reaches it while the person types.
  private func deleteKeys(_ note: DocumentNote) -> [KeyDeclaration] {
    guard note.place == nil, viewState.document.isDeletable else {
      return []
    }
    return [
      KeyDeclaration(
        DocumentButton.deleteKey,
        label: wording.legend.buttonTitle(wording.documentView.delete),
        event: DocumentEvent.action(.delete).described,
        // An emptied note has the one button, and Enter is listed for it.
        isListed: !note.deletes)
    ]
  }

  /// The cell of the pointer, counted from the document's first and never past its rows.
  private func cell(of pointer: PointerEvent) -> TerminalPosition {
    let last = max((viewState.screen?.rowCount ?? 1) - 1, 0)
    return TerminalPosition(
      column: max(pointer.position.column, 0),
      row: min(max(pointer.position.row + viewState.document.offset, 0), last))
  }

  private func place(
    of pointer: PointerEvent, in environment: EnvironmentValues
  ) -> Place {
    guard let screen = viewState.screen else {
      return .body
    }
    if screen.hasScrollMark, pointer.position.column == pointer.size.columns - 1 {
      return .scrollMark
    }
    let cell = cell(of: pointer)
    guard let plan = screen.plan, cell.row < plan.rows.count,
      cell.row == pointer.position.row + viewState.document.offset,
      let note = plan.rows[cell.row].note, cell.column >= plan.noteColumn
    else {
      return .body
    }
    let column = cell.column - plan.noteColumn
    switch note {
    case .button:
      return column < DocumentButton.comment.width(in: environment, room: plan.noteWidth)
        ? .button(.comment) : .body
    case .comment(let index, _):
      return .comment(id: viewState.document.comments[index].comment.id)
    case .controls(let line):
      let button = viewState.noteButtons(in: environment).first {
        $0.row == line && $0.columns.contains(column - 2)
      }
      return button.map { .button($0.button) }
        ?? .field(TerminalPosition(column: 0, row: (viewState.field?.rowCount ?? 1) - 1))
    case .field(let line):
      return .field(
        TerminalPosition(column: max(column - (viewState.field?.lead ?? 0), 0), row: line)
      )
    case .mark(let index, _):
      let id = viewState.document.comments[index].comment.id
      return viewState.document.note?.target == .comment(id)
        ? .field(TerminalPosition(column: 0, row: 0)) : .comment(id: id)
    }
  }

  package func hoverPart(at pointer: PointerEvent) -> Int? {
    guard case .button(let button) = place(of: pointer, in: pointer.environment),
      button != .emptySave
    else {
      return nil
    }
    return button.rawValue
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press where !pointer.isInside:
      return DocumentEvent.outside.described
    case .press(.left):
      return pressEvent(by: pointer)
    case .drag(.left):
      return dragEvent(by: pointer)
    case .release:
      switch pointer.pressEvent.flatMap(DocumentEvent.init) {
      case .hold(let button):
        guard pointer.isOnPressedView, hoverPart(at: pointer) == button.rawValue else {
          return nil
        }
        return DocumentEvent.action(button).described
      case .press where viewState.document.isCommentable:
        return DocumentEvent.letGo.described
      default:
        return nil
      }
    case .scroll(.up):
      return DocumentEvent.wheel(-1).described
    case .scroll(.down):
      return DocumentEvent.wheel(1).described
    case .scroll(let direction):
      return block(under: cell(of: pointer)).map {
        DocumentEvent.sideways(block: $0, by: direction == .left ? -1 : 1).described
      }
    default:
      return nil
    }
  }

  private func pressEvent(by pointer: PointerEvent) -> DescribedEvent? {
    let document = viewState.document
    let cell = cell(of: pointer)
    let press = DocumentEvent.press(
      row: cell.row, column: cell.column, at: sourcePlace(under: cell)
    ).described
    let place = place(of: pointer, in: pointer.environment)
    if case .scrollMark = place {
      return document.hasUseForWords ? nil : press
    }
    if document.editing != nil {
      return document.pressEvent(row: cell.row, column: cell.column, by: pointer)
    }
    switch place {
    case .body, .scrollMark:
      guard pointer.clickCount == 2, document.isEditable,
        case .body(let start)? = document.lastPress
      else {
        return press
      }
      guard let start else {
        return DocumentEvent.doublePress(
          row: cell.row, column: cell.column, at: sourcePlace(under: cell)
        ).described
      }
      // The first press of the click may have moved the rows.
      return DocumentEvent.doublePress(
        row: document.offset + start.rowInView, column: cell.column, at: start.place
      ).described
    case .button(.emptySave):
      return DocumentEvent.refuse.described
    case .button(let button):
      let isForButton =
        pointer.clickCount == 1 || document.lastPress == .button(button)
      return (isForButton ? DocumentEvent.hold(button) : .refuse).described
    case .comment(let id):
      if document.canOpenComments {
        return DocumentEvent.open(id: id).described
      }
      return document.hasUseForWords ? nil : press
    case .field(let position):
      guard document.isCommentable, let note = document.note, let field = viewState.field
      else {
        return nil
      }
      let place = field.drawing(of: note.text).character(at: position)
      return DocumentNoteField.entry(note.text).press(
        at: place.place, holdsRowEnd: place.holdsRowEnd, by: pointer,
        in: DecoratedText(note.text, decorations: []))
    }
  }

  /// A press may close a note or take a selection away, and with it the rows under a body
  /// too narrow for a margin: the second press of a click is then not for the view that
  /// came up under the pointer.
  package func activates(by event: DescribedEvent) -> Bool {
    switch DocumentEvent(event) {
    case .action, .doublePress, .open, .press: true
    default: false
    }
  }

  private func dragEvent(by pointer: PointerEvent) -> DescribedEvent? {
    let document = viewState.document
    let cell = cell(of: pointer)
    if document.editing != nil {
      return document.dragEvent(row: cell.row, column: cell.column, by: pointer)
    }
    switch pointer.pressEvent.flatMap(DocumentEvent.init) {
    case .press where document.isCommentable:
      return DocumentEvent.drag(row: cell.row, column: cell.column).described
    case nil:
      guard document.isCommentable, let note = document.note, let field = viewState.field,
        let plan = viewState.screen?.plan, let row = plan.fieldRow
      else {
        return nil
      }
      let place = field.drawing(of: note.text).character(
        at: TerminalPosition(
          column: max(cell.column - plan.noteColumn - field.lead, 0),
          row: min(max(cell.row - row, 0), field.rowCount - 1)))
      return DocumentNoteField.entry(note.text).drag(
        to: place.place, holdsRowEnd: place.holdsRowEnd, following: pointer.pressEvent,
        in: DecoratedText(note.text, decorations: []))
    default:
      return nil
    }
  }

  private func bodyRow(at row: Int) -> DocumentRow? {
    guard let plan = viewState.screen?.plan, plan.rows.indices.contains(row) else {
      return nil
    }
    return plan.rows[row].body.map { plan.body.rows[$0] }
  }

  private func block(under cell: TerminalPosition) -> Int? {
    // Without a position each block scrolls on its own.
    guard viewState.document.hasUseForWords, let row = bodyRow(at: cell.row),
      let block = row.block, viewState.sideways[block].canMove
    else {
      return nil
    }
    return block
  }

  /// Where the character drawn at `cell` stands in the source, in UTF-16 units; `nil` when
  /// it is none of the source's. A plain text has a line of its source in every row, so
  /// there a blank row is that line, and past the end of a row is where its text ends.
  private func sourcePlace(under cell: TerminalPosition) -> Int? {
    guard let row = bodyRow(at: cell.row) else {
      return nil
    }
    let offset = row.block.map { viewState.sideways[$0].offset } ?? 0
    let column = cell.column - row.lead + offset
    let source = viewState.document.source
    if cell.column >= row.lead,
      let run = row.runs.first(where: { $0.columns.contains(column) })
    {
      return source.utf16Range(ofUTF8: run.source(at: column)).lowerBound
    }
    guard viewState.document.format == .plainText else {
      return nil
    }
    guard let end = row.runs.last?.origin.range.upperBound else {
      return blankLine(at: cell.row)
    }
    return source.utf16Range(ofUTF8: end..<end).lowerBound
  }

  /// Where the line of a plain text that the blank row `row` shows starts, in UTF-16 units:
  /// as many line ends past the last text above it as there are rows between the two.
  private func blankLine(at row: Int) -> Int? {
    guard let plan = viewState.screen?.plan, let index = plan.rows[row].body else {
      return nil
    }
    let rows = plan.body.rows
    let above = rows[..<index].lastIndex { !$0.runs.isEmpty }
    var ends = index - (above ?? -1) - (above == nil ? 1 : 0)
    let source = viewState.document.source
    let bytes = source.utf8
    var place = above.flatMap { rows[$0].runs.last?.origin.range.upperBound } ?? 0
    var cursor = bytes.index(bytes.startIndex, offsetBy: place)
    while ends > 0, cursor != bytes.endIndex {
      let byte = bytes[cursor]
      bytes.formIndex(after: &cursor)
      place += 1
      // A carriage return and the line feed after it end one line, at the line feed.
      if byte == 0x0A
        || byte == 0x0D && (cursor == bytes.endIndex || bytes[cursor] != 0x0A)
      {
        ends -= 1
      }
    }
    return source.utf16Range(ofUTF8: place..<place).lowerBound
  }
}

extension DocumentPlacedRun {
  /// The UTF-8 units of the source of the character at `column`.
  fileprivate func source(at column: Int) -> Range<Int> {
    var end = columns.lowerBound
    var offset = 0
    for character in text {
      let count = character.utf8.count
      end += cellWidth(of: String(character))
      if column < end {
        return origin.source(of: offset..<offset + count)
      }
      offset += count
    }
    return origin.range.upperBound..<origin.range.upperBound
  }
}

// MARK: - Parts

extension DocumentView {
  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    guard let screen = viewState.screen, let plan = screen.plan, let laidOut else {
      return []
    }
    let environment = laidOut.environment
    let offset = viewState.document.offset
    var parts: [DescribedPart] = []
    for row in offset..<min(offset + size.rows, plan.rows.count) {
      guard let note = plan.rows[row].note else {
        continue
      }
      func add(_ button: DocumentButton, columns: Range<Int>) {
        parts.append(
          DescribedPart(
            role: "docButton", label: button.title(in: environment.wording.documentView),
            rect: Rect(
              column: plan.noteColumn + columns.lowerBound, row: row - offset,
              columns: columns.count, rows: 1)))
      }
      func add(_ comment: DocumentAnchoredComment, label: String) {
        var props: [String: DescriptionValue] = ["number": .integer(comment.number)]
        props["isLost"] = comment.isLost ? .bool(true) : nil
        parts.append(
          DescribedPart(
            role: "docComment", label: label,
            rect: Rect(
              column: plan.noteColumn, row: row - offset,
              columns: max(
                min(size.columns - plan.noteColumn, DocumentFrame.marginWidth), 0),
              rows: 1),
            props: props))
      }
      switch note {
      case .button:
        let width = DocumentButton.comment.width(in: environment, room: plan.noteWidth)
        add(.comment, columns: 0..<width)
      case .comment(let index, line: 0):
        let comment = viewState.document.comments[index]
        // The row above describes a comment that lost its words.
        if !comment.isLost {
          add(comment, label: comment.comment.note)
        }
      case .mark(let index, line: 0):
        let comment = viewState.document.comments[index]
        let words = [environment.wording.documentView.wordsGone, comment.comment.note]
        add(comment, label: words.filter { !$0.isEmpty }.joined(separator: ": "))
      case .controls(let line):
        for place in viewState.noteButtons(in: environment) where place.row == line {
          add(
            place.button,
            columns: place.columns.lowerBound + 2..<place.columns.upperBound + 2)
        }
      case .comment, .field, .mark:
        continue
      }
    }
    return parts
  }
}
