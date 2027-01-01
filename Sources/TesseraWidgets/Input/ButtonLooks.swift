// The first case of each question is the look the page draws, so the order is the meaning.

/// How a `danger` button tells itself apart.
@_spi(Looks) public enum ButtonDanger: KindLook {
  /// The tint alone, and without colour the verb: a danger button draws as a default one.
  case plain
  /// The `warning` mark before the label, on every danger button, with colour and without.
  case warnMark
}

/// Whether the two sizes differ in cells.
@_spi(Looks) public enum ButtonSize: KindLook {
  /// `sm` and `md` draw alike: one row, the label between its caps.
  case compact
  /// `md` pads the label with one cell inside each cap, and `sm` draws as `compact`.
  case padded
}

/// The glyph between the buttons of a group.
@_spi(Looks) public enum ButtonsDivider: KindLook {
  /// The dotted divider, a hairline inside a chip: `┊`, `|` in ASCII.
  case dotted
  /// The light line, `│`, `|` in ASCII.
  case light
}
