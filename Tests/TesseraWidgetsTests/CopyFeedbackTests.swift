import Observation
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A page in a graph, driven by events and by the views' clock.
@MainActor private final class Presses {
  var count = 0
}

@MainActor private final class Page {
  let graph: ViewGraph
  private let size: TerminalSize

  var rows: [String] {
    var buffer = Buffer(size: size)
    var cursorPosition: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { bufferStorage in
      withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
        graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
      }
    }
    return (0..<size.rows).map { row in
      (0..<size.columns).map { column -> String in
        switch buffer[row, column].content {
        case .grapheme(let grapheme): grapheme
        case .continuation: ""
        default: " "
        }
      }.joined()
    }
  }

  init(columns: Int = 40, rows: Int = 10, _ root: @escaping @MainActor () -> some View) {
    size = TerminalSize(columns: columns, rows: rows)
    graph = ViewGraph(root: root, size: size)
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()
  }

  /// How many rows read `words`.
  func count(_ words: String) -> Int {
    rows.count { $0.contains(words) }
  }

  func advance(to milliseconds: Int) {
    graph.advance(to: .milliseconds(milliseconds))
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ event: InputEvent) -> EventDisposition {
    let disposition = graph.dispatch(event)
    graph.update()
    graph.layoutIfNeeded()
    return disposition
  }

  /// The column the first `words` on the screen start at.
  func column(of words: String) -> Int? {
    rows.compactMap(TesseraWidgetsTests.column(of: words)).first
  }

  /// Presses and releases on the first cell of the first `words` on the screen.
  func click(_ words: String) throws {
    let found = rows.enumerated().lazy.compactMap { row, text in
      text.range(of: words).map {
        TerminalPosition(
          column: text.distance(from: text.startIndex, to: $0.lowerBound), row: row)
      }
    }
    let position = try #require(found.first)
    send(.mouse(MouseEvent(kind: .press(.left), position: position)))
    send(.mouse(MouseEvent(kind: .release(.left), position: position)))
  }
}

private func column(of words: String) -> (String) -> Int? {
  { row in row.range(of: words).map { row[..<$0.lowerBound].count } }
}

@Observable private final class File {
  var text = "one"
}

private let source = "let tide = 2\nprint(tide)"

@MainActor private func block() -> some View {
  Code(source).path("tide.swift").copyable()
}

@MainActor private func message(
  _ side: MessageSide, onAction: @escaping (Act) -> Void
) -> some View {
  // A message finds its actions from its bottom edge, so it takes its own height.
  VStack(spacing: 0) {
    Message(side: side, author: "Noor", time: "15:04") { Text("High water.") }
      .actions([IconAct("copy"), IconAct("reply")], reveal: .always)
      .onAction(onAction)
    Spacer()
  }
}

private let patch = """
  @@ -1,2 +1,2 @@
   let tide = 2
  -let ebb = tide
  +let ebb = tide + 1

  """

/// A block with a Copy button, and what that button puts on the clipboard.
private enum Block: CaseIterable {
  case code
  case diff
  case stacktrace

  var copied: String {
    switch self {
    case .code: source
    case .diff: patch
    case .stacktrace: "TypeError: broken"
    }
  }

  @MainActor @ViewBuilder var view: some View {
    switch self {
    case .code: Code(source).copyable()
    case .diff: Diff(patch).copyable()
    case .stacktrace: Stacktrace(error: StackError(type: "TypeError", message: "broken"))
    }
  }
}

/// A page of `block` over more text than a screen holds, in a scroll view.
@MainActor private func scrolling(_ block: Block) -> some View {
  ScrollView {
    VStack(alignment: .leading, spacing: 0) {
      block.view
      ForEach(0..<30, id: \.self) { row in Text("row \(row)") }
    }
  }
}

@MainActor struct `Copy from a scrolled page` {
  @Test(arguments: [KeyCode.enter, .character(" "), .character("c")])
  func `a copyable diff takes the focus and its key copies it`(key: KeyCode) {
    let page = Page(rows: 14) {
      VStack(alignment: .leading, spacing: 0) {
        Diff("@@ -1 +1 @@\n-first\n+second\n").copyable()
        Block.diff.view
      }
    }
    page.send(listKey(.tab))

    page.send(listKey(key))

    #expect(page.graph.takeCopyRequest()?.text == patch)
  }

