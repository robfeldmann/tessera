import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraCore
@_spi(Kinds) @testable import TesseraWidgets

/// The text of each row a document of `source` in plain text draws in `columns` cells.
@MainActor
private func rows(of source: String, columns: Int = 20) -> [String] {
  let size = TerminalSize(columns: columns, rows: 16)
  var buffer = Buffer(size: size)
  let graph = ViewGraph(root: { DocumentView(source, format: .plainText) }, size: size)
  graph.update()
  graph.layoutIfNeeded()
  var cursor: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursor) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  var rows = (0..<size.rows).map { row in
    var text = ""
    var column = 0
    while column < columns {
      guard case .grapheme(let grapheme)? = buffer.cell(row: row, column: column)?.content
      else {
        text += " "
        column += 1
        continue
      }
      text += grapheme
      column += storedCellWidth(of: grapheme) ?? 1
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

/// A document read and laid out, with the focus.
private func reading(_ document: DocumentView) -> DocumentState {
  var state = DocumentState()
  state.reconcile(with: document)
  state.layOutLines(height: 100)
  state.focus()
  return state
}

/// The source of a plain text after a double click on a cell and an `X`.
@MainActor
private func typing(
  in source: String, at column: Int, _ row: Int, columns: Int = 20
) -> String {
  var text = source
  let binding = Binding(get: { text }, set: { text = $0 })
  let screen = StyledScreen(columns: columns, rows: 8) {
    DocumentView(text: binding, format: .plainText).editable()
  }
  let position = TerminalPosition(column: column, row: row)
  _ = screen.text
  let click = [MouseEventKind.press(.left), .release(.left)]
  for kind in click + click {
    screen.graph.layoutIfNeeded()
    // At one time, so that the two presses are a double press.
    _ = screen.graph.dispatch(
      .mouse(MouseEvent(kind: kind, position: position)), at: .zero)
    screen.graph.update()
  }
  screen.press(.character("X"))
  return text
}

private func plain(_ source: String) -> DocumentView {
  DocumentView(source, format: .plainText).editable().commentable()
}

@Suite
@MainActor
struct DocumentPlainTextTests {
  @Test
  func `what Markdown reads as marks stands as it is written`() {
    #expect(
      rows(of: "# a\n* b\n<b>\n    four\n[x](y)\n```") == [
        "# a", "* b", "<b>", "    four", "[x](y)", "```",
      ])
  }

  @Test
  func `every line is a line, blank ones kept, however it ends`() {
    #expect(
      rows(of: "\none\r\n\r\n\n two\rthree\n\n") == [
        "", "one", "", "", " two", "three",
      ])
    #expect(rows(of: "").isEmpty)
    #expect(rows(of: "\n\n").isEmpty)
  }

  @Test
  func `a long line wraps at words, and one long word between characters`() {
    #expect(
      rows(of: "  ebb and flow\nabcdefghijkl", columns: 8) == [
        "  ebb", "and flow", "abcdefgh", "ijkl",
      ])
    #expect(rows(of: "漢字 漢字 漢字", columns: 8) == ["漢字", "漢字", "漢字"])
  }

  @Test
  func `tabs go to the next fourth cell and other controls read as a mark`() {
    #expect(
      rows(of: "a\tb\n\tc\n漢\td\ne\u{7}f") == [
        "a   b", "    c", "漢  d", "e\u{FFFD}f",
      ])
  }

  @Test
  func `a comment is on the words as written, past tabs and line ends`() {
    let source = "\ta\r\n**low** tide"
    var state = reading(plain(source))
    state.go(to: "low")
    _ = state.move(.right, isSelecting: true)
    _ = state.enter()
    state.write("Which?")
    let quote = "low** tide"
    #expect(state.enter() == .handled(.comment(.quote(quote, at: 6), note: "Which?")))
  }

  @Test
  func `editing changes only what is typed`() {
    var state = reading(plain("# one\r\n\ttwo"))
    state.go(to: "two")
    _ = state.enter()
    #expect(state.type("x") == [.handled(.change("# one\r\n\txtwo"))])
  }

  @Test(arguments: [
    ("one two\n\n\nsix", 0, 1, "one two\nX\n\nsix"),
    ("one two\n\n\nsix", 5, 2, "one two\n\nX\nsix"),
    ("one two\n\n\nsix", 12, 0, "one twoX\n\n\nsix"),
    ("one\r\n\r\nsix", 4, 1, "one\r\nX\r\nsix"),
    ("\n\nsix", 3, 1, "\nX\nsix"),
  ])
  func `a double click where no text is puts the caret on that row`(
    source: String, column: Int, row: Int, typed: String
  ) {
    #expect(typing(in: source, at: column, row) == typed)
  }

  @Test
  func `a double click past a wrapped row puts the caret at its end`() {
    #expect(typing(in: "ebb and flow", at: 7, 0, columns: 8) == "ebb andX flow")
  }

  @Test(arguments: ["\u{200B}", "\u{FEFF}"])
  func `a text of only invisible characters is edited from its start`(source: String) {
    var state = reading(plain(source))
    _ = state.enter()
    #expect(state.type("X") == [.handled(.change("X" + source))])
  }

  @Test
  func `another format reads the same text anew and keeps the comments`() {
    let comments = [DocumentComment(id: "a", quote: "low", note: "n")]
    let document = DocumentView("**low** tide").commentable().comments(comments)
    var state = reading(document)
    state.reconcile(
      with: DocumentView("**low** tide", format: .plainText).commentable()
        .comments(comments))
    state.layOutLines()
    state.go(to: "low")
    #expect(state.enter() == .handled())
    #expect(state.note?.target == .comment("a"))
  }

  @Test
  func `a binding is written by the edits, and makes the document editable`() {
    var text = "one"
    let document = DocumentView(
      text: Binding(get: { text }, set: { text = $0 }), format: .plainText)
    #expect(document.isEditable)
    document.send(.change("two"))
    #expect(text == "two")
    #expect(!DocumentView(text: .constant("one")).isEditable)
  }
}
