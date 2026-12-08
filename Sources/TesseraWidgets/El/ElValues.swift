import TesseraCore

/// What an `input` element is.
@_spi(Kinds) public enum ElType: NamedOption {
  /// A box that toggles.
  case checkbox
  /// One of the radios of its name, of which one is checked.
  case radio
}
