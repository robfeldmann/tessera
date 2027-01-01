import Observation
import Synchronization
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// What a message told its program.
@MainActor
private final class Heard {
  var lines: [String] = []
}

/// A message by `author` with two actions that the pointer brings and one reaction, whose
/// words are one row.
@MainActor
private func answerable(
  _ heard: Heard, author: String = "Noor", isMine: Bool = false
) -> some View {
  Message(author: author) { Text("High water.") }
    .actions([IconAct("copy"), IconAct("reply")])
    .reactions([MessageReaction("Good", count: 1).on(isMine)])
    .onAction { heard.lines.append($0.name) }
    .onChange { heard.lines.append("\($0) \($1 ? "on" : "off")") }
}

/// How often the words of a ``CountedWords`` were read.
private final class Reads: Sendable {
  private let reads = Atomic(0)

  var total: Int { reads.load(ordering: .relaxed) }

  func note() {
    reads.add(1, ordering: .relaxed)
  }
}

/// Words that say when they are read.
private struct CountedWords: _CopyableTextView {
  let reads: Reads
  /// Whether they answer that there are words without reading them.
  var isKnown = false

  var copyableText: String {
    reads.note()
    return "High water."
  }

  var hasCopyableText: Bool { isKnown || !copyableText.isEmpty }

  var body: some View { Text("High water.") }
}

/// What a program changes under the message.
@MainActor @Observable
private final class Program {
  var acts: [String]

  init(_ acts: [String]) {
    self.acts = acts
  }
}

/// A view that takes the keys and does nothing with them, for a message to be out of
/// their reach.
struct Elsewhere: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "item", label: "elsewhere")
  }

  var isFocusable: Bool { true }

  var body: some View { Text("Elsewhere") }
}

extension StyledScreen {
  /// The keys and the words of the legend.
  fileprivate var hints: [String] {
    graph.layoutIfNeeded()
    return KeyLegendEntry.entries(from: graph.keyDeclarations()).map {
      "\($0.keys.map { "\($0.code)" }.joined(separator: "/")) \($0.label)"
    }
  }

  fileprivate var labels: [String] {
    graph.layoutIfNeeded()
    return KeyLegendEntry.entries(from: graph.keyDeclarations()).map(\.label)
  }

  /// The words of the cells the cursor chip covers: those on the fill of the focus, or
  /// reversed where no fill paints.
  fileprivate var cursorText: String {
    graph.update()
    var buffer = Buffer(size: TerminalSize(columns: columns, rows: rows))
    var cursor: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { buffer in
      withUnsafeMutablePointer(to: &cursor) { cursor in
        graph.render(into: Frame(buffer: buffer, cursorPosition: cursor))
      }
    }
    let focus = EnvironmentValues().styleRoles.solid(.focus)
    var marked = ""
    for row in 0..<rows {
      for column in 0..<columns {
        let cell = buffer[row, column]
        guard
          case .grapheme(let grapheme) = cell.content,
          focus.background != .default
            ? cell.style.background == focus.background
            : cell.style.attributes.contains(.reverse)
        else {
          continue
        }
        marked += grapheme
      }
    }
    return marked.trimmingCharacters(in: .whitespaces)
  }
}

@MainActor struct `Message keys` {
  @Test func `a message with nothing to press takes no focus`() {
    let heard = Heard()
    let screen = StyledScreen(columns: 40, rows: 12) {
      VStack {
        Message(author: "Ida") { Text("Just words.") }
        answerable(heard)
      }
    }
    screen.press(.tab)
    let first = screen.graph.focusedIdentity
    screen.press(.tab)
    #expect(first != nil)
    #expect(screen.graph.focusedIdentity == first)
    #expect(screen.cursorText == "Copy")
  }

  @Test func `focus shows the actions and takes them away when it leaves`() {
    let heard = Heard()
    let screen = StyledScreen(columns: 40, rows: 12) {
      VStack {
        Elsewhere()
        answerable(heard)
      }
    }
    #expect(!screen.text.contains("Reply"))
    screen.press(.tab)
    #expect(screen.text.contains("Reply"))
    screen.press(.enter)
    screen.press(.tab)
    #expect(!screen.text.contains("Reply"))
  }

