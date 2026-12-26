import TesseraCore

/// Puts multiple-choice questions to the user, a single one or several (`questions`).
/// Depending on its look they come one card per step, as chips among the text, or all in a
/// list. The only children it takes are the inputs for answers typed in words.
@_spi(Kinds) public struct Questions<Content: View>: KindView {
  package static var role: String { "questions" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("step", \.step),
      KindProp("answers", \.answers),
      KindProp("variant", \.variant),
      KindProp("hint", \.hint),
      KindProp("submit", \.submit),
    ]
  }

  /// The questions, in order.
  public var items: [Question] = []
  /// The index of the current question.
  public var step: Int?
  /// The answers so far, by question, in the order of the question ids.
  public var answers: [QuestionResponse] = []
  /// The questionnaire's look.
  public var variant: QuestionsVariant?
  /// The inline look's hint line.
  public var hint: String?
  /// The last step's submit label.
  public var submit: String?
  private var onAction: ((Act, String) -> Void)?
  private var onChange: ((String, QuestionAnswer) -> Void)?
  private var onSelect: ((String) -> Void)?
  private var onSubmit: (([String: QuestionAnswer]) -> Void)?
  private let content: Content

  public var body: some View {
    FallbackBox(Self.role) {
      Slot(content)
    }
  }

  /// A questionnaire in `variant` of `items`, at question `step`, with `answers` by
  /// question id, a `hint` line and a `submit` label, holding the input views `content`.
  public init(
    variant: QuestionsVariant? = nil,
    items: [Question] = [],
    step: Int? = nil,
    answers: [String: QuestionAnswer] = [:],
    hint: String? = nil,
    submit: String? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.variant = variant
    self.items = items
    self.step = step
    self.answers = answers.sorted { $0.key < $1.key }
      .map { QuestionResponse(question: $0.key, answer: $0.value) }
    self.hint = hint
    self.submit = submit
    self.content = content()
  }

  /// This questionnaire calling `action` when a reader uses Next, Back or Skip, with that
  /// act (`next`, `back` or `skip`) and the id of the question they left.
  public func onAction(_ action: @escaping (_ act: Act, _ item: String) -> Void) -> Self {
    setting(\.onAction, action)
  }

  /// This questionnaire calling `action` with a question's id and its new answer when a
  /// reader picks a choice, or ticks or clears one.
  public func onChange(
    _ action: @escaping (_ item: String, _ value: QuestionAnswer) -> Void
  ) -> Self {
    setting(\.onChange, action)
  }

  /// This questionnaire calling `action` with the id of the question a reader opens in the
  /// list look.
  public func onSelect(_ action: @escaping (_ item: String) -> Void) -> Self {
    setting(\.onSelect, action)
  }

  /// This questionnaire calling `action` when a reader sends it with every required question
  /// answered, with every answer there is by its question's id. It is the `action` event's
  /// `submit` act, which carries the answers where the others carry a question.
  public func onSubmit(
    _ action: @escaping (_ value: [String: QuestionAnswer]) -> Void
  ) -> Self {
    setting(\.onSubmit, action)
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    if let action = event.action {
      return receive(action)
    }
    switch (event.name, event.value) {
    case ("change", .record(let fields)?):
      guard let onChange, case .string(let item)? = fields["item"], asks(item),
        let answer = fields["value"].flatMap(QuestionAnswer.init(carried:))
      else {
        return .ignored
      }
      onChange(item, answer)
    case ("select", .string(let item)?):
      guard let onSelect, asks(item) else {
        return .ignored
      }
      onSelect(item)
    default:
      return .ignored
    }
    return .handled
  }

  /// Runs the act that sends the questions, or one that leaves a question.
  private func receive(_ action: DescribedAction) -> EventDisposition {
    switch action.act {
    case "submit":
      // An answer that cannot be read would make the rest look like the whole of them.
      guard let onSubmit, case .record(let carried)? = action.data else {
        return .ignored
      }
      var answers: [String: QuestionAnswer] = [:]
      for (item, value) in carried {
        guard let answer = QuestionAnswer(carried: value) else {
          return .ignored
        }
        if asks(item) {
          answers[item] = answer
        }
      }
      onSubmit(answers)
    case "back", "next", "skip":
      guard let onAction, let item = action.item, asks(item) else {
        return .ignored
      }
      onAction(Act(action.act), item)
    default:
      return .ignored
    }
    return .handled
  }

  /// Whether `item` is the id of one of the questions.
  private func asks(_ item: String) -> Bool {
    items.contains { $0.id == item }
  }
}

extension Questions where Content == EmptyView {
  /// A questionnaire in `variant` of `items`, at question `step`, with `answers` by
  /// question id, a `hint` line and a `submit` label, holding no input views.
  public init(
    variant: QuestionsVariant? = nil,
    items: [Question] = [],
    step: Int? = nil,
    answers: [String: QuestionAnswer] = [:],
    hint: String? = nil,
    submit: String? = nil
  ) {
    self.init(
      variant: variant,
      items: items,
      step: step,
      answers: answers,
      hint: hint,
      submit: submit
    ) {}
  }
}

extension QuestionAnswer {
  /// The answer an event carries: a string, or with `multi` a list of them.
  fileprivate init?(carried value: DescriptionValue) {
    switch value {
    case .string(let value):
      self = .one(value)
    case .list(let values):
      var strings: [String] = []
      for value in values {
        guard case .string(let text) = value else {
          return nil
        }
        strings.append(text)
      }
      self = .many(strings)
    default:
      return nil
    }
  }
}