  @Test(arguments: [KeyCode.enter, .character(" ")])
  func `Enter and Space copy a focused diff where nothing else takes them`(
    key: KeyCode
  ) {
    let page = Page(rows: 14) { Diff(patch).copyable() }

    page.send(listKey(key))

    #expect(page.graph.takeCopyRequest()?.text == patch)
  }

  @Test(arguments: [false, true])
  func `a default button beside a focused diff keeps Enter`(isModal: Bool) {
    let applied = Presses()
    let page = Page(rows: 14) {
      Overlay("Change") {
        Diff(patch).copyable()
      } foot: {
        Button("Apply") { applied.count += 1 }.keyboardShortcut("enter")
      }
      .modal(isModal)
    }

    page.send(listKey(.enter))

    #expect(applied.count == 1)
    #expect(page.graph.takeCopyRequest() == nil)

    // Nothing else takes Space, so the diff, which has the focus, copies.
    page.send(listKey(" "))

    #expect(page.graph.takeCopyRequest()?.text == patch)
  }

  @Test(arguments: [KeyCode.enter, .character(" ")])
  func `a key of the program's around a focused diff comes before its copy`(
    key: KeyCode
  ) {
    let pressed = Presses()
    let page = Page(rows: 14) {
      Diff(patch).copyable()
        .keyBinding("enter", label: "apply") { pressed.count += 1 }
        .keyBinding("space", label: "pick") { pressed.count += 1 }
    }

    page.send(listKey(key))

    #expect(pressed.count == 1)
    #expect(page.graph.takeCopyRequest() == nil)
    let listed = KeyLegendEntry.entries(from: page.graph.keyDeclarations()).map(\.label)
    #expect(listed.sorted() == ["apply", "pick"])
  }

  @Test
  func `c copies the diff in sight over one scrolled away above it`() {
    let page = Page(rows: 8) {
      VStack(alignment: .leading, spacing: 0) {
        Toggle("Wrap", isOn: false)
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            Diff("@@ -1 +1 @@\n-first\n+FIRST\n").copyable()
            Diff(
              "@@ -1,30 +1,30 @@\n"
                + (0..<29).map { " SECOND \($0)\n" }.joined() + "-second\n+SECOND\n"
            ).copyable()
          }
        }
      }
    }
    // The wheel, which leaves the focus on the toggle, until no button is left.
    for _ in 0..<8 where page.count("Copy") > 0 {
      page.send(
        .mouse(
          MouseEvent(
            kind: .scroll(.down), position: TerminalPosition(column: 4, row: 3))))
    }
    #expect(page.count("Copy") == 0)
    #expect(page.count("SECOND") > 0)

    page.send(listKey("c"))

    #expect(page.graph.takeCopyRequest()?.text.contains("+SECOND") == true)
  }

  @Test
  func `a focused diff lists c only while its button is out of sight`() {
    let page = Page(rows: 8) { scrolling(.diff) }
    func copyKeys() -> [KeyPattern] {
      KeyLegendEntry.entries(from: page.graph.keyDeclarations())
        .filter { $0.label == "copy" }.flatMap(\.keys)
    }
    let inSight = copyKeys()

    for _ in 0..<12 {
      page.send(listKey(.down))
    }

    // In sight, the button shows its own key, so the legend need not.
    #expect(inSight.isEmpty)
    #expect(page.count("Copy") == 0)
    #expect(copyKeys() == [KeyPattern(.character("c"))])
  }

  /// One row down leaves a part of the block in sight, a page down none of it.
  @Test(arguments: Block.allCases, [1, 12])
  fileprivate func `the key copies while the button is out of sight`(
    block: Block, rows: Int
  ) {
    let page = Page(rows: 8) { scrolling(block) }
    for _ in 0..<rows {
      page.send(listKey(.down))
    }
    #expect(page.count("Copy") == 0)

    page.send(listKey("c"))

    #expect(page.graph.takeCopyRequest()?.text.hasPrefix(block.copied) == true)
    for _ in 0..<rows {
      page.send(listKey(.up))
    }
    #expect(page.count("Copied") == 1)
  }

  @Test func `the focused block wins over a button scrolled out of sight`() {
    let page = Page(rows: 14) {
      VStack(alignment: .leading, spacing: 0) {
        scrolling(.code).frame(height: 4)
        Block.diff.view
      }
    }
    page.send(listKey(.down))
    page.send(listKey(.tab))

    page.send(listKey("c"))

    #expect(page.graph.takeCopyRequest()?.text == patch)
  }
}

