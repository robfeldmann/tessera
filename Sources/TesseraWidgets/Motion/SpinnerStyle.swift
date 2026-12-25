import TesseraCore

/// How a ``Spinner`` draws, set with ``TesseraCore/View/spinnerStyle(_:)``.
@_spi(Kinds) public struct SpinnerStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case braille
    case dots
    case orbit
    case starburst
  }

  // swiftformat:sort:begin
  /// A ten-frame braille glyph, one after another.
  public static let automatic = Self(look: .automatic)
  /// A ten-frame braille glyph, one after another.
  public static let braille = Self(look: .braille)
  /// Three dots that light up in sequence.
  public static let dots = Self(look: .dots)
  /// One bright dot travels around a dim circle.
  public static let orbit = Self(look: .orbit)
  /// A thinking glyph that cycles through a burst of stars.
  public static let starburst = Self(look: .starburst)
  // swiftformat:sort:end

  let look: Look
}

private enum SpinnerStyleKey: EnvironmentKey {
  static var defaultValue: SpinnerStyle { .automatic }
}

extension EnvironmentValues {
  /// How the spinners here draw.
  package var spinnerStyle: SpinnerStyle {
    get { self[SpinnerStyleKey.self] }
    set { self[SpinnerStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the spinners in this view draw: one ``Spinner``, or every one of a screen.
  ///
  /// Each spinner takes the style of the nearest `spinnerStyle(_:)` above it;
  /// ``SpinnerStyle/automatic`` is the default.
  ///
  /// ```swift
  /// Spinner("Syncing")
  ///   .spinnerStyle(.dots)
  /// ```
  @_spi(Kinds)
  public func spinnerStyle(_ style: SpinnerStyle) -> some View {
    environment(\.spinnerStyle, style)
  }
}
