/// A named space between the views of a stack, or the length of a ``Spacer``.
///
/// A row of cells is about twice as tall as a column is wide, so a name takes fewer rows
/// down a column than columns along a row:
///
/// | Name | Columns | Rows |
/// | --- | --- | --- |
/// | ``none`` | 0 | 0 |
/// | ``xs`` | 1 | 0 |
/// | ``sm`` | 2 | 1 |
/// | ``md`` | 3 | 1 |
/// | ``lg`` | 4 | 2 |
public enum Spacing: CaseIterable, Hashable, Sendable {
  /// Large: four columns, or two rows.
  case lg
  /// Medium: three columns, or one row.
  case md
  /// No space.
  case none
  /// Small: two columns, or one row.
  case sm
  /// Extra small: one column, or no row.
  case xs
}

extension Spacing {
  /// The cells this named space is along `axis`, the gap `HStack` and `VStack` put
  /// between their children.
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
