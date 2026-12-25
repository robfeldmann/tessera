import TesseraCore

/// How a ``KeyLegend`` draws each key, set with ``TesseraCore/View/keyLegendStyle(_:)``.
public struct KeyLegendStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case keycaps
  }

  // swiftformat:sort:begin
  /// The key in bold `secondary`, then its description, entries apart by a rule in
  /// `border`.
  public static let automatic = Self(look: .automatic)

  /// The key on a keycap, then its description, entries two cells apart. Where the
  /// terminal paints no fill for `surface`, the legend draws as ``automatic``.
  public static let keycaps = Self(look: .keycaps)
  // swiftformat:sort:end

  let look: Look
}

private enum KeyLegendStyleKey: EnvironmentKey {
  static var defaultValue: KeyLegendStyle { .automatic }
}

extension EnvironmentValues {
  /// How the key legends here draw.
  package var keyLegendStyle: KeyLegendStyle {
    get { self[KeyLegendStyleKey.self] }
    set { self[KeyLegendStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the key legends in this view draw: one legend, or all those of a screen.
  ///
  /// Each legend takes the style of the nearest `keyLegendStyle(_:)` above it;
  /// ``KeyLegendStyle/automatic`` is the default.
  ///
  /// ```swift
  /// VStack {
  ///   Content()
  ///   KeyLegend()
  /// }
  /// .keyLegendStyle(.keycaps)
  /// ```
  public func keyLegendStyle(_ style: KeyLegendStyle) -> some View {
    environment(\.keyLegendStyle, style)
  }
}
