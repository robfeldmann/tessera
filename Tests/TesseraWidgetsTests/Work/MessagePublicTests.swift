import Observation
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor @Observable
private final class Program {
  var reactions = [MessageReaction("Good", count: 1)]
  var isWriteTaken = true
  private(set) var pressed: [String] = []

  var binding: Binding<[MessageReaction]> {
    Binding(
      get: { self.reactions },
      set: {
        if self.isWriteTaken {
          self.reactions = $0
        }
      })
  }

  func press(_ name: String) { pressed.append(name) }
}

@MainActor
struct `Message as a program writes it` {
  @Test func `a host's action that nothing hears is not drawn, but a copy of a body is`()
  {
    let screen = StyledScreen(columns: 40, rows: 6) {
      Message("Noor") { Text("High water.") }
        .actions([IconAct("reply"), IconAct(.copy)], reveal: .always)
    }
    #expect(screen.text.contains("Copy"))
    #expect(!screen.text.contains("Reply"))
  }

  @Test func `a press writes the reaction and its count, and a second takes it back`() {
    let program = Program()
    let screen = StyledScreen(columns: 40, rows: 6) {
      Message("Noor") { Text("High water.") }.reactions(program.binding)
    }
    screen.press(.tab)
    screen.press(.enter)
    #expect(program.reactions == [MessageReaction("Good", count: 2, isOn: true)])
    #expect(screen.text.contains("Good 2"))
    screen.press(.enter)
    #expect(program.reactions == [MessageReaction("Good", count: 1)])
  }

  @Test(
    arguments: [
      (
        MessageReaction("Good", count: .max),
        MessageReaction("Good", count: .max, isOn: true)
      ),
      (
        MessageReaction("Good", count: .min, isOn: true),
        MessageReaction("Good", count: 0)
      ),
    ])
  func `a press on a count at an end of Int stays in range`(
    before: MessageReaction, after: MessageReaction
  ) {
    let program = Program()
    program.reactions = [before]
    let screen = StyledScreen(columns: 60, rows: 6) {
      Message("Noor") { Text("High water.") }.reactions(program.binding)
    }
    screen.press(.tab)
    screen.press(.enter)
    #expect(program.reactions == [after])
  }

  @Test func `a write the program refuses leaves the chip as it was`() {
    let program = Program()
    program.isWriteTaken = false
    let screen = StyledScreen(columns: 40, rows: 6) {
      Message("Noor") { Text("High water.") }.reactions(program.binding)
    }
    let before = screen.text
    screen.press(.tab)
    screen.press(.enter)
    #expect(screen.text == before)
  }

  @Test(arguments: [true, false])
  func `reactions with nowhere for a press to go are counted and take no focus`(
    isConstant: Bool
  ) {
    let reactions = [MessageReaction("Good", count: 2)]
    let screen = StyledScreen(columns: 40, rows: 6) {
      if isConstant {
        Message("Noor") { Text("High water.") }.reactions(.constant(reactions))
      } else {
        Message("Noor") { Text("High water.") }.reactions(reactions)
      }
    }
    screen.press(.tab)
    #expect(screen.graph.focusedIdentity == nil)
    #expect(screen.text.contains("Good 2"))
  }

