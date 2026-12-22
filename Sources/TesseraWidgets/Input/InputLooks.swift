// swiftlint:disable sorted_enum_cases
// The first case of each question is the look the page draws, so the order is the meaning.

/// What frames an input that names no `variant`.
@_spi(Looks) public enum InputFrameLook: KindLook {
  /// A well of one row.
  case well
  /// A rounded ring of three rows.
  case ring
}

/// How a focused input is marked.
@_spi(Looks) public enum InputFocusLook: KindLook {
  /// A heavy bar at both ends, and no fill.
  case ends
  /// A half block in the accent at the start, on the well's fill.
  case start
}

/// How a disabled input is marked.
@_spi(Looks) public enum InputDisabledLook: KindLook {
  /// Brackets, and no fill.
  case bracketed
  /// The well's fill with the value dimmed.
  case filled
}

/// What shows a secret and hides it again.
@_spi(Looks) public enum InputRevealLook: KindLook {
  /// The word `Show` or `Hide`.
  case word
  /// The eye icon.
  case eye
}

/// How a value too long for an input at rest ends.
@_spi(Looks) public enum InputLongValueLook: KindLook {
  /// In the mark of a cut text.
  case marked
  /// At the last character that fits, with no mark.
  case unmarked
}

// swiftlint:enable sorted_enum_cases
