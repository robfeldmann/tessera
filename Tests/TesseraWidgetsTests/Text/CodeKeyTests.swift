import Observation
@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// Twenty lines, `v1 = 0` to `v20 = 0`, the first long enough that no words are cut.
private let source = (["v1 = 0  # of twenty"] + (2...20).map { "v\($0) = 0" })
  .joined(separator: "\n")

/// A block whose lines 3, 5 and 17, and the lines after each, are folded.
private var folded: Code {
  Code(source).folds([
    CodeFold(3...4), CodeFold(5...6), CodeFold(17...18),
  ])
}

@MainActor
private final class Heard {
  var folds: [String] = []
  var previews: [Bool] = []
}

@MainActor
private final class Session {
  let graph: ViewGraph
  private let size: TerminalSize

  private var buffer: Buffer {
    var buffer = Buffer(size: size)
    var cursorPosition: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { bufferStorage in
      withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
        graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
      }
    }
    return buffer
  }

  var lines: [String] {
    drawnText(of: graph, columns: size.columns, rows: size.rows)
      .split(separator: "\n", omittingEmptySubsequences: false)
      .map { $0.trimmingCharacters(in: .whitespaces) }
  }

  /// The words of the rows drawn on a fill, or reversed where there is no colour.
  var cursorLines: [String] {
    let buffer = buffer
    let lines = lines
    return (0..<size.rows)
      .filter {
        let style = buffer[$0, 0].style
        return style.background != .default || style.attributes.contains(.reverse)
      }
      .map { lines[$0] }
  }

  /// The styles of the first row.
  var header: [Style] {
    styles(row: 0)
  }

  init(columns: Int = 30, rows: Int, _ root: @escaping @MainActor () -> some View) {
    size = TerminalSize(columns: columns, rows: rows)
    graph = ViewGraph(root: root, size: size)
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()
    // As the program's loop does, so that the first stop takes the focus.
    graph.update()
    graph.layoutIfNeeded()
  }

  func styles(row: Int) -> [Style] {
    let buffer = buffer
    return (0..<size.columns).map { buffer[row, $0].style }
  }

  /// A click on the first place `text` is drawn.
  func click(on text: String) {
    let drawn = drawnText(of: graph, columns: size.columns, rows: size.rows)
      .split(separator: "\n", omittingEmptySubsequences: false)
    guard let row = drawn.firstIndex(where: { $0.contains(text) }),
      let range = drawn[row].range(of: text)
    else {
      Issue.record("\(text) is not drawn: \(drawn)")
      return
    }
    let position = TerminalPosition(
      column: drawn[row].distance(from: drawn[row].startIndex, to: range.lowerBound),
      row: row)
    for kind in [MouseEventKind.press(.left), .release(.left)] {
      _ = graph.dispatch(.mouse(MouseEvent(kind: kind, position: position)))
      graph.update()
      graph.layoutIfNeeded()
    }
  }

  func wheelDown(row: Int) {
    let position = TerminalPosition(column: 2, row: row)
    _ = graph.dispatch(.mouse(MouseEvent(kind: .scroll(.down), position: position)))
    graph.update()
    graph.layoutIfNeeded()
  }

  func focusNext() {
    graph.advanceFocus(.forward)
    graph.update()
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ code: KeyCode, kind: KeyEventKind = .press) -> EventDisposition {
    let disposition = graph.dispatch(.key(Key(code: code, kind: kind)))
    graph.update()
    graph.layoutIfNeeded()
    return disposition
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Code keys` {
  @Test
  func `the arrows move between folds and Enter and Space open and close one`() {
    let heard = Heard()
    let session = Session(rows: 20) {
      folded.onFold { fold, isOpen in heard.folds.append("\(fold.from) \(isOpen)") }
    }

    #expect(session.cursorLines == ["▸ lines 3 to 4"])
    #expect(session.send(.up) == .ignored)
    #expect(session.send(.down) == .handled)
    #expect(session.cursorLines == ["▸ lines 5 to 6"])
    #expect(session.send(.enter) == .handled)
    #expect(session.lines.contains("v5 = 0"))
    #expect(session.cursorLines == ["▾ lines 5 to 6"])
    #expect(session.send(.character(" ")) == .handled)
    #expect(!session.lines.contains("v5 = 0"))
    #expect(heard.folds == ["5 true", "5 false"])
    session.send(.character("j"))
    #expect(session.cursorLines == ["▸ lines 17 to 18"])
    #expect(session.send(.down) == .ignored)
    session.send(.character("k"))
    #expect(session.cursorLines == ["▸ lines 5 to 6"])
  }

  @Test
  func `an arrow scrolls a row where no fold is in view for it`() {
    let session = Session(rows: 6) { folded }

    #expect(session.cursorLines.first?.hasPrefix("▸ lines 3 to 4") == true)
    session.send(.down)
    #expect(session.cursorLines.first?.hasPrefix("▸ lines 5 to 6") == true)
    #expect(session.lines.first?.hasPrefix("v1 = 0") == true)
    var rows = 0
    while session.cursorLines.first?.hasPrefix("▸ lines 17 to 18") != true, rows < 20 {
      #expect(session.send(.down) == .handled)
      rows += 1
    }
    // Every row between the folds came into view, one at a time.
    #expect(rows == 9)
    session.send(.enter)
    // The row stays where it was, and its lines are under it.
    #expect(session.send(.down) == .handled)
    #expect(session.lines.contains { $0.hasPrefix("v17 = 0") })
    while session.send(.up) == .handled {}
    #expect(session.lines.first?.hasPrefix("v1 = 0") == true)
    #expect(session.cursorLines.first?.hasPrefix("▸ lines 3 to 4") == true)
  }

  @Test
  func `Enter leaves a fold that a scroll view has out of sight`() {
    let heard = Heard()
    let session = Session(columns: 40, rows: 7) {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView { folded.onFold { fold, _ in heard.folds.append("\(fold.from)") } }
        KeyLegend()
      }
    }
    // Down to the lines between the folds, where no row opens.
    session.send(.pageDown)
    session.send(.up)
    let seen = session.lines.dropLast()

    #expect(!seen.contains { $0.hasPrefix("▸") })
    #expect(session.lines.last?.contains("⏎") == false)
    #expect(session.send(.enter) == .ignored)
    #expect(heard.folds.isEmpty)
    #expect(Array(session.lines.dropLast()) == Array(seen))
  }

  @Test
  func `closing a preview in a scroll view shows its row again`() {
    let long = (1...60).map { "line \($0)" }.joined(separator: "\n")
    let session = Session(columns: 40, rows: 8) {
      ScrollView { Code(long).preview(lines: 3) }
    }

    session.send(.enter)
    // The row is at the end of what opened, out of sight, so Enter has nothing to press.
    #expect(session.send(.enter) == .ignored)
    session.send(.end)
    #expect(session.send(.enter) == .handled)

    #expect(session.lines.contains { $0.hasPrefix("▸ 57 m") }, "\(session.lines)")
  }

  @Test
  func `opening the last fold in sight brings its first line into view`() {
    let session = Session(columns: 40, rows: 3) { ScrollView { folded } }

    #expect(session.cursorLines.first?.hasPrefix("▸ lines 3 to 4") == true)
    session.send(.enter)

    #expect(session.lines.contains { $0.hasPrefix("v3 = 0") }, "\(session.lines)")
  }

  @Test
  func `a tall block with nothing else to show its focus fills its left edge`() {
    let wide = (1...30).map { "let v\($0) = \"\(String(repeating: "x", count: 40))\"" }
      .joined(separator: "\n")
    let session = Session(columns: 30, rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        Code("a\nb").folds([CodeFold(2...2)])
        ScrollView { Code(wide) }
      }
    }

    #expect(session.graph.focusOrder.count == 2)
    #expect(!session.cursorLines.contains { $0.hasPrefix("let") })
    session.focusNext()

    #expect(
      session.cursorLines.filter { $0.hasPrefix("let") }
        == session.lines.filter { $0.hasPrefix("let") })
  }

  @Test
  func `a wide copyable block marks its button, and lists c once it is out of sight`() {
    let wide = (1...30).map { "let v\($0) = \"\(String(repeating: "x", count: 40))\"" }
      .joined(separator: "\n")
    let session = Session(columns: 30, rows: 10) {
      VStack(alignment: .leading, spacing: 0) {
        Code("a\nb").folds([CodeFold(2...2)])
        ScrollView { Code(wide).copyable() }
        KeyLegend()
      }
    }
    let resting = session.styles(row: 2)
    session.focusNext()

    #expect(session.styles(row: 2) != resting)
    #expect(session.lines.last?.contains("c copy") == false)
    #expect(!session.cursorLines.contains { $0.hasPrefix("let") })

    session.send(.pageDown)
    #expect(session.lines.last?.contains("c copy") == true, "\(session.lines)")
    #expect(
      session.cursorLines.filter { $0.hasPrefix("let") }
        == session.lines.filter { $0.hasPrefix("let") })
  }

  @Test
  func `Enter on the preview's row shows the rest and Enter folds it again`() {
    let heard = Heard()
    var isExpanded = false
    let session = Session(rows: 24) {
      Code(source).preview(
        lines: 3,
        isExpanded: Binding(
          get: { isExpanded },
          set: {
            isExpanded = $0
            heard.previews.append($0)
          }))
    }

    #expect(session.cursorLines.count == 1)
    #expect(session.send(.down) == .ignored)
    session.send(.enter)
    #expect(session.lines.contains("v20 = 0"))
    #expect(session.cursorLines == [session.lines[20]])
    session.send(.enter)
    #expect(!session.lines.contains("v20 = 0"))
    #expect(heard.previews == [true, false])
  }

  @Test
  func `the legend says Enter shows the lines past a preview and then hides them`() {
    let session = Session(columns: 80, rows: 30) {
      VStack(alignment: .leading, spacing: 0) {
        KeyLegend()
        Code(source).preview(lines: 3)
      }
    }

    #expect(session.lines[0] == "⏎ show")
    session.send(.enter)
    #expect(session.lines[0] == "⏎ hide")
  }

  @Test
  func `a preview whose binding takes no write stays as it says`() {
    let session = Session(rows: 24) {
      Code(source).preview(lines: 3, isExpanded: .constant(false))
    }

    session.send(.enter)

    #expect(!session.lines.contains("v20 = 0"))
  }

  @Test
  func `the legend says what the arrows and Enter do`() {
    func legend(rows: Int, _ code: Code) -> String {
      let session = Session(columns: 80, rows: rows) {
        VStack(alignment: .leading, spacing: 0) {
          KeyLegend()
          code
        }
      }
      return session.lines[0]
    }
    #expect(legend(rows: 24, folded) == "↑↓ move · ⏎ open")
    #expect(legend(rows: 7, folded) == "⇟ scroll · ⏎ open")
  }

  @Test
  func `a block with only Copy takes the focus and shows it on the button`() {
    let session = Session(rows: 4) {
      VStack(spacing: 0) {
        Code("one").copyable()
        Code("two").copyable()
      }
    }

    #expect(session.graph.focusOrder.count == 2)
    let focused = session.header
    session.send(.tab)
    #expect(session.header != focused)
    for key in [KeyCode.character("c"), .enter, .character(" ")] {
      #expect(session.send(key) == .handled)
      #expect(session.graph.takeCopyRequest()?.text == "two")
    }
  }

  @Test
  func `Down shows every row on its way through a scroll view`() {
    let session = Session(columns: 40, rows: 6) { ScrollView { folded } }
    func numbers() -> Set<String> {
      Set(session.lines.map { $0.split(separator: " ").first.map(String.init) ?? "" })
    }
    var seen = numbers()
    for _ in 0..<40 {
      session.send(.down)
      seen.formUnion(numbers())
    }
    let shown = [1, 2] + Array(7...16) + [19, 20]
    #expect(!shown.contains { !seen.contains("v\($0)") })
  }

  @Test
  func `opening a preview in a scroll view shows the first line it opened`() {
    let long = (1...60).map { "line \($0)" }.joined(separator: "\n")
    let session = Session(columns: 40, rows: 8) {
      ScrollView { Code(long).preview(lines: 3) }
    }
    session.send(.enter)
    #expect(
      session.lines.contains { $0.hasPrefix("line 4 ") || $0 == "line 4" },
      "\(session.lines)")
  }

  @Test
  func `a block that scrolls both ways names Right where there is room`() {
    func legend(columns: Int, ascii: Bool = false) -> String {
      let text = (1...20).map { "\($0) " + String(repeating: "x", count: 100) }
      let code = Code(text.joined(separator: "\n"))
      let session = Session(columns: columns, rows: 7) {
        VStack(alignment: .leading, spacing: 0) {
          KeyLegend()
          code.keyBinding("w", label: "wrap") {}.keyBinding("q", label: "quit") {}
        }
        .environment(\.charset, ascii ? Charset.ascii : .unicode)
      }
      return session.lines[0]
    }
    #expect(legend(columns: 80) == "⇟/→ scroll · w wrap · q quit")
    #expect(legend(columns: 80, ascii: true) == "pgdn/right scroll | w wrap | q quit")
    #expect(legend(columns: 28) == "⇟/→ scroll · w wrap · q quit")
    #expect(legend(columns: 27) == "⇟ scroll · w wrap · q quit")
    #expect(legend(columns: 34, ascii: true) == "pgdn scroll | w wrap | q quit")
  }

  @Test(arguments: [KeyCode.enter, .character(" ")])
  func `a default button keeps Enter from a block with only Copy`(key: KeyCode) {
    let heard = Heard()
    let session = Session(columns: 40, rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        Code("one\ntwo").copyable()
        Button("Apply") { heard.folds.append("apply") }.keyboardShortcut("enter")
      }
    }

    #expect(session.send(key) == .handled)

    let isEnter = key == .enter
    #expect(heard.folds == (isEnter ? ["apply"] : []))
    #expect(session.graph.takeCopyRequest()?.text == (isEnter ? nil : "one\ntwo"))
  }

  @Test
  func `a fold in sight keeps Enter from a default button`() {
    let heard = Heard()
    let session = Session(columns: 40, rows: 24) {
      VStack(alignment: .leading, spacing: 0) {
        folded.copyable()
        Button("Apply") { heard.folds.append("apply") }.keyboardShortcut("enter")
      }
    }

    #expect(session.send(.enter) == .handled)

    #expect(heard.folds.isEmpty)
    #expect(session.lines.contains { $0.hasPrefix("v3 = 0") }, "\(session.lines)")
  }

  @Test
  func `a held Down stops at the last fold of a block in a page`() {
    let session = Session(columns: 40, rows: 8) { ScrollView { folded } }
    #expect(session.send(.down) == .handled)
    let atSecondFold = session.lines
    #expect(session.cursorLines.first?.hasPrefix("▸ lines 5 to 6") == true)

    for _ in 0..<3 {
      #expect(session.send(.down, kind: .repeat) == .ignored)
    }
    #expect(session.lines == atSecondFold)

    // Pressed anew, the page has it.
    #expect(session.send(.down) == .handled)
    #expect(session.lines != atSecondFold)
  }

  @Test
  func `a held Down passes from a block's folds to scrolling its lines`() {
    let session = Session(rows: 6) { folded }
    #expect(session.send(.down) == .handled)

    var repeats = 0
    while session.send(.down, kind: .repeat) == .handled, repeats < 20 {
      repeats += 1
    }

    // The rows scrolled, and the cursor is on the last fold, which scrolled into sight.
    #expect(repeats < 20)
    #expect(session.cursorLines.first?.hasPrefix("▸ lines 17 to 18") == true)
  }

  @Test(arguments: [false, true])
  func `a fold's row is not cut to the width of the code`(isNumbered: Bool) {
    let code = Code("a\nb\nc\nd\ne").folds([
      CodeFold(2...4, label: "setup of the test")
    ])
    let session = Session(columns: 40, rows: 4) {
      isNumbered ? code.lineNumbers() : code
    }
    #expect(session.lines[1].hasSuffix("setup of the test"))
  }

  @Test
  func `onFold hears the fold that is drawn of two that start on one line`() {
    let heard = Heard()
    let session = Session(columns: 40, rows: 8) {
      Code("a\nb\nc\nd\ne\nf")
        .folds([CodeFold(2...3, label: "short"), CodeFold(2...5, label: "long")])
        .onFold { fold, _ in heard.folds.append("\(fold.from)-\(fold.to)") }
    }
    session.send(.enter)
    #expect(heard.folds == ["2-5"])
  }

  @Test
  func `a range that starts inside a character marks the character`() {
    let session = Session(columns: 10, rows: 1) {
      Code("éab").marks([CodeMark(line: 1, ranges: [1..<2])])
    }
    let underlined = session.styles(row: 0).map { $0.underlineStyle == .single }
    #expect(session.lines[0].hasSuffix("éab"))
    #expect(underlined.filter(\.self).count == 1)
  }

  @Test
  func `the cursor stays on its fold when lines are put above it`() {
    let page = CriticPage()
    let session = Session(columns: 40, rows: 26) {
      let by = page.isLonger ? 2 : 0
      return Code((page.isLonger ? "new 1\nnew 2\n" : "") + source).folds([
        CodeFold(3 + by...4 + by), CodeFold(5 + by...6 + by),
        CodeFold(17 + by...18 + by),
      ])
    }
    session.send(.down)
    #expect(session.cursorLines == ["▸ lines 5 to 6"])
    page.isLonger = true
    session.graph.update()
    session.graph.layoutIfNeeded()
    #expect(session.cursorLines == ["▸ lines 7 to 8"])
  }

  @Test(arguments: [false, true])
  func `opening a fold in sight keeps it in sight`(wraps: Bool) {
    let text = (1...30).map { "v\($0) y" }.joined(separator: "\n")
    let session = Session(columns: 50, rows: 9) {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Text("before")
          Code(text).folds([CodeFold(16...17)]).longLines(
            wraps ? .wrap : .scroll)
          ForEach(0..<14, id: \.self) { Text("after \($0)") }
        }
      }
    }
    session.send(.pageDown)
    #expect(session.lines.contains { $0.hasPrefix("▸") })

    session.send(.enter)

    #expect(session.lines.contains { $0.hasPrefix("v16 ") }, "\(session.lines)")
  }

  @Test
  func `a block out of sight leaves the arrows to the page`() {
    let session = Session(columns: 40, rows: 8) {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Text("before")
          folded.frame(height: 5)
          ForEach(0..<30, id: \.self) { Text("row \($0)") }
        }
      }
    }
    for _ in 0..<12 {
      session.wheelDown(row: 7)
    }
    let away = session.lines

    session.send(.down)

    #expect(session.lines != away, "\(away)")
  }

  @Test(arguments: [false, true])
  func `a click on a block moves no page and gives the block the keys`(isNested: Bool) {
    let long = (1...40).map { "line \($0)" }.joined(separator: "\n")
    var text = ""
    let session = Session(columns: 60, rows: 12) {
      let page = ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(0..<3, id: \.self) { Text("top \($0)") }
          Code(long).copyable().folds([
            CodeFold(3...4), CodeFold(30...31),
          ])
          ForEach(0..<30, id: \.self) { Text("row \($0)") }
        }
      }
      return VStack(alignment: .leading, spacing: 0) {
        Input(text: Binding(get: { text }, set: { text = $0 }))
        if isNested {
          ScrollView {
            VStack(alignment: .leading, spacing: 0) {
              page.frame(height: 9)
              ForEach(0..<8, id: \.self) { Text("under \($0)") }
            }
          }
        } else {
          page
        }
      }
    }
    func expectStill(
      clicking word: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
      let before = session.lines
      session.click(on: word)
      // A fold that opens changes the rows from its own on, and none above.
      let row = before.firstIndex { $0.contains(word) } ?? 0
      // The first row is the input's, which loses its cursor.
      #expect(
        session.lines[1..<row] == before[1..<row], "\(session.lines)",
        sourceLocation: sourceLocation)
    }

    // The block's first row in sight, below the start of the page.
    expectStill(clicking: "Copy")
    #expect(session.graph.takeCopyRequest()?.text == long)
    expectStill(clicking: "line 2")
    expectStill(clicking: "lines 3 to 4")
    #expect(session.lines.contains { $0.hasPrefix("line 3 ") }, "\(session.lines)")

    // The block's first row out of sight.
    while !session.lines.contains(where: { $0.hasPrefix("line 32 ") }) {
      session.wheelDown(row: 6)
    }
    expectStill(clicking: "line 28")
    expectStill(clicking: "lines 30 to 31")
    #expect(session.lines.contains { $0.hasPrefix("line 30 ") }, "\(session.lines)")

    session.send(.character("c"))
    #expect(session.graph.takeCopyRequest()?.text == long)
  }

  @Test
  func `a click on a line of a copyable diff moves no page`() {
    let lines = (1...40).map { " line \($0)" }.joined(separator: "\n")
    let patch = "@@ -1,40 +1,40 @@\n" + lines
    var text = ""
    let session = Session(columns: 60, rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Input(text: Binding(get: { text }, set: { text = $0 }))
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<3, id: \.self) { Text("top \($0)") }
            Diff(patch).copyable()
            ForEach(0..<30, id: \.self) { Text("row \($0)") }
          }
        }
      }
    }
    func expectStill(
      clicking word: String, sourceLocation: SourceLocation = #_sourceLocation
    ) {
      let before = session.lines
      session.click(on: word)
      // The first row is the input's, which may lose its cursor.
      #expect(
        session.lines.dropFirst() == before.dropFirst(), "\(session.lines)",
        sourceLocation: sourceLocation)
    }

    // The diff's first row in sight, below the start of the page.
    expectStill(clicking: "line 3")

    // The diff's first row out of sight.
    while !session.lines.contains(where: { $0.contains("line 32 ") }) {
      session.wheelDown(row: 6)
    }
    expectStill(clicking: "line 28")
  }

  @Test
  func `Tab to a block that shows only in part brings it into sight`() {
    let long = (1...40).map { "line \($0)" }.joined(separator: "\n")
    var text = ""
    let session = Session(columns: 40, rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Input(text: Binding(get: { text }, set: { text = $0 }))
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<6, id: \.self) { Text("top \($0)") }
            Code(long).copyable()
          }
        }
      }
    }

    session.focusNext()

    #expect(session.lines[1].contains("Copy"), "\(session.lines)")
  }

  @Test
  func `plain code in a focused message shows no focus`() {
    let session = Session(columns: 60, rows: 10) {
      Message(side: .start, author: "omp") {
        Text("Run this.")
        Code("kubectl get secret -n staging")
      }
      .actions([IconAct("copy"), IconAct("retry")], reveal: .always)
    }
    #expect(session.graph.focusOrder.count == 1)
    let row = session.lines.firstIndex { $0.contains("kubectl") } ?? 0

    let marked = session.styles(row: row).filter {
      $0.background != .default || $0.attributes.contains(.reverse)
    }

    #expect(marked.isEmpty, "\(marked)")
  }
}

@MainActor @Observable
private final class CriticPage { var isLonger = false }
