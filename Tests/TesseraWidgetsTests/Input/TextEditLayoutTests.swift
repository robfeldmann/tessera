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
    #expect(Self.rows("a\tb", .multiple, columns: 9) == ["a    b"])
    #expect(
      MarkedText("a\t|b", rules: TextEditRules(lines: .multiple)).position.column == 5)

    // Drawn against a space, a halfwidth sound mark would join it and lose its own cell.
    let layout = TextEditLayout("\tﾞb", lines: .multiple)
    let drawn = layout.visible(row: 0, reveal: 0, columns: 9).content
    let cells = drawn.reduce(0) { $0 + terminalCellWidth(of: String($1)) }
    #expect(cells == 6)
    #expect(layout.width == 6)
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
    // The spaces before a first word that does not fit after them are dropped too.
    #expect(
      MarkedText("  |longer", rules: rules).position
        == TerminalPosition(column: 0, row: 0))
    #expect(
      MarkedText("abcde|", rules: rules).position == TerminalPosition(column: 5, row: 0))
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
  func `a click goes to the nearest place between characters`() {
    let text = "a你\tb"
    let layout = TextEditLayout(text, lines: .single)
    var state = TextEditState(text: text)
    let offsets = (0..<10).map { column in
      state.place(at: TerminalPosition(column: column, row: 0), in: layout)
      return state.cursor
    }
    #expect(offsets == [0, 1, 4, 4, 4, 5, 5, 5, 6, 6])
  }

  @Test
  func `a click past the rows goes to the last one and an extending click selects`() {
    let layout = TextEditLayout("abcdefgh", lines: .wrapped(columns: 5))
    var state = TextEditState(text: layout.text)
    state.place(at: TerminalPosition(column: 9, row: 0), in: layout)
    #expect(layout.position(of: state) == TerminalPosition(column: 4, row: 0))
    state.place(at: TerminalPosition(column: 1, row: 9), in: layout, extending: true)
    #expect(state.selection == 4..<5)
  }

  // MARK: Reveal

  @Test
  func `one row scrolls sideways by the least and never through a wide character`() {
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
        "0你好 0", "0你好 2", "0好世 2", "0世界a 2", "0世界a 4", "0界abc 3", "0界abc 4", "0abc 3",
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
}
