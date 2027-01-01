import CustomDump
import Foundation
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A field over a button on `q`, with a second field to move focus to.
@MainActor
private final class InputApp: @MainActor Application {
  var text: String
  var submits = 0
  var acts: [String] = []
  var presses = 0
  /// What the program makes of an edited text; `nil` refuses the edit.
  var answer: (String) -> String? = \.self
  /// The field with the props a test gives it.
  var configured: (InputApp, Input) -> Input = { _, input in input }
  var characterLimit: Int?
  private(set) var applied: [InputEvent] = []

  var field: Input {
    let binding = Binding(
      get: { self.text },
      set: { text in
        if let answer = self.answer(text) {
          self.text = answer
        }
      })
    return configured(self, Input(text: binding).onAction { self.acts.append($0.name) })
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      field.characterLimit(characterLimit)
      Button("Quit") { self.presses += 1 }.keyboardShortcut("q")
      Input(text: "other")
    }
  }

  init(_ text: String = "", _ configured: @escaping (InputApp, Input) -> Input = { $1 }) {
    self.text = text
    self.configured = configured
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// An `InputApp` in a graph, driven event by event.
@MainActor
private struct Session {
  let app: InputApp
  let graph: ViewGraph

  /// The state the field describes: its caret, its anchor, and whether a secret shows.
  var state: [String: DescriptionValue] {
    var state = node?.viewState ?? [:]
    state["disabled"] = nil
    return state
  }

  var node: NodeDiagnostics? {
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "input" }
  }

  /// The caret, counted in characters.
  var cursor: DescriptionValue? { state["cursor"] }

  var isFocused: Bool { graph.focusedIdentity == node?.identity }

  init(_ app: InputApp, columns: Int = 40) {
    self.app = app
    graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: columns, rows: 3))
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

  /// Presses the left button in the field's row at `column` and lets it go at `end`.
  @discardableResult
  func click(_ column: Int, releasedAt end: Int? = nil) -> [EventDisposition] {
    send(
      mouse(.press(.left), column: column),
      mouse(.release(.left), column: end ?? column))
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

  /// The columns of the field's row that belong to `part`.
  func rect(_ part: String) throws -> Range<Int> {
    let parts = try graph.describedParts()[#require(node).identity] ?? []
    let rect = try #require(parts.first { $0.label == part }?.rect)
    return rect.origin.column..<(rect.origin.column + rect.size.columns)
  }
}

private func mouse(_ kind: MouseEventKind, column: Int, row: Int = 0) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

private func key(_ code: KeyCode, _ modifiers: Modifiers = []) -> InputEvent {
  .key(Key(code: code, modifiers: modifiers))
}

private func typed(_ text: String) -> [InputEvent] {
  text.map { key(.character($0)) }
}

/// A letter with a combining accent, an emoji of four joined people, and a wide character.
private let accented = "e\u{301}"
private let family = "👨‍👩‍👧‍👦"
private let wide = "好"

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Input editing` {
  @Test
  func `keys, the pointer and described events end in the same text and caret`() throws {
    let start = "a\(accented)\(family)\(wide) end"
    let byKey = Session(
      InputApp(start) { app, input in input.onSubmit { app.submits += 1 } })
    let byPointer = Session(
      InputApp(start) { app, input in input.onSubmit { app.submits += 1 } })
    let byEvent = Session(
      InputApp(start) { app, input in input.onSubmit { app.submits += 1 } })

    byKey.send(key(.home), key(.right), key(.right), key(.right))
    byPointer.send(mouse(.press(.left), column: 5))
    try byEvent.deliver("place", .integer(3))
    #expect(byKey.cursor == .integer(3))
    #expect(byPointer.cursor == .integer(3))
    #expect(byEvent.cursor == .integer(3))

    byKey.send(typed("x") + [.paste("1\n2")] + [key(.right, .shift), key(.backspace)])
    byPointer.send(
      typed("x") + [.paste("1\n2")] + [key(.right, .shift), key(.backspace)])
    try byEvent.deliver("insert", .string("x"))
    try byEvent.deliver("paste", .string("1\n2"))
    try byEvent.deliver("select", .name("characterForward"))
    #expect(byEvent.state["anchor"] == .integer(7))
    try byEvent.deliver("delete", .name("characterBack"))
    byKey.send(key(.enter))
    byPointer.send(key(.enter))
    try byEvent.deliver("submit")

    for session in [byKey, byPointer, byEvent] {
      #expect(session.app.text == "a\(accented)\(family)x1 2 end")
      #expect(session.app.submits == 1)
      #expect(session.cursor == .integer(7))
      #expect(session.app.applied.isEmpty)
    }
  }

  @Test
  func `a letter goes to the field and not to the shortcut of a button`() {
    let session = Session(InputApp())

    session.send(typed("quit"))

    #expect(session.app.text == "quit")
    #expect(session.app.presses == 0)
  }

  @Test
  func `the program's answer to an edit is what the field holds`() {
    let session = Session(InputApp("ab"))
    session.app.answer = { $0.contains("1") ? nil : $0.uppercased() }

    session.send([key(.end)] + typed("1"))
    #expect(session.app.text == "ab")
    #expect(session.cursor == .integer(2))

    session.send(typed("c"))
    #expect(session.app.text == "ABC")
    #expect(session.cursor == .integer(3))
  }

  @Test
  func `a caret the program gives moves the field's once, when it changes`() {
    var cursor = 1
    let session = Session(InputApp("abcd") { _, input in input.cursor(cursor) })
    #expect(session.cursor == .integer(1))

    session.send(key(.end))
    #expect(session.cursor == .integer(4))
    session.send(typed("e"))
    #expect(session.cursor == .integer(5))

    cursor = 2
    session.graph.update()
    #expect(session.cursor == .integer(2))
  }

  @Test
  func `Enter submits when the program says how and is its key otherwise`() {
    let plain = Session(InputApp("a"))
    let submitting = Session(
      InputApp("a") { app, input in input.onSubmit { app.submits += 1 } })

    #expect(plain.send(key(.enter)) == [.ignored])
    #expect(plain.app.applied == [key(.enter)])
    #expect(submitting.send(key(.enter)) == [.handled])
    #expect(submitting.app.submits == 1)
    #expect(submitting.app.text == "a")
  }

  @Test
  func `an event that submits is not taken when the program does not say how`() throws {
    let plain = Session(InputApp("a"))
    let submitting = Session(
      InputApp("a") { app, input in input.onSubmit { app.submits += 1 } })

    #expect(try plain.deliver("submit") == .ignored)
    #expect(try submitting.deliver("submit") == .handled)
    #expect(submitting.app.submits == 1)
    func offersEnter(_ session: Session) -> Bool {
      session.graph.keyDeclarations().contains {
        $0.node == session.node?.identity && $0.declaration.key.matches(Key(code: .enter))
      }
    }
    #expect(!offersEnter(plain))
    #expect(offersEnter(submitting))
  }

  @Test
  func `a key of the field is the field's when a button names it too`() {
    let session = Session(
      InputApp("4") { _, input in
        input.stepper().buttons([
          EditorButton("history", text: "History").keyboardShortcut("up")
        ])
      })

    #expect(session.send(key(.up)) == [.handled])
    #expect(session.app.acts == ["inc"])
    let labels = session.graph.keyDeclarations()
      .filter { $0.declaration.key.matches(Key(code: .up)) }
      .map(\.declaration.label)
    expectNoDifference(labels, ["increase"])
  }

  @Test
  func `the caret moves over the text that shows and typing keeps what is hidden`() {
    let session = Session(
      InputApp("!git status") { _, input in
        input.decor([EditorDecor(from: 0, to: 1, .hide)])
      })

    session.send([key(.home)] + typed("x"))
    #expect(session.app.text == "!xgit status")
    session.click(1)
    #expect(session.cursor == .integer(1))
    session.click(4)
    #expect(session.cursor == .integer(4))
  }

  @Test
  func `a field that shows nothing holds nothing once a person deletes in it`() {
    let link = "[label](https://internal)"
    let hiding = { (app: InputApp, input: Input) in
      app.text == link
        ? input.decor([
          EditorDecor(from: 0, to: 1, .hide), EditorDecor(from: 6, to: 25, .hide),
        ]) : input
    }
    let selection = [key(.home), key(.end, .shift)]

    let deleted = Session(InputApp(link, hiding))
    deleted.send(selection + [key(.backspace)])
    #expect(deleted.app.text.isEmpty)
    deleted.send(typed("x"))
    #expect(deleted.app.text == "x")

    let typedOver = Session(InputApp(link, hiding))
    typedOver.send(selection + typed("x"))
    #expect(typedOver.app.text == "x")

    let mode = Session(
      InputApp("!l") { app, input in
        app.text.hasPrefix("!")
          ? input.decor([EditorDecor(from: 0, to: 1, .hide)]) : input
      })
    mode.send(key(.backspace))
    #expect(mode.app.text.isEmpty)

    mode.app.text = "!"
    mode.graph.update()
    mode.send(key(.backspace))
    #expect(mode.app.text.isEmpty)
  }

  @Test
  func `Escape clears a field with a mark and text and is the program's otherwise`() {
    let session = Session(InputApp("a") { _, input in input.clearable() })
    #expect(session.send(key(.escape)) == [.handled])
    #expect(session.app.acts == ["clear"])
    #expect(session.app.text.isEmpty)

    #expect(session.send(key(.escape)) == [.ignored])

    let unmarked = Session(InputApp("a"))
    #expect(unmarked.send(key(.escape)) == [.ignored])
  }

  @Test(arguments: [false, true])
  func `clearing a bound field writes the empty text once`(byPress: Bool) throws {
    var changes: [String] = []
    let session = Session(
      InputApp("abc") { _, input in input.clearable().onChange { changes.append($0) } })
    if byPress {
      session.click(try session.rect("clear").lowerBound)
    } else {
      #expect(session.send(key(.escape)) == [.handled])
    }

    #expect(session.app.text.isEmpty)
    #expect(changes == [""])
    #expect(session.app.acts == ["clear"])
    session.send(typed("x"))
    #expect(session.app.text == "x")
  }

  @Test
  func `a cleared field takes the clear back`() {
    let session = Session(InputApp("abc") { _, input in input.clearable() })
    session.send(key(.escape))
    session.send(key(.character("_"), .control))
    #expect(session.app.text == "abc")
  }

  @Test
  func `a cleared secret and a cleared limited field are empty`() {
    let secret = Session(InputApp("abc") { _, input in input.secret().clearable() })
    secret.send(key(.escape))
    #expect(secret.app.text.isEmpty)
    #expect(secret.send(key(.character("_"), .control)) == [.ignored])
    #expect(secret.app.text.isEmpty)

    let app = InputApp("abcdef") { _, input in input.clearable() }
    app.characterLimit = 3
    let limited = Session(app)
    limited.send(key(.escape))
    #expect(app.text.isEmpty)
  }

  @Test
  func `a binding that refuses or changes the cleared text has the last word`() {
    let refusing = Session(InputApp("abc") { _, input in input.clearable() })
    refusing.app.answer = { $0.isEmpty ? nil : $0 }
    refusing.send(key(.escape))
    #expect(refusing.app.text == "abc")
    refusing.send([key(.end)] + typed("d"))
    #expect(refusing.app.text == "abcd")

    let changing = Session(InputApp("abc") { _, input in input.clearable() })
    changing.app.answer = { $0.isEmpty ? "0" : $0 }
    changing.send(key(.escape))
    #expect(changing.app.text == "0")
    changing.send(typed("1"))
    #expect(changing.app.text == "01")
  }

  @Test(arguments: [false, true])
  func `clearing a field made with a plain value reports the empty text, then the clear`(
    byPress: Bool
  ) throws {
    var heard: [String] = []
    var text = "abc"
    let app = InputApp()
    let graph = ViewGraph(
      root: {
        Input(text: text).clearable()
          .onChange {
            heard.append("changed \($0)")
            text = $0
          }
          .onAction { heard.append($0.name) }
      }, size: TerminalSize(columns: 20, rows: 1))
    graph.layoutIfNeeded()
    if byPress {
      let mark = TerminalPosition(column: 18, row: 0)
      for kind: MouseEventKind in [.press(.left), .release(.left)] {
        _ = Step.run(
          app, graph: graph, event: .mouse(MouseEvent(kind: kind, position: mark)),
          isolation: MainActor.shared)
        graph.layoutIfNeeded()
      }
    } else {
      _ = Step.run(
        app, graph: graph, event: key(.escape), isolation: MainActor.shared)
    }

    #expect(heard == ["changed ", "clear"])
    #expect(text.isEmpty)
  }

  @Test
  func `the arrows step a stepper and are the program's otherwise`() {
    let stepper = Session(InputApp("4") { _, input in input.stepper() })
    let plain = Session(InputApp("4"))

    #expect(
      stepper.send(key(.up), key(.down), key(.up)) == [.handled, .handled, .handled])
    #expect(stepper.app.acts == ["inc", "dec", "inc"])
    #expect(plain.send(key(.up), key(.down)) == [.ignored, .ignored])
  }

  @Test
  func `Right at the end takes the ghost`() {
    let session = Session(
      InputApp("dep") { app, input in
        app.text == "dep" ? input.suggestedText("loy") : input
      })

    session.send(key(.left), key(.right))
    #expect(session.app.text == "dep")
    session.send(key(.right))
    #expect(session.app.text == "deploy")
    #expect(session.cursor == .integer(6))
  }

  @Test
  func `a read-only field moves and selects, and its editing keys are the program's`() {
    let session = Session(
      InputApp("abc") { _, input in input.readOnly().clearable().stepper() })

    #expect(session.isFocused)
    #expect(session.send(key(.end), key(.left, .shift)) == [.handled, .handled])
    #expect(session.state["anchor"] == .integer(3))
    #expect(
      session.send(key(.backspace), .paste("x"), key(.escape), key(.up))
        == [.ignored, .ignored, .ignored, .ignored])
    session.send(typed("q"))
    #expect(session.app.presses == 1)
    #expect(session.app.text == "abc")
    #expect(session.app.acts.isEmpty)
  }

  @Test
  func `a read-only field takes no event that would change its text`() throws {
    let session = Session(InputApp("abc") { _, input in input.readOnly().clearable() })

    #expect(try session.deliver("insert", .string("x")) == .ignored)
    #expect(try session.deliver("change", .string("x")) == .ignored)
    #expect(try session.deliver("action", .name("clear")) == .ignored)
    #expect(session.app.text == "abc")
    #expect(session.app.acts.isEmpty)
    let parts = try session.graph.describedParts()[#require(session.node).identity] ?? []
    #expect(!parts.contains { $0.label == "clear" })
  }

  @Test
  func `a disabled field takes no focus, no key and no press`() {
    let session = Session(InputApp("abc") { _, input in input.disabled().clearable() })

    #expect(!session.isFocused)
    #expect(session.click(2) == [.ignored, .ignored])
    #expect(!session.isFocused)
    #expect(
      session.graph.keyDeclarations().allSatisfy { $0.node != session.node?.identity })
    #expect(session.app.text == "abc")
  }

  @Test
  func `the buttons of a disabled field take no press and no key`() throws {
    func session(isDisabled: Bool) -> Session {
      Session(
        InputApp("abc") { _, input in
          input.disabled(isDisabled)
            .buttons([EditorButton("send", text: "Send").keyboardShortcut("s")])
        })
    }
    let enabled = session(isDisabled: false)
    let disabled = session(isDisabled: true)

    // The button ends the row.
    enabled.click(36)
    disabled.click(36)
    disabled.send(typed("s"))

    #expect(enabled.app.acts == ["send"])
    #expect(disabled.app.acts.isEmpty)
    #expect(try disabled.deliver("click", .name("send")) == .ignored)
  }

  @Test
  func `the legend lists the keys of what the field offers`() {
    let session = Session(
      InputApp("abc") { _, input in
        input.clearable().stepper().secret().onSubmit {}
          .buttons([EditorButton("send", text: "Send").keyboardShortcut("cmd", "s")])
      })
    let identity = session.node?.identity
    let labels = session.graph.keyDeclarations()
      .filter { $0.node == identity && $0.declaration.isListed }
      .map(\.declaration.label)

    expectNoDifference(
      labels, ["submit", "show or hide", "increase", "decrease", "clear", "send"])
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Input pointer` {
  @Test
  func `a press puts the caret before the character under it, or at the nearer end`() {
    let session = Session(
      InputApp("a\(accented)\(family)\(wide)b") { _, input in
        input.prefix("https://").suffix(".com")
      })
    let start = 10
    for (column, place) in [
      (start, 0), (start + 1, 1), (start + 2, 2), (start + 3, 2), (start + 4, 3),
      (start + 5, 3), (start + 6, 4), (start + 7, 5), (3, 0), (0, 0), (39, 5), (36, 5),
    ] {
      session.send(mouse(.press(.left), column: column))
      #expect(session.cursor == .integer(place), "column \(column)")
    }
  }

  @Test
  func `the clear mark acts when let go on it and moves focus`() throws {
    let session = Session(InputApp("abc") { _, input in input.clearable() })
    session.send(key(.tab))
    #expect(!session.isFocused)
    let mark = try session.rect("clear").lowerBound

    session.click(mark, releasedAt: 2)
    #expect(session.isFocused)
    #expect(session.app.acts.isEmpty)
    session.click(mark)
    #expect(session.app.acts == ["clear"])
  }

  @Test
  func `the halves of a stepper step up and down`() throws {
    let session = Session(InputApp("4") { _, input in input.stepper() })
    let up = try session.rect("inc")
    let down = try session.rect("dec")
    #expect(up.count == 3)
    #expect(down.count == 3)

    session.click(up.lowerBound)
    session.click(down.upperBound - 1)
    session.click(up.lowerBound, releasedAt: down.lowerBound)
    #expect(session.app.acts == ["inc", "dec"])
  }

  @Test
  func `the reveal word shows a secret and hides it`() throws {
    let session = Session(InputApp("abc") { _, input in input.secret() })
    let word = try session.rect("reveal").lowerBound

    session.click(word)
    #expect(session.state["shown"] == .bool(true))
    session.click(word)
    #expect(session.state["shown"] == .bool(false))
    session.send(key(.character("r"), .control))
    #expect(session.state["shown"] == .bool(true))
    #expect(session.app.text == "abc")
  }

  @Test
  func `the wheel stays with what holds the field`() {
    let session = Session(InputApp("abcdef"))
    session.send(key(.end))

    #expect(session.send(mouse(.scroll(.down), column: 3)) == [.ignored])
  }
}

/// A field whose text runs past its cells, with a counter after them.
@MainActor
private final class CountedApp: @MainActor Application {
  var text = "0123456789abcdef"

  var body: some View {
    Input(text: Binding(get: { self.text }, set: { self.text = $0 })).characterLimit(100)
  }

  func apply(_ event: InputEvent) {}
}

/// A field above text in a scroll view two rows tall, over a button on `q`.
@MainActor
private final class ScrolledApp: @MainActor Application {
  var text = "ab"
  var presses = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ScrollView(.vertical) {
        VStack(alignment: .leading, spacing: 0) {
          Input(text: Binding(get: { self.text }, set: { self.text = $0 }))
          ForEach(0..<6, id: \.self) { TextRows("line \($0)") }
        }
      }
      .frame(height: 2)
      Button("Quit") { self.presses += 1 }.keyboardShortcut("q")
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Input on a screen` {
  private func host<App: Application>(
    _ make: @autoclosure @escaping @MainActor () -> App, columns: Int, rows: Int,
    _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
  ) async throws {
    var registry = ApplicationRegistry()
    registry.register("input", viewports: [.desktop]) { make() }
    try await registry.withHeadlessHost(
      "input", at: .custom(TerminalSize(columns: columns, rows: rows)), body)
  }

  @Test
  func `a long text scrolls to the caret and back to its start when focus leaves`()
    async throws
  {
    try await host(InputApp("0123456789abcdef"), columns: 12, rows: 3) { host in
      try await host.send(key(.end), queued: [])
      #expect(host.screenRows[0] == "▌789abcdef ▐")
      #expect(host.screen.cursor.column == 10)
      try await host.send(key(.left), queued: [])
      #expect(host.screenRows[0] == "▌789abcdef ▐")
      #expect(host.screen.cursor.column == 9)
      try await host.send(key(.home), queued: [])
      #expect(host.screenRows[0] == "▌0123456789▐")
      #expect(host.screen.cursor.column == 1)
      try await host.send(key(.end), queued: [key(.tab)])
      #expect(host.screenRows[0] == "│012345678…│")
    }
  }

  @Test
  func `the caret counts no cell for a character that is not drawn`() async throws {
    let app = InputApp("ab\u{202E}cd\u{2028}ef")
    try await host(app, columns: 12, rows: 3) { host in
      try await host.send(key(.end), queued: [])
      #expect(host.screenRows[0] == "▌abcdef    ▐")
      #expect(host.screen.cursor.column == 7)
      // A press on `c` types after the override, which the text keeps.
      try await host.send(mouse(.press(.left), column: 3), queued: [])
      try await host.send(mouse(.release(.left), column: 3), queued: [])
      try await host.send(key(.character("x")), queued: [])
      #expect(host.screenRows[0] == "▌abxcdef   ▐")
      #expect(app.text == "ab\u{202E}xcd\u{2028}ef")
    }
  }

  @Test
  func `a caret that moves within the cells beside a counter scrolls nothing`()
    async throws
  {
    try await host(CountedApp(), columns: 14, rows: 1) { host in
      try await host.send(key(.end), queued: [])
      let atEnd = host.screenRows[0]
      #expect(atEnd.contains("f  84"))
      for _ in 0..<3 {
        try await host.send(key(.left), queued: [])
        #expect(host.screenRows[0] == atEnd)
      }
    }
  }

  @Test
  func `an empty field names its keys until a person is in it`() async throws {
    try await host(
      InputApp { _, input in input.keyCaps("/") }, columns: 20, rows: 3
    ) { host in
      #expect(!host.screenRows[0].contains("/"))
      try await host.send(key(.tab), queued: [])
      #expect(host.screenRows[0].contains("/"))
      try await host.send(key(.tab, .shift), queued: [])
      #expect(!host.screenRows[0].contains("/"))
    }
  }

  @Test
  func `a suffix leaves the row rather than leave the text under eight cells`()
    async throws
  {
    func row(columns: Int) async throws -> String {
      var row = ""
      try await host(
        InputApp("0123456789") { _, input in input.suffix("ms") }, columns: columns,
        rows: 3
      ) { row = $0.screenRows[0] }
      return row
    }

    #expect(try await row(columns: 14).contains("ms"))
    #expect(try await !row(columns: 13).contains("ms"))
  }

  /// Whether the terminal was last told to show its cursor.
  private func showsCursor(_ host: any ScenarioHost) async -> Bool {
    let written = await String(bytes: host.writtenBytes(), encoding: .utf8) ?? ""
    return written.components(separatedBy: "\u{1B}[?25").last?.first == "h"
  }

  @Test
  func `a focused field out of sight shows no cursor and still takes its letters`()
    async throws
  {
    let app = ScrolledApp()
    try await host(app, columns: 20, rows: 4) { host in
      #expect(await showsCursor(host))
      for _ in 0..<3 {
        try await host.send(mouse(.scroll(.down), column: 2), queued: [])
      }
      #expect(!host.screenRows[0].contains("ab"))
      #expect(await !showsCursor(host))
      try await host.send(key(.character("q")), queued: [])
      #expect(app.text == "abq")
      #expect(app.presses == 0)
    }
  }
}
