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

private func doc(
  _ source: String?, comments: [DocMarginComment] = [], edit: Bool = false,
  comment: Bool = true
) -> Doc {
  Doc(source).edit(edit).comment(comment).comments(comments)
}

/// A document that has the focus, with the first word of its first row as the position.
private func state(_ doc: Doc, height: Int = 100) -> DocState {
  var state = DocState()
  state.reconcile(with: doc)
  state.layOutLines(height: height)
  state.focus()
  return state
}

extension DocState {
  /// The text of the word at the reading position.
  fileprivate var here: String? { word.map { text($0.range) } }

  fileprivate var selected: String? { selection.map { text($0.range) } }

  /// Lays each line of the source out as a row, with a cell for each UTF-16 unit.
  fileprivate mutating func layOutLines(height: Int = 100) {
    var starts = [0]
    var headings: [Int] = []
    for (row, line) in source.split(separator: "\n", omittingEmptySubsequences: false)
      .enumerated()
    {
      if line.hasPrefix("#") {
        headings.append(row)
      }
      starts.append(starts[row] + line.utf16.count + 1)
    }
    var row = 0
    let words = words.map { word in
      while starts[row + 1] <= word.lowerBound {
        row += 1
      }
      return DocLayout.Word(
        range: word, row: row,
        columns: word.lowerBound - starts[row]..<word.upperBound - starts[row])
    }
    layOut(
      DocLayout(
        words: words, rowCount: starts.count - 1, headings: headings, height: height))
  }

  /// Moves right until the position is on `word`.
  fileprivate mutating func go(to word: String) {
    while here != word, move(.right).isHandled {}
  }

  fileprivate func text(_ range: Range<Int>) -> String {
    String(decoding: Array(source.utf16)[range], as: UTF16.self)
  }
}

private let handled = DocOutcome.handled()
private let passed = DocOutcome.passed

// MARK: - Keys

@Suite
struct DocKeyTests {
  @Test
  func `Left and Right move the position to the word before or after`() {
    var state = state(doc(report))
    #expect(state.here == "Harbour")
    #expect(state.move(.right) == handled)
    #expect(state.move(.right) == handled)
    #expect(state.here == "It")
    #expect(state.move(.left) == handled)
    #expect(state.here == "Lights")
  }

  @Test
  func `Up and Down move to the nearest word of the next row that has words`() {
    var state = state(doc(report))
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
    var state = state(doc("a bb\nxx yy"))
    state.go(to: "bb")
    _ = state.move(.down)
    #expect(state.here == "xx")
  }

  @Test
  func `a page key moves the position and the view by the rows in view less one`() {
    var state = state(doc(twenty), height: 5)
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
    var short = state(doc("w0\n\nw1\n\nw2"), height: 4)
    _ = short.move(.pageDown)
    #expect(short.here == "w1")

    var long = state(doc("w0\n\n\n\n\nw1"), height: 3)
    _ = long.move(.pageDown)
    #expect(long.here == "w1")
    _ = long.move(.pageUp)
    #expect(long.here == "w0")
  }

  @Test
  func `Home and End go to the first word and the last, and bring them into sight`() {
    var state = state(doc(twenty), height: 5)
    #expect(state.move(.end) == handled)
    #expect(state.here == "w19")
    #expect(state.offset == 15)
    #expect(state.move(.home) == handled)
    #expect(state.here == "w0")
    #expect(state.offset == 0)
  }

  @Test(arguments: [DocMove.left, .up, .pageUp, .home])
  func `a key back from the first word is passed on`(move: DocMove) {
    var state = state(doc(report))
    #expect(state.move(move) == passed)
    #expect(state.move(move, isSelecting: true) == passed)
    #expect(state.here == "Harbour")
    #expect(state.selection == nil)
  }

  @Test(arguments: [DocMove.right, .down, .pageDown, .end])
  func `a key on from the last word is passed on`(move: DocMove) {
    var state = state(doc(report))
    _ = state.move(.end)
    #expect(state.move(move) == passed)
    #expect(state.move(move, isSelecting: true) == passed)
    #expect(state.here == "night")
    #expect(state.selection == nil)
  }

