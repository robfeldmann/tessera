import TesseraCore

/// How a ``Field`` draws, set with ``TesseraCore/View/fieldStyle(_:)``.
@_spi(Kinds) public struct FieldStyle: Equatable, Sendable {
  enum Look {
    case automatic
    case grid
    case row
    case stacked
  }

  // swiftformat:sort:begin
  /// Label, control and note, one under the other.
  public static let automatic = Self(look: .automatic)

  /// The label in a column of ``Field/labelWidth(_:)`` cells, flush right, so that the
  /// controls of a form start in one column. It stacks like ``automatic`` when fewer than
  /// 20 cells would be left to the control.
  public static let grid = Self(look: .grid)

  /// One line of a settings list: the label on one side, the control opposite. Rows that
  /// touch in a column without spacing are parted by a thin rule. It stacks like
  /// ``automatic`` under 34 cells.
  public static let row = Self(look: .row)

  /// The layout of ``automatic``, sent to a described surface by name.
  public static let stacked = Self(look: .stacked)
  // swiftformat:sort:end

  let look: Look
}

private enum FieldStyleKey: EnvironmentKey {
  static var defaultValue: FieldStyle { .automatic }
}

extension EnvironmentValues {
  /// How the fields here draw.
  package var fieldStyle: FieldStyle {
    get { self[FieldStyleKey.self] }
    set { self[FieldStyleKey.self] = newValue }
  }
}

extension View {
  /// Sets how the fields in this view draw: one field, a form of them, or a whole screen.
  ///
  /// Each field takes the style of the nearest `fieldStyle(_:)` above it;
  /// ``FieldStyle/automatic`` is the default. A style on a field reaches the fields among
  /// its controls too. A style is not part of a field, so the modifiers that belong to
  /// ``Field`` come before it.
  ///
  /// ```swift
  /// VStack {
  ///   Field("Name") { TextField($name) }.required()
  ///   Field("Notes") { TextEditor($notes) }
  /// }
  /// .fieldStyle(.grid)
  /// ```
  @_spi(Kinds)
  public func fieldStyle(_ style: FieldStyle) -> some View {
    environment(\.fieldStyle, style)
  }
}
