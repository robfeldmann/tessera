import Tessera
@_spi(Kinds) import TesseraWidgets

extension WorkPage {
  /// Setting up `Water`: five questions, one card at a time, one of each kind the view
  /// has, and then what was answered.
  @MainActor
  package final class DrivenQuestions: Application {
    /// The widest the summary spreads, so that each answer stays near its name.
    private static let summaryWidth = 44

    private var answers: [String: QuestionAnswer] = [:]
    /// The text of each written answer's line, by the question's id.
    private var written: [String: String] = [:]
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
      )
      .required(),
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
        id: "sound", prompt: "Play a sound with each reminder?",
        choices: [
          QuestionChoice(value: "yes", label: "Yes"),
          QuestionChoice(value: "no", label: "No"),
        ]
      ),
      Question(
        id: "cup", prompt: "What do you drink from?",
        choices: [
          QuestionChoice(value: "glass", label: "A glass", detail: "250 ml"),
          QuestionChoice(value: "mug", label: "A mug", detail: "350 ml"),
          QuestionChoice(value: "bottle", label: "A bottle", detail: "500 ml"),
        ]
      )
      .description("Water counts one of these for each drink.")
      .other(.placeholder("A jar, a flask")),
      Question(id: "note", prompt: "Anything else Water should know?")
        .other(.placeholder("A habit, a day off")),
    ]

    package var body: some View {
      DemoFrame(
        "Set up Water", goal: "five questions, then what you answered",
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
        line("reminders", placeholder: "Something else")
        line("cup", placeholder: "A jar, a flask")
        line("note", placeholder: "A habit, a day off")
      }
      .onChange { id, answer in self.keep(answer, for: id) }
      .onSubmit { _ in self.isSent = true }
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
        row("Reminder sound", "sound")
        row("Drinks from", "cup")
        row("Note", "note")
      }
      .padding(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 1))
      .frame(maxWidth: .characters(Self.summaryWidth))
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    /// The input of the written answer of the question `id`.
    private func line(_ id: String, placeholder: String) -> some View {
      Input(written[id] ?? "")
        .placeholder(placeholder)
        .onChange { self.write($0, to: id) }
        .id("\(id).other")
    }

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

    /// Keeps the answer the view reports. With several answers the written text comes after
    /// the ticked choices and is left out here, since `written` holds it.
    private func keep(_ answer: QuestionAnswer?, for id: String) {
      switch answer {
      case .many(var values):
        if values.last == written[id] {
          values.removeLast()
        }
        answers[id] = .many(values)

      case .one, nil:
        answers[id] = answer
      }
    }

    /// Takes in a written answer. Where one answer holds, writing takes the pick away.
    private func write(_ text: String, to id: String) {
      let old = written[id]
      written[id] = text
      guard questions.first(where: { $0.id == id })?.multi != true else {
        return
      }
      if !text.allSatisfy(\.isWhitespace) {
        answers[id] = .one(text)
      } else if let old, answers[id] == .one(old) {
        answers[id] = nil
      }
    }

    /// The answer to the question `id` as the summary reads it, `nil` when it has none:
    /// the picked choices and then the written text, which a single pick sets aside.
    private func said(to id: String) -> String? {
      func onOneLine(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
      }
      var values: [String] = []
      switch answers[id] {
      case .one(let value): return onOneLine(value)
      case .many(let ticked): values = ticked
      case nil: break
      }
      let text = onOneLine(written[id] ?? "")
      if !text.isEmpty, !values.contains(text) {
        values.append(text)
      }
      return values.isEmpty ? nil : values.joined(separator: ", ")
    }

    private func finish() {
      isFinished = true
    }

    private func startOver() {
      answers = [:]
      written = [:]
      isSent = false
    }
  }
}
