import TesseraCore

/// How an ``Empty`` draws, set with ``TesseraCore/View/emptyStyle(_:)``.
///
/// A drop zone is not a style but ``Empty/dropZone(_:)``: it says that files can be dropped
/// there, and no style changes it.
@_spi(Kinds) public struct EmptyStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case center
    case inline
  }

  // swiftformat:sort:begin
  /// The centred column.
  public static let automatic = Self(look: .automatic)

  /// A column in the middle of the room: the icon, the title, the text and the actions.
  public static let center = Self(look: .center)

  /// One row: the icon, the title and the text, and the actions at the right.
  public static let inline = Self(look: .inline)
  // swiftformat:sort:end

  let look: Look
}

private enum EmptyStyleKey: EnvironmentKey {
  static var defaultValue: EmptyStyle { .automatic }
}

extension EnvironmentValues {
  /// How the empty states here draw.
  package var emptyStyle: EmptyStyle {
    get { self[EmptyStyleKey.self] }
    set { self[EmptyStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the empty states in this view draw: one ``Empty``, a pane, or a whole screen.
  ///
  /// Each empty state takes the style of the nearest `emptyStyle(_:)` above it;
  /// ``EmptyStyle/automatic`` is the default. A style is not part of an empty state, so the
  /// modifiers that belong to ``Empty`` come before it.
  ///
  /// ```swift
  /// Empty("No branches", icon: .branch) { Button("New branch") { create() } }
  ///   .framed()
  ///   .emptyStyle(.inline)
  /// ```
  @_spi(Kinds)
  public func emptyStyle(_ style: EmptyStyle) -> some View {
    environment(\.emptyStyle, style)
  }
}
