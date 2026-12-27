import Tessera
@_spi(Kinds) import TesseraWidgets

extension WorkPage {
  /// Setting up `Water`: three short questions, one card at a time, and then what was
  /// answered.
  @MainActor
  package final class DrivenQuestions: Application {
    /// The widest the summary spreads, so that each answer stays near its name.
    private static let summaryWidth = 44

    private var answers: [String: QuestionAnswer] = [:]
    private var written = ""
    private var isSent = false
    package private(set) var isFinished = false

    private let questions = [
      Question(
        id: "glasses", prompt: "How many glasses a day?",
        choices: [
          QuestionChoice(value: "6", label: "6 glasses"),
          QuestionChoice(value: "8", label: "8 glasses"),
          QuestionChoice(value: "10", label: "10 glasses"),
        ]
      ),
      Question(
        id: "reminders", prompt: "When should it remind you?",
        choices: [
          QuestionChoice(value: "morning", label: "In the morning"),
          QuestionChoice(value: "after lunch", label: "After lunch"),
          QuestionChoice(value: "evening", label: "In the evening"),
        ]
      )
      .multi()
      .other(.placeholder("Something else")),
      Question(
        id: "start", prompt: "When does your day start?",
        choices: [
          QuestionChoice(value: "06:00", label: "At 6"),
          QuestionChoice(value: "08:00", label: "At 8"),
          QuestionChoice(value: "10:00", label: "At 10"),
        ]
      ),
    ]

    package var body: some View {
      DemoFrame(
        "Set up Water", goal: "three questions, then what you answered",
        quit: finish
      ) {
        if isSent {
          // Declared inside the frame, the key stands before `q` in the last row.
          FillingCard("Ready") { summary }
            .keyBinding("r", label: "start over") { self.startOver() }
        } else {
          FillingCard("Your day") { form }
        }
      }
    }

    private var form: some View {
      Questions(items: questions, answers: answers) {
        Input(written)
          .placeholder("Something else")
          .onChange { self.written = $0 }
          .id("reminders.other")
      }
      .onChange { id, answer in self.answers[id] = answer }
      .onSubmit { sent in
        self.answers = sent
        self.isSent = true
      }
      // A question left out on the last card sends what there is.
      .onAction { act, id in
        if act == "skip", id == self.questions.last?.id {
          self.isSent = true
        }
      }
      .prefersDefaultFocus()
      .tabStopName("questions")
    }

    /// One row for each question: its name, and at the far side what was answered.
    private var summary: some View {
      VStack(alignment: .leading, spacing: 0) {
        row("Glasses a day", "glasses")
        row("Reminders", "reminders")
        row("Start of the day", "start")
      }
      .padding(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 1))
      .frame(maxWidth: .characters(Self.summaryWidth))
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func row(_ name: String, _ id: String) -> some View {
      let answer = said(to: id)
      return HStack(alignment: .top, spacing: 2) {
        TesseraWidgets.Text([span(name, .muted)])
        Spacer(minLength: 0)
        TesseraWidgets.Text([
          answer.map { span($0) } ?? span("skipped", .muted)
        ])
      }
    }

    /// The answer to the question `id` as the summary reads it, `nil` when it has none.
    private func said(to id: String) -> String? {
      guard let question = questions.first(where: { $0.id == id }) else {
        return nil
      }
      var values: [String] =
        switch answers[id] {
        case .one(let value): [value]
        case .many(let values): values
        case nil: []
        }
      // What is written is told by its line alone, so a question left out by its key can
      // hold a line that no answer has yet.
      if question.other != nil {
        values.removeAll { value in !question.choices.contains { $0.value == value } }
        if !written.allSatisfy(\.isWhitespace) {
          values.append(written)
        }
      }
      return values.isEmpty ? nil : values.joined(separator: ", ")
    }

    private func finish() {
      isFinished = true
    }

    private func startOver() {
      answers = [:]
      written = ""
      isSent = false
    }
  }
}
