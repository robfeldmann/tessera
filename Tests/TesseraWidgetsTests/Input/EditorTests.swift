import CustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// A composer over a button on `q`, with a field to move focus to.
@MainActor
private final class EditorApp: @MainActor Application {
  var text: String
  var submits = 0
  var acts: [String] = []
  var presses = 0
  /// What the program makes of an edited text; `nil` refuses the edit.
  var answer: (String) -> String? = \.self
  /// The editor with the props a test gives it.
  var configured: (EditorApp, Editor) -> Editor
  private(set) var applied: [InputEvent] = []

  var editor: Editor {
    let binding = Binding(
      get: { self.text },
      set: { text in
        if let answer = self.answer(text) {
          self.text = answer
        }
      })
    return configured(self, Editor(text: binding).onAction { self.acts.append($0.name) })
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      editor
      Button("Quit") { self.presses += 1 }.keyboardShortcut("q")
      Input(text: "other")
    }
  }

  init(
    _ text: String = "", _ configured: @escaping (EditorApp, Editor) -> Editor = { $1 }
  ) {
    self.text = text
    self.configured = configured
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// An `EditorApp` in a graph, driven event by event.
@MainActor
private struct Session {
  let app: EditorApp
  let graph: ViewGraph

  var node: NodeDiagnostics? {
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "editor" }
  }

  /// The caret, counted in characters.
  var cursor: DescriptionValue? { node?.viewState["cursor"] }

  var anchor: DescriptionValue? { node?.viewState["anchor"] }

  var isFocused: Bool { graph.focusedIdentity == node?.identity }

  init(_ app: EditorApp, columns: Int = 40, rows: Int = 12) {
    self.app = app
    graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ events: InputEvent...) -> [EventDisposition] {
    send(events)
  }

  @discardableResult
  func send(_ events: [InputEvent]) -> [EventDisposition] {
    events.map { event in
      let disposition = Step.run(
        app, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
      return disposition
    }
  }

  @discardableResult
  func deliver(_ name: String, _ value: DescriptionValue? = nil) throws
    -> EventDisposition
  {
    let disposition = try Step.deliver(
      DescribedEvent(name: name, value: value), to: #require(node).identity, graph: graph,
      isolation: MainActor.shared)
    graph.layoutIfNeeded()
    return disposition
  }
}

private func mouse(
  _ kind: MouseEventKind, column: Int, row: Int = 0
) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

private func click(column: Int, row: Int = 0) -> [InputEvent] {
  [
    mouse(.press(.left), column: column, row: row),
    mouse(.release(.left), column: column, row: row),
  ]
}

private func key(_ code: KeyCode, _ modifiers: Modifiers = []) -> InputEvent {
  .key(Key(code: code, modifiers: modifiers))
}

private func typed(_ text: String) -> [InputEvent] {
  text.map { key(.character($0)) }
}

@MainActor
private func host<App: Application>(
  _ make: @autoclosure @escaping @MainActor () -> App, columns: Int, rows: Int,
  _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
) async throws {
  var registry = ApplicationRegistry()
  registry.register("editor", viewports: [.desktop]) { make() }
  try await registry.withHeadlessHost(
    "editor", at: .custom(TerminalSize(columns: columns, rows: rows)), body)
}

private func lines(_ count: Int) -> String {
  (1...count).map { "line \($0)" }.joined(separator: "\n")
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Editor editing` {
  @Test
  func `keys, the pointer and described events end in the same text and caret`() throws {
    let byKey = Session(EditorApp("one\ntwo"))
    let byPointer = Session(EditorApp("one\ntwo"))
    let byEvent = Session(EditorApp("one\ntwo"))

    byKey.send(key(.up))
    byPointer.send(mouse(.press(.left), column: 4))
    try byEvent.deliver("place", .integer(3))
    for session in [byKey, byPointer, byEvent] {
      #expect(session.cursor == .integer(3))
    }

    let edits =
      typed("x") + [key(.enter), .paste("a\r\nb")] + [
        key(.left, .shift), key(.backspace),
      ]
    byKey.send(edits)
    byPointer.send(edits)
    try byEvent.deliver("insert", .string("x"))
    try byEvent.deliver("insert", .string("\n"))
    try byEvent.deliver("paste", .string("a\r\nb"))
    try byEvent.deliver("select", .name("characterBack"))
    try byEvent.deliver("delete", .name("characterBack"))

    for session in [byKey, byPointer, byEvent] {
      expectNoDifference(session.app.text, "onex\na\n\ntwo")
      #expect(session.cursor == .integer(7))
      #expect(session.app.applied.isEmpty)
    }
  }

  @Test
  func `Enter breaks the line, and with onSubmit sends where its chords break`() {
    let note = Session(EditorApp("ab"))
    let composer = Session(
      EditorApp("ab") { app, editor in editor.onSubmit { app.submits += 1 } })

    note.send(key(.enter))
    composer.send(key(.enter))
    #expect(note.app.text == "ab\n")
    #expect(composer.app.text == "ab")
    #expect(composer.app.submits == 1)

    composer.send(
      key(.character("j"), .control), key(.enter, .shift), key(.enter, .alt))
    #expect(composer.app.text == "ab\n\n\n")
    #expect(composer.app.submits == 1)
  }

  @Test
  func `letters go to the editor and not to the shortcut of a button`() {
    let session = Session(EditorApp())

    session.send(typed("quit"))

    #expect(session.app.text == "quit")
    #expect(session.app.presses == 0)
  }

  @Test
  func `Up on the first row, Down on the last and Escape go to the program`() {
    let session = Session(EditorApp("one\ntwo"))

    session.send(key(.down), key(.escape))
    #expect(session.cursor == .integer(7))
    session.send(key(.up))
    #expect(session.cursor == .integer(3))
    session.send(key(.up))

    expectNoDifference(session.app.applied, [key(.down), key(.escape), key(.up)])
  }

  @Test
  func `Tab moves focus and types nothing`() {
    let session = Session(EditorApp("ab"))
    #expect(session.isFocused)

    session.send(key(.tab))

    #expect(!session.isFocused)
    #expect(session.app.text == "ab")
  }

  @Test
  func `an edit the program does not answer changes nothing`() {
    let session = Session(EditorApp("ab\ncd"))
    session.app.answer = { _ in nil }
    session.send(key(.home, .control), key(.right))

    session.send(typed("x") + [key(.enter), .paste("y"), key(.backspace)])

    #expect(session.app.text == "ab\ncd")
    // Backspace steps over what it took and the program put back.
    #expect(session.cursor == .integer(0))
  }

  @Test
  func `a mode other than INSERT leaves every key to the program`() {
    let vim = Session(EditorApp("ab") { _, editor in editor.mode("NORMAL") })
    let insert = Session(EditorApp("ab") { _, editor in editor.mode("INSERT") })
    let keys = [key(.character("j")), key(.left), key(.backspace), key(.enter)]

    vim.send(keys)
    insert.send(typed("j"))

    #expect(vim.app.text == "ab")
    expectNoDifference(vim.app.applied, keys)
    #expect(insert.app.text == "abj")
  }

  @Test
  func `a read-only editor moves and selects and does not change`() {
    let session = Session(EditorApp("ab\ncd") { _, editor in editor.readOnly() })

    session.send(key(.home, .control), key(.right, .shift))
    session.send(typed("x") + [key(.enter), .paste("y"), key(.backspace)])

    #expect(session.app.text == "ab\ncd")
    #expect(session.cursor == .integer(1))
    #expect(session.anchor == .integer(0))
  }

  @Test
  func `Right at the end takes the ghost, and nowhere else`() {
    let session = Session(
      EditorApp("he") { app, editor in
        app.text == "he" ? editor.suggestedText("llo") : editor
      })

    session.send(key(.left), key(.right))
    #expect(session.app.text == "he")
    session.send(key(.right))

    #expect(session.app.text == "hello")
    #expect(session.cursor == .integer(5))
  }

  @Test
  func `a press past the end of a wrapped row keeps the caret on that row`()
    async throws
  {
    try await host(EditorApp("abcd efghij"), columns: 12, rows: 6) { host in
      #expect(host.screenRows[0] == "▌abcd      ▐")
      try await host.send(mouse(.press(.left), column: 8), queued: [])
      #expect(host.screen.cursor.row == 0)
      #expect(host.screen.cursor.column == 6)
    }
  }

  @Test
  func `a press on the gutter or an edge goes to an end of the row`() {
    let session = Session(
      EditorApp("one\ntwo") { _, editor in
        editor.gutter([Spans([TextSpan("1 ")]), Spans([TextSpan("2 ")])])
      })

    session.send(click(column: 1, row: 1))
    #expect(session.cursor == .integer(4))
    session.send(click(column: 39, row: 1))
    #expect(session.cursor == .integer(7))
    session.send(click(column: 0, row: 0))
    #expect(session.cursor == .integer(0))
  }

  @Test
  func `the wheel scrolls the text and leaves the caret, until the text ends`()
    async throws
  {
    let app = EditorApp(lines(6)) { _, editor in editor.lineLimit(2).cursor(0) }
    try await host(app, columns: 12, rows: 6) { host in
      #expect(host.screenRows[0] == "▌line 1   █▐")
      try await host.send(mouse(.scroll(.down), column: 2), queued: [])
      #expect(host.screenRows[0].contains("line 4"))
      try await host.send(mouse(.scroll(.down), column: 2), queued: [])
      #expect(host.screenRows[0].contains("line 5"))
      try await host.send(mouse(.scroll(.up), column: 2), queued: [])
      #expect(host.screenRows[0].contains("line 2"))
      #expect(app.text == lines(6))
      // The next key brings the caret's row back into sight.
      try await host.send(key(.right), queued: [])
      #expect(host.screenRows[0].contains("line 1"))
    }

    let session = Session(app)
    #expect(session.send(mouse(.scroll(.up), column: 2)) == [.ignored])
    #expect(session.cursor == .integer(0))
  }

  @Test
  func `the program's topline holds the scroll against the caret and the wheel`()
    async throws
  {
    let app = EditorApp(lines(6)) { _, editor in editor.lineLimit(2).topline(2) }
    try await host(app, columns: 12, rows: 6) { host in
      #expect(host.screenRows[0].contains("line 3"))
      try await host.send(key(.home, .control), queued: [])
      #expect(host.screenRows[0].contains("line 3"))
      try await host.send(mouse(.scroll(.down), column: 2), queued: [])
      #expect(host.screenRows[0].contains("line 3"))
    }
  }

  @Test
  func `an editor told not to follow its caret keeps its scroll`() async throws {
    let app = EditorApp(lines(6)) { _, editor in
      editor.lineLimit(2).followCursor(false)
    }
    try await host(app, columns: 12, rows: 6) { host in
      let first = host.screenRows[0]
      try await host.send(key(.home, .control), queued: [])
      #expect(host.screenRows[0] == first)
    }
  }

  @Test
  func `an editor of which nothing shows holds nothing`() {
    let session = Session(
      EditorApp("[docs](u)") { app, editor in
        app.text == "[docs](u)"
          ? editor.decor([
            EditorDecor(from: 0, to: 1, .hide), EditorDecor(from: 5, to: 9, .hide),
          ])
          : editor
      })

    session.send(key(.home, .control), key(.end, [.control, .shift]), key(.backspace))

    #expect(session.app.text.isEmpty)
  }

  @Test
  func `taking a ghost keeps the text a range hides`() {
    let session = Session(
      EditorApp("see [docs](u)") { app, editor in
        app.text == "see [docs](u)"
          ? editor.suggestedText(" now").decor([
            EditorDecor(from: 4, to: 5, .hide), EditorDecor(from: 9, to: 13, .hide),
          ])
          : editor
      })

    session.send(key(.right))

    #expect(session.app.text == "see [docs](u) now")
  }

  @Test
  func `the caret steps over the text a range hides`() {
    let session = Session(
      EditorApp("a **b** c") { app, editor in
        app.text.hasPrefix("a **b")
          ? editor.decor([
            EditorDecor(from: 2, to: 4, .hide),
            EditorDecor(
              from: app.text.utf16.count - 4, to: app.text.utf16.count - 2, .hide),
          ])
          : editor
      })
    session.send(key(.home, .control))

    var places: [DescriptionValue?] = []
    for _ in 0..<5 {
      session.send(key(.right))
      places.append(session.cursor)
    }

    expectNoDifference(places, [1, 4, 7, 8, 9].map { .integer($0) })
  }

  @Test
  func `a button sends its act by a click and by its key`() {
    let session = Session(
      EditorApp("ab") { _, editor in
        editor.buttons([
          EditorButton("send", text: "Send").keyboardShortcut("ctrl", "enter")
        ])
      })

    session.send(key(.enter, .control))
    session.send(click(column: 36, row: 1))

    expectNoDifference(session.app.acts, ["send", "send"])
    #expect(session.app.text == "ab")
  }

  @Test
  func `a disabled editor's buttons take neither a press nor their key`() {
    let session = Session(
      EditorApp("ab") { _, editor in
        editor.disabled().buttons([send().keyboardShortcut("ctrl", "enter")])
      })

    session.send(key(.enter, .control))
    session.send(click(column: 36, row: 1))

    #expect(session.app.acts.isEmpty)
  }

  @Test
  func `a key of the editor's does its own work and is not listed as a button's`() {
    let session = Session(
      EditorApp("ab") { _, editor in
        editor.buttons([send().keyboardShortcut("enter")])
      })
    let keys = Editor(text: "ab").buttons([send().keyboardShortcut("enter")]).declaredKeys

    session.send(key(.enter))

    #expect(session.app.text == "ab\n")
    #expect(session.app.acts.isEmpty)
    #expect(!keys.isEmpty)
    #expect(!keys.contains { $0.label == "send" })
  }

  @Test
  func `a ghost follows the caret as it types and leaves it inside the text`()
    async throws
  {
    let app = EditorApp("he") { _, editor in editor.suggestedText(" there") }
    try await host(app, columns: 20, rows: 6) { host in
      try await host.send(key(.character("y")), queued: [])
      #expect(host.screenRows[0] == "▌hey there         ▐")
      try await host.send(key(.left), queued: [])
      #expect(host.screenRows[0] == "▌hey               ▐")
    }
  }

  @Test
  func `a selection to the end of the text shows no ghost`() async throws {
    let app = EditorApp("hey") { _, editor in
      editor.cursor(3).anchor(0).suggestedText(" there")
    }
    try await host(app, columns: 20, rows: 6) { host in
      #expect(host.screenRows[0] == "▌hey               ▐")
    }
  }

  @Test(arguments: [
    (chord: ["enter"], sends: false, readonly: false, shown: false),
    (chord: ["enter"], sends: true, readonly: false, shown: true),
    (chord: ["ctrl", "enter"], sends: false, readonly: false, shown: true),
    (chord: ["ctrl", "j"], sends: false, readonly: false, shown: false),
    (chord: ["ctrl", "k"], sends: false, readonly: false, shown: false),
    (chord: ["ctrl", "k"], sends: false, readonly: true, shown: true),
    (chord: ["y"], sends: false, readonly: false, shown: false),
  ])
  func `an editor's button shows its key only where that key sends it`(
    chord: [String], sends: Bool, readonly: Bool, shown: Bool
  ) async throws {
    func app(_ chord: [String]) -> EditorApp {
      EditorApp("ab") { app, editor in
        let editor = editor.readOnly(readonly)
          .buttons([send().keyboardShortcut(chord)])
        return sends ? editor.onSubmit { app.submits += 1 } : editor
      }
    }

    var bare = ""
    try await host(app([]), columns: 40, rows: 6) { host in
      bare = host.screenRows[1]
    }
    let keyed = app(chord)
    try await host(keyed, columns: 40, rows: 6) { host in
      #expect((host.screenRows[1] != bare) == shown)

      let pattern = try #require(KeyPattern(chord: chord))
      try await host.send(key(pattern.code, pattern.modifiers), queued: [])
      // Enter that submits does what the button that shows it does.
      #expect(keyed.acts.count + keyed.submits == (shown ? 1 : 0))
    }
  }

  @Test(arguments: [EditorButtonPlaceLook.drawn, .inside], 1...8)
  func `a ring has a top and a bottom or neither, at any height`(
    place: EditorButtonPlaceLook, height: Int
  ) async throws {
    var looks = KindLooks()
    looks.editorButtonPlace = place
    let app = ViewApp { [looks] in
      Editor(text: "abc").buttons([send()])
        .editorStyle(.field)
        .environment(\.kindLooks, looks)
        .frame(height: height)
    }

    try await host(app, columns: 20, rows: height) { host in
      let starts = host.screenRows.compactMap(\.first)
      let tops = starts.count { "╭┏".contains($0) }
      let bottoms = starts.count { "╰┗".contains($0) }
      #expect(tops == bottoms, "\(host.screenRows)")
      #expect(tops == (height < 4 ? 0 : 1), "\(host.screenRows)")
    }
  }

  @Test
  func `moving the caret or selecting takes no row from under a ghost`()
    async throws
  {
    let app = EditorApp("hello there") { _, editor in editor.suggestedText(" and on") }
    try await host(app, columns: 14, rows: 8) { host in
      let rest = host.screenRows
      #expect(rest[1].contains("and on"))

      try await host.send(key(.left), queued: [])
      #expect(!host.screenRows[1].contains("and on"))
      #expect(host.screenRows[2...] == rest[2...])

      try await host.send(key(.right, .shift), queued: [])
      #expect(!host.screenRows[1].contains("and on"))
      #expect(host.screenRows[2...] == rest[2...])
    }
  }

  @Test
  func `an accent spelled another way as the width changes keeps the caret`()
    async throws
  {
    let app = EditorApp("\u{E9} z") { app, editor in
      editor.gutter(app.text.hasSuffix("x") ? ["1"] : [])
    }
    app.answer = { (text: String) in text.replacing("\u{E9}", with: "e\u{301}") }
    try await host(app, columns: 40, rows: 6) { host in
      try await host.send(key(.character("x")), queued: [])
      #expect(app.text.hasSameBytes(as: "e\u{301} zx"))
      #expect(host.screenRows.contains { $0.contains("e\u{301} zx") })

      try await host.send(key(.character("y")), queued: [])
      #expect(app.text.hasSameBytes(as: "e\u{301} zxy"))
    }
  }

  @Test
  func `taking focus shows the ghost in the rows it already had`() async throws {
    let app = ViewApp {
      VStack(spacing: 0) {
        Input(text: "first")
        Editor(text: "hello there").suggestedText(" and on")
        Editor(text: "").placeholder("Say").suggestedText("hi")
        Text("below")
      }
    }
    try await host(app, columns: 14, rows: 8) { host in
      let rest = host.screenRows
      #expect(rest[1].contains("hello there"))
      #expect(!rest[2].contains("and on"))
      #expect(rest[3].contains("Say"))
      #expect(rest[4].contains("below"))

      try await host.send(key(.tab), queued: [])
      #expect(host.screenRows[2].contains("and on"))
      #expect(host.screenRows[4] == rest[4])

      try await host.send(key(.tab), queued: [])
      #expect(host.screenRows[3].contains("hi"))
      #expect(!host.screenRows[3].contains("Say"))
      #expect(host.screenRows[4] == rest[4])
    }
  }

  @Test
  func `the wheel off the text or under the program's topline is for what holds it`() {
    let buttons = Session(
      EditorApp(lines(6)) { _, editor in
        editor.lineLimit(2).cursor(0).buttons([send()])
      })
    #expect(buttons.send(mouse(.scroll(.down), column: 2, row: 2)) == [.ignored])
    #expect(buttons.send(mouse(.scroll(.down), column: 2, row: 1)) == [.handled])

    let held = Session(
      EditorApp(lines(6)) { _, editor in editor.lineLimit(2).topline(2) })
    #expect(held.send(mouse(.scroll(.down), column: 2)) == [.ignored])
  }

  @Test
  func `a ring without room for its three rows leaves the text its row`() async throws {
    let app = ViewApp { Editor(text: "abc").editorStyle(.field).frame(height: 1) }
    try await host(app, columns: 10, rows: 1) { host in
      #expect(host.screenRows == ["▌abc     ▐"])
    }
  }

  @Test
  func `a given height scrolls to the caret as a cap on the rows does`() async throws {
    let app = ViewApp { Editor(text: lines(6)).frame(height: 2) }
    try await host(app, columns: 12, rows: 2) { host in
      #expect(host.screenRows[0].contains("line 5"))
      #expect(host.screenRows[1].contains("line 6"))
    }
  }

  @Test(arguments: [(24, "▌1 one"), (23, "▌one ")])
  func `the gutter drops under twenty-four cells`(columns: Int, start: String)
    async throws
  {
    let app = ViewApp { Editor(text: "one").gutter(gutter(1)) }
    try await host(app, columns: columns, rows: 2) { host in
      #expect(host.screenRows[0].hasPrefix(start))
    }
  }

  @Test
  func `buttons wrap between whole buttons, and around the mode chip`() async throws {
    let buttons = [EditorButton("a", text: "Alpha"), EditorButton("b", text: "Beta")]
    let alone = ViewApp { Editor(text: "x").buttons(buttons) }
    try await host(alone, columns: 20, rows: 4) { host in
      #expect(host.screenRows[1].contains("[Alpha] [Beta]"))
    }
    let chipped = ViewApp { Editor(text: "x").mode("INSERT").buttons(buttons) }
    try await host(chipped, columns: 20, rows: 4) { host in
      #expect(host.screenRows[1].contains("INSERT"))
      #expect(host.screenRows[1].contains("Alpha"))
      #expect(host.screenRows[2].contains("[Beta]"))
    }
  }

  @Test
  func `virtual text follows the last row its line wraps to`() async throws {
    let app = ViewApp { Editor(text: "aaaa bbbb cccc").virtualText([Spans(": int")]) }
    try await host(app, columns: 12, rows: 3) { host in
      #expect(host.screenRows[0] == "▌aaaa bbbb ▐")
      #expect(host.screenRows[1].hasPrefix("▌cccc: int"))
    }
  }

  @Test
  func `a line after hidden lines keeps its own number`() async throws {
    let app = ViewApp {
      Editor(text: "one\ntwo\nthree").gutter(gutter(3))
        .decor([EditorDecor(from: 4, to: 8, .hide)])
    }
    try await host(app, columns: 30, rows: 3) { host in
      #expect(host.screenRows[0].hasPrefix("▌1 one"))
      #expect(host.screenRows[1].hasPrefix("▌3 three"))
    }
  }

  @Test
  func `a key in a long text lays out only the line it changes`() {
    let text = Array(
      repeating: "a line of words that wraps once in a narrow editor", count: 10_000
    ).joined(separator: "\n")
    var written = text
    var editor = Editor(text: text).onChange { written = $0 }
    var state = editor.makeViewState()
    let size = TerminalSize(columns: 40, rows: 12)
    editor.laidOut = LaidOutGeometry(
      size: size, visible: Rect(origin: TerminalPosition(column: 0, row: 0), size: size),
      charset: .unicode)
    editor.reconcile(&state, isFocused: true)
    #expect(state.rows.linesLaidOut == 10_000)

    _ = editor.receive(
      DescribedEvent(name: "insert", value: .string("x")), state: &state)
    editor.text = written
    editor.reconcile(&state, isFocused: true)

    #expect(written == text + "x")
    #expect(state.rows.linesLaidOut == 10_001)

    _ = editor.receive(
      DescribedEvent(name: "move", value: .name("rowUp")), state: &state)
    #expect(state.rows.linesLaidOut == 10_001)
  }

  @Test
  func `a key in a long text beside another view lays out only the line it changes`()
    async throws
  {
    let app = BesideApp()
    try await host(app, columns: 60, rows: 12) { host in
      let first = app.count.lines
      try await host.send(key(.character("x")))
      // Once for each width the stack asked for, and never the whole text again.
      #expect(
        (1...8).contains(app.count.lines - first),
        "\(app.count.lines - first) of \(first)")
      try await host.send(key(.character("x")))
      #expect((1...16).contains(app.count.lines - first))
    }
  }

  @Test(arguments: [1, 2, 3, 4] as [UInt64])
  func `random edits agree with a plain model, the caret on the cell it stands before`(
    seed: UInt64
  ) async throws {
    let app = EditorApp("") { _, editor in editor.lineLimit(4) }
    let pieces = ["a", "b", " ", " ", "word", "好", "e\u{301}", "\n"]
    try await host(app, columns: 12, rows: 8) { host in
      var random = Generator(seed: seed)
      var model: [Character] = []
      var caret = 0
      for step in 0..<150 {
        let event: InputEvent
        switch random.next() % 10 {
        case 0, 1, 2, 3:
          let piece = pieces[Int(random.next() % UInt64(pieces.count))]
          event = .paste(piece)
          model.insert(contentsOf: piece, at: caret)
          caret += piece.count
        case 4:
          event = key(.backspace)
          if caret > 0 {
            caret -= 1
            model.remove(at: caret)
          }
        case 5:
          event = key(.delete)
          if caret < model.count {
            model.remove(at: caret)
          }
        case 6:
          event = key(.left)
          caret = max(caret - 1, 0)
        case 7:
          event = key(.right)
          caret = min(caret + 1, model.count)
        case 8:
          event = key(.home, .control)
          caret = 0
        default:
          event = key(.end, .control)
          caret = model.count
        }
        try await host.send(event, queued: [])

        try #require(app.text == String(model), "seed \(seed), step \(step)")
        // A wrapped row drops the spaces that start a line before a word wider than the
        // row, as `Text` does, so a caret among them has no cell of its own.
        if caret < model.count, model[caret] == " ",
          model[..<caret].reversed().prefix(while: { $0 != "\n" }).allSatisfy({
            $0 == " "
          })
        {
          continue
        }
        let cursor = host.screen.cursor
        let under = host.screen.rows[cursor.row][cursor.column].cell.character
        let expected: Character =
          caret < model.count && model[caret] != "\n" ? model[caret] : " "
        try #require(
          under == expected,
          "seed \(seed), step \(step):\n\(host.screenRows.joined(separator: "\n"))")
      }
    }
  }
}

