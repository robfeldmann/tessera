import CustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A line, then an input or an editor, then a button.
@MainActor
private final class SelectionApp: @MainActor Application {
  var text: String
  var changes: [String] = []
  var isRefusing = false
  var acts = 0
  var isDisabled = false
  var configuredInput: (Input) -> Input = \.self
  var configuredEditor: ((Editor) -> Editor)?
  /// Whether the field is in a scroll view two rows tall, with text under it.
  var isScrolled = false
  private(set) var applied: [InputEvent] = []
  /// The keys that reached the program.
  var appliedKeys: [InputEvent] {
    applied.filter { if case .key = $0 { true } else { false } }
  }

  private var binding: Binding<String> {
    Binding(
      get: { self.text },
      set: {
        self.changes.append($0)
        if !self.isRefusing {
          self.text = $0
        }
      })
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      TesseraCore.Text("above")
      if isScrolled {
        ScrollView(.vertical) {
          VStack(alignment: .leading, spacing: 0) {
            field
            ForEach(0..<6, id: \.self) { TesseraCore.Text("line \($0)") }
          }
        }
        .frame(height: 2)
      } else {
        field
      }
      Button("Go") { self.acts += 1 }
    }
  }

  @ViewBuilder private var field: some View {
    if let configuredEditor {
      configuredEditor(Editor(binding)).disabled(isDisabled)
    } else {
      configuredInput(Input(binding)).disabled(isDisabled)
    }
  }

  init(_ text: String, isEditor: Bool = false, mode: String? = nil) {
    self.text = text
    if isEditor {
      configuredEditor = { editor in mode.map { editor.mode($0) } ?? editor }
    } else if let mode {
      configuredInput = { $0.mode(mode) }
    }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// A `SelectionApp` in a graph, driven event by event, keeping what was copied.
@MainActor
private final class Session {
  let app: SelectionApp
  let graph: ViewGraph
  private(set) var copies: [String] = []
  private var time = Duration.zero

  private var node: NodeDiagnostics? {
    graph.diagnostics.nodes.first {
      $0.viewDescription?.role == "input" || $0.viewDescription?.role == "editor"
    }
  }

  var cursor: Int? {
    guard case .integer(let cursor)? = node?.viewState["cursor"] else {
      return nil
    }
    return cursor
  }

  /// The characters of the program's text between the anchor and the caret.
  var selected: String {
    guard let cursor, case .integer(let anchor)? = node?.viewState["anchor"] else {
      return ""
    }
    let characters = Array(app.text)
    let lower = min(cursor, anchor, characters.count)
    return String(characters[lower..<min(max(cursor, anchor), characters.count)])
  }

  init(_ app: SelectionApp, columns: Int = 40, rows: Int = 12) {
    self.app = app
    graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ events: InputEvent...) -> [EventDisposition] {
    events.map { event in
      let disposition = Step.run(
        app, graph: graph, event: event, time: time, isolation: MainActor.shared)
      if let request = graph.takeCopyRequest(), request.isAccepted {
        copies.append(request.text)
      }
      graph.layoutIfNeeded()
      return disposition
    }
  }

  /// Lets so much time pass that the next press is the first of its own.
  func wait() {
    time += .seconds(5)
  }

  /// Presses at `from` and drags through `cells`, then lets go at the last.
  func drag(_ from: (Int, Int), _ cells: (Int, Int)...) {
    wait()
    send(mouse(.press(.left), from))
    for cell in cells {
      send(mouse(.drag(.left), cell))
    }
    send(mouse(.release(.left), cells.last ?? from))
  }

  /// Presses `cell` `count` times in a row and holds the last press.
  func press(_ cell: (Int, Int), count: Int) {
    wait()
    for _ in 1..<max(count, 1) {
      send(mouse(.press(.left), cell), mouse(.release(.left), cell))
    }
    send(mouse(.press(.left), cell))
  }

  /// Clicks `cell` `count` times in a row.
  func click(_ cell: (Int, Int), count: Int = 1, _ modifiers: Modifiers = []) {
    wait()
    for _ in 0..<count {
      send(mouse(.press(.left), cell, modifiers), mouse(.release(.left), cell, modifiers))
    }
  }

  /// Puts the focus on the field with the caret at the start of its text, then selects
  /// all of it with keys.
  func selectAll() {
    click((1, 1))
    send(key(.home, .control), key(.end, [.control, .shift]))
  }
}

private func mouse(
  _ kind: MouseEventKind, _ cell: (column: Int, row: Int), _ modifiers: Modifiers = []
) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: kind, position: TerminalPosition(column: cell.column, row: cell.row),
      modifiers: modifiers))
}

