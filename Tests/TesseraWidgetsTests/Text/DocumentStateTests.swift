import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Rows 0, 2, 3 and 5 have words when each line of the source is a row.
private let report = """
  # Harbour Lights

  It reads the list of
  harbours and paints

  each one at night
  """

/// `w0` to `w19`, one to a row.
private let twenty = (0..<20).map { "w\($0)" }.joined(separator: "\n")

private func document(
  _ source: String?, comments: [DocumentComment] = [], edit: Bool = false,
  comment: Bool = true
) -> DocumentView {
  var view = DocumentView()
  view.text = source
  return view.editable(edit).commentable(comment).comments(comments)
}

/// A document that has the focus, with the first word of its first row as the position.
private func state(_ document: DocumentView, height: Int = 100) -> DocumentState {
  var state = DocumentState()
  state.reconcile(with: document)
  state.layOutLines(height: height)
  state.focus()
  return state
}

private let handled = DocumentOutcome.handled()
private let passed = DocumentOutcome.passed

// MARK: - Keys

@Suite
struct DocumentKeyTests {
  @Test
  func `Left and Right move the position to the word before or after`() {
    var state = state(document(report))
    #expect(state.here == "Harbour")
    #expect(state.move(.right) == handled)
    #expect(state.move(.right) == handled)
    #expect(state.here == "It")
    #expect(state.move(.left) == handled)
    #expect(state.here == "Lights")
  }

  @Test
  func `Left and Right move past a link without text`() {
    var between = state(document("tide [](https://a.example) lamp"))
    between.go(to: "lamp")
    #expect(between.move(.left) == handled)
    #expect(between.here == "tide")
    #expect(between.move(.right) == handled)
    #expect(between.here == "lamp")

    var last = state(document("tide lamp [](https://a.example)"))
    last.go(to: "lamp")
    #expect(last.move(.right) == passed)
    #expect(last.here == "lamp")
  }

  @Test
  func `Up and Down move to the nearest word of the next row that has words`() {
    var state = state(document(report))
    state.go(to: "Lights")
    #expect(state.move(.down) == handled)
    #expect(state.here == "the")
    #expect(state.move(.down) == handled)
    #expect(state.here == "and")
    #expect(state.move(.down) == handled)
    #expect(state.here == "at")
    #expect(state.move(.up) == handled)
    #expect(state.here == "and")
  }

  @Test
  func `Down between two words as near goes to the left one`() {
    var state = state(document("a bb\nxx yy"))
    state.go(to: "bb")
    _ = state.move(.down)
    #expect(state.here == "xx")
  }

  @Test
  func `a page key moves the position and the view by the rows in view less one`() {
    var state = state(document(twenty), height: 5)
    _ = state.move(.down)
    #expect(state.move(.pageDown) == handled)
    #expect(state.here == "w5")
    #expect(state.offset == 4)
    #expect(state.move(.pageDown) == handled)
    #expect(state.here == "w9")
    #expect(state.offset == 8)
    #expect(state.move(.pageUp) == handled)
    #expect(state.here == "w5")
    #expect(state.offset == 4)
  }

  @Test
  func `a page key that lands on a row without words stops before it, or goes past it`() {
    var short = state(document("w0\n\nw1\n\nw2"), height: 4)
    _ = short.move(.pageDown)
    #expect(short.here == "w1")

    var long = state(document("w0\n\n\n\n\nw1"), height: 3)
    _ = long.move(.pageDown)
    #expect(long.here == "w1")
    _ = long.move(.pageUp)
    #expect(long.here == "w0")
  }

  @Test
  func `Home and End go to the first word and the last, and bring them into sight`() {
    var state = state(document(twenty), height: 5)
    #expect(state.move(.end) == handled)
    #expect(state.here == "w19")
    #expect(state.offset == 15)
    #expect(state.move(.home) == handled)
    #expect(state.here == "w0")
    #expect(state.offset == 0)
  }

  @Test(arguments: [DocumentMove.left, .up, .pageUp, .home])
  func `a key back from the first word is passed on`(move: DocumentMove) {
    var state = state(document(report))
    #expect(state.move(move) == passed)
    #expect(state.move(move, isSelecting: true) == passed)
    #expect(state.here == "Harbour")
    #expect(state.selection == nil)
  }

  @Test(arguments: [DocumentMove.right, .down, .pageDown, .end])
  func `a key on from the last word is passed on`(move: DocumentMove) {
    var state = state(document(report))
    _ = state.move(.end)
    #expect(state.move(move) == passed)
    #expect(state.move(move, isSelecting: true) == passed)
    #expect(state.here == "night")
    #expect(state.selection == nil)
  }

  @Test
  func `past the last word the keys scroll to the rows without words`() {
    var state = state(document("word\n\n---\n\n![A quay](quay.png)"), height: 3)
    #expect(state.move(.down) == handled)
    #expect(state.offset == 1)
    #expect(state.move(.end) == handled)
    #expect(state.offset == 2)
    #expect(state.move(.down) == passed)
    #expect(state.here == "word")
    #expect(state.move(.home) == handled)
    #expect(state.offset == 0)
  }

  @Test
  func `a key brings a position back that the wheel left out of sight`() {
    var state = state(document(twenty), height: 5)
    _ = state.wheel(by: 10)
    #expect(state.here == "w0")
    _ = state.move(.down)
    #expect(state.here == "w1")
    #expect(state.offset == 1)
  }

