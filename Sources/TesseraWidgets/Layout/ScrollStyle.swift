import TesseraCore

/// How a ``Scroll`` draws, set with ``TesseraCore/View/scrollStyle(_:)``.
@_spi(Kinds) public struct ScrollStyle: Equatable, Sendable {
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

private enum ScrollStyleKey: EnvironmentKey {
  static var defaultValue: ScrollStyle { .automatic }
}

extension EnvironmentValues {
  /// How the scroll boxes here draw.
  package var scrollStyle: ScrollStyle {
    get { self[ScrollStyleKey.self] }
    set { self[ScrollStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the scroll boxes in this view draw: one ``Scroll``, a pane, or a whole screen.
  ///
  /// Each scroll box takes the style of the nearest `scrollStyle(_:)` above it;
  /// ``ScrollStyle/automatic`` is the default. A style is not part of a scroll box, so the
  /// modifiers that belong to ``Scroll`` come before it.
  ///
  /// ```swift
  /// Scroll {
  ///   ForEach(log) { line in Text(line.text) }
  /// }
  /// .stick(.end)
  /// .scrollStyle(.fade)
  /// ```
  @_spi(Kinds)
  public func scrollStyle(_ style: ScrollStyle) -> some View {
    environment(\.scrollStyle, style)
  }
}
