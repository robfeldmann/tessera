import TesseraCore

/// The cells a press on which presses a button, and a release on which clicks it.
///
/// A button acts when the pointer is let go on it, and these cells count as the button for
/// both halves of the click: a press beside it let go on it acts, and so does the reverse.
///
/// Set it on any view with ``TesseraCore/View/buttonPressArea(_:)``; every ``Button`` inside
/// that view reads it, nested ones and the members of a ``Buttons`` group included. No other
/// view reads it.
@_spi(Kinds)
public enum ButtonPressArea: Equatable, Hashable, Sendable {
  /// The button's own row, and the row directly above and directly below it where that row
  /// is blank across the button's whole width. Suits a screen read on a phone, where a
  /// finger often lands one row off.
  ///
  /// A press beside the button presses it only when nothing else takes the press. Text, a
  /// border's edge, a fill or a rule anywhere in the row across the button's width leaves
  /// the press alone; the inside of a border counts as blank. Between two buttons the one
  /// below the press is pressed, and a disabled one there, or one whose row is not blank,
  /// takes nothing and leaves nothing to the other.
  case adjacentRows

  /// The cells the button draws, the default.
  case drawn
}

private enum ButtonPressAreaKey: EnvironmentKey {
  static let defaultValue = ButtonPressArea.drawn
}

extension EnvironmentValues {
  /// The cells a press on which presses a button. The default is ``ButtonPressArea/drawn``.
  package var buttonPressArea: ButtonPressArea {
    get { self[ButtonPressAreaKey.self] }
    set { self[ButtonPressAreaKey.self] = newValue }
  }
}

extension View {
  /// Sets the cells a press on which presses each button in this view.
  ///
  /// A button reads the value of the nearest `buttonPressArea(_:)` above it, so one inside a
  /// card that sets none reads the card's. Without it a button is pressed on the cells it
  /// draws, ``ButtonPressArea/drawn``. The setting changes no layout and no drawing.
  ///
  /// ```swift
  /// page
  ///   .buttonPressArea(isNarrow ? .adjacentRows : .drawn)
  /// ```
  ///
  /// - Parameter area: The cells a press on which presses a button.
  @_spi(Kinds)
  public func buttonPressArea(_ area: ButtonPressArea) -> some View {
    environment(\.buttonPressArea, area)
  }
}
