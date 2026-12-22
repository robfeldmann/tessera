// swiftlint:disable sorted_enum_cases
// The first case of each question is the look the page draws, so the order is the meaning.

/// Where an editor's buttons stand.
@_spi(Looks) public enum EditorButtonPlaceLook: KindLook {
  /// In a row under the well.
  case under
  /// In the last row of the well, at its end.
  case inside
}

/// Where an editor's mode chip stands.
@_spi(Looks) public enum EditorModeLook: KindLook {
  /// In the row under the well, at its start.
  case under
  /// At the end of the last row of the text.
  case lastRow
}

// swiftlint:enable sorted_enum_cases