  @Test
  func `a word broken over rows is one stop, and no key goes to a word not drawn`() {
    var state = DocumentState()
    state.reconcile(with: document("long hidden end"))
    state.layOut(
      DocumentLayout(
        words: [
          DocumentLayout.Word(range: 0..<4, row: 0, columns: 0..<2),
          DocumentLayout.Word(range: 0..<4, row: 1, columns: 0..<2),
          DocumentLayout.Word(range: 12..<15, row: 1, columns: 3..<6),
        ], rowCount: 2, height: 2))
    state.focus()
    _ = state.move(.right)
    #expect(state.here == "end")
    _ = state.move(.left)
    #expect(state.word?.row == 0)
    _ = state.move(.down)
    #expect(state.here == "end")
  }

  @Test
  func `Shift with a key selects whole words and moves the end of the selection`() {
    var state = state(document(report))
    state.go(to: "the")
    #expect(state.move(.right, isSelecting: true) == handled)
    #expect(state.selected == "the list")
    #expect(state.move(.down, isSelecting: true) == handled)
    #expect(state.selected == "the list of\nharbours and paints")
    #expect(state.move(.home, isSelecting: true) == handled)
    #expect(state.selected == "Harbour Lights\n\nIt reads the")
    #expect(state.here == "Harbour")
  }

  @Test
  func `Shift selects nothing while comment is off`() {
    var state = state(document(report, edit: true, comment: false))
    #expect(state.move(.right, isSelecting: true) == passed)
    #expect(state.selection == nil)
    #expect(state.here == "Harbour")
  }

  @Test
  func `a key without Shift empties the selection and moves on from its end`() {
    var state = state(document(report))
    _ = state.move(.right, isSelecting: true)
    #expect(state.move(.right) == handled)
    #expect(state.selection == nil)
    #expect(state.here == "It")
  }

  @Test
  func `a key without Shift empties a selection that ends at the last word`() {
    var state = state(document(report))
    _ = state.move(.end, isSelecting: true)
    #expect(state.move(.down) == handled)
    #expect(state.selection == nil)
    #expect(state.here == "night")
    #expect(state.move(.down) == passed)
  }

  @Test
  func `Enter opens a new note for selected words, whatever comments they touch`() {
    let comment = DocumentComment(id: "a", quote: "Lights", note: "Lamps?")
    var state = state(document(report, comments: [comment]))
    _ = state.move(.right, isSelecting: true)
    #expect(state.enter() == handled)
    #expect(state.note == DocumentNote(quote: "Harbour Lights", at: 2))
  }

  @Test
  func `Enter on a comment's words opens its note, with edit on too`() {
    let comment = DocumentComment(id: "a", quote: "the list", note: "Which?")
    var state = state(document(report, comments: [comment], edit: true))
    state.go(to: "list")
    #expect(state.enter() == handled)
    #expect(state.note == DocumentNote(comment))
  }

  @Test
  func `Enter where comments overlap opens the one whose words start last`() {
    let comments = [
      DocumentComment(id: "late", quote: "two three four", note: ""),
      DocumentComment(id: "early", quote: "one two three", note: ""),
      DocumentComment(id: "short", quote: "two three", note: ""),
    ]
    var state = state(document("one two three four", comments: Array(comments.prefix(2))))
    state.go(to: "two")
    _ = state.enter()
    #expect(state.note?.target == .comment("late"))

    _ = state.escape()
    state.reconcile(with: document("one two three four", comments: comments))
    _ = state.enter()
    #expect(state.note?.target == .comment("short"))
  }

  @Test
  func `Enter on other words opens a new note for the word`() {
    var state = state(document(report))
    state.go(to: "reads")
    #expect(state.enter() == handled)
    #expect(state.note == DocumentNote(quote: "reads", at: 21))
  }

  @Test
  func `Enter on other words starts editing at the word while edit is on`() {
    var state = state(document(report, edit: true))
    state.go(to: "reads")
    #expect(state.enter() == .handled(.editing(true)))
    #expect(state.note == nil)
    #expect(state.editing?.caret(in: state.source) == 21)
  }

