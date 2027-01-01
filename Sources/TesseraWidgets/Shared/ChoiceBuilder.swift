import TesseraCore

/// One of the things a person chooses among: its words, and the value that stands for it.
///
/// A choice is a ``Text`` with a tag, written inside a ``ChoiceBuilder``:
///
/// ```swift
/// Text("Deliveries").tag(Plan.deliveries).help("Book a rider")
/// ```
///
/// A choice is not a view. Its words are read as plain text.
public struct Choice<Value: Hashable> {
  let value: Value
  let label: String
  var detail: String?

  /// This choice with a line that explains it.
  public func help(_ text: String) -> Self {
    var copy = self
    copy.detail = text
    return copy
  }
}

extension Text {
  /// This text as a choice that stands for `value`, where a ``ChoiceBuilder`` takes one.
  public func tag<Value: Hashable>(_ value: Value) -> Choice<Value> {
    Choice(value: value, label: content)
  }
}

/// The choices a ``ChoiceBuilder`` built, in order.
public struct ChoiceGroup<Value: Hashable>: View {
  let choices: [Choice<Value>]

  /// Nothing: choices are drawn by the question that asks for them. Outside `Questions`
  /// they draw nothing.
  public var body: some View {
    EmptyView()
  }
}

/// Builds the choices a view offers from tagged texts, with `if`, `else`, `switch`, `for`
/// and `ForEach`.
///
/// The builder knows the type of the values, so a tag needs no type name:
/// `Text("Phone").tag(.phone)`. A value that is chosen once is offered once: of two choices
/// with equal tags, the first is kept.
@resultBuilder
public enum ChoiceBuilder<Value: Hashable> {
  /// One tagged text.
  public static func buildExpression(_ choice: Choice<Value>) -> ChoiceGroup<Value> {
    ChoiceGroup(choices: [choice])
  }

  /// Choices another builder made, as a helper of the program's returns them.
  public static func buildExpression(_ group: ChoiceGroup<Value>) -> ChoiceGroup<Value> {
    group
  }

  /// The choices of each element of a `ForEach`.
  public static func buildExpression<Data: RandomAccessCollection, ID: Hashable>(
    _ each: ForEach<Data, ID, ChoiceGroup<Value>>
  ) -> ChoiceGroup<Value> {
    ChoiceGroup(choices: each.data.flatMap { each.content($0).choices })
  }

  /// A text without a tag says nothing about which value it stands for.
  @available(*, unavailable, message: "give the text a tag: Text(…).tag(value)")
  public static func buildExpression(_ text: Text) -> ChoiceGroup<Value> {
    ChoiceGroup(choices: [])
  }

  /// The choices of a block, in order.
  public static func buildBlock(_ parts: ChoiceGroup<Value>...) -> ChoiceGroup<Value> {
    ChoiceGroup(choices: parts.flatMap(\.choices))
  }

  /// The choices of an `if` without `else`.
  public static func buildOptional(_ part: ChoiceGroup<Value>?) -> ChoiceGroup<Value> {
    part ?? ChoiceGroup(choices: [])
  }

  /// The choices of the first branch.
  public static func buildEither(first: ChoiceGroup<Value>) -> ChoiceGroup<Value> {
    first
  }

  /// The choices of the second branch.
  public static func buildEither(second: ChoiceGroup<Value>) -> ChoiceGroup<Value> {
    second
  }

  /// The choices of a `for` loop.
  public static func buildArray(_ parts: [ChoiceGroup<Value>]) -> ChoiceGroup<Value> {
    ChoiceGroup(choices: parts.flatMap(\.choices))
  }

  /// The choices under `if #available`.
  public static func buildLimitedAvailability(
    _ part: ChoiceGroup<Value>
  ) -> ChoiceGroup<Value> {
    part
  }
}

extension ForEach {
  /// Choices for each element of `data`, known by its `id`.
  public init<Value>(
    _ data: Data, id: KeyPath<Data.Element, ID>,
    @ChoiceBuilder<Value> content: @escaping (Data.Element) -> ChoiceGroup<Value>
  ) where Content == ChoiceGroup<Value> {
    self.init(data: data, keyPath: id, content: content)
  }
}

extension ForEach where Data.Element: Identifiable, ID == Data.Element.ID {
  /// Choices for each identifiable element of `data`.
  public init<Value>(
    _ data: Data,
    @ChoiceBuilder<Value> content: @escaping (Data.Element) -> ChoiceGroup<Value>
  ) where Content == ChoiceGroup<Value> {
    self.init(data: data, keyPath: \.id, content: content)
  }
}
