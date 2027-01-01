import TesseraCore
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The lines `line 1` to `line count`.
private func source(_ count: Int) -> String {
  (1...count).map { "line \($0)" }.joined(separator: "\n")
}

extension CodeState {
  /// The rows in view, a line as its cells and any other row by a short sign.
  fileprivate var drawn: [String] {
    visibleRows.map { row in
      switch self.row(at: row) {
      case .fold(_, let isOpen):
        let numbers = foldNumbers(atRow: row) ?? 0...0
        return "\(isOpen ? "▾" : "▸") \(numbers.lowerBound)-\(numbers.upperBound)"
      case .jump:
        return "…"
      case .less:
        return "less"
      case .more(let count):
        return "+\(count)"
      case .line, nil:
        var text = ""
        var column = 0
        forEachGlyph(inRow: row) { glyph in
          text += String(repeating: " ", count: glyph.column - column)
          text +=
            glyph.character == "\t"
            ? String(repeating: " ", count: glyph.cells) : String(glyph.character)
          column = glyph.column + glyph.cells
        }
        return text
      }
    }
  }

  fileprivate init(
    _ code: Code, tabWidth: Int = 2, width: Int = 40, height: Int? = nil
  ) {
    self.init()
    take(code, tabWidth: tabWidth, width: width, height: height)
  }

  fileprivate mutating func take(
    _ code: Code,
    tabWidth: Int = 2,
    width: Int = 40,
    height: Int? = nil,
    previewOpen: Bool? = nil  // swiftlint:disable:this discouraged_optional_boolean
  ) {
    var code = code
    if let previewOpen {
      code.preview?.open = previewOpen
    }
    reconcile(with: code, tabWidth: tabWidth, width: width, height: height)
  }

  fileprivate mutating func press(row: Int) -> CodeEvent? {
    let event = event(atRow: row)
    return event.map { apply($0) } == false ? nil : event
  }

  fileprivate mutating func pressOverview(cell: Int) -> Bool {
    overviewMark(inCell: cell).map { reveal(numbered: $0.mark.line) } ?? false
  }

  fileprivate mutating func left() -> Bool {
    moveSideways(DescribedEvent(name: "scroll", value: .string("left"))) == .handled
  }

  fileprivate mutating func right() -> Bool {
    moveSideways(DescribedEvent(name: "scroll", value: .string("right"))) == .handled
  }
}

@Suite(.timeLimit(.minutes(1)))
struct CodeStateTests {
  // MARK: - Rows

  @Test
  func `no lines make no rows, or with numbers the gutter of the first`() {
    var state = CodeState(Code(""))
    #expect(state.rowCount == 0)
    #expect(state.drawn.isEmpty)
    #expect(!state.takesFocus)

    state.take(Code("").lineNumbers())
    #expect(state.drawn == [""])
    #expect(state.number(of: 0) == 1)
    #expect(state.gutter == 4)

    state.take(Code("").lineNumbers(from: 17))
    #expect(state.number(of: 0) == 17)
    #expect(state.gutter == 5)
  }

  @Test
  func `one line is one row, and a header takes a row of the height`() {
    var state = CodeState(Code("x").path("a.py"), height: 2)
    #expect(state.drawn == ["x"])
    #expect(state.viewport == 1)
    #expect(!state.takesFocus)

    for height in [1, 0] {
      state.take(Code("x").path("a.py"), height: height)
      #expect(state.viewport == 0)
      #expect(state.visibleRows.isEmpty)
      #expect(!state.takesFocus)
      let moved = state.down()
      #expect(!moved)
    }
  }