  @Test
  func `Enter saves a new note with its quote and place, and empties the selection`() {
    var state = state(document(report))
    _ = state.move(.right, isSelecting: true)
    _ = state.enter()
    state.write("Nice\nname")
    #expect(
      state.enter()
        == .handled(
          .comment(.quote("Harbour Lights", at: 2), note: "Nice\nname")))
    #expect(state.note == nil)
    #expect(state.selection == nil)
  }

  @Test
  func `Enter saves a comment's note, and deletes the comment when the note is empty`() {
    let comment = DocumentComment(id: "a", quote: "Harbour", note: "Which?")
    var state = state(document(report, comments: [comment]))
    _ = state.enter()
    state.write("Whose?")
    #expect(state.enter() == .handled(.comment(.comment("a"), note: "Whose?")))
    #expect(state.note == nil)

    _ = state.enter()
    state.write("")
    #expect(state.enter() == .handled(.uncomment(id: "a")))
    #expect(state.note == nil)
  }

  @Test
  func `Enter in an empty new note closes it and reports nothing`() {
    var state = state(document(report))
    _ = state.enter()
    #expect(state.enter() == handled)
    #expect(state.note == nil)
  }

  @Test
  func `a note closed with Escape opens again with its text, and is gone once saved`() {
    let comment = DocumentComment(id: "a", quote: "Harbour", note: "Lamps?")
    var state = state(document(report, comments: [comment]))
    _ = state.enter()
    state.write("Whose?")
    _ = state.escape()
    #expect(
      state.commentDrafts == [
        DocumentCommentDraft(.comment("a"), text: "Whose?", isOpen: false)
      ]
    )

    _ = state.enter()
    #expect(state.note?.text == "Whose?")
    #expect(state.commentDrafts == [DocumentCommentDraft(.comment("a"), text: "Whose?")])
    _ = state.enter()
    #expect(state.commentDrafts.isEmpty)
  }

  @Test
  func `a new note closed with Escape opens again at any of its words`() {
    var state = state(document(report))
    _ = state.move(.right, isSelecting: true)
    _ = state.enter()
    state.write("Unsaved")
    _ = state.escape()
    _ = state.escape()
    #expect(state.selection == nil)

    _ = state.enter()
    #expect(state.note?.target == .quote("Harbour Lights", at: 2))
    #expect(state.note?.text == "Unsaved")
  }

  @Test
  func `Enter opens a comment before a closed new note on the same word`() {
    let comment = DocumentComment(id: "a", quote: "Lights", note: "Lamps?")
    var state = state(document(report, comments: [comment]))
    _ = state.move(.right, isSelecting: true)
    _ = state.enter()
    state.write("Unsaved")
    _ = state.escape()
    _ = state.escape()

    _ = state.enter()
    #expect(state.note?.target == .comment("a"))
    _ = state.escape()
    _ = state.move(.left)
    _ = state.enter()
    #expect(state.note?.target == .quote("Harbour Lights", at: 2))
    #expect(state.note?.text == "Unsaved")
  }

  @Test
  func `a note that was emptied is not unsaved, open or closed`() {
    let comment = DocumentComment(id: "a", quote: "Harbour", note: "Lamps?")
    var state = state(document(report, comments: [comment]))
    _ = state.enter()
    state.write("")
    #expect(state.commentDrafts.isEmpty)
    _ = state.escape()
    #expect(state.commentDrafts.isEmpty)
    _ = state.enter()
    #expect(state.note?.text == comment.note)
  }

  @Test
  func `Escape closes a note without saving, then empties the selection, then passes`() {
    var state = state(document(report))
    _ = state.move(.right, isSelecting: true)
    _ = state.enter()
    state.write("Unsaved")
    #expect(state.escape() == handled)
    #expect(state.note == nil)
    #expect(state.selected == "Harbour Lights")
    #expect(state.escape() == handled)
    #expect(state.selection == nil)
    #expect(state.here == "Lights")
    #expect(state.escape() == passed)
  }

  @Test(arguments: DocumentMove.allCases)
  func `keys that move are left to the field while a note is open`(move: DocumentMove) {
    var state = state(document(report))
    state.go(to: "list")
    _ = state.enter()
    #expect(state.move(move) == passed)
    #expect(state.here == "list")
    #expect(state.note != nil)
  }

  @Test
  func `a document only to be read has no position, and its keys scroll`() {
    var state = state(document(twenty, comment: false), height: 5)
    #expect(state.word == nil)
    #expect(state.isFocusStop)
    #expect(state.move(.pageDown) == handled)
    #expect(state.offset == 4)
    #expect(state.move(.down) == handled)
    #expect(state.offset == 5)
    #expect(state.move(.right) == passed)
    #expect(state.enter() == passed)
    #expect(state.press(row: 6, column: 0) == passed)
    state.layOutLines(height: 20)
    #expect(!state.isFocusStop)
    #expect(state.move(.down) == passed)
  }

  @Test
  func `at full height a page key moves by the rows the view around it shows`() {
    var state = state(document(twenty), height: 20)
    state.layOutLines(height: 20, rowsInView: 0..<5)
    _ = state.move(.pageDown)
    #expect(state.here == "w4")
    #expect(state.offset == 0)
  }

  @Test
  func `a page key scrolls by the rows in view of a document partly covered`() {
    var state = state(document(twenty), height: 10)
    state.layOutLines(height: 10, rowsInView: 3..<8)
    state.go(to: "w2")
    _ = state.move(.pageDown)
    #expect(state.here == "w6")
    #expect(state.offset == 4)
  }

  @Test
  func `a page key moves one row in a view of one row`() {
    var state = state(document(twenty), height: 1)
    _ = state.move(.pageDown)
    #expect(state.here == "w1")
    #expect(state.offset == 1)
  }

  @Test
  func `Up past the first word scrolls to the rows above it`() {
    var state = state(document("---\n\nword"), height: 1)
    #expect(state.offset == 2)
    #expect(state.move(.up) == handled)
    #expect(state.offset == 1)
  }

  @Test
  func `Shift past the last word is passed on and scrolls nothing`() {
    var state = state(document("one two\n\n---"), height: 1)
    _ = state.move(.right, isSelecting: true)
    #expect(state.move(.down, isSelecting: true) == passed)
    #expect(state.offset == 0)
    #expect(state.selected == "one two")
  }

  @Test
  func `Down from a word broken over rows goes past all of them`() {
    var state = DocumentState()
    state.reconcile(with: document("aaaaaaaaa end"))
    state.layOut(
      DocumentLayout(
        words: (0..<3).map { DocumentLayout.Word(range: 0..<9, row: $0, columns: 0..<3) }
          + [DocumentLayout.Word(range: 10..<13, row: 3, columns: 0..<3)],
        rowCount: 4, height: 4, rowsInView: 0..<4))
    state.focus()
    #expect(state.move(.down) == handled)
    #expect(state.here == "end")
  }

  @Test
  func `Enter, and a key that only empties the selection, bring the position into sight`()
  {
    var state = state(document(twenty), height: 5)
    _ = state.move(.end, isSelecting: true)
    _ = state.wheel(by: -15)
    #expect(state.move(.down) == handled)
    #expect(state.offset == 15)
    _ = state.wheel(by: -15)
    #expect(state.enter() == handled)
    #expect(state.offset == 15)
  }

  @Test
  func `Enter on a comment's words starts editing while comment is off`() {
    let comment = DocumentComment(id: "a", quote: "Harbour", note: "Which?")
    var state = state(document(report, comments: [comment], edit: true, comment: false))
    #expect(state.here == "Harbour")
    #expect(state.enter() == .handled(.editing(true)))
    #expect(state.note == nil)
  }

  @Test
  func `Enter in a note that was empty and still is only closes it`() {
    let comment = DocumentComment(id: "a", quote: "Harbour", note: "")
    var state = state(document(report, comments: [comment]))
    _ = state.enter()
    #expect(state.enter() == handled)
    #expect(state.note == nil)
  }

  @Test
  func `a document to edit or comment on takes the focus though every row is in view`() {
    #expect(state(document("one")).isFocusStop)
    #expect(state(document("one", edit: true, comment: false)).isFocusStop)
    #expect(!state(document("one", comment: false)).isFocusStop)
  }
}

