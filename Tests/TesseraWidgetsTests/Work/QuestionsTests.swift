import Observation
import TesseraCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// What a questionnaire told its program, with the text of its line, which the program owns.
@MainActor
private final class Program {
  var heard: [String] = []
  var written = ""
}

/// The choices of a question as one string.
private func spelled(_ answer: QuestionAnswer) -> String {
  switch answer {
  case .one(let value): value
  case .many(let values): values.joined(separator: "+")
  }
}

/// Which harbour, which extras, or one written instead, and a mark that must be given.
@MainActor
private func form(_ program: Program) -> some View {
  Questions(
    items: [
      Question(id: "harbour", prompt: "Which harbour?", choices: ["Whitby", "Staithes"]),
      Question(id: "extra", prompt: "What else?", choices: ["Names", "Comments"])
        .multi()
        .other(.placeholder("Something else")),
      Question(id: "mark", prompt: "Which mark?", choices: ["Pass", "Not yet"])
        .required(),
    ],
    submit: "Send back"
  ) {
    Input(program.written)
      .placeholder("Something else")
      .onChange { program.written = $0 }
      .id("extra.other")
  }
  .onAction { act, item in program.heard.append("\(act.name) \(item)") }
  .onChange { item, answer in program.heard.append("\(item)=\(spelled(answer))") }
  .onSelect { item in program.heard.append("select \(item)") }
  .onSubmit { answers in
    let sent = answers.sorted { $0.key < $1.key }
      .map { "\($0.key)=\(spelled($0.value))" }
    program.heard.append("submit \(sent.joined(separator: " "))")
  }
}

/// One question answered by its choice or in words.
@MainActor
private func note(_ program: Program) -> some View {
  Questions(
    items: [
      Question(id: "note", prompt: "Anything else?", choices: ["No"])
        .other(.placeholder("In words"))
    ],
    submit: "Send back"
  ) {
    Input(program.written)
      .onChange { program.written = $0 }
      .id("note.other")
  }
  .onSubmit { answers in
    program.heard += answers.sorted { $0.key < $1.key }
      .map { "\($0.key)=\(spelled($0.value))" }
  }
}

/// Two questions answered only in words, shown by `step` when the program gives one.
@MainActor
private func letters(_ first: Program, _ second: Program, step: Int? = nil) -> some View {
  Questions(
    items: [
      Question(id: "first", prompt: "First?").other(.placeholder("In words")),
      Question(id: "second", prompt: "Second?").other(.placeholder("In words")),
    ],
    step: step
  ) {
    Input(first.written)
      .onChange { first.written = $0 }
      .id("first.other")
    Input(second.written)
      .onChange { second.written = $0 }
      .id("second.other")
  }
}

@MainActor
private func type(_ text: String, into screen: StyledScreen) {
  for character in text {
    screen.press(.character(character))
  }
}

@MainActor
@Suite
struct `Questions drawn` {
  @Test
  func `the caret comes in at the end of a written answer, from another line too`() {
    let first = Program()
    let second = Program()
    let screen = StyledScreen(columns: 60, rows: 14) { letters(first, second) }
    screen.press(.tab)
    type("abc", into: screen)
    screen.press(.left)
    screen.press(.left)

    screen.press(.enter)
    type("def", into: screen)
    screen.press(.pageUp)
    type("X", into: screen)

    #expect(first.written == "abcX")
    #expect(second.written == "def")
  }

  @Test
  func `the caret comes in at the end of a written answer the program shows`() {
    let first = Program()
    first.written = "abc"
    let model = Model()
    model.step = 0
    let screen = StyledScreen(columns: 60, rows: 14) {
      letters(first, Program(), step: model.step)
    }
    screen.press(.tab)
    screen.press(.left)
    screen.press(.left)

    for step in [1, 0] {
      model.step = step
      #expect(screen.text.contains(step == 0 ? "First?" : "Second?"), "\(screen.text)")
    }
    type("X", into: screen)

    #expect(first.written == "abcX")
  }

  @Test
  func `a caret the program sets stands when a written answer is first drawn`() {
    let program = Program()
    program.written = "abcdef"
    let screen = StyledScreen(columns: 60, rows: 14) {
      Questions(
        items: [Question(id: "a", prompt: "First?").other(.placeholder("In words"))]
      ) {
        Input(program.written)
          .cursor(2)
          .onChange { program.written = $0 }
          .id("a.other")
      }
    }

    screen.press(.tab)
    type("X", into: screen)

    #expect(program.written == "abXcdef")
  }

