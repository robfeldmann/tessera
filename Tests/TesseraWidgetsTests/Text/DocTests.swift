import Synchronization
import TesseraCore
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
  var comments: [DocMarginComment] = []
  var heard: [String] = []
  var keepsComments = true
  var source: String

  init(_ source: String, comments: [DocMarginComment] = []) {
    self.source = source
    self.comments = comments
  }

  func document(edit: Bool = false, comment: Bool = true) -> some View {
    Doc(source)
      .edit(edit)
      .comment(comment)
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
              DocMarginComment(id: "new", quote: quote, at: place, note: note))
          }
        }
      }
      .onUncomment { [self] id in
        heard.append("uncomment \(id)")
        comments.removeAll { $0.id == id }
      }
      .onEditing { [self] in heard.append($0 ? "editing" : "edited") }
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
  -> DocMarginComment
{
  DocMarginComment(id: id, quote: quote, note: note)
}

@MainActor
@Suite
struct DocTests {
  // MARK: - Margin

  @Test
  func `the margin is kept free while comment is on and not there without it`()
    async throws
  {
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/doc.md", "question-margin-kept-80"),
      Doc(report).comment())
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/doc.md", "question-margin-later-80"),
      Doc(report))
  }

  @Test
  func `the margin starts after a table that is wider than the prose`() throws {
    let wide = String(repeating: "x", count: 18)
    let row = "| \(wide) | \(wide) | \(wide) | \(wide) |"
    let session = Session(columns: 130) {
      Doc("One lamp.\n\n\(row)\n| --- | --- | --- | --- |\n\(row)")
        .comments([comment("lamp", "Which?")])
    }
    let table = try #require(session.rows.first { $0.contains(wide) })
    #expect(table.count > 72)
    #expect(try session.column(of: "│ ① Which?", in: 0) == table.count + 2)
  }

  @Test
  func `a comment whose row is taken starts one blank row under the one before it`() {
    let session = Session {
      Doc("A lamp on the quay.")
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
      Doc(words.joined(separator: " "))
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
      Doc("The green lamp fades.")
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
    let plain = Session { Doc(source).comment() }
    let session = Session {
      Doc(source).comments([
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
  func `the number of a line of code as wide as the body stays in sight`() {
    let line = "lamp" + String(repeating: ".", count: 60)
    let session = Session {
      Doc("```\n\(line)\n```").comments([comment("lamp", "x")])
    }
    #expect(session.rows.contains { $0.prefix(52).contains("①") })
  }

  // MARK: - Notes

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
        Doc("")
        TesseraCore.Text("above")
        program.document(edit: true)
        TesseraCore.Text("below")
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
      Doc("A lamp.").comments([comment("lamp", "Which?")])
    }
    #expect(session.graph.focusOrder.isEmpty)
    #expect(session.click(0, 3) == .ignored)
    #expect(session.click(0, 60) == .ignored)
  }

  @Test
  func `the wheel scrolls a document in a height and passes at its end`() {
    let session = Session(columns: 20) {
      Doc("one\n\ntwo\n\nthree").frame(height: 3)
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
      Doc(source).jump(DocHeadingJump(heading: 1, n: 1)).frame(height: 4)
    }
    #expect(session.rows[0].hasPrefix("# Two"))
  }

  // MARK: - Cost

  @Test
  func `moving, selecting and scrolling lay no text out again`() {
    let count = Mutex(0)
    Doc.$onLayout.withValue(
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
}
