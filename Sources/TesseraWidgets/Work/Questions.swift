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
