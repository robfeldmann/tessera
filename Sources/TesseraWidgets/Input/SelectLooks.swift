// swiftlint:disable sorted_enum_cases
// The first case of each question is the look the page draws, so the order is the meaning.

/// Where the query of a searchable select is typed.
@_spi(Looks) public enum SelectQueryLook: KindLook {
  /// In the open `field` itself, as the design page draws; a `quiet` select keeps its
  /// value and heads its menu with the query.
  case field
  /// At the head of every menu, so the field keeps its value.
  case menu
}

/// How a select's open menu meets its field.
@_spi(Looks) public enum SelectEdgeLook: KindLook {
  /// A ring of its own on the row after the field, as the design page draws.
  case ring
  /// Heavy lines run from the field's edges into the ring's top side.
  case joined
}
// swiftlint:enable sorted_enum_cases
