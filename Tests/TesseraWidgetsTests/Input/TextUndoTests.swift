import CustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The kinds of field whose text the tests edit.
enum UndoField: CaseIterable, Sendable {
  case editor
  case input
}

/// One field, whose text the program answers as `answer` says.
@MainActor
private final class UndoApp: @MainActor Application {
  var text: String
  /// What the program makes of an edited text; `nil` refuses the edit.
  var answer: (String) -> String? = \.self
  var configuredInput: (Input) -> Input = \.self
  var configuredEditor: (Editor) -> Editor = \.self
  private let field: UndoField
  /// The keys that reached the program.
  private(set) var passed: [Key] = []

  private var binding: Binding<String> {
    Binding(
      get: { self.text },
      set: {
        if let answer = self.answer($0) {
          self.text = answer
        }
      })
  }

  @ViewBuilder var body: some View {
    switch field {
    case .editor: configuredEditor(Editor(binding))
    case .input: configuredInput(Input(binding))
    }
  }

  init(_ text: String = "", in field: UndoField = .input) {
    self.text = text
    self.field = field
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event {
      passed.append(key)
    }
  }
}

/// An `UndoApp` in a graph, driven event by event.
@MainActor
private struct Session {
  let app: UndoApp
  let graph: ViewGraph

  var node: NodeDiagnostics? {
    graph.diagnostics.nodes.first {
      ["editor", "input"].contains($0.viewDescription?.role)
    }
  }

  var text: String { app.text }

  /// The caret, or the anchor and the caret of a selection, counted in characters.
  var caret: [Int] {
    ["anchor", "cursor"].compactMap {
      guard case .integer(let place)? = node?.viewState[$0] else {
        return nil
      }
      return place
    }
  }

  init(_ app: UndoApp, columns: Int = 40, rows: Int = 12) {
    self.app = app
    graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()
  }

  func send(_ events: InputEvent...) {
    send(events)
  }

  func send(_ events: [InputEvent]) {
    for event in events {
      _ = Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      _ = graph.takeCopyRequest()
      graph.layoutIfNeeded()
    }
  }

  func type(_ text: String) {
    send(text.map { key(.character($0)) })
  }

  /// The texts of the field after each of `count` presses of `press`.
  func texts(after count: Int, _ press: InputEvent = undo) -> [String] {
    (0..<count).map { _ in
      send(press)
      return text
    }
  }
}

private func key(
  _ code: KeyCode, _ modifiers: Modifiers = [], kind: KeyEventKind = .press
) -> InputEvent {
  .key(Key(code: code, modifiers: modifiers, kind: kind))
}

private let undo = key(.character("z"), [.control, .shift])
private let redo = key(.character("y"), .control)
private let family = "👨‍👩‍👧‍👦"

/// The rows of the screen `graph` draws, 40 cells wide.
@MainActor
private func rows(of graph: ViewGraph) -> [String] {
  let size = TerminalSize(columns: 40, rows: 12)
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<size.rows).map { row in
    String(
      (0..<size.columns).map { column -> Character in
        if case .grapheme(let text)? = buffer.cell(row: row, column: column)?.content {
          return text.first ?? " "
        }
        return " "
      })
  }
}