private func key(_ code: KeyCode, _ modifiers: Modifiers = []) -> InputEvent {
  .key(Key(code: code, modifiers: modifiers))
}

private let copyKeys: [InputEvent] = [
  key(.character("c"), .super),
  key(.character("w"), .alt),
  key(.character("c"), [.control, .shift]),
  key(.insert, .control),
  key(.character("c"), .control),
]

/// What a program applies for `keys`: Ctrl-ч, where a US layout has X, is Ctrl-X.
private func standing(for keys: [InputEvent]) -> [InputEvent] {
  keys.map { event in
    if case .key(let key) = event, key.code == .character("ч") {
      .key(Key(code: .character("x"), modifiers: key.modifiers))
    } else {
      event
    }
  }
}

private let cutKeys: [InputEvent] = [
  key(.character("x"), .super),
  key(.character("x"), .control),
  key(.delete, .shift),
  otherScript("ч", inPlaceOf: "x"),
]

/// Ctrl with `character`, on the key where a US layout has `latin`.
private func otherScript(_ character: Character, inPlaceOf latin: Character) -> InputEvent
{
  .key(
    Key(
      code: .character(character), modifiers: .control, baseLayoutCode: .character(latin))
  )
}

private let family = "👨‍👩‍👧‍👦"

private func repeated(_ code: KeyCode, _ modifiers: Modifiers) -> InputEvent {
  var press = Key(code: code, modifiers: modifiers)
  press.kind = .repeat
  return .key(press)
}

// The field stands in row 1, and its text starts in column 1.
@MainActor
struct TextSelectionTests {
  @Test
  func `a drag selects from the press to the character under the pointer`() {
    let session = Session(SelectionApp("a好\(family)bc"))

    session.drag((1, 1), (2, 1))
    #expect(session.selected == "a")
    // The right half of the wide character and of the emoji stand on them still.
    session.drag((1, 1), (3, 1))
    #expect(session.selected == "a")
    session.drag((1, 1), (4, 1))
    #expect(session.selected == "a好")
    session.drag((1, 1), (5, 1))
    #expect(session.selected == "a好")
    session.drag((1, 1), (6, 1))
    #expect(session.selected == "a好\(family)")
    session.drag((7, 1), (2, 1))
    #expect(session.selected == "好\(family)b")
  }

  @Test
  func `a drag past an end of an input scrolls its text`() {
    let text = "0123456789abcdefghijklmnopqrstuvwxyz"
    let session = Session(SelectionApp(text), columns: 14)

    session.click((2, 1))
    session.send(key(.home))
    session.wait()
    session.send(mouse(.press(.left), (2, 1)), mouse(.drag(.left), (13, 1)))
    let first = session.cursor ?? 0
    session.send(mouse(.drag(.left), (13, 1)))
    #expect((session.cursor ?? 0) > first)
    session.send(mouse(.drag(.left), (60, 1)), mouse(.release(.left), (60, 1)))
    #expect(session.cursor == text.count)

    // Scrolled to the end, a drag left of the text brings earlier characters.
    session.click((3, 1))
    let pressed = session.cursor ?? 0
    session.wait()
    session.send(mouse(.press(.left), (3, 1)), mouse(.drag(.left), (0, 1)))
    let once = session.cursor ?? 0
    session.send(mouse(.drag(.left), (0, 1)))
    #expect(once < pressed)
    #expect((session.cursor ?? 0) < once)
    #expect(session.selected.count == pressed - (session.cursor ?? 0))
  }

