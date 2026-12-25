import TesseraCore

/// How a ``Meter`` draws, set with ``TesseraCore/View/meterStyle(_:)``.
@_spi(Kinds) public struct MeterStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case bar
    case blocks
    case ring
  }

  // swiftformat:sort:begin
  /// A single horizontal track with rounded ends, filled from the left.
  public static let automatic = Self(look: .automatic)
  /// A single horizontal track with rounded ends, filled from the left.
  public static let bar = Self(look: .bar)
  /// A grid of squares, ten columns wide.
  public static let blocks = Self(look: .blocks)
  /// A ring filling clockwise from twelve o'clock.
  public static let ring = Self(look: .ring)
  // swiftformat:sort:end

  let look: Look
}

private enum MeterStyleKey: EnvironmentKey {
  static var defaultValue: MeterStyle { .automatic }
}

extension EnvironmentValues {
  /// How the meters here draw.
  package var meterStyle: MeterStyle {
    get { self[MeterStyleKey.self] }
    set { self[MeterStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the meters in this view draw: one ``Meter``, or every one of a panel.
  ///
  /// Each meter takes the style of the nearest `meterStyle(_:)` above it;
  /// ``MeterStyle/automatic`` is the default. A style is not part of a meter, so the
  /// modifiers that belong to ``Meter`` come before it.
  ///
  /// ```swift
  /// Meter(0.6)
  ///   .label("60%")
  ///   .meterStyle(.ring)
  /// ```
  @_spi(Kinds)
  public func meterStyle(_ style: MeterStyle) -> some View {
    environment(\.meterStyle, style)
  }
}
