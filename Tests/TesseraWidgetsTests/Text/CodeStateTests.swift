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
    previewOpen: Bool? = nil,  // swiftlint:disable:this discouraged_optional_boolean
    followsOpen: Bool = true
  ) {
    reconcile(
      with: code, tabWidth: tabWidth, width: width, height: height,
      previewOpen: previewOpen, followsOpen: followsOpen)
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

    state.take(Code("").numbers())
    #expect(state.drawn == [""])
    #expect(state.number(of: 0) == 1)
    #expect(state.gutter == 4)

    state.take(Code("").numbers().start(17))
    #expect(state.number(of: 0) == 17)
    #expect(state.gutter == 5)
  }

  @Test
  func `one line is one row, and a header takes a row of the height`() {
    var state = CodeState(Code("x").path("a.py"), height: 2)
    #expect(state.drawn == ["x"])
    #expect(state.viewport == 1)
    #expect(!state.takesFocus)

    state.take(Code("x").path("a.py"), height: 1)
    #expect(state.viewport == 0)
    #expect(!state.takesFocus)
    let moved = state.down()
    #expect(!moved)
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
    let code = Code("a\nb\nc\nd\ne").numbers().nums([3, 4, 17, 21, 22])
    var state = CodeState(code)
    #expect(state.drawn == ["a", "b", "…", "c", "…", "d", "e"])

    state.take(code.folds([CodeFold(from: 4, to: 21)]))
    #expect(state.drawn == ["a", "▸ 4-21", "e"])

    state.take(code.folds([CodeFold(from: 17, to: 17)]))
    #expect(state.drawn == ["a", "b", "…", "▸ 17-17", "…", "d", "e"])
  }

  @Test(arguments: [[1, 2], [3, 2, 4]])
  func `numbers of the wrong count or out of order are not used`(nums: [Int]) {
    let state = CodeState(Code("a\nb\nc").numbers().nums(nums).start(7))
    #expect(state.number(of: 0) == 7)
    #expect(state.drawn == ["a", "b", "c"])
  }

  @Test
  func `a fold past the end ends with the source, and one wholly past it has no row`() {
    var state = CodeState(
      Code(source(4)).folds([CodeFold(from: 3, to: 99), CodeFold(from: 7, to: 9)]))
    #expect(state.drawn == ["line 1", "line 2", "▸ 3-4"])

    state.take(
      Code(source(4)).folds([CodeFold(from: -3, to: 1), CodeFold(from: 3, to: 2)]))
    #expect(state.drawn == ["▸ 1-1", "line 2", "line 3", "line 4"])
  }

  @Test
  func `of overlapping folds the first is drawn, the longer from one line`() {
    let folds = [
      CodeFold(from: 4, to: 6), CodeFold(from: 2, to: 3), CodeFold(from: 6, to: 7),
      CodeFold(from: 2, to: 5),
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
    var state = CodeState(Code(source(6)).folds([CodeFold(from: 2, to: 4)]).marks(marks))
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
        height: nil, followsOpen: true)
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
      Code(text).numbers().start(19).marks([CodeMark(line: 21)]).wrap())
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
      CodeState(Code("abcdefghij").wrap(), width: 4).drawn == ["abcd", "efgh", "ij"])
    #expect(CodeState(Code("abcdefghij").wrap(), width: 8).drawn == ["abcdefgh", "  ij"])
    #expect(
      CodeState(Code("    abcdefgh").wrap(), width: 8).drawn == ["    abcd", "    efgh"])
  }

  @Test
  func `a deep indent leaves four cells to the rows that go on`() {
    let state = CodeState(Code("          abcdefgh").wrap(), width: 12)
    #expect(state.drawn == ["          ab", "        cdef", "        gh"])
  }

  @Test
  func `blanks that do not fit stay on the row they follow`() {
    #expect(CodeState(Code("abcd    ef").wrap(), width: 4).drawn == ["abcd", "ef"])
    #expect(CodeState(Code("abcd    ").wrap(), width: 4).rowCount == 1)
  }

  @Test
  func `a block that scrolls wraps two cells narrower, for its scroll mark`() {
    let code = Code("abcdefghij\nx\ny").wrap()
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
      _ = state.wheelRight()
    }
    #expect(state.sideways == 3)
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

    _ = state.wheelRight()
    _ = state.wheelRight()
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
    let state = CodeState(Code("abcdef ghi\tk").wrap(), tabWidth: 4, width: 8)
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
    var state = CodeState(Code(source(20)), width: 6, height: 5)
    _ = state.right()
    let end = state.end()
    #expect(end)
    #expect(state.top == 15)
    #expect(state.sideways == 1)
    let home = state.home()
    #expect(home)
    #expect(state.top == 0)
    #expect(state.sideways == 1)
  }

  @Test
  func `Right and Left move the lines one column`() {
    var state = CodeState(Code("abcdefghij\nb\nc"), width: 6, height: 2)
    let right = state.right()
    #expect(right)
    #expect(state.drawn == ["bcde", ""])
    let left = state.left()
    #expect(left)
    #expect(state.drawn == ["abcd", "b"])
  }

  @Test
  func `a key with nothing further that way is not taken`() {
    var state = CodeState(Code("abcdefghij\nb\nc"), width: 9, height: 2)
    let atStart = [state.up(), state.pageUp(), state.home(), state.left()]
    #expect(atStart == [false, false, false, false])

    _ = state.end()
    for _ in 0..<3 {
      _ = state.right()
    }
    #expect(state.sideways == 3)
    let atEnd = [state.down(), state.pageDown(), state.end(), state.right()]
    #expect(atEnd == [false, false, false, false])
  }

  @Test
  func `a block with room for every row takes no focus and none of its keys`() {
    var state = CodeState(Code("abcdefghij\nb"), width: 6)
    #expect(!state.takesFocus)
    let keys = [state.down(), state.end(), state.pageDown(), state.right()]
    #expect(keys == [false, false, false, false])
    #expect(state.sideways == 0)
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
    let fold = CodeFold(from: 2, to: 4, label: "body")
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
    var state = CodeState(Code("a\nb").numbers().nums([1, 5]))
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
    let code = Code(source(40)).folds([CodeFold(from: 20, to: 30)])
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
  func `the wheel moves the rows of a block that scrolls, and gives up at either end`() {
    var state = CodeState(Code(source(7)))
    let fullHeight = state.wheelDown()
    #expect(!fullHeight)

    state.take(Code(source(7)), height: 5)
    let atTop = state.wheelUp()
    #expect(!atTop)
    let down = [state.wheelDown(), state.wheelDown(), state.wheelDown()]
    #expect(down == [true, true, false])
    let up = state.wheelUp()
    #expect(up)
    #expect(state.top == 1)
  }

  @Test
  func `a turned wheel moves the lines of a block at its full height too`() {
    var state = CodeState(Code("abcdefgh"), width: 6)
    let right = [state.wheelRight(), state.wheelRight(), state.wheelRight()]
    #expect(right == [true, true, false])
    #expect(state.drawn == ["cdefgh"])
    let left = [state.wheelLeft(), state.wheelLeft(), state.wheelLeft()]
    #expect(left == [true, true, false])
  }

  @Test
  func `wrapped lines are not moved sideways`() {
    let code = Code("abcdefgh\nb\nc")
    var state = CodeState(code, width: 6, height: 2)
    _ = state.right()

    state.take(code.wrap(), width: 6, height: 2)
    #expect(state.sideways == 0)
    let moves = [state.right(), state.wheelRight(), state.wheelLeft()]
    #expect(moves == [false, false, false])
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
    let fold = CodeFold(from: 2, to: 4)
    var state = CodeState(code.folds([fold]))
    _ = state.press(row: 1)

    state.take(code.folds([fold.open(false)]))
    #expect(state.row(at: 1) == .fold(0, isOpen: false))

    state.take(code.folds([fold.open()]))
    #expect(state.row(at: 1) == .fold(0, isOpen: true))

    // No longer said, so what shows stays.
    state.take(code.folds([fold]))
    #expect(state.row(at: 1) == .fold(0, isOpen: true))
  }

  @Test
  func `an earlier choice of a fold sent back late does not undo a later one`() {
    let code = Code(source(6))
    let fold = CodeFold(from: 2, to: 4)
    var state = CodeState(code.folds([fold.open(false)]))
    _ = state.press(row: 1)
    _ = state.press(row: 1)

    state.take(code.folds([fold.open()]))
    #expect(state.row(at: 1) == .fold(0, isOpen: false))
    state.take(code.folds([fold.open(false)]))
    #expect(state.row(at: 1) == .fold(0, isOpen: false))

    // Every echo is in, so this is the program's own.
    state.take(code.folds([fold.open()]))
    #expect(state.row(at: 1) == .fold(0, isOpen: true))
  }

  @Test
  func `an earlier choice of the preview sent back late does not undo a later one`() {
    let code = Code(source(9)).preview(lines: 3)
    var state = CodeState()
    state.take(code, previewOpen: false)
    _ = state.press(row: 3)
    _ = state.press(row: 9)

    state.take(code, previewOpen: true)
    #expect(state.rowCount == 4)
  }

  @Test
  func `once the program holds the latest choice no echo is waited for`() {
    let code = Code(source(6))
    let fold = CodeFold(from: 2, to: 4)
    var state = CodeState(code.folds([fold.open(false)]))
    _ = state.press(row: 1)
    _ = state.press(row: 1)

    state.take(code.folds([fold.open(false)]))
    state.take(code.folds([fold.open()]))
    #expect(state.row(at: 1) == .fold(0, isOpen: true))
  }

  @Test
  func `open counts only at first when the program's changes are not followed`() {
    let code = Code(source(9)).preview(lines: 8)
    let fold = CodeFold(from: 2, to: 4)
    var state = CodeState()
    state.take(code.folds([fold.open()]), previewOpen: true, followsOpen: false)
    #expect(state.row(at: 1) == .fold(0, isOpen: true))
    #expect(state.drawn.last == "less")

    state.take(code.folds([fold.open(false)]), previewOpen: false, followsOpen: false)
    #expect(state.row(at: 1) == .fold(0, isOpen: true))
    #expect(state.drawn.last == "less")
  }

  @Test
  func `a fold keeps a person's choice while the program keeps a fold from its line`() {
    var state = CodeState(Code(source(6)).folds([CodeFold(from: 2, to: 4)]))
    _ = state.press(row: 1)

    state.take(Code(source(9)).folds([CodeFold(from: 2, to: 5)]))
    #expect(state.row(at: 1) == .fold(0, isOpen: true))

    // A source too short for the fold hides it, and the program still has it.
    state.take(Code(source(1)).folds([CodeFold(from: 2, to: 5)]))
    state.take(Code(source(9)).folds([CodeFold(from: 2, to: 5)]))
    #expect(state.row(at: 1) == .fold(0, isOpen: true))

    state.take(Code(source(9)))
    state.take(Code(source(9)).folds([CodeFold(from: 2, to: 5)]))
    #expect(state.row(at: 1) == .fold(0, isOpen: false))
  }

  @Test
  func `content that shrinks under the offsets pulls them back`() {
    var state = CodeState(Code(source(20) + " and more"), width: 6, height: 5)
    _ = state.end()
    for _ in 0..<20 {
      _ = state.right()
    }
    #expect(state.sideways == 12)

    state.take(Code(source(8)), width: 6, height: 5)
    #expect(state.top == 3)
    #expect(state.sideways == 2)

    state.take(Code("ab"), width: 6, height: 5)
    #expect(state.top == 0)
    #expect(state.sideways == 0)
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

  // MARK: - Work

  @Test(arguments: [false, true])
  func `a key press in 100,000 lines reads no line again`(wraps: Bool) {
    let code = Code(source(100_000)).numbers().wrap(wraps)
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
      Code(source(100_000)).folds([CodeFold(from: 2, to: 99_999)]), height: 20)
    #expect(state.rowCount == 3)
    let laid = state.linesLaid

    _ = state.press(row: 1)
    #expect(state.rowCount == 100_001)
    #expect(state.linesLaid == laid)
  }
}
