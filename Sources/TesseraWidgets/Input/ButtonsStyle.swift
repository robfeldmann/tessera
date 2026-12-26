import TesseraCore

/// How a ``Buttons`` group draws its buttons together, set with
/// ``TesseraCore/View/buttonsStyle(_:)``.
@_spi(Kinds) public struct ButtonsStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case joined
    case toolbar
  }

  // swiftformat:sort:begin
  /// The joined group.
  public static let automatic = Self(look: .automatic)

  /// One pair of caps around all the buttons, with dividers between them.
  public static let joined = Self(look: .joined)

  /// A soft well of bare icon buttons: a pane's tool strip.
  public static let toolbar = Self(look: .toolbar)
  // swiftformat:sort:end

  let look: Look
}

private enum ButtonsStyleKey: EnvironmentKey {
  static var defaultValue: ButtonsStyle { .automatic }
}

extension EnvironmentValues {
  /// How the button groups here draw.
  package var buttonsStyle: ButtonsStyle {
    get { self[ButtonsStyleKey.self] }
    set { self[ButtonsStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the button groups in this view draw: one ``Buttons``, a pane, or a whole
  /// screen.
  ///
  /// Each group takes the style of the nearest `buttonsStyle(_:)` above it;
  /// ``ButtonsStyle/automatic`` is the default. A split group stays split in every style.
  /// The style of the buttons in the group is ``TesseraCore/View/buttonStyle(_:)``'s.
  ///
  /// ```swift
  /// Buttons(label: "Pane actions") {
  ///   Button(icon: .search) { find() }
  ///   Button(icon: .trash, role: .danger) { delete() }
  /// }
  /// .buttonsStyle(.toolbar)
  /// ```
  @_spi(Kinds)
  public func buttonsStyle(_ style: ButtonsStyle) -> some View {
    environment(\.buttonsStyle, style)
  }
}
