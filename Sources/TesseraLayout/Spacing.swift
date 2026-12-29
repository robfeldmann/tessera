/// The space between a row's, a column's, or a scroll box's children, or a spacer's size.
@_spi(Kinds) public enum Spacing: CaseIterable, Hashable, Sendable {
  /// Large.
  case lg
  /// Medium.
  case md
  /// None.
  case none
  /// Small.
  case sm
  /// Extra small.
  case xs
}

extension Spacing {
  /// The cells this named space is along `axis`, the gap `HStack` and `VStack` put
  /// between their children.
  ///
  /// A row of cells is about twice as tall as a column is wide, and a blank row is a heavy
  /// separator, so a space takes fewer rows than columns:
  ///
  /// |Name|Columns|Rows|
  /// |---|---|---|
  /// |`none`|0|0|
  /// |`xs`|1|0|
  /// |`sm`|2|1|
  /// |`md`|3|1|
  /// |`lg`|4|2|
  ///
  /// Along a row the five sizes are five distinct gaps, which a conversion from the
  /// reference's pixels (0, 2, 6, 10 and 16 over a cell 8 wide) would not give: it would
  /// round `xs` to nothing. Along a column `none` and `xs` leave no blank row, so lines
  /// that belong together stay together; `sm` and `md` leave one; and `lg` leaves two.
  package func cells(along axis: Axis) -> Int {
    let columns =
      switch self {
      case .none: 0
      case .xs: 1
      case .sm: 2
      case .md: 3
      case .lg: 4
      }
    switch axis {
    case .horizontal: return columns
    case .vertical: return columns / 2
    }
  }
}
