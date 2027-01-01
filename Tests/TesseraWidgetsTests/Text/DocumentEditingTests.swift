import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraCore
@_spi(Kinds) @testable import TesseraWidgets

/// Rows 0, 2 and 3 have words, and row 0 takes two rows of ten cells as a source.
private let report = """
  one two three

  ebb and
  flow
  """

/// A line that takes two rows of ten cells, then `w1` to `w19`, one to a row.
private let twenty =
  (["one two three"] + (1..<20).map { "w\($0)" }).joined(separator: "\n")

private let handled = DocumentOutcome.handled()
private let passed = DocumentOutcome.passed
private let started = DocumentOutcome.handled(.editing(true))
private let ended = DocumentOutcome.handled(.editing(false))

private func document(
  _ source: String?, comments: [DocumentComment] = [], edit: Bool = true,
  comment: Bool = false
) -> DocumentView {
  var view = DocumentView()
  view.text = source
  return view.editable(edit).commentable(comment).comments(comments)
}

/// The pointer pressed, or dragged from where `press` was.
private func pointer(from press: DescribedEvent? = nil) -> PointerEvent {
  var pointer = PointerEvent(
    kind: .press(.left), position: TerminalPosition(column: 0, row: 0),
    size: TerminalSize(columns: 11, rows: 2), charset: .unicode)
  if let press {
    pointer.kind = .drag(.left)
    pointer.pressEvent = press
  }
  return pointer
}

/// A document that has the focus, with the first word of its first row as the position.
private func reading(_ document: DocumentView, height: Int = 100) -> DocumentState {
  var state = DocumentState()
  state.reconcile(with: document)
  state.layOutLines(height: height)
  state.focus()
  return state
}

/// A document whose editing has started with the caret at `place`.
private func editing(_ document: DocumentView, at place: Int = 0) -> DocumentState {
  var state = reading(document)
  _ = state.doublePress(row: 0, column: 0, at: place)
  state.layOutSource()
  return state
}

/// A document being edited whose note `Unsaved`, on the last two words of `source`, was
/// closed with Escape.
private func editingBesideNote(in source: String, at place: Int) -> DocumentState {
  var state = reading(document(source, comment: true))
  _ = state.move(.end)
  _ = state.move(.left, isSelecting: true)
  _ = state.enter()
  state.write("Unsaved")
  _ = state.escape()
  _ = state.escape()
  _ = state.doublePress(row: 0, column: 0, at: place)
  state.layOutSource()
  return state
}

@Suite
struct DocumentKeptNoteTests {
  @Test
  func `a closed note goes along with what is typed before its words`() {
    var state = editingBesideNote(in: "one two three", at: 0)
    #expect(state.commentDrafts.map(\.target) == [.quote("two three", at: 4)])
    _ = state.type("very big ")
    #expect(state.commentDrafts.map(\.target) == [.quote("two three", at: 13)])

    _ = state.escape()
    state.layOutLines()
    _ = state.move(.end)
    _ = state.move(.left, isSelecting: true)
    _ = state.enter()
    #expect(state.note?.target == .quote("two three", at: 13))
    #expect(state.note?.text == "Unsaved")
  }

  @Test
  func `a closed note is on its own words again once they are whole`() {
    var state = editingBesideNote(in: "low tide, low tide", at: 12)
    _ = state.send(.backspace)
    #expect(state.commentDrafts.map(\.text) == ["Unsaved"])
    _ = state.type("o")
    _ = state.escape()
    #expect(state.commentDrafts.map(\.target) == [.quote("low tide", at: 10)])
  }

  @Test
  func `a closed note whose words are gone is kept for the program`() {
    var state = editingBesideNote(in: "one two three", at: 7)
    _ = state.send(.backspace)
    _ = state.escape()
    #expect(state.commentDrafts.map(\.text) == ["Unsaved"])
  }

  @Test
  func `a closed note follows a text of the program while another is edited`() {
    var state = editingBesideNote(in: "one two three", at: 0)
    _ = state.type("so ")
    state.reconcile(with: document("and so one two three", comment: true))
    state.layOutSource()
    _ = state.send(.home)
    _ = state.type("x")
    _ = state.escape()
    #expect(state.commentDrafts.map(\.target) == [.quote("two three", at: 12)])
  }
}

