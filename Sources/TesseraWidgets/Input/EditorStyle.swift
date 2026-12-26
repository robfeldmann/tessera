import TesseraCore

/// How an ``Editor`` draws, set with ``TesseraCore/View/editorStyle(_:)``.
@_spi(Kinds) public struct EditorStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case field
    case well
  }

  // swiftformat:sort:begin
  /// The default look, a tinted well.
  public static let automatic = Self(look: .automatic)

  /// Rows framed in a rounded ring, with no fill.
  public static let field = Self(look: .field)

  /// A tinted well.
  public static let well = Self(look: .well)
  // swiftformat:sort:end

  let look: Look
}

private enum EditorStyleKey: EnvironmentKey {
  static var defaultValue: EditorStyle { .automatic }
}

extension EnvironmentValues {
  /// How the editors here draw.
  package var editorStyle: EditorStyle {
    get { self[EditorStyleKey.self] }
    set { self[EditorStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the editors in this view draw: one editor, a form, or a whole screen.
  ///
  /// Each editor takes the style of the nearest `editorStyle(_:)` above it;
  /// ``EditorStyle/automatic`` is the default. A style is not part of an editor, so the
  /// modifiers that belong to ``Editor`` come before it.
  ///
  /// ```swift
  /// Editor($message)
  ///   .prompt("> ")
  ///   .editorStyle(.field)
  /// ```
  @_spi(Kinds)
  public func editorStyle(_ style: EditorStyle) -> some View {
    environment(\.editorStyle, style)
  }
}
