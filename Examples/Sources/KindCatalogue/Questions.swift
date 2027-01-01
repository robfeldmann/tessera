import Tessera
import TesseraWidgets

extension WorkPage {
  /// Setting up `Water`: five questions, one card at a time, one of each kind the view
  /// has, and then what was answered.
  @MainActor
  package final class DrivenQuestions: Application {
    private enum Reminder: String, CaseIterable {
      case morning
      case afterLunch = "after lunch"
      case evening

      var label: String {
        switch self {
        case .morning: "In the morning"
        case .afterLunch: "After lunch"
        case .evening: "In the evening"
        }
      }
    }

    private enum Chime: String {
      case no
      case yes
    }

    private enum Cup: String {
      case glass
      case mug
      case bottle
    }

    /// The widest the summary spreads, so that each answer stays near its name.
    private static let summaryWidth = 44

    private var glasses: Int?
    private var reminders: Set<Reminder> = []
    private var ownReminder = ""
    private var sound: Chime?
    private var cup: Cup?
    private var ownCup = ""
    private var note = ""
    private var isSent = false
    package private(set) var isFinished = false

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
      Questions {
        Question("How many glasses a day?", selection: binding(\.glasses)) {
          for count in [6, 8, 10] {
            Text("\(count) glasses").tag(count)
          }
        }
        .required()
        Question("When should it remind you?", selection: binding(\.reminders)) {
          ForEach(Reminder.allCases, id: \.self) { reminder in
            Text(reminder.label).tag(reminder)
          }
        }
        .written(binding(\.ownReminder), prompt: "Something else")
        Question("Play a sound with each reminder?", selection: binding(\.sound)) {
          Text("Yes").tag(.yes)
          Text("No").tag(.no)
        }
        Question("What do you drink from?", selection: binding(\.cup)) {
          Text("A glass").tag(.glass).hint("250 ml")
          Text("A mug").tag(.mug).hint("350 ml")
          Text("A bottle").tag(.bottle).hint("500 ml")
        }
        .description("Water counts one of these for each drink.")
        .written(binding(\.ownCup), prompt: "A jar, a flask")
        Question(
          "Anything else Water should know?", text: binding(\.note),
          prompt: "A habit, a day off")
      }
      .onSubmit { self.isSent = true }
      .prefersDefaultFocus()
      .tabStopName("questions")
    }

    /// One row for each question: its name, and at the far side what was answered.
    private var summary: some View {
      VStack(alignment: .leading, spacing: 0) {
        row("Glasses a day", glasses.map { "\($0)" })
        row("Reminders", said(reminderNames + [ownReminder]))
        row("Reminder sound", sound?.rawValue)
        row("Drinks from", said([cup?.rawValue ?? "", ownCup]))
        row("Note", said([note]))
      }
      .padding(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 1))
      .frame(maxWidth: .characters(Self.summaryWidth))
    }

    private var reminderNames: [String] {
      Reminder.allCases.filter(reminders.contains).map(\.rawValue)
    }

    package init() {}

    package func apply(_ event: InputEvent) {}

    private func binding<Value>(
      _ path: ReferenceWritableKeyPath<DrivenQuestions, Value>
    ) -> Binding<Value> {
      Binding(get: { self[keyPath: path] }, set: { self[keyPath: path] = $0 })
    }

    private func row(_ name: String, _ answer: String?) -> some View {
      HStack(alignment: .top, spacing: 2) {
        Text([span(name, .muted)])
        Spacer(minLength: 0)
        Text([
          answer.map { span($0) } ?? span("skipped", .muted)
        ])
      }
    }

    /// The parts of an answer on one line, `nil` when there are none.
    private func said(_ parts: [String]) -> String? {
      var lines: [String] = []
      for part in parts {
        let line = part.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if !line.isEmpty, !lines.contains(line) {
          lines.append(line)
        }
      }
      return lines.isEmpty ? nil : lines.joined(separator: ", ")
    }

    private func finish() {
      isFinished = true
    }

    private func startOver() {
      glasses = nil
      reminders = []
      ownReminder = ""
      sound = nil
      cup = nil
      ownCup = ""
      note = ""
      isSent = false
    }
  }
}