// MARK: - Mouse

@Suite
struct DocumentMouseTests {
  @Test
  func `a drag selects from the pressed word to the one under the pointer`() {
    var state = state(document(report))
    _ = state.press(row: 2, column: 10)
    #expect(state.selection == nil)
    #expect(state.drag(row: 3, column: 2) == handled)
    #expect(state.selected == "the list of\nharbours")
    #expect(state.drag(row: 1, column: 2) == handled)
    #expect(state.selected == "the list of\nharbours")
    #expect(state.drag(row: 0, column: 12) == handled)
    #expect(state.selected == "Lights\n\nIt reads the")
    #expect(state.here == "Lights")
  }

  @Test
  func `a drag selects nothing while comment is off`() {
    var state = state(document(report, edit: true, comment: false))
    _ = state.press(row: 2, column: 10)
    #expect(state.drag(row: 3, column: 2) == passed)
    #expect(state.selection == nil)
  }

  @Test
  func `a click puts the position on the nearest word and empties the selection`() {
    var state = state(document(report))
    _ = state.move(.right, isSelecting: true)
    #expect(state.press(row: 3, column: 60) == handled)
    #expect(state.here == "paints")
    #expect(state.selection == nil)
    #expect(state.press(row: 4, column: 0) == handled)
    #expect(state.here == "paints")
  }

  @Test
  func `a click on the comment button opens a new note for the selected words`() {
    var state = state(document(report))
    #expect(state.pressCommentButton() == passed)
    _ = state.move(.right, isSelecting: true)
    #expect(state.pressCommentButton() == handled)
    #expect(state.note == DocumentNote(quote: "Harbour Lights", at: 2))
  }

  @Test
  func `a click on a comment opens its note while comment is on`() {
    let comment = DocumentComment(id: "a", quote: "list", note: "Which?")
    var state = state(document(report, comments: [comment]))
    #expect(state.pressComment("gone") == passed)
    #expect(state.pressComment("a") == handled)
    #expect(state.note == DocumentNote(comment))
    state.reconcile(
      with: document(report, comments: [comment], edit: true, comment: false))
    #expect(state.pressComment("a") == passed)
    #expect(state.note == nil)
  }

  @Test
  func `a click on Save sends the note, and one on Delete the comment's id`() {
    let comment = DocumentComment(id: "a", quote: "list", note: "Which?")
    var state = state(document(report, comments: [comment]))
    #expect(state.save() == passed)
    #expect(state.delete() == passed)
    _ = state.pressComment("a")
    #expect(state.save() == .handled(.comment(.comment("a"), note: "Which?")))
    _ = state.pressComment("a")
    state.write("Changed")
    #expect(state.delete() == .handled(.uncomment(id: "a")))
    #expect(state.note == nil)
  }

  @Test
  func `a new note has nothing to delete`() {
    var state = state(document(report))
    _ = state.enter()
    #expect(state.delete() == passed)
    #expect(state.note != nil)
  }

  @Test
  func `a press elsewhere closes a note that was not changed`() {
    let comments = [
      DocumentComment(id: "a", quote: "list", note: "Which?"),
      DocumentComment(id: "b", quote: "night", note: "When?"),
    ]
    var state = state(document(report, comments: comments))
    _ = state.pressComment("a")
    #expect(state.pressOutside() == passed)
    #expect(state.note == nil)

    _ = state.pressComment("a")
    #expect(state.press(row: 5, column: 0) == handled)
    #expect(state.note == nil)
    #expect(state.here == "each")

    _ = state.pressComment("a")
    _ = state.pressComment("b")
    #expect(state.note?.target == .comment("b"))
  }

  @Test
  func `a note with unsaved text stays through every press`() {
    let comments = [
      DocumentComment(id: "a", quote: "list", note: "Which?"),
      DocumentComment(id: "b", quote: "night", note: "When?"),
    ]
    var state = state(document(report, comments: comments))
    _ = state.move(.right, isSelecting: true)
    _ = state.pressComment("a")
    state.write("Unsaved")
    let before = state
    #expect(state.press(row: 5, column: 0) == handled)
    #expect(state.drag(row: 5, column: 9) == handled)
    #expect(state.pressComment("b") == handled)
    #expect(state.pressCommentButton() == handled)
    #expect(state.pressOutside() == passed)
    #expect(state == before)
  }

