import TesseraCore

/// Which press on a row of a table, a list or a tree activates it.
///
/// A row is chosen, then activated: a table's or a list's selection moves to it, a tree's
/// cursor comes to it, and then the program hears that the row was opened. Enter
/// activates the chosen row whatever the value; this says what the pointer does.
///
/// Set it on any view with ``TesseraCore/View/rowActivates(on:)``; every table, list and
/// tree inside that view reads it, nested ones included. No other view reads it.
@_spi(Kinds)
public enum RowActivation: Equatable, Hashable, Sendable {
  /// One press: the press chooses the row, and its release on the same row activates
  /// it. A release on another row, as at the end of a drag, activates nothing and leaves
  /// the pressed row chosen. The later presses of a double press do nothing, so a double
  /// press activates the row once. Suits a screen read on a phone, where a tap is the
  /// only press.
  case firstPress

  /// Two presses, the default: a press chooses the row, and the second press of a double
  /// press activates it. A single press on the row already chosen does nothing more, and
  /// the third and later presses of a click do nothing.
  case secondPress
}

private enum RowActivationKey: EnvironmentKey {
  static let defaultValue = RowActivation.secondPress
}

extension EnvironmentValues {
  /// Which press on a row of a table, a list or a tree activates it. The default is
  /// ``RowActivation/secondPress``.
  package var rowActivation: RowActivation {
    get { self[RowActivationKey.self] }
    set { self[RowActivationKey.self] = newValue }
  }
}

extension View {
  /// Sets which press on a row of each table, list and tree in this view activates it.
  ///
  /// A press reads the value of the nearest `rowActivates(on:)` above the view it lands
  /// on, so a list inside a card that sets none reads the card's. The press alone decides
  /// what its release does, so a change takes effect with the next press. Without it a
  /// row activates on the second press of a double press,
  /// ``RowActivation/secondPress``.
  ///
  /// Set it as close to the rows as the reading needs: on a narrow screen where a tap on
  /// a deploy opens its card, put it on that table, not on the screen that also shows the
  /// card's own lists.
  ///
  /// ```swift
  /// Table(columns: columns, rows: rows)
  ///   .selectable()
  ///   .onActivate { id in open(id) }
  ///   .rowActivates(on: isNarrow ? .firstPress : .secondPress)
  /// ```
  ///
  /// - Parameter activation: Which press activates a row.
  @_spi(Kinds)
  public func rowActivates(on activation: RowActivation) -> some View {
    environment(\.rowActivation, activation)
  }
}
