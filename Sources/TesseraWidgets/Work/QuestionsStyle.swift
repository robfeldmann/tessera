import TesseraCore

/// How a ``Questions`` puts its questions, set with
/// ``TesseraCore/View/questionsStyle(_:)``.
@_spi(Kinds) public struct QuestionsStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// ``steps``, sent without a look.
  public static let automatic = Self(variant: nil)
  /// One short question among the text around it: its prompt, its choices in a row, a
  /// button and a line of help.
  public static let inline = Self(variant: .inline)
  /// All the questions, an answered one folded to a row until a person opens it again.
  public static let list = Self(variant: .list)
  /// A question at a time, under a count of them, with `Back`, `Skip` and `Next`.
  public static let steps = Self(variant: .steps)
  // swiftformat:sort:end

  /// What a questionnaire in this style is sent as, `nil` for nothing.
  let variant: QuestionsVariant?
}

private enum QuestionsStyleKey: EnvironmentKey {
  static var defaultValue: QuestionsStyle { .automatic }
}

extension EnvironmentValues {
  /// How the questionnaires here draw.
  package var questionsStyle: QuestionsStyle {
    get { self[QuestionsStyleKey.self] }
    set { self[QuestionsStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the questionnaires in this view draw.
  ///
  /// Each questionnaire takes the style of the nearest `questionsStyle(_:)` above it;
  /// ``QuestionsStyle/automatic`` is the default. A style is not part of a questionnaire,
  /// so the modifiers that belong to ``Questions`` come before it.
  ///
  /// ```swift
  /// Questions(items: questions, answers: answers)
  ///   .onChange { item, value in answers[item] = value }
  ///   .questionsStyle(.list)
  /// ```
  @_spi(Kinds)
  public func questionsStyle(_ style: QuestionsStyle) -> some View {
    environment(\.questionsStyle, style)
  }
}
