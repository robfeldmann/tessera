import TesseraCore

/// How a ``Slider`` draws, set with ``TesseraCore/View/sliderStyle(_:)``.
@_spi(Kinds) public struct SliderStyle: Equatable, Sendable {
  enum Look {
    case accent
    case automatic
  }

  // swiftformat:sort:begin
  /// An accent fill and thumb, the label over the track, the end values under it.
  public static let accent = Self(look: .accent)

  /// Label, thin track and number share a line, the number coming last.
  public static let automatic = Self(look: .automatic)
  // swiftformat:sort:end

  let look: Look
}

private enum SliderStyleKey: EnvironmentKey {
  static var defaultValue: SliderStyle { .automatic }
}

extension EnvironmentValues {
  /// How the sliders here draw.
  package var sliderStyle: SliderStyle {
    get { self[SliderStyleKey.self] }
    set { self[SliderStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the sliders in this view draw: one slider, a form of them, or a whole screen.
  ///
  /// Each slider takes the style of the nearest `sliderStyle(_:)` above it;
  /// ``SliderStyle/automatic`` is the default. A style is not part of a slider, so the
  /// modifiers that belong to ``Slider`` come before it.
  ///
  /// ```swift
  /// Slider("Temperature", value: temperature, in: 0...1)
  ///   .onChange { temperature = $0 }
  ///   .sliderStyle(.accent)
  /// ```
  @_spi(Kinds)
  public func sliderStyle(_ style: SliderStyle) -> some View {
    environment(\.sliderStyle, style)
  }
}
