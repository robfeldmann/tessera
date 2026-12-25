import TesseraCore

/// How an ``Input`` draws, set with ``TesseraCore/View/inputStyle(_:)``.
@_spi(Kinds) public struct InputStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case field
    case well
  }

  // swiftformat:sort:begin
  /// The default look, a tinted well.
  public static let automatic = Self(look: .automatic)

  /// A framed field.
  public static let field = Self(look: .field)

  /// A tinted well.
  public static let well = Self(look: .well)
  // swiftformat:sort:end

  let look: Look
}

private enum InputStyleKey: EnvironmentKey {
  static var defaultValue: InputStyle { .automatic }
}

extension EnvironmentValues {
  /// How the inputs here draw.
  package var inputStyle: InputStyle {
    get { self[InputStyleKey.self] }
    set { self[InputStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the inputs in this view draw: one input, a form, or a whole screen.
  ///
  /// Each input takes the style of the nearest `inputStyle(_:)` above it;
  /// ``InputStyle/automatic`` is the default. A style is not part of an input, so the
  /// modifiers that belong to ``Input`` come before it.
  ///
  /// ```swift
  /// Input($query)
  ///   .icon(.search)
  ///   .inputStyle(.field)
  /// ```
  @_spi(Kinds)
  public func inputStyle(_ style: InputStyle) -> some View {
    environment(\.inputStyle, style)
  }
}
