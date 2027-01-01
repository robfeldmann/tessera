import Synchronization
@_spi(Kinds) import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private let report = """
  It reads the list of harbours and paints each one at night: sky, lamp, then water. My \
  program works for every harbour in the file. The tide sets how high the water is.
  """

private let shore = "The sky.\n\nMy lamp works.\n\nThe tide."

extension String {
  fileprivate func padded(to columns: Int) -> String {
    self + String(repeating: " ", count: max(columns - count, 0))
  }
}

private func at(_ row: Int, _ column: Int) -> TerminalPosition {
  TerminalPosition(column: column, row: row)
}

private func mouse(_ kind: MouseEventKind, _ place: TerminalPosition) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: place))
}

private func press(_ code: KeyCode, _ modifiers: Modifiers = []) -> InputEvent {
  .key(Key(code: code, modifiers: modifiers))
}

/// A program that has a document, and what it heard.
@MainActor
private final class Program {
  var comments: [DocumentComment] = []
  var heard: [String] = []
  var keepsComments = true
  var source: String

  init(_ source: String, comments: [DocumentComment] = []) {
    self.source = source
    self.comments = comments
  }

  func document(edit: Bool = false, comment: Bool = true) -> some View {
    DocumentView(source)
      .editable(edit)
      .commentable(comment)
      .comments(comments)
      .onChange { [self] in
        source = $0
        heard.append("change")
      }
      .onComment { [self] target, note in
        switch target {
        case .comment(let id): heard.append("\(id): \(note)")
        case .quote(let quote, let place):
          heard.append("\(quote) at \(place): \(note)")
          if keepsComments {
            comments.append(
              DocumentComment(id: "new", quote: quote, at: place, note: note))
          }
        }
      }
      .onDeleteComment { [self] id in
        heard.append("uncomment \(id)")
        comments.removeAll { $0.id == id }
      }
      .onEditingChanged { [self] in heard.append($0 ? "editing" : "edited") }
  }
}

/// What a program does with the unsaved notes a document tells it.
private enum NoteKeeping: CaseIterable {
  case constant
  case late
  case writesBack
}

/// A program that keeps the unsaved notes of a document.
@MainActor
private final class NoteKeeper {
  let keeping: NoteKeeping
  var isCommentable = true
  var notes: [DocumentCommentDraft] = []
  var told: [[DocumentCommentDraft]] = []
  var source = "A lamp on the quay."
  var comments = [comment("lamp", "Which?")]

  init(_ keeping: NoteKeeping = .writesBack) {
    self.keeping = keeping
  }

  func document() -> some View {
    DocumentView(source)
      .commentable(isCommentable)
      .comments(comments)
      .commentDrafts(
        Binding(
          get: { self.notes },
          set: { notes in
            self.told.append(notes)
            if self.keeping == .writesBack {
              self.notes = notes
            }
          }))
  }
}

/// A view in a graph, driven event by event and drawn after each.
@MainActor
private final class Session {
  let graph: ViewGraph
  private(set) var buffer: Buffer
  private(set) var cursor: TerminalPosition?
  private let size: TerminalSize

  var rows: [String] {
    var rows = (0..<size.rows).map { row in
      var text = ""
      for column in 0..<size.columns {
        if case .grapheme(let grapheme)? = buffer.cell(row: row, column: column)?.content
        {
          text += grapheme
        } else {
          text += " "
        }
      }
      while text.hasSuffix(" ") {
        text.removeLast()
      }
      return text
    }
    while rows.last?.isEmpty == true {
      rows.removeLast()
    }
    return rows
  }

  /// The labels of the keys the legend would list.
  var listed: [String] {
    graph.keyDeclarations().map(\.declaration).filter(\.isListed).map(\.label)
  }

  init(columns: Int = 80, rows: Int = 30, _ root: @escaping @MainActor () -> some View) {
    size = TerminalSize(columns: columns, rows: rows)
    buffer = Buffer(size: size)
    graph = ViewGraph(root: root, size: size)
    draw()
  }

  @discardableResult
  func send(_ events: InputEvent...) -> EventDisposition {
    var disposition = EventDisposition.ignored
    for event in events {
      // At one time, so that two presses of one cell are a double press.
      disposition = graph.dispatch(event, at: .zero)
      draw()
    }
    return disposition
  }

  @discardableResult
  func click(_ row: Int, _ column: Int) -> EventDisposition {
    let disposition = send(mouse(.press(.left), at(row, column)))
    send(mouse(.release(.left), at(row, column)))
    return disposition
  }

  func type(_ text: String) {
    for character in text {
      send(press(.character(character)))
    }
  }

  /// The column of `text` in `row`.
  func column(of text: String, in row: Int) throws -> Int {
    let range = try #require(rows[row].firstRange(of: text))
    return rows[row].distance(from: rows[row].startIndex, to: range.lowerBound)
  }

  func style(row: Int, column: Int) -> Style? {
    buffer.cell(row: row, column: column)?.style
  }

  func draw() {
    graph.update()
    graph.layoutIfNeeded()
    buffer = Buffer(size: size)
    var cursorPosition: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { bufferStorage in
      withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
        graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
      }
    }
    cursor = cursorPosition
  }
}

private func comment(_ quote: String, _ note: String, id: String = "a")
  -> DocumentComment
{
  DocumentComment(id: id, quote: quote, note: note)
}

@MainActor
@Suite
struct DocumentTests {
  /// A program with a comment on each of two paragraphs.
  private static func twoNotes() -> Program {
    Program(
      "one two three\n\nfour five six",
      comments: [
        comment("two", "Which one?", id: "a"), comment("five", "Why is it so?", id: "b"),
      ])
  }

  // MARK: - Words

  @Test
  func `a program's words name the callouts and images`() {
    var words = Wording()
    words.markdown.note = "Hinweis"
    words.markdown.image = "Bild:"
    let source = "> [!NOTE]\n> Low water.\n\n![quay](q.png)"
    for view in [
      AnyView(DocumentView(source)), AnyView(MarkdownView(source)),
    ] {
      let session = Session(columns: 40, rows: 8) { view.environment(\.wording, words) }
      #expect(session.rows.contains { $0.contains("Hinweis") })
      #expect(session.rows.contains { $0.contains("Bild: quay") })
      #expect(!session.rows.contains { $0.contains("Note") || $0.contains("[img]") })
    }
  }

  // MARK: - Handlers

  @Test
  func `a comment handler lets the reader write comments`() {
    var heard: [String] = []
    let session = Session(columns: 60, rows: 6) {
      DocumentView("low tide").onComment { _, note in heard.append(note) }
    }
    session.send(press(.enter))
    session.type("when?")
    session.send(press(.enter))
    #expect(heard == ["when?"])
  }

  @Test
  func `a comment cannot be deleted where nothing hears it`() {
    var heard: [String] = []
    let session = Session(columns: 60, rows: 8) {
      DocumentView("low tide")
        .comments([comment("tide", "Which?")])
        .onComment { _, note in heard.append(note) }
    }
    session.click(0, 40)
    #expect(!session.rows.contains { $0.contains("Delete") })
    #expect(!session.listed.contains("Delete"))
    #expect(session.send(press(.character("d"), .control)) == .ignored)
    for _ in "Which?" {
      session.send(press(.backspace))
    }
    #expect(!session.rows.contains { $0.contains("Delete") })
    session.send(press(.enter))
    #expect(heard.isEmpty)
    #expect(session.rows.contains { $0.contains("Which?") })
  }