/// The bytes of `texts`, since strings spelled in two ways are equal.
private func bytes(_ texts: [String]) -> [[UInt8]] {
  texts.map { Array($0.utf8) }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Text undo steps` {
  @Test(arguments: UndoField.allCases)
  func `typing is a step for each word`(field: UndoField) {
    let session = Session(UndoApp("> ", in: field))
    session.type("ab  cd ")

    expectNoDifference(session.texts(after: 2), ["> ab  ", "> "])
    #expect(session.caret == [2])
  }

  @Test(arguments: UndoField.allCases)
  func `a move of the caret ends a run of typing, even one that comes back`(
    field: UndoField
  ) {
    let session = Session(UndoApp(in: field))
    session.type("ab")
    session.send(key(.left), key(.right))
    session.type("cd")

    expectNoDifference(session.texts(after: 2), ["ab", ""])
  }

  @Test(arguments: UndoField.allCases)
  func `deleting after typing is a step, however many characters it takes`(
    field: UndoField
  ) {
    let session = Session(UndoApp(in: field))
    session.type("abcd")
    session.send(key(.backspace), key(.backspace))
    session.type("x")

    expectNoDifference(session.texts(after: 3), ["ab", "abcd", ""])
  }

  @Test(arguments: UndoField.allCases)
  func `characters deleted in front of the caret and behind it are one step`(
    field: UndoField
  ) {
    let session = Session(UndoApp("aaaa", in: field))
    session.send(key(.left), key(.left), key(.backspace), key(.delete), key(.backspace))
    #expect(session.text == "a")
    session.send(undo)

    #expect(session.text == "aaaa")
    #expect(session.caret == [2])
  }

  @Test(arguments: UndoField.allCases)
  func `a paste, a cut, a word and a line are a step each`(field: UndoField) {
    let session = Session(UndoApp(in: field))
    session.type("one ")
    session.send(.paste("two three ones"))
    session.send(key(.left, .shift), key(.left, .shift), key(.character("x"), .control))
    session.send(key(.character("w"), .control), key(.character("w"), .control))
    session.send(key(.character("u"), .control))
    #expect(session.text.isEmpty)

    expectNoDifference(
      session.texts(after: 6),
      [
        "one two ", "one two three ", "one two three on", "one two three ones", "one ",
        "",
      ])
  }

  @Test(arguments: UndoField.allCases)
  func `undo brings back the selection an edit replaced`(field: UndoField) {
    let session = Session(UndoApp("one two", in: field))
    session.send(key(.left, .shift), key(.left, .shift), key(.left, .shift))
    session.type("x")
    #expect(session.text == "one x")
    session.send(undo)

    #expect(session.text == "one two")
    #expect(session.caret == [7, 4])
  }

  @Test(arguments: UndoField.allCases)
  func `wide, combined and joined characters come back as they were`(field: UndoField) {
    let start = "日e\u{301}\(family)"
    let session = Session(UndoApp(start, in: field))
    // The mark joins the letter typed before it, and the wide letters are typed at once.
    session.type("e")
    session.send(key(.character("\u{301}")))
    session.type("本")
    session.send(key(.left), key(.backspace), key(.backspace), key(.backspace))
    #expect(bytes([session.text]) == bytes(["日本"]))

    expectNoDifference(
      bytes(session.texts(after: 2)),
      bytes(["日e\u{301}\(family)e\u{301}本", start]))
    #expect(session.caret == [3])
  }

  @Test(arguments: UndoField.allCases)
  func `a paste of several lines comes and goes whole`(field: UndoField) {
    let session = Session(UndoApp("a", in: field))
    session.send(.paste("好\r\n\(family)\nb"))
    let pasted = session.text
    #expect(pasted == (field == .editor ? "a好\n\(family)\nb" : "a好 \(family) b"))

    #expect(session.texts(after: 1) == ["a"])
    #expect(session.texts(after: 1, redo) == [pasted])
  }

  @Test
  func `a line break is a step of its own`() {
    let session = Session(UndoApp(in: .editor))
    session.type("ab")
    session.send(key(.enter), key(.enter))
    session.type("cd")

    expectNoDifference(session.texts(after: 4), ["ab\n\n", "ab\n", "ab", ""])
  }

  @Test(arguments: UndoField.allCases)
  func `a completion that was taken is a step of its own`(field: UndoField) {
    let app = UndoApp(in: field)
    app.configuredInput = { $0.ghost("orrow") }
    app.configuredEditor = { $0.ghost("orrow") }
    let session = Session(app)
    session.type("tom")
    session.send(key(.right))
    #expect(session.text == "tomorrow")

    expectNoDifference(session.texts(after: 2), ["tom", ""])
  }

  @Test
  func `Escape that empties a field can be taken back`() {
    let app = UndoApp()
    app.configuredInput = { input in
      input.clear().onAction {
        if $0.name == "clear" {
          app.text = ""
        }
      }
    }
    let session = Session(app)
    session.type("abc")
    session.send(key(.left), key(.escape))
    #expect(session.text.isEmpty)
    session.send(undo)

    #expect(session.text == "abc")
    #expect(session.caret == [2])
    #expect(session.texts(after: 1, redo) == [""])
  }

  @Test
  func `the caret comes back into view`() {
    let app = UndoApp((0..<20).map { "line \($0)" }.joined(separator: "\n"), in: .editor)
    app.configuredEditor = { $0.maxLines(3) }
    let session = Session(app)
    func shown() -> [String] {
      rows(of: session.graph)
    }
    session.type("END")
    session.send(key(.home, .control))
    #expect(!shown().contains { $0.contains("line 19") })
    session.send(undo)

    #expect(shown().contains { $0.contains("line 19") })
    #expect(!shown().contains { $0.contains("END") })
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Text undo keys` {
  @Test(arguments: UndoField.allCases)
  func `a terminal that cannot send Ctrl-Shift-Z undoes with Ctrl-underscore`(
    field: UndoField
  ) {
    let session = Session(UndoApp(in: field))
    session.type("ab")
    session.send(key(.character("_"), .control))

    #expect(session.text.isEmpty)
    #expect(session.app.passed.isEmpty)
  }

  @Test(arguments: UndoField.allCases)
  func `with nothing to take back or make again the keys go to the program`(
    field: UndoField
  ) {
    let session = Session(UndoApp("abc", in: field))
    session.send(undo, redo)
    #expect(session.app.passed.count == 2)

    session.type("d")
    session.send(undo, undo)
    #expect(session.app.passed.count == 3)
    session.send(redo, redo)
    #expect(session.app.passed.count == 4)
    #expect(session.text == "abcd")
  }

  @Test(arguments: UndoField.allCases)
  func `Ctrl-Z is not the field's`(field: UndoField) {
    let session = Session(UndoApp(in: field))
    session.type("ab")
    session.send(key(.character("z"), .control))

    #expect(session.text == "ab")
    #expect(session.app.passed.count == 1)
  }

  @Test(arguments: UndoField.allCases)
  func `a held key stops at the first edit and does not go on to the program`(
    field: UndoField
  ) {
    let session = Session(UndoApp("a", in: field))
    session.type("b")
    let held = key(.character("z"), [.control, .shift], kind: .repeat)
    session.send(undo, held, held)

    #expect(session.text == "a")
    #expect(session.app.passed.isEmpty)
  }

  @Test(arguments: UndoField.allCases)
  func `redo makes the edits again until a new one`(field: UndoField) {
    let session = Session(UndoApp(in: field))
    session.type("ab cd")
    session.send(undo, undo)
    expectNoDifference(session.texts(after: 2, redo), ["ab ", "ab cd"])
    #expect(session.caret == [5])

    session.send(undo)
    session.type("x")
    session.send(redo)
    #expect(session.text == "ab x")
    #expect(session.app.passed.count == 1)
    expectNoDifference(session.texts(after: 2), ["ab ", ""])
  }

  @Test(arguments: UndoField.allCases, ["disabled", "mode", "readonly"])
  func `a field that takes no edits leaves the key to the program`(
    field: UndoField, state: String
  ) {
    let app = UndoApp(in: field)
    let session = Session(app)
    session.type("ab")
    app.configuredInput = {
      state == "mode"
        ? $0.mode("NORMAL") : state == "readonly" ? $0.readonly() : $0.disabled()
    }
    app.configuredEditor = {
      state == "mode"
        ? $0.mode("NORMAL") : state == "readonly" ? $0.readonly() : $0.disabled()
    }
    session.send(.resize(TerminalSize(columns: 41, rows: 12)), undo)

    #expect(session.text == "ab")
    #expect(app.passed.count == 1)
  }

  @Test(arguments: UndoField.allCases)
  func `no declared key says undo`(field: UndoField) {
    let session = Session(UndoApp(in: field))
    session.type("ab")
    session.send(undo)
    session.type("c")

    let undoKeys = [
      Key(code: .character("z"), modifiers: [.control, .shift]),
      Key(code: .character("_"), modifiers: .control),
      Key(code: .character("y"), modifiers: .control),
    ]
    #expect(
      !session.graph.keyDeclarations().contains { declared in
        undoKeys.contains { declared.declaration.key.matches($0) }
      })
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Text undo and the program` {
  @Test(arguments: UndoField.allCases)
  func `a program that writes capitals leaves nothing to take back`(field: UndoField) {
    let app = UndoApp(in: field)
    app.answer = { $0.uppercased() }
    let session = Session(app)
    session.type("AB")
    session.type("c")
    #expect(session.text == "ABC")
    session.send(undo)

    #expect(session.text == "ABC")
    #expect(app.passed.count == 1)
    // What is typed as the program writes it is an edit again.
    session.type("D")
    #expect(session.texts(after: 1) == ["ABC"])
  }

  @Test(arguments: UndoField.allCases)
  func `a program that cuts the text to a length leaves nothing to take back`(
    field: UndoField
  ) {
    let app = UndoApp(in: field)
    app.answer = { String($0.prefix(4)) }
    let session = Session(app)
    session.type("ab")
    session.send(.paste("好好好"))
    #expect(session.text == "ab好好")
    session.send(undo)

    #expect(session.text == "ab好好")
    #expect(app.passed.count == 1)
  }

  @Test(arguments: UndoField.allCases)
  func `a refused edit leaves the edits before it`(field: UndoField) {
    let app = UndoApp(in: field)
    app.answer = { $0.count > 3 ? nil : $0 }
    let session = Session(app)
    session.type("abcd")
    #expect(session.text == "abc")

    #expect(session.texts(after: 1) == [""])
    #expect(session.texts(after: 1, redo) == ["abc"])
  }

  @Test(arguments: UndoField.allCases)
  func `a refused undo leaves nothing to take back`(field: UndoField) {
    let app = UndoApp(in: field)
    let session = Session(app)
    session.type("ab")
    app.answer = { _ in nil }
    session.send(undo)
    #expect(session.text == "ab")
    #expect(session.caret == [2])
    #expect(app.passed.isEmpty)
    session.send(undo)

    #expect(app.passed.count == 1)
  }

  @Test(arguments: UndoField.allCases)
  func `a program that empties the field on submit leaves nothing to take back`(
    field: UndoField
  ) {
    let app = UndoApp(in: field)
    app.configuredInput = { $0.onSubmit { app.text = "" } }
    app.configuredEditor = { $0.onSubmit { app.text = "" } }
    let session = Session(app)
    session.type("ab")
    session.send(key(.enter), undo)

    #expect(session.text.isEmpty)
    #expect(app.passed.count == 1)
  }

  @Test(arguments: UndoField.allCases)
  func `a submit the program leaves the text through keeps the edits`(field: UndoField) {
    let app = UndoApp(in: field)
    app.configuredInput = { $0.onSubmit {} }
    app.configuredEditor = { $0.onSubmit {} }
    let session = Session(app)
    session.type("ab")
    session.send(key(.enter))

    #expect(session.texts(after: 1) == [""])
  }

  @Test
  func `a program that gives back the caret it was told of does not end a run`() {
    var entry = TextEntry("")
    var state = TextEntryState(entry)
    for (count, letter) in "abc".enumerated() {
      let insert = TextEntryEvent.edit(.insert(String(letter))).described(isSecret: false)
      guard case .changed(let text) = entry.receive(insert, state: &state) else {
        Issue.record("\(letter) changed nothing")
        return
      }
      entry.text = text
      entry.cursor = count + 1
      entry.reconcile(&state, isFocused: false)
    }

    let undo = TextEntryEvent.undo.described(isSecret: false)
    #expect(entry.receive(undo, state: &state) == .changed(""))
  }

  @Test
  func `a secret has nothing to take back, nor has a text that became one`() {
    let app = UndoApp()
    app.configuredInput = { $0.secret() }
    let secret = Session(app)
    secret.type("hunter")
    secret.send(key(.character("u"), .control), undo)
    #expect(secret.text.isEmpty)
    #expect(app.passed.count == 1)

    let shown = UndoApp()
    let session = Session(shown)
    session.type("ab")
    shown.configuredInput = { $0.secret() }
    session.send(.resize(TerminalSize(columns: 41, rows: 12)))
    shown.configuredInput = \.self
    session.send(.resize(TerminalSize(columns: 40, rows: 12)), undo)
    #expect(session.text == "ab")
    #expect(shown.passed.count == 1)
  }

  @Test
  func `a code has nothing to take back`() {
    var entry = TextEntry("")
    entry.rules.codeLength = 6
    var state = TextEntryState(entry)
    let insert = TextEntryEvent.edit(.insert("1")).described(isSecret: false)
    #expect(entry.receive(insert, state: &state) == .changed("1"))
    entry.text = "1"

    let key = Key(code: .character("z"), modifiers: [.control, .shift])
    #expect(entry.event(for: .key(key), state: state) == nil)
  }
}

struct TextEditHistoryTests {
  /// A history of `texts`, each made from the one before by an edit of its own.
  private func history(of texts: [String]) -> TextEditHistory {
    var history = TextEditHistory()
    for (old, new) in zip(texts, texts.dropFirst()) {
      history.record(
        .alone, from: old, to: new, before: TextEditState(text: old),
        after: TextEditState(text: new))
    }
    return history
  }

  @Test
  func `the oldest steps go when there are more than the limit`() {
    let count = TextEditHistory.stepLimit + 5
    let texts = (0...count).map { String(repeating: "a", count: $0) }
    var history = history(of: texts)
    var text = texts[count]
    while let step = history.undo(in: text) {
      text = step.text
    }

    #expect(text == "aaaaa")
  }

  @Test
  func `the oldest steps go when their text is over the limit, but never the last`() {
    let half = String(repeating: "a", count: TextEditHistory.sizeLimit / 2)
    var several = history(of: ["", half, half + half, half + half + "b"])
    var text = half + half + "b"
    while let step = several.undo(in: text) {
      text = step.text
    }
    #expect(text == half)

    let huge = half + half + half
    var one = history(of: ["x", huge])
    #expect(one.undo(in: huge)?.text == "x")
  }

  @Test
  func `a step is not applied to a text it does not fit`() {
    var history = history(of: ["ab", "abcd"])

    #expect(history.undo(in: "ab") == nil)
    #expect(history.undo(in: "abxy") == nil)
    #expect(history.undo(in: "abcd")?.text == "ab")
  }
}