  @Test
  func `the wheel scrolls until no row is further that way, then passes`() {
    var state = state(document(twenty), height: 18)
    #expect(state.wheel(by: -1) == passed)
    #expect(state.wheel(by: 1) == handled)
    #expect(state.wheel(by: 1) == handled)
    #expect(state.offset == 2)
    #expect(state.wheel(by: 1) == passed)
    #expect(state.wheel(by: -1) == handled)
    #expect(state.offset == 1)
    #expect(state.here == "w0")
  }

  @Test
  func `a press between two words goes to the one fewer cells away`() {
    var state = state(document("aa  bb"))
    _ = state.press(row: 0, column: 3)
    #expect(state.here == "bb")
    _ = state.press(row: 0, column: 2)
    #expect(state.here == "aa")
  }

  @Test
  func `a press on a row without words starts the position at the first word in view`() {
    var state = DocumentState()
    state.reconcile(with: document(report))
    state.layOutLines(height: 2)
    _ = state.wheel(by: 1)
    #expect(state.press(row: 1, column: 0) == handled)
    #expect(state.here == "It")
  }

  @Test
  func `a drag past the edge scrolls`() {
    var state = state(document(twenty), height: 5)
    _ = state.press(row: 4, column: 0)
    _ = state.drag(row: 5, column: 0)
    #expect(state.offset == 1)
    #expect(state.selected == "w4\nw5")
  }

  @Test
  func `a drag onto a word that starts out of sight leaves the rows where they are`() {
    let layout = DocumentLayout(
      words: (0..<4).map { DocumentLayout.Word(range: 0..<12, row: $0, columns: 0..<3) }
        + [DocumentLayout.Word(range: 13..<16, row: 4, columns: 0..<3)],
      rowCount: 5, height: 2, rowsInView: 0..<2)
    var state = DocumentState()
    state.reconcile(with: document("aaaaaaaaaaaa end"))
    state.layOut(layout)
    _ = state.wheel(by: 3)
    _ = state.press(row: 4, column: 0)
    _ = state.drag(row: 3, column: 0)
    #expect(state.selection?.range == 0..<16)
    #expect(state.offset == 3)
    state.layOut(layout)
    #expect(state.offset == 3)
  }

  @Test
  func `a drag that no press started selects from where it began`() {
    var state = state(document(report))
    _ = state.drag(row: 2, column: 10)
    _ = state.drag(row: 2, column: 14)
    _ = state.drag(row: 2, column: 18)
    #expect(state.selected == "the list of")
  }

  @Test
  func `a held press does not outlast a new source`() {
    var state = state(document(report))
    _ = state.press(row: 5, column: 12)
    state.reconcile(with: document("one two"))
    state.layOutLines()
    _ = state.drag(row: 0, column: 4)
    #expect(state.selected == "two")
    _ = state.enter()
    #expect(state.note == DocumentNote(quote: "two", at: 4))
  }

  @Test
  func `a press while a note is unsaved leaves no word for a drag to start from`() {
    var state = state(document(report))
    _ = state.press(row: 0, column: 2)
    _ = state.enter()
    state.write("Unsaved")
    _ = state.press(row: 5, column: 0)
    _ = state.escape()
    _ = state.drag(row: 5, column: 5)
    #expect(state.selected == "one")
  }

  @Test
  func `a click on a comment takes the focus, and the rows stay`() {
    let comment = DocumentComment(id: "a", quote: "one", note: "Which?")
    var state = DocumentState()
    state.reconcile(with: document("---\n\none two\n\n---", comments: [comment]))
    state.layOutLines(height: 3)
    _ = state.wheel(by: 1)
    #expect(state.pressComment("a") == handled)
    #expect(state.offset == 1)
    state.layOutLines(height: 1)
    #expect(state.offset == 2)
    _ = state.escape()
    #expect(state.here == "one")
    #expect(state.move(.right) == handled)
    #expect(state.here == "two")
  }

  @Test
  func `a press takes the focus of a document that has no words yet`() {
    var state = DocumentState()
    state.reconcile(with: document(""))
    state.layOutLines()
    #expect(state.press(row: 0, column: 0) == handled)
    state.reconcile(with: document("one two"))
    state.layOutLines()
    #expect(state.here == "one")
  }

  @Test
  func `a press on a document only to be read is kept as its focus when it takes one`() {
    for (height, word) in [(5, "w0"), (20, nil)] {
      var state = DocumentState()
      state.reconcile(with: document(twenty, comment: false))
      state.layOutLines(height: height)
      #expect(state.press(row: 0, column: 0) == passed)
      state.reconcile(with: document(twenty))
      state.layOutLines(height: height)
      #expect(state.here == word)
    }
  }
}

// MARK: - Reset and clamp rules

@Suite
struct DocumentResetTests {
  @Test
  func `the position starts at the first word in view`() {
    var state = DocumentState()
    state.reconcile(with: document(twenty))
    state.layOutLines(height: 5)
    _ = state.wheel(by: 7)
    #expect(state.word == nil)
    state.focus()
    #expect(state.here == "w7")
  }

  @Test
  func `focus that comes back finds the position where it was and shows it`() {
    var state = state(document(twenty), height: 5)
    _ = state.move(.down)
    _ = state.wheel(by: 10)
    state.focus()
    #expect(state.here == "w1")
    #expect(state.offset == 1)
  }

