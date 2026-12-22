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
  var acts = 0
  var isDisabled = false
  var configuredInput: (Input) -> Input = \.self
  var configuredEditor: ((Editor) -> Editor)?
  /// Whether the field is in a scroll view two rows tall, with text under it.
  var isScrolled = false
  private(set) var applied: [InputEvent] = []

  private var binding: Binding<String> {
    Binding(
      get: { self.text },
      set: {
        self.changes.append($0)
        self.text = $0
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

  init(_ text: String) {
    self.text = text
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

private let cutKeys: [InputEvent] = [
  key(.character("x"), .super),
  key(.character("x"), .control),
  key(.delete, .shift),
]

private let family = "👨‍👩‍👧‍👦"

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
    session.send(mouse(.drag(.left), (1, 1)))
    #expect(session.selected == "al")
    session.wait()
    session.send(mouse(.press(.left), (2, 1)), mouse(.release(.left), (2, 1)))
    #expect(session.selected.isEmpty)
    #expect(session.cursor == 1)
  }

  @Test(arguments: copyKeys)
  private func `a copy key copies the selection and leaves it`(_ press: InputEvent) {
    let app = SelectionApp("a好\(family)bc")
    let session = Session(app)
    session.selectAll()

    #expect(session.send(press) == [.handled])
    #expect(session.copies == ["a好\(family)bc"])
    #expect(session.selected == "a好\(family)bc")
    #expect(app.changes.isEmpty)
  }

  @Test(arguments: cutKeys)
  private func `a cut key takes the selection out as one edit`(_ press: InputEvent) {
    let app = SelectionApp("alpha 好\(family) gamma")
    let session = Session(app)

    session.drag((7, 1), (11, 1))
    #expect(session.send(press) == [.handled])
    #expect(session.copies == ["好\(family)"])
    #expect(app.changes == ["alpha  gamma"])
    #expect(session.cursor == 6)
    #expect(session.selected.isEmpty)
  }

  @Test
  func `a refused copy or cut changes nothing`() {
    let app = SelectionApp("alpha beta")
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
    #expect(app.applied.suffix(keys.count) == keys[...])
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
