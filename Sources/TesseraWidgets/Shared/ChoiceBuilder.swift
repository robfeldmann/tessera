import TesseraCore

/// One of the things a person chooses among: its words, and the value that stands for it.
///
/// A choice is a ``Text`` with a tag, written in the braces of a ``Picker``, a ``TabBar``
/// or a ``Question``:
///
/// ```swift
/// Text("Deliveries").tag(.deliveries).icon(.rocket).hint("Book a rider")
/// ```
///
/// A choice is not a view: what holds it draws it. A tab keeps the styles of its text, and
/// the others read its words alone.
///
/// Every choice takes every modifier, so that a helper can make choices for any of the
/// three. A view leaves out what it has no place for:
///
/// - ``hint(_:)`` is drawn by a picker's menu and radio buttons, a question, and a row of a
///   tab's menu.
/// - ``icon(_:)`` is drawn by a picker's menu and a tab bar.
/// - ``disabled(_:)`` and ``disabled(reason:)`` rule a choice out in a picker alone. Leave a
///   tab or an answer that cannot be chosen out with `if`.
/// - ``count(_:)-(Int)`` and ``menu(_:)`` are for a tab bar.
///
/// A terminal that draws its own controls is sent a text for each choice and answers with
/// it: the choice's ``id(_:)`` if it has one, else a value that is a `String`, else a
/// `String` raw value, else the words. A choice whose text an earlier one has is sent with
/// a number after it. For a question, the text of a choice without an id is what
/// `String(describing:)` says of its value.
public struct Choice<Value: Hashable> {
  let value: Value
  let label: Spans
  /// The words of the label, without its icons and marks.
  let name: String
  private(set) var id: String?
  private(set) var icon: IconName?
  private(set) var hint: String?
  private(set) var count: TextOrNumber?
  private(set) var disabled: Disabling?
  /// The heading of the section around the choice.
  fileprivate(set) var group: String?
  /// The rows of the menu a tab opens.
  private(set) var rows: [Choice<Value>] = []

  fileprivate init(value: Value, label: Spans) {
    self.value = value
    self.label = label
    name = label.labelText ?? ""
  }

  /// This choice sent as `id` to a terminal that draws its own controls. Give one to a
  /// choice whose words change while it is on screen, when its value is not a text.
  public func id(_ id: String) -> Self {
    setting(\.id, id)
  }

  /// This choice with `icon` before its label: in a picker's menu, on the closed picker
  /// while it is chosen, and in a tab bar and its menus.
  public func icon(_ icon: IconName) -> Self {
    setting(\.icon, icon)
  }

  /// This choice with `hint`, a few quiet words about it: at the far end of its row in a
  /// menu, and under its label in a radio group and a question. Segments and tabs do not
  /// draw it.
  public func hint(_ hint: String) -> Self {
    setting(\.hint, hint)
  }

  /// This tab with the number `count` after its label. A row of a tab's menu has it at its
  /// far end, in place of a hint.
  public func count(_ count: Int) -> Self {
    setting(\.count, .number(count))
  }

  /// This tab with the text `count` after its label, such as `"99+"` or `"new"`. A row of a
  /// tab's menu has it at its far end, in place of a hint.
  public func count(_ count: String) -> Self {
    setting(\.count, .text(count))
  }

  /// This option of a picker dimmed and ruled out when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This option of a picker dimmed and ruled out, with `reason` in place of its hint.
  /// Segments do not draw the reason.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  /// This tab opening a menu of `rows`. A key that chooses the tab selects its own value,
  /// so let that value show the first of the rows or a page about them all. A row's own
  /// menu is left out.
  public func menu(@ChoiceBuilder<Value> _ rows: () -> ChoiceGroup<Value>) -> Self {
    setting(\.rows, rows().choices)
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<Self, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

extension Choice: Sendable where Value: Sendable {}

extension Text {
  /// This text as a choice that stands for `value`, where a ``ChoiceBuilder`` takes one.
  public func tag<Value: Hashable>(_ value: Value) -> Choice<Value> {
    Choice(value: value, label: text)
  }
}

/// The choices a ``ChoiceBuilder`` built, in order.
public struct ChoiceGroup<Value: Hashable>: View {
  let choices: [Choice<Value>]

  /// Nothing: choices are drawn by the picker, the tab bar or the question that offers
  /// them. Anywhere else they draw nothing.
  public var body: some View {
    EmptyView()
  }
}

/// Builds the choices a view offers from tagged texts, with `if`, `else`, `switch`, `for`,
/// `ForEach` and `Section`.
///
/// The builder knows the type of the values, so a tag needs no type name:
/// `Text("Phone").tag(.phone)`. A value that is chosen once is offered once: of two choices
/// with equal tags, the first is kept. A row of a tab's menu may have the tag of the tab.
///
/// A `Section` puts its choices under a heading, which a picker's menu draws. The other
/// styles of a picker, a tab bar, a tab's menu and a question offer the choices of a section
/// in their place, without the heading. A section with no choices draws nothing, sections in
/// a row with one heading are drawn as one, and in a section inside another the inner
/// heading holds.
///
/// ```swift
/// Text("Deliveries").tag(.deliveries)
/// Section("Later") {
///   ForEach(others) { Text($0.name).tag($0) }
/// }
/// ```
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
    var choices: [Choice<Value>] = []
    choices.reserveCapacity(each.data.count)
    for element in each.data {
      choices.append(contentsOf: each.content(element).choices)
    }
    return ChoiceGroup(choices: choices)
  }

  /// The choices of a section, under its heading.
  public static func buildExpression(
    _ section: Section<ChoiceGroup<Value>, EmptyView>
  ) -> ChoiceGroup<Value> {
    guard let heading = section.head?.labelText else {
      return section.content
    }
    var choices = section.content.choices
    for index in choices.indices where choices[index].group == nil {
      choices[index].group = heading
    }
    return ChoiceGroup(choices: choices)
  }

  /// A choice of another type than the selection's.
  @available(*, unavailable, message: "give the tag the type of the selection")
  public static func buildExpression<Other: Hashable>(
    _ choice: Choice<Other>
  ) -> ChoiceGroup<Value> {
    ChoiceGroup(choices: [])
  }

  /// A view that is no choice, such as a text without a tag, says nothing about which value
  /// it stands for.
  @available(*, unavailable, message: "give the text a tag: Text(…).tag(value)")
  public static func buildExpression(_ view: some View) -> ChoiceGroup<Value> {
    ChoiceGroup(choices: [])
  }

  /// The choices of a block that has one part.
  public static func buildBlock(_ part: ChoiceGroup<Value>) -> ChoiceGroup<Value> {
    part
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

extension Section where Head == EmptyView {
  /// Choices under the heading `head`, where a ``ChoiceBuilder`` takes them.
  ///
  /// - Parameters:
  ///   - head: The words of the heading.
  ///   - content: The choices under the heading, in order.
  public init<Value>(
    _ head: some SpansConvertible,
    @ChoiceBuilder<Value> content: () -> ChoiceGroup<Value>
  ) where Content == ChoiceGroup<Value> {
    self.init(content: content) {}
    self.head = head.spans
  }
}
