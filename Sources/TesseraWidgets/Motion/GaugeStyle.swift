import TesseraCore

/// How a ``Gauge`` draws, set with ``TesseraCore/View/gaugeStyle(_:)``.
public struct GaugeStyle: Hashable, Sendable {
  enum Look: Hashable, Sendable {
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

private enum GaugeStyleKey: EnvironmentKey {
  static var defaultValue: GaugeStyle { .automatic }
}

extension EnvironmentValues {
  /// How the gauges here draw.
  package var gaugeStyle: GaugeStyle {
    get { self[GaugeStyleKey.self] }
    set { self[GaugeStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the gauges in this view draw: one ``Gauge``, or every one of a panel.
  ///
  /// Each gauge takes the style of the nearest `gaugeStyle(_:)` above it;
  /// ``GaugeStyle/automatic`` is the default. A style is not part of a gauge, so the
  /// modifiers that belong to ``Gauge`` come before it.
  ///
  /// ```swift
  /// Gauge(value: 0.6)
  ///   .label("60%")
  ///   .gaugeStyle(.ring)
  /// ```
  public func gaugeStyle(_ style: GaugeStyle) -> some View {
    environment(\.gaugeStyle, style)
  }
}
