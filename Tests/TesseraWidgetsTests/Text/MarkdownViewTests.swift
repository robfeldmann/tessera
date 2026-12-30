import Synchronization
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The table of the exercise, 31 cells wide at its natural width.
private let harbours = """
  | Harbour      |  Lamp | Tide |
  | ------------ | :---: | ---: |
  | Gull Quay    | green |  3.1 |
  | Skerry Point |  none |  1.7 |
  """

/// A table whose second column is a sentence.
private let notes = """
  | Harbour | Note |
  | --- | --- |
  | Gull Quay | The lamp stands at the far end of the quay, past the ice house |
  """

/// The press or release of a click of the left button.
private func click(_ kind: MouseEventKind, row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: 8, row: row)))
}

/// Markdown in a graph, driven event by event and drawn after each.
@MainActor
private final class Session {
  let graph: ViewGraph
  private(set) var buffer: Buffer
  private let size: TerminalSize

  var rows: [String] {
    var rows = (0..<size.rows).map { row in
      var text = ""
      for column in 0..<size.columns {
        if case .grapheme(let grapheme)? = buffer.cell(row: row, column: column)?.content
        {
          text += grapheme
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

  var focusStops: Int { graph.focusOrder.count }

  init(columns: Int = 80, rows: Int = 30, _ root: @escaping @MainActor () -> some View) {
    size = TerminalSize(columns: columns, rows: rows)
    buffer = Buffer(size: size)
    graph = ViewGraph(root: root, size: size)
    draw()
  }

  @discardableResult
  func send(_ event: InputEvent) -> EventDisposition {
    let disposition = graph.dispatch(event)
    draw()
    return disposition
  }

  func style(row: Int, column: Int) -> Style? {
    buffer.cell(row: row, column: column)?.style
  }

  func draw() {
    graph.layoutIfNeeded()
    buffer = Buffer(size: size)
    var cursorPosition: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { bufferStorage in
      withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
        graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
      }
    }
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Markdown kind` {
  @Test
  func `prose wraps at 72 cells in a wider room and a table does not`() {
    let long = Array(repeating: "tide", count: 30).joined(separator: " ")
    let wide = """
      | A | B |
      | - | - |
      | \(String(repeating: "a", count: 60)) | \(String(repeating: "b", count: 30)) |
      """
    let session = Session(columns: 100) { MarkdownView(long + "\n\n" + wide) }

    #expect(session.rows[0].count == 69)
    #expect(session.rows[4].count == 97)
  }

  @Test
  func `headings keep their marks and items go on under their text`() {
    let session = Session(columns: 16) {
      MarkdownView(
        "## The harbour lamp\n\n9. Read\n10. Paint the sky and water\n    - tide")
    }

    #expect(
      session.rows == [
        "## The harbour",
        "   lamp",
        "",
        " 9. Read",
        "10. Paint the",
        "    sky and",
        "    water",
        "    - tide",
      ])
  }

  @Test
  func `a done task is struck beside an accent mark, in ascii x`() {
    let session = Session { MarkdownView("- [x] Five pictures\n- [ ] One more") }

    #expect(session.rows == ["[✓] Five pictures", "[ ] One more"])
    let roles = StyleRoles()
    #expect(session.style(row: 0, column: 0)?.foreground == roles[.accent].foreground)
    #expect(session.style(row: 0, column: 4)?.attributes.contains(.strikethrough) == true)
    #expect(
      session.style(row: 1, column: 4)?.attributes.contains(.strikethrough) == false)
    let ascii = Session {
      MarkdownView("- [x] Five pictures").environment(\.charset, .ascii)
    }
    #expect(ascii.rows == ["[x] Five pictures"])
  }

  @Test
  func `the widest column of a table shortens and its cells wrap before it scrolls`() {
    let session = Session(columns: 40) { MarkdownView(notes) }

    #expect(
      session.rows == [
        "┌───────────┬──────────────────────────┐",
        "│ Harbour   │ Note                     │",
        "├───────────┼──────────────────────────┤",
        "│ Gull Quay │ The lamp stands at the   │",
        "│           │ far end of the quay,     │",
        "│           │ past the ice house       │",
        "└───────────┴──────────────────────────┘",
      ])
    #expect(session.focusStops == 0)
  }

  @Test
  func `a table with every column at its least scrolls, and only then takes the focus`() {
    #expect(Session(columns: 31) { MarkdownView(harbours) }.focusStops == 0)

    // Both columns of words are shorter than the least, so neither gives up a cell.
    let session = Session(columns: 30) { MarkdownView(harbours) }
    #expect(session.focusStops == 1)
    #expect(session.rows[1] == "│ Harbour      │  Lamp │ Tide")
    #expect(session.rows.count == 8)

    #expect(session.send(listKey(.left)) == .ignored)
    #expect(session.send(listKey("l")) == .handled)
    #expect(session.rows[1] == " Harbour      │  Lamp │ Tide │")
    #expect(session.send(listKey(.right)) == .ignored)
    #expect(session.send(listKey("h")) == .handled)
    #expect(session.rows[1] == "│ Harbour      │  Lamp │ Tide")
  }

  @Test
  func `a callout's title has no rail and its body has one`() {
    let session = Session { MarkdownView("> [!TIP]\n> Run it on one harbour first.") }

    #expect(session.rows == ["ℹ Tip", "│ Run it on one harbour first."])
  }

  @Test
  func `tab moves from a long fence to a wide table and on`() {
    let fence = "```\n" + String(repeating: "x", count: 50) + "\n```"
    let session = Session(columns: 26) { MarkdownView(fence + "\n\n" + harbours) }

    #expect(session.focusStops == 2)
    let first = session.graph.focusedIdentity
    session.send(listKey(.tab))
    #expect(session.graph.focusedIdentity != first)
    #expect(session.send(listKey("l")) == .handled)
  }

  @Test
  func `a link's address cannot write an escape sequence`() {
    let session = Session {
      MarkdownView(
        "[safe](https://example.org) [bad](https://a.example/\u{1B}]52;c;aGk=\u{7})"
          + " [worse](<https://a.example/\u{9B}31m>)")
    }

    #expect(session.style(row: 0, column: 0)?.hyperlink?.uri == "https://example.org")
    for row in session.rows.indices {
      for column in 0..<80 {
        let uri = session.style(row: row, column: column)?.hyperlink?.uri ?? ""
        #expect(
          !uri.unicodeScalars.contains { $0.properties.generalCategory == .control })
      }
      #expect(
        !session.rows[row].unicodeScalars.contains {
          $0.properties.generalCategory == .control
        })
    }
  }

  @Test
  func `a click on a wide table focuses that table`() {
    let session = Session(columns: 30) { MarkdownView(harbours + "\n\n" + harbours) }

    session.send(click(.press(.left), row: 10))
    session.send(click(.release(.left), row: 10))
    #expect(session.send(listKey("l")) == .handled)
    #expect(session.rows[1].hasPrefix("│ Harbour"))
    #expect(session.rows[10].hasPrefix(" Harbour"))
  }

  @Test
  func `the wheel moves only the table under the pointer and stops at its right edge`() {
    let session = Session(columns: 24) { MarkdownView(harbours + "\n\n" + harbours) }
    let turn = InputEvent.mouse(
      MouseEvent(kind: .scroll(.right), position: TerminalPosition(column: 8, row: 10)))
    let first = session.rows[1]

    for _ in 0..<20 {
      session.send(turn)
    }
    let end = session.rows[10]
    session.send(turn)

    #expect(end.hasSuffix("Tide │"))
    #expect(session.rows[10] == end)
    #expect(session.rows[1] == first)
  }

  @Test
  func `a word longer than twenty cells breaks before its column scrolls the table`() {
    let address = String(repeating: "a", count: 60)
    let session = Session(columns: 40) {
      MarkdownView("| Harbour | Page |\n| - | - |\n| Gull Quay | \(address) |")
    }

    #expect(session.focusStops == 0)
    #expect(session.rows.joined().filter { $0 == "a" }.count >= 60)
  }

  @Test
  func `a wide character cut by either edge of a scrolled table leaves a blank`() {
    let tides = String(repeating: "潮", count: 10)
    let session = Session(columns: 20) {
      MarkdownView("| ab | B |\n| - | - |\n| cd | \(tides) |")
    }

    #expect(session.rows[3] == "│ cd │ " + String(repeating: "潮", count: 6))
    for _ in 0..<8 {
      session.send(listKey("l"))
    }
    #expect(session.rows[3] == " " + String(repeating: "潮", count: 9))
  }

  @Test
  func `a severity cell with a link stays a link and a column's title is no badge`() {
    let session = Session {
      MarkdownView("| High | Low |\n| - | - |\n| [high](https://a.example/r) | low |")
    }

    #expect(!session.rows[1].contains("▐"))
    #expect(session.rows[3].contains("▐low▌"))
    #expect(session.rows[3].contains("│ high (https://a.example/r)"))
    #expect(session.style(row: 3, column: 2)?.hyperlink?.uri == "https://a.example/r")
  }

  @Test
  func `a deeply nested item keeps its words in a narrow room`() {
    let source = "- tide\n  - lamp\n    - quay\n      - north"
    for columns in 2...9 {
      let session = Session(columns: columns) { MarkdownView(source) }
      let drawn = session.rows.joined().filter(\.isLetter)
      #expect(drawn == "tidelampquaynorth", "at \(columns) columns")
    }
  }

  @Test
  func `a fence keeps its blank last line`() {
    #expect(
      Session { MarkdownView("```\na\n\n```") }.rows == ["```", "  a", "", "```"])
    #expect(Session { MarkdownView("```\n\n```") }.rows == ["```", "", "```"])
    #expect(Session { MarkdownView("```\n```") }.rows == ["```", "```"])
    #expect(Session { MarkdownView("> ```\n> a\n>\n\ntide") }.rows.count == 5)
  }

