import TesseraCore

/// One question of ``Questions``: what it asks, the choices, and where the answer goes.
///
/// The binding says how many answers there are. An optional value takes one choice, and a
/// set takes any number:
///
/// ```swift
/// Question("What do you do first?", selection: $first) {
///   Text("Deliveries").tag(.deliveries).hint("Book a rider")
///   Text("Phone").tag(.phone)
/// }
/// Question("Which days?", selection: $days) {
///   for day in Day.allCases {
///     Text(day.name).tag(day)
///   }
/// }
/// .written($otherDay, prompt: "another day")
/// ```
public struct Question<Value: Hashable> {
  var entry: QuestionEntry

  /// A question with one answer, `selection`, which is `nil` while there is none. A value
  /// that no choice is tagged with shows nothing chosen, and stays until a person chooses.
  public init(
    _ prompt: String, selection: Binding<Value?>,
    @ChoiceBuilder<Value> choices: () -> ChoiceGroup<Value>
  ) {
    let offered = OfferedChoices(choices().choices)
    entry = QuestionEntry(prompt: prompt, choices: offered.choices)
    entry.selected = {
      selection.wrappedValue.flatMap { offered.name[$0] }.map { [$0] } ?? []
    }
    entry.select = { names in
      let value = names.lazy.compactMap { offered.value[$0] }.first
      if selection.wrappedValue != value {
        selection.wrappedValue = value
      }
      return selection.wrappedValue == value
    }
  }

  /// A question with any number of answers, the values in `selection`. A value that no
  /// choice is tagged with shows no tick and stays in the set.
  public init(
    _ prompt: String, selection: Binding<Set<Value>>,
    @ChoiceBuilder<Value> choices: () -> ChoiceGroup<Value>
  ) {
    let offered = OfferedChoices(choices().choices)
    entry = QuestionEntry(prompt: prompt, choices: offered.choices)
    entry.item.multi = true
    entry.selected = {
      let values = selection.wrappedValue
      return offered.choices.map(\.value).filter { name in
        offered.value[name].map(values.contains) == true
      }
    }
    entry.select = { names in
      // A value whose choice is not offered just now stays as it is.
      var values = selection.wrappedValue.filter { offered.name[$0] == nil }
      values.formUnion(names.compactMap { offered.value[$0] })
      if selection.wrappedValue != values {
        selection.wrappedValue = values
      }
      return selection.wrappedValue == values
    }
  }

  /// A line that explains the question, under its prompt.
  public func description(_ text: String) -> Self {
    var copy = self
    copy.entry.item.description = text
    return copy
  }

  /// This question made mandatory: a person cannot leave it out, and the questionnaire is
  /// not sent without its answer.
  public func required(_ required: Bool = true) -> Self {
    var copy = self
    copy.entry.item.required = required
    return copy
  }

  /// This question also taking an answer in the person's own words, typed into a field
  /// under the choices that says `prompt` while it is empty.
  ///
  /// Where the question has one answer, it is either a choice or the written text: writing
  /// lets go of the selection, and choosing empties the text. With several answers the
  /// ticks and the text stand together.
  public func written(_ text: Binding<String>, prompt: String? = nil) -> Self {
    var copy = self
    copy.entry.written = text
    copy.entry.item.other = .init(placeholder: prompt)
    return copy
  }

  /// This question known by `id`, so that it stays the same one wherever it moves among
  /// the questions.
  public func id<ID: Hashable>(_ id: ID) -> Self {
    var copy = self
    // A place starts with a digit, so no id of the program's is the place of another.
    copy.entry.item.id = "#\(id)"
    copy.entry.hasID = true
    return copy
  }
}

extension Question where Value == Never {
  /// A question with no choices, answered in the person's own words: `text`, typed into a
  /// field that says `prompt` while it is empty.
  public init(_ prompt: String, text: Binding<String>, prompt placeholder: String? = nil)
  {
    entry = QuestionEntry(prompt: prompt, choices: [])
    entry.written = text
    entry.item.other = .init(placeholder: placeholder)
  }
}

/// The choices of one question, each under a name of its own for the control below.
private struct OfferedChoices<Value: Hashable> {
  var choices: [QuestionsControlChoice] = []
  var name: [Value: String] = [:]
  var value: [String: Value] = [:]

  init(_ offered: [Choice<Value>]) {
    choices.reserveCapacity(offered.count)
    for choice in offered where name[choice.value] == nil {
      var id = choice.id ?? String(describing: choice.value)
      while value[id] != nil {
        id += "'"
      }
      name[choice.value] = id
      value[id] = choice.value
      choices.append(
        QuestionsControlChoice(value: id, label: choice.name, detail: choice.hint))
      choices[choices.count - 1].key = ValueKey(value: AnyHashable(choice.value))
    }
  }
}