@MainActor struct `Copy feedback` {
  @Test(arguments: [false, true])
  func `a copy by key or click reads Copied for two seconds`(byClick: Bool) throws {
    let page = Page { block() }
    page.advance(to: 500)
    let before = page.rows
    if byClick {
      try page.click("Copy")
    } else {
      page.send(listKey("c"))
    }
    #expect(page.graph.takeCopyRequest()?.text == source)
    #expect(page.count("Copied") == 1)
    page.advance(to: 2_499)
    #expect(page.count("Copied") == 1)
    #expect(page.graph.nextTick == .milliseconds(2_500))
    page.advance(to: 2_500)
    #expect(page.rows == before)
    #expect(page.graph.nextTick == nil)
  }

  @Test func `a second copy starts the time over`() {
    let page = Page { block() }
    page.send(listKey("c"))
    page.advance(to: 1_500)
    page.send(listKey("c"))
    page.advance(to: 3_499)
    #expect(page.count("Copied") == 1)
    page.advance(to: 3_500)
    #expect(page.count("Copied") == 0)
  }

  @Test(arguments: [false, true])
  func `a copy the host refuses says nothing`(byClick: Bool) throws {
    let page = Page { block() }
    page.graph.clipboardLimit = 3
    let before = page.rows
    if byClick {
      try page.click("Copy")
    } else {
      page.send(listKey("c"))
    }
    #expect(page.rows == before)
    #expect(page.graph.nextTick == nil)
  }

  @Test func `a path that fills its row keeps it and the button shows the mark`() throws {
    let page = Page(columns: 24) {
      Code(source).path("Sources/Harbour/Tide/Table.swift").copyable()
    }
    let path = try #require(page.rows[0].split(separator: " ").first)
    page.send(listKey("c"))
    #expect(page.rows[0].contains("▐✔     c▌"))
    #expect(page.rows[0].split(separator: " ").first == path)
  }

  @Test func `only the block that was copied says so`() {
    // Blocks that scroll take the focus, so `c` is the focused block's.
    let second = "uno\ndos\ntres\ncuatro\ncinco\nseis"
    let page = Page {
      VStack(spacing: 0) {
        Code(source + "\n\n\n\n\n").path("first").copyable().frame(height: 5)
        Code(second).path("second").copyable().frame(height: 5)
      }
    }
    page.send(listKey(.tab))
    page.send(listKey("c"))
    #expect(page.graph.takeCopyRequest()?.text == second)
    let copied = page.rows.filter { $0.contains("Copied") }
    #expect(copied.count == 1)
    #expect(copied.first?.hasPrefix("second") == true)
  }

  @Test func `a diff says so under its own button`() throws {
    let page = Page { Diff("@@ -1 +1 @@\n-a\n+b\n").copyable() }
    try page.click("Copy")
    #expect(page.graph.takeCopyRequest() != nil)
    #expect(page.count("Copied") == 1)
    page.advance(to: 2_000)
    #expect(page.count("Copied") == 0)
  }

  @Test(arguments: [StacktraceStyle.automatic, .mono, .split], [false, true])
  func `a stack trace says so in every style`(
    style: StacktraceStyle, byClick: Bool
  ) throws {
    let page = Page {
      Stacktrace(
        error: StackError(type: "TypeError", message: "broken"),
        frames: [StackFrame(fn: "main", file: "a.js", line: 1)]
      ).stacktraceStyle(style)
    }
    let before = page.rows
    if byClick {
      try page.click("Copy")
    } else {
      page.send(listKey("c"))
    }
    #expect(page.count("Copied") == 1)
    page.advance(to: 2_000)
    #expect(page.rows == before)
  }