  @Test
  func `a caret the program sets as it shows a written answer stands`() {
    let program = Program()
    program.written = "abcdef"
    let model = Model()
    model.step = 0
    let screen = StyledScreen(columns: 60, rows: 14) {
      Questions(
        items: [
          Question(id: "a", prompt: "First?").other(.placeholder("In words")),
          Question(id: "b", prompt: "Second?").other(.placeholder("In words")),
        ],
        step: model.step
      ) {
        Input("").id("a.other")
        Input(program.written)
          .cursor(model.caret)
          .onChange { program.written = $0 }
          .id("b.other")
      }
    }
    screen.press(.tab)

    model.step = 1
    model.caret = 2
    #expect(screen.text.contains("Second?"), "\(screen.text)")
    type("X", into: screen)

    #expect(program.written == "abXcdef")
  }

  @Test
  func `text pasted on a written answer goes into its line`() {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) { note(program) }
    screen.press(.tab)
    screen.press(.down)

    _ = screen.graph.dispatch(.paste("the tide tables"))
    screen.graph.update()

    #expect(program.written == "the tide tables")
    #expect(screen.text.contains("the tide tables"), "\(screen.text)")
  }

  @Test
  func `a click in the text of a written answer puts the caret there`() throws {
    let program = Program()
    program.written = "abcdef"
    let screen = StyledScreen(columns: 60, rows: 14) { note(program) }

    try screen.click("cdef")
    type("X", into: screen)

    #expect(program.written == "abXcdef")
  }

  @Test
  func `a click in a long written answer puts the caret on the text in view`() throws {
    let program = Program()
    program.written = String(repeating: "a", count: 40) + "bcdefgh"
    let screen = StyledScreen(columns: 30, rows: 14) { note(program) }

    screen.press(.tab)
    screen.press(.down)
    try screen.click("bcdefgh")
    type("X", into: screen)

    #expect(program.written == String(repeating: "a", count: 40) + "Xbcdefgh")
  }

  @Test
  func `a long written answer stays where it is while the caret moves within view`() {
    let program = Program()
    program.written = String(repeating: "a", count: 40) + "bcdefgh"
    let screen = StyledScreen(columns: 30, rows: 14) { note(program) }
    screen.press(.tab)
    screen.press(.down)
    let shown = screen.text

    screen.press(.left)

    #expect(shown.contains("bcdefgh"), "\(shown)")
    #expect(screen.text == shown, "\(screen.text)")
  }

  @Test
  func `a number key picks the choice with that number`() {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) { form(program) }
    screen.press(.tab)

    screen.press(.character("2"))

    #expect(program.heard == ["harbour=Staithes"])
  }

  @Test
  func `writing an answer takes the place of the choice`() {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) { note(program) }
    screen.press(.tab)
    screen.press(.character(" "))
    #expect(screen.text.contains("◉ No"), "\(screen.text)")

    screen.press(.down)
    type("x", into: screen)
    #expect(screen.text.contains("○ No"), "\(screen.text)")
    screen.press(.enter)

    #expect(program.heard == ["note=x"])
  }

  @Test
  func `the line of a written answer draws the focus while the cursor is in it`()
    async throws
  {
    func line(keys: [InputEvent]) async throws -> [String] {
      let screen = try await listScreen(
        of: { ListViewApp { note(Program()) } }, columns: 60, rows: 14, keys: keys)
      // The line stands under the choice.
      let choice = try #require(
        screen.rows.firstIndex {
          $0.map { String($0.cell.character) }.joined().contains("No")
        })
      return screen.rows[choice + 1].map {
        ScreenGrid.style(of: $0.cell, palette: screen.palette)
      }
    }

    let onChoice = try await line(keys: [listKey(.tab)])
    let inLine = try await line(keys: [listKey(.tab), listKey(.down)])

    #expect(onChoice != inLine)
  }

  @Test
  func `a click on the row of a question in a list opens it`() throws {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) {
      form(program).questionsStyle(.list)
    }
    #expect(!screen.text.contains("Pass"), "\(screen.text)")

    try screen.click("Which mark?")

    #expect(program.heard == ["select mark"])
    #expect(screen.text.contains("Pass"), "\(screen.text)")
  }

  @Test
  func `a written answer without an input shows its value, else its placeholder, cut`() {
    let placeholder = "Say in your own words what the harbour should be called"
    let items = [Question(id: "a", prompt: "Name?").other(.placeholder(placeholder))]
    let empty = StyledScreen(columns: 60, rows: 6) { Questions(items: items) }
    let answered = StyledScreen(columns: 60, rows: 6) {
      Questions(items: items, answers: ["a": .one("Sandsend\nharbour")])
    }

    #expect(empty.text.contains("Say in your own words"), "\(empty.text)")
    #expect(empty.text.contains("…"), "\(empty.text)")
    #expect(!empty.text.contains("called"), "\(empty.text)")
    #expect(answered.text.contains("Sandsend harbour"), "\(answered.text)")
    #expect(!answered.text.contains("Say"), "\(answered.text)")
  }

  @Test
  func `a line break in a prompt is a blank in the row of an answered question`() {
    let screen = StyledScreen(columns: 60, rows: 14) {
      Questions(
        items: [
          Question(id: "a", prompt: "Which\nharbour?", choices: ["Whitby"]),
          Question(id: "b", prompt: "Which mark?", choices: ["Pass"]),
        ],
        step: 1,
        answers: ["a": .one("Whitby")]
      )
      .questionsStyle(.list)
    }

    #expect(screen.text.contains("Which harbour?  Whitby"), "\(screen.text)")
  }

  @Test
  func `the keys answer, skip, go back and send, with an answer written on the way`() {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) { form(program) }
    screen.press(.tab)

    screen.press(.down)
    screen.press(.enter)
    screen.press(.pageDown)
    screen.press(.pageUp)
    #expect(screen.text.contains("What else?"), "\(screen.text)")

    screen.press(.down)
    screen.press(.down)
    for character in "Tides 2" {
      screen.press(.character(character))
    }
    #expect(screen.text.contains("Tides 2"), "\(screen.text)")
    screen.press(.enter)
    screen.press(.down)
    screen.press(.enter)

    #expect(program.written == "Tides 2")
    #expect(
      program.heard == [
        "harbour=Staithes", "next harbour", "skip extra", "back mark", "next extra",
        "mark=Not yet", "submit extra=Tides 2 harbour=Staithes mark=Not yet",
      ])
  }

  @Test
  func `clicks answer, skip, go back and send`() throws {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) { form(program) }

    try screen.click("Staithes")
    try screen.click("Next")
    try screen.click("Skip")
    try screen.click("Back")
    try screen.click("Comments")
    try screen.click("Next")
    try screen.click("Send back")
    try screen.click("Pass")
    try screen.click("Send back")

    #expect(
      program.heard == [
        "harbour=Staithes", "next harbour", "skip extra", "back mark", "extra=Comments",
        "next extra", "mark=Pass", "submit extra=Comments harbour=Staithes mark=Pass",
      ])
  }

  @Test
  func
    `questions in a list submit nothing on Enter while a required question has no answer, and show that question`()
  {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) {
      form(program).questionsStyle(.list)
    }
    screen.press(.tab)

    screen.press(.enter)
    screen.press(.enter)

    #expect(program.heard == ["harbour=Whitby", "select mark"])
    #expect(screen.text.contains("Not yet"), "\(screen.text)")
  }

  @Test
  func `a style reaches every questionnaire under it, and the nearest one wins`() {
    let questions = Questions(items: [Question(id: "a", choices: ["b"])])
    let view = Col {
      questions
      questions.questionsStyle(.inline)
      questions.questionsStyle(.automatic)
    }
    .questionsStyle(.list)

    #expect(
      sentLooks(of: "questions", in: view) == [.name("list"), .name("inline"), nil])
  }

  @Test
  func `the shown question and the ticks stay as the style changes`() throws {
    let model = Model()
    let screen = StyledScreen(columns: 60, rows: 14) {
      form(Program()).questionsStyle(model.style)
    }
    try screen.click("Next")
    try screen.click("Comments")

    for style in [QuestionsStyle.inline, .list, .steps] {
      model.style = style
      #expect(screen.text.contains("What else?"), "\(screen.text)")
      #expect(screen.text.contains("✓] Comments"), "\(screen.text)")
    }
  }

  @Test
  func `disabled questions draw dim and take no key and no click`() async throws {
    let program = Program()
    let screen = try await listScreen(
      of: { ListViewApp { form(program).disabledContent() } }, columns: 60, rows: 14,
      keys: [listKey(.tab), listKey(.down), listKey(.enter)])
    let styled = StyledScreen(columns: 60, rows: 14) {
      form(program).disabledContent()
    }
    try styled.click("Staithes")
    styled.press(.pageDown)

    #expect(program.heard.isEmpty)
    #expect(styled.text.contains("[Next"), "\(styled.text)")
    #expect(!styled.text.contains("▐"), "\(styled.text)")
    #expect(
      screen.rows.joined().allSatisfy {
        $0.cell.character == " "
          || ScreenGrid.style(of: $0.cell, palette: screen.palette) == "fg=disabled"
      })
  }
}

@Observable
private final class Model {
  var caret = 6
  var step: Int?
  var style = QuestionsStyle.steps
}