  @Test
  func `left and right walk the actions then the reactions and pass on at the ends`() {
    let heard = Heard()
    var passed: [KeyCode] = []
    let screen = StyledScreen(columns: 40, rows: 12) { answerable(heard) }
    screen.press(.tab)
    func send(_ code: KeyCode) {
      if screen.graph.dispatch(.key(Key(code: code))) != .handled {
        passed.append(code)
      }
      screen.graph.update()
      screen.graph.layoutIfNeeded()
    }
    #expect(screen.cursorText == "Copy")
    send(.left)
    #expect(screen.cursorText == "Copy")
    send(.character("l"))
    #expect(screen.cursorText == "Reply")
    send(.right)
    #expect(screen.cursorText.contains("Good 1"))
    send(.right)
    #expect(screen.cursorText.contains("Good 1"))
    send(.character("h"))
    #expect(screen.cursorText == "Reply")
    send(.up)
    #expect(passed == [.left, .right, .up])
  }

  @Test(arguments: [KeyCode.enter, .character(" ")])
  func `enter and space press what the cursor is on`(key: KeyCode) {
    let heard = Heard()
    let screen = StyledScreen(columns: 40, rows: 12) { answerable(heard) }
    screen.press(.tab)
    screen.press(.right)
    screen.press(key)
    screen.press(.right)
    screen.press(key)
    screen.press(key)
    #expect(heard.lines == ["reply", "Good on", "Good off"])
  }

  @Test(arguments: [0, 2])
  func `c copies the body wherever the cursor is`(moves: Int) {
    let heard = Heard()
    let screen = StyledScreen(columns: 40, rows: 12) { answerable(heard) }
    screen.graph.clipboardLimit = 1_000
    screen.press(.tab)
    for _ in 0..<moves {
      screen.press(.right)
    }
    screen.press(.character("c"))
    #expect(screen.graph.takeCopyRequest()?.text == "High water.")
    #expect(screen.text.contains("Copied"))
    #expect(heard.lines.isEmpty)
  }