  // MARK: - The binding

  @Test
  func `a refused edit leaves the program's text on screen`() {
    let session = Session(columns: 40, rows: 5) {
      DocumentView(text: Binding(get: { "tide" }, set: { _ in }), format: .plainText)
    }
    session.send(press(.enter))
    session.type("X")
    session.send(press(.escape))
    #expect(session.rows == ["tide"])
  }

  @Test
  func `a rewritten edit shows what the program kept`() {
    var text = "tide"
    let session = Session(columns: 40, rows: 5) {
      DocumentView(
        text: Binding(get: { text }, set: { text = $0.uppercased() }), format: .plainText)
    }
    session.send(press(.enter))
    session.type("x")
    #expect(text.contains("X"))
    #expect(session.rows == [text])
    session.send(press(.escape))
    #expect(session.rows == [text])
  }

  // MARK: - Margin

  @Test
  func `the margin is kept free while comment is on and not there without it`()
    async throws
  {
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/doc.md", "question-margin-kept-80"),
      DocumentView(report).commentable())
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/doc.md", "question-margin-later-80"),
      DocumentView(report))
  }

  @Test
  func `the margin starts after a table that is wider than the prose`() throws {
    let wide = String(repeating: "x", count: 18)
    let row = "| \(wide) | \(wide) | \(wide) | \(wide) |"
    let session = Session(columns: 130) {
      DocumentView("One lamp.\n\n\(row)\n| --- | --- | --- | --- |\n\(row)")
        .comments([comment("lamp", "Which?")])
    }
    let table = try #require(session.rows.first { $0.contains(wide) })
    #expect(table.count > 72)
    #expect(try session.column(of: "│ ① Which?", in: 0) == table.count + 2)
  }

  @Test
  func `a comment whose row is taken starts one blank row under the one before it`() {
    let session = Session {
      DocumentView("A lamp on the quay.")
        .comments([
          comment("lamp", "Is it green or is it the red one", id: "a"),
          comment("quay", "Which?", id: "b"),
        ])
    }
    let margin = session.rows.map { String($0.dropFirst(54)) }
    #expect(
      margin == ["│ ① Is it green or is it", "│   the red one", "", "│ ② Which?"])
  }

  // MARK: - Numbers

  @Test
  func `numbers are circled to 20, then in brackets`() {
    let words = (1...21).map { "w\($0)x" }
    let session = Session(columns: 60, rows: 40) {
      DocumentView(words.joined(separator: " "))
        .comments(words.map { comment($0, "n", id: $0) })
    }
    let text = session.rows.joined(separator: "\n")
    #expect(text.contains("w1x①"))
    #expect(text.contains("w20x⑳\nw21x[21]"))
    #expect(text.contains("│ [21] n"))
  }

  @Test
  func `comments that end together have their numbers side by side`() {
    let session = Session {
      DocumentView("The green lamp fades.")
        .comments([comment("green lamp", "x", id: "a"), comment("lamp", "y", id: "b")])
    }
    #expect(session.rows[0].hasPrefix("The green lamp①② fades."))
  }

  @Test
  func `in code and in a table the number stands after the row and moves no column`()
    throws
  {
    let source = """
      ```
      let lamp = 1
      ```

      | Quay | Lamp |
      | ---- | ---- |
      | Gull | red |
      """
    let plain = Session { DocumentView(source).commentable() }
    let session = Session {
      DocumentView(source).comments([
        comment("lamp", "x", id: "a"), comment("Gull", "y", id: "b"),
      ])
    }
    for (text, number) in [("let lamp = 1", "①"), ("Gull", "②")] {
      let row = try #require(plain.rows.firstIndex { $0.contains(text) })
      let body = session.rows[row].prefix(54)
      #expect(body.hasPrefix(plain.rows[row]), "\(body)")
      #expect(body.dropFirst(plain.rows[row].count).contains(number))
    }
  }

  @Test
  func `a block keeps room for the numbers of one row, however many it has`() throws {
    let lines = (1...20).map { "let harbour\($0) = \"a lamp on the quay\"" }
    let code = Session(rows: 40) {
      DocumentView("```\n" + lines.joined(separator: "\n") + "\n```").comments(
        (1...20).map { comment("harbour\($0) ", "Why?", id: "\($0)") })
    }
    for (row, line) in lines.enumerated() {
      let number = DocumentNumber.label(row + 1, in: .unicode)
      #expect(code.rows[row + 1].hasPrefix("  " + line + number), "\(code.rows[row + 1])")
    }

    let source =
      "| Quay | Lamp |\n| --- | --- |\n"
      + (1...20).map { "| Gull\($0)x | red lamp out here |" }.joined(separator: "\n")
    let table = Session(columns: 40) {
      DocumentView(source).comments(
        (1...20).map { comment("Gull\($0)x", "Why?", id: "\($0)") })
    }
    #expect(table.rows.contains { $0.contains("red lamp out here │⑩") })
  }

  @Test
  func `a table wrapped again for the numbers of one row shows them all`() {
    let source = """
      | Quay | Lamp |
      | ---- | ---- |
      | Gull | red green white amber blue |
      """
    let words = ["red", "green", "white", "amber", "blue", "Gull"]
    for columns in 20...44 {
      let session = Session(columns: columns, rows: 60) {
        DocumentView(source).comments(words.map { comment($0, "x", id: $0) })
      }
      for number in 1...words.count {
        let label = DocumentNumber.label(number, in: .unicode)
        let count = session.rows.filter { $0.contains(label) }.count
        #expect(count == 2, "\(label) in the body and at its note, \(columns) columns")
      }
      // Its columns still go shorter, so it does not scroll sideways instead.
      if columns >= 32 {
        #expect(session.graph.focusOrder.isEmpty, "\(columns) columns")
      }
    }
  }

  @Test
  func `the number of a line of code as wide as the body stays in sight`() {
    let line = "lamp" + String(repeating: ".", count: 60)
    let session = Session {
      DocumentView("```\n\(line)\n```").comments([comment("lamp", "x")])
    }
    #expect(session.rows.contains { $0.prefix(52).contains("①") })
  }

  // MARK: - Notes

  @Test
  func `keys a reading document has no use for go past it`() {
    let program = Program("A lamp on the quay.")
    let session = Session { program.document(edit: true) }
    #expect(session.send(press(.up)) == .ignored)
    #expect(session.send(press(.escape)) == .ignored)
    #expect(program.heard.isEmpty)
  }

  @Test
  func `a saved note shows once the program sends it back`() {
    for keeps in [true, false] {
      let program = Program("A lamp on the quay.")
      program.keepsComments = keeps
      let session = Session { program.document() }
      session.send(press(.right), press(.enter))
      session.type("Which?")
      #expect(session.rows.contains { $0.contains("Which?") })
      session.send(press(.enter))
      #expect(program.heard == ["lamp at 2: Which?"])
      #expect(session.rows.contains { $0.contains("① Which?") } == keeps)
      #expect(session.rows.contains { $0.contains("Save") } == false)
    }
  }

  @Test
  func `a click on Delete sends the comment's id, and one that slides off sends nothing`()
    throws
  {
    let program = Program(
      "A lamp on the quay.", comments: [comment("lamp", "Which?", id: "a")])
    let session = Session { program.document() }
    session.click(0, 60)
    let row = try #require(session.rows.firstIndex { $0.contains("Delete") })
    let column = try session.column(of: "Delete", in: row)
    session.send(
      mouse(.press(.left), at(row, column)), mouse(.release(.left), at(row, 5)))
    #expect(program.heard.isEmpty)
    session.click(row, column)
    #expect(program.heard == ["uncomment a"])
    #expect(session.rows == ["A lamp on the quay."])
  }

  @Test(arguments: [false, true])
  func `emptying a saved note turns Save into the one Delete, for Enter and a click`(
    clicks: Bool
  ) throws {
    let program = Program(
      "A lamp on the quay.", comments: [comment("lamp", "Which?", id: "a")])
    let session = Session { program.document() }
    session.click(0, 60)
    for _ in "Which?" {
      session.send(press(.backspace))
    }
    let row = try #require(session.rows.firstIndex { $0.contains("Delete  ⏎") })
    #expect(session.rows.joined().split(separator: "Delete").count == 2)
    #expect(!session.rows.contains { $0.contains("Save") })
    #expect(session.listed.contains("delete") && !session.listed.contains("save"))

    // Something written again brings Save back.
    session.type("x")
    #expect(session.rows[row].contains("Save  ⏎") && session.rows[row].contains("Delete"))
    #expect(session.listed.contains("save"))
    session.send(press(.backspace))

    if clicks {
      session.click(row, try session.column(of: "Delete", in: row))
    } else {
      session.send(press(.enter))
    }
    #expect(program.heard == ["uncomment a"])
    #expect(session.rows == ["A lamp on the quay."])
  }

  @Test(arguments: [false, true])
  func `Ctrl-D presses Delete while a saved comment's note is open`(empties: Bool) {
    let program = Program(
      "A lamp on the quay.", comments: [comment("lamp", "Which?", id: "a")])
    let session = Session { program.document() }
    session.click(0, 60)
    #expect(session.rows.contains { $0.contains("Delete  ⌃ d") })
    // The letter alone is typed into the note.
    session.type("d")
    #expect(session.rows.contains { $0.contains("Which?d") })
    #expect(program.heard.isEmpty)
    if empties {
      for _ in "Which?d" {
        session.send(press(.backspace))
      }
    }
    #expect(session.listed.filter { $0 == "delete" }.count == 1)

    session.send(press(.character("d"), .control))
    #expect(program.heard == ["uncomment a"])
    #expect(session.rows == ["A lamp on the quay."])
    #expect(session.send(press(.character("d"), .control)) == .ignored)
  }

  @Test
  func `Ctrl-D passes on in the note of a new comment`() {
    let program = Program("A lamp on the quay.")
    let session = Session { program.document() }
    session.send(press(.right), press(.enter))
    session.type("Which?")
    #expect(!session.listed.contains("delete"))
    #expect(session.send(press(.character("d"), .control)) == .ignored)
    #expect(session.rows.contains { $0.contains("Which?") })
    #expect(program.heard.isEmpty)
  }

  @Test(arguments: [false, true])
  func `a new comment has no save until something is written in it`(writes: Bool) throws {
    let program = Program("A lamp on the quay.")
    let session = Session { program.document() }
    session.send(press(.right), press(.enter))
    #expect(!session.listed.contains("save"))
    let row = try #require(session.rows.firstIndex { $0.contains("Save") })
    let column = try session.column(of: "Save", in: row)
    // The dimmed button takes a click and does nothing with it.
    session.click(row, column)
    #expect(session.rows[row].contains("Save"))

    if writes {
      session.type("Which?")
      #expect(session.listed.contains("save"))
      session.send(press(.enter))
      #expect(program.heard == ["lamp at 2: Which?"])
    } else {
      session.send(press(.enter))
      #expect(program.heard.isEmpty)
      #expect(session.rows == ["A lamp on the quay."])
    }
  }

  @Test
  func `Enter says comment on the words of a half written one, where they can be edited`()
  {
    let program = Program("A lamp on the quay.")
    let session = Session { program.document(edit: true) }
    session.send(press(.right))
    #expect(session.listed.contains("edit") && !session.listed.contains("comment"))
    session.send(press(.right, .shift), press(.enter))
    session.type("Which?")
    session.send(press(.escape), press(.escape))
    #expect(session.listed.contains("comment") && !session.listed.contains("edit"))
    session.send(press(.enter))
    #expect(session.rows.contains { $0.contains("Which?") })
    session.send(press(.escape), press(.left), press(.left))
    #expect(session.listed.contains("edit"))
  }

  @Test
  func `a press outside closes an unchanged note and reaches what was pressed`() {
    var presses = 0
    let program = Program(
      "A lamp on the quay.", comments: [comment("lamp", "Which?", id: "a")])
    let session = Session {
      VStack(alignment: .leading, spacing: 0) {
        Button("Next") { presses += 1 }
        program.document()
      }
    }
    session.click(1, 60)
    #expect(session.rows.contains { $0.contains("Save") })
    session.click(0, 2)
    #expect(session.rows.contains { $0.contains("Save") } == false)
    #expect(presses == 1)
  }

  @Test
  func `a press on the text leaves a changed note and its caret as they are`() {
    let program = Program("A lamp on the quay.")
    let session = Session { program.document() }
    session.send(press(.right), press(.enter))
    session.type("Tde")
    session.send(press(.left), press(.left))
    #expect(session.click(0, 1) == .handled)
    session.type("i")
    session.send(press(.enter))
    #expect(program.heard == ["lamp at 2: Tide"])
  }

  @Test
  func `the button for dragged words waits until the pointer is let go`() {
    let program = Program("A lamp on the quay.")
    let session = Session { program.document() }
    session.send(mouse(.press(.left), at(0, 3)), mouse(.drag(.left), at(0, 8)))
    #expect(session.rows == ["A lamp on the quay."])
    session.send(mouse(.release(.left), at(0, 8)))
    #expect(session.rows[0].contains("Comment"))
  }

  // MARK: - Editing

  @Test
  func `a double click starts to edit at the pressed letter`() throws {
    let program = Program("A **lamp** on the quay.")
    let session = Session { program.document(edit: true) }
    session.click(0, 4)
    session.click(0, 4)
    #expect(session.rows == ["A **lamp** on the quay."])
    #expect(session.cursor == at(0, 6))
    session.type("x")
    #expect(program.source == "A **laxmp** on the quay.")
    #expect(program.heard == ["editing", "change"])
  }

  @Test
  func `a double click that closes a note above edits at the pressed word`() throws {
    let program = Program(
      "one two three\n\nfour five six\nseven eight nine\nten eleven twelve",
      comments: [comment("two", "Which?")])
    let session = Session(columns: 40, rows: 12) { program.document(edit: true) }
    session.click(1, 5)
    let row = try #require(session.rows.firstIndex { $0.hasPrefix("seven") })
    session.click(row, 1)
    session.click(row, 1)
    #expect(program.heard == ["editing"])
    session.type("X")
    #expect(program.source.contains("sXeven"))
  }

  @Test
  func `a double click that closes a note reaches nothing that came up under it`() throws
  {
    var presses = 0
    let program = Program(
      "one two three\n\nfour five six", comments: [comment("two", "Which?")])
    let session = Session(columns: 40, rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        program.document()
        Button("Next") { presses += 1 }
      }
    }
    session.click(1, 5)
    let row = try #require(session.rows.firstIndex { $0.contains("four") })
    session.click(row, 1)
    #expect(session.rows.firstIndex { $0.contains("Next") }.map { $0 <= row } == true)
    session.click(row, 1)
    #expect(presses == 0)
  }

  @Test(arguments: ["Save", "Delete"], [40, 80])
  func `a double click on a button of a note does not start to edit`(
    name: String, columns: Int
  ) throws {
    let program = Program(
      "one two three\n\nfour five six\n\nseven", comments: [comment("two", "Which?")])
    let session = Session(columns: columns, rows: 12) { program.document(edit: true) }
    // On the body first, so that a place to edit at is known.
    session.click(0, 1)
    session.click(columns == 40 ? 1 : 0, columns == 40 ? 5 : 60)
    session.type("X")
    let row = try #require(session.rows.firstIndex { $0.contains(name) })
    let column = try session.column(of: name, in: row)
    session.click(row, column)
    session.click(row, column)
    #expect(program.heard == [name == "Save" ? "a: Which?X" : "uncomment a"])
  }

  @Test(arguments: [2, 3], [40, 80])
  func `clicks on a comment that moves up under a closed note press no button`(
    clicks: Int, columns: Int
  ) throws {
    let probe = Session(columns: columns, rows: 20) { Self.twoNotes().document() }
    let first = try #require(probe.rows.firstIndex { $0.contains("Which") })
    let start = try probe.column(of: "Which", in: first)
    probe.click(first, start)
    let second = try #require(probe.rows.firstIndex { $0.contains("Why") })

    // Over all of the note, so over Save, Delete and the field.
    for column in start..<start + 16 {
      let program = Self.twoNotes()
      let session = Session(columns: columns, rows: 20) { program.document() }
      session.click(first, start)
      for _ in 0..<clicks {
        session.click(second, column)
      }
      #expect(program.heard.isEmpty, "column \(column)")
      #expect(session.rows.contains { $0.contains("Why") && $0.contains("②") })
      #expect(session.rows.contains { $0.contains("Save") })
    }
  }

  @Test(arguments: [2, 3])
  func `clicks on a comment that moves up under a Comment button press no button`(
    clicks: Int
  ) throws {
    for column in 2..<18 {
      let program = Program(
        "one two three\n\nfour five six", comments: [comment("five", "Why?", id: "b")])
      let session = Session(columns: 40, rows: 20) { program.document() }
      session.send(
        mouse(.press(.left), at(0, 0)), mouse(.drag(.left), at(0, 1)),
        mouse(.release(.left), at(0, 1)))
      #expect(session.rows.contains { $0.contains("Comment") })
      let row = try #require(session.rows.firstIndex { $0.contains("Why") })
      for _ in 0..<clicks {
        session.click(row, column)
      }
      #expect(program.heard.isEmpty, "column \(column)")
      #expect(session.rows.contains { $0.contains("Save") })
    }
  }

  @Test
  func `a double click edits when the program's text changed between its presses`() {
    let program = Program("one two three")
    let session = Session(rows: 12) { program.document(edit: true) }
    session.click(0, 5)
    program.source += "\n\nfour five six"
    session.draw()
    session.click(0, 5)
    #expect(program.heard == ["editing"])
    session.type("X")
    #expect(program.source == "one tXwo three\n\nfour five six")
  }

  @Test
  func `a press on Save, Comment or the note without the focus moves no row`() throws {
    let program = Program(
      (1...30).map { "Row\($0)" }.joined(separator: "\n\n"),
      comments: [comment("Row10", "Which?")])
    let session = Session(rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        program.document().frame(height: 8)
        Button("Next") {}
      }
    }
    // The position is on the first row, out of sight.
    session.send(press(.tab), press(.home))
    for _ in 0..<16 {
      session.send(mouse(.scroll(.down), at(1, 1)))
    }
    let note = try #require(session.rows.firstIndex { $0.contains("Which") })
    session.click(note, 60)
    session.type("X")
    session.send(press(.tab))
    for text in ["Which", "Save"] {
      // The caret is in sight and the buttons are not: showing them would move the caret.
      for _ in 0..<8
      where text == "Which" && session.rows.contains(where: { $0.contains("Save") }) {
        session.send(mouse(.scroll(.up), at(1, 1)))
      }
      let rows = session.rows
      let row = try #require(rows.firstIndex { $0.contains(text) })
      let column = try session.column(of: text, in: row)
      session.send(mouse(.press(.left), at(row, column)))
      #expect(session.rows == rows)
      session.send(mouse(.release(.left), at(row, column)))
      if text == "Which" {
        session.send(press(.tab))
        for _ in 0..<8 where !session.rows.contains(where: { $0.contains("Save") }) {
          session.send(mouse(.scroll(.down), at(1, 1)))
        }
      }
    }
    #expect(program.heard == ["a: Which?X"])

    let word = try #require(session.rows.lastIndex { $0.contains("Row") })
    session.send(mouse(.press(.left), at(word, 1)), mouse(.drag(.left), at(word, 3)))
    session.send(mouse(.release(.left), at(word, 3)), press(.tab))
    session.send(mouse(.scroll(.down), at(1, 1)), mouse(.scroll(.down), at(1, 1)))
    let button = try #require(session.rows.firstIndex { $0.contains("Comment") })
    session.click(button, try session.column(of: "Comment", in: button))
    #expect(session.rows.contains { $0.contains("Save") })
  }

  @Test
  func `a drag below the last row scrolls on over blank rows`() {
    let program = Program((1...30).map { "Row\($0)" }.joined(separator: "\n\n"))
    let session = Session(rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        program.document().frame(height: 8)
        Button("Next") {}
      }
    }
    session.send(mouse(.press(.left), at(4, 1)))
    for step in 0..<60 {
      session.send(mouse(.drag(.left), at(8, 1 + step % 3)))
    }
    #expect(session.rows.contains { $0.contains("Row30") })
  }

  @Test
  func `the button comes for words selected with the keys after a lost release`() {
    let program = Program("one two three four")
    let session = Session(rows: 6) { program.document() }
    session.send(mouse(.press(.left), at(0, 0)), mouse(.drag(.left), at(0, 5)))
    session.send(press(.right, .shift))
    _ = session.graph.advance(to: .seconds(5))
    session.draw()
    #expect(session.rows[0].contains("Comment"))
  }

  @Test
  func `the program hears that the editing ended when the focus goes`() {
    let program = Program("A lamp.")
    let session = Session {
      VStack(alignment: .leading, spacing: 0) {
        program.document(edit: true)
        Input()
      }
    }
    session.send(press(.enter), press(.tab))
    #expect(program.heard == ["editing", "edited"])
    session.draw()
    #expect(program.heard == ["editing", "edited"])
  }

  @Test
  func `a document without a source has a row to write in only where it can be edited`() {
    let program = Program("")
    let session = Session {
      VStack(alignment: .leading, spacing: 0) {
        DocumentView("")
        TextRows("above")
        program.document(edit: true)
        TextRows("below")
      }
    }
    #expect(session.rows == ["above", "", "below"])
    session.send(press(.enter))
    session.type("A")
    #expect(session.rows == ["above", "A", "below"])
    #expect(program.source == "A")
  }

  // MARK: - Focus and scrolling

  @Test
  func `a document only to be read that shows every row takes no focus and no press`() {
    let session = Session {
      DocumentView("A lamp.").comments([comment("lamp", "Which?")])
    }
    #expect(session.graph.focusOrder.isEmpty)
    #expect(session.click(0, 3) == .ignored)
    #expect(session.click(0, 60) == .ignored)
  }

  @Test
  func `the keys reach every block that is too wide in a document only to be read`() {
    let line = "let harbour = " + String(repeating: "lamp ", count: 12) + "END"
    let source = "One.\n\n```\n\(line)\n```\n\nTwo.\n\n```\n\(line)\n```"
    let tall = Session(columns: 40, rows: 20) { DocumentView(source) }
    #expect(tall.graph.focusOrder.count == 2)
    for _ in 0..<2 {
      for _ in 0..<60 {
        tall.send(press(.right))
      }
      tall.send(press(.tab))
    }
    #expect(tall.rows.filter { $0.hasSuffix("END") }.count == 2)

    // In a height the second block is out of sight until the keys scroll there.
    let short = Session(columns: 40, rows: 6) { DocumentView(source).frame(height: 6) }
    short.send(press(.tab))
    for _ in 0..<60 {
      short.send(press(.right))
    }
    #expect(short.rows.contains { $0.contains("END") })
    for _ in 0..<20 {
      short.send(press(.down))
    }
    #expect(!short.rows.contains { $0.contains("END") })
    short.send(press(.tab))
    for _ in 0..<60 {
      short.send(press(.right))
    }
    #expect(short.rows.contains { $0.contains("END") })
  }

  @Test
  func `a press on a block that is too wide gives it the focus and scrolls no other`() {
    let line = String(repeating: "lamp ", count: 12) + "END"
    let source = "```\n\(line)\n```\n\nTwo.\n\n```\n\(line)\n```"
    for height in [9, 20] {
      let session = Session(columns: 40, rows: 20) {
        DocumentView(source).frame(height: height)
      }
      session.click(8, 5)
      for _ in 0..<60 {
        session.send(press(.right))
      }
      #expect(session.rows.filter { $0.contains("END") }.count == 1, "\(height) rows")
      #expect(!session.rows[1].contains("END"))
    }
  }

  @Test
  func `the wheel scrolls a document in a height and passes at its end`() {
    let session = Session(columns: 20) {
      DocumentView("one\n\ntwo\n\nthree").frame(height: 3)
    }
    let wheel = mouse(.scroll(.down), at(1, 1))
    #expect(session.rows[0].hasPrefix("one"))
    session.send(wheel)
    #expect(session.rows[1].hasPrefix("two"))
    #expect(session.send(wheel) == .handled)
    #expect(session.rows[0].hasPrefix("two"))
    #expect(session.send(wheel) == .ignored)
  }

  @Test
  func `the scroll view around a document at full height follows the position`() {
    let program = Program((1...20).map { "Row\($0)" }.joined(separator: "\n\n"))
    let session = Session(rows: 6) { ScrollView { program.document() } }
    session.send(press(.end))
    #expect(session.rows.contains { $0.contains("Row20") })
    session.send(press(.home))
    #expect(session.rows[0].contains("Row1"))
  }

  @Test
  func `a jump scrolls to its heading`() {
    let source = "# One\n\na\n\nb\n\n# Two\n\nc\n\nd\n\ne\n\nf"
    let session = Session {
      DocumentView(source).jump(DocumentHeadingJump(heading: 1, n: 1)).frame(height: 4)
    }
    #expect(session.rows[0].hasPrefix("# Two"))
  }

  // MARK: - Cost

  @Test
  func `moving, selecting and scrolling lay no text out again`() {
    let count = Mutex(0)
    DocumentView.$onLayout.withValue(
      { count.withLock { $0 += 1 } },
      operation: {
        let program = Program(report + "\n\n" + report)
        let session = Session { program.document().frame(height: 4) }
        let first = count.withLock { $0 }
        #expect(first > 0)
        session.send(press(.right), press(.down), press(.right, .shift))
        session.send(mouse(.scroll(.down), at(1, 1)))
        #expect(count.withLock { $0 } == first)
      })
  }

  @Test(arguments: [false, true])
  func `a key lays no text out again, whatever widths a frame asks for`(
    _ isBesideText: Bool
  ) {
    let count = Mutex(0)
    DocumentView.$onLayout.withValue(
      { count.withLock { $0 += 1 } },
      operation: {
        // Too long for the screen, so each width is asked for with a scroll mark too.
        let source = Array(repeating: report, count: 12).joined(separator: "\n\n")
        let program = Program(source)
        let session = Session(columns: 120, rows: 12) {
          HStack {
            if isBesideText {
              Text(String(repeating: "word ", count: 40))
            }
            program.document()
          }
        }
        let first = count.withLock { $0 }
        #expect(first > 0)
        session.send(press(.down), press(.down), press(.pageDown))
        #expect(count.withLock { $0 } == first)
      })
  }

  @Test func `a document measured and never drawn keeps only its newest layouts`() {
    let count = Mutex(0)
    DocumentView.$onLayout.withValue(
      { count.withLock { $0 += 1 } },
      operation: {
        var state = DocumentState()
        _ = state.reconcile(with: DocumentView(report))
        let cache = DocumentCache()
        func measure(_ width: Int) {
          _ = cache.body(
            of: state, numbers: [], room: DocumentBodyRoom(prose: width, blocks: width),
            in: EnvironmentValues())
        }
        for width in 20..<120 {
          measure(width)
        }
        measure(119)
        #expect(count.withLock { $0 } == 100)
        measure(20)
        #expect(count.withLock { $0 } == 101)
      })
  }

  // MARK: - Unsaved notes

  @Test(arguments: NoteKeeping.allCases)
  private func
    `a note is written the same whatever its program does with what it is told`(
      _ keeping: NoteKeeping
    ) throws
  {
    let program = NoteKeeper(keeping)
    let session = Session { program.document() }
    session.click(0, 60)
    session.send(press(.home))
    for (index, character) in "On it".enumerated() {
      session.send(press(.character(character)))
      if keeping == .late, index >= 2 {
        program.notes = program.told[index - 2]
        session.draw()
      }
    }

    #expect(
      program.told.map { $0.map(\.text) } == [
        ["OWhich?"], ["OnWhich?"], ["On Which?"], ["On iWhich?"], ["On itWhich?"],
      ])
    #expect(session.rows.contains { $0.contains("On itWhich?") })
    let row = try #require(session.rows.firstIndex { $0.contains("On itWhich?") })
    let line = session.rows[row]
    let start = try #require(line.range(of: "On it"))
    #expect(
      session.cursor
        == at(row, line.distance(from: line.startIndex, to: start.upperBound)))
  }

  @Test
  func `a program opens a note that was closed, with its text and the caret at its end`()
    throws
  {
    let program = NoteKeeper()
    let session = Session { program.document() }
    session.click(0, 60)
    session.type("!")
    session.send(press(.escape))
    #expect(program.notes.map(\.isOpen) == [false])
    #expect(!session.rows.contains { $0.contains("Which?!") })

    program.notes[0].isOpen = true
    session.draw()
    session.type("?")
    #expect(session.rows.contains { $0.contains("Which?!?") })
    #expect(program.notes.map(\.text) == ["Which?!?"])
  }

  @Test
  func `a document that comes back has the note its program kept`() {
    let program = NoteKeeper()
    let first = Session { program.document() }
    first.click(0, 60)
    first.type("!")

    let second = Session { program.document() }
    #expect(second.rows.contains { $0.contains("Which?!") })
    #expect(program.told.count == 1)
  }

  @Test
  func `a document without comments leaves its program the notes for later`() {
    let program = NoteKeeper()
    let session = Session { program.document() }
    session.click(0, 60)
    session.type("!")
    program.isCommentable = false
    session.draw()
    #expect(program.notes.map(\.text) == ["Which?!"])

    program.isCommentable = true
    session.draw()
    #expect(session.rows.contains { $0.contains("Which?!") })
  }

  @Test
  func `a program that drops a note closes it, and keeps one whose comment is not there`()
  {
    let program = NoteKeeper()
    let session = Session { program.document() }
    session.click(0, 60)
    session.type("!")
    program.notes = []
    session.draw()
    #expect(!session.rows.contains { $0.contains("Which?!") })

    let lost = [DocumentCommentDraft(.comment("gone"), text: "Lost")]
    program.notes = lost
    session.draw()
    #expect(program.notes == lost)
  }

  @Test
  func `drafts given before their text wait for it`() {
    let program = NoteKeeper()
    let drafts = [
      DocumentCommentDraft(.comment("a"), text: "Whose?"),
      DocumentCommentDraft(.quote("quay", at: 14), text: "Where?", isOpen: false),
    ]
    program.notes = drafts
    program.source = ""
    program.comments = []
    let session = Session { program.document() }
    #expect(program.notes == drafts)

    program.source = "A lamp on the quay."
    program.comments = [comment("lamp", "Which?")]
    session.draw()
    #expect(Set(program.notes) == Set(drafts))
    #expect(session.rows.contains { $0.contains("Whose?") })
  }

  @Test
  func `a draft given before its comment opens once the comment is there`() {
    let program = NoteKeeper()
    program.notes = [DocumentCommentDraft(.comment("a"), text: "Whose?")]
    program.comments = []
    let session = Session { program.document() }
    #expect(program.notes.map(\.text) == ["Whose?"])

    program.comments = [comment("lamp", "Which?")]
    session.draw()
    #expect(session.rows.contains { $0.contains("Whose?") })
  }

  @Test
  func `a note keeps its text while its words are not in the document`() {
    let program = NoteKeeper()
    let drafts = [
      DocumentCommentDraft(.quote("quay", at: 14), text: "Where?"),
      DocumentCommentDraft(.quote("lamp", at: 2), text: "Whose?", isOpen: false),
    ]
    program.notes = drafts
    let session = Session { program.document() }
    session.type("!")
    program.source = "Nothing."
    session.draw()
    #expect(Set(program.notes.map(\.text)) == ["Where?!", "Whose?"])

    program.source = "A lamp on the quay."
    session.draw()
    #expect(Set(program.notes.map(\.text)) == ["Where?!", "Whose?"])
  }

  @Test
  func `a reply keeps its text when its comment is deleted`() {
    let program = NoteKeeper()
    let session = Session { program.document() }
    session.click(0, 60)
    session.type("!")
    program.comments = []
    session.draw()
    #expect(program.notes.map(\.text) == ["Which?!"])
  }

  @Test
  func `a document as wide as it may be is read and written in`() {
    let program = Program("A lamp on the quay.")
    let session = Session { program.document(edit: true).readableWidth(.max) }
    session.send(press(.enter))
    session.type("!")
    #expect(program.source.contains("!"))
  }

  @Test
  func `a document without words offers no key for one`() {
    let session = Session { DocumentView("---").onComment { _, _ in } }
    session.send(press(.tab))
    #expect(session.listed.isEmpty)
    #expect(session.send(press(.enter)) == .ignored)
  }

  @Test
  func `a comment that can only be deleted opens to be, and takes no text`() {
    var deleted: [String] = []
    let session = Session {
      DocumentView("A lamp on the quay.")
        .comments([comment("lamp", "Which?")])
        .onDeleteComment { deleted.append($0) }
    }
    session.click(0, 60)
    #expect(session.rows.contains { $0.contains("Delete") })
    #expect(session.cursor == nil)
    session.type("x")
    #expect(session.rows.contains { $0.contains("Which?") })
    #expect(!session.rows.contains { $0.contains("x") })
    session.send(press(.character("d"), .control))
    #expect(deleted == ["a"])
  }

  @Test(arguments: 1...3)
  func `an open note takes text where its button has no room`(columns: Int) {
    let program = NoteKeeper()
    program.notes = [DocumentCommentDraft(.comment("a"), text: "Which?", isOpen: true)]
    let session = Session(columns: columns, rows: 40) { program.document() }
    session.send(press(.tab))
    session.type("!")
    #expect(program.notes.map(\.text) == ["Which?!"])
  }

  @Test(arguments: [["L", "Q"], []])
  func `a list of drafts the program sets during editing is kept`(set: [String]) {
    let lamp = DocumentCommentDraft(.quote("lamp", at: 2), text: "L", isOpen: false)
    let quay = DocumentCommentDraft(.quote("quay", at: 14), text: "Q", isOpen: false)
    var source = "A lamp on the quay."
    var notes = [lamp]
    let session = Session {
      DocumentView(text: Binding(get: { source }, set: { source = $0 }))
        .onComment { _, _ in }
        .commentDrafts(Binding(get: { notes }, set: { notes = $0 }))
    }
    session.send(press(.enter))
    notes = [lamp, quay].filter { set.contains($0.text) }
    session.draw()
    session.type("n")
    #expect(source == "nA lamp on the quay.")
    #expect(notes.map(\.text).sorted() == set)
    session.send(press(.escape))
    #expect(notes.map(\.text).sorted() == set)
  }

  @Test
  func `a long note that takes no text is scrolled by the keys`() {
    let note = (1...20).map { "line \($0)." }.joined(separator: "\n")
    let session = Session(rows: 8) {
      DocumentView("A lamp on the quay.")
        .comments([comment("lamp", note)])
        .onDeleteComment { _ in }
    }
    func shows(_ line: Int) -> Bool {
      session.rows.contains { $0.contains("line \(line).") }
    }

    session.click(0, 60)
    #expect(shows(1) && !shows(20))
    #expect(session.listed.contains(Wording().legend.scroll))
    session.send(press(.end))
    #expect(shows(20) && !shows(1))
    session.send(press(.pageUp))
    #expect(!shows(20))
    session.send(press(.home))
    #expect(shows(1))
  }

  // MARK: - Words that are gone

  /// Writes `text` over the `count` characters of the source at a cell, where a double
  /// click puts the caret.
  private func write(
    _ text: String, over count: Int, _ row: Int, _ column: Int, in session: Session
  ) {
    // All at one time, so a press elsewhere keeps an earlier double click out of this one.
    session.click(row, column + 1)
    session.click(row, column)
    session.click(row, column)
    for _ in 0..<count {
      session.send(press(.delete))
    }
    session.type(text)
  }

  /// The columns of the row that are underlined, as commented words are.
  private func underlined(_ row: Int, in session: Session) -> [Int] {
    (0..<54).filter {
      session.style(row: row, column: $0).map { $0.underlineStyle != .none } == true
    }
  }

  @Test
  func `a comment whose words are edited away stays beside its paragraph`() {
    let program = Program(shore, comments: [comment("lamp", "Which?")])
    let session = Session { program.document(edit: true) }
    #expect(session.rows[2] == "My lamp① works.".padded(to: 54) + "│ ① Which?")
    #expect(!underlined(2, in: session).isEmpty)

    write("boat", over: 4, 2, 3, in: session)
    session.send(press(.escape))
    #expect(session.rows[2] == "My boat works.".padded(to: 54) + "│ ① Words gone")
    #expect(session.rows[3] == String(repeating: " ", count: 54) + "│   Which?")
    #expect(underlined(2, in: session).isEmpty)
    #expect(program.comments.count == 1)

    // Lines written above take the comment along.
    write("A buoy.\n\n", over: 0, 0, 0, in: session)
    session.send(press(.escape))
    #expect(session.rows[4] == "My boat works.".padded(to: 54) + "│ ① Words gone")
  }

  @Test
  func `a comment is an ordinary one again once its words are back`() {
    let program = Program(shore, comments: [comment("lamp", "Which?")])
    let session = Session { program.document(edit: true) }
    let before = session.rows
    write("boat", over: 4, 2, 3, in: session)
    session.send(press(.escape))
    let lost = session.rows
    #expect(lost[2].hasSuffix("│ ① Words gone"))

    // Undo brings back a text that was without them.
    write("", over: 4, 2, 3, in: session)
    session.send(press(.character("z"), [.control, .shift]))
    session.send(press(.escape))
    #expect(session.rows == lost)

    write("lamp", over: 4, 2, 3, in: session)
    session.send(press(.escape))
    #expect(session.rows == before)

    // Undone, they were never away.
    write("", over: 4, 2, 3, in: session)
    session.send(press(.character("z"), [.control, .shift]))
    session.send(press(.escape))
    #expect(program.source == shore)
    #expect(session.rows == before)
  }

  @Test
  func `a comment whose words were never there stands at its place`() {
    let program = Program(
      shore,
      comments: [DocumentComment(id: "a", quote: "buoy", at: 13, note: "Which?")])
    let session = Session { program.document(comment: false) }
    #expect(session.rows[2] == "My lamp works.".padded(to: 54) + "│ ① Words gone")
  }

  @Test
  func `a comment whose paragraph is deleted stands at the nearest`() {
    let program = Program(shore, comments: [comment("lamp", "Which?")])
    let session = Session { program.document(edit: true) }
    write("", over: "My lamp works.\n\n".count, 2, 0, in: session)
    session.send(press(.escape))
    #expect(program.source == "The sky.\n\nThe tide.")
    #expect(session.rows[2] == "The tide.".padded(to: 54) + "│ ① Words gone")
  }

  @Test(arguments: [80, 40])
  func `a comment outlives all the text, and its words bring it back`(columns: Int) {
    let program = Program("My lamp.", comments: [comment("lamp", "Which?")])
    let session = Session(columns: columns) { program.document(edit: true) }
    write("", over: 8, 0, 0, in: session)
    #expect(program.source.isEmpty)
    session.send(press(.escape))
    #expect(session.rows.contains { $0.hasSuffix("│ ① Words gone") })

    // Enter opens it, and after Escape starts the editing.
    session.send(press(.enter))
    #expect(session.rows.contains { $0.contains("Delete") })
    session.send(press(.escape), press(.enter))
    session.type("A lamp.")
    session.send(press(.escape))
    #expect(session.rows[0].hasPrefix("A lamp①."))
    #expect(!session.rows.contains { $0.contains("Words gone") })
  }

  @Test
  func `a comment without its words can be deleted from an empty document`() {
    let program = Program("", comments: [comment("lamp", "Which?")])
    let session = Session { program.document() }
    session.send(press(.tab), press(.enter), press(.character("d"), .control))
    #expect(program.heard == ["uncomment a"])
    #expect(session.rows.isEmpty)
  }

  @Test
  func `of two comments on a paragraph the one without its words says so`() {
    let program = Program(
      shore,
      comments: [comment("lamp", "Which?"), comment("works", "How?", id: "b")])
    let session = Session { program.document(edit: true) }
    write("boat", over: 4, 2, 3, in: session)
    session.send(press(.escape))
    #expect(session.rows[2] == "My boat works②.".padded(to: 54) + "│ ① Words gone")
    #expect(session.rows[3] == String(repeating: " ", count: 54) + "│   Which?")
    #expect(session.rows[5] == String(repeating: " ", count: 54) + "│ ② How?")
  }

  @Test
  func `an open note stays while the words of its comment go`() {
    let program = Program(shore, comments: [comment("lamp", "Which?")])
    let session = Session { program.document(edit: true) }
    session.click(2, 60)
    session.type("!")
    program.source = "The sky.\n\nMy boat works."
    session.draw()
    #expect(session.rows.contains { $0.hasSuffix("│ ① Words gone") })
    session.type("!")
    #expect(session.rows.contains { $0.contains("│   Which?!!") })

    // Closed, it has what was written when it is opened again.
    session.send(press(.escape))
    #expect(!session.rows.contains { $0.contains("Delete") })
    session.click(2, 60)
    session.send(press(.enter))
    #expect(program.heard == ["a: Which?!!"])
  }

  @Test
  func `a comment without its words is deleted by the keys at the words in its place`() {
    let program = Program(shore, comments: [comment("lamp", "Which?")])
    let session = Session { program.document(edit: true) }
    write("boat", over: 4, 2, 3, in: session)
    session.send(press(.escape))
    #expect(session.listed.contains("comment"))
    session.send(press(.enter), press(.character("d"), .control))
    #expect(program.heard.last == "uncomment a")
    #expect(session.rows[2] == "My boat works.")
    session.send(press(.enter))
    #expect(program.heard.last == "editing")
  }

  @Test
  func `a comment without its words is deleted by the pointer, on either row`() throws {
    for row in 2...3 {
      let program = Program(
        shore.replacingOccurrences(of: "lamp", with: "boat"),
        comments: [DocumentComment(id: "a", quote: "lamp", at: 13, note: "Which?")])
      let session = Session { program.document(edit: true) }
      session.click(row, 58)
      let buttons = try #require(session.rows.firstIndex { $0.contains("Delete") })
      session.click(buttons, try session.column(of: "Delete", in: buttons))
      #expect(program.heard == ["uncomment a"])
    }
  }

  @Test
  func `Enter after Escape goes on through the comments of a word, then edits`() {
    let program = Program(
      "My works.",
      comments: [
        comment("works", "One"),
        DocumentComment(id: "b", quote: "lamp", at: 4, note: "Two"),
        DocumentComment(id: "c", quote: "boat", at: 4, note: "Three"),
      ])
    let session = Session { program.document(edit: true) }
    session.send(press(.tab), press(.end))
    for note in ["One", "Two", "Three"] {
      #expect(session.listed.contains("comment"))
      session.send(press(.enter))
      // The caret is in the field of this one.
      #expect(session.cursor.map { session.rows[$0.row].hasSuffix(note) } == true)
      session.send(press(.escape))
    }
    #expect(session.listed.contains("edit"))
    session.send(press(.enter))
    #expect(program.heard == ["editing"])
  }

  @Test(arguments: [nil, 13])
  func `a comment never goes to the same words elsewhere`(at: Int?) {
    let program = Program(
      shore + " A lamp.",
      comments: [DocumentComment(id: "a", quote: "lamp", at: at, note: "Which?")])
    let session = Session { program.document(edit: true) }
    let before = session.rows
    write("boat", over: 4, 2, 3, in: session)
    session.send(press(.escape))
    let lost = "My boat works.".padded(to: 54) + "│ ① Words gone"
    #expect(session.rows[2] == lost)
    #expect(session.rows[4] == "The tide. A lamp.")

    // Nor when the program is the one to write next, or when its words come nearer.
    program.source += "\n\nThe lamp."
    session.draw()
    #expect(session.rows[2] == lost)

    write("lamp", over: 4, 2, 3, in: session)
    session.send(press(.escape))
    #expect(session.rows[2] == before[2])
  }

  @Test
  func `a comment whose words the program takes out does not go to others`() {
    let program = Program(shore + " A lamp.", comments: [comment("lamp", "Which?")])
    let session = Session { program.document() }
    program.source = program.source.replacingOccurrences(of: "My lamp", with: "My boat")
    session.draw()
    #expect(session.rows[2] == "My boat works.".padded(to: 54) + "│ ① Words gone")

    // More than one part of the text changes, and the words left are the others.
    program.source = "A buoy.\n\nThe sky.\n\nMy oar works.\n\nThe tide. A lamp. Wind."
    session.draw()
    #expect(session.rows[4] == "My oar works.".padded(to: 54) + "│ ① Words gone")

    program.source = "A buoy.\n\nThe sky.\n\nMy lamp works.\n\nThe tide. A lamp."
    session.draw()
    #expect(session.rows[4] == "My lamp① works.".padded(to: 54) + "│ ① Which?")
  }

  @Test(arguments: [nil, 13])
  func `a comment without its words keeps its place in a new text of the program`(
    at: Int?
  ) {
    let program = Program(
      shore,
      comments: [DocumentComment(id: "a", quote: "lamp", at: at, note: "Which?")])
    let session = Session { program.document(edit: true) }
    write("boat", over: 4, 2, 3, in: session)
    session.send(press(.escape))
    let lost = "My boat works.".padded(to: 54) + "│ ① Words gone"

    program.source += "\n\nThe wind."
    session.draw()
    #expect(session.rows[2] == lost)

    program.source = "A buoy.\n\n" + program.source
    session.draw()
    #expect(session.rows[4] == lost)
  }

  @Test
  func `Enter passes a note left unsaved on its way through the comments of a word`() {
    let program = Program(
      "My works.",
      comments: ["One", "Two", "Three"].map {
        DocumentComment(id: $0, quote: "lamp", at: 4, note: $0)
      })
    let session = Session { program.document(edit: true) }
    session.send(press(.tab), press(.end))
    for note in ["One", "Two", "Three", "One"] {
      session.send(press(.enter))
      #expect(session.cursor.map { session.rows[$0.row].hasSuffix(note) } == true)
      if note != "One" {
        session.type("!")
      }
      session.send(press(.escape))
    }
  }

  @Test
  func `undo and redo take the words of a comment and give them back`() {
    let program = Program(shore, comments: [comment("lamp", "Which?")])
    let session = Session { program.document(edit: true) }
    let before = session.rows
    write("boat", over: 4, 2, 3, in: session)
    for _ in 0..<20 {
      session.send(press(.character("z"), [.control, .shift]))
    }
    #expect(program.source == shore)
    for _ in 0..<20 {
      session.send(press(.character("y"), .control))
    }
    #expect(program.source == shore.replacingOccurrences(of: "lamp", with: "boat"))
    for _ in 0..<20 {
      session.send(press(.character("z"), [.control, .shift]))
    }
    for _ in 0..<20 {
      session.send(press(.character("y"), .control))
    }
    session.send(press(.escape))
    #expect(session.rows[2] == "My boat works.".padded(to: 54) + "│ ① Words gone")

    write("lamp", over: 4, 2, 3, in: session)
    session.send(press(.escape))
    #expect(session.rows == before)
  }

  @Test
  func `a comment without its words folds under its paragraph`() {
    let program = Program(shore, comments: [comment("lamp", "Which?")])
    let session = Session(columns: 40) { program.document(edit: true) }
    write("boat", over: 4, 2, 3, in: session)
    session.send(press(.escape))
    #expect(
      session.rows == [
        "The sky.", "", "My boat works.", "│ ① Words gone", "│   Which?", "", "The tide.",
      ])
  }

  // MARK: - Words

  @Test
  func `the buttons and the keys of a document say the program's words`() throws {
    var words = Wording()
    words.documentView.comment = "Anmerken"
    words.documentView.delete = "Löschen"
    words.documentView.save = "Sichern"
    words.documentView.wordsGone = "Text fehlt"
    words.legend.cancel = "abbrechen"
    words.legend.comment = "anmerken"
    words.legend.done = "fertig"
    words.legend.edit = "ändern"
    words.legend.move = "gehen"
    words.legend.select = "wählen"
    let program = Program(
      "A lamp on the quay.", comments: [comment("lamp", "Which?")])
    let session = Session { program.document(edit: true).wording(words) }
    func keys() -> Set<String> {
      Set(
        session.graph.keyDeclarations().map(\.declaration).filter(\.isListed).map(\.label)
      )
    }

    session.send(press(.end))
    #expect(keys() == ["gehen", "wählen", "ändern"])
    session.click(0, 60)
    #expect(session.rows.contains { $0.contains("Sichern") })
    #expect(session.rows.contains { $0.contains("Löschen  ⌃ d") })
    #expect(keys().isSuperset(of: ["abbrechen", "sichern"]))
    for _ in "Which?" {
      session.send(press(.backspace))
    }
    #expect(keys().contains("löschen") && !keys().contains("sichern"))
    session.send(press(.escape))
    session.send(
      mouse(.press(.left), at(0, 9)), mouse(.drag(.left), at(0, 17)),
      mouse(.release(.left), at(0, 17)))
    #expect(session.rows.contains { $0.contains("Anmerken") })
    #expect(keys() == ["abbrechen", "anmerken", "gehen", "wählen"])
    session.send(press(.escape), press(.end), press(.enter))
    #expect(program.heard.last == "editing")
    #expect(keys().contains("fertig"))
    program.source = "A buoy."
    session.send(press(.escape))
    #expect(session.rows[0].contains("Text fehlt"))
  }

  @Test
  func `a button of a note cuts a title that is longer than the margin`() throws {
    var words = Wording()
    words.documentView.save = "Diese Anmerkung jetzt speichern"
    let program = Program(
      "A lamp on the quay.", comments: [comment("lamp", "Which?")])
    let session = Session { program.document().wording(words) }
    session.click(0, 60)

    let row = try #require(session.rows.firstIndex { $0.contains("Diese Anmerkung") })
    #expect(session.rows[row].contains("…"))
    #expect(session.rows[row].contains("⏎"))
  }

  @Test
  func `a block of code in a document says the program's words`() {
    var words = Wording()
    words.code.moreCharacters = { "+\($0) Zeichen" }
    words.legend.scroll = "rollen"
    // Each character is one cell and 401 bytes, and a line is cut after 4,096.
    let line = String(
      repeating: "e" + String(repeating: "\u{301}", count: 200), count: 14)
    let source = "```\n\(line)\n```\n\n```\n\(String(repeating: "x", count: 60))\n```"
    let session = Session(columns: 40) { DocumentView(source).wording(words) }

    #expect(session.rows.contains { $0.hasSuffix("+4 Zeichen") })
    let keys = session.graph.keyDeclarations().map(\.declaration).filter(\.isListed)
    #expect(Set(keys.map(\.label)) == ["rollen"])
  }
}
