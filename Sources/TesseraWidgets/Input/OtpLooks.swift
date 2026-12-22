/// How a cell of a code in the `cells` look is drawn.
@_spi(Looks) public enum OtpCellLook: KindLook {
  /// A rounded ring of three rows.
  case rings
  /// A well of one row.
  case wells
}
