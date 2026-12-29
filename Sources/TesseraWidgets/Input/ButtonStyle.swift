import TesseraCore

/// What a ``Button`` is for, where that is more than an ordinary action.
///
/// A role is part of what the button means, so it wins over the ``ButtonStyle`` around it,
/// in what is drawn and in what a described surface is sent.
@_spi(Kinds) public enum ButtonRole: CaseIterable, Hashable, Sendable {
  /// An action that destroys, in the error color.
  case danger
  /// The main action, filled in the accent color.
  case primary
}

/// How a ``Button`` with no ``ButtonRole`` draws, set with
/// ``TesseraCore/View/buttonStyle(_:)``.
@_spi(Kinds) public struct ButtonStyle: Hashable, Sendable {
  enum Look {
    case automatic
    case plain
  }

  // swiftformat:sort:begin
  /// A chip on a soft fill.
  public static let automatic = Self(look: .automatic)

  /// The label alone, without a fill.
  public static let plain = Self(look: .plain)
  // swiftformat:sort:end

  let look: Look
}

private enum ButtonStyleKey: EnvironmentKey {
  static var defaultValue: ButtonStyle { .automatic }
}

extension EnvironmentValues {
  /// How the buttons here draw.
  package var buttonStyle: ButtonStyle {
    get { self[ButtonStyleKey.self] }
    set { self[ButtonStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the buttons in this view draw: one button, a toolbar, or a whole screen.
  ///
  /// Each button takes the style of the nearest `buttonStyle(_:)` above it;
  /// ``ButtonStyle/automatic`` is the default. A button with a ``ButtonRole`` keeps its
  /// role's look. The buttons a view of Tessera draws itself, such as those of a
  /// ``Confirm``, keep the look that view gives them.
  ///
  /// A style is not part of a button, so the modifiers that belong to ``Button`` come
  /// before it.
  ///
  /// ```swift
  /// HStack {
  ///   Button("Retry") { retry() }
  ///   Button("Delete", role: .danger) { delete() }
  /// }
  /// .buttonStyle(.plain)
  /// ```
  @_spi(Kinds)
  public func buttonStyle(_ style: ButtonStyle) -> some View {
    environment(\.buttonStyle, style)
  }
}

extension ButtonVariant {
  /// The variant a button of `role` in `style` is drawn and sent as: the role's, else the
  /// style's, and `nil` for an ordinary button.
  init?(role: ButtonRole?, style: ButtonStyle) {
    switch (role, style.look) {
    case (.danger, _): self = .danger
    case (.primary, _): self = .primary
    case (nil, .plain): self = .quiet
    case (nil, .automatic): return nil
    }
  }
}