  @Test
  func `code and tables keep the marks of what holds them, and code its indent`() {
    #expect(
      Session { MarkdownView("> ```\n> a\n> ```") }.rows == ["│ ```", "│   a", "│ ```"])
    #expect(
      Session { MarkdownView("> | qa | b |\n> | - | - |\n> | c | d |") }.rows == [
        "│ ┌────┬───┐",
        "│ │ qa │ b │",
        "│ ├────┼───┤",
        "│ │ c  │ d │",
        "│ └────┴───┘",
      ])
    #expect(
      Session { MarkdownView("1. | qa | b |\n   | - | - |\n   | c | d |") }.rows == [
        "1. ┌────┬───┐",
        "   │ qa │ b │",
        "   ├────┼───┤",
        "   │ c  │ d │",
        "   └────┴───┘",
      ])
  }

  @Test
  func `a link without an address or without text draws what it has`() {
    let session = Session { MarkdownView("[x]() and [](https://a.example)") }

    #expect(session.rows == ["x and https://a.example"])
    #expect(session.style(row: 0, column: 6)?.hyperlink?.uri == "https://a.example")
  }

  @Test
  func `a long document is wrapped once for each width it is drawn at`() {
    let source = (1...200).map { "Step \($0) reads the tide of one more harbour." }
      .joined(separator: "\n\n")
    let count = Mutex(0)
    MarkdownView.$onLayout.withValue(
      { count.withLock { $0 += 1 } },
      operation: {
        let session = Session(columns: 60) { MarkdownView(source + "\n\n" + harbours) }
        let first = count.withLock { $0 }
        // One stretch of prose and one table.
        #expect(first == 2)
        session.draw()
        session.send(listKey("l"))
        #expect(count.withLock { $0 } == first)
      })
  }
}
