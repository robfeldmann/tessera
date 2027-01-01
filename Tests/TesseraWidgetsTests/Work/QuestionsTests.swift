import Observation
@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalANSI
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// What a questionnaire told its program, with the text of its line, which the program owns.
@MainActor
private final class Program {
  var answers: [String: QuestionsControlAnswer] = [:]
  var heard: [String] = []
  var written = ""
}

/// The choices of a question as one string.
private func spelled(_ answer: QuestionsControlAnswer?) -> String {
  switch answer {
  case .one(let value): value
  case .many(let values): values.joined(separator: "+")
  case nil: "none"
  }
}

/// Which harbour, which extras, or one written instead, and a mark that must be given.
@MainActor
private func form(_ program: Program) -> some View {
  QuestionsControl(
    items: [
      QuestionsControlItem(
        id: "harbour", prompt: "Which harbour?", choices: ["Whitby", "Staithes"]),
      QuestionsControlItem(
        id: "extra", prompt: "What else?", choices: ["Names", "Comments"]
      )
      .multi()
      .other(.placeholder("Something else")),
      QuestionsControlItem(
        id: "mark", prompt: "Which mark?", choices: ["Pass", "Not yet"]
      )
      .required(),
    ],
    submit: "Send back"
  ) {
    Input(text: program.written)
      .placeholder("Something else")
      .onChange { program.written = $0 }
      .id("extra.other")
  }
  .onAction { action, item in program.heard.append("\(action.name) \(item)") }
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
  QuestionsControl(
    items: [
      QuestionsControlItem(id: "note", prompt: "Anything else?", choices: ["No"])
        .other(.placeholder("In words"))
    ],
    submit: "Send back"
  ) {
    Input(text: program.written)
      .onChange { program.written = $0 }
      .id("note.other")
  }
  .onChange { program.answers[$0] = $1 }
  .onSubmit { answers in
    program.heard += answers.sorted { $0.key < $1.key }
      .map { "\($0.key)=\(spelled($0.value))" }
  }
}

/// Two questions answered only in words, shown by `step` when the program gives one.
@MainActor
private func letters(_ first: Program, _ second: Program, step: Int? = nil) -> some View {
  QuestionsControl(
    items: [
      QuestionsControlItem(id: "first", prompt: "First?").other(.placeholder("In words")),
      QuestionsControlItem(id: "second", prompt: "Second?").other(
        .placeholder("In words")),
    ],
    step: step
  ) {
    Input(text: first.written)
      .onChange { first.written = $0 }
      .id("first.other")
    Input(text: second.written)
      .onChange { second.written = $0 }
      .id("second.other")
  }
}

/// The tab a program shows beside its questions.
@MainActor
@Observable
private final class Shown {
  var tab = "A"
}