  @Test
  func `c copies the text of each document view in the body, in reading order`() {
    let screen = StyledScreen(columns: 60, rows: 30) {
      Message(author: "Noor") {
        MarkdownView("The **tide** table:\n\n```\nhigh = 2\n```")
        ANSIText("\u{1B}[31mfail\u{1B}[0m\r\nold\rnew")
        DocumentView("# Lamp\n\nTrim the wick.")
        Diff("@@ -1 +1 @@\n-dim\n+lit")
        Diff(hunks: [DiffHunk(oldStart: 1, newStart: 1, lines: ["-a", "+b"])])
      }
      .actions([IconAct("copy")])
    }
    screen.graph.clipboardLimit = 1_000
    screen.press(.tab)
    screen.press(.character("c"))
    #expect(
      screen.graph.takeCopyRequest()?.text == """
        The **tide** table:

        ```
        high = 2
        ```
        fail
        new
        # Lamp

        Trim the wick.
        @@ -1 +1 @@
        -dim
        +lit
        @@ -1,1 +1,1 @@
        -a
        +b

        """)
  }

  @Test
  func `a body of output that shows no text declares no copy`() {
    let screen = StyledScreen(columns: 40, rows: 12) {
      Message(author: "Noor") { ANSIText("\u{1B}[0m") }
        .actions([IconAct("copy")])
    }
    screen.press(.tab)
    _ = screen.text
    #expect(!screen.labels.contains("copy"))
  }

  @Test
  func `the words of the body are read only when they are copied`() {
    let reads = Reads()
    let screen = StyledScreen(columns: 40, rows: 12) {
      ScrollView {
        Message(author: "Noor") { CountedWords(reads: reads, isKnown: true) }
          .actions([IconAct("copy")])
      }
    }
    screen.graph.clipboardLimit = 1_000
    screen.press(.tab)
    screen.press(.tab)
    _ = screen.text
    #expect(reads.total == 0)
    screen.press(.character("c"))
    #expect(screen.graph.takeCopyRequest()?.text == "High water.")
    #expect(reads.total == 1)
  }

  @Test func `the hints name what each key does where the cursor is`() {
    let heard = Heard()
    let screen = StyledScreen(columns: 40, rows: 12) { answerable(heard, isMine: true) }
    screen.press(.tab)
    #expect(screen.labels.contains("copy"))
    #expect(screen.labels.count { $0 == "copy" } == 1)
    #expect(screen.labels.count { $0 == "action" } == 1)
    screen.press(.right)
    #expect(screen.labels.contains("reply"))
    #expect(screen.labels.contains("copy"))
    screen.press(.right)
    #expect(screen.labels.contains("take back"))
    screen.press(.enter)
    #expect(screen.labels.contains("react"))
  }

  @Test func `in a focus group the arrows along a message and between them differ`() {
    let heard = Heard()
    let screen = StyledScreen(columns: 40, rows: 12) {
      VStack(spacing: 0) {
        answerable(heard)
        answerable(heard, author: "Omar")
      }
      .focusGroup()
    }
    screen.press(.tab)
    #expect(screen.hints.contains("right action"))
    #expect(screen.hints.contains("down move"))
  }

  @Test func `a press nothing takes up has no hint`() {
    let screen = StyledScreen(columns: 40, rows: 12) {
      Message(author: "Noor") { Text("High water.") }
        .actions([IconAct("reply")])
        .reactions([MessageReaction("Good", count: 1)])
        .onChange { _, _ in }
    }
    screen.press(.tab)
    #expect(screen.cursorText == "Reply")
    #expect(screen.labels == ["action"])
    #expect(screen.graph.dispatch(.key(Key(code: .enter))) != .handled)
  }

  @Test func `a view in the body that has the keys keeps them from the message`() {
    let heard = Heard()
    let screen = StyledScreen(columns: 40, rows: 12) {
      Message(author: "Noor") {
        Elsewhere()
      }
      .actions([IconAct("copy"), IconAct("reply")])
      .onAction { heard.lines.append($0.name) }
    }
    screen.press(.tab)
    #expect(!screen.labels.contains("move"))
    screen.press(.enter)
    screen.press(.character("c"))
    #expect(heard.lines.isEmpty)
  }

  @Test(arguments: [listProbe, listProbeASCII, listNoColour, listAscii], [false, true])
  func `the cursor on a reaction is the chip of an action, and marks yours`(
    profile: TerminalProfile, isMine: Bool
  ) async throws {
    let heard = Heard()
    func screen(_ keys: [KeyCode]) async throws -> ScreenGrid {
      try await listScreen(
        of: { ListViewApp { answerable(heard, isMine: isMine) } }, columns: 40,
        rows: 12, profile: profile, keys: keys.map { .key(Key(code: $0)) })
    }
    func row(of screen: ScreenGrid) throws -> String {
      try #require(screen.textRows.first { $0.contains("Good 1") })
    }
    let atRest = try await screen([.tab])
    let onReaction = try await screen([.tab, .right, .right])
    let mark = profile.glyphs == .ascii ? "*" : "✔"
    let resting = try row(of: atRest)
    let chosen = try row(of: onReaction)
    #expect(chosen.contains("\(mark)Good 1") == isMine)
    // Nothing moves sideways when the cursor comes.
    #expect(
      chosen.range(of: "Good 1")?.lowerBound.utf16Offset(in: chosen)
        == resting.range(of: "Good 1")?.lowerBound.utf16Offset(in: resting))
    // `C` of the action under the cursor and `G` of the chip under it, each the only one.
    let onAction = styles(of: "C", in: atRest)
    #expect(!onAction.isEmpty)
    #expect(styles(of: "G", in: onReaction) == onAction)
    // Without colour yours is reversed at rest too, and the brackets tell it from the chip.
    #expect(styles(of: "G", in: atRest) != onAction || resting != chosen)
  }

  @Test func `arrows cross from message to message in a focus group`() {
    let heard = Heard()
    let screen = StyledScreen(columns: 40, rows: 20) {
      VStack {
        answerable(heard, author: "Noor")
        answerable(heard, author: "Ida")
      }
      .focusGroup()
    }
    let first = screen.graph.focusedIdentity
    screen.press(.down)
    #expect(screen.graph.focusedIdentity != first)
    screen.press(.up)
    #expect(screen.graph.focusedIdentity == first)
    // Right moves along the message and stops at its end.
    screen.press(.right)
    screen.press(.right)
    screen.press(.right)
    #expect(screen.graph.focusedIdentity == first)
  }

  @Test func `a click beside a cut message presses none of its hidden actions`() {
    let heard = Heard()
    let screen = StyledScreen(columns: 40, rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView {
          Message(author: "Noor") { Text("one\ntwo\nthree") }
            .actions([IconAct("delete"), IconAct("reply")], reveal: .always)
            .reactions([MessageReaction("Good", count: 1)])
            .onAction { heard.lines.append($0.name) }
            .onChange { text, _ in heard.lines.append(text) }
        }
        .frame(height: 4)
        Button("Send x") { heard.lines.append("send") }
        Spacer()
      }
    }
    #expect(!screen.text.contains("delete"))
    for row in 4..<12 {
      for column in 0..<40 {
        screen.tap(column: column, row: row)
      }
    }
    #expect(Set(heard.lines) == ["send"])
  }

  @Test func `enter again after the pressed action went presses no other`() {
    let heard = Heard()
    let program = Program(["retry", "delete"])
    let screen = StyledScreen(columns: 40, rows: 12) {
      Message(author: "Noor") { Text("High water.") }
        .actions(program.acts.map { IconAct(ActionName($0)) })
        .onAction { action in
          heard.lines.append(action.name)
          program.acts.removeAll { $0 == action.name }
        }
    }
    screen.press(.tab)
    screen.press(.enter)
    screen.press(.enter)
    _ = screen.graph.dispatch(.key(Key(code: .enter, kind: .repeat)))
    #expect(heard.lines == ["retry"])
    #expect(!screen.labels.contains("delete"))
    screen.press(.right)
    #expect(screen.cursorText == "Delete")
  }

  @Test func `enter again on a delete that stays does not delete again`() {
    let heard = Heard()
    let screen = StyledScreen(columns: 40, rows: 12) {
      Message(author: "Noor") { Text("High water.") }
        .actions([IconAct("reply"), IconAct("delete")])
        .onAction { heard.lines.append($0.name) }
    }
    screen.press(.tab)
    screen.press(.right)
    screen.press(.enter)
    screen.press(.enter)
    #expect(heard.lines == ["delete"])
  }

  @Test func `an action put before the cursor's does not take its place`() {
    let heard = Heard()
    let program = Program(["reply"])
    let screen = StyledScreen(columns: 40, rows: 12) {
      Message(author: "Noor") { Text("High water.") }
        .actions(program.acts.map { IconAct(ActionName($0)) })
        .onAction { heard.lines.append($0.name) }
    }
    screen.press(.tab)
    program.acts = ["delete", "reply"]
    screen.press(.enter)
    #expect(heard.lines == ["reply"])
  }

  @Test func `a message the cursor comes back to stands on one that removes nothing`() {
    let heard = Heard()
    func message(_ author: String) -> some View {
      Message(author: author) { Text("High water.") }
        .actions([IconAct("delete"), IconAct("reply")])
        .onAction { heard.lines.append("\($0.name) \(author)") }
    }
    let screen = StyledScreen(columns: 40, rows: 20) {
      VStack {
        message("a")
        message("b")
      }
      .focusGroup()
    }
    screen.press(.enter)
    screen.press(.left)
    screen.press(.down)
    screen.press(.up)
    screen.press(.enter)
    #expect(heard.lines == ["reply a", "reply a"])
  }

  @Test(arguments: [KeyCode.down, .up])
  func `the arrows show every line of a tall message`(arrow: KeyCode) {
    let tall = (1...20).map { "t\($0)." }
    let screen = StyledScreen(columns: 30, rows: 8) {
      ScrollView {
        VStack {
          Message(author: "Noor") { Text("first.") }
            .actions([IconAct("reply")]).onAction { _ in }
          Message(author: "Ida") { Text(tall.joined(separator: "\n")) }
            .actions([IconAct("reply")]).onAction { _ in }
          Message(author: "Noor") { Text("last.") }
            .actions([IconAct("reply")]).onAction { _ in }
        }
        .focusGroup()
      }
    }
    if arrow == .up {
      for _ in 0..<40 {
        screen.press(.down)
      }
    }
    var seen = Set<String>()
    for _ in 0..<40 {
      seen.formUnion(tall.filter { screen.text.contains($0) })
      screen.press(arrow)
    }
    #expect(tall.allSatisfy(seen.contains))
  }

  @Test func `a part out of sight takes no key and focus shows the start`() {
    let heard = Heard()
    let screen = StyledScreen(columns: 30, rows: 6) {
      ScrollView {
        VStack {
          Message(author: "Noor") {
            Text((1...12).map { "line \($0)" }.joined(separator: "\n"))
          }
          .actions([IconAct("reply"), IconAct("open")])
          .onAction { heard.lines.append($0.name) }
        }
        .focusGroup()
      }
    }
    screen.press(.tab)
    #expect(screen.text.contains("Noor"))
    #expect(screen.labels == ["scroll"])
    screen.press(.enter)
    screen.press(.right)
    #expect(heard.lines.isEmpty)
    #expect(screen.text.contains("Noor"))
  }

  @Test func `a message whose parts nothing answers takes no focus`() {
    let screen = StyledScreen(columns: 40, rows: 12) {
      Message(author: "Noor") { Text("High water.") }
        .actions([IconAct("reply")])
        .reactions([MessageReaction("Good", count: 1)])
    }
    screen.press(.tab)
    #expect(screen.graph.focusedIdentity == nil)
  }

  @Test(arguments: [true, false])
  func `copy is offered where there are words to copy`(hasWords: Bool) {
    let screen = StyledScreen(columns: 40, rows: 12) {
      Message(author: "Noor") {
        if hasWords {
          Text("High water.")
        } else {
          Rule()
        }
      }
      .actions([IconAct("copy")])
    }
    screen.graph.clipboardLimit = 1_000
    screen.press(.tab)
    screen.press(.character("c"))
    #expect((screen.graph.takeCopyRequest() != nil) == hasWords)
    screen.press(.right)
    #expect(screen.labels.contains("copy") == hasWords)
  }

  @Test func `a click on another message's words moves the keys to it`() throws {
    let heard = Heard()
    func message(_ author: String) -> some View {
      Message(author: author) { Text("words of \(author)") }
        .actions([IconAct("reply"), IconAct("delete")])
        .onAction { heard.lines.append("\($0.name) \(author)") }
    }
    let screen = StyledScreen(columns: 40, rows: 20) {
      VStack {
        message("a")
        message("b")
      }
      .focusGroup()
    }
    screen.press(.right)
    #expect(screen.cursorText == "Delete")
    try screen.click("words of b")
    screen.press(.enter)
    #expect(heard.lines == ["reply b"])
    try screen.click("words of a")
    screen.press(.enter)
    #expect(heard.lines == ["reply b", "reply a"])
  }

  @Test func `tab back to a message stands on nothing that removes`() {
    let heard = Heard()
    func message(_ author: String) -> some View {
      Message(author: author) { Text("High water.") }
        .actions([IconAct("reply"), IconAct("delete")])
        .onAction { heard.lines.append("\($0.name) \(author)") }
    }
    let screen = StyledScreen(columns: 40, rows: 20) {
      VStack {
        message("a")
        message("b")
      }
    }
    screen.press(.right)
    #expect(screen.cursorText == "Delete")
    screen.press(.tab)
    screen.press(.tab)
    screen.press(.enter)
    #expect(heard.lines == ["reply a"])
  }

  @Test func `an action cut off at the side takes no enter`() {
    let heard = Heard()
    let screen = StyledScreen(columns: 14, rows: 12) {
      Message(author: "Noor") { Text("High water.") }
        .actions([IconAct("copy"), IconAct("delete"), IconAct("reply")])
        .onAction { heard.lines.append($0.name) }
        .frame(width: 40, alignment: .leading)
        .frame(width: 14, alignment: .leading)
    }
    screen.press(.tab)
    screen.press(.right)
    screen.press(.right)
    #expect(!screen.text.contains("Reply"))
    screen.press(.enter)
    #expect(!heard.lines.contains("reply"))
    #expect(!screen.labels.contains("reply"))
  }

  @Test func `a message without the keys does not read its words`() {
    let first = Reads()
    let second = Reads()
    func message(_ reads: Reads) -> some View {
      Message(author: "Noor") { CountedWords(reads: reads) }
        .actions([IconAct("copy")])
    }
    let screen = StyledScreen(columns: 40, rows: 20) {
      VStack {
        message(first)
        message(second)
      }
    }
    screen.graph.clipboardLimit = 1_000
    // The first message has the keys from the start.
    #expect(first.total > 0)
    #expect(second.total == 0)
    screen.press(.tab)
    screen.graph.layoutIfNeeded()
    #expect(second.total > 0)
  }
}
