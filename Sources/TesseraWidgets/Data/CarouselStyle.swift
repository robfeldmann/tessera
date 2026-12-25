import TesseraCore

/// How a ``Carousel`` says which slide is up, set with
/// ``TesseraCore/View/carouselStyle(_:)``.
@_spi(Kinds) public struct CarouselStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// An arrow on each side of the slide, over a dot a slide.
  public static let arrows = Self(variant: .arrows)

  /// ``peek``, sent without a look.
  public static let automatic = Self(variant: nil)
  /// The near edge of the next slide, over the slide's name, a count and two arrows.
  public static let peek = Self(variant: .peek)
  /// A row of named tiles under the slide.
  public static let strip = Self(variant: .strip)
  // swiftformat:sort:end

  /// What a carousel in this style is sent as, `nil` for nothing.
  let variant: CarouselVariant?
}

private enum CarouselStyleKey: EnvironmentKey {
  static var defaultValue: CarouselStyle { .automatic }
}

extension EnvironmentValues {
  /// How the carousels here draw.
  package var carouselStyle: CarouselStyle {
    get { self[CarouselStyleKey.self] }
    set { self[CarouselStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the carousels in this view draw.
  ///
  /// Each carousel takes the style of the nearest `carouselStyle(_:)` above it;
  /// ``CarouselStyle/automatic`` is the default. A style on a carousel reaches the
  /// carousels in its slides too. A style is not part of a carousel, so the modifiers
  /// that belong to ``Carousel`` come before it.
  ///
  /// ```swift
  /// Carousel { slides }
  ///   .onChange { slide = $0 }
  ///   .carouselStyle(.strip)
  /// ```
  @_spi(Kinds)
  public func carouselStyle(_ style: CarouselStyle) -> some View {
    environment(\.carouselStyle, style)
  }
}
