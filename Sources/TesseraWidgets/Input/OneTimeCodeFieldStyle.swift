import TesseraCore

/// How an ``OneTimeCodeField`` draws, set with ``TesseraCore/View/oneTimeCodeFieldStyle(_:)``.
@_spi(Kinds) public struct OneTimeCodeFieldStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case cells
    case joined
    case underline
  }

  // swiftformat:sort:begin
  /// The default look, separate tiles.
  public static let automatic = Self(look: .automatic)

  /// Separate tiles.
  public static let cells = Self(look: .cells)

  /// Each group one field split into cells by hairlines.
  public static let joined = Self(look: .joined)

  /// No boxes: digits over rules.
  public static let underline = Self(look: .underline)
  // swiftformat:sort:end

  let look: Look
}

private enum OneTimeCodeFieldStyleKey: EnvironmentKey {
  static var defaultValue: OneTimeCodeFieldStyle { .automatic }
}

extension EnvironmentValues {
  /// How the one-time codes here draw.
  package var oneTimeCodeFieldStyle: OneTimeCodeFieldStyle {
    get { self[OneTimeCodeFieldStyleKey.self] }
    set { self[OneTimeCodeFieldStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the one-time codes in this view draw: one code, a form, or a whole screen.
  ///
  /// Each code takes the style of the nearest `oneTimeCodeFieldStyle(_:)` above it;
  /// ``OneTimeCodeFieldStyle/automatic`` is the default. A style is not part of a code, so the modifiers
  /// that belong to ``OneTimeCodeField`` come before it.
  ///
  /// ```swift
  /// OneTimeCodeField($code)
  ///   .hint("From the authenticator app")
  ///   .oneTimeCodeFieldStyle(.underline)
  /// ```
  @_spi(Kinds)
  public func oneTimeCodeFieldStyle(_ style: OneTimeCodeFieldStyle) -> some View {
    environment(\.oneTimeCodeFieldStyle, style)
  }
}