// MARK: - Start and end

@Suite
struct DocumentEditingStartTests {
  @Test
  func `Enter puts the caret at the start of the word at the position`() {
    var state = reading(document(report))
    state.go(to: "and")
    #expect(state.enter() == started)
    #expect(state.caret == 19)
    #expect(state.type("x") == [.handled(.change("one two three\n\nebb xand\nflow"))])
  }

  @Test
  func `A document that starts at its end is entered after everything written`() {
    var state = reading(document("one two\n\nebb and flow.").startsAtEnd())
    #expect(state.enter() == started)
    #expect(state.type("x") == [.handled(.change("one two\n\nebb and flow.x"))])
  }

  @Test
  func `Enter at another word of a document that starts at its end is at that word`() {
    var state = reading(document(report).startsAtEnd())
    _ = state.move(.left)
    #expect(state.enter() == started)
    #expect(state.caret == 19)
  }

  @Test(arguments: [nil, "", "---\n"])
  func `Enter in a document without words starts at the start of the source`(
    source: String?
  ) {
    var state = reading(document(source))
    #expect(state.enter() == started)
    #expect(state.caret == 0)
  }

  @Test
  func `Enter on a commented word opens its note, and a double-click there edits`() {
    let comment = DocumentComment(id: "a", quote: "one", note: "Which?")
    let document = document(report, comments: [comment], comment: true)
    var state = reading(document)
    #expect(state.enter() == handled)
    #expect(state.note == DocumentNote(comment))
    #expect(state.editing == nil)

    #expect(state.doublePress(row: 0, column: 1, at: 1) == started)
    #expect(state.note == nil)
    #expect(state.caret == 1)
  }

  @Test
  func `a double-click on a cell without source starts at the nearest word`() {
    var state = reading(document(report))
    #expect(state.doublePress(row: 1, column: 5, at: nil) == started)
    #expect(state.caret == 15)
  }

  @Test
  func `a double-click leaves an unsaved note open`() {
    var state = reading(document(report, comment: true))
    _ = state.move(.right, isSelecting: true)
    _ = state.enter()
    state.write("Unsaved")
    #expect(state.doublePress(row: 0, column: 0, at: 0) == handled)
    #expect(state.note?.text == "Unsaved")
    #expect(state.editing == nil)
  }

  @Test
  func `a double-click without edit is a press`() {
    var state = reading(document(report, edit: false, comment: true))
    #expect(state.doublePress(row: 0, column: 5, at: 5) == handled)
    #expect(state.editing == nil)
    #expect(state.here == "two")
  }

  @Test
  func `Escape ends the editing and sends no change again`() {
    var state = editing(document("tide"))
    _ = state.type("x")
    #expect(state.escape() == ended)
    #expect(state.editing == nil)
    #expect(state.escape() == passed)
  }

  @Test
  func `edit turned off ends the editing as Escape does`() {
    var state = editing(document("tide"))
    _ = state.type("x")
    #expect(state.reconcile(with: document("tide", edit: false)) == .editing(false))
    #expect(state.editing == nil)
    #expect(state.source == "xtide")
    #expect(state.reconcile(with: document("tide", edit: false)) == nil)
  }

  @Test
  func `the focus lost ends the editing`() {
    var state = editing(document("tide"))
    #expect(state.blur() == .editing(false))
    #expect(state.editing == nil)
    #expect(state.blur() == nil)
  }

  @Test
  func `a press outside ends the editing and goes on to what was pressed`() {
    var state = editing(document("tide"))
    #expect(
      state.pressOutside() == DocumentOutcome(report: .editing(false), isHandled: false))
    #expect(state.pressOutside() == passed)
  }

  @Test
  func `the position after editing is on the word the caret touches`() {
    for (caret, word) in [(4, "two"), (7, "two"), (13, "three"), (14, "ebb")] {
      var state = editing(document(report), at: caret)
      _ = state.escape()
      state.layOutLines()
      #expect(state.here == word, "caret at \(caret)")
    }
  }

  @Test
  func `between two words that touch the position is on the second`() {
    var state = editing(document("日本"), at: 1)
    _ = state.escape()
    state.layOutLines()
    #expect(state.here == "本")
  }

  @Test
  func `the document reads as the draft once the editing ends`() {
    let comment = DocumentComment(id: "a", quote: "tide", note: "")
    var state = editing(document("tide", comments: [comment], comment: true))
    _ = state.type("# High ")
    _ = state.escape()
    state.layOutLines()
    #expect(state.document == MarkdownDocument("# High tide"))
    #expect(state.comments.map(\.range) == [7..<11])
    #expect(state.here == "tide")
  }
}

