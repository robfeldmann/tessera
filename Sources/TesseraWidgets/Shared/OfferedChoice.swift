/// A choice as a ``Picker`` or a ``TabBar`` offers it: with the text it is sent as and
/// answered with.
struct OfferedChoice<Value: Hashable> {
  let choice: Choice<Value>
  /// The text before any number.
  let base: String
  /// Whether the text came from the label, so that another choice may have it too.
  let isNamedByLabel: Bool
  /// What the choice is sent as and answered with.
  var text: String

  var value: Value { choice.value }

  init(_ choice: Choice<Value>) {
    self.choice = choice
    let ownText =
      choice.id ?? choice.value as? String
      ?? (choice.value as? any RawRepresentable)?.rawValue as? String
    base = ownText ?? choice.name
    text = base
    isNamedByLabel = ownText == nil
  }

  /// `choices` as they are offered: of two with one value, the first.
  static func list(_ choices: [Choice<Value>]) -> [Self] {
    var seen = Set<Value>(minimumCapacity: choices.count)
    var offered: [Self] = []
    offered.reserveCapacity(choices.count)
    for choice in choices where seen.insert(choice.value).inserted {
      offered.append(Self(choice))
    }
    return offered
  }
}
