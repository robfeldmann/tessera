import TesseraCore

/// What a button inside a `buttons` group knows of the group: its shape, whether it comes
/// first, and whether the whole group is solid. A button with this context draws no caps
/// of its own; the group draws them round all its children.
struct ButtonGroupContext: Equatable, Sendable {
  /// The shapes a group takes.
  enum Shape: Equatable, Sendable {
    /// One pair of caps round the children, a divider between them.
    case joined
    /// A raised well of bare buttons, each padded with a blank cell on both sides.
    case toolbar
  }

  /// The group's shape.
  var shape: Shape
  /// Whether this child is the first the group draws.
  var isFirst: Bool
  /// Whether every child is `primary`, so the group reads as one solid pill.
  var isPrimary: Bool
}

private enum ButtonGroupContextKey: EnvironmentKey {
  static let defaultValue: ButtonGroupContext? = nil
}

extension EnvironmentValues {
  /// The group the button being drawn sits in, or `nil` for a lone button.
  var buttonGroup: ButtonGroupContext? {
    get { self[ButtonGroupContextKey.self] }
    set { self[ButtonGroupContextKey.self] = newValue }
  }
}