  @Test
  func `a drag above or below an editor scrolls its rows`() {
    let app = SelectionApp((0..<20).map { "line \($0)" }.joined(separator: "\n"))
    app.configuredEditor = { $0.maxLines(3) }
    let session = Session(app)

    session.click((1, 1))
    session.send(key(.home, .control))
    session.wait()
    session.send(mouse(.press(.left), (1, 1)), mouse(.drag(.left), (1, 8)))
    let once = session.cursor ?? 0
    session.send(mouse(.drag(.left), (1, 8)))
    #expect(once > 0)
    #expect((session.cursor ?? 0) > once)
    #expect(session.selected.hasPrefix("line 0\nline 1\n"))
    let lowest = session.cursor ?? 0
    // Back above the first row of the editor, on the line over it.
    session.send(mouse(.drag(.left), (1, 0)))
    let upper = session.cursor ?? 0
    session.send(mouse(.drag(.left), (1, 0)))
    #expect(upper < lowest)
    #expect((session.cursor ?? 0) < upper)
  }

  @Test
  func `a double click selects a word and a drag after it takes whole words`() {
    let session = Session(SelectionApp("alpha beta gamma \(family) done"))

    session.click((9, 1), count: 2)
    #expect(session.selected == "beta")
    session.wait()
    session.send(
      mouse(.press(.left), (9, 1)), mouse(.release(.left), (9, 1)),
      mouse(.press(.left), (9, 1)), mouse(.drag(.left), (13, 1)))
    #expect(session.selected == "beta gamma")
    session.send(mouse(.drag(.left), (2, 1)), mouse(.release(.left), (2, 1)))
    #expect(session.selected == "alpha beta")
    // An emoji is a word, as it is to the word keys.
    session.click((18, 1), count: 2)
    #expect(session.selected == family)
    // What lies between two words is taken whole.
    session.click((6, 1), count: 2)
    #expect(session.selected == " ")
  }

  @Test
  func `a triple click selects the whole text of an input`() {
    let session = Session(SelectionApp("alpha beta gamma"))

    session.click((9, 1), count: 3)
    #expect(session.selected == "alpha beta gamma")
  }

  @Test
  func `a triple click selects a logical line of an editor and a drag takes lines`() {
    let app = SelectionApp("zero\none two three four\nlast")
    app.configuredEditor = \.self
    let session = Session(app, columns: 12)

    // The second row of the wrapped line.
    session.click((2, 3), count: 3)
    #expect(session.selected == "one two three four")
    session.wait()
    for _ in 0..<2 {
      session.send(mouse(.press(.left), (2, 3)), mouse(.release(.left), (2, 3)))
    }
    session.send(mouse(.press(.left), (2, 3)), mouse(.drag(.left), (2, 5)))
    #expect(session.selected == "one two three four\nlast")
    session.send(mouse(.drag(.left), (2, 1)))
    #expect(session.selected == "zero\none two three four")
  }

  @Test
  func `shift with a press extends the selection to the character pressed`() {
    let session = Session(SelectionApp("alpha beta gamma"))

    session.click((3, 1))
    session.click((9, 1), .shift)
    #expect(session.selected == "pha be")
    session.click((1, 1), .shift)
    #expect(session.selected == "al")
  }

  @Test
  func `a disabled field takes no selection`() {
    let app = SelectionApp("alpha beta")
    app.isDisabled = true
    let session = Session(app)

    session.drag((1, 1), (6, 1))
    session.click((2, 1), count: 2)
    #expect(session.selected.isEmpty)
  }

