// swiftlint:disable sorted_enum_cases
// The first case of each question is the look the page draws, so the order is the meaning.

/// How many columns a menu gives its rows' icons and checks.
@_spi(Looks) public enum MenuMarksLook: KindLook {
  /// One column: a row that is checked shows the check in place of its icon.
  case shared
  /// One column for the check and one for the icon, as ``Menubar`` draws its rows.
  case apart
}

/// Where a dense menu draws a row's detail.
@_spi(Looks) public enum MenuDenseDetailLook: KindLook {
  /// After the label, so a row is one line.
  case afterLabel
  /// On a second line under the label, as a menu that is not dense draws it.
  case underLabel
}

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
