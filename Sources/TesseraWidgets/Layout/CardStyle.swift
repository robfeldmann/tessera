import TesseraCore

/// How a ``Card`` draws, set with ``TesseraCore/View/cardStyle(_:)``.
@_spi(Kinds) public struct CardStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case bare
  }

  // swiftformat:sort:begin
  /// A ring around the body, with the heading in its top edge.
  public static let automatic = Self(look: .automatic)

  /// No ring: the heading is a row of its own, and the body is set in from it.
  public static let bare = Self(look: .bare)
  // swiftformat:sort:end

  let look: Look
}

private enum CardStyleKey: EnvironmentKey {
  static var defaultValue: CardStyle { .automatic }
}

extension EnvironmentValues {
  /// How the cards here draw.
  package var cardStyle: CardStyle {
    get { self[CardStyleKey.self] }
    set { self[CardStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the cards in this view draw: one card, a list of them, or a whole screen.
  ///
  /// Each card takes the style of the nearest `cardStyle(_:)` above it;
  /// ``CardStyle/automatic`` is the default. A style on a card reaches the cards inside it
  /// too, so `cardStyle(.automatic)` on its content gives those their ring back. A style is
  /// not part of a card, so the modifiers that belong to ``Card`` come before it.
  ///
  /// ```swift
  /// Card("Build", icon: .hammer) { BuildSteps() }
  ///   .collapsible()
  ///   .cardStyle(.bare)
  /// ```
  @_spi(Kinds)
  public func cardStyle(_ style: CardStyle) -> some View {
    environment(\.cardStyle, style)
  }
}
