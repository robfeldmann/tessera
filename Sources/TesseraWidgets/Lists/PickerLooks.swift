// swiftlint:disable sorted_enum_cases
// The first case of each question is the look the page draws, so the order is the meaning.

/// Where the check of a row in use stands in a picker's sheet.
@_spi(Looks) public enum PickerCheckLook: KindLook {
  /// In place of the row's icon, as the design page draws.
  case icon
  /// In a column of its own before the icon, which stays.
  case column
}

/// What a picker's sheet under 60 columns does with its preview.
@_spi(Looks) public enum PickerPreviewLook: KindLook {
  /// The sheet leaves it out, as the design page draws.
  case omitted
  /// It takes the place of the rows while it has focus.
  case rows
}
// swiftlint:enable sorted_enum_cases
