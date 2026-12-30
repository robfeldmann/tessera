import TesseraCore

/// How a ``ScrollView`` draws, set with ``TesseraCore/View/scrollViewStyle(_:)``.
@_spi(Kinds) public struct ScrollViewStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case bar
    case fade
  }

  // swiftformat:sort:begin
  /// A thin overlay bar.
  public static let automatic = Self(look: .automatic)

  /// A thin overlay bar.
  public static let bar = Self(look: .bar)

  /// A bar, and a fade along any side past which there is more.
  public static let fade = Self(look: .fade)
  // swiftformat:sort:end

  let look: Look
}

private enum ScrollViewStyleKey: EnvironmentKey {
  static var defaultValue: ScrollViewStyle { .automatic }
}

extension EnvironmentValues {
  /// How the scroll boxes here draw.
  package var scrollViewStyle: ScrollViewStyle {
    get { self[ScrollViewStyleKey.self] }
    set { self[ScrollViewStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the scroll boxes in this view draw: one ``ScrollView``, a pane, or a whole screen.
  ///
  /// Each scroll box takes the style of the nearest `scrollViewStyle(_:)` above it;
  /// ``ScrollViewStyle/automatic`` is the default. A style is not part of a scroll box, so the
  /// modifiers that belong to ``ScrollView`` come before it.
  ///
  /// ```swift
  /// ScrollView {
  ///   ForEach(log) { line in Text(line.text) }
  /// }
  /// .stick(.end)
  /// .scrollViewStyle(.fade)
  /// ```
  @_spi(Kinds)
  public func scrollViewStyle(_ style: ScrollViewStyle) -> some View {
    environment(\.scrollViewStyle, style)
  }
}