/// Tabs beside a form whose first question has to be answered.
@MainActor
private func besideTabs(_ shown: Shown, _ variant: QuestionsStyle) -> some View {
  VStack {
    TabBar(
      selection: shown.tab,
      items: [TabBarItem("A", value: "A"), TabBarItem("B", value: "B")]
    )
    .onSelect { shown.tab = $0 }
    QuestionsControl(
      items: [
        QuestionsControlItem(id: "a", prompt: "A?", choices: ["Yes"]).required(),
        QuestionsControlItem(id: "b", prompt: "B?", choices: ["Yes"]),
      ]
    )
    .questionsStyle(variant)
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
      QuestionsControl(
        items: [
          QuestionsControlItem(id: "a", prompt: "First?").other(.placeholder("In words"))
        ]
      ) {
        Input(text: program.written)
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
      QuestionsControl(
        items: [
          QuestionsControlItem(id: "a", prompt: "First?").other(.placeholder("In words")),
          QuestionsControlItem(id: "b", prompt: "Second?").other(
            .placeholder("In words")),
        ],
        step: model.step
      ) {
        Input(text: "").id("a.other")
        Input(text: program.written)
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
    let items = [
      QuestionsControlItem(id: "a", prompt: "Name?").other(.placeholder(placeholder))
    ]
    let empty = StyledScreen(columns: 60, rows: 6) { QuestionsControl(items: items) }
    let answered = StyledScreen(columns: 60, rows: 6) {
      QuestionsControl(items: items, answers: ["a": .one("Sandsend\nharbour")])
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
      QuestionsControl(
        items: [
          QuestionsControlItem(id: "a", prompt: "Which\nharbour?", choices: ["Whitby"]),
          QuestionsControlItem(id: "b", prompt: "Which mark?", choices: ["Pass"]),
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
    let questions = QuestionsControl(items: [
      QuestionsControlItem(id: "a", choices: ["b"])
    ])
    let view = VStack {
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
  func `a button that cannot be pressed names no key and keeps its cells`() throws {
    let screen = StyledScreen(columns: 60, rows: 14) { form(Program()) }
    func buttons() throws -> String {
      String(
        try #require(
          screen.text.split(separator: "\n").first { $0.contains("Back") },
          "\(screen.text)"))
    }

    let first = try buttons()
    screen.press(.tab)
    screen.press(.pageDown)
    let second = try buttons()

    // Off on the first question, where the key of `Back` would do nothing.
    #expect(!first.contains("[]"), "\(first)")
    #expect(!first.contains("pgup"), "\(first)")
    #expect(second.contains("["), "\(second)")
    #expect(
      first.range(of: "Next").map {
        first.distance(from: first.startIndex, to: $0.lowerBound)
      }
        == second.range(of: "Next").map {
          second.distance(from: second.startIndex, to: $0.lowerBound)
        })
  }

  @Test(
    arguments: [
      (ColorCapability.truecolor, nil, Charset.unicode, " Back "),
      (.ansi16, nil, .unicode, " Back "),
      // A light terminal of sixteen colours has no fill, so nothing but the brackets
      // shows that there is a button.
      (.ansi16, "0;15", .unicode, "[Back"),
      (.noColor, nil, .unicode, "[Back"),
      (.truecolor, nil, .ascii, "[Back"),
      (.noColor, nil, .ascii, "[Back"),
    ])
  func `a button that is off has blank ends only beside bracket keys and over a fill`(
    depth: ColorCapability, colorFGBG: String?, charset: Charset, start: String
  ) throws {
    let screen = StyledScreen(columns: 60, rows: 14) {
      form(Program())
        .environment(\.charset, charset)
        .environment(
          \.styleRoles,
          StyleRoles(TerminalColorInputs(depth: depth, colorFGBG: colorFGBG)))
    }
    func row() throws -> Substring {
      try #require(
        screen.text.split(separator: "\n").first { $0.contains("Back") },
        "\(screen.text)")
    }
    func column(of title: String, in row: Substring) throws -> Int {
      let found = try #require(row.firstRange(of: title), "\(row)")
      return row.distance(from: row.startIndex, to: found.lowerBound)
    }

    let first = try row()
    screen.press(.tab)
    screen.press(.pageDown)
    let second = try row()

    // `Back` is off on the first question and on from the second.
    #expect(first.hasPrefix(start), "\(first)")
    #expect(!second.hasPrefix(" "), "\(second)")
    let skip = (try column(of: "Skip", in: first), try column(of: "Skip", in: second))
    #expect(skip.0 == skip.1, "\(first)\n\(second)")
  }

  @Test
  func `a list and disabled questions keep the brackets of a button that is off`() {
    let truecolor = StyleRoles(TerminalColorInputs(depth: .truecolor))
    let list = StyledScreen(columns: 60, rows: 14) {
      form(Program())
        .questionsStyle(.list)
        .environment(\.styleRoles, truecolor)
    }
    let disabled = StyledScreen(columns: 60, rows: 14) {
      form(Program())
        .disabledAround()
        .environment(\.styleRoles, truecolor)
    }

    #expect(list.text.contains("[Send back"), "\(list.text)")
    #expect(disabled.text.contains("[Back"), "\(disabled.text)")
  }

  @Test
  func `a written answer is marked once its text is part of the answer`() throws {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) { note(program) }
    func line() throws -> String {
      String(
        try #require(
          screen.text.split(separator: "\n").first { $0.contains("2 ") }, "\(screen.text)"
        ))
    }

    screen.press(.tab)
    screen.press(.character("2"))
    #expect(try line().contains("○"), "\(screen.text)")

    type("x", into: screen)
    #expect(try line().contains("◉"), "\(screen.text)")

    // Choosing sets the text aside.
    screen.press(.up)
    screen.press(.character("1"))
    #expect(try line().contains("○"), "\(screen.text)")
  }

  @Test
  func `disabled questions draw dim and take no key and no click`() async throws {
    let program = Program()
    let screen = try await listScreen(
      of: { ListViewApp { form(program).disabledAround() } }, columns: 60, rows: 14,
      keys: [listKey(.tab), listKey(.down), listKey(.enter)])
    let styled = StyledScreen(columns: 60, rows: 14) {
      form(program).disabledAround()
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

/// A question answered already, then three choices and a written answer, then a last one.
@MainActor
@Suite
struct `Questions that nothing hears` {
  private let items = [
    QuestionsControlItem(id: "a", prompt: "First?", choices: ["Yes", "No"]),
    QuestionsControlItem(id: "b", prompt: "Second?", choices: ["Red"]),
  ]

  @Test(arguments: [QuestionsStyle.steps, .list, .inline])
  func `no submit is drawn or listed without onSubmit`(style: QuestionsStyle) throws {
    let screen = StyledScreen(columns: 60, rows: 20) {
      QuestionsControl(items: items, step: 1).questionsStyle(style)
    }
    #expect(!screen.text.contains("Submit"))
    let legend = screen.graph.keyDeclarations().map(\.declaration.label)
    #expect(!legend.contains("Submit"))
    // The last question has nowhere to be left out to.
    #expect(!screen.text.contains("Skip"))
  }

  @Test(arguments: [QuestionsStyle.steps, .list, .inline])
  func `no questions draw nothing and list no key`(style: QuestionsStyle) {
    let screen = StyledScreen(columns: 60, rows: 8) {
      QuestionsControl(items: []).onSubmit { _ in }.questionsStyle(style)
    }
    #expect(!screen.text.contains { !$0.isWhitespace })
    #expect(screen.graph.keyDeclarations().isEmpty)
  }

  @Test
  func `the cursor is scrolled into view`() {
    let choices = (1...30).map { QuestionsControlChoice("choice \($0)") }
    let screen = StyledScreen(columns: 40, rows: 8) {
      ScrollView {
        QuestionsControl(items: [
          QuestionsControlItem(id: "a", prompt: "Which?", choices: choices)
        ])
      }
    }
    for _ in 0..<20 {
      screen.press(.down)
    }
    #expect(screen.text.contains("choice 21"))
  }
}

@MainActor private func keyed(_ style: QuestionsStyle) -> some View {
  VStack {
    QuestionsControl(
      items: [
        QuestionsControlItem(id: "first", prompt: "First?", choices: ["Yes"]),
        QuestionsControlItem(
          id: "second", prompt: "Second?", choices: ["Names", "Data", "Tests"]
        ).other(.placeholder("Something else")),
        QuestionsControlItem(id: "third", prompt: "Third?", choices: ["No"]),
      ], step: 1
    )
    .questionsStyle(style)
    Text("END")
  }
}

@MainActor private func keyedRows(
  _ style: QuestionsStyle, glyphs: TerminalGlyphs, typing: Bool, columns: Int = 60
) async throws -> [String] {
  let screen = try await listScreen(
    of: { ListViewApp { keyed(style) } }, columns: columns, rows: 20,
    profile: TerminalProfile(glyphs: glyphs),
    keys: [listKey(.tab)] + (typing ? [listKey(.character("4"))] : []))
  return screen.textRows
}

@MainActor
@Suite
struct `Questions keys drawn` {
  @Test(arguments: [(TerminalGlyphs.unicode, "↑ choices"), (.ascii, "up choices")])
  func `the legend says the way back to the choices only while writing`(
    glyphs: TerminalGlyphs, hint: String
  ) async throws {
    func legend(_ keys: [InputEvent]) async throws -> String {
      let screen = try await listScreen(
        of: {
          ListViewApp {
            VStack(alignment: .leading, spacing: 0) {
              keyed(.steps)
              Status { KeyLegend() }
            }
          }
        }, columns: 40, rows: 20, profile: TerminalProfile(glyphs: glyphs),
        keys: [listKey(.tab)] + keys)
      return screen.textRows.joined(separator: "\n")
    }

    let onChoice = try await legend([])
    let writing = try await legend([listKey(.character("4"))])
    let back = try await legend([listKey(.character("4")), listKey(.up)])

    #expect(!onChoice.contains(hint), "\(onChoice)")
    #expect(writing.contains(hint), "\(writing)")
    // At 40 columns `back`, which its button names, goes before the way on.
    #expect(writing.contains("next"), "\(writing)")
    #expect(!back.contains(hint), "\(back)")
  }

  @Test(arguments: [QuestionsStyle.steps, .inline])
  func `the closing bracket turns no tab while a required question waits`(
    variant: QuestionsStyle
  ) {
    let shown = Shown()
    let screen = StyledScreen(columns: 90, rows: 14) { besideTabs(shown, variant) }
    screen.press(.tab)

    screen.press(.character("]"))

    #expect(shown.tab == "A")
  }

  @Test(arguments: ["j", "l", "4"] as [Character])
  func `a key held into the written answer types nothing until pressed again`(
    character: Character
  ) {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) {
      QuestionsControl(
        items: [
          QuestionsControlItem(
            id: "q", prompt: "Which?", choices: ["Yes", "No", "Maybe"]
          )
          .other(.placeholder("In words"))
        ]
      ) {
        Input(text: program.written)
          .onChange { program.written = $0 }
          .id("q.other")
      }
    }
    func hold(_ times: Int) {
      for index in 0..<times {
        screen.graph.layoutIfNeeded()
        let kind: KeyEventKind = index == 0 ? .press : .repeat
        _ = screen.graph.dispatch(.key(Key(code: .character(character), kind: kind)))
        screen.graph.update()
      }
    }
    screen.press(.tab)
    screen.press(.character("1"))

    hold(7)

    #expect(program.written.isEmpty)
    #expect(
      screen.text.contains(character == "4" ? "◉ Yes" : "◉ Maybe"), "\(screen.text)")

    hold(2)

    #expect(program.written == String(repeating: character, count: 2))
  }

  @Test
  func `the program hears a pick taken back as no answer`() {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) { note(program) }
    screen.press(.character(" "))
    #expect(program.answers == ["note": .one("No")])

    screen.press(.character(" "))

    #expect(program.answers.isEmpty)
  }

  @Test
  func `a key that entered the written answer repeats again once the line has it`() {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) { note(program) }
    screen.press(.tab)
    screen.press(.right)
    type("abcdef", into: screen)
    screen.press(.up)
    screen.press(.character("1"))
    screen.press(.right)
    for _ in 0..<6 {
      screen.press(.left)
    }

    for index in 0..<4 {
      screen.graph.layoutIfNeeded()
      let kind: KeyEventKind = index == 0 ? .press : .repeat
      _ = screen.graph.dispatch(.key(Key(code: .right, kind: kind)))
      screen.graph.update()
    }
    screen.press(.character("X"))

    #expect(program.written == "abcdXef")
  }

  @Test(arguments: [TerminalGlyphs.ascii, .unicode, .nerdFont])
  func
    `the buttons name the brackets on a choice and the page keys in the written answer`(
      glyphs: TerminalGlyphs
    ) async throws
  {
    let onChoice = try await keyedRows(.steps, glyphs: glyphs, typing: false)
    let typing = try await keyedRows(.steps, glyphs: glyphs, typing: true)
    let row = try #require(onChoice.firstIndex { $0.contains("Back") })
    let written = typing[row]

    // In ASCII a bracket would read as part of the button's frame.
    if glyphs == .ascii {
      #expect(onChoice[row] == written)
    } else {
      #expect(onChoice[row].contains("Back  ["), "\(onChoice[row])")
      #expect(onChoice[row].contains("Skip  ]"), "\(onChoice[row])")
      #expect(!written.contains("Back  [▌"), "\(written)")
      #expect(!written.contains("Skip  ]"), "\(written)")
    }
    for title in ["Back", "Skip", "Next"] {
      #expect(
        column(of: title, in: onChoice[row]) == column(of: title, in: written),
        "\(onChoice[row])\n\(written)")
    }
  }

  @Test(arguments: [QuestionsStyle.steps, .inline, .list])
  func `the written answer is drawn with the number after the choices'`(
    style: QuestionsStyle
  ) async throws {
    let rows = try await keyedRows(style, glyphs: .unicode, typing: false)
    let line = try #require(rows.first { $0.contains("Something else") }, "\(rows)")

    #expect(line.trimmingCharacters(in: .whitespaces).hasPrefix("4 "), "\(line)")
  }

  @Test
  func `the inline help names the key that skips and takes the same rows`() async throws {
    for columns in 24...72 {
      let onChoice = try await keyedRows(
        .inline, glyphs: .unicode, typing: false, columns: columns)
      let typing = try await keyedRows(
        .inline, glyphs: .unicode, typing: true, columns: columns)

      #expect(
        onChoice.firstIndex { $0.hasPrefix("END") }
          == typing.firstIndex { $0.hasPrefix("END") }, "\(columns) columns")
    }
    let onChoice = try await keyedRows(.inline, glyphs: .unicode, typing: false)
    let typing = try await keyedRows(.inline, glyphs: .unicode, typing: true)

    #expect(onChoice.joined().contains("4 to write your own, ] skips"), "\(onChoice)")
    #expect(typing.joined().contains("PgDn skips"), "\(typing)")
  }

  @Test
  func `brackets, letters and digits are typed into the written answer`() {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) { note(program) }

    screen.press(.tab)
    screen.press(.character("2"))
    type("j[k]1", into: screen)

    #expect(program.written == "j[k]1")
  }

  @Test
  func `a click on the written answer's number puts the cursor in it`() throws {
    let program = Program()
    let screen = StyledScreen(columns: 60, rows: 14) { note(program) }

    try screen.click("2")
    type("x", into: screen)

    #expect(program.written == "x")
  }

  @Test
  func `the legend lists the brackets on a choice and the page keys in the line`() {
    var questions = QuestionsControl(
      items: [
        QuestionsControlItem(id: "first", choices: ["Yes"]),
        QuestionsControlItem(id: "second", choices: ["No"]).other(.enabled),
        QuestionsControlItem(id: "third", choices: ["No"]),
      ], step: 1)
    var state = questions.viewState
    questions.reconcile(&state, isFocused: true, in: EnvironmentValues())
    questions.viewState = state
    func listed() -> [KeyCode] {
      questions.keyBindings.filter(\.isListed).map(\.key.code)
    }

    #expect(
      listed() == [.down, .character(" "), .enter, .character("["), .character("]")])

    _ = questions.viewState.model.clickLine()

    #expect(listed() == [.up, .enter, .pageUp, .pageDown])
  }

  @Test
  func `the legend says Enter chooses exactly where it picks and stays`() {
    var questions = QuestionsControl(
      items: [
        QuestionsControlItem(id: "one", choices: ["A", "B"]),
        QuestionsControlItem(id: "many", choices: ["A"]).multi(),
        QuestionsControlItem(id: "mark", choices: ["A"]).other(.enabled).required(),
      ]
    )
    .onSubmit { _ in }
    var state = questions.viewState
    questions.reconcile(&state, isFocused: true, in: EnvironmentValues())
    questions.viewState = state
    let words = Wording().legend
    func expectEnter(_ label: String, sourceLocation: SourceLocation = #_sourceLocation) {
      let listed = questions.keyBindings.first { $0.key.code == .enter }?.label
      var pressed = questions.viewState.model
      let response = pressed.press(
        Key(code: .enter), isOnFirstLine: true, isOnLastLine: true)
      var picks = false
      if case .taken(.change) = response {
        picks = pressed.shownIndex == questions.viewState.model.shownIndex
      }
      #expect(listed == label, sourceLocation: sourceLocation)
      #expect(picks == (label == words.choose), sourceLocation: sourceLocation)
    }
    func press(_ code: KeyCode) {
      _ = questions.viewState.model.press(
        Key(code: code), isOnFirstLine: true, isOnLastLine: true)
    }

    expectEnter(words.choose)
    press(.enter)
    expectEnter(words.nextQuestion)
    press(.character(" "))
    // The pick taken back: the screen is as it began, and Enter goes on.
    expectEnter(words.nextQuestion)
    press(.enter)
    expectEnter(words.nextQuestion)
    press(.enter)
    expectEnter(words.choose)
    // Text written in the pick's place.
    questions.viewState.model.write("In words", to: "mark")
    expectEnter(words.submit)
  }

  @Test
  func `the legend says take back on the only pick of an optional question`() {
    var questions = QuestionsControl(items: [
      QuestionsControlItem(id: "q", choices: ["Yes"])
    ])
    var state = questions.viewState
    questions.reconcile(&state, isFocused: true, in: EnvironmentValues())
    questions.viewState = state
    _ = questions.viewState.model.clickChoice("Yes")

    let space = questions.keyBindings.first { $0.key.code == .character(" ") }

    #expect(space?.label == Wording().legend.takeBack)
  }

  @Test
  func `the legend leaves the next keys out while a required question waits`() {
    var questions = QuestionsControl(
      items: [
        QuestionsControlItem(id: "first", choices: ["Yes"]).required(),
        QuestionsControlItem(id: "second", choices: ["No"]),
      ])
    var state = questions.viewState
    questions.reconcile(&state, isFocused: true, in: EnvironmentValues())
    questions.viewState = state

    #expect(
      questions.keyBindings.filter(\.isListed).map(\.key.code)
        == [.down, .character(" "), .enter])
  }

  @Test
  func `the legend lists Enter only where a required question lets it go on`() {
    var questions = QuestionsControl(
      items: [
        QuestionsControlItem(id: "first", choices: ["Yes"]).multi().required(),
        QuestionsControlItem(id: "second", choices: ["No"]),
      ])
    var state = questions.viewState
    questions.reconcile(&state, isFocused: true, in: EnvironmentValues())
    questions.viewState = state
    func listsEnter() -> Bool {
      questions.keyBindings.contains { $0.key.code == .enter && $0.isListed }
    }

    #expect(!listsEnter())
    _ = questions.viewState.model.clickChoice("Yes")
    #expect(listsEnter())
  }

  private func column(of title: String, in row: String) -> Int? {
    row.firstRange(of: title).map {
      row.distance(from: row.startIndex, to: $0.lowerBound)
    }
  }
}

@Observable
private final class Model {
  var caret = 6
  var step: Int?
  var style = QuestionsStyle.steps
}
