import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@testable import TesseraWidgets

/// Where the caret stands in cells, how it moves between rows, and what a field scrolls to.
@Suite(.timeLimit(.minutes(1)))
struct TextEditLayoutTests {
  private static let family = "👩‍👩‍👧"

  private static func wrapped(_ columns: Int) -> TextEditRules {
    TextEditRules(lines: .wrapped(columns: columns))
  }

  /// The rows as a field `columns` wide shows them from `reveal`, `·` for a cell left blank
  /// before the first character.
  private static func rows(
    _ text: String, _ lines: TextEditLines, reveal: Int = 0, columns: Int
  ) -> [String] {
    let layout = TextEditLayout(text, lines: lines)
    return (0..<layout.rowCount).map { row in
      let visible = layout.visible(row: row, reveal: reveal, columns: columns)
      return String(repeating: "·", count: visible.column) + visible.content
    }
  }

  // MARK: Rows

  @Test
  func
    `a text wraps one cell short of the field and by source line when it does not wrap`()
  {
    let text = "one two three\n\n你好世界\n"
    #expect(
      Self.rows(text, .wrapped(columns: 8), columns: 8)
        == ["one two", "three", "", "你好世", "界", ""])
    #expect(Self.rows(text, .multiple, columns: 20) == ["one two three", "", "你好世界", ""])
    #expect(Self.rows(text, .single, columns: 40) == ["one two three  你好世界 "])
    #expect(Self.rows("", .wrapped(columns: 8), columns: 8) == [""])
  }

  @Test
  func `a tab draws as spaces and a mark after one keeps its own place`() {
    #expect(Self.rows("a\tb", .multiple, columns: 9) == ["a   b"])
    #expect(
      MarkedText("a\t|b", rules: TextEditRules(lines: .multiple)).position.column == 4)

    // Drawn against a space, a halfwidth sound mark would join it and lose its own cell.
    let layout = TextEditLayout("\tﾞb", lines: .multiple)
    let drawn = layout.visible(row: 0, reveal: 0, columns: 9).content
    let cells = drawn.reduce(0) { $0 + terminalCellWidth(of: String($1)) }
    #expect(cells == 6)
    #expect(layout.width == 6)
  }

  @Test
  func `a control character takes a cell of its own`() {
    #expect(
      Self.rows("one\rtwo\u{7}", .multiple, columns: 12) == ["one\u{FFFD}two\u{FFFD}"])
    #expect(
      MarkedText("a\r\u{301}|b", rules: TextEditRules(lines: .multiple)).position.column
        == 2)
  }

  @Test(arguments: [
    ("你好|", 4), ("a\(family)|", 3), ("🇺🇸|🇬🇧", 2), ("e\u{301}|x", 1), ("\t|", 4), ("|", 0),
  ])
  func `the caret stands after the cells before it`(marked: String, column: Int) {
    #expect(MarkedText(marked).position == TerminalPosition(column: column, row: 0))
  }

  @Test
  func `a caret in the spaces dropped at a wrap stands after the row`() {
    let rules = Self.wrapped(6)
    #expect(
      MarkedText("one|  two", rules: rules).position
        == TerminalPosition(column: 3, row: 0))
    #expect(
      MarkedText("one |  two", rules: rules).position
        == TerminalPosition(column: 4, row: 0))
    #expect(
      MarkedText("one     |   two", rules: rules).position
        == TerminalPosition(column: 5, row: 0))
    #expect(
      MarkedText("one  |two", rules: rules).position
        == TerminalPosition(column: 0, row: 1))
    #expect(
      MarkedText("abcde|", rules: rules).position == TerminalPosition(column: 5, row: 0))
  }

  @Test
  func `spaces before a first word that does not fit after them take a row of their own`()
  {
    let lines = TextEditLines.wrapped(columns: 6)
    #expect(Self.rows("  abcdef", lines, columns: 6) == ["  ", "abcde", "f"])
    // No more of them than the row holds, and none that a tab would take past it.
    #expect(Self.rows("       end", lines, columns: 6) == ["     ", "end"])
    #expect(Self.rows("    \tend", lines, columns: 6) == ["    ", "end"])
    let rules = Self.wrapped(6)
    #expect(
      MarkedText(" | longer", rules: rules).position
        == TerminalPosition(column: 1, row: 0))
    #expect(
      MarkedText("  |longer", rules: rules).position
        == TerminalPosition(column: 0, row: 1))
    #expect(
      MarkedText("       |end", rules: rules).position
        == TerminalPosition(column: 0, row: 1))
  }

  // MARK: Rows and the caret

  @Test
  func `a vertical move keeps the wanted column across shorter rows`() {
    var field = MarkedText(
      "abcdef|gh\nab\n\n你好世界", rules: TextEditRules(lines: .multiple))
    let down = [
      TerminalPosition(column: 2, row: 1), TerminalPosition(column: 0, row: 2),
      TerminalPosition(column: 6, row: 3),
    ]
    for position in down {
      field.perform(.move(.rowDown, extending: false))
      #expect(field.position == position)
    }
    field.perform(.move(.rowDown, extending: false))
    #expect(field.outcome == .ignored)
    for _ in 0..<3 {
      field.perform(.move(.rowUp, extending: false))
    }
    #expect(field.marked == "abcdef|gh\nab\n\n你好世界")
    field.perform(.move(.rowUp, extending: false))
    #expect(field.outcome == .ignored)
  }

  @Test
  func `a move along the row forgets the wanted column`() {
    var field = MarkedText("abcdef|\nab\nabcdef", rules: TextEditRules(lines: .multiple))
    field.perform(.move(.rowDown, extending: false))
    field.perform(.move(.characterBack, extending: false))
    field.perform(.move(.rowDown, extending: false))
    #expect(field.marked == "abcdef\nab\na|bcdef")
  }

  @Test
  func `a vertical move goes through wrapped rows and extends a selection`() {
    var field = MarkedText("ab|cdefgh ij", rules: Self.wrapped(5))
    #expect(field.position == TerminalPosition(column: 2, row: 0))
    field.perform(.move(.rowDown, extending: true))
    #expect(field.marked == "ab^cdef|gh ij")
    field.perform(.move(.rowDown, extending: true))
    #expect(field.marked == "ab^cdefgh ij|")
  }

  @Test
  func `selecting across a short row keeps the wanted column`() {
    var field = MarkedText("abcd|ef\nx\nabcdef", rules: TextEditRules(lines: .multiple))
    let marked = [
      "abcd^ef\nx|\nabcdef", "abcd^ef\nx\nabcd|ef", "abcd^ef\nx\nabcdef|",
      "abcd^ef\nx|\nabcdef", "abcd|ef\nx\nabcdef", "|abcd^ef\nx\nabcdef",
      "abcd^ef\nx|\nabcdef",
    ]
    let movements: [TextEditMovement] = [
      .rowDown, .rowDown, .rowDown, .rowUp, .rowUp, .rowUp, .rowDown,
    ]
    for (movement, expected) in zip(movements, marked) {
      field.perform(.move(movement, extending: true))
      #expect(field.marked == expected)
      #expect(field.outcome == .handled)
    }
  }

  @Test
  func `a page is the rows shown less one, and goes to the last row there is`() {
    let rules = TextEditRules(lines: .multiple, visibleRows: 3)
    var field = MarkedText("ab|c\n1\n234\n5\n678\n9", rules: rules)
    let pages: [(TextEditMovement, String)] = [
      (.pageDown, "abc\n1\n23|4\n5\n678\n9"), (.pageDown, "abc\n1\n234\n5\n67|8\n9"),
      (.pageDown, "abc\n1\n234\n5\n678\n9|"), (.pageDown, "abc\n1\n234\n5\n678\n9|"),
      (.pageUp, "abc\n1\n234\n5|\n678\n9"), (.pageUp, "abc\n1|\n234\n5\n678\n9"),
      (.pageUp, "ab|c\n1\n234\n5\n678\n9"),
    ]
    for (movement, expected) in pages {
      field.perform(.move(movement, extending: false))
      #expect(field.marked == expected)
      #expect(field.outcome == .handled)
    }
  }

  @Test
  func `a page of a text that shows whole is not the field's`() {
    for rules in [
      TextEditRules(lines: .multiple), TextEditRules(lines: .multiple, visibleRows: 3),
    ] {
      var field = MarkedText("a|\nb\nc", rules: rules)
      field.perform(.move(.pageDown, extending: false))
      #expect(field.outcome == .ignored)
      #expect(field.marked == "a|\nb\nc")
    }
  }

  @Test
  func `the end of a wrapped row and the start of the next are one place on two rows`() {
    var field = MarkedText("ab|cdefgh", rules: Self.wrapped(5))
    field.perform(.move(.rowEnd, extending: false))
    #expect(field.marked == "abcd|efgh")
    #expect(field.position == TerminalPosition(column: 4, row: 0))
    // A second press stays on the row.
    field.perform(.move(.rowEnd, extending: false))
    #expect(field.position == TerminalPosition(column: 4, row: 0))
    field.perform(.move(.rowDown, extending: false))
    #expect(field.marked == "abcdefgh|")
    field.perform(.move(.rowStart, extending: false))
    #expect(field.marked == "abcd|efgh")
    #expect(field.position == TerminalPosition(column: 0, row: 1))
  }

  // MARK: Pointer

  @Test
  func `a click goes to the character pressed, on any of its cells`() {
    let text = "你好\tb"
    let layout = TextEditLayout(text, lines: .single)
    var state = TextEditState(text: text)
    let offsets = (0..<10).map { column in
      state.place(at: TerminalPosition(column: column, row: 0), in: layout)
      return state.cursor
    }
    #expect(offsets == [0, 0, 3, 3, 6, 6, 6, 6, 7, 8])
  }

  @Test
  func `a click past a row goes to its end, and one past the rows to the last`() {
    let layout = TextEditLayout("abcdefgh", lines: .wrapped(columns: 5))
    var state = TextEditState(text: layout.text)
    state.place(at: TerminalPosition(column: 9, row: 0), in: layout)
    #expect(layout.position(of: state) == TerminalPosition(column: 4, row: 0))
    state.place(at: TerminalPosition(column: 1, row: 9), in: layout)
    #expect(state.cursor == 5)
    #expect(state.selection.isEmpty)
  }

  // MARK: Scroll

  @Test
  func `the wheel scrolls the rows to either end and leaves the caret`() {
    let text = "a\nb\nc\nd\ne"
    let layout = TextEditLayout(text, lines: .multiple)
    let size = TerminalSize(columns: 4, rows: 2)
    var state = TextEditState(text: text)
    state.revealCaret(in: layout, size: size)
    var shown: [Int] = []
    let moved = [3, -2, -2, -2].map { rows in
      let moved = state.scroll(byRows: rows, in: layout, size: size)
      shown.append(state.reveal.row)
      return moved
    }
    #expect(moved == [false, true, true, false])
    #expect(shown == [3, 1, 0, 0])
    #expect(state.cursor == text.utf8.count)
    #expect(state.caret(in: layout, size: size) == nil)
  }

  @Test
  func `a field scrolled away stays there until the caret moves`() {
    var field = MarkedText("a\nb\nc\nd\ne|", rules: TextEditRules(lines: .multiple))
    var layout = TextEditLayout(field.text, lines: .multiple)
    let size = TerminalSize(columns: 4, rows: 2)
    field.state.scroll(toRow: 0, in: layout, size: size)
    field.state.revealCaret(in: layout, size: size)
    #expect(field.state.reveal.row == 0)
    #expect(field.state.isScrolledAway)

    // What the application writes does not bring it back; it keeps to the rows there are.
    field.state.scroll(toRow: 99, in: layout, size: size)
    #expect(field.state.reveal.row == 3)
    field.state.follow("a\nb\nc", from: field.text)
    field.text = "a\nb\nc"
    layout.update(to: field.text)
    field.state.revealCaret(in: layout, size: size)
    #expect(field.state.reveal.row == 1)
    #expect(field.state.isScrolledAway)

    field.state.scroll(toRow: 0, in: layout, size: size)
    field.perform(.move(.characterBack, extending: false))
    field.state.revealCaret(in: layout, size: size)
    #expect(field.state.reveal.row == 1)
    #expect(!field.state.isScrolledAway)
  }

  @Test
  func `the first row of a source line counts the rows wrapped before it`() {
    let layout = TextEditLayout("abcdefgh\nb\n\nc", lines: .wrapped(columns: 5))
    let rows = (-1...5).map { layout.firstRow(ofLine: $0) }
    #expect(rows == [0, 0, 2, 3, 4, 4, 4])
  }

  // MARK: Secrets

  @Test
  func `a secret is laid out as its mask and tells only its length`() {
    var field = MarkedText("p你\t\(Self.family)|x")
    var layout = TextEditLayout(masking: field.text, with: "•")
    let row = layout.visible(row: 0, reveal: 0, columns: 10)
    #expect(row.content == "•••••")
    #expect(layout.width == 5)
    #expect(layout.position(of: field.state).column == 4)

    field.state.place(at: TerminalPosition(column: 2, row: 0), in: layout)
    #expect(field.marked == "p你|\t\(Self.family)x")
    field.perform(.insert("好\n"))
    layout.update(to: field.text)
    #expect(layout == TextEditLayout(masking: field.text, with: "•"))
    #expect(layout.position(of: field.state).column == 4)
  }

  // MARK: Reveal

  @Test
  func `one row scrolls sideways by the least and leaves out a wide character it halves`()
  {
    var field = MarkedText("|你好世界abc")
    let layout = TextEditLayout(field.text, lines: .single)
    let size = TerminalSize(columns: 5, rows: 1)
    var shown: [String] = []
    for _ in 0...7 {
      field.state.revealCaret(in: layout, size: size)
      let row = layout.visible(
        row: 0, reveal: field.state.reveal.column, columns: size.columns)
      let caret = field.state.caret(in: layout, size: size)
      shown.append("\(row.column)\(row.content) \(caret?.column ?? -1)")
      field.perform(.move(.characterForward, extending: false))
    }
    #expect(
      shown == [
        "0你好 0", "0你好 2", "1好世 3", "1世界 3", "0世界a 4", "1界ab 4", "0界abc 4", "1abc 4",
      ])
  }

  @Test
  func `a deletion brings back what the scroll had hidden`() {
    var field = MarkedText("abcdefghij|")
    let size = TerminalSize(columns: 4, rows: 1)
    field.state.revealCaret(in: TextEditLayout(field.text, lines: .single), size: size)
    #expect(field.state.reveal.column == 7)
    field.perform(.delete(.characterBack))
    field.state.revealCaret(in: TextEditLayout(field.text, lines: .single), size: size)
    #expect(field.state.reveal.column == 6)
  }

  @Test
  func `several rows scroll by the least, down and up and back when the text shrinks`() {
    let text = "a\nb\nc\nd\ne"
    let layout = TextEditLayout(text, lines: .wrapped(columns: 4))
    let size = TerminalSize(columns: 4, rows: 2)
    var state = TextEditState(text: text)
    state.revealCaret(in: layout, size: size)
    #expect(state.reveal == TerminalPosition(column: 0, row: 3))
    #expect(state.caret(in: layout, size: size) == TerminalPosition(column: 1, row: 1))
    state.select(anchor: 4, cursor: 4, in: text)
    #expect(state.caret(in: layout, size: size) == nil)
    state.revealCaret(in: layout, size: size)
    #expect(state.reveal.row == 2)
    state.follow("a\nb", from: text)
    state.revealCaret(in: TextEditLayout("a\nb", lines: .wrapped(columns: 4)), size: size)
    #expect(state.reveal.row == 0)
  }

  @Test
  func `a field with no cells shows no caret and keeps its scroll`() {
    let layout = TextEditLayout("abcdef", lines: .single)
    var state = TextEditState(text: layout.text)
    state.revealCaret(in: layout, size: TerminalSize(columns: 3, rows: 1))
    let reveal = state.reveal
    state.revealCaret(in: layout, size: TerminalSize(columns: 0, rows: 1))
    #expect(state.reveal == reveal)
    #expect(state.caret(in: layout, size: TerminalSize(columns: 0, rows: 1)) == nil)
  }

  @Test
  func `a character cut by either edge is left out and its cells stay blank`() {
    #expect(
      Self.rows("a你好b\nabcdef", .multiple, reveal: 2, columns: 4) == ["·好b", "cdef"])
    #expect(Self.rows("你好", .multiple, reveal: 0, columns: 3) == ["你"])
    #expect(Self.rows("ab", .multiple, reveal: 5, columns: 3) == [""])
  }

  @Test
  func
    `an editor ends no line at a line or paragraph separator, where it may break a row`()
  {
    // A row's content keeps a character of no cells for the separator, which no cell stores.
    func drawn(_ text: String, _ lines: TextEditLines, columns: Int) -> [String] {
      Self.rows(text, lines, columns: columns).map { row in
        row.filter { !isControlGrapheme(String($0)) }
      }
    }
    #expect(drawn("a\u{2028}b cd efgh", .multiple, columns: 20) == ["ab cd efgh"])
    #expect(
      drawn("a\u{2028}b cd efgh", .wrapped(columns: 8), columns: 8) == ["ab cd", "efgh"])
    #expect(
      drawn("abcd\u{2029}efgh", .wrapped(columns: 6), columns: 6) == ["abcd", "efgh"])
  }
}
