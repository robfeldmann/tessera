import TesseraCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// How far the program gets.
private let reach = Question(
  id: "reach", prompt: "How far does draw.py get?",
  choices: ["To the end", "Part of the way", "It never starts"])

/// How well the report explains it, with a description, and details on the choices.
private func explain(details: Bool = true) -> Question {
  var question = Question(
    id: "explain", prompt: "How well does the report explain the program?",
    choices: [
      QuestionChoice(
        value: "Clearly", label: "Clearly",
        detail: details ? "A reader could write the program from it" : nil),
      QuestionChoice(
        value: "In part", label: "In part",
        detail: details ? "The loop is explained, the colours are not" : nil),
      QuestionChoice(
        value: "Hardly", label: "Hardly",
        detail: details ? "It says what the program does, not how" : nil),
      "No report",
    ]
  )
  .required()
  if details {
    question = question.description("Read it as if you had never seen the code.")
  }
  return question
}

/// What to work on next: one to three, and a line to write another.
private let work = Question(
  id: "work", prompt: "What should Noor work on next?",
  choices: [
    QuestionChoice(
      value: "Missing values", label: "Missing values",
      detail: "A harbour without a lamp"),
    QuestionChoice(value: "Names", label: "Names", detail: "What x and y stand for"),
    QuestionChoice(
      value: "Trying odd data", label: "Trying odd data",
      detail: "An empty file, one harbour, a hundred"),
    "Comments",
  ]
)
.description("Pick one to three.")
.multi()
.other(.placeholder("Something else"))

/// The mark the report gets.
private let mark = Question(
  id: "mark", prompt: "Which mark does it get?",
  choices: ["Pass", "Pass, with a second draft", "Not yet"]
)
.required()

/// The answers the four questions have, on the second of them.
private let answered: [String: QuestionAnswer] = [
  "reach": "Part of the way", "explain": "In part",
]

@MainActor
private func anatomy() -> some View {
  Questions(items: [reach, explain(), work, mark], step: 1, answers: answered)
}

@MainActor
private func severalAnswers() -> some View {
  Questions(
    items: [reach, explain(), work, mark], step: 2,
    answers: ["work": ["Missing values", "Trying odd data"]]
  ) {
    Input().placeholder("Something else").id("work.other")
  }
}

@MainActor
private func lastStep() -> some View {
  Questions(items: [reach, explain(), work, mark], step: 3, submit: "Send back")
}

@MainActor
private func inline() -> some View {
  Questions(
    items: [reach, Question(id: "runs", prompt: "Does it run?", choices: ["Yes"])],
    answers: ["reach": "Part of the way"]
  )
  .questionsStyle(.inline)
}

@MainActor
private func list() -> some View {
  Questions(
    items: [
      reach, Question(id: "explain", prompt: explain().prompt, choices: ["In part"]),
      Question(
        id: "work", prompt: work.prompt,
        choices: ["Missing values", "Names", "Trying odd data"]
      )
      .multi(),
      mark,
    ],
    step: 2,
    answers: [
      "reach": "Part of the way", "explain": "In part", "work": ["Missing values"],
    ],
    submit: "Send back"
  )
  .questionsStyle(.list)
}

/// The second question without its description and details.
@MainActor
private func plain() -> some View {
  Questions(
    items: [reach, explain(details: false), work, mark], step: 1, answers: answered)
}

@MainActor
private func severalInASCII() -> some View {
  Questions(
    items: [
      reach, explain(),
      Question(
        id: "work", prompt: work.prompt,
        choices: ["Missing values", "Names", "Trying odd data"]
      )
      .multi()
      .other(.placeholder("Something else")),
      mark,
    ],
    step: 2, answers: ["work": ["Missing values", "Trying odd data"]]
  ) {
    Input().placeholder("Something else").id("work.other")
  }
}

/// The difference between what `root` shows after `keys` and `wireframe`, or `nil` when
/// they are the same cell for cell.
@MainActor
private func difference<Root: View>(
  _ wireframe: Wireframe, columns: Int, profile: TerminalProfile = listProbe,
  keys: [InputEvent] = [], of root: @escaping @MainActor () -> Root
) async throws -> String? {
  let screen = try await listScreen(
    of: { ListViewApp(root) }, columns: columns, rows: wireframe.rowCount,
    profile: profile, keys: keys)
  return wireframe.difference(from: screen, column: 0, row: 0, isWholeScreen: true).map {
    "\(columns) columns: \($0)"
  }
}

@MainActor
@Suite
struct QuestionsLayoutTests {
  @Test
  func `questions draw one question at a time as their page shows`() async throws {
    let differences = [
      try await difference(
        Wireframe.fence("docs/design/kinds/questions.md", "anatomy"), columns: 80,
        of: anatomy),
      try await difference(
        Wireframe.fence("docs/design/kinds/questions.md", "steps-40"), columns: 40,
        of: anatomy),
      try await difference(
        Wireframe.fence("docs/design/kinds/questions.md", "multi-80"), columns: 80,
        keys: [listKey(.down)], of: severalAnswers),
      try await difference(
        Wireframe.fence("docs/design/kinds/questions.md", "multi-40"), columns: 40,
        keys: [listKey(.down)], of: severalAnswers),
      try await difference(
        Wireframe.fence("docs/design/kinds/questions.md", "required-40"), columns: 40,
        of: lastStep),
    ].compactMap(\.self)
    #expect(differences.isEmpty, "\(differences.joined(separator: "\n"))")
  }

  @Test
  func `questions draw their inline and list looks as their page shows`() async throws {
    let differences = [
      try await difference(
        Wireframe.fence("docs/design/kinds/questions.md", "inline-80"), columns: 80,
        of: inline),
      try await difference(
        Wireframe.fence("docs/design/kinds/questions.md", "inline-40"), columns: 40,
        of: inline),
      try await difference(
        Wireframe.fence("docs/design/kinds/questions.md", "list-80"), columns: 80,
        of: list),
      try await difference(
        Wireframe.fence("docs/design/kinds/questions.md", "list-40"), columns: 40,
        of: list),
    ].compactMap(\.self)
    #expect(differences.isEmpty, "\(differences.joined(separator: "\n"))")
  }

  @Test
  func `questions keep their marks without colour and in ASCII`() async throws {
    let differences = [
      try await difference(
        Wireframe.fence("docs/design/kinds/questions.md", "mono-40"), columns: 40,
        profile: listNoColour, of: plain),
      try await difference(
        Wireframe.fence("docs/design/kinds/questions.md", "ascii-40"), columns: 40,
        profile: listAscii, keys: [listKey(.down)], of: severalInASCII),
      try await difference(
        Wireframe.fence("docs/design/kinds/questions.md", "ascii-radio-40"), columns: 40,
        profile: listAscii, of: inline),
    ].compactMap(\.self)
    #expect(differences.isEmpty, "\(differences.joined(separator: "\n"))")
  }
}
