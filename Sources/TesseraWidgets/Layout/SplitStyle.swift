import TesseraCore

/// How a ``Split`` draws, set with ``TesseraCore/View/splitStyle(_:)``.
@_spi(Kinds) public struct SplitStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case gutter
    case hairline
    case tiles
  }

  // swiftformat:sort:begin
  /// One ring around the panes and a line between two.
  public static let automatic = Self(look: .automatic)
  /// Each pane a card, with a grip between two that always shows where to take hold.
  public static let gutter = Self(look: .gutter)
  /// One ring around the panes and a line between two.
  public static let hairline = Self(look: .hairline)
  /// Each pane a card, with a gap that is blank until a divider has focus or is held.
  public static let tiles = Self(look: .tiles)
  // swiftformat:sort:end

  let look: Look
}

private enum SplitStyleKey: EnvironmentKey {
  static var defaultValue: SplitStyle { .automatic }
}

extension EnvironmentValues {
  /// How the splits here draw.
  package var splitStyle: SplitStyle {
    get { self[SplitStyleKey.self] }
    set { self[SplitStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the splits in this view draw: one ``Split``, or every split of a screen.
  ///
  /// Each split takes the style of the nearest `splitStyle(_:)` above it, a split inside
  /// another's pane too; ``SplitStyle/automatic`` is the default. A style is not part of a
  /// split, so the modifiers that belong to ``Split`` come before it.
  ///
  /// ```swift
  /// Split(.row) {
  ///   Text("Files")
  ///   Text("Preview")
  /// }
  /// .height(.lines(12))
  /// .splitStyle(.gutter)
  /// ```
  @_spi(Kinds)
  public func splitStyle(_ style: SplitStyle) -> some View {
    environment(\.splitStyle, style)
  }
}
