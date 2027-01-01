import Observation
import Synchronization
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

@MainActor private let failing = DrawFile.excerpt(17...25)

/// The whole file in less height than it has rows, from line 17, line 5 marked too.
@MainActor
private func wholeFile() -> Code {
  Code(DrawFile.source(Array(1...DrawFile.lines.count)))
    .language("py")
    .lineNumbers()
    .marks([CodeMark(line: 5, tone: .warning), CodeMark(line: 23, tone: .error)])
    .scrollPosition(line: .constant(17))
}

/// A program of one wide block, with the keys it was handed.
@MainActor
private final class KeyProgram: @MainActor Application {
  private(set) var keys: [KeyCode] = []

  var body: some View { failing }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event {
      keys.append(key.code)
    }
  }
}

/// The scroll mark's column of `code` as the page draws it: 40x9, with eight rows for its lines.
@MainActor
private func scrollColumn(
  _ code: Code, in environment: EnvironmentValues = EnvironmentValues(),
  isFocused: Bool = false
) -> [RowRun] {
  var state = CodeState()
  state.reconcile(with: code, width: 40, height: 9)
  return CodeDrawing(state: state, environment: environment)
    .scrollMark(isFocused: isFocused)
}

/// The rows built, told of on the task that draws.
private final class Count: @unchecked Sendable {
  var value = 0
}

private let thirty = (1...30).map { "line \($0)" }.joined(separator: "\n")

/// A turn of the wheel over a line of a block.
private func wheel(_ direction: MouseScrollDirection) -> InputEvent {
  .mouse(
    MouseEvent(kind: .scroll(direction), position: TerminalPosition(column: 8, row: 1)))
}

/// The end of a click of the left button.
private func release(column: Int, row: Int) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: .release(.left), position: TerminalPosition(column: column, row: row)))
}

/// A code block in a graph, driven event by event.
@MainActor
private final class Session {
  let graph: ViewGraph
  private let size: TerminalSize

  /// How far the lines are moved to the left.
  var sideways: DescriptionValue? {
    node?.viewState["sideways"]
  }

  /// The number of the first line in view.
  var top: DescriptionValue? {
    node?.viewState["top"]
  }

  var screen: [String] {
    (0..<size.rows).map { row in
      cells(ofRow: row).map { "\($0.content)" }.joined()
    }
  }

  private var node: NodeDiagnostics? {
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "code" }
  }

  init(columns: Int = 40, rows: Int = 12, _ root: @escaping @MainActor () -> some View) {
    size = TerminalSize(columns: columns, rows: rows)
    graph = ViewGraph(root: root, size: size)
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ event: InputEvent) -> EventDisposition {
    let disposition = graph.dispatch(event)
    graph.layoutIfNeeded()
    return disposition
  }

  /// Follows a change of what the program holds.
  func update() {
    graph.update()
    graph.layoutIfNeeded()
  }

  /// The cells of the first `row` of the screen.
  func cells(ofRow row: Int) -> [Cell] {
    var buffer = Buffer(size: size)
    var cursorPosition: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { bufferStorage in
      withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
        graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
      }
    }
    return (0..<size.columns).map { buffer[row, $0] }
  }
}

/// What a program holds and hears.
@MainActor
@Observable
private final class Program {
  var code = failing
  var columns = 40
  var folds: [String] = []
  var highlighter = CountingHighlighter()
  var rows = 8
  var top = 1
  var writes = 0
}

/// A highlighter that counts what it is asked.
private struct CountingHighlighter: SyntaxHighlighter {
  final class Count: Sendable {
    let asked = Mutex(0)
  }

