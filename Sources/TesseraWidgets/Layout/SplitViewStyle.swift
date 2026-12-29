import TesseraCore

/// How a ``SplitView`` draws, set with ``TesseraCore/View/splitViewStyle(_:)``.
@_spi(Kinds) public struct SplitViewStyle: Equatable, Sendable {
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

private enum SplitViewStyleKey: EnvironmentKey {
  static var defaultValue: SplitViewStyle { .automatic }
}

extension EnvironmentValues {
  /// How the splits here draw.
  package var splitViewStyle: SplitViewStyle {
    get { self[SplitViewStyleKey.self] }
    set { self[SplitViewStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the splits in this view draw: one ``SplitView``, or every split of a screen.
  ///
  /// Each split takes the style of the nearest `splitViewStyle(_:)` above it, a split inside
  /// another's pane too; ``SplitViewStyle/automatic`` is the default. A style is not part of a
  /// split, so the modifiers that belong to ``SplitView`` come before it.
  ///
  /// ```swift
  /// SplitView(.horizontal) {
  ///   Text("Files")
  ///   Text("Preview")
  /// }
  /// .height(.lines(12))
  /// .splitViewStyle(.gutter)
  /// ```
  @_spi(Kinds)
  public func splitViewStyle(_ style: SplitViewStyle) -> some View {
    environment(\.splitViewStyle, style)
  }
}
