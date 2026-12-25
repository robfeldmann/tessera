import CustomDump
import Foundation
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

  @Test(arguments: UndoField.allCases, ["tomato", "cow", "at", "dog"])
  func `a word typed over a selection is one step, whatever letters the two share`(
    field: UndoField, word: String
  ) {
    let session = Session(UndoApp("cat", in: field))
    session.send(key(.left, .shift), key(.left, .shift), key(.left, .shift))
    session.type(word)
    #expect(session.text == word)

    #expect(session.texts(after: 1) == ["cat"])
    #expect(session.texts(after: 1, redo) == [word])
  }

  @Test
  func `a word typed over a selection with hidden text in it is one step`() {
    let app = UndoApp("za**bc", in: .editor)
    app.configuredEditor = { editor in
      guard let stars = app.text.firstRange(of: "**") else {
        return editor
      }
      let start = app.text.utf16.distance(from: app.text.startIndex, to: stars.lowerBound)
      return editor.decor([EditorDecor(from: start, to: start + 2, .hide)])
    }
    let session = Session(app)
    session.send(key(.left, .shift), key(.left, .shift), key(.left, .shift))
    session.type("xyz")
    #expect(session.text == "zxyz**")

    #expect(session.texts(after: 1) == ["za**bc"])
    #expect(session.texts(after: 1, redo) == ["zxyz**"])
  }

  @Test(arguments: UndoField.allCases)
  func `a large text that was deleted comes back after more is typed`(field: UndoField) {
    let large = String(repeating: "x", count: 300_000)
    var entry = TextEntry(large)
    entry.rules.lines = field == .editor ? .multiple : .single
    var state = TextEntryState(entry)
    for event in [
      TextEntryEvent.edit(.delete(.textStart)), .edit(.insert("y")), .undo, .undo,
    ] {
      guard
        case .changed(let text) = entry.receive(
          event.described(isSecret: false), state: &state)
      else {
        Issue.record("\(event) changed nothing")
        return
      }
      entry.text = text
      entry.settle(&state)
    }

    #expect(entry.text.utf8.count == large.utf8.count)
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

  @Test(arguments: UndoField.allCases, ["orrow", "s"])
  func `a completion that was taken is a step of its own`(
    field: UndoField, ghost: String
  ) {
    let app = UndoApp(in: field)
    app.configuredInput = { $0.ghost(ghost) }
    app.configuredEditor = { $0.ghost(ghost) }
    let session = Session(app)
    session.type("tom")
    session.send(key(.right))
    #expect(session.text == "tom" + ghost)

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
    // The modifiers can be let go before the letter.
    session.send(undo, held, held, key(.character("z"), kind: .release))
    #expect(session.text == "a")
    #expect(session.app.passed.isEmpty)

    // Held again with nothing to take back, the key is the program's from its press on.
    session.send(undo, held, key(.character("z"), kind: .release))
    #expect(session.app.passed.count == 3)
  }

  @Test(arguments: UndoField.allCases, ["a", "y"] as [Character])
  func `a letter still down when undo is pressed does not end its hold`(
    field: UndoField, letter: Character
  ) {
    let session = Session(UndoApp(in: field))
    session.type(String(letter))
    let held = key(.character("z"), [.control, .shift], kind: .repeat)

    session.send(
      undo, key(.character(letter), [.control, .shift], kind: .release), held, held,
      key(.character("z"), [.control, .shift], kind: .release))

    #expect(session.text.isEmpty)
    let released = Key(
      code: .character(letter), modifiers: [.control, .shift], kind: .release)
    expectNoDifference(session.app.passed, [released])
  }

  @Test(arguments: UndoField.allCases)
  func `a key of the program let go while undo is held is let go in the program`(
    field: UndoField
  ) {
    let session = Session(UndoApp(in: field))
    session.type("a")
    let held = key(.character("z"), [.control, .shift], kind: .repeat)

    session.send(
      key(.function(5)), undo, held, key(.function(5), kind: .release), held,
      key(.character("z"), kind: .release))

    expectNoDifference(
      session.app.passed,
      [Key(code: .function(5)), Key(code: .function(5), kind: .release)])
  }

  @Test(arguments: UndoField.allCases)
  func `undo and redo held at once are each the field's until let go`(field: UndoField) {
    let session = Session(UndoApp(in: field))
    session.type("a")

    session.send(
      undo, redo, key(.character("z"), .control, kind: .release),
      key(.character("y"), .control, kind: .repeat),
      key(.character("y"), kind: .release))

    #expect(session.text == "a")
    #expect(session.app.passed.isEmpty)
  }

  /// What a terminal sends for a press, a repeat and the release of the keys that undo, by
  /// which modifiers are still down at the release.
  @Test(
    arguments: UndoField.allCases,
    [
      // Ctrl-`_` on a layout whose `_` is Shift with `-`.
      ["45:95;6", "45:95;6:2", "45:95;6:3"],
      ["45:95;6", "45:95;6:2", "45;5:3"],
      ["45:95;6", "45:95;6:2", "45:95;2:3"],
      ["45:95;6", "45:95;6:2", "45;1:3"],
      // Ctrl-Shift-Z on a Russian layout.
      ["1103:1071:122;6", "1103:1071:122;6:2", "1103::122;5:3"],
      ["1103:1071:122;6", "1103:1071:122;6:2", "1103::122;1:3"],
    ])
  func `a held undo key is let go in the field, whichever key goes up first`(
    field: UndoField, reports: [String]
  ) {
    let session = Session(UndoApp(in: field))
    session.type("a")
    var parser = InputParser()
    let events = reports.flatMap { parser.feed(contentsOf: Array("\u{1B}[\($0)u".utf8)) }
    #expect(events.count == 3)

    session.send(events)

    #expect(session.text.isEmpty)
    #expect(session.app.passed.isEmpty)
    // The hold is over: the same key held again is the program's from its press on.
    session.send(events)
    #expect(session.app.passed.count == 3)
  }

  @Test(arguments: UndoField.allCases)
  func `a key held in a field with nothing to take back is the program's`(
    field: UndoField
  ) {
    let session = Session(UndoApp("abc", in: field))
    session.send(
      undo, key(.character("z"), [.control, .shift], kind: .repeat),
      redo, key(.character("y"), .control, kind: .repeat))

    #expect(session.app.passed.count == 4)
  }

  @Test(arguments: [["ctrl", "shift", "z"], ["ctrl", "y"]])
  func `a button on an editor shows its key whatever there is to take back`(
    chord: [String]
  ) {
    let app = UndoApp(in: .editor)
    app.configuredEditor = {
      var button = EditorButton("format")
      button.text = "Fmt"
      button.keys = chord
      return $0.buttons([button])
    }
    let session = Session(app)
    func shown() -> String? {
      rows(of: session.graph).first { $0.contains("Fmt") }
    }
    let first = shown()
    #expect(first?.contains("⌃") == true)
    session.type("a")
    #expect(shown() == first)
    session.send(undo)
    #expect(shown() == first)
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
  func `a text of the program's own leaves nothing to take back, though the edit fits it`(
    field: UndoField
  ) {
    let app = UndoApp("ab", in: field)
    let session = Session(app)
    session.type("X")
    app.text = "cdX"
    session.send(.resize(TerminalSize(columns: 41, rows: 12)), undo)

    #expect(session.text == "cdX")
    #expect(app.passed.count == 1)
  }

  /// The program spells what is typed in composed form, where U+F900 is U+8C48: another
  /// character of as many bytes, and an equal string.
  @Test(arguments: UndoField.allCases)
  func `an answer spelled in other bytes leaves only the edits after it to take back`(
    field: UndoField
  ) {
    let app = UndoApp(in: field)
    app.answer = \.precomposedStringWithCanonicalMapping
    let session = Session(app)
    session.type("a \u{F900} b")

    let texts = session.texts(after: 3)

    expectNoDifference(
      bytes(texts), bytes(["a \u{8C48} ", "a \u{8C48}", "a \u{8C48}"]))
    #expect(app.passed.count == 1)
  }

  @Test(arguments: UndoField.allCases)
  func `undo held after an answer spelled in other bytes stays the field's`(
    field: UndoField
  ) {
    let app = UndoApp(in: field)
    app.answer = \.precomposedStringWithCanonicalMapping
    let session = Session(app)
    session.type("a \u{F900} b")
    let held = key(.character("z"), [.control, .shift], kind: .repeat)

    session.send(undo, held, held, held, key(.character("z"), kind: .release))

    expectNoDifference(bytes([session.text]), bytes(["a \u{8C48}"]))
    #expect(app.passed.isEmpty)
  }

  /// A deletion has no bytes of its own to find in the text, so only the history knows that
  /// it does not fit.
  @Test
  func `a deletion is not taken back in a text spelled in other bytes`() {
    var entry = TextEntry("\u{E9}xe\u{301}")
    var state = TextEntryState(entry)
    state.edit.place(at: 3)
    let backspace = TextEntryEvent.edit(.delete(.characterBack)).described(
      isSecret: false)
    #expect(entry.receive(backspace, state: &state) == .changed("\u{E9}e\u{301}"))

    entry.text = "e\u{301}\u{E9}"
    entry.settle(&state)

    #expect(!state.history.canUndo)
    // The place the caret had is inside the first letter now.
    #expect(state.edit.cursor == 3)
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
  /// A history of `texts` put one after another behind the first, each an edit of its own,
  /// and the text they make.
  private func appending(_ texts: String...) -> (history: TextEditHistory, text: String) {
    appending(texts)
  }

  private func appending(_ texts: [String]) -> (history: TextEditHistory, text: String) {
    var history = TextEditHistory()
    var text = texts.first ?? ""
    for added in texts.dropFirst() {
      let old = text
      text += added
      history.record(
        .alone, replacing: old.utf8.count..<old.utf8.count, from: old, to: text,
        before: TextEditState(text: old), after: TextEditState(text: text))
    }
    return (history, text)
  }

  @Test
  func `the oldest steps go when there are more than the limit`() {
    var (history, text) = appending(
      [""] + Array(repeating: "a", count: TextEditHistory.stepLimit + 5))
    while let step = history.undo(in: text) {
      text = step.text
    }

    #expect(text == "aaaaa")
  }

  @Test
  func `the oldest steps go when their text is over the limit, but never the last`() {
    let half = String(repeating: "a", count: TextEditHistory.sizeLimit / 2)
    var (several, text) = appending("", half, half, "b")
    while let step = several.undo(in: text) {
      text = step.text
    }
    #expect(text == half)

    var (one, huge) = appending("x", half + half + half)
    #expect(one.undo(in: huge)?.text == "x")
  }

  @Test
  func `a step is not applied to a text it does not fit`() {
    var history = appending("ab", "cd").history

    #expect(history.undo(in: "ab") == nil)
    #expect(history.undo(in: "abxy") == nil)
    #expect(history.undo(in: "abcd")?.text == "ab")
  }

  @Test
  func `a step taken back or made again says which bytes it replaces`() {
    var history = TextEditHistory()
    history.record(
      .alone, replacing: 1..<3, from: "abcd", to: "aéxyd",
      before: TextEditState(text: "abcd"), after: TextEditState(text: "aéxyd"))

    #expect(history.undo(in: "aéxyd")?.replaced == 1..<5)
    #expect(history.redo(in: "abcd")?.replaced == 1..<3)
  }
}