  @Test
  func `a new source keeps the position's offset, clamped to its end`() {
    var state = state(document("one two three four"))
    state.go(to: "three")
    state.reconcile(with: document("one 2 three four"))
    state.layOutLines()
    #expect(state.here == "three")
    state.reconcile(with: document("one"))
    state.layOutLines()
    #expect(state.here == "one")
    state.reconcile(with: document("one two three four"))
    state.layOutLines()
    #expect(state.here == "two")
  }

  @Test
  func `a new source empties the selection, and the same one does not`() {
    var state = state(document(report))
    _ = state.move(.right, isSelecting: true)
    state.reconcile(with: document(report))
    #expect(state.selected == "Harbour Lights")
    state.reconcile(with: document(report + "!"))
    #expect(state.selection == nil)
  }

  @Test
  func `another spelling of the same letters is a new source`() {
    var state = state(document("\u{E9} end"))
    _ = state.move(.right, isSelecting: true)
    state.reconcile(with: document("e\u{301} end"))
    #expect(state.selection == nil)
    #expect(state.words == [0..<2, 3..<6])
  }

  @Test
  func `a comment's note closes when its comment is gone, and not its words`() {
    let comment = DocumentComment(id: "a", quote: "list", note: "Which?")
    var state = state(document(report, comments: [comment]))
    _ = state.pressComment("a")
    state.write("Unsaved")
    state.reconcile(with: document("A new list", comments: [comment]))
    #expect(state.note?.text == "Unsaved")

    var other = state
    other.reconcile(with: document("A new list"))
    #expect(other.note == nil)
    state.reconcile(with: document("Nothing", comments: [comment]))
    #expect(state.note?.text == "Unsaved")
    #expect(state.comments.map(\.isLost) == [true])
  }

  @Test
  func `a new note follows its words in a new source, and closes when they are gone`() {
    var state = state(document("one two"))
    state.go(to: "two")
    _ = state.enter()
    state.write("Unsaved")
    state.reconcile(with: document("zero one two"))
    #expect(state.note?.target == .quote("two", at: 9))
    #expect(state.note?.text == "Unsaved")
    state.reconcile(with: document("zero one"))
    #expect(state.note == nil)
  }

  @Test
  func `a comment is on the words nearest to where the program says`() {
    let source = "The tide at noon.\n\nThe tide at dusk."
    func place(at: Int?) -> [Range<Int>] {
      let comment = DocumentComment(id: "a", quote: "tide", at: at, note: "Which?")
      return state(document(source, comments: [comment])).comments.map(\.range)
    }
    // One off, and past what was written above since the offset was told.
    #expect(place(at: 24) == [23..<27])
    #expect(place(at: 19) == [23..<27])
    #expect(place(at: nil) == [4..<8])
    #expect(place(at: -3) == [4..<8])
    #expect(place(at: .max) == [23..<27])
  }

  @Test
  func `an open note takes the program's new text only while it is not changed`() {
    func comments(_ note: String) -> DocumentView {
      document(
        report, comments: [DocumentComment(id: "a", quote: "list", note: note)])
    }
    var state = state(comments("one"))
    _ = state.pressComment("a")
    state.reconcile(with: comments("two"))
    #expect(state.note?.text == "two")
    #expect(state.note?.isChanged == false)
    state.write("mine")
    state.reconcile(with: comments("three"))
    #expect(state.note?.text == "mine")
    #expect(state.note?.isChanged == true)
  }

  @Test
  func `comment turned off closes the note and empties the selection`() {
    var state = state(document(report, edit: true))
    _ = state.move(.right, isSelecting: true)
    _ = state.enter()
    state.write("Unsaved")
    state.reconcile(with: document(report, edit: true, comment: false))
    #expect(state.note == nil)
    #expect(state.selection == nil)
    #expect(state.here == "Lights")
  }

  @Test
  func `the row offset is clamped to the rows of a new layout`() {
    var state = state(document(twenty, comment: false), height: 5)
    _ = state.move(.end)
    #expect(state.offset == 15)
    state.layOutLines(height: 8)
    #expect(state.offset == 12)
    state.reconcile(with: document("short", comment: false))
    state.layOutLines(height: 8)
    #expect(state.offset == 0)
  }

  @Test
  func `a new layout keeps a position in sight that was, and no other`() {
    var state = state(document(twenty), height: 10)
    _ = state.press(row: 8, column: 0)
    state.layOutLines(height: 5)
    #expect(state.here == "w8")
    #expect(state.offset == 4)
    _ = state.wheel(by: 11)
    state.layOutLines(height: 4)
    #expect(state.offset == 15)
  }

  @Test
  func `a jump scrolls to its heading once for each number`() {
    let source = "# A\n\none\n\n# B\n\ntwo\n\nthree\n\nfour"
    var state = state(document(source), height: 4)
    state.reconcile(with: document(source).jump(DocumentHeadingJump(heading: 1, n: 1)))
    state.layOutLines(height: 4)
    #expect(state.offset == 4)
    #expect(state.here == "A")
    _ = state.wheel(by: -4)
    state.reconcile(with: document(source).jump(DocumentHeadingJump(heading: 1, n: 1)))
    state.layOutLines(height: 4)
    #expect(state.offset == 0)
    state.reconcile(with: document(source).jump(DocumentHeadingJump(heading: 1, n: 2)))
    state.layOutLines(height: 4)
    #expect(state.offset == 4)
  }