/// One view as a whole program.
@MainActor
private final class ViewApp<Content: View>: @MainActor Application {
  let content: () -> Content

  var body: some View { content() }

  init(_ content: @escaping () -> Content) {
    self.content = content
  }

  func apply(_ event: InputEvent) {}
}

private func gutter(_ lines: Int) -> [Spans] {
  (1...lines).map { Spans([TextSpan("\($0) ")]) }
}

private func send(_ title: String = "Send") -> EditorButton {
  EditorButton("send", text: title)
}

/// The cells of an editor over a program's text, which note what they have laid out.
private struct CountedCells: Equatable, LeafView {
  typealias Body = Never

  final class Count {
    var lines = 0
  }

  let cells: EditorCells
  let count: Count

  init(_ text: String, count: Count) {
    let entry = TextEntry(text)
    cells = EditorCells(
      model: EditorModel(
        entry: entry, state: TextEntryState(entry),
        surface: EditorSurface(text, decorations: [], ghost: ""),
        status: TextEntryStatus()))
    self.count = count
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.cells == rhs.cells
  }

  func makeState() -> EditorRows {
    cells.makeState()
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout EditorRows, environment: EnvironmentValues
  ) -> TerminalSize {
    defer { count.lines = state.linesLaidOut }
    return cells.sizeThatFits(proposal, state: &state, environment: environment)
  }

  func render(
    in region: inout RenderRegion, state: inout EditorRows, environment: EnvironmentValues
  ) {
    cells.render(in: &region, state: &state, environment: environment)
    count.lines = state.linesLaidOut
  }
}

/// An editor's text beside another view, which a key lengthens.
@MainActor
private final class BesideApp: @MainActor Application {
  var text = Array(
    repeating: "a line of words that wraps once in a narrow editor", count: 1_000
  ).joined(separator: "\n")
  let count = CountedCells.Count()

  var body: some View {
    VStack {
      HStack {
        CountedCells(text, count: count)
        Text("beside")
      }
      Text("under")
    }
  }

  func apply(_ event: InputEvent) {
    text += "x"
  }
}

/// A repeatable source of choices.
private struct Generator {
  private var state: UInt64

  init(seed: UInt64) {
    state = seed &* 0x9E37_79B9_7F4A_7C15
  }

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var value = state
    value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
    value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
    return value ^ (value >> 31)
  }
}
