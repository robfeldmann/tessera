import TesseraCore

/// How an ``Otp`` draws, set with ``TesseraCore/View/otpStyle(_:)``.
@_spi(Kinds) public struct OtpStyle: Equatable, Sendable {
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

private enum OtpStyleKey: EnvironmentKey {
  static var defaultValue: OtpStyle { .automatic }
}

extension EnvironmentValues {
  /// How the one-time codes here draw.
  package var otpStyle: OtpStyle {
    get { self[OtpStyleKey.self] }
    set { self[OtpStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the one-time codes in this view draw: one code, a form, or a whole screen.
  ///
  /// Each code takes the style of the nearest `otpStyle(_:)` above it;
  /// ``OtpStyle/automatic`` is the default. A style is not part of a code, so the modifiers
  /// that belong to ``Otp`` come before it.
  ///
  /// ```swift
  /// Otp($code)
  ///   .hint("From the authenticator app")
  ///   .otpStyle(.underline)
  /// ```
  @_spi(Kinds)
  public func otpStyle(_ style: OtpStyle) -> some View {
    environment(\.otpStyle, style)
  }
}