  @Test
  func `a read-only field selects and copies and does not cut`() {
    let app = SelectionApp("alpha beta")
    app.configuredInput = { $0.readonly() }
    let session = Session(app)

    session.drag((1, 1), (6, 1))
    #expect(
      session.send(cutKeys[0], cutKeys[1], cutKeys[2]) == [
        .ignored, .ignored, .ignored,
      ])
    #expect(session.send(key(.character("c"), .control)) == [.handled])
    #expect(session.copies == ["alpha"])
    #expect(app.text == "alpha beta")
  }

  @Test
  func `a drag that starts beside the text selects nothing`() {
    let app = SelectionApp("alpha beta")
    app.configuredInput = { $0.clear().prefix("to") }
    let session = Session(app, columns: 30)

    // The prefix, then the clear mark at the far end.
    session.drag((1, 1), (9, 1))
    #expect(session.selected.isEmpty)
    session.drag((28, 1), (6, 1))
    #expect(session.selected.isEmpty)
    #expect(app.text == "alpha beta")

    let gutter = SelectionApp("alpha beta")
    gutter.configuredEditor = { $0.gutter(["1"]) }
    let editor = Session(gutter)
    editor.drag((1, 1), (8, 1))
    #expect(editor.selected.isEmpty)
    editor.drag((2, 1), (7, 1))
    #expect(editor.selected == "alpha")
  }

  @Test
  func `a selection never takes part of what decor hides`() {
    let app = SelectionApp("see **bold** now")
    app.configuredEditor = {
      $0.decor([
        EditorDecor(from: 4, to: 6, .hide), EditorDecor(from: 10, to: 12, .hide),
      ])
    }
    let session = Session(app)

    // "see bold now" shows: from its start to the middle of `bold`.
    session.drag((1, 1), (7, 1))
    session.send(key(.character("c"), .control))
    #expect(session.copies == ["see bo"])
    session.click((6, 1), count: 2)
    session.send(key(.character("c"), .control))
    #expect(session.copies == ["see bo", "bold"])
  }

  @Test
  func `a drag that leaves the field stays its own and scrolls nothing around it`() {
    let app = SelectionApp("alpha beta")
    app.isScrolled = true
    let session = Session(app)

    session.drag((1, 1), (6, 7))
    #expect(session.selected == "alpha")
    // The field is where it was, so a press there still finds it.
    session.click((9, 1))
    #expect(session.cursor == 8)
  }

  @Test
  func `a drag cut short leaves a selection of the text`() {
    let app = SelectionApp("alpha beta gamma")
    let session = Session(app)

    session.send(mouse(.press(.left), (12, 1)), mouse(.drag(.left), (15, 1)))
    // The program takes the text away mid-drag, and no release comes.
    app.text = "al"
    // The field has no use for this key; it is what lets the program draw again.
    session.send(key(.function(5)))
    session.send(mouse(.drag(.left), (1, 1)))
    #expect(session.selected == "al")
    session.wait()
    session.send(mouse(.press(.left), (2, 1)), mouse(.release(.left), (2, 1)))
    #expect(session.selected.isEmpty)
    #expect(session.cursor == 1)
  }

  @Test(
    arguments: copyKeys + [
      otherScript("с", inPlaceOf: "c"), otherScript("ψ", inPlaceOf: "c"),
    ])
  private func `a copy key copies the selection and leaves it`(_ press: InputEvent) {
    let app = SelectionApp("a好\(family)bc")
    let session = Session(app)
    session.selectAll()

    #expect(session.send(press) == [.handled])
    #expect(session.copies == ["a好\(family)bc"])
    #expect(session.selected == "a好\(family)bc")
    #expect(app.changes.isEmpty)
  }

  @Test(arguments: cutKeys, [false, true])
  private func `a cut key takes the selection out as one edit`(
    _ press: InputEvent, _ isEditor: Bool
  ) {
    let app = SelectionApp("alpha 好\(family) gamma", isEditor: isEditor)
    let session = Session(app)

    session.drag((7, 1), (11, 1))
    #expect(session.send(press) == [.handled])
    #expect(session.copies == ["好\(family)"])
    #expect(app.changes == ["alpha  gamma"])
    #expect(session.cursor == 6)
    #expect(session.selected.isEmpty)
  }

  @Test(arguments: [false, true])
  func `a refused copy or cut changes nothing`(_ isEditor: Bool) {
    let app = SelectionApp("alpha beta", isEditor: isEditor)
    let session = Session(app)
    session.selectAll()
    session.graph.clipboardLimit = nil

    #expect(session.send(cutKeys[1], copyKeys[0]) == [.handled, .handled])
    #expect(app.changes.isEmpty)
    #expect(session.selected == "alpha beta")
  }

  @Test
  func `with nothing selected the copy and cut keys go on to the program`() {
    let app = SelectionApp("alpha beta")
    let session = Session(app)
    session.click((3, 1))

    let keys = copyKeys + cutKeys
    #expect(keys.map { session.send($0)[0] } == keys.map { _ in .ignored })
    #expect(app.applied.suffix(keys.count) == standing(for: keys)[...])
    #expect(app.changes.isEmpty)
  }

  @Test
  func `ctrl-c in a dialog copies a selection and otherwise goes on`() {
    let app = DialogApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 60, rows: 12))
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()
    func send(_ event: InputEvent) -> EventDisposition {
      let disposition = Step.run(
        app, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
      return disposition
    }

    #expect(send(key(.character("c"), .control)) == .ignored)
    #expect(app.applied == [key(.character("c"), .control)])
    _ = send(key(.home, .shift))
    #expect(send(key(.character("c"), .control)) == .handled)
    #expect(graph.takeCopyRequest()?.text == "draft")
    #expect(app.applied.count == 1)
  }

  @Test
  func `a secret is neither copied nor cut`() {
    let app = SelectionApp("hunter two")
    app.configuredInput = { $0.secret() }
    let session = Session(app)

    session.drag((1, 1), (4, 1))
    #expect(session.selected == "hun")
    // Dots show no words.
    session.click((2, 1), count: 2)
    #expect(session.selected == "hunter two")
    for isShown in [false, true] {
      if isShown {
        session.send(key(.character("r"), .control))
      }
      let keys = copyKeys.dropLast() + cutKeys
      #expect(keys.map { session.send($0)[0] } == keys.map { _ in .ignored })
      // Ctrl-C over a selection is taken, so it does not end the program.
      #expect(session.send(key(.character("c"), .control)) == [.handled])
    }
    #expect(session.copies.isEmpty)
    #expect(app.text == "hunter two")
  }

  @Test
  func `a copy has line breaks between lines and none where a line wraps`() {
    let app = SelectionApp("one two three four\nlast")
    app.configuredEditor = \.self
    let session = Session(app, columns: 12)

    session.drag((1, 1), (5, 4))
    session.send(key(.character("c"), .control))
    #expect(session.copies == ["one two three four\nlast"])
  }

  @Test
  func `a key a button names is the text's only while text is selected`() {
    let app = SelectionApp("alpha beta")
    var runs = 0
    app.configuredEditor = {
      $0.buttons([EditorButton("send", text: "Send").keyboardShortcut("ctrl", "x")])
        .onAction { _ in runs += 1 }
    }
    let session = Session(app)
    session.click((1, 1))

    session.send(key(.character("x"), .control))
    #expect(runs == 1)
    session.drag((1, 1), (6, 1))
    session.send(key(.character("x"), .control))
    #expect(runs == 1)
    #expect(session.copies == ["alpha"])
  }

  @Test
  func `a button goes on showing its key while text is selected`() async throws {
    let app = SelectionApp("alpha beta")
    app.configuredEditor = {
      $0.buttons([EditorButton("send", text: "Send").keyboardShortcut("ctrl", "x")])
    }
    func buttonRow(after events: [InputEvent]) async throws -> String? {
      try await listScreen(of: { app }, columns: 40, rows: 12, keys: events).textRows
        .first { $0.contains("Send") }
    }

    let atRest = try await buttonRow(after: [mouse(.press(.left), (1, 1))])
    let selected = try await buttonRow(after: [
      mouse(.press(.left), (1, 1)), mouse(.drag(.left), (6, 1)),
    ])
    #expect(atRest?.lowercased().contains("x") == true)
    #expect(selected == atRest)
  }

  @Test(arguments: [false, true])
  func `a cut of all that shows keeps the hidden text`(_ isEditor: Bool) {
    let app = SelectionApp("[label](https://internal)")
    let hidden = [
      EditorDecor(from: 0, to: 1, .hide), EditorDecor(from: 6, to: 25, .hide),
    ]
    if isEditor {
      app.configuredEditor = { $0.decor(hidden) }
    } else {
      app.configuredInput = { $0.decor(hidden) }
    }
    let session = Session(app)

    session.click((2, 1), count: 2)
    session.send(key(.character("x"), .control))
    #expect(session.copies == ["label"])
    #expect(app.text == "[](https://internal)")
  }

  // "alpha beta gamma": `beta` starts in column 7.
  @Test(arguments: [false, true], [1, 2, 3])
  func `text put before the anchor moves a drag with it`(_ isEditor: Bool, _ clicks: Int)
  {
    let text = "alpha beta gamma"
    let app = SelectionApp(text, isEditor: isEditor)
    let session = Session(app)

    session.press((7, 1), count: clicks)
    session.send(mouse(.drag(.left), (11, 1)))
    app.text = "log: " + text
    session.send(key(.function(5)))
    session.send(mouse(.drag(.left), (16, 1)))
    #expect(session.selected == ["beta", "beta ", "log: " + text][clicks - 1])
  }

  @Test(arguments: [1, 2])
  func `a drag goes on over a text that lost its first line`(_ clicks: Int) {
    let app = SelectionApp("old 1\nold 2\nkeep me here\nlast one")
    app.configuredEditor = { $0.readonly() }
    let session = Session(app)

    session.press((1, 3), count: clicks)
    session.send(mouse(.drag(.left), (5, 3)))
    app.text = "old 2\nkeep me here\nlast one"
    session.send(key(.function(5)))
    session.send(mouse(.drag(.left), (5, 2)), mouse(.release(.left), (5, 2)))
    session.send(key(.character("c"), .control))
    #expect(session.copies == [["keep", "keep "][clicks - 1]])
  }

  // "one two three": `two` starts in column 5 and `three` in column 9, and column 14 is
  // past the end.
  @Test(arguments: [false, true], [1, 2])
  func `text appended during a drag that began at the end is not selected`(
    _ isEditor: Bool, _ clicks: Int
  ) {
    let app = SelectionApp("one two three", isEditor: isEditor)
    let session = Session(app)

    session.press((clicks == 1 ? 14 : 10, 1), count: clicks)
    session.send(mouse(.drag(.left), (clicks == 1 ? 9 : 6, 1)))
    let selected = ["three", "two three"][clicks - 1]
    #expect(session.selected == selected)
    app.text = "one two three four"
    session.send(key(.function(5)))
    #expect(session.selected == selected)
    session.send(mouse(.drag(.left), (clicks == 1 ? 9 : 6, 1)))
    #expect(session.selected == selected)
  }

  @Test(arguments: [false, true])
  func `a selection stays at the old end as text is appended, and a caret alone follows`(
    _ isEditor: Bool
  ) {
    let app = SelectionApp("one two three", isEditor: isEditor)
    let session = Session(app)

    session.drag((9, 1), (14, 1))
    app.text = "one two three four"
    session.send(key(.function(5)))
    #expect(session.selected == "three")

    session.click((30, 1))
    app.text = "one two three four five"
    session.send(key(.function(5)))
    #expect(session.cursor == app.text.count)
    #expect(session.selected.isEmpty)
  }

  @Test(arguments: [1, 2])
  func `a selection stays on its text as a log drops its first line and appends one`(
    _ clicks: Int
  ) {
    let app = SelectionApp("old 1\nold 2\nkeep me here\nlast one")
    app.configuredEditor = { $0.readonly() }
    let session = Session(app)

    session.press((1, 3), count: clicks)
    session.send(mouse(.drag(.left), (5, 3)))
    app.text = "old 2\nkeep me here\nlast one\nnew line"
    session.send(key(.function(5)))
    #expect(session.selected == ["keep", "keep "][clicks - 1])
    session.send(mouse(.drag(.left), (5, 2)))
    #expect(session.selected == ["keep", "keep "][clicks - 1])
  }

  @Test(arguments: [false, true])
  func `a selection stays on its text as text is put before and after it`(
    _ isEditor: Bool
  ) {
    let app = SelectionApp("alpha beta gamma", isEditor: isEditor)
    let session = Session(app)

    session.click((8, 1), count: 2)
    app.text = "zz alpha beta gamma!"
    session.send(key(.function(5)))
    #expect(session.selected == "beta")
  }

  // Lines that repeat can be matched in more than one place.
  @Test
  func `of repeated lines the fewest are taken to have been dropped or put before`() {
    let log = SelectionApp("go\nab\nab\n", isEditor: true)
    let logSession = Session(log)

    logSession.drag((1, 3), (3, 3))
    log.text = "ab\nab\nend\n"
    logSession.send(key(.function(5)))
    #expect(logSession.selected == "ab")
    #expect(logSession.cursor == 5)

    let field = SelectionApp("ab")
    let fieldSession = Session(field)

    fieldSession.drag((1, 1), (3, 1))
    field.text = "> ab ab <"
    fieldSession.send(key(.function(5)))
    #expect(fieldSession.selected == "ab")
    #expect(fieldSession.cursor == 4)
  }

  @Test
  func `a word drag turns back past the word it began on, also a changed one`() {
    let app = SelectionApp("alpha beta gamma")
    let session = Session(app)

    session.press((8, 1), count: 2)
    session.send(mouse(.drag(.left), (13, 1)))
    #expect(session.selected == "beta gamma")
    app.text = "log: alpha beta gamma"
    session.send(key(.function(5)))
    session.send(mouse(.drag(.left), (8, 1)))
    #expect(session.selected == "alpha beta")

    app.text = "log: alpha BETA gamma"
    session.send(key(.function(5)))
    session.send(mouse(.drag(.left), (18, 1)))
    #expect(session.selected == "BETA gamma")

    app.text = "log: alpha gamma"
    session.send(key(.function(5)))
    session.send(mouse(.drag(.left), (13, 1)))
    #expect(session.selected == "gamma")
    session.send(mouse(.drag(.left), (1, 1)))
    #expect(session.selected == "log: alpha ")
  }

  @Test
  func `a word drag outlives a change that would end its word before it begins`() {
    let app = SelectionApp("a b. cd z")
    let session = Session(app)

    session.press((6, 1), count: 2)
    app.text = "a Q!!!!! z"
    session.send(key(.function(5)))
    session.send(mouse(.drag(.left), (1, 1)))
    #expect(session.selected == "a Q!!")
  }

  @Test
  func `a word drag from an empty line keeps the line's place`() {
    let app = SelectionApp("one\n\ntwo words", isEditor: true)
    let session = Session(app)

    session.press((1, 2), count: 2)
    session.send(mouse(.drag(.left), (6, 3)))
    #expect(session.selected == "\ntwo words")
    session.send(mouse(.drag(.left), (1, 1)))
    #expect(session.selected == "one\n")
    app.text = "zero\none\n\ntwo words"
    session.send(key(.function(5)))
    session.send(mouse(.drag(.left), (6, 4)))
    #expect(session.selected == "\ntwo words")
  }

  @Test
  func `a drag goes on from the caret a key left, and a new press begins afresh`() {
    let session = Session(SelectionApp("alpha beta gamma"))

    session.press((8, 1), count: 2)
    session.send(key(.left), mouse(.drag(.left), (1, 1)))
    #expect(session.selected == "alpha ")
    session.send(mouse(.release(.left), (1, 1)))

    session.press((13, 1), count: 2)
    session.send(mouse(.drag(.left), (8, 1)), mouse(.release(.left), (8, 1)))
    #expect(session.selected == "beta gamma")
    session.drag((1, 1), (4, 1))
    #expect(session.selected == "alp")
  }

  @Test
  func `shift with a press extends from where the program's change left the anchor`() {
    let app = SelectionApp("alpha beta gamma")
    let session = Session(app)

    session.click((8, 1), count: 2)
    app.text = "log: alpha beta gamma"
    session.send(key(.function(5)))
    session.click((20, 1), .shift)
    #expect(session.selected == "beta gam")
  }

  @Test
  func `a word drag goes on from its word after the program refused a cut`() {
    let app = SelectionApp("alpha beta gamma")
    app.isRefusing = true
    let session = Session(app)

    session.press((8, 1), count: 2)
    session.send(key(.character("x"), .control), key(.function(5)))
    session.send(mouse(.drag(.left), (1, 1)))
    #expect(app.changes == ["alpha  gamma"])
    #expect(session.selected == "alpha beta")
  }

  // "**aa** bb cc" shows as "aa bb cc".
  @Test
  func `a word drag over hidden text follows a change just before its word`() {
    let app = SelectionApp("**aa** bb cc")
    app.configuredEditor = {
      $0.decor([
        EditorDecor(from: 0, to: 2, .hide), EditorDecor(from: 4, to: 6, .hide),
      ])
    }
    let session = Session(app)

    session.press((7, 1), count: 2)
    app.text = "**aa** bbXX cc"
    session.send(key(.function(5)))
    session.send(mouse(.drag(.left), (1, 1)), key(.character("c"), .control))
    #expect(session.copies == ["aa bbXX cc"])
  }

  @Test
  func `a word drag extends over text around what decor hides`() {
    let app = SelectionApp("see **bold** now")
    app.configuredEditor = {
      $0.decor([
        EditorDecor(from: 4, to: 6, .hide), EditorDecor(from: 10, to: 12, .hide),
      ])
    }
    let session = Session(app)

    session.press((6, 1), count: 2)
    session.send(mouse(.drag(.left), (1, 1)), key(.character("c"), .control))
    session.send(mouse(.drag(.left), (11, 1)), key(.character("c"), .control))
    #expect(session.copies == ["see bold", "bold now"])
  }

  @Test(arguments: [false, true])
  func `the repeats of a held cut key stay the text's`(_ isEditor: Bool) {
    let app = SelectionApp("alpha beta", isEditor: isEditor)
    var runs = 0
    if isEditor {
      app.configuredEditor = {
        $0.buttons([EditorButton("send", text: "Send").keyboardShortcut("ctrl", "x")])
          .onAction { _ in runs += 1 }
      }
    }
    let session = Session(app)
    session.drag((1, 1), (6, 1))

    let held = repeated(.character("x"), .control)
    #expect(
      session.send(key(.character("x"), .control), held, held) == [
        .handled, .handled, .handled,
      ])
    #expect(session.copies == ["alpha"])
    #expect(app.changes == [" beta"])
    #expect(runs == 0)
    #expect(app.appliedKeys.isEmpty)
  }

  @Test(arguments: [false, true])
  func `a repeated cut key of a field that cannot be cut is the program's`(
    _ isSecret: Bool
  ) {
    let app = SelectionApp("alpha beta")
    app.configuredInput = { isSecret ? $0.secret() : $0.readonly() }
    let session = Session(app)
    session.click((2, 1))

    #expect(session.send(repeated(.character("x"), .control)) == [.ignored])
    #expect(app.appliedKeys.count == 1)
  }

  @Test(arguments: [nil, "INSERT", "NORMAL", "VISUAL"], [false, true])
  func `with nothing selected every such key is the program's in every mode`(
    _ mode: String?, _ isEditor: Bool
  ) {
    let app = SelectionApp("alpha beta", isEditor: isEditor, mode: mode)
    let session = Session(app)
    session.click((3, 1))

    let keys = copyKeys + cutKeys
    #expect(keys.map { session.send($0)[0] } == keys.map { _ in .ignored })
    #expect(app.appliedKeys == standing(for: keys))
    #expect(app.changes.isEmpty)
  }

  @Test(arguments: ["NORMAL", "VISUAL"], [false, true])
  func `outside insert mode a selection is copied and not cut`(
    _ mode: String, _ isEditor: Bool
  ) {
    let app = SelectionApp("alpha beta", isEditor: isEditor, mode: mode)
    let session = Session(app)
    session.drag((1, 1), (6, 1))

    #expect(copyKeys.map { session.send($0)[0] } == copyKeys.map { _ in .handled })
    #expect(session.copies == copyKeys.map { _ in "alpha" })
    let held = cutKeys + [repeated(.character("x"), .control)]
    #expect(held.map { session.send($0)[0] } == held.map { _ in .ignored })
    #expect(app.changes.isEmpty)
    #expect(session.selected == "alpha")
  }

  // In 12 columns "one two three four" wraps after "one two ".
  @Test
  func `a double click past a wrapped row takes what ends that row`() {
    let app = SelectionApp("one two three four", isEditor: true)
    let session = Session(app, columns: 12)

    session.click((10, 1), count: 2)
    #expect(session.selected == " ")
  }

  @Test
  func `a drag past a wrapped row leaves the caret on that row`() {
    let app = SelectionApp("one two three four", isEditor: true)
    let session = Session(app, columns: 12)

    session.drag((1, 1), (10, 1))
    #expect(session.cursor == 8)
    session.send(key(.home))
    #expect(session.cursor == 0)
  }

  @Test(arguments: [DescriptionValue.name("word"), .string("word")])
  func `a surface names the unit of a selection either way`(_ unit: DescriptionValue) {
    let event = DescribedEvent(
      name: "select",
      value: .record(["anchor": .integer(1), "cursor": .integer(4), "by": unit]))

    #expect(
      TextEntryEvent(event) == .span(TextEditSpan(anchor: 1, head: 4, unit: .word)))
  }
}

/// A field in a modal overlay.
@MainActor
private final class DialogApp: @MainActor Application {
  var text = "draft"
  private(set) var applied: [InputEvent] = []

  var body: some View {
    TesseraCore.Text("page")
      .overlay {
        Overlay("Rename") {
          Input(Binding(get: { self.text }, set: { self.text = $0 }))
        } end: {
        } foot: {
        }
        .modal()
      }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}