// MARK: - Drafts

@Suite
struct DocumentDraftTests {
  @Test
  func `every key that changes the draft sends it, and no other key does`() {
    var state = editing(document("ab"))
    #expect(state.type("xy") == [.handled(.change("xab")), .handled(.change("xyab"))])
    #expect(state.send(.right) == handled)
    #expect(state.send(.enter) == .handled(.change("xya\nb")))
    #expect(state.send(.backspace) == .handled(.change("xyab")))
    #expect(state.send(state.event(for: .paste("cd"))) == .handled(.change("xyacdb")))
  }

  @Test
  func `a letter typed over the same letter sends nothing`() {
    var state = editing(document("ab"))
    _ = state.send(.right, .shift)
    #expect(state.type("a") == [handled])
    #expect(state.caret == 1)
  }

  @Test
  func `a late answer to a draft leaves what was typed after it`() {
    var state = editing(document("ab"))
    _ = state.type("xyz")
    for answer in ["xab", "xyab", "xyzab"] {
      state.reconcile(with: document(answer))
      #expect(state.source == "xyzab")
      #expect(state.caret == 3)
    }
    state.undo()
    #expect(state.source == "ab")
  }

  @Test
  func `an answer to one of hundreds of drafts is still known`() {
    var state = editing(document(""))
    _ = state.type(String(repeating: "x", count: 500))
    state.reconcile(with: document("x"))
    #expect(state.source.count == 500)
  }

  @Test
  func `a late answer after the editing leaves the draft`() {
    var state = editing(document("ab"))
    _ = state.type("xy")
    _ = state.escape()
    state.reconcile(with: document("xab"))
    #expect(state.source == "xyab")
  }

  @Test
  func `any other text replaces the draft, and the caret stays by its letters`() {
    var state = editing(document("ab"), at: 1)
    _ = state.type("x")
    state.reconcile(with: document("new axb"))
    #expect(state.source == "new axb")
    #expect(state.caret == 6)
    #expect(state.editing != nil)
    #expect(state.undo().report == nil)
    #expect(state.source == "new axb")
    #expect(state.type("y") == [.handled(.change("new axyb"))])
  }

  @Test
  func `a draft sent before the program's own text is no answer after it`() {
    var state = editing(document("ab"))
    _ = state.type("x")
    state.reconcile(with: document("other"))
    state.reconcile(with: document("xab"))
    #expect(state.source == "xab")
  }

  @Test
  func `a program that never answers keeps the draft, until it gives another text`() {
    var state = editing(document("ab"))
    _ = state.type("x")
    state.reconcile(with: document("ab"))
    _ = state.escape()
    state.reconcile(with: document("ab"))
    #expect(state.source == "xab")
    state.reconcile(with: document("other"))
    #expect(state.source == "other")
    #expect(state.document == MarkdownDocument("other"))
  }

  @Test
  func `a program that skipped an answer can take a draft back after the editing`() {
    var state = editing(document("ab"))
    _ = state.type("x")
    _ = state.send(.backspace)
    _ = state.type("x")
    state.reconcile(with: document("xab"))
    _ = state.escape()

    state.reconcile(with: document("ab"))
    #expect(state.source == "ab")
  }

  @Test
  func `a program that answered nothing can state an old draft after the editing`() {
    var state = editing(document("ab"))
    _ = state.type("x")
    _ = state.send(.backspace)
    _ = state.escape()

    state.reconcile(with: document("xab"))
    #expect(state.source == "xab")
  }

  @Test
  func `an answer that catches up after the editing is the last of them`() {
    var state = editing(document("ab"))
    _ = state.type("x")
    _ = state.send(.backspace)
    _ = state.type("x")
    _ = state.escape()

    state.reconcile(with: document("xab"))
    state.reconcile(with: document("ab"))
    #expect(state.source == "ab")
  }

