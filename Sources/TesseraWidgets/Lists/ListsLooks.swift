// swiftlint:disable sorted_enum_cases
// The first case of each question is the look the page draws, so the order is the meaning.

/// How a strip menubar draws its open title.
@_spi(Looks) public enum MenubarOpenTitle: KindLook {
  /// `primary` bold on `surface`, its padding drawn as caps.
  case primaryOnSurface
  /// `accent` bold on `faint(accent)`, the look of the pill's open title.
  case faintAccent
}

/// How a nav draws its active pill.
@_spi(Looks) public enum NavActivePill: KindLook {
  /// A solid accent pill between caps.
  case solidAccent
  /// A neutral raised pill between caps.
  case neutralRaised
}
// swiftlint:enable sorted_enum_cases
