import TesseraCore

/// Which press on a row of a ``List`` activates it.
///
/// A row is selected, then activated: the selection moves to it, and then the program hears
/// that it was opened. Enter activates the selected row whatever the value; this says what
/// the pointer does.
///
/// Set it with ``TesseraCore/View/rowActivates(on:)`` on a list or on any view around it.
public enum RowActivation: Equatable, Hashable, Sendable {
  /// One press: the press selects the row, and its release on the same row activates
  /// it. A release on another row, as at the end of a drag, activates nothing and leaves
  /// the pressed row selected. The later presses of a double press do nothing, so a double
  /// press activates the row once. Suits a screen read on a phone, where a tap is the
  /// only press.
  case firstPress

  /// Two presses, the default: a press selects the row, and the second press of a double
  /// press activates it. A single press on the row already selected does nothing more, and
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
  /// Sets which press on a row of each ``List`` in this view activates it.
  ///
  /// Without it a row activates on the second press of a double press,
  /// ``RowActivation/secondPress``. The nearest `rowActivates(on:)` above a list decides, so
  /// set it as close to the list as it is meant for:
  ///
  /// ```swift
  /// List(selection: $chosen) {
  ///   ForEach(residents, id: \.name) { Item($0.name) }
  /// }
  /// .onActivate { name in open(name) }
  /// .rowActivates(on: isNarrow ? .firstPress : .secondPress)
  /// ```
  ///
  /// - Parameter activation: Which press activates a row.
  public func rowActivates(on activation: RowActivation) -> some View {
    environment(\.rowActivation, activation)
  }
}
