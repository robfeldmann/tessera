import TesseraCore
import TesseraTerminalANSI

// MARK: - The environment

private enum DrawsAsFocusedKey: EnvironmentKey {
  static let defaultValue = false
}

private enum RowsDrawAsFocusedKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether an input draws its focused form without having focus.
  var drawsAsFocused: Bool {
    get { self[DrawsAsFocusedKey.self] }
    set { self[DrawsAsFocusedKey.self] = newValue }
  }

  /// Whether a list draws its focused form without having focus, as the one in a card at
  /// a caret does, which takes the keys while the field keeps focus.
  var rowsDrawAsFocused: Bool {
    get { self[RowsDrawAsFocusedKey.self] }
    set { self[RowsDrawAsFocusedKey.self] = newValue }
  }
}

// MARK: - Drawing modes

// The terminal's own drawing leads, then the two it can be held to.
// swiftlint:disable sorted_enum_cases
/// How a subtree is drawn: with the terminal's own colours and glyphs, with no colour, or in
/// ASCII glyphs.
@_spi(Looks) public enum KindLooksDrawing: CaseIterable, Equatable, Sendable {
  /// The colours and glyphs the terminal gives the whole tree.
  case terminal
  /// No colour: the roles resolve to attributes alone, as under `NO_COLOR`.
  case noColor
  /// The ASCII glyph family in place of the Unicode one.
  case ascii
}
// swiftlint:enable sorted_enum_cases

extension View {
  /// Draws this view's subtree in `drawing`, whatever the terminal gives the rest of the tree.
  /// A change of `drawing` keeps the subtree's focus and state.
  @_spi(Looks)
  public func kindLooksDrawing(_ drawing: KindLooksDrawing) -> some View {
    EnvironmentReader { environment in
      self
        .environment(
          \.styleRoles,
          drawing == .noColor
            ? StyleRoles(TerminalColorInputs(depth: .noColor)) : environment.styleRoles
        )
        .environment(\.charset, drawing == .ascii ? .ascii : environment.charset)
    }
  }

  /// Draws the inputs of this subtree as if each had focus, which a sample that takes none
  /// needs to show a look of the focused form.
  @_spi(Looks) public func kindLooksFocused() -> some View {
    environment(\.drawsAsFocused, true)
  }
}