  @Test
  func `an answer equal to the draft leaves the answers after it late`() {
    var state = editing(document("ab"))
    _ = state.type("x")
    _ = state.send(.backspace)
    _ = state.type("x")
    state.reconcile(with: document("xab"))
    _ = state.type("y")

    state.reconcile(with: document("ab"))
    #expect(state.source == "xyab")
  }

  @Test
  func `an accent spelled another way as the width changes keeps the caret`() {
    var state = editing(document("\u{E9} z"), at: 3)
    state.reconcile(with: document("e\u{301} z"))
    state.layOutSource(
      in: DocumentSourceRoom(columns: 3, maxRows: nil, rowsInView: 0..<9))
    #expect(state.caret == 4)
    #expect(state.editing?.caretRow(in: state.source) == 1)
  }

  @Test
  func `the edits of one editing cannot be taken back in the next`() {
    var state = editing(document("ab"))
    _ = state.type("x")
    _ = state.escape()
    state.layOutLines()
    _ = state.enter()
    #expect(state.undo().report == nil)
    #expect(state.source == "xab")
  }

  @Test
  func `typing never reads the source`() {
    var state = editing(document(twenty, comment: true))
    let passes = state.sourcePasses
    _ = state.type("xyz")
    state.reconcile(with: document("x" + twenty, comment: true))
    state.layOutSource()
    #expect(state.sourcePasses == passes)
  }
}

// MARK: - Comments

@Suite
struct DocumentEditedCommentsTests {
  private let source = "tide and tide"

  private func comment(at place: Int, note: String = "") -> DocumentComment {
    DocumentComment(id: "a", quote: "tide", at: place, note: note)
  }

  /// Where the comment on the word at `at` is after `edit` with the caret at `place`, two
  /// letters into the source put before it, so that `at` no longer has the word.
  private func ranges(
    in source: String = "tide and tide", at: Int = 9, from place: Int,
    _ edit: (inout DocumentState) -> Void
  ) -> [Range<Int>] {
    var state = editing(document(source, comments: [comment(at: at)], comment: true))
    _ = state.type("x ")
    _ = state.escape()
    _ = state.doublePress(row: 0, column: 0, at: place + 2)
    edit(&state)
    _ = state.escape()
    return state.comments.map(\.range)
  }

  @Test
  func `a comment stays on its words until the program sends another place`() {
    var state = editing(document(source, comments: [comment(at: 9)], comment: true))
    _ = state.type("x ")
    _ = state.escape()
    #expect(state.comments.map(\.range) == [11..<15])

    let answered = comment(at: 9, note: "Which?")
    state.reconcile(
      with: document("x tide and tide", comments: [answered], comment: true))
    #expect(state.comments.map(\.range) == [11..<15])

    _ = state.doublePress(row: 0, column: 0, at: 0)
    _ = state.type("é")
    _ = state.escape()
    #expect(state.comments.map(\.range) == [12..<16])

    let placed = comment(at: 3)
    state.reconcile(with: document("x tide and tide", comments: [placed], comment: true))
    #expect(state.comments.map(\.range) == [3..<7])
  }

  @Test
  func `edits on both sides of the words leave the comment on them`() {
    let ranges = ranges(from: -2) { state in
      _ = state.type("👍 ")
      _ = state.send(.end, .control)
      _ = state.type(" tide")
    }
    #expect(ranges == [14..<18])
  }

  @Test
  func `the same word typed before the commented one does not take its comment`() {
    #expect(ranges(from: 9) { _ = $0.type("tide ") } == [16..<20])
    #expect(ranges(from: 13) { _ = $0.type(" tide") } == [11..<15])
  }

