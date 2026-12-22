import TesseraCore

private enum IsEnabledKey: EnvironmentKey {
  static let defaultValue = true
}

private enum IsFieldInvalidKey: EnvironmentKey {
  static let defaultValue = false
}

private enum IsFieldRuledKey: EnvironmentKey {
  static let defaultValue = false
}

private enum IsInFieldKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether what stands here may be used: `false` draws a field's label and note disabled,
  /// and a press on them does nothing.
  @_spi(Kinds)
  public var isEnabled: Bool {
    get { self[IsEnabledKey.self] }
    set { self[IsEnabledKey.self] = newValue }
  }

  /// Whether the field around this place has an error, so a control draws itself invalid.
  package var isFieldInvalid: Bool {
    get { self[IsFieldInvalidKey.self] }
    set { self[IsFieldInvalidKey.self] = newValue }
  }

  /// Whether a `row` field here follows another with no space between them, so it draws the
  /// hairline that parts them.
  package var isFieldRuled: Bool {
    get { self[IsFieldRuledKey.self] }
    set { self[IsFieldRuledKey.self] = newValue }
  }

  /// Whether a field holds this place and draws the label beside it, so a switch with no
  /// label of its own draws its word.
  package var isInField: Bool {
    get { self[IsInFieldKey.self] }
    set { self[IsInFieldKey.self] = newValue }
  }
}