  @Test
  func `past the last word the keys scroll to the rows without words`() {
    var state = state(doc("word\n\n---\n\n![A quay](quay.png)"), height: 3)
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
    var state = state(doc(twenty), height: 5)
    _ = state.wheel(by: 10)
    #expect(state.here == "w0")
    _ = state.move(.down)
    #expect(state.here == "w1")
    #expect(state.offset == 1)
  }

  @Test
  func `a word broken over rows is one stop, and no key goes to a word not drawn`() {
    var state = DocState()
    state.reconcile(with: doc("long hidden end"))
    state.layOut(
      DocLayout(
        words: [
          DocLayout.Word(range: 0..<4, row: 0, columns: 0..<2),
          DocLayout.Word(range: 0..<4, row: 1, columns: 0..<2),
          DocLayout.Word(range: 12..<15, row: 1, columns: 3..<6),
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
    var state = state(doc(report))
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
    var state = state(doc(report, edit: true, comment: false))
    #expect(state.move(.right, isSelecting: true) == passed)
    #expect(state.selection == nil)
    #expect(state.here == "Harbour")
  }

  @Test
  func `a key without Shift empties the selection and moves on from its end`() {
    var state = state(doc(report))
    _ = state.move(.right, isSelecting: true)
    #expect(state.move(.right) == handled)
    #expect(state.selection == nil)
    #expect(state.here == "It")
  }

  @Test
  func `a key without Shift empties a selection that ends at the last word`() {
    var state = state(doc(report))
    _ = state.move(.end, isSelecting: true)
    #expect(state.move(.down) == handled)
    #expect(state.selection == nil)
    #expect(state.here == "night")
    #expect(state.move(.down) == passed)
  }

  @Test
  func `Enter opens a new note for selected words, whatever comments they touch`() {
    let comment = DocMarginComment(id: "a", quote: "Lights", note: "Lamps?")
    var state = state(doc(report, comments: [comment]))
    _ = state.move(.right, isSelecting: true)
    #expect(state.enter() == handled)
    #expect(state.note == DocNote(quote: "Harbour Lights", at: 2))
  }

  @Test
  func `Enter on a comment's words opens its note, with edit on too`() {
    let comment = DocMarginComment(id: "a", quote: "the list", note: "Which?")
    var state = state(doc(report, comments: [comment], edit: true))
    state.go(to: "list")
    #expect(state.enter() == handled)
    #expect(state.note == DocNote(comment))
  }

  @Test
  func `Enter where comments overlap opens the one whose words start last`() {
    let comments = [
      DocMarginComment(id: "late", quote: "two three four", note: ""),
      DocMarginComment(id: "early", quote: "one two three", note: ""),
      DocMarginComment(id: "short", quote: "two three", note: ""),
    ]
    var state = state(doc("one two three four", comments: Array(comments.prefix(2))))
    state.go(to: "two")
    _ = state.enter()
    #expect(state.note?.subject == .comment(id: "late"))

    _ = state.escape()
    state.reconcile(with: doc("one two three four", comments: comments))
    _ = state.enter()
    #expect(state.note?.subject == .comment(id: "short"))
  }

  @Test
  func `Enter on other words opens a new note for the word`() {
    var state = state(doc(report))
    state.go(to: "reads")
    #expect(state.enter() == handled)
    #expect(state.note == DocNote(quote: "reads", at: 21))
  }

  @Test
  func `Enter on other words is left to editing while edit is on`() {
    var state = state(doc(report, edit: true))
    #expect(state.enter() == passed)
    #expect(state.note == nil)
  }

  @Test
  func `Enter saves a new note with its quote and place, and empties the selection`() {
    var state = state(doc(report))
    _ = state.move(.right, isSelecting: true)
    _ = state.enter()
    state.write("Nice\nname")
    #expect(
      state.enter()
        == .handled(
          .comment(.words(quote: "Harbour Lights", at: 2), note: "Nice\nname")))
    #expect(state.note == nil)
    #expect(state.selection == nil)
  }

  @Test
  func `Enter saves a comment's note, and deletes the comment when the note is empty`() {
    let comment = DocMarginComment(id: "a", quote: "Harbour", note: "Which?")
    var state = state(doc(report, comments: [comment]))
    _ = state.enter()
    state.write("Whose?")
    #expect(state.enter() == .handled(.comment(.comment(id: "a"), note: "Whose?")))
    #expect(state.note == nil)

    _ = state.enter()
    state.write("")
    #expect(state.enter() == .handled(.uncomment(id: "a")))
    #expect(state.note == nil)
  }

  @Test
  func `Enter in an empty new note closes it and reports nothing`() {
    var state = state(doc(report))
    _ = state.enter()
    #expect(state.enter() == handled)
    #expect(state.note == nil)
  }

  @Test
  func `Escape closes a note without saving, then empties the selection, then passes`() {
    var state = state(doc(report))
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

  @Test(arguments: DocMove.allCases)
  func `keys that move are left to the field while a note is open`(move: DocMove) {
    var state = state(doc(report))
    state.go(to: "list")
    _ = state.enter()
    #expect(state.move(move) == passed)
    #expect(state.here == "list")
    #expect(state.note != nil)
  }

  @Test
  func `a document only to be read has no position, and its keys scroll`() {
    var state = state(doc(twenty, comment: false), height: 5)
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
}

// MARK: - Mouse

@Suite
struct DocMouseTests {
  @Test
  func `a drag selects from the pressed word to the one under the pointer`() {
    var state = state(doc(report))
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
    var state = state(doc(report, edit: true, comment: false))
    _ = state.press(row: 2, column: 10)
    #expect(state.drag(row: 3, column: 2) == passed)
    #expect(state.selection == nil)
  }

  @Test
  func `a click puts the position on the nearest word and empties the selection`() {
    var state = state(doc(report))
    _ = state.move(.right, isSelecting: true)
    #expect(state.press(row: 3, column: 60) == handled)
    #expect(state.here == "paints")
    #expect(state.selection == nil)
    #expect(state.press(row: 4, column: 0) == handled)
    #expect(state.here == "paints")
  }

  @Test
  func `a click on the comment button opens a new note for the selected words`() {
    var state = state(doc(report))
    #expect(state.pressCommentButton() == passed)
    _ = state.move(.right, isSelecting: true)
    #expect(state.pressCommentButton() == handled)
    #expect(state.note == DocNote(quote: "Harbour Lights", at: 2))
  }

  @Test
  func `a click on a comment opens its note while comment is on`() {
    let comment = DocMarginComment(id: "a", quote: "list", note: "Which?")
    var state = state(doc(report, comments: [comment]))
    #expect(state.pressComment("gone") == passed)
    #expect(state.pressComment("a") == handled)
    #expect(state.note == DocNote(comment))
    state.reconcile(with: doc(report, comments: [comment], edit: true, comment: false))
    #expect(state.pressComment("a") == passed)
    #expect(state.note == nil)
  }

  @Test
  func `a click on Save sends the note, and one on Delete the comment's id`() {
    let comment = DocMarginComment(id: "a", quote: "list", note: "Which?")
    var state = state(doc(report, comments: [comment]))
    #expect(state.save() == passed)
    #expect(state.delete() == passed)
    _ = state.pressComment("a")
    #expect(state.save() == .handled(.comment(.comment(id: "a"), note: "Which?")))
    _ = state.pressComment("a")
    state.write("Changed")
    #expect(state.delete() == .handled(.uncomment(id: "a")))
    #expect(state.note == nil)
  }

  @Test
  func `a new note has nothing to delete`() {
    var state = state(doc(report))
    _ = state.enter()
    #expect(state.delete() == passed)
    #expect(state.note != nil)
  }

  @Test
  func `a press elsewhere closes a note that was not changed`() {
    let comments = [
      DocMarginComment(id: "a", quote: "list", note: "Which?"),
      DocMarginComment(id: "b", quote: "night", note: "When?"),
    ]
    var state = state(doc(report, comments: comments))
    _ = state.pressComment("a")
    #expect(state.pressOutside() == passed)
    #expect(state.note == nil)

    _ = state.pressComment("a")
    #expect(state.press(row: 5, column: 0) == handled)
    #expect(state.note == nil)
    #expect(state.here == "each")

    _ = state.pressComment("a")
    _ = state.pressComment("b")
    #expect(state.note?.subject == .comment(id: "b"))
  }

  @Test
  func `a note with unsaved text stays through every press`() {
    let comments = [
      DocMarginComment(id: "a", quote: "list", note: "Which?"),
      DocMarginComment(id: "b", quote: "night", note: "When?"),
    ]
    var state = state(doc(report, comments: comments))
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
    var state = state(doc(twenty), height: 18)
    #expect(state.wheel(by: -1) == passed)
    #expect(state.wheel(by: 1) == handled)
    #expect(state.wheel(by: 1) == handled)
    #expect(state.offset == 2)
    #expect(state.wheel(by: 1) == passed)
    #expect(state.wheel(by: -1) == handled)
    #expect(state.offset == 1)
    #expect(state.here == "w0")
  }
}

// MARK: - Reset and clamp rules

@Suite
struct DocResetTests {
  @Test
  func `the position starts at the first word in view`() {
    var state = DocState()
    state.reconcile(with: doc(twenty))
    state.layOutLines(height: 5)
    _ = state.wheel(by: 7)
    #expect(state.word == nil)
    state.focus()
    #expect(state.here == "w7")
  }

  @Test
  func `focus that comes back finds the position where it was and shows it`() {
    var state = state(doc(twenty), height: 5)
    _ = state.move(.down)
    _ = state.wheel(by: 10)
    state.focus()
    #expect(state.here == "w1")
    #expect(state.offset == 1)
  }

  @Test
  func `a new source keeps the position's offset, clamped to its end`() {
    var state = state(doc("one two three four"))
    state.go(to: "three")
    state.reconcile(with: doc("one 2 three four"))
    state.layOutLines()
    #expect(state.here == "three")
    state.reconcile(with: doc("one"))
    state.layOutLines()
    #expect(state.here == "one")
    state.reconcile(with: doc("one two three four"))
    state.layOutLines()
    #expect(state.here == "two")
  }

  @Test
  func `a new source empties the selection, and the same one does not`() {
    var state = state(doc(report))
    _ = state.move(.right, isSelecting: true)
    state.reconcile(with: doc(report))
    #expect(state.selected == "Harbour Lights")
    state.reconcile(with: doc(report + "!"))
    #expect(state.selection == nil)
  }

  @Test
  func `another spelling of the same letters is a new source`() {
    var state = state(doc("\u{E9} end"))
    _ = state.move(.right, isSelecting: true)
    state.reconcile(with: doc("e\u{301} end"))
    #expect(state.selection == nil)
    #expect(state.words == [0..<2, 3..<6])
  }

  @Test
  func `a comment's note closes when its comment or its words are gone`() {
    let comment = DocMarginComment(id: "a", quote: "list", note: "Which?")
    var state = state(doc(report, comments: [comment]))
    _ = state.pressComment("a")
    state.write("Unsaved")
    state.reconcile(with: doc("A new list", comments: [comment]))
    #expect(state.note?.text == "Unsaved")

    var other = state
    other.reconcile(with: doc("A new list"))
    #expect(other.note == nil)
    state.reconcile(with: doc("Nothing", comments: [comment]))
    #expect(state.note == nil)
  }

  @Test
  func `a new note follows its words in a new source, and closes when they are gone`() {
    var state = state(doc("one two"))
    state.go(to: "two")
    _ = state.enter()
    state.write("Unsaved")
    state.reconcile(with: doc("zero one two"))
    #expect(state.note?.subject == .words(quote: "two", at: 9))
    #expect(state.note?.text == "Unsaved")
    state.reconcile(with: doc("zero one"))
    #expect(state.note == nil)
  }

  @Test
  func `an open note takes the program's new text only while it is not changed`() {
    func comments(_ note: String) -> Doc {
      doc(report, comments: [DocMarginComment(id: "a", quote: "list", note: note)])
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
    var state = state(doc(report, edit: true))
    _ = state.move(.right, isSelecting: true)
    _ = state.enter()
    state.write("Unsaved")
    state.reconcile(with: doc(report, edit: true, comment: false))
    #expect(state.note == nil)
    #expect(state.selection == nil)
    #expect(state.here == "Lights")
  }

  @Test
  func `the row offset is clamped to the rows of a new layout`() {
    var state = state(doc(twenty, comment: false), height: 5)
    _ = state.move(.end)
    #expect(state.offset == 15)
    state.layOutLines(height: 8)
    #expect(state.offset == 12)
    state.reconcile(with: doc("short", comment: false))
    state.layOutLines(height: 8)
    #expect(state.offset == 0)
  }

  @Test
  func `a new layout keeps a position in sight that was, and no other`() {
    var state = state(doc(twenty), height: 10)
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
    var state = state(doc(source), height: 4)
    state.reconcile(with: doc(source).jump(DocHeadingJump(heading: 1, n: 1)))
    state.layOutLines(height: 4)
    #expect(state.offset == 4)
    #expect(state.here == "A")
    _ = state.wheel(by: -4)
    state.reconcile(with: doc(source).jump(DocHeadingJump(heading: 1, n: 1)))
    state.layOutLines(height: 4)
    #expect(state.offset == 0)
    state.reconcile(with: doc(source).jump(DocHeadingJump(heading: 1, n: 2)))
    state.layOutLines(height: 4)
    #expect(state.offset == 4)
  }

  @Test(arguments: [-1, 2])
  func `a jump to a heading that is not there scrolls nothing`(heading: Int) {
    let source = "# A\n\none\n\n# B\n\ntwo"
    var state = state(doc(source), height: 2)
    _ = state.wheel(by: 1)
    state.reconcile(with: doc(source).jump(DocHeadingJump(heading: heading, n: 1)))
    state.layOutLines(height: 2)
    #expect(state.offset == 1)
  }

  @Test
  func `keys and presses never go through a large source again`() {
    let paragraph = "The tide sets how high the water is, in **five** steps.\n\n"
    let source = String(repeating: paragraph, count: 1_000_000 / paragraph.utf8.count + 1)
    let comment = DocMarginComment(id: "a", quote: "tide", note: "Which?")
    let doc = doc(source, comments: [comment])
    var state = state(doc, height: 20)
    // One pass to read the source, and one to look for the quote.
    #expect(state.sourcePasses == 2)

    for move in DocMove.allCases {
      _ = state.move(move)
      _ = state.move(move, isSelecting: true)
      state.reconcile(with: doc)
    }
    _ = state.press(row: 0, column: 4)
    _ = state.enter()
    #expect(state.note?.subject == .comment(id: "a"))
    state.write("Changed")
    state.reconcile(with: doc)
    _ = state.enter()
    _ = state.drag(row: 2, column: 4)
    _ = state.wheel(by: 1)
    state.reconcile(with: doc)
    #expect(state.sourcePasses == 2)
  }
}

// MARK: - Words

@Suite
struct DocWordTests {
  private func words(_ source: String) -> [String] {
    var state = DocState()
    state.reconcile(with: doc(source))
    return state.words.map { state.text($0) }
  }

  @Test(arguments: [nil, "", "---", "![A quay](quay.png)"])
  func `a document without words has none to go to or comment on`(source: String?) {
    var state = state(doc(source))
    #expect(state.words.isEmpty)
    #expect(state.word == nil)
    for move in DocMove.allCases {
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
  func `a word may have marks inside it`() {
    #expect(words("so **un**done") == ["so", "un**done"])
  }

  @Test
  func `a selection ends after whole emoji and combining marks`() {
    let family = "👩‍👩‍👧"
    let cafe = "cafe\u{301}"
    var state = state(doc("\(family) at \(cafe) now"))
    _ = state.move(.right, isSelecting: true)
    _ = state.move(.right, isSelecting: true)
    #expect(state.selection?.range == 0..<17)
    _ = state.enter()
    #expect(state.note == DocNote(quote: "\(family) at \(cafe)", at: 0))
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
    var state = state(doc(source))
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