  @Test(arguments: [-1, 2])
  func `a jump to a heading that is not there scrolls nothing`(heading: Int) {
    let source = "# A\n\none\n\n# B\n\ntwo"
    var state = state(document(source), height: 2)
    _ = state.wheel(by: 1)
    state.reconcile(
      with: document(source).jump(DocumentHeadingJump(heading: heading, n: 1)))
    state.layOutLines(height: 2)
    #expect(state.offset == 1)
  }

  @Test
  func `a jump waits for its heading, and then scrolls once`() {
    let jump = DocumentHeadingJump(heading: 1, n: 1)
    let source = "# A\n\none\n\n# B\n\ntwo"
    var state = state(document(nil).jump(jump), height: 2)
    state.reconcile(with: document(source).jump(jump))
    state.layOutLines(height: 2)
    #expect(state.offset == 4)
    _ = state.wheel(by: -4)
    state.layOutLines(height: 2)
    #expect(state.offset == 0)
  }

  @Test
  func `words that come while the document has the focus give it a position`() {
    var state = state(document(""))
    #expect(state.word == nil)
    var left = state
    left.blur()
    for source in ["", "one two three"] {
      state.reconcile(with: document(source))
      state.layOutLines()
      left.reconcile(with: document(source))
      left.layOutLines()
    }
    #expect(state.here == "one")
    #expect(left.word == nil)
  }

  @Test
  func `comment turned on while reading starts the position at the first word in view`() {
    var state = state(document(twenty, comment: false), height: 5)
    _ = state.wheel(by: 10)
    state.reconcile(with: document(twenty))
    state.layOutLines(height: 5)
    #expect(state.here == "w10")
    state.focus()
    #expect(state.offset == 10)
  }

  @Test
  func `the position starts at the last word when none is further down`() {
    var state = DocumentState()
    state.reconcile(with: document("one two\n\n---\n\n---"))
    state.layOutLines(height: 2)
    _ = state.wheel(by: 3)
    state.focus()
    #expect(state.here == "two")
    #expect(state.offset == 0)
  }

  @Test
  func `a new layout keeps a position in sight that the last one showed`() {
    var state = state(document(twenty), height: 5)
    _ = state.move(.end)
    _ = state.wheel(by: -5)
    state.layOutLines(height: 20)
    #expect(state.offset == 0)
    state.layOutLines(height: 5)
    #expect(state.offset == 15)
  }

  @Test
  func `a press or a key puts the position in sight again for the next layout`() {
    var pressed = state(document(twenty), height: 5)
    _ = pressed.wheel(by: 10)
    _ = pressed.press(row: 12, column: 0)
    pressed.layOutLines(height: 2)
    #expect(pressed.offset == 11)

    var moved = state(document(twenty), height: 5)
    _ = moved.move(.end)
    _ = moved.wheel(by: -15)
    _ = moved.move(.left)
    #expect(moved.offset == 14)
    moved.layOutLines(height: 3)
    #expect(moved.offset == 16)
  }

  @Test
  func `a position on the row under the view is out of sight`() {
    var state = state(document(twenty), height: 5)
    _ = state.move(.end)
    _ = state.wheel(by: -1)
    state.layOutLines(height: 4)
    #expect(state.offset == 14)
  }