  @Test
  func `the preview counts the lines it hides, and one that hides none has no row`() {
    #expect(CodeState(Code(source(3)).preview(lines: 3)).rowCount == 3)
    #expect(
      CodeState(Code(source(3)).preview(lines: 2)).drawn == ["line 1", "line 2", "+1"])
    #expect(CodeState(Code(source(3)).preview(lines: 0)).rowCount == 3)
  }

  @Test
  func `an excerpt has a row where numbers jump, unless a closed fold holds the jump`() {
    let code = Code("a\nb\nc\nd\ne").lineNumbers([3, 4, 17, 21, 22])
    var state = CodeState(code)
    #expect(state.drawn == ["a", "b", "…", "c", "…", "d", "e"])

    state.take(code.folds([CodeFold(4...21)]))
    #expect(state.drawn == ["a", "▸ 4-21", "e"])

    state.take(code.folds([CodeFold(17...17)]))
    #expect(state.drawn == ["a", "b", "…", "▸ 17-17", "…", "d", "e"])
  }

  @Test(arguments: [[1, 2], [3, 2, 4]])
  func `numbers of the wrong count or out of order are not used`(nums: [Int]) {
    let state = CodeState(Code("a\nb\nc").lineNumbers(nums))
    #expect(state.number(of: 0) == 1)
    #expect(state.drawn == ["a", "b", "c"])
  }

  @Test
  func `a fold past the end ends with the source, and one wholly past it has no row`() {
    var state = CodeState(
      Code(source(4)).folds([CodeFold(3...99), CodeFold(7...9)]))
    #expect(state.drawn == ["line 1", "line 2", "▸ 3-4"])

    state.take(
      Code(source(4)).folds([CodeFold(-3...1)]))
    #expect(state.drawn == ["▸ 1-1", "line 2", "line 3", "line 4"])
  }

  @Test
  func `of overlapping folds the first is drawn, the longer from one line`() {
    let folds = [
      CodeFold(4...6), CodeFold(2...3), CodeFold(6...7),
      CodeFold(2...5),
    ]
    let state = CodeState(Code(source(8)).folds(folds))
    #expect(state.drawn == ["line 1", "▸ 2-5", "▸ 6-7", "line 8"])
  }

  @Test
  func `a closed fold bears the mark of a line inside it, and its lines do when open`() {
    let marks = [
      CodeMark(line: 4), CodeMark(line: 3, ranges: [0..<1]), CodeMark(line: 3),
      CodeMark(line: 9),
    ]
    var state = CodeState(Code(source(6)).folds([CodeFold(2...4)]).marks(marks))
    #expect(state.gutter == 2)
    #expect(state.mark(onRow: 1) == marks[1])
    #expect(state.mark(onRow: 0) == nil)
    #expect(state.marks.map(\.line) == [2, 2, 3])

    _ = state.press(row: 1)
    #expect(state.mark(onRow: 1) == nil)
    #expect(state.mark(onRow: 3) == marks[1])
    #expect(state.mark(onRow: 4) == marks[0])
  }

  @Test
  func `each line has its own tokens, and new ones for the same source replace them`() {
    var state = CodeState()
    #expect(CodeState(Code("a\nb")).line(1).tokens.isEmpty)

    for role in [SyntaxRole.keyword, .string] {
      state.reconcile(
        with: Code("a\nb"), tokens: [SyntaxToken(range: 2..<3, role: role)], width: 40,
        height: nil)
      #expect(state.line(1).tokens == [SyntaxToken(range: 0..<1, role: role)])
    }
  }

  // MARK: - Wrapped, cut and moved sideways

  @Test
  func `a long line breaks after a blank, a comma or a bracket and goes on two cells in`()
  {
    // swiftlint:disable no_print
    let text = """
              harbours = json.load(file)["harbours"]
          print("Reading harbours.json:", len(harbours), "harbours")
              lamp(harbour["lamp"]["colour"])
      """
    // swiftlint:enable no_print
    let state = CodeState(
      Code(text).lineNumbers(from: 19).marks([CodeMark(line: 21)]).longLines(.wrap))
    #expect(
      state.drawn == [
        "        harbours = json.load(file)",
        "          [\"harbours\"]",
        "    print(\"Reading harbours.json:\",",  // swiftlint:disable:this no_print
        "      len(harbours), \"harbours\")",
        "        lamp(harbour[\"lamp\"]",
        "          [\"colour\"])",
      ])
    #expect(state.row(at: 5) == .line(2, part: 1))
    #expect(state.mark(onRow: 4) != nil)
    #expect(state.mark(onRow: 5) != nil)
  }

  @Test
  func `a line with nowhere to break is cut anywhere, past its own indent`() {
    #expect(
      CodeState(Code("abcdefghij").longLines(.wrap), width: 4).drawn == [
        "abcd", "efgh", "ij",
      ])
    #expect(
      CodeState(Code("abcdefghij").longLines(.wrap), width: 8).drawn == [
        "abcdefgh", "  ij",
      ])
    #expect(
      CodeState(Code("    abcdefgh").longLines(.wrap), width: 8).drawn == [
        "    abcd", "    efgh",
      ])
  }

  @Test
  func `a deep indent leaves four cells to the rows that go on`() {
    let state = CodeState(Code("          abcdefgh").longLines(.wrap), width: 12)
    #expect(state.drawn == ["          ab", "        cdef", "        gh"])
  }

  @Test
  func `blanks that do not fit stay on the row they follow`() {
    #expect(
      CodeState(Code("abcd    ef").longLines(.wrap), width: 4).drawn == ["abcd", "ef"])
    #expect(CodeState(Code("abcd    ").longLines(.wrap), width: 4).rowCount == 1)
  }

  @Test
  func `a block that scrolls wraps two cells narrower, for its scroll mark`() {
    let code = Code("abcdefghij\nx\ny").longLines(.wrap)
    var state = CodeState(code, width: 10)
    #expect(state.drawn == ["abcdefghij", "x", "y"])

    state.take(code, width: 10, height: 2)
    #expect(state.columns == 8)
    #expect(state.drawn == ["abcdefgh", "  ij"])
    #expect(state.rowCount == 4)
  }

  @Test
  func `a wide character cut by either edge is left out`() {
    var state = CodeState(Code("ab漢cd"), width: 3)
    #expect(state.drawn == ["ab"])

    for _ in 0..<3 {
      _ = state.right()
    }
    #expect(state.sideways.offset == 3)
    #expect(state.drawn == [" cd"])
  }

  @Test
  func `a tab moves to the next stop from the line's start and is cut to what shows`() {
    let code = Code("a\tb\tc")
    var state = CodeState(code)
    #expect(state.drawn == ["a b c"])

    state.take(code, tabWidth: 4, width: 3)
    #expect(state.longest == 9)
    #expect(state.drawn == ["a  "])

    _ = state.right()
    _ = state.right()
    var glyphs: [CodeState.Glyph] = []
    state.forEachGlyph(inRow: 0) { glyphs.append($0) }
    #expect(
      glyphs == [
        CodeState.Glyph(character: "\t", offset: 1, column: 0, cells: 2),
        CodeState.Glyph(character: "b", offset: 2, column: 2, cells: 1),
      ])
  }

  @Test
  func `a wrapped row keeps the tab stops of its line`() {
    let state = CodeState(Code("abcdef ghi\tk").longLines(.wrap), tabWidth: 4, width: 8)
    // The tab starts at column 10 of the line, so it is two cells wide, not the three
    // it would take from the row's own start.
    #expect(state.drawn == ["abcdef ", "  ghi  k"])
  }

  @Test
  func `a very long line stops after 4,096 bytes and says how much is left`() {
    let shown = String(repeating: "a", count: 4_096)
    var state = CodeState(
      Code(shown + String(repeating: "b", count: 18_204)), width: 5_000)
    #expect(state.drawn == [shown + "… 18,204 more characters"])
    #expect(state.longest == 4_120)

    state.take(Code(String(repeating: "a", count: 4_095) + "é"), width: 5_000)
    #expect(state.drawn == [String(repeating: "a", count: 4_095) + "… 1 more character"])
  }

  // MARK: - Key table

  @Test
  func `Down and Up move the rows one row`() {
    var state = CodeState(Code(source(20)), height: 5)
    #expect(state.takesFocus)
    let down = state.down()
    #expect(down)
    #expect(state.drawn.first == "line 2")
    let up = state.up()
    #expect(up)
    #expect(state.top == 0)
  }

  @Test
  func `PgDn and PgUp move by the rows in view less one`() {
    var state = CodeState(Code(source(20)), height: 5)
    let down = state.pageDown()
    #expect(down)
    #expect(state.top == 4)
    _ = state.pageDown()
    let up = state.pageUp()
    #expect(up)
    #expect(state.top == 4)
  }

  @Test
  func
    `End goes to the last full view and Home to the first line, both keeping the column`()
  {
    var state = CodeState(Code(source(20)), width: 6, height: 6)
    _ = state.right()
    let end = state.end()
    #expect(end)
    #expect(state.top == 15)
    #expect(state.sideways.offset == 1)
    let home = state.home()
    #expect(home)
    #expect(state.top == 0)
    #expect(state.sideways.offset == 1)
  }

  @Test
  func `Right and Left move the lines one column`() {
    var state = CodeState(Code("abcdefghij\nb\nc"), width: 6, height: 3)
    let right = state.right()
    #expect(right)
    #expect(state.drawn == ["bcde", ""])
    let left = state.left()
    #expect(left)
    #expect(state.drawn == ["abcd", "b"])
  }

  @Test
  func `a key with nothing further that way is not taken`() {
    var state = CodeState(Code("abcdefghij\nb\nc"), width: 9, height: 3)
    let atStart = [state.up(), state.pageUp(), state.home(), state.left()]
    #expect(atStart == [false, false, false, false])

    _ = state.end()
    for _ in 0..<3 {
      _ = state.right()
    }
    #expect(state.sideways.offset == 3)
    let atEnd = [state.down(), state.pageDown(), state.end(), state.right()]
    #expect(atEnd == [false, false, false, false])
  }

  @Test
  func `a block takes the focus only with rows or columns out of sight`() {
    let code = Code("abcdefghij\nb")
    #expect(!CodeState(code, width: 10).takesFocus)
    #expect(CodeState(code, width: 9).takesFocus)
    #expect(CodeState(code, width: 12, height: 1).takesFocus)
    #expect(!CodeState(code.longLines(.wrap), width: 9).takesFocus)
    #expect(!CodeState(code.longLines(.cut), width: 9).takesFocus)
  }

  @Test
  func `the bar takes a row under the lines while one is too long`() {
    let code = Code("abcdefghij\nb\nc")
    #expect(!CodeState(code, width: 10, height: 3).hasBar)
    let narrow = CodeState(code, width: 9, height: 3)
    #expect(narrow.hasBar)
    // Its row takes one from the lines, which then scroll too.
    #expect(narrow.visibleRows == 0..<2)
    #expect(narrow.columns == 7)
    #expect(!CodeState(code.longLines(.cut), width: 9, height: 3).hasBar)
  }

  // MARK: - Mouse table

  @Test
  func `a press on the more row shows the hidden lines and takes them away again`() {
    var state = CodeState(Code(source(9)).preview(lines: 3))
    #expect(state.drawn == ["line 1", "line 2", "line 3", "+6"])

    let shown = state.press(row: 3)
    #expect(shown == .preview(isOpen: true))
    #expect(state.rowCount == 10)
    #expect(state.drawn.last == "less")

    let hidden = state.press(row: 9)
    #expect(hidden == .preview(isOpen: false))
    #expect(state.rowCount == 4)
  }

  @Test
  func `a press on a fold opens and closes it and reports the program's fold`() {
    let fold = CodeFold(2...4, label: "body")
    var state = CodeState(Code(source(6)).folds([fold]))
    #expect(state.drawn == ["line 1", "▸ 2-4", "line 5", "line 6"])

    let opened = state.press(row: 1)
    #expect(opened == .fold(fold, isOpen: true))
    #expect(
      state.drawn == [
        "line 1", "▾ 2-4", "line 2", "line 3", "line 4", "line 5", "line 6",
      ])

    let closed = state.press(row: 1)
    #expect(closed == .fold(fold, isOpen: false))
    #expect(state.rowCount == 4)
  }

  @Test(arguments: [-1, 0, 1, 2, 9])
  func `a press on any other row does nothing`(row: Int) {
    var state = CodeState(Code("a\nb").lineNumbers([1, 5]))
    let before = state
    let event = state.press(row: row)
    #expect(event == nil)
    #expect(state == before)
  }

  @Test
  func `a press on a mark in the overview brings its line into view`() {
    let code = Code(source(31)).marks([CodeMark(line: 5), CodeMark(line: 23)])
      .overview()
    var state = CodeState(code, height: 8)
    #expect(state.marks.map { state.overviewCell(ofLine: $0.line) } == [1, 5])

    let down = state.pressOverview(cell: 5)
    #expect(down)
    #expect(state.visibleRows == 15..<23)

    let up = state.pressOverview(cell: 1)
    #expect(up)
    #expect(state.visibleRows == 4..<12)

    let again = state.pressOverview(cell: 1)
    #expect(again)
    #expect(state.top == 4)
  }

  @Test
  func `a press in the overview off a mark, or with no overview, does nothing`() {
    let code = Code(source(31)).marks([CodeMark(line: 23)])
    var state = CodeState(code.overview(), height: 8)
    let offMark = state.pressOverview(cell: 0)
    #expect(!offMark)

    state.take(code, height: 8)
    let noOverview = state.pressOverview(cell: 5)
    #expect(!noOverview)

    state.take(code.overview())
    let fullHeight = state.pressOverview(cell: 0)
    #expect(!fullHeight)
    #expect(state.top == 0)
  }

  @Test
  func `the overview brings the row that stands for a hidden line, which stays closed`() {
    let code = Code(source(40)).folds([CodeFold(20...30)])
      .marks([CodeMark(line: 25), CodeMark(line: 38)]).preview(lines: 35).overview()
    var state = CodeState(code, height: 8)

    let inFold = state.pressOverview(cell: 4)
    #expect(inFold)
    #expect(state.visibleRows == 12..<20)
    #expect(state.drawn.last == "▸ 20-30")

    let pastPreview = state.pressOverview(cell: 7)
    #expect(pastPreview)
    #expect(state.drawn.last == "+5")
    #expect(state.rowCount == 26)
  }

  @Test
  func `a top the rows stop short of gives way to a mark brought into view`() {
    let code = Code(source(31)).marks([CodeMark(line: 5)]).scrollPosition(
      line: .constant(31))
    var state = CodeState()
    state.take(code, height: 8)
    #expect(state.topNumber == 24)

    let isShown = state.reveal(numbered: 5)
    #expect(isShown)
    state.take(code, height: 4)

    #expect(state.topNumber == 5)
  }

  @Test
  func `a top the rows stop short of gives way to a fold opened above it`() throws {
    let code = Code(source(31)).folds([CodeFold(5...10)]).scrollPosition(
      line: .constant(31))
    var state = CodeState()
    state.take(code, height: 8)
    let first = try #require(state.topNumber)

    let opened = state.press(row: 4)
    #expect(opened != nil)
    #expect(state.topNumber == first)
    state.take(code, height: 4)

    #expect(state.topNumber == first)
  }

  @Test
  func `the rows of a block that scrolls move, and stop at either end`() {
    var state = CodeState(Code(source(7)))
    let fullHeight = state.down()
    #expect(!fullHeight)

    state.take(Code(source(7)), height: 5)
    let atTop = state.up()
    #expect(!atTop)
    let down = [state.down(), state.down(), state.down()]
    #expect(down == [true, true, false])
    let up = state.up()
    #expect(up)
    #expect(state.top == 1)
  }

  @Test
  func `a block at its full height moves its long lines sideways too`() {
    var state = CodeState(Code("abcdefgh"), width: 6)
    let right = [state.right(), state.right(), state.right()]
    #expect(right == [true, true, false])
    #expect(state.drawn == ["cdefgh"])
    let left = [state.left(), state.left(), state.left()]
    #expect(left == [true, true, false])
  }

  @Test
  func `wrapped lines are not moved sideways`() {
    let code = Code("abcdefgh\nb\nc")
    var state = CodeState(code, width: 6, height: 2)
    _ = state.right()

    state.take(code.longLines(.wrap), width: 6, height: 2)
    #expect(state.sideways.offset == 0)
    let moves = [state.right(), state.left()]
    #expect(moves == [false, false])
  }

  // MARK: - Reset and clamp

  @Test
  func `the preview is open as the program says, and closed at first when it does not`() {
    let code = Code(source(9)).preview(lines: 3)
    var state = CodeState()
    state.take(code, previewOpen: true)
    #expect(state.rowCount == 10)

    #expect(CodeState(code).rowCount == 4)
  }

  @Test
  func `an opened preview stays open when the source or its lines change`() {
    var state = CodeState(Code(source(9)).preview(lines: 3))
    _ = state.press(row: 3)

    state.take(Code(source(12)).preview(lines: 5))
    #expect(state.rowCount == 13)
    #expect(state.drawn.last == "less")
  }

  @Test
  func `a preview the program takes away is forgotten`() {
    let code = Code(source(9))
    var state = CodeState(code.preview(lines: 3))
    _ = state.press(row: 3)

    state.take(code)
    state.take(code.preview(lines: 3))
    #expect(state.drawn.last == "+6")
  }

  @Test
  func `a changed open from the program wins over a person's choice`() {
    let code = Code(source(6))
    let fold = CodeFold(2...4)
    var state = CodeState(code.folds([fold]))
    _ = state.press(row: 1)

    state.take(code.folds([fold.expanded(false)]))
    #expect(state.row(at: 1) == .fold(0, isOpen: false))

    state.take(code.folds([fold.expanded()]))
    #expect(state.row(at: 1) == .fold(0, isOpen: true))

    // No longer said, so what shows stays.
    state.take(code.folds([fold]))
    #expect(state.row(at: 1) == .fold(0, isOpen: true))
  }

  @Test
  func `an old fold choice sent back before the latest arrives is ignored`() {
    let code = Code(source(6))
    let fold = CodeFold(2...4)
    var state = CodeState(code.folds([fold.expanded(false)]))
    _ = state.press(row: 1)
    _ = state.press(row: 1)

    state.take(code.folds([fold.expanded()]))
    #expect(state.row(at: 1) == .fold(0, isOpen: false))
    state.take(code.folds([fold.expanded(false)]))
    #expect(state.row(at: 1) == .fold(0, isOpen: false))

    // Every echo is in, so this is the program's own.
    state.take(code.folds([fold.expanded()]))
    #expect(state.row(at: 1) == .fold(0, isOpen: true))
  }

  @Test
  func `an old preview choice sent back before the latest arrives is ignored`() {
    let code = Code(source(9)).preview(lines: 3)
    var state = CodeState()
    state.take(code, previewOpen: false)
    _ = state.press(row: 3)
    _ = state.press(row: 9)

    state.take(code, previewOpen: true)
    #expect(state.rowCount == 4)
  }

  @Test
  func `an echo after the program held the latest is followed until it settles`() {
    let code = Code(source(6))
    let fold = CodeFold(2...4)
    var state = CodeState(code.folds([fold.expanded(false)]))
    _ = state.press(row: 1)
    state.take(code.folds([fold.expanded(false)]))
    _ = state.press(row: 1)
    state.take(code.folds([fold.expanded(false)]))

    // The program now sends the first press back, and then the second.
    state.take(code.folds([fold.expanded()]))
    #expect(state.row(at: 1) == .fold(0, isOpen: true))
    state.take(code.folds([fold.expanded(false)]))
    #expect(state.row(at: 1) == .fold(0, isOpen: false))
  }

  @Test
  func `a fold with no open from the program follows one given after two presses`() {
    let code = Code(source(6))
    let fold = CodeFold(2...4)
    var state = CodeState(code.folds([fold]))
    for _ in 0..<2 {
      _ = state.press(row: 1)
      state.take(code.folds([fold]))
    }

    state.take(code.folds([fold.expanded()]))
    #expect(state.row(at: 1) == .fold(0, isOpen: true))
  }

  @Test
  func `a preview with no open from the program follows one given after two presses`() {
    let code = Code(source(9)).preview(lines: 3)
    var state = CodeState(code)
    for row in [3, 9] {
      _ = state.press(row: row)
      state.take(code)
    }
    #expect(state.rowCount == 4)

    state.take(code, previewOpen: true)
    #expect(state.rowCount == 10)
  }

  @Test
  func `a fold keeps a person's choice while the program keeps it and its lines`() {
    var state = CodeState(Code(source(4)).folds([CodeFold(2...5)]))
    _ = state.press(row: 1)

    state.take(Code(source(9)).folds([CodeFold(2...5)]))
    #expect(state.row(at: 1) == .fold(0, isOpen: true))

    state.take(Code(source(9)))
    state.take(Code(source(9)).folds([CodeFold(2...5)]))
    #expect(state.row(at: 1) == .fold(0, isOpen: false))
  }

  @Test
  func `opened folds move with their lines and no fold takes another's choice`() {
    let lines = ["a", "b", "c", "d", "e", "f", "g"]
    var state = CodeState(
      Code(lines.joined(separator: "\n"))
        .folds([CodeFold(2...3), CodeFold(5...6)]))
    _ = state.press(row: 3)

    let added = (["x", "y", "z"] + lines).joined(separator: "\n")
    state.take(
      Code(added).folds([CodeFold(5...6), CodeFold(8...9)]))
    #expect(state.drawn == ["x", "y", "z", "a", "▸ 5-6", "d", "▾ 8-9", "e", "f", "g"])

    state.take(
      Code(lines.joined(separator: "\n"))
        .folds([CodeFold(2...3), CodeFold(5...6)]))
    #expect(state.drawn == ["a", "▸ 2-3", "d", "▾ 5-6", "e", "f", "g"])
  }

  @Test
  func `an opened fold stays open while nothing up to its first line changes`() {
    let folds = [CodeFold(2...3), CodeFold(5...6)]
    var state = CodeState(Code("a\nb\nc\nd\ne\nf\ng").folds(folds))
    _ = state.press(row: 1)

    state.take(Code("a\nb\nC\nd\ne\nf\ng").folds(folds))
    #expect(state.drawn == ["a", "▾ 2-3", "b", "C", "d", "▸ 5-6", "g"])

    // The first line of the second changes, so it starts as the program says.
    state.take(
      Code("a\nb\nC\nd\nE\nf\ng").folds([folds[0], folds[1].expanded()]))
    #expect(state.drawn == ["a", "▾ 2-3", "b", "C", "d", "▾ 5-6", "E", "f", "g"])
  }

  @Test
  func `an opened fold stays open while the last line in it grows`() {
    let fold = CodeFold(2...4)
    var state = CodeState(Code("a\nb\nc\nd").folds([fold]))
    _ = state.press(row: 1)

    state.take(Code("a\nb\nc\nd e").folds([fold]))
    #expect(state.drawn == ["a", "▾ 2-4", "b", "c", "d e"])
  }

  @Test
  func `a fold from a number no line has stays open when the source changes`() {
    let fold = CodeFold(0...2)
    var state = CodeState(Code("a\nb\nc").folds([fold]))
    _ = state.press(row: 0)

    state.take(Code("a\nb\nc\nd").folds([fold]))
    #expect(state.drawn == ["▾ 1-2", "a", "b", "c", "d"])
  }

  @Test
  func `an opened fold stays open when new numbers move it`() {
    let code = Code("a\nb\nc").lineNumbers()
    var state = CodeState(code.folds([CodeFold(2...3)]))
    _ = state.press(row: 1)

    state.take(code.lineNumbers([7, 8, 9]).folds([CodeFold(8...9)]))
    #expect(state.drawn == ["a", "▾ 8-9", "b", "c"])
  }

  @Test
  func `content that shrinks under the offsets pulls them back`() {
    var state = CodeState(Code(source(20) + " and more"), width: 6, height: 6)
    _ = state.end()
    for _ in 0..<20 {
      _ = state.right()
    }
    #expect(state.sideways.offset == 12)

    state.take(Code(source(8)), width: 6, height: 6)
    #expect(state.top == 3)
    #expect(state.sideways.offset == 2)

    state.take(Code("ab"), width: 6, height: 6)
    #expect(state.top == 0)
    #expect(state.sideways.offset == 0)
  }

  @Test
  func `a taller block holds the first row to the last full view`() {
    var state = CodeState(Code(source(20)), height: 5)
    _ = state.end()

    state.take(Code(source(20)), height: 10)
    #expect(state.top == 10)

    state.take(Code(source(20)), height: nil)
    #expect(state.top == 0)
  }

  // MARK: - New layouts and sources

  @Test
  func `turning wrap on keeps the first line in view`() {
    let code = Code(
      (1...60).map { "row \($0) of a long line" }.joined(separator: "\n"))
    var state = CodeState(code, width: 10, height: 5)
    for _ in 0..<50 {
      _ = state.down()
    }

    state.take(code.longLines(.wrap), width: 10, height: 5)
    #expect(state.row(at: state.top) == .line(50, part: 0))
  }

  @Test
  func `a new width under wrap breaks the lines again and keeps the line and its row`() {
    let code = Code(
      Array(repeating: "aaaa bbbb cccc dddd", count: 20).joined(separator: "\n")
    ).longLines(.wrap)
    var state = CodeState(code, width: 12, height: 5)
    for _ in 0..<60 where state.row(at: state.top) != .line(5, part: 1) {
      _ = state.down()
    }
    #expect(state.row(at: state.top) == .line(5, part: 1))

    state.take(code, width: 14, height: 5)
    #expect(state.columns == 12)
    #expect(state.row(at: state.top) == .line(5, part: 1))
    #expect(state.drawn.prefix(2) == ["  cccc dddd", "aaaa bbbb "])
  }

  @Test
  func `a fold the program opens above the view does not move it`() {
    let code = Code(source(20))
    let fold = CodeFold(2...5)
    var state = CodeState(code.folds([fold]), height: 5)
    for _ in 0..<6 {
      _ = state.down()
    }
    #expect(state.drawn.first == "line 10")

    state.take(code.folds([fold.expanded()]), height: 5)
    #expect(state.drawn.first == "line 10")
  }

  @Test
  func `a new source under wrap with as many lines is wrapped again`() {
    var state = CodeState(Code("abcdefgh\nx").longLines(.wrap), width: 4)
    #expect(state.drawn == ["abcd", "efgh", "x"])

    state.take(Code("ijklmnopqr\nx").longLines(.wrap), width: 4)
    #expect(state.drawn == ["ijkl", "mnop", "qr", "x"])

    state.take(Code("ijklmnopqr\nx").longLines(.wrap), width: 5)
    #expect(state.drawn == ["ijklm", " nopq", " r", "x"])
  }

  @Test
  func `a new tab width under wrap breaks the lines again`() {
    // The line is too long at both tab widths, so its rows are kept for the same width.
    let code = Code("a\tb\tc\td\te\tf").longLines(.wrap)
    var state = CodeState(code, tabWidth: 2, width: 6)
    let narrow = state.rowCount

    state.take(code, tabWidth: 8, width: 6)
    let fresh = CodeState(code, tabWidth: 8, width: 6)
    #expect(state.drawn == fresh.drawn)
    #expect(fresh.rowCount > narrow)
  }

  @Test
  func `a very long line replaced by a short one is shown whole`() {
    var state = CodeState(Code(String(repeating: "a", count: 5_000)), width: 20)
    state.take(Code("short"), width: 20)
    #expect(state.drawn == ["short"])
    #expect(state.longest == 5)
  }

  @Test
  func `new numbers for the same source are read`() {
    let code = Code("a\nb").lineNumbers()
    var state = CodeState(code.lineNumbers([1, 2]))
    #expect(state.drawn == ["a", "b"])

    state.take(code.lineNumbers([1, 9]))
    #expect(state.drawn == ["a", "…", "b"])
    #expect(state.number(of: 1) == 9)
  }

  @Test
  func `a new source keeps the first row, not the line that was on it`() {
    var state = CodeState(Code(source(20)), height: 5)
    for _ in 0..<5 {
      _ = state.down()
    }

    state.take(Code("x\ny\n" + source(20)), height: 5)
    #expect(state.top == 5)
    #expect(state.drawn.first == "line 4")
  }

  @Test
  func `an open fold's own row first in view stays first in a new layout`() {
    let folds = [CodeFold(2...3), CodeFold(8...10)]
    var state = CodeState(
      Code(source(20)).folds([folds[0], folds[1].expanded()]), height: 5)
    for _ in 0..<6 {
      _ = state.down()
    }
    #expect(state.drawn.first == "▾ 8-10")

    state.take(
      Code(source(20)).folds([folds[0].expanded(), folds[1].expanded()]), height: 5)
    #expect(state.drawn.first == "▾ 8-10")
  }

  @Test(arguments: [
    (CodeFold(5...9), ["line 1", "line 2", "line 3", "+6"]),
    (CodeFold(2...8), ["line 1", "▸ 2-8", "+1"]),
  ])
  func `the preview keeps its row while lines past it can be shown`(
    fold: CodeFold, drawn: [String]
  ) {
    let state = CodeState(Code(source(9)).folds([fold]).preview(lines: 3))
    #expect(state.drawn == drawn)
  }

  @Test
  func `lines a size query wrapped are not wrapped again when placed at that width`() {
    let lines = Array(repeating: "aaaa bbbb cccc", count: 100)
    let code = Code(lines.joined(separator: "\n")).longLines(.wrap)
    var state = CodeState(code, width: 40)
    _ = state.size(of: code, width: 10)
    #expect(state.linesLaid == 200)

    state.take(code, width: 10)
    #expect(state.linesLaid == 200)
  }

  // MARK: - Wrapping and measuring

  @Test(arguments: [",", "}"])
  func `a line breaks after a comma and a closing brace`(mark: String) {
    let state = CodeState(Code("ab\(mark)cdefgh").longLines(.wrap), width: 6)
    #expect(state.drawn == ["ab\(mark)", "  cdef", "  gh"])
  }

  @Test
  func `a line breaks after a tab`() {
    let state = CodeState(Code("ab\tcdefg").longLines(.wrap), width: 6)
    #expect(state.drawn == ["ab  ", "  cdef", "  g"])
  }

  @Test
  func `a leading tab is the indent the rows that go on are set from`() {
    let state = CodeState(Code("\tabcdefgh").longLines(.wrap), width: 8)
    #expect(state.drawn == ["  abcdef", "    gh"])
  }

  @Test
  func `a line of exactly 4,096 bytes is shown whole`() {
    let line = String(repeating: "a", count: 4_096)
    let state = CodeState(Code(line), width: 5_000)
    #expect(state.drawn == [line])
    #expect(state.longest == 4_096)
  }

  @Test(arguments: [("a\u{1}b\u{7F}c", "abc"), ("é\u{1}b\u{7F}", "éb")])
  func `a control character takes no cell and is not drawn`(line: String, shown: String) {
    var state = CodeState(Code(line))
    #expect(state.longest == shown.count)
    #expect(state.drawn == [shown])
    var glyphs = 0
    state.forEachGlyph(inRow: 0) { _ in glyphs += 1 }
    #expect(glyphs == shown.count)

    state.take(Code(line).longLines(.wrap), width: shown.count)
    #expect(state.drawn == [shown])
  }

  // MARK: - Numbers, marks and the gutter

  @Test
  func `the numbering given last is the one used`() {
    #expect(CodeState(Code("a").lineNumbers([9]).lineNumbers(from: 5)).number(of: 0) == 5)
    #expect(CodeState(Code("a").lineNumbers(from: 5).lineNumbers([9])).number(of: 0) == 9)
  }

  @Test
  func `numbers that repeat are not used`() {
    let state = CodeState(Code("a\nb").lineNumbers([3, 3]))
    #expect(state.number(of: 0) == 1)
    #expect(state.number(of: 1) == 2)
  }

  @Test
  func `an excerpt has its jump rows without numbers too`() {
    #expect(
      CodeState(Code("a\nb").lineNumbers([1, 5]).lineNumbers(false)).drawn == [
        "a", "…", "b",
      ])
  }

  @Test
  func `a mark whose number falls in a jump marks no line`() {
    let state = CodeState(
      Code("a\nb").lineNumbers([1, 5]).marks([CodeMark(line: 3)]))
    #expect(state.marks.isEmpty)
  }

  @Test
  func `the gutter is as wide as the widest number the preview lets show`() {
    var state = CodeState(Code(source(9)).lineNumbers(from: 8).preview(lines: 2))
    #expect(state.gutter == 4)

    _ = state.press(row: 2)
    #expect(state.gutter == 5)
  }

  @Test
  func `a negative start widens the gutter by its sign`() {
    #expect(CodeState(Code("a\nb").lineNumbers(from: -10)).gutter == 6)
  }

  @Test
  func `every mark of a line is told, in the program's order`() {
    let marks = [
      CodeMark(line: 2, ranges: [0..<1]), CodeMark(line: 1), CodeMark(line: 2),
    ]
    let state = CodeState(Code(source(3)).marks(marks))
    #expect(state.marks(onLine: 1).map(\.mark) == [marks[0], marks[2]])
    #expect(state.marks(onLine: 2).isEmpty)
  }

  @Test
  func `a fold's row is named by the program's place for it`() {
    let state = CodeState(
      Code(source(6)).folds([CodeFold(4...5), CodeFold(1...2)]))
    #expect(state.row(at: 0) == .fold(1, isOpen: false))
    #expect(state.row(at: 2) == .fold(0, isOpen: false))
  }

  @Test
  func `the preview has no row while a closed fold holds every line past it`() {
    var state = CodeState(
      Code(source(9)).folds([CodeFold(2...9)]).preview(lines: 3))
    #expect(state.drawn == ["line 1", "▸ 2-9"])

    _ = state.press(row: 1)
    #expect(state.drawn == ["line 1", "▾ 2-9", "line 2", "line 3", "+6"])
  }

  // MARK: - Keys and overview, more

  @Test
  func `PgDn moves one row in a view of one row`() {
    var state = CodeState(Code(source(3)), height: 1)
    let down = state.pageDown()
    #expect(down)
    #expect(state.top == 1)
  }

  @Test
  func `a press on an overview cell with two marks brings the first`() {
    let code = Code(source(80)).marks([CodeMark(line: 35), CodeMark(line: 31)])
      .overview()
    var state = CodeState(code, height: 8)
    #expect(state.marks.map { state.overviewCell(ofLine: $0.line) } == [3, 3])

    _ = state.pressOverview(cell: 3)
    #expect(state.visibleRows == 23..<31)
  }

  @Test
  func `the overview brings every row of a wrapped line`() {
    var lines = Array(repeating: "x", count: 40)
    lines[20] = "aaaa bbbb cccc"
    let code = Code(lines.joined(separator: "\n")).marks([CodeMark(line: 21)])
      .overview().longLines(.wrap)
    var state = CodeState(code, width: 10, height: 5)

    _ = state.pressOverview(cell: state.overviewCell(ofLine: 20))
    #expect(state.visibleRows == 18..<23)
    #expect(state.row(at: 20) == .line(20, part: 0))
    #expect(state.row(at: 22) == .line(20, part: 2))
  }

  @Test
  func `a marked line taller than the view comes in at its first row`() {
    var lines = Array(repeating: "x", count: 40)
    lines[20] = "aaaa bbbb cccc"
    let code = Code(lines.joined(separator: "\n")).marks([CodeMark(line: 21)])
      .overview().longLines(.wrap)
    var state = CodeState(code, width: 10, height: 2)

    _ = state.pressOverview(cell: state.overviewCell(ofLine: 20))
    #expect(state.row(at: state.top) == .line(20, part: 0))
  }

  @Test
  func `wrapping goes on in a block with no room beside its scroll mark`() {
    var state = CodeState(Code("abcdef").longLines(.wrap), width: 2, height: 2)
    #expect(state.takesFocus)
    #expect(state.columns == 1)
    #expect(state.rowCount == 6)

    _ = state.end()
    #expect(state.drawn == ["e", "f"])
  }

  @Test
  func `a block with no height for a row keeps its place`() {
    let code = Code(source(20))
    var state = CodeState(code, height: 5)
    for _ in 0..<5 {
      _ = state.down()
    }

    state.take(code, height: 0)
    state.take(code, height: 5)
    #expect(state.top == 5)
  }

  // MARK: - Size

  @Test
  func `the size is the gutter and longest line by every row, in no more than asked`() {
    let code = Code("abc\nabcdefgh").lineNumbers().path("a.py")
    var state = CodeState()
    #expect(
      state.size(of: code, width: nil)
        == TerminalSize(columns: 12, rows: 3))
    #expect(
      state.size(of: code, width: 10)
        == TerminalSize(columns: 10, rows: 4))
    #expect(
      state.size(of: code.longLines(.wrap), width: 10)
        == TerminalSize(columns: 10, rows: 4))
  }

  @Test(arguments: [false, true])
  func `asking a size leaves the view where it is`(wraps: Bool) {
    let code = Code(source(100)).longLines(wraps ? .wrap : .scroll)
    var state = CodeState(code, height: 10)
    for _ in 0..<90 {
      _ = state.down()
    }
    let before = state.drawn

    _ = state.size(of: code, width: 30)
    _ = state.size(of: code, width: 5)
    _ = state.size(of: Code("other"), width: nil)
    #expect(state.top == 90)
    #expect(state.columns == 38)
    #expect(state.drawn == before)
  }

  // MARK: - Work

  @Test
  func `a press or a new height under wrap wraps no line again`() {
    let lines = Array(repeating: "aaaa bbbb cccc dddd eeee", count: 200)
    let code = Code(lines.joined(separator: "\n")).longLines(.wrap)
      .folds([CodeFold(1...10)])
    var state = CodeState(code, width: 12, height: 20)
    // Read once to measure it, then once to wrap it to each width, with the scroll mark
    // and without, but for the ten the fold holds.
    #expect(state.linesLaid == 200 + 2 * 190)

    _ = state.press(row: 0)
    #expect(state.linesLaid == 200 + 2 * 200)

    _ = state.press(row: 0)
    _ = state.press(row: 0)
    state.take(code, width: 12, height: 10)
    state.take(code, width: 20, height: 10)
    let narrowed = state.linesLaid
    state.take(code, width: 12, height: 10)
    #expect(state.linesLaid == narrowed)
  }

  @Test
  func `what a size query reads is not read again`() {
    let lines = Array(repeating: "aaaa bbbb cccc", count: 100)
    let code = Code(lines.joined(separator: "\n")).longLines(.wrap)
    var state = CodeState()
    _ = state.size(of: code, width: 10)
    #expect(state.linesLaid == 200)

    _ = state.size(of: code, width: 10)
    state.take(code, width: 10)
    #expect(state.linesLaid == 200)
  }

  @Test
  func `a size query for a new source is read once`() {
    var state = CodeState(Code("a"))
    let code = Code(source(100))
    _ = state.size(of: code, width: 10)
    state.take(code)
    #expect(state.linesLaid == 101)
  }

  @Test(arguments: [false, true])
  func `a key press lays no rows again, to measure the block or to place it`(
    wraps: Bool
  ) {
    let lines = Array(repeating: "aaaa bbbb cccc dddd eeee", count: 50)
    let code = Code(lines.joined(separator: "\n")).longLines(wraps ? .wrap : .scroll)
    var state = CodeState(code, width: 12, height: 20)
    let laid = state.layouts

    let keys: [(inout CodeState) -> Bool] = [{ $0.down() }, { $0.end() }, { $0.up() }]
    for key in keys {
      #expect(key(&state))
      for width in [nil, 0, 12] {
        _ = state.size(of: code, width: width, height: 20)
      }
      state.take(code, width: 12, height: 20)
    }

    #expect(state.layouts == laid)
  }

  @Test(arguments: [false, true])
  func `a key press in 100,000 lines reads no line again`(wraps: Bool) {
    let code = Code(source(100_000)).lineNumbers().longLines(wraps ? .wrap : .scroll)
    var state = CodeState(code, height: 20)
    #expect(state.rowCount == 100_000)
    let laid = state.linesLaid
    #expect(laid >= 100_000)

    let keys: [(inout CodeState) -> Bool] = [
      { $0.down() }, { $0.pageDown() }, { $0.end() }, { $0.up() }, { $0.pageUp() },
      { $0.home() }, { $0.right() }, { $0.left() },
    ]
    for key in keys {
      _ = key(&state)
      state.take(code, height: 20)
    }
    #expect(state.linesLaid == laid)
    #expect(state.drawn.first == "line 1")
  }

  @Test
  func `a fold in 100,000 unwrapped lines opens without reading a line`() {
    var state = CodeState(
      Code(source(100_000)).folds([CodeFold(2...99_999)]), height: 20)
    #expect(state.rowCount == 3)
    let laid = state.linesLaid

    _ = state.press(row: 1)
    #expect(state.rowCount == 100_001)
    #expect(state.linesLaid == laid)
  }
}