  let count = Count()

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.count === rhs.count
  }

  func tokens(for source: String, language: String) -> [SyntaxToken] {
    count.asked.withLock { $0 += 1 }
    return []
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Code kind` {
  @Test
  func `a file of thousands of lines in a scroll view builds only the rows in sight`() {
    let count = Count()
    let counted: @Sendable () -> Void = { count.value += 1 }
    let source = (1...5_000).map { "line_\($0) = \($0)" }.joined(separator: "\n")

    let text = CodeDrawing.$onRow.withValue(counted) {
      drawnText(ScrollView { Code(source).language("py") }, columns: 40, rows: 10)
    }

    #expect(count.value == 10)
    #expect(text.contains("line_1 = 1"))
  }

  @Test
  func `beside its overview marks the thumb is secondary, and accent without them`() {
    let roles = EnvironmentValues().styleRoles
    // Line 5 is above the lines in view, and line 23 in them.
    let plain = scrollColumn(wholeFile())
    let marked = scrollColumn(wholeFile().overview())

    #expect(plain[4] == RowRun(text: "█", style: roles[.accent]))
    #expect(plain[5] == plain[4])
    #expect(marked[4] == RowRun(text: "█", style: roles[.secondary]))
    #expect(marked[1] == RowRun(text: "▐", style: roles[.warning]))
    #expect(marked[5] == RowRun(text: "▐", style: roles[.error]))
    #expect(scrollColumn(wholeFile().overview(), isFocused: true)[4] == marked[4])
    #expect(scrollColumn(wholeFile().marks([]).overview())[4] == plain[4])
  }

  @Test
  func `a mark differs from a thumb drawn as the same half block`() {
    var environment = EnvironmentValues()
    environment.scrollIndicatorStyle = .outer
    let column = scrollColumn(wholeFile().overview(), in: environment)

    #expect(column[4].text == "▐")
    #expect(column[5].text == "▌")
  }

  @Test
  func `right and l move a wide line a column, left and h move it back`() {
    let session = Session { failing }

    #expect(session.send(listKey(.right)) == .handled)
    #expect(session.send(listKey("l")) == .handled)
    #expect(session.sideways == .integer(2))
    #expect(session.send(listKey(.left)) == .handled)
    #expect(session.send(listKey("h")) == .handled)
    #expect(session.sideways == .integer(0))
  }

  @Test(arguments: [
    (back: KeyCode.left, on: KeyCode.right), (back: .character("h"), on: .character("l")),
  ])
  func `a key at either edge goes on to the views around the block`(
    _ keys: (back: KeyCode, on: KeyCode)
  ) {
    let session = Session { failing }

    #expect(session.send(listKey(keys.back)) == .ignored)
    // The longest line has 62 cells and there are 35.
    for _ in 0..<27 {
      #expect(session.send(listKey(keys.on)) == .handled)
    }
    #expect(session.send(listKey(keys.on)) == .ignored)
    #expect(session.sideways == .integer(27))
    #expect(session.send(listKey(keys.back)) == .handled)
  }

  /// The keys go in as a terminal's do, and what the program is handed is read.
  @Test(arguments: [
    (back: KeyCode.left, on: KeyCode.right), (back: .character("h"), on: .character("l")),
  ])
  func `a key at either edge reaches the program, and one that moves the lines does not`(
    _ keys: (back: KeyCode, on: KeyCode)
  ) async throws {
    let program = KeyProgram()
    let moves = Array(repeating: listKey(keys.on), count: 27)

    _ = try await listScreen(
      of: { program }, columns: 40, rows: 12,
      keys: [listKey(keys.back)] + moves + [listKey(keys.on)])

    #expect(program.keys == [keys.back, keys.on])
  }

  @Test
  func `lines the wheel moved are drawn as the page draws them`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/code.md", "sideways-40")
    let shot = try await listScreen(
      of: {
        ListViewApp {
          VStack(alignment: .leading, spacing: 0) {
            failing
            Input().prefersDefaultFocus()
          }
        }
      }, columns: 40, rows: wireframe.rowCount + 1,
      profile: TerminalProfile(colors: .truecolor, glyphs: .nerdFont, theme: .probe),
      keys: Array(repeating: wheel(.right), count: 12))
    let difference = wireframe.difference(
      from: shot, column: 0, row: 0, isWholeScreen: false)

    #expect(difference == nil, "\(String(describing: difference))")
  }

  @Test
  func `the wheel turned sideways moves the lines and stops at the edge`() {
    let session = Session { failing }

    #expect(session.send(wheel(.left)) == .ignored)
    #expect(session.send(wheel(.right)) == .handled)
    #expect(session.sideways == .integer(1))
  }

  @Test
  func `a block takes the focus while a key can do something in it`() {
    func focusStops(_ code: Code, columns: Int = 40, rows: Int = 12) -> Int {
      Session(columns: columns, rows: rows) { code }.graph.focusOrder.count
    }

    #expect(focusStops(failing) == 1)
    #expect(focusStops(failing, columns: 80) == 0)
    #expect(focusStops(failing, columns: 80, rows: 6) == 1)
    #expect(focusStops(failing.longLines(.wrap), rows: 20) == 0)
    #expect(focusStops(failing.longLines(.cut)) == 0)
    #expect(focusStops(failing.copyable(), columns: 80) == 1)
  }

  @Test
  func `a block that may not scroll sideways gives the bar no row`() {
    func rows(_ code: Code) -> DescriptionValue? {
      let session = Session { VStack { code } }
      return session.graph.diagnostics.nodes
        .first { $0.viewDescription?.role == "code" }
        .map { .integer($0.frame.size.rows) }
    }

    #expect(rows(failing) == .integer(10))
    #expect(rows(failing.longLines(.cut)) == .integer(9))
  }

  @Test(arguments: [
    [listKey("c")],
    [listClick(column: 34, row: 0), release(column: 34, row: 0)],
  ])
  func `copying takes the exact source, hidden lines and tabs too`(
    _ events: [InputEvent]
  ) {
    let source = "if tide:\n\tsave(name)\n\tlamp(colour)\n\nmain()\n"
    let session = Session {
      Code(source).lineNumbers().copyable().preview(lines: 3)
        .folds([CodeFold(2...3)])
        .frame(width: 40, height: 12, alignment: .topLeading)
    }

    for event in events {
      session.send(event)
    }

    #expect(session.graph.takeCopyRequest()?.text == source)
  }

  @Test
  func `c copies the block that has the focus, not the first on the page`() {
    let first = "one\ntwo\nthree\nfour\nfive\nsix"
    let second = "uno\ndos\ntres\ncuatro\ncinco\nseis"
    let session = Session(columns: 40, rows: 10) {
      VStack(spacing: 0) {
        Code(first).copyable().frame(width: 40, height: 5)
        Code(second).copyable().frame(width: 40, height: 5)
      }
    }

    session.send(listKey(.tab))
    session.send(listKey("c"))

    #expect(session.graph.takeCopyRequest()?.text == second)
  }

  @Test
  func `a press on a line focuses a block that scrolls and leaves one that fits alone`() {
    let program = Program()
    let session = Session(columns: 40, rows: 11) {
      VStack(spacing: 0) {
        Code("one\ntwo\nthree\nfour\nfive\nsix").frame(width: 40, height: 5)
        Code("uno\ndos\ntres\ncuatro\ncinco\nseis").lineNumbers()
          .scrollPosition(line: Binding(get: { program.top }, set: { program.top = $0 }))
          .frame(width: 40, height: 5)
        Code("fits")
      }
    }

    #expect(session.send(listClick(column: 8, row: 7)) == .handled)
    #expect(session.send(listKey("j")) == .handled)
    #expect(program.top == 2)
    #expect(session.send(listClick(column: 1, row: 1)) == .handled)
    #expect(session.send(listKey("j")) == .handled)
    #expect(program.top == 2)
    #expect(session.send(listClick(column: 1, row: 10)) == .ignored)
  }

  @Test
  func `empty code has no copy button and takes no focus`() {
    let session = Session(columns: 30) { Code("").copyable() }
    #expect(
      (0..<12).allSatisfy { session.cells(ofRow: $0).allSatisfy { $0.content == .blank } }
    )
    #expect(!Code("").copyable().takesFocus)
  }

  @Test
  func `a block that is not copyable leaves c to others`() {
    let session = Session { failing }

    #expect(session.send(listKey("c")) == .ignored)
    #expect(session.graph.takeCopyRequest() == nil)
  }

  @Test
  func `scrolling changes the program's top and a new top scrolls the block`() {
    let program = Program()
    let session = Session(columns: 80, rows: 8) {
      wholeFile().scrollPosition(
        line: Binding(get: { program.top }, set: { program.top = $0 }))
    }

    session.send(listKey("j"))
    #expect(program.top == 2)
    program.top = 17
    session.update()
    #expect(session.top == .integer(17))
    session.send(listKey("k"))
    #expect(program.top == 16)
    session.send(listKey("G"))
    #expect(session.send(listKey(.down)) == .ignored)
    #expect(program.top == 24)
  }

  @Test(arguments: [1, 9])
  func `a top set while every row fits is shown once they do not`(first: Int) {
    let program = Program()
    program.top = first
    program.rows = 40
    let session = Session(columns: 80, rows: 40) {
      wholeFile().scrollPosition(
        line: Binding(get: { program.top }, set: { program.top = $0 })
      )
      .frame(height: program.rows)
    }
    #expect(session.top == nil)
    program.top = 9
    session.update()

    program.rows = 8
    session.update()

    #expect(session.top == .integer(9))
  }

  /// A block of 8 rows with its spot at `line`, after a person went back to the top.
  private func scrolledAway(_ program: Program, line: Int) -> Session {
    program.code = Code(thirty).showing(CodeSpot(line: line, column: 1))
    let session = Session(columns: 80, rows: 8) { program.code }
    #expect(session.top != .integer(1))
    session.send(listKey("g"))
    #expect(session.top == .integer(1))
    return session
  }

  @Test
  func `a person who scrolled stays put while the text grows`() {
    let program = Program()
    let session = scrolledAway(program, line: 30)

    for added in ["\nline 31", "\nline 31\nline 32"] {
      program.code = Code(thirty + added).showing(
        CodeSpot(line: added.count > 8 ? 32 : 31, column: 1))
      session.update()
      #expect(session.top == .integer(1))
    }
  }

  @Test
  func `a new spot in the same text moves a person who scrolled`() {
    let program = Program()
    let session = scrolledAway(program, line: 30)

    program.code = Code(thirty).showing(CodeSpot(line: 20, column: 1))
    session.update()

    #expect(session.top == .integer(17))
  }

  @Test
  func `a different text shows its spot to a person who scrolled`() {
    let program = Program()
    let session = scrolledAway(program, line: 30)

    program.code = Code("first\n" + thirty).showing(CodeSpot(line: 20, column: 1))
    session.update()
    #expect(session.top == .integer(17))

    // The flag is gone, so the text that grows from this one is followed again.
    program.code = Code("first\n" + thirty + "\nlast")
      .showing(CodeSpot(line: 30, column: 1))
    session.update()
    #expect(session.top != .integer(17))
  }

  /// Line 31 is the last, so at 8 rows the view stops at line 24.
  @Test
  func `a top the rows stop short of gives way to a person who scrolls`() {
    let program = Program()
    program.top = 31
    let session = Session(columns: 80, rows: 8) {
      wholeFile().scrollPosition(line: .constant(program.top)).frame(height: program.rows)
    }
    #expect(session.top == .integer(24))
    session.send(listKey("k"))
    #expect(session.top == .integer(23))

    program.rows = 4
    session.update()

    #expect(session.top == .integer(23))
  }

  private func positioned(_ program: Program, _ code: @escaping () -> Code) -> Session {
    Session(columns: 80, rows: 40) {
      code()
        .scrollPosition(
          line: Binding(
            get: { program.top },
            set: {
              program.top = $0
              program.writes += 1
            })
        )
        .frame(width: program.columns, height: program.rows)
    }
  }

  /// The file is numbered from 40 to 70, and seven rows and a bar show it.
  @Test(arguments: [(-3, 40, 41), (1, 40, 41), (65, 64, 63), (500, 64, 63)])
  func `a line that cannot be first keeps its number until a reader moves`(
    line: Int, shown: Int, moved: Int
  ) {
    let program = Program()
    program.top = line
    let session = positioned(program) { wholeFile().lineNumbers(from: 40) }

    session.update()

    #expect(session.top == .integer(shown))
    #expect(program.top == line)
    #expect(program.writes == 0)
    session.send(listKey(moved > shown ? .down : .up))
    #expect(program.top == moved)
    #expect(session.top == .integer(moved))
  }

  @Test
  func `a line set again after a reader scrolled away comes back`() {
    let program = Program()
    program.top = 10
    let session = positioned(program, wholeFile)
    session.send(wheel(.down))
    session.update()
    #expect(program.top == 11)

    program.top = 10
    session.update()

    #expect(session.top == .integer(10))
  }

  @Test
  func `moving within a wrapped line keeps its number and its place`() {
    let long = String(repeating: "word ", count: 30)
    let program = Program()
    program.columns = 24
    program.rows = 4
    program.top = 2
    var text = (["one", long] + (3...9).map { "line \($0)" }).joined(separator: "\n")
    let session = positioned(program) { Code(text).longLines(.wrap) }

    session.send(listKey(.down))
    #expect(session.top == .integer(2))
    #expect(program.writes == 0)
    let midway = session.screen

    // Text that arrives does not send a reader back to the line's first row.
    text += "\nline 10"
    session.update()
    #expect(session.screen == midway)

    session.send(listKey(.up))
    #expect(session.send(listKey(.up)) == .handled)
    #expect(program.top == 1)
  }

  @Test
  func `a line in a closed fold shows the fold's row and keeps its number`() {
    let program = Program()
    program.top = 12
    let session = positioned(program) { wholeFile().folds([CodeFold(10...15)]) }

    session.update()
    #expect(session.top == .integer(10))
    #expect(program.top == 12)

    session.send(wheel(.down))
    session.update()
    #expect(program.top == 16)
    program.top = 12
    session.update()
    #expect(session.top == .integer(10))
    #expect(program.writes == 1)
  }

  @Test
  func `the line stays first while the text, its numbers and the height change`() {
    let program = Program()
    program.top = 20
    var first = 1
    var count = 31
    let session = positioned(program) {
      Code((1...count).map { "line \($0)" }.joined(separator: "\n"))
        .lineNumbers(from: first)
    }
    session.update()

    first = 11
    session.update()
    #expect(session.top == .integer(20))

    // Too short to have line 20 first, then long enough again.
    count = 12
    session.update()
    #expect(session.top == .integer(15))
    count = 31
    session.update()
    #expect(session.top == .integer(20))

    program.rows = 40
    session.update()
    program.rows = 8
    session.update()
    #expect(session.top == .integer(20))
    #expect(program.writes == 0)
  }

  @Test
  func `a press on a fold that moves the first line changes the number`() {
    let program = Program()
    program.top = 24
    let session = positioned(program) {
      wholeFile().folds([CodeFold(25...30).expanded()])
    }
    session.update()
    #expect(session.top == .integer(24))

    session.send(listKey(.enter))

    #expect(session.top != .integer(24))
    #expect(session.top == .integer(program.top))
  }

  @Test
  func `a press on a fold's row opens it and tells the program`() {
    let program = Program()
    let session = Session(columns: 80) {
      failing.folds([CodeFold(18...20)]).onFold { fold, isOpen in
        program.folds.append("\(fold.from) \(isOpen)")
      }
    }

    session.send(listClick(column: 8, row: 1))
    session.send(listClick(column: 8, row: 1))

    #expect(program.folds == ["18 true", "18 false"])
  }

  @Test
  func `a fold's row is underlined while the pointer is over it`() {
    let session = Session(columns: 80) { failing.folds([CodeFold(18...20)]) }
    func isUnderlined() -> Bool {
      session.cells(ofRow: 1).contains { $0.style.underlineStyle == .single }
    }
    func move(toRow row: Int) {
      session.send(
        .mouse(
          MouseEvent(kind: .move, position: TerminalPosition(column: 8, row: row))))
      session.update()
    }

    #expect(!isUnderlined())
    move(toRow: 1)
    #expect(isUnderlined())
    move(toRow: 2)
    #expect(!isUnderlined())
  }

  /// At three columns the gutter still shows.
  @Test(arguments: [0, 3])
  func `a block with no room for its lines keeps their place and takes no focus`(
    columns: Int
  ) {
    let program = Program()
    let session = Session { program.code.frame(width: program.columns, height: 12) }
    for _ in 1...3 {
      session.send(listKey("l"))
    }

    program.columns = columns
    session.update()
    #expect(session.graph.focusOrder.isEmpty)

    program.columns = 40
    session.update()
    #expect(session.sideways == .integer(3))
    #expect(session.graph.focusOrder.count == 1)
  }

  @Test
  func `a tab is as wide as the program says, for each language if it likes`() {
    func column<Content: View>(_ root: @escaping @MainActor () -> Content) -> Int? {
      Session(root).cells(ofRow: 0).firstIndex { $0.content == .grapheme("x") }
    }
    let fish = Code("\tx").language("fish")

    #expect(column { fish } == 2)
    #expect(column { fish.codeTabWidth(4) } == 4)
    #expect(column { fish.codeTabWidth { $0 == "fish" ? 5 : 3 } } == 5)
    #expect(column { Code("\tx").codeTabWidth { $0 == "fish" ? 5 : 3 } } == 3)
  }

  @Test
  func `the highlighter is asked once for a source however far it scrolls`() {
    let highlighter = CountingHighlighter()
    let session = Session(rows: 6) {
      failing.syntaxHighlighter(highlighter)
    }

    for key in [listKey("j"), listKey("l"), listKey(.pageDown)] {
      session.send(key)
    }

    #expect(highlighter.count.asked.withLock { $0 } == 1)
  }

  @Test
  func `the highlighter is asked again for a new text, language or highlighter only`() {
    let program = Program()
    let session = Session { program.code.syntaxHighlighter(program.highlighter) }
    func asked(after change: () -> Void) -> Int {
      change()
      session.update()
      return program.highlighter.count.asked.withLock { $0 }
    }

    #expect(asked {} == 1)
    #expect(
      asked { program.code = program.code.lineNumbers(false).longLines(.wrap) } == 1)
    #expect(asked { program.code.text += "\n" } == 2)
    #expect(asked { program.code = program.code.language("fish") } == 3)
    #expect(asked { program.highlighter = CountingHighlighter() } == 1)
  }
}

@MainActor
@Test(arguments: ["\u{2028}", "\u{2029}"])
func `a line or paragraph separator is a blank in its line of code`(separator: String) {
  let drawn = drawnText(Code("gull\(separator)quay\nnext"), columns: 20, rows: 3)

  #expect(drawn.contains("gull quay\n"))
  #expect(drawn.contains("next"))
}

@MainActor
@Test
func `a preview row longer than every line of its code is drawn whole`() {
  let drawn = drawnText(Code("a\nb\nc\nd").preview(lines: 1), columns: 30, rows: 3)

  #expect(drawn.contains("▸ 3 more lines"))
}
