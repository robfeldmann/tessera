import TesseraCore

/// How a ``Message`` sets one person's words apart from another's, set with
/// ``TesseraCore/View/messageStyle(_:)``.
@_spi(Kinds) public struct MessageStyle: Equatable, Sendable {
  // swiftformat:sort:begin
  /// A block at the right for your own words, and the others' plain under their avatar and
  /// name: a talk in which the others say more.
  public static let automatic = Self(variant: nil)
  /// A block for your own words at the right and one for the others' at the left: short
  /// messages both ways.
  public static let bubble = Self(variant: .bubble)
  /// No blocks: every message from the left, under its avatar and name, as the comments of
  /// several people.
  public static let flat = Self(variant: .flat)
  // swiftformat:sort:end

  /// What a message in this style is sent as, `nil` for nothing.
  let variant: MessageVariant?
}

private enum MessageStyleKey: EnvironmentKey {
  static var defaultValue: MessageStyle { .automatic }
}

extension EnvironmentValues {
  /// How the messages here draw.
  package var messageStyle: MessageStyle {
    get { self[MessageStyleKey.self] }
    set { self[MessageStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the messages in this view draw.
  ///
  /// Each message takes the style of the nearest `messageStyle(_:)` above it;
  /// ``MessageStyle/automatic`` is the default. A style is not part of a message, so the
  /// modifiers that belong to ``Message`` come before it.
  ///
  /// ```swift
  /// VStack { comments }
  ///   .messageStyle(.flat)
  /// ```
  @_spi(Kinds)
  public func messageStyle(_ style: MessageStyle) -> some View {
    environment(\.messageStyle, style)
  }
}
