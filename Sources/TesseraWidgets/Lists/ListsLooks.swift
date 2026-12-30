// swiftlint:disable sorted_enum_cases
// The first case of each question is the look the page draws, so the order is the meaning.

/// How a strip menu bar draws its open title.
@_spi(Looks) public enum MenuBarOpenTitle: KindLook {
  /// `primary` bold on `surface`, its padding drawn as caps.
  case primaryOnSurface
  /// `accent` bold on `faint(accent)`, the look of the pill's open title.
  case faintAccent
}

/// How a filled tab bar draws its current entry.
@_spi(Looks) public enum TabBarChip: KindLook {
  /// A solid accent chip between caps.
  case solidAccent
  /// A neutral raised chip between caps.
  case neutralRaised
}

/// How an underlined tab bar marks its current entry.
@_spi(Looks) public enum TabBarMark: KindLook {
  /// A heavy line under the entry, on the bar's line, as the design page draws.
  case hairline
  /// A solid chip behind the entry, which takes no second row.
  case solidChip
}
// swiftlint:enable sorted_enum_cases
