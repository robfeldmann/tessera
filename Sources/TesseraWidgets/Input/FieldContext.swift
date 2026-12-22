import TesseraCore

private enum IsInFieldKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether a field holds this place and draws the label beside it, so a switch with no
  /// label of its own draws its word.
  package var isInField: Bool {
    get { self[IsInFieldKey.self] }
    set { self[IsInFieldKey.self] = newValue }
  }
}
