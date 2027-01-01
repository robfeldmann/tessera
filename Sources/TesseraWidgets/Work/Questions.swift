import TesseraCore

/// Multiple-choice questions for a person to answer, one at a time or all in a list.
///
/// ```swift
/// Questions(step: $step) {
///   Question("What do you do first?", selection: $first) {
///     Text("Deliveries").tag(.deliveries).help("Book a rider")
///     Text("Phone").tag(.phone)
///   }
///   .required()
///   Question("Which days?", selection: $days) {
///     Text("Monday").tag(.monday)
///     Text("Friday").tag(.friday)
///   }
///   .written($otherDay, prompt: "another day")
/// }
/// .onSubmit { send() }
/// ```
///
/// The program owns the answers: each ``Question`` reads and writes its own binding, so
/// answers last as long as what the program binds, also while a question is not shown.
///
/// How the questions are put is a style: ``TesseraCore/View/questionsStyle(_:)``.
public struct Questions: View {
  let entries: [QuestionEntry]
  private let step: Binding<Int>?
  private var hint: String?
  private var submitAction: (() -> Void)?

  public var body: some View {
    var entries = entries
    var ids: Set<String> = []
    for index in entries.indices {
      while !ids.insert(entries[index].item.id).inserted {
        entries[index].item.id += "'"
      }
    }
    let written = entries.filter { $0.written != nil }
    var answers: [String: QuestionsControlAnswer] = [:]
    for entry in entries {
      let names = entry.selected()
      if let first = names.first {
        answers[entry.item.id] = entry.item.multi == true ? .many(names) : .one(first)
      }
    }
    var control = QuestionsControl(
      items: entries.map(\.item), step: step?.wrappedValue, answers: answers, hint: hint
    ) {
      ForEach(written, id: \.item.id) { entry in
        Input(text: entry.writing)
          .placeholder(entry.item.other?.placeholder)
          .id("\(entry.item.id).other")
      }
    }
    .onChange { [entries] id, answer in
      entries.first { $0.item.id == id }?.choose(answer?.values ?? [])
    }
    if let submitAction {
      control = control.onSubmit { _ in submitAction() }
    }
    control.isBound = true
    if let step {
      control.onStep = { step.wrappedValue = $0 }
    }
    return control
  }

  /// The `questions`, asked in order. `step` is the number of the question shown, from 0,
  /// for a program that moves among them or keeps the place; without it the questionnaire
  /// keeps it, and follows the question shown when others come or go. A number past the
  /// questions shows the last one, and the binding is written when a person next moves.
  public init(
    step: Binding<Int>? = nil, @QuestionsBuilder questions: () -> QuestionGroup
  ) {
    entries = questions().entries
    self.step = step
  }

  /// These questions with a line of the program's own words beside the button, which
  /// ``QuestionsStyle/inline`` draws.
  public func hint(_ text: String) -> Self {
    var copy = self
    copy.hint = text
    return copy
  }

  /// These questions calling `action` when a person sends them with every required question
  /// answered. The answers are in the bindings. Without it there is no button to send them.
  public func onSubmit(_ action: @escaping () -> Void) -> Self {
    var copy = self
    copy.submitAction = action
    return copy
  }
}

extension QuestionEntry {
  /// The written text as its field binds it: where one answer holds, writing lets go of
  /// the selection.
  fileprivate var writing: Binding<String> {
    guard let written else {
      return .constant("")
    }
    guard !written.isConstant else {
      return written
    }
    return Binding(
      get: { written.wrappedValue },
      set: { text in
        guard text != written.wrappedValue else {
          return
        }
        let old = written.wrappedValue
        written.wrappedValue = text
        let taken = written.wrappedValue
        // A binding may refuse the text, and then the selection is what it was.
        if item.multi != true, taken != old, !taken.allSatisfy(\.isWhitespace) {
          letGo()
        }
      })
  }

  /// Takes in the choices a person has picked, by name. Where one answer holds, a pick
  /// empties the written text.
  fileprivate func choose(_ names: [String]) {
    let offered = Set(item.choices.map(\.value))
    let picked = names.filter(offered.contains)
    let isTaken = select(picked)
    if isTaken, item.multi != true, !picked.isEmpty, let written,
      !written.wrappedValue.isEmpty
    {
      written.wrappedValue = ""
    }
  }
}