  @Test
  func `words taken apart and put together again keep their comment`() {
    let retyped = ranges(from: 13) { state in
      _ = state.send(.backspace)
      _ = state.type("e")
    }
    #expect(retyped == [11..<15])

    let split = ranges(from: 11) { state in
      _ = state.type("t")
      _ = state.send(.backspace)
    }
    #expect(split == [11..<15])

    let doubled = ranges(from: 9) { state in
      _ = state.type("t")
      _ = state.send(.backspace)
    }
    #expect(doubled == [11..<15])

    let joined = ranges(in: "tide att tide", from: 9) { state in
      for _ in 0..<3 {
        _ = state.send(.backspace)
      }
    }
    #expect(joined == [8..<12])

    let replaced = ranges(in: "tide and tide now", from: 11) { state in
      for _ in 0..<4 {
        _ = state.send(.right, .shift)
      }
      _ = state.type("de")
    }
    #expect(replaced == [11..<15])

    let deleted = ranges(from: 9) { state in
      _ = state.send(.end, [.control, .shift])
      _ = state.send(.backspace)
      state.undo()
    }
    #expect(deleted == [11..<15])

    let pasted = ranges(from: 9) { state in
      _ = state.send(.end, [.control, .shift])
      _ = state.send(state.event(for: .paste("a tide out")))
    }
    #expect(pasted == [13..<17])
  }

  @Test
  func `a comment whose words are gone does not go to the same words elsewhere`() {
    var state = editing(
      document(source, comments: [comment(at: 9)], comment: true), at: 13)
    for _ in 0..<4 {
      _ = state.send(.backspace)
    }
    _ = state.escape()
    #expect(state.comments.map(\.isLost) == [true])
  }

  @Test
  func `the program's own text and comments have the program's places`() {
    var state = editing(document(source, comments: [comment(at: 9)], comment: true))
    _ = state.type("x")
    state.reconcile(
      with: document("now tide or a tide", comments: [comment(at: 15)], comment: true))
    _ = state.escape()
    // Neither is there a word at 15, so the comment is still on its own.
    #expect(state.comments.map(\.range) == [14..<18])

    state.reconcile(
      with: document("now tide or a tide", comments: [comment(at: 14)], comment: true))
    _ = state.doublePress(row: 0, column: 0, at: 0)
    _ = state.type("x")
    _ = state.escape()
    #expect(state.comments.map(\.range) == [15..<19])
  }
}

// MARK: - Keys, presses and rows

@Suite
struct DocumentSourceTests {
  @Test
  func `Tab and Escape are not the draft's`() {
    var state = editing(document("ab"))
    #expect(state.send(.tab) == passed)
    #expect(state.send(.tab, .shift) == passed)
    #expect(state.send(.escape) == passed)
    #expect(state.source == "ab")
  }

  @Test
  func `Up and Down go over the rows as drawn, and are passed on at the edges`() {
    var state = editing(document("one two three"), at: 1)
    #expect(state.send(.up) == passed)
    #expect(state.send(.down) == handled)
    #expect(state.caret == 9)
    #expect(state.send(.down) == passed)
    #expect(state.send(.up) == handled)
    #expect(state.caret == 1)
  }

  @Test
  func `a page key moves the caret by the rows in view`() {
    var state = editing(document(twenty))
    state.layOutSource(height: 5)
    _ = state.send(.pageDown)
    #expect(state.editing?.caretRow(in: state.source) == 4)
    _ = state.send(.pageDown)
    #expect(state.offset == 4)
  }