  @Test
  func `an open new note keeps its own words when the source has them twice`() {
    var state = state(document("the tide\n\nthe quay"))
    _ = state.press(row: 2, column: 0)
    _ = state.enter()
    state.write("about the quay")
    state.reconcile(with: document("👍 the tide\n\nthe quay"))
    #expect(state.note?.target == .quote("the", at: 13))
    state.reconcile(with: document("👍 the tide\n\nthe quay at night"))
    #expect(
      state.save()
        == .handled(.comment(.quote("the", at: 13), note: "about the quay")))
  }

  @Test
  func `an open new note moves for words that start with its own letters`() {
    var state = state(document("a tide b tide"))
    _ = state.move(.end)
    _ = state.enter()
    state.reconcile(with: document("a tide b to tide"))
    #expect(state.note?.target == .quote("tide", at: 12))
    state.reconcile(with: document("a tide b"))
    #expect(state.note?.target == .quote("tide", at: 2))
  }

  @Test
  func `a quote spelled anew is looked for again`() {
    func comments(_ quote: String) -> DocumentView {
      document(
        "e\u{301} end", comments: [DocumentComment(id: "a", quote: quote, note: "")]
      )
    }
    var state = state(comments("\u{E9}"))
    #expect(state.comments.map(\.isLost) == [true])
    state.reconcile(with: comments("e\u{301}"))
    #expect(state.comments.map(\.range) == [0..<2])
    #expect(state.comments.map(\.isLost) == [false])
  }

  @Test
  func `the position starts at the first word that the view around it shows`() {
    var full = DocumentState()
    full.reconcile(with: document(twenty))
    full.layOutLines(height: 20, rowsInView: 7..<12)
    full.focus()
    #expect(full.here == "w7")

    var covered = DocumentState()
    covered.reconcile(with: document(twenty))
    covered.layOutLines(height: 10, rowsInView: 3..<8)
    _ = covered.wheel(by: 4)
    covered.focus()
    #expect(covered.here == "w7")
    #expect(covered.offset == 4)
  }

  @Test
  func `a comment that names another place is looked for there`() {
    func comments(at place: Int) -> DocumentView {
      document(
        "tide, tide",
        comments: [
          DocumentComment(id: "a", quote: "tide", at: place, note: "")
        ])
    }
    var state = state(comments(at: 0))
    #expect(state.comments.map(\.range) == [0..<4])
    state.reconcile(with: comments(at: 6))
    #expect(state.comments.map(\.range) == [6..<10])
  }

  @Test
  func `only a comment that is new or moved is looked for in the same source`() {
    let gone = DocumentComment(id: "gone", quote: "ebb", note: "")
    let list = DocumentComment(id: "a", quote: "list", note: "Which?")
    var state = state(document(report, comments: [gone, list]))
    let passes = state.sourcePasses
    let renamed = DocumentComment(id: "a", quote: "list", note: "This?")
    state.reconcile(with: document(report, comments: [renamed, gone]))
    #expect(state.sourcePasses == passes)
    #expect(state.comments.map(\.comment) == [gone, renamed])

    let night = DocumentComment(id: "b", quote: "night", note: "")
    state.reconcile(with: document(report, comments: [renamed, gone, night]))
    #expect(state.sourcePasses == passes + 1)
    #expect(state.comments.map(\.comment) == [gone, renamed, night])

    state.reconcile(with: document(report + "\nebb", comments: [renamed, gone, night]))
    #expect(state.comments.map(\.comment) == [renamed, night, gone])
  }

  @Test
  func `words are collected only for a document to edit or comment on`() {
    var state = state(document(report, comment: false))
    #expect(state.words.isEmpty)
    #expect(state.sourcePasses == 1)
    state.reconcile(with: document(report, edit: true, comment: false))
    #expect(state.words.count == 14)
    #expect(state.sourcePasses == 2)
  }

  @Test
  func `keys and presses never go through a large source again`() {
    let paragraph = "The tide sets how high the water is, in **five** steps.\n\n"
    let source = String(repeating: paragraph, count: 1_000_000 / paragraph.utf8.count + 1)
    let comment = DocumentComment(id: "a", quote: "tide", note: "Which?")
    let document = document(source, comments: [comment])
    var state = state(document, height: 20)
    // One pass to read the source, one for its words, and one to look for the quote.
    #expect(state.sourcePasses == 3)

    for move in DocumentMove.allCases {
      _ = state.move(move)
      _ = state.move(move, isSelecting: true)
      state.reconcile(with: document)
    }
    _ = state.press(row: 0, column: 4)
    _ = state.enter()
    #expect(state.note?.target == .comment("a"))
    state.write("Changed")
    state.reconcile(with: document)
    _ = state.enter()
    _ = state.drag(row: 2, column: 4)
    _ = state.wheel(by: 1)
    state.reconcile(with: document)
    #expect(state.sourcePasses == 3)
  }
}

// MARK: - Words

@Suite
struct DocumentWordTests {
  private func words(_ source: String) -> [String] {
    var state = DocumentState()
    state.reconcile(with: document(source))
    return state.words.map { state.text($0) }
  }

  @Test(arguments: [nil, "", "---", "![A quay](quay.png)"])
  func `a document without words has none to go to or comment on`(source: String?) {
    var state = state(document(source))
    #expect(state.words.isEmpty)
    #expect(state.word == nil)
    for move in DocumentMove.allCases {
      #expect(state.move(move) == passed)
      #expect(state.move(move, isSelecting: true) == passed)
    }
    #expect(state.enter() == passed)
    #expect(state.press(row: 0, column: 0) == handled)
    #expect(state.drag(row: 0, column: 3) == handled)
    #expect(state.selection == nil)
  }

  @Test
  func `words come from every block without the marks around them`() {
    let source = """
      # Top

      > quoted *text*

      - [x] item

      ```swift
      let code
      ```

      | head | b |
      |------|---|
      | cell | c |
      """
    #expect(
      words(source) == [
        "Top", "quoted", "text", "item", "let", "code", "head", "b", "cell", "c",
      ])
  }

  @Test
  func `words come from callouts, formulas and HTML`() {
    let source = """
      > [!NOTE]
      > called out

      $$
      x + y
      $$

      <div>raw</div>
      """
    #expect(words(source) == ["called", "out", "x", "y", "div", "raw", "div"])
  }

  @Test
  func `a word may have marks inside it`() {
    #expect(words("so **un**done") == ["so", "un**done"])
  }

  @Test
  func `a selection ends after whole emoji and combining marks`() {
    let family = "👩‍👩‍👧"
    let cafe = "cafe\u{301}"
    var state = state(document("\(family) at \(cafe) now"))
    _ = state.move(.right, isSelecting: true)
    _ = state.move(.right, isSelecting: true)
    #expect(state.selection?.range == 0..<17)
    _ = state.enter()
    #expect(state.note == DocumentNote(quote: "\(family) at \(cafe)", at: 0))
  }

  @Test
  func `a selection goes across blocks, code and table cells`() {
    let source = """
      # Top

      ```
      let x
      ```

      | a | b |
      |---|---|
      | one two | c |
      """
    var state = state(document(source))
    _ = state.move(.right)
    _ = state.move(.right, isSelecting: true)
    #expect(state.selected == "let x")
    _ = state.move(.end)
    _ = state.move(.left)
    _ = state.move(.left, isSelecting: true)
    #expect(state.selected == "one two")
    _ = state.move(.home, isSelecting: true)
    #expect(
      state.selected == "Top\n\n```\nlet x\n```\n\n| a | b |\n|---|---|\n| one two")
  }
}
