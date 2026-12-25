import TesseraCore

/// How the band of a ``Shimmer`` moves, set with ``TesseraCore/View/shimmerStyle(_:)``.
@_spi(Kinds) public struct ShimmerStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case classic
    case kitt
  }

  // swiftformat:sort:begin
  /// Travels rightward and, on reaching the end, starts again from the left.
  public static let automatic = Self(look: .automatic)
  /// Travels rightward and, on reaching the end, starts again from the left.
  public static let classic = Self(look: .classic)
  /// Bounces back and forth.
  public static let kitt = Self(look: .kitt)
  // swiftformat:sort:end

  let look: Look
}

private enum ShimmerStyleKey: EnvironmentKey {
  static var defaultValue: ShimmerStyle { .automatic }
}

extension EnvironmentValues {
  /// How the shimmers here draw.
  package var shimmerStyle: ShimmerStyle {
    get { self[ShimmerStyleKey.self] }
    set { self[ShimmerStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the band moves in the shimmers in this view: one ``Shimmer``, or every one
  /// of a screen.
  ///
  /// Each shimmer takes the style of the nearest `shimmerStyle(_:)` above it;
  /// ``ShimmerStyle/automatic`` is the default. A style is not part of a shimmer, so the
  /// modifiers that belong to ``Shimmer`` come before it.
  ///
  /// ```swift
  /// Shimmer("Building the preview...")
  ///   .shimmerStyle(.kitt)
  /// ```
  @_spi(Kinds)
  public func shimmerStyle(_ style: ShimmerStyle) -> some View {
    environment(\.shimmerStyle, style)
  }
}