  @Test
  func `a press moves the caret, and a drag selects source`() throws {
    var state = editing(document("one two three"))
    let press = try #require(state.pressEvent(row: 1, column: 2, by: pointer()))
    #expect(state.send(press) == handled)
    #expect(state.caret == 10)

    #expect(
      state.send(state.dragEvent(row: 0, column: 4, by: pointer(from: press))) == handled)
    #expect(state.type("x") == [.handled(.change("one xree"))])
  }

  @Test(arguments: [("é x", 1, 1), ("e\u{301} x", 1, 2), ("日 x", 2, 1), ("👩‍👧 x", 2, 5)])
  func `a press after a character of several units goes after it`(
    source: String, column: Int, caret: Int
  ) throws {
    var state = editing(document(source))
    let press = try #require(state.pressEvent(row: 0, column: column, by: pointer()))
    _ = state.send(press)
    #expect(state.caret == caret)

    _ = state.send(state.dragEvent(row: 0, column: column + 1, by: pointer(from: press)))
    _ = state.type("-")
    #expect(state.source.hasSameBytes(as: source.replacing(" ", with: "-")))
  }

  @Test
  func `a press or a drag past the end of a wrapped row stays on that row`() throws {
    var state = editing(document("abcdefghijklm"))
    let press = try #require(state.pressEvent(row: 0, column: 10, by: pointer()))
    _ = state.send(press)
    #expect(state.caret == 10)
    #expect(state.editing?.caretRow(in: state.source) == 0)

    let start = try #require(state.pressEvent(row: 0, column: 2, by: pointer()))
    _ = state.send(start)
    _ = state.send(state.dragEvent(row: 0, column: 10, by: pointer(from: start)))
    #expect(state.caret == 10)
    #expect(state.editing?.caretRow(in: state.source) == 0)
  }

  @Test
  func `the keys that copy and cut take the selected source`() throws {
    var state = editing(document("one two"))
    for _ in 0..<4 {
      _ = state.send(.right, .shift)
    }

    var host = HostRequests(node: .root, copyLimit: 1_000)
    let copy = try #require(
      state.event(for: .key(Key(code: .character("c"), modifiers: .control))))
    #expect(state.receive(copy, asking: &host) == handled)
    #expect(host.copyRequest?.text == "one ")

    host = HostRequests(node: .root, copyLimit: 1_000)
    let cut = try #require(
      state.event(for: .key(Key(code: .character("x"), modifiers: .control))))
    #expect(state.receive(cut, asking: &host) == .handled(.change("two")))
    #expect(host.copyRequest?.text == "one ")
  }

  @Test
  func `what a reader does is passed on while the source shows`() {
    let comment = DocumentComment(id: "a", quote: "one", note: "")
    var state = editing(document(report, comments: [comment], comment: true))
    let before = state
    #expect(state.move(.right) == passed)
    #expect(state.move(.right, isSelecting: true) == passed)
    #expect(state.enter() == passed)
    #expect(state.press(row: 0, column: 0) == passed)
    #expect(state.drag(row: 0, column: 0) == passed)
    #expect(state.pressComment("a") == passed)
    state.layOutLines()
    #expect(state == before)
  }

  @Test
  func `the word at the caret keeps its row when the view switches`() {
    var state = reading(document(twenty), height: 5)
    state.go(to: "w10")
    _ = state.wheel(by: 2)
    #expect(state.offset == 8)
    _ = state.enter()
    state.layOutSource(height: 5)
    // The first line takes two rows here, so the word is one row further down.
    #expect(state.offset == 9)
    #expect(state.editing?.caretRow(in: state.source) == 2)

    _ = state.send(.down)
    _ = state.escape()
    state.layOutLines(height: 5)
    #expect(state.here == "w11")
    #expect(state.offset == 8)
  }

  @Test
  func `the word at the caret keeps its row only as far as the rows go`() {
    var state = reading(document(twenty), height: 5)
    _ = state.enter()
    state.layOutSource(height: 5)
    #expect(state.offset == 0)
    _ = state.send(.end, .control)
    #expect(state.offset == 16)
    _ = state.escape()
    state.layOutLines(height: 5)
    #expect(state.here == "w19")
    #expect(state.offset == 15)
  }

  @Test
  func `a double-click on a blank row keeps the row of the word it edits`() {
    var state = reading(document(report), height: 2)
    _ = state.wheel(by: 1)
    #expect(state.doublePress(row: 1, column: 0, at: nil) == started)
    state.layOutSource(height: 2)
    #expect(state.caret == 15)
    #expect(state.editing?.caretRow(in: state.source) == 1)
  }

  @Test
  func `a page key at full height moves by the rows in view`() {
    var state = editing(document(twenty))
    state.layOutSource(
      in: DocumentSourceRoom(columns: 11, maxRows: nil, rowsInView: 3..<8))
    _ = state.send(.pageDown)
    #expect(state.editing?.caretRow(in: state.source) == 4)
  }

  @Test
  func `the wheel after the editing moves the rows for good`() {
    var state = reading(document(twenty), height: 5)
    state.go(to: "w10")
    _ = state.enter()
    state.layOutSource(height: 5)
    _ = state.escape()
    state.layOutLines(height: 5)

    _ = state.wheel(by: -4)
    let offset = state.offset
    state.layOutLines(height: 5)
    #expect(state.offset == offset)
  }

  @Test
  func `the word keeps its row when edit turns off and leaves nothing to do at one`() {
    var state = reading(document(twenty), height: 5)
    state.go(to: "w10")
    _ = state.wheel(by: 2)
    _ = state.enter()
    state.layOutSource(height: 5)
    _ = state.type("x")

    state.reconcile(with: document(twenty, edit: false))
    state.layOutLines(height: 5)
    #expect(state.offset == 8)
  }

  @Test
  func `a new text that ends the editing shows the word at the caret`() {
    var state = reading(document(twenty), height: 5)
    state.go(to: "w10")
    _ = state.enter()
    state.layOutSource(height: 5)

    let new = String(repeating: "new\n", count: 200) + twenty
    state.reconcile(with: document(new, comment: true).editable(false))
    state.layOutLines(height: 5)
    #expect(state.here == "w10")
    #expect((state.offset..<state.offset + 5).contains(210))
  }

  @Test
  func `the wheel leaves the caret, and typing brings it back into sight`() {
    var state = editing(document(twenty))
    state.layOutSource(height: 5)
    #expect(state.wheel(by: 6) == handled)
    state.layOutSource(height: 5)
    #expect(state.offset == 6)
    #expect(state.caret == 0)
    _ = state.type("x")
    #expect(state.offset == 0)
    #expect(state.wheel(by: -1) == passed)
  }

  @Test
  func `a jump waits until the editing ends`() {
    let source = twenty + "\n# End\n" + twenty
    var state = editing(document(source))
    state.reconcile(with: document(source).jump(DocumentHeadingJump(heading: 0, n: 1)))
    state.layOutSource(height: 5)
    #expect(state.offset == 0)
    _ = state.escape()
    state.layOutLines(height: 5)
    #expect(state.offset == 20)
  }
}

