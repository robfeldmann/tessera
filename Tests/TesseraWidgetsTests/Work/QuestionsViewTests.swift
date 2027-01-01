@_spi(Kinds) import TesseraCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private enum Plan: String, CaseIterable, Identifiable {
  case deliveries
  case phone
  case web
  var id: Self { self }
}

private struct Extra: Identifiable {
  var id: String
  var plan: Plan
}

private enum Day: CaseIterable {
  case friday
  case monday
}

/// The answers a program keeps, which outlive the questions that ask for them.
@MainActor
private final class Answers {
  var first: Plan?
  var days: Set<Day> = []
  var otherDay = ""
  var note = ""
  var step = 0
  var stepWrites: [Int] = []
  var asksDays = true
  var sent = 0

  var stepBinding: Binding<Int> {
    Binding(
      get: { self.step },
      set: {
        self.step = $0
        self.stepWrites.append($0)
      })
  }

  func binding<Value>(_ path: ReferenceWritableKeyPath<Answers, Value>) -> Binding<Value>
  {
    Binding(get: { self[keyPath: path] }, set: { self[keyPath: path] = $0 })
  }

}

/// Three questions: one answer, several or one in words, and words alone.
@MainActor
private func errands(_ answers: Answers, step: Binding<Int>? = nil) -> Questions {
  Questions(step: step) {
    Question("What first?", selection: answers.binding(\.first)) {
      Text("Deliveries").tag(.deliveries).help("Book a rider")
      Text("Phone").tag(.phone)
    }
    .required()
    if answers.asksDays {
      Question("Which days?", selection: answers.binding(\.days)) {
        Text("Monday").tag(.monday)
        Text("Friday").tag(.friday)
      }
      .written(answers.binding(\.otherDay), prompt: "another day")
    }
    Question("Anything else?", text: answers.binding(\.note), prompt: "In words")
  }
  .onSubmit { answers.sent += 1 }
}

@MainActor
private func screen(
  _ answers: Answers, step: Binding<Int>? = nil, columns: Int = 60, rows: Int = 20
) -> StyledScreen {
  let screen = StyledScreen(columns: columns, rows: rows) { errands(answers, step: step) }
  screen.press(.tab)
  return screen
}

extension StyledScreen {
  @MainActor
  fileprivate func type(_ text: String) {
    for character in text {
      press(.character(character))
    }
  }

  @MainActor
  fileprivate func paste(_ text: String) {
    graph.layoutIfNeeded()
    _ = graph.dispatch(.paste(text))
    graph.update()
  }
}

/// Every way a builder takes its parts, for choices and for questions. That it compiles
/// with no type named at a tag is the check.
private struct Named: Hashable, CustomStringConvertible {
  var number: Int
  var description: String { "same" }
}

@QuestionsBuilder @MainActor
private func sharedQuestions(_ answers: Answers) -> QuestionGroup {
  Question("shared", text: answers.binding(\.note))
}

@ChoiceBuilder<Plan>
private func sharedChoices() -> ChoiceGroup<Plan> {
  Text("shared").tag(.web)
}

@MainActor
private func everyForm(
  _ answers: Answers, extras: [Extra], flag: Bool, kind: Plan
) -> Questions {
  Questions {
    Question("Choices", selection: answers.binding(\.first)) {
      if flag {
        Text("if").tag(.deliveries)
      }
      if flag {
        Text("then").tag(.phone)
      } else {
        Text("else").tag(.web)
      }
      switch kind {
      case .deliveries: Text("case one").tag(.deliveries)
      case .phone, .web: Text("case two").tag(.phone)
      }
      sharedChoices()
      for plan in Plan.allCases {
        Text(plan.rawValue).tag(plan)
      }
      ForEach(extras) { extra in Text(extra.id).tag(extra.plan) }
      ForEach(Plan.allCases, id: \.self) { plan in Text(plan.rawValue).tag(plan) }
      if #available(macOS 10.15, *) {
        Text("available").tag(.web).help("sometimes")
      }
    }
    if flag {
      Question("if", text: answers.binding(\.note))
    }
    if flag {
      Question("then", text: answers.binding(\.note))
    } else {
      Question("else", text: answers.binding(\.note))
    }
    switch kind {
    case .deliveries: Question("case one", text: answers.binding(\.note))
    case .phone, .web: Question("case two", text: answers.binding(\.note))
    }
    sharedQuestions(answers)
    for name in ["for a", "for b"] {
      Question(name, text: answers.binding(\.note))
    }
    ForEach(extras) { extra in Question(extra.id, text: answers.binding(\.note)) }
    ForEach(Plan.allCases, id: \.self) { plan in
      Question(plan.rawValue, text: answers.binding(\.note))
    }
    if #available(macOS 10.15, *) {
      Question("available", text: answers.binding(\.note))
    }
  }
}