  @Test(arguments: [MessageSide.start, .end])
  func `a message moves the next action over only while it says Copied`(
    side: MessageSide
  ) throws {
    var heard: [String] = []
    let page = Page { message(side) { heard.append($0.name) } }
    let before = page.rows
    #expect(before.contains { $0.contains("Copy  Reply") })
    try page.click("Copy")
    #expect(page.rows.contains { $0.contains("✔ Copied  Reply") })
    // A tool and a press both find the action where it is drawn now.
    let column = try #require(page.column(of: "Reply"))
    let part = try #require(
      page.graph.describedParts().values.joined().first { $0.label == "reply" })
    #expect(part.rect.origin.column + 1 == column)
    try page.click("Reply")
    #expect(heard == ["reply"])
    page.advance(to: 2_000)
    #expect(page.rows == before)
  }

  @Test(arguments: [(MessageSide.start, 18), (.end, 14)])
  func `a message too narrow for Copied shows the check mark alone`(
    side: MessageSide, columns: Int
  ) throws {
    let page = Page(columns: columns) { message(side) { _ in } }
    let before = page.rows
    try page.click("Copy")
    #expect(page.column(of: "Reply") == before.compactMap(column(of: "Reply")).first)
    #expect(page.count("✔") == 1)
    #expect(page.count("Copied") == 0)
    #expect(
      page.rows.count { $0.allSatisfy(\.isWhitespace) }
        == before.count { $0.allSatisfy(\.isWhitespace) })
    page.advance(to: 2_000)
    #expect(page.rows == before)
  }

  @Test func `a narrow stack trace keeps its button with the mark alone`() throws {
    let page = Page(columns: 22) {
      Stacktrace(error: StackError(type: "TypeError", message: "broken"))
    }
    let before = page.rows
    try page.click("Copy")
    #expect(page.rows[0].contains("▐✔     c▌"))
    #expect(page.rows.dropFirst() == before.dropFirst())
  }

  @Test func `Copied ends when there is something else to copy`() {
    let file = File()
    let page = Page { Code(file.text).path("tide").copyable() }
    page.send(listKey("c"))
    #expect(page.count("Copied") == 1)
    file.text = "two"
    page.graph.update()
    page.graph.layoutIfNeeded()
    #expect(page.count("two") == 1)
    #expect(page.count("Copied") == 0)
    #expect(page.graph.nextTick == nil)
  }

  @Test func `a copy action shorter than the check mark keeps its word`() throws {
    let page = Page(columns: 6) {
      VStack(spacing: 0) {
        Message(side: .end, author: "N", time: "") { Text("Hi.") }
          .actions(
            [IconAct("copy", help: "cp"), IconAct("x", help: "Xx")], reveal: .always)
        Spacer()
      }
      .environment(\.charset, .ascii)
    }
    let before = page.rows
    try page.click("cp")
    // The message noted the copy, and draws what it drew.
    #expect(page.graph.nextTick == .milliseconds(2_000))
    #expect(page.rows == before)
  }

  @Test func `a narrow block at rest draws its whole button`() {
    let page = Page(columns: 12) {
      Code("let a = 1").path("src/tide.swift").copyable()
    }
    #expect(page.rows[0].hasSuffix("▐Copy  c▌"))
  }

  @Test func `a title that fits beside the idle button is drawn once`() {
    let page = Page(columns: 29) {
      Stacktrace(error: StackError(type: "TypeError", message: "broken"))
    }
    #expect(page.count("TypeError") == 1)
  }

  @Test(arguments: [(5, false), (6, true)])
  func `a button the edge cuts is redrawn only where the mark shows whole`(
    columns: Int, says: Bool
  ) {
    let page = Page(columns: columns) {
      VStack(spacing: 0) {
        Code("let a = 1").copyable()
      }
      .environment(\.charset, .ascii)
    }
    let before = page.rows
    page.send(listKey("c"))
    #expect(says ? page.rows[0] == " [[ok]" : page.rows == before)
  }

  @Test(arguments: [(22, false), (23, true)])
  func `a card wider than its place keeps a button it cannot show the mark of`(
    columns: Int, says: Bool
  ) {
    let page = Page(columns: columns) {
      VStack(spacing: 0) {
        Stacktrace(error: StackError(type: "TypeError", message: "broken"))
          .frame(width: 30)
      }
      .environment(\.charset, .ascii)
    }
    let before = page.rows
    page.send(listKey("c"))
    #expect(says ? page.rows[0].hasSuffix("[[ok]") : page.rows == before)
  }

  @Test func `a message keeps Copied while its words change`() throws {
    let file = File()
    let page = Page {
      VStack(spacing: 0) {
        Message(author: "Noor", time: "15:04") { Text(file.text) }
          .actions([IconAct("copy")], reveal: .always)
        Spacer()
      }
    }
    try page.click("Copy")
    file.text = "two"
    page.graph.update()
    page.graph.layoutIfNeeded()
    #expect(page.count("two") == 1)
    #expect(page.count("Copied") == 1)
    page.advance(to: 2_000)
    #expect(page.count("Copied") == 0)
  }
}
