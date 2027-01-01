import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private enum Entry: CaseIterable, CustomTestStringConvertible {
  case code, editor, input

  var role: String {
    switch self {
    case .code: "otp"
    case .editor: "editor"
    case .input: "input"
    }
  }

  var testDescription: String { role }

  /// The field over `text`, which nothing can write.
  @MainActor @ViewBuilder
  func over(_ text: String) -> some View {
    switch self {
    case .code: OneTimeCodeField(text: .constant(text), length: 4)
    case .editor: Editor(text: .constant(text))
    case .input: Input(text: .constant(text))
    }
  }
}

/// The field under test over a constant, above a button.
@MainActor
private final class ConstantApp: @MainActor Application {
  let field: Entry
  private(set) var changes: [String] = []
  private(set) var acts: [String] = []
  private(set) var applied: [InputEvent] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      switch field {
      case .code:
        OneTimeCodeField(text: .constant("12"), length: 4)
          .onChange { self.changes.append($0) }
          .onAction { act, _ in self.acts.append(act.name) }
      case .editor:
        Editor(text: .constant("12"))
          .onChange { self.changes.append($0) }
          .onSubmit { self.acts.append("submit") }
      case .input:
        Input(text: .constant("12")).clearable().stepper().secret()
          .onChange { self.changes.append($0) }
          .onSubmit { self.acts.append("submit") }
          .onAction { self.acts.append($0.name) }
      }
      Button("Quit") {}
    }
  }

  init(_ field: Entry) {
    self.field = field
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Text entry over a constant binding` {
  @Test(arguments: Entry.allCases)
  private func `takes no focus, key, paste or press`(field: Entry) throws {
    let app = ConstantApp(field)
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()
    let node = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == field.role })
    #expect(graph.focusedIdentity != node.identity)
    #expect(graph.keyDeclarations().allSatisfy { $0.node != node.identity })
    #expect(graph.describedParts()[node.identity, default: []].isEmpty)

    let events: [InputEvent] = [
      .mouse(
        MouseEvent(
          kind: .press(.left), position: TerminalPosition(column: 1, row: 0))),
      .mouse(
        MouseEvent(
          kind: .release(.left), position: TerminalPosition(column: 1, row: 0))),
      .key(Key(code: .character("9"))),
      .key(Key(code: .backspace)),
      .key(Key(code: .enter)),
      .key(Key(code: .escape)),
      .key(Key(code: .up)),
      .paste("34"),
    ]
    for event in events {
      _ = Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
    }
    #expect(graph.focusedIdentity != node.identity)
    for (name, value) in [
      ("insert", DescriptionValue.string("9")), ("paste", .string("34")),
      ("change", .string("34")),
    ] {
      let disposition = try Step.deliver(
        DescribedEvent(name: name, value: value), to: node.identity, graph: graph,
        isolation: MainActor.shared)
      #expect(disposition == .ignored, "\(name)")
    }
    #expect(app.changes.isEmpty)
    #expect(app.acts.isEmpty)
  }

  @Test
  func `an editor still scrolls under the wheel`() throws {
    let text = (0..<9).map(String.init).joined(separator: "\n")
    let graph = ViewGraph(
      root: { Editor(text: .constant(text)).frame(height: 3) },
      size: TerminalSize(columns: 20, rows: 3))
    graph.layoutIfNeeded()
    let before = drawnText(of: graph, columns: 20, rows: 3)
    let app = ConstantApp(.editor)
    _ = Step.run(
      app, graph: graph,
      event: .mouse(
        MouseEvent(kind: .scroll(.down), position: TerminalPosition(column: 1, row: 1))),
      isolation: MainActor.shared)
    graph.layoutIfNeeded()
    #expect(drawnText(of: graph, columns: 20, rows: 3) != before)
  }

  @Test(arguments: Entry.allCases)
  private func `draws unfocused in a focused pane`(field: Entry) async throws {
    let text =
      field == .editor
      ? (0..<9).map(String.init).joined(separator: "\n") : "0123456789 the END"
    func drawing(isFocused: Bool) async throws -> ScreenGrid {
      try await listScreen(
        of: {
          ListViewApp {
            field.over(text).frame(height: 3).environment(\.isFocused, isFocused)
          }
        }, columns: 30, rows: 3)
    }

    let inFocusedPane = try await drawing(isFocused: true)
    let elsewhere = try await drawing(isFocused: false)
    #expect(inFocusedPane.rows == elsewhere.rows)
  }

  @Test(arguments: Entry.allCases)
  private func `a press on its field's label passes it by for no other control`(
    field: Entry
  ) {
    let app = ListViewApp {
      VStack(alignment: .leading, spacing: 0) {
        Input(text: "first")
        Field("Sync") {
          field.over("12")
          Input(text: "abc")
        }
      }
    }
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 40, rows: 8))
    graph.layoutIfNeeded()
    let before = graph.focusedIdentity

    for kind: MouseEventKind in [.press(.left), .release(.left)] {
      _ = Step.run(
        app, graph: graph,
        event: .mouse(
          MouseEvent(kind: kind, position: TerminalPosition(column: 1, row: 1))),
        isolation: MainActor.shared)
      graph.layoutIfNeeded()
    }

    #expect(before != nil)
    #expect(graph.focusedIdentity == before)
  }

  @Test(arguments: Entry.allCases)
  private func `takes its field's name`(field: Entry) {
    let graph = ViewGraph(
      root: { Field("Theme") { field.over("12") } },
      size: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()

    func names(under node: DescribedNode) -> [DescriptionValue?] {
      let own =
        node.viewDescription?.role == field.role
        ? [node.nodeProps["accessibilityLabel"]] : []
      return own + (node.children + node.slots.values.joined()).flatMap(names)
    }
    #expect(graph.describedNodes().flatMap(names) == [.string("Theme")])
  }

  @Test(arguments: [Entry.editor, .input])
  private func `takes focus, copies and pages when it is read-only`(field: Entry) throws {
    let text =
      field == .editor ? (0..<40).map(String.init).joined(separator: "\n") : "ab cd"
    let app = ListViewApp {
      VStack(alignment: .leading, spacing: 0) {
        if field == .editor {
          Editor(text: .constant(text)).readOnly().frame(height: 4)
        } else {
          Input(text: .constant(text)).readOnly()
        }
      }
    }
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 20, rows: 4))
    graph.clipboardLimit = 1_000
    graph.layoutIfNeeded()
    func send(_ code: KeyCode, _ modifiers: Modifiers = []) {
      _ = Step.run(
        app, graph: graph, event: .key(Key(code: code, modifiers: modifiers)),
        isolation: MainActor.shared)
    }
    let node = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == field.role })
    #expect(graph.focusedIdentity == node.identity)

    send(.home, .control)
    send(.end, [.control, .shift])
    send(.character("c"), .super)
    #expect(graph.takeCopyRequest()?.text == text)

    if field == .editor {
      send(.home, .control)
      graph.layoutIfNeeded()
      let before = drawnText(of: graph, columns: 20, rows: 4)
      send(.pageDown)
      send(.pageDown)
      graph.layoutIfNeeded()
      #expect(drawnText(of: graph, columns: 20, rows: 4) != before)
    }
  }

  @Test(arguments: [Entry.editor, .input])
  private func `keeps the key and keycap of an attached button`(field: Entry) {
    var presses = 0
    let buttons = [EditorButton("copy", text: "Copy").keyboardShortcut("ctrl", "k")]
    let app = ListViewApp {
      VStack(alignment: .leading, spacing: 0) {
        if field == .editor {
          Editor(text: .constant("12")).buttons(buttons).onAction { _ in presses += 1 }
        } else {
          Input(text: .constant("12")).buttons(buttons).onAction { _ in presses += 1 }
        }
      }
    }
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 30, rows: 4))
    graph.layoutIfNeeded()

    let disposition = Step.run(
      app, graph: graph,
      event: .key(Key(code: .character("k"), modifiers: .control)),
      isolation: MainActor.shared)

    #expect(disposition == .handled)
    #expect(presses == 1)
    #expect(drawnText(of: graph, columns: 30, rows: 4).contains("⌃ k"))
  }
}