@MainActor
@Suite
struct `Questions from a builder` {
  @Test
  func `every builder form is asked, each question under a name of its own`() {
    let answers = Answers()
    let extras = [Extra(id: "x", plan: .web), Extra(id: "y", plan: .phone)]
    let view = everyForm(answers, extras: extras, flag: true, kind: .deliveries)

    let prompts = view.entries.map(\.item.prompt)

    #expect(
      prompts == [
        "Choices", "if", "then", "case one", "shared", "for a", "for b", "x", "y",
        "deliveries",
        "phone",
        "web", "available",
      ])
    #expect(Set(view.entries.map(\.item.id)).count == view.entries.count)
    // Equal tags are one choice, the first of them.
    #expect(view.entries[0].item.choices.map(\.label) == ["if", "then", "shared"])
  }

  @Test
  func `one answer and several are written to their bindings as values`() {
    let answers = Answers()
    let screen = screen(answers)

    screen.press(.character("2"))
    #expect(answers.first == .phone)
    screen.press(.enter)
    screen.press(.character("1"))
    screen.press(.character("2"))
    #expect(answers.days == [.monday, .friday])
    screen.press(.character("1"))
    #expect(answers.days == [.friday])
  }

  @Test
  func `one question draws no Back, two draw it`() {
    let one = StyledScreen(columns: 40, rows: 8) {
      Questions { Question("Anything?", text: .constant("")) }
    }
    #expect(!one.text.contains("Back"))
    #expect(screen(Answers()).text.contains("Back"))
  }

  @Test
  func `a required question holds Submit until it has an answer`() throws {
    let answers = Answers()
    answers.asksDays = false
    let screen = screen(answers)

    screen.press(.enter)
    #expect(answers.first == .deliveries)
    screen.press(.character(" "))
    #expect(answers.first == .deliveries, "a required question keeps its pick")
    #expect(!screen.text.contains("Skip"), "\(screen.text)")
    screen.press(.enter)
    #expect(screen.text.contains("Anything else?"), "\(screen.text)")
    #expect(
      !screen.text.contains("Skip"), "the last question has no Skip: \(screen.text)")
    screen.press(.enter)

    #expect(answers.sent == 1)
  }

  @Test(arguments: [QuestionsStyle.steps, .inline])
  func `the keys that skip send nothing on the last question`(style: QuestionsStyle) {
    var control = QuestionsControl(items: [
      QuestionsControlItem(id: "a", prompt: "A?", choices: ["yes"])
    ])
    var heard: [ActionName] = []
    control = control.onAction { action, _ in heard.append(action) }
    let screen = StyledScreen(columns: 60, rows: 12) { control.questionsStyle(style) }
    screen.press(.tab)

    screen.press(.character("]"))
    screen.press(.pageDown)

    #expect(heard.isEmpty)
  }

  @Test
  func `Skip moves on from an optional question and clears nothing`() throws {
    let answers = Answers()
    answers.first = .phone
    let screen = screen(answers)
    screen.press(.enter)
    #expect(screen.text.contains("Skip"), "\(screen.text)")

    try screen.click("Skip")

    #expect(screen.text.contains("Anything else?"), "\(screen.text)")
    #expect(answers.first == .phone)
    #expect(answers.days.isEmpty)
  }

  @Test
  func `with several answers the ticks and the written text stand together`() {
    let answers = Answers()
    answers.days = [.monday]
    let screen = screen(answers, step: answers.stepBinding)
    answers.step = 1
    #expect(screen.text.contains("Which days?"), "\(screen.text)")

    screen.press(.character("3"))
    screen.paste("日曜日の朝")
    screen.type(" 🚲")

    #expect(answers.otherDay == "日曜日の朝 🚲")
    #expect(answers.days == [.monday])

    screen.press(.up)
    screen.press(.character(" "))

    #expect(answers.days == [.monday, .friday])
    #expect(answers.otherDay == "日曜日の朝 🚲")
    #expect(screen.text.contains("[✓] Monday"), "\(screen.text)")
    #expect(screen.text.contains("日曜日の朝 🚲"), "\(screen.text)")
  }

  @Test
  func `with one answer writing and choosing replace each other`() {
    let answers = Answers()
    answers.first = .phone
    let screen = StyledScreen(columns: 60, rows: 20) {
      Questions {
        Question("What first?", selection: answers.binding(\.first)) {
          Text("Phone").tag(.phone)
        }
        .written(answers.binding(\.note), prompt: "something else")
      }
    }
    screen.press(.tab)

    screen.press(.character("2"))
    screen.type("web")

    #expect(answers.first == nil)
    #expect(answers.note == "web")

    screen.press(.up)
    screen.press(.character(" "))

    #expect(answers.first == .phone)
    #expect(answers.note.isEmpty)
  }

  @Test
  func `answers stay in their bindings while a question is away`() {
    let answers = Answers()
    let screen = screen(answers, step: answers.stepBinding)
    answers.step = 1
    #expect(screen.text.contains("Which days?"), "\(screen.text)")
    screen.press(.character("2"))

    answers.asksDays = false
    #expect(screen.text.contains("Anything else?"), "\(screen.text)")
    #expect(answers.days == [.friday])
    answers.asksDays = true

    #expect(screen.text.contains("[✓] Friday"), "\(screen.text)")
    #expect(answers.days == [.friday])
  }

  @Test
  func `without a step the questionnaire follows the question shown`() throws {
    let answers = Answers()
    let screen = screen(answers)
    screen.press(.enter)
    screen.press(.enter)
    try screen.click("Skip")
    #expect(screen.text.contains("Anything else?"), "\(screen.text)")

    answers.asksDays = false

    #expect(screen.text.contains("Anything else?"), "\(screen.text)")
  }

  @Test
  func `a step past the questions shows the last and is written when a person moves`()
    throws
  {
    let answers = Answers()
    answers.step = 9
    let screen = screen(answers, step: answers.stepBinding)

    #expect(screen.text.contains("Anything else?"), "\(screen.text)")
    #expect(answers.stepWrites.isEmpty)
    screen.type("hi")
    #expect(answers.stepWrites.isEmpty)
    try screen.click("Back")

    #expect(answers.stepWrites == [1])
    #expect(screen.text.contains("Which days?"), "\(screen.text)")
  }

  @Test
  func `a selection no choice is tagged with shows nothing chosen and stays`() {
    let answers = Answers()
    answers.first = .web
    answers.days = [.monday]
    let screen = StyledScreen(columns: 60, rows: 20) {
      Questions {
        Question("Days?", selection: answers.binding(\.days)) {
          Text("Friday").tag(.friday)
        }
        Question("Plan?", selection: answers.binding(\.first)) {
          Text("Phone").tag(.phone)
        }
      }
      .questionsStyle(.list)
    }
    screen.press(.tab)
    #expect(answers.first == .web)

    screen.press(.character("1"))

    #expect(answers.days == [.monday, .friday])
    #expect(answers.first == .web)
  }

  @Test
  func `a question with its own id is the same one wherever it moves`() {
    let answers = Answers()
    let view = Questions {
      if answers.asksDays {
        Question("A", text: answers.binding(\.note)).id("a")
      }
      Question("B", text: answers.binding(\.note)).id("b")
    }

    #expect(view.entries.map(\.item.id) == ["#a", "#b"])
  }

  @Test(arguments: [QuestionsStyle.steps, .list, .inline])
  func `every width from 20 to 120 columns keeps the choices`(style: QuestionsStyle) {
    for columns in [20, 24, 32, 40, 61, 80, 120] {
      let answers = Answers()
      let screen = StyledScreen(columns: columns, rows: 30) {
        errands(answers).questionsStyle(style)
      }
      let text = screen.text
      #expect(text.contains("Deliveries"), "\(columns): \(text)")
      #expect(text.contains("Phone"), "\(columns): \(text)")
    }
  }

  @Test(arguments: [QuestionsStyle.steps, .list, .inline], [20, 40, 120])
  func `ASCII terminals get ASCII`(style: QuestionsStyle, columns: Int) async throws {
    let answers = Answers()
    answers.first = .phone
    let screen = try await listScreen(
      of: { ListViewApp { errands(answers).questionsStyle(style) } },
      columns: columns, rows: 30, profile: TerminalProfile(glyphs: .ascii),
      keys: [listKey(.tab)])

    let rows = screen.textRows.joined(separator: "\n")

    let isPlain = rows.allSatisfy(\.isASCII)

    #expect(isPlain, "\(rows)")
  }

  @Test
  func `a host that moves through the questions moves the step`() {
    var control = QuestionsControl(items: [
      QuestionsControlItem(id: "a", prompt: "A?"),
      QuestionsControlItem(id: "b", prompt: "B?"),
    ])
    var steps: [Int] = []
    control.onStep = { steps.append($0) }

    for (name, item) in [("next", "a"), ("back", "b"), ("skip", "a")] {
      #expect(
        control.receive(
          DescribedEvent(
            name: "action", value: .record(["act": .name(name), "item": .string(item)])))
          == .handled)
    }

    #expect(steps == [1, 0, 1])
  }

  @Test
  func `the inline help of a single question offers no skip`() {
    let answers = Answers()
    let screen = StyledScreen(columns: 60, rows: 10) {
      Questions {
        Question("What first?", selection: answers.binding(\.first)) {
          Text("Phone").tag(.phone)
          Text("Web").tag(.web)
        }
      }
      .questionsStyle(.inline)
    }
    screen.press(.tab)

    #expect(screen.text.contains("picks one"), "\(screen.text)")
    #expect(!screen.text.contains("skips"), "\(screen.text)")
  }

  @Test
  func `a refused text leaves the selection`() {
    var first: Plan? = .phone
    var note = ""
    let screen = StyledScreen(columns: 60, rows: 20) {
      Questions {
        Question(
          "What first?", selection: Binding(get: { first }, set: { first = $0 })
        ) {
          Text("Phone").tag(.phone)
        }
        .written(
          Binding(
            get: { note },
            set: { if $0.allSatisfy(\.isNumber) { note = $0 } }),
          prompt: "a number")
      }
    }
    screen.press(.tab)
    screen.press(.character("2"))

    screen.type("x")

    #expect(note.isEmpty)
    #expect(first == .phone)
  }

  @Test
  func `a refused choice leaves the written text`() {
    var note = "by post"
    let screen = StyledScreen(columns: 60, rows: 20) {
      Questions {
        Question(
          "What first?", selection: Binding<Plan?>(get: { nil }, set: { _ in })
        ) {
          Text("Phone").tag(.phone)
        }
        .written(Binding(get: { note }, set: { note = $0 }))
      }
    }
    screen.press(.tab)

    screen.press(.up)
    screen.press(.character(" "))

    #expect(note == "by post")
  }

  @Test
  func `a written text that reads like a choice's name stays itself`() {
    let answers = Answers()
    answers.first = .phone
    answers.note = "phone"
    let screen = StyledScreen(columns: 60, rows: 20) {
      Questions {
        Question("What first?", selection: answers.binding(\.first)) {
          Text("Call us").tag(.phone)
        }
        .written(answers.binding(\.note))
        Question("Anything else?", text: .constant(""))
      }
      .questionsStyle(.list)
    }
    screen.press(.tab)

    screen.press(.character(" "))

    #expect(answers.first == nil)
    #expect(answers.note == "phone")

    screen.press(.pageDown)

    #expect(screen.text.contains("phone"), "\(screen.text)")
    #expect(!screen.text.contains("What first?  Call us"), "\(screen.text)")
  }

  @Test
  func `an id of the program's is no question's place`() {
    var isThere = true
    let screen = StyledScreen(columns: 60, rows: 20) {
      Questions {
        if isThere {
          Question("Alpha?", text: .constant("")).id(1)
        }
        Question("Bravo?", text: .constant(""))
        Question("Charlie?", text: .constant(""))
      }
    }
    screen.press(.tab)
    screen.press(.pageDown)
    #expect(screen.text.contains("Bravo?"), "\(screen.text)")

    isThere = false
    _ = screen.text

    #expect(screen.text.contains("Bravo?"), "\(screen.text)")
  }

  @Test
  func `the cursor stays with its tag when choices of one description move`() {
    var tags = [Named(number: 1), Named(number: 2)]
    var picked: Set<Named> = []
    let screen = StyledScreen(columns: 60, rows: 20) {
      Questions {
        Question("Which?", selection: Binding(get: { picked }, set: { picked = $0 })) {
          ForEach(tags, id: \.number) { tag in
            Text("number \(tag.number)").tag(tag)
          }
        }
      }
    }
    screen.press(.tab)
    screen.press(.down)

    tags.reverse()
    _ = screen.text
    screen.press(.character(" "))

    #expect(picked == [Named(number: 2)])
  }

  @Test
  func `a line break in a label or its help reads as a blank`() {
    let screen = StyledScreen(columns: 60, rows: 20) {
      Questions {
        Question("What first?", selection: .constant(Plan?.none)) {
          Text("Pho\nne").tag(.phone).help("by\nvoice")
        }
      }
    }

    #expect(screen.text.contains("Pho ne"), "\(screen.text)")
    #expect(screen.text.contains("by voice"), "\(screen.text)")
  }

  @Test
  func `an answered question without a prompt folds to its answer alone`() {
    let screen = StyledScreen(columns: 60, rows: 20) {
      Questions {
        Question("", text: .constant("tides")).id("secret")
        Question("Anything else?", text: .constant(""))
      }
      .questionsStyle(.list)
    }
    screen.press(.tab)

    screen.press(.pageDown)

    #expect(screen.text.contains("tides"), "\(screen.text)")
    #expect(!screen.text.contains("secret"), "\(screen.text)")
  }
}