/// A question without the type of its values.
struct QuestionEntry {
  /// What is asked. Its id is the place among the questions, or the program's.
  var item: QuestionsControlItem
  var hasID = false
  var written: Binding<String>?
  /// The names of the choices selected.
  var selected: () -> [String] = { [] }
  /// Selects the choices with these names, lets go of the others, and returns whether
  /// the binding took that.
  var select: ([String]) -> Bool = { _ in true }

  init(prompt: String, choices: [QuestionsControlChoice]) {
    item = QuestionsControlItem(
      id: "", prompt: prompt.isEmpty ? nil : prompt, choices: choices)
  }

  /// This entry inside the part named `part` of what holds it.
  func inside(_ part: String) -> Self {
    guard !hasID else {
      return self
    }
    var copy = self
    copy.item.id = item.id.isEmpty ? part : "\(part).\(item.id)"
    return copy
  }

  /// Lets go of the selection, which the written text takes the place of.
  func letGo() {
    _ = select([])
  }
}

/// The questions a ``QuestionsBuilder`` built, in order.
public struct QuestionGroup: View {
  let entries: [QuestionEntry]

  /// Nothing: questions are drawn by ``Questions``. Outside its braces they draw
  /// nothing, as a `ForEach` of questions in a `VStack` does.
  public var body: some View {
    EmptyView()
  }
}

/// Builds the questions of a ``Questions`` from ``Question``s, with `if`, `else`, `switch`,
/// `for` and `ForEach`.
///
/// A question is known by where it is written, so one that appears or goes leaves the
/// others the same. In a `ForEach` it is known by its element's id as well. In a `for`
/// loop where it is written is its place in the loop, so when one leaves, those after it
/// move up: a list that changes takes a `ForEach`, or ``Question/id(_:)``.
@resultBuilder
public enum QuestionsBuilder {
  private static func group(_ part: QuestionGroup, inside name: String) -> QuestionGroup {
    QuestionGroup(entries: part.entries.map { $0.inside(name) })
  }

  private static func list(_ parts: [QuestionGroup]) -> QuestionGroup {
    QuestionGroup(
      entries: parts.enumerated().flatMap { place, part in
        group(part, inside: String(place)).entries
      })
  }

  /// One question.
  public static func buildExpression<Value>(_ question: Question<Value>) -> QuestionGroup
  {
    QuestionGroup(entries: [question.entry])
  }

  /// Questions another builder made, as a helper of the program's returns them.
  public static func buildExpression(_ group: QuestionGroup) -> QuestionGroup {
    group
  }

  /// The questions of each element of a `ForEach`.
  public static func buildExpression<Data: RandomAccessCollection, ID: Hashable>(
    _ each: ForEach<Data, ID, QuestionGroup>
  ) -> QuestionGroup {
    QuestionGroup(
      entries: each.data.flatMap { element in
        group(
          each.content(element),
          inside: String(describing: element[keyPath: each.keyPath])
        )
        .entries
      })
  }

  /// The questions of a block, in order.
  public static func buildBlock(_ parts: QuestionGroup...) -> QuestionGroup {
    list(parts)
  }

  /// The questions of an `if` without `else`.
  public static func buildOptional(_ part: QuestionGroup?) -> QuestionGroup {
    part ?? QuestionGroup(entries: [])
  }

  /// The questions of the first branch.
  public static func buildEither(first: QuestionGroup) -> QuestionGroup {
    group(first, inside: "a")
  }

  /// The questions of the second branch.
  public static func buildEither(second: QuestionGroup) -> QuestionGroup {
    group(second, inside: "b")
  }

  /// The questions of a `for` loop.
  public static func buildArray(_ parts: [QuestionGroup]) -> QuestionGroup {
    list(parts)
  }

  /// The questions under `if #available`.
  public static func buildLimitedAvailability(_ part: QuestionGroup) -> QuestionGroup {
    part
  }
}

extension ForEach where Content == QuestionGroup {
  /// Questions for each element of `data`, known by its `id`.
  public init(
    _ data: Data, id: KeyPath<Data.Element, ID>,
    @QuestionsBuilder content: @escaping (Data.Element) -> QuestionGroup
  ) {
    self.init(data: data, keyPath: id, content: content)
  }
}

extension ForEach
where Data.Element: Identifiable, ID == Data.Element.ID, Content == QuestionGroup {
  /// Questions for each identifiable element of `data`.
  public init(
    _ data: Data,
    @QuestionsBuilder content: @escaping (Data.Element) -> QuestionGroup
  ) {
    self.init(data: data, keyPath: \.id, content: content)
  }
}