  @Test
  func `the cursor passes a disabled button and does not start on a destructive one`() {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 6) {
      Message("Noor") { Text("High water.") }
        .actions {
          Button("Delete", role: .destructive) { program.press("delete") }
          Button("Edit") { program.press("edit") }.disabled(true)
          Button("Reply") { program.press("reply") }
        }
    }
    screen.press(.tab)
    screen.press(.enter)
    screen.press(.left)
    screen.press(.enter)
    #expect(program.pressed == ["reply", "delete"])
  }

  @Test func `a button's key presses it while the message is focused`() {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 6) {
      VStack {
        Elsewhere().prefersDefaultFocus()
        Message("Noor") { Text("High water.") }
          .actions { Button("Reply") { program.press("reply") }.keyboardShortcut("r") }
      }
    }
    _ = screen.text
    screen.press(.character("r"))
    #expect(program.pressed.isEmpty)
    screen.press(.tab)
    screen.press(.character("r"))
    #expect(program.pressed == ["reply"])
  }

  @Test func `a focused message that arrivals push out of sight takes no letter key`() {
    let program = Program()
    let lines = Lines()
    let screen = StyledScreen(columns: 40, rows: 8) {
      ScrollView {
        VStack {
          ForEach(lines.all, id: \.self) { line in
            Message("Noor") { Text("Line \(line).") }
              .copyable()
              .actions {
                Button("Reply") { program.press("reply \(line)") }.keyboardShortcut("r")
              }
          }
        }
      }
      .followsEnd()
    }
    screen.graph.clipboardLimit = 1_000
    _ = screen.text
    screen.press(.tab)
    screen.press(.character("r"))
    #expect(program.pressed == ["reply 0"])
    var labels: [String] {
      KeyLegendEntry.entries(from: screen.graph.keyDeclarations()).map(\.label)
    }
    #expect(labels.contains("copy") && labels.contains("reply"))

    lines.all += 1...6
    #expect(!screen.text.contains("Line 0."))
    #expect(!labels.contains("copy") && !labels.contains("reply"))
    screen.press(.character("r"))
    screen.press(.character("c"))
    #expect(program.pressed == ["reply 0"])
  }

  @Test func `copyable puts the words of the body on the clipboard`() {
    let screen = StyledScreen(columns: 60, rows: 6) {
      Message("Noor") { Text("High water.") }.copyable()
    }
    screen.graph.clipboardLimit = 1_000
    screen.press(.tab)
    #expect(screen.text.contains("Copy"))
    screen.press(.enter)
    #expect(screen.graph.takeCopyRequest()?.text == "High water.")
  }

  @Test func `a busy button shows a spinner and a press does nothing`() {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 6) {
      Message("Noor") { Text("High water.") }
        .actions(visibility: .visible) {
          Button("Send again") { program.press("again") }.busy(true)
        }
    }
    #expect(screen.text.contains("⠋ Send again"))
    screen.press(.tab)
    screen.press(.enter)
    #expect(program.pressed.isEmpty)
  }
}

private final class Chat: Application {
  private(set) var pressed: [String] = []
  private(set) var draft = ""

  var body: some View {
    VStack {
      ScrollView {
        VStack {
          ForEach(1...100, id: \.self) { number in
            Message("Noor") { Text("Line \(number).") }
              .actions { Button("Reply") { self.pressed.append("\(number)") } }
          }
        }
        .focusGroup()
      }
      .followsEnd()
      Input(text: Binding(get: { self.draft }, set: { self.draft = $0 }))
        .prefersDefaultFocus()
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
struct `A long conversation from the keyboard` {
  @Test func `Shift-Tab arrives at the newest message and the arrows walk from there`() {
    let chat = Chat()
    let graph = ViewGraph(root: { chat.body }, size: TerminalSize(columns: 40, rows: 12))
    graph.update()
    func press(_ code: KeyCode, _ modifiers: Modifiers = []) {
      _ = Step.run(
        chat, graph: graph, event: .key(Key(code: code, modifiers: modifiers)),
        isolation: MainActor.shared)
      graph.update()
    }
    press(.tab, .shift)
    press(.enter)
    press(.up)
    press(.up)
    press(.enter)
    press(.tab)
    press(.character("x"))
    #expect(chat.pressed == ["100", "98"])
    #expect(chat.draft == "x")
  }
}

@MainActor
@Observable
private final class Words {
  var text = ""
}

@MainActor @Observable
private final class Lines {
  var all = [0]
}

@MainActor
struct `A copyable message whose body has no words` {
  enum Body: CaseIterable {
    case image, falseCondition, emptyText
  }

  @ViewBuilder
  private static func content(_ body: Body, isShown: Bool) -> some View {
    switch body {
    case .image: Image(blob: "harbour", alt: "The harbour at night")
    case .falseCondition: if isShown { Text("Never") }
    case .emptyText: Text("")
    }
  }

  @Test(arguments: Body.allCases)
  func `has no button, no key, and is no Tab stop`(_ body: Body) {
    let screen = StyledScreen(columns: 40, rows: 8) {
      Message("Noor") { Self.content(body, isShown: false) }.copyable()
    }

    #expect(!screen.text.contains("Copy"))
    #expect(screen.graph.focusedIdentity == nil)
    screen.press(.tab)
    #expect(screen.graph.focusedIdentity == nil)
    #expect(!screen.text.contains("Copy"))
  }

  @Test func `gets the button with its words and loses it with them`() {
    let words = Words()
    let screen = StyledScreen(columns: 40, rows: 8) {
      Message("Noor") { Text(words.text) }.copyable()
    }
    #expect(!screen.text.contains("Copy"))

    words.text = "High water."
    #expect(screen.text.contains("Copy"))

    words.text = ""
    #expect(!screen.text.contains("Copy"))
  }
}