// MARK: - Random runs

/// Long runs of edits against a program that answers late, never, or with something else,
/// held against a model that keeps every text whole.
@Suite(.timeLimit(.minutes(2)))
struct DocumentEditingRandomTests {
  /// SplitMix64: the same numbers from the same seed on every platform.
  private struct Generator: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
      state &+= 0x9E37_79B9_7F4A_7C15
      var mixed = state
      mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
      mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
      return mixed ^ (mixed >> 31)
    }
  }

  /// The page's rules, written down plainly.
  private struct Reference {
    var draft: [Character]
    var stated: String
    /// Every draft sent and not answered, whole.
    var unanswered: [String] = []
    /// The caret in characters; `nil` while the document is read.
    var caret: Int?
    /// The drafts of this editing since the program last replaced one.
    var earlier: [String] = []
    /// Whether an edit came last that is there to take back.
    var isEdited = false

    var text: String { String(draft) }

    init(_ source: String) {
      draft = Array(source)
      stated = source
    }

    mutating func start(at place: Int) {
      caret = place
      earlier = [text]
      isEdited = false
    }

    /// The report the edit is due.
    mutating func replace(_ range: Range<Int>, with new: [Character]) -> DocumentReport? {
      guard !range.isEmpty || !new.isEmpty else {
        return nil
      }
      draft.replaceSubrange(range, with: new)
      caret = range.lowerBound + new.count
      isEdited = true
      return sent()
    }

    mutating func sent() -> DocumentReport {
      earlier.append(text)
      if unanswered.last != text {
        unanswered.append(text)
      }
      return .change(text)
    }

    /// While nobody edits, a program that says what the document shows has said all it was
    /// going to: whatever comes later is news.
    mutating func rest() {
      if caret == nil, stated == text {
        unanswered = []
      }
    }

    /// Whether the draft was replaced.
    mutating func take(_ text: String) -> Bool {
      guard text != stated else {
        return false
      }
      stated = text
      if let answered = unanswered.firstIndex(of: text) {
        unanswered.removeFirst(answered + 1)
        return false
      }
      unanswered = []
      guard text != self.text else {
        return false
      }
      draft = Array(text)
      earlier = [text]
      isEdited = false
      return true
    }
  }

  @Test(arguments: 1...40)
  func `a run agrees with the rules of the page`(seed: UInt64) {
    var random = Generator(state: seed)
    var model = Reference("# Tide\n\nIt *ebbs* and flows")
    var isEditable = true
    /// The drafts the program was sent and has not looked at.
    var inbox: [String] = []
    var state = DocumentState()
    state.reconcile(with: document(model.stated))
    state.layOutLines(height: 4)

    for step in 0..<400 {
      var expected: DocumentReport?
      var report: DocumentReport?
      let choice = Int.random(in: 0..<100, using: &random)
      if choice < 25 {
        // The program: late, or with something else, or it leaves out some drafts.
        var text = model.stated
        if choice < 4 {
          text = String((0..<12).map { _ in letter(using: &random) })
        } else if choice < 8 {
          inbox = Array(inbox.dropFirst(3))
        } else if !inbox.isEmpty {
          text = inbox.removeFirst()
        }
        isEditable = choice != 24
        let isReplaced = model.take(text)
        report = state.reconcile(with: document(text, edit: isEditable))
        if model.caret != nil, !isEditable {
          model.caret = nil
          expected = .editing(false)
        } else if model.caret != nil, isReplaced {
          model.caret = characters(before: state.caret, in: model.draft)
          #expect(model.caret != nil)
        }
      } else if let caret = model.caret {
        switch choice {
        case 25..<60:
          let letter = letter(using: &random)
          expected = model.replace(caret..<caret, with: [letter])
          report = state.send(.character(letter)).report
        case 60..<65:
          expected = model.replace(caret..<caret, with: ["\n"])
          report = state.send(.enter).report
        case 65..<70:
          expected = model.replace(caret..<caret, with: ["b", "\n", "a"])
          report = state.send(state.event(for: .paste("b\na"))).report
        case 70..<78:
          expected = model.replace(max(caret - 1, 0)..<caret, with: [])
          report = state.send(.backspace).report
        case 78..<84:
          model.caret = max(caret - 1, 0)
          report = state.send(.left).report
        case 84..<88:
          model.caret = min(caret + 1, model.draft.count)
          report = state.send(.right).report
        case 88..<95:
          // How many edits one key takes back is the editor's to say; it must be a draft
          // of this editing.
          let isUndo = choice < 93
          report = (isUndo ? state.undo() : state.send(.character("y"), .control)).report
          #expect(
            !isUndo || !model.isEdited || report != nil, "seed \(seed), step \(step)")
          model.isEdited = false
          if case .change(let draft) = report {
            #expect(model.earlier.contains(draft), "seed \(seed), step \(step)")
            #expect(draft != model.text)
            model.draft = Array(draft)
            expected = model.sent()
          }
          model.caret = characters(before: state.caret, in: model.draft)
        default:
          model.caret = nil
          expected = .editing(false)
          switch choice {
          case 95, 96: report = state.escape().report
          case 97: report = state.pressOutside().report
          default:
            report = state.blur()
            state.focus()
          }
        }
      } else if isEditable {
        let place = Int.random(in: 0...model.draft.count, using: &random)
        model.start(at: place)
        expected = .editing(true)
        report =
          state.doublePress(
            row: 0, column: 0, at: String(model.draft[..<place]).utf16.count
          ).report
      }
      model.rest()
      if case .change(let draft) = report {
        inbox.append(draft)
      }

      #expect(report == expected, "seed \(seed), step \(step)")
      #expect(state.source == model.text, "seed \(seed), step \(step)")
      let caret = model.caret.map { String(model.draft[..<$0]).utf16.count }
      #expect(state.caret == caret, "seed \(seed), step \(step)")
      if model.caret == nil {
        #expect(state.document == MarkdownDocument(model.text))
        state.layOutLines(height: 4)
      } else {
        state.layOutSource(height: 4)
        let row = state.editing?.caretRow(in: state.source)
        #expect(row.map((0..<4).contains) == true, "seed \(seed), step \(step)")
      }
      guard report == expected, state.source == model.text, state.caret == caret else {
        return
      }
    }
  }

  private func letter(using random: inout Generator) -> Character {
    let letters: [Character] = ["a", "b", " ", "*", "#", "é", "日", "👩‍🚀"]
    return letters[Int.random(in: letters.indices, using: &random)]
  }

  /// How many characters stand before the place `offset` in UTF-16 units; `nil` when it is
  /// inside of one.
  private func characters(before offset: Int?, in draft: [Character]) -> Int? {
    var units = 0
    for (count, character) in draft.enumerated() {
      if units == offset {
        return count
      }
      units += character.utf16.count
    }
    return units == offset ? draft.count : nil
  }
}
