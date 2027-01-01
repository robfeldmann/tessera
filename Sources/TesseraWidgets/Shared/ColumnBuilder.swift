/// Collects the columns written in the braces of a view that has some, such as a ``SearchPanel``.
@resultBuilder
public enum ColumnBuilder<Column> {
  /// Takes one column.
  public static func buildExpression(_ column: Column) -> [Column] {
    [column]
  }

  /// Puts the columns of a block in the order they are written.
  public static func buildBlock(_ columns: [Column]...) -> [Column] {
    columns.flatMap(\.self)
  }

  // swiftlint:disable discouraged_optional_collection
  /// Takes the columns of an `if`, or none when its condition is false.
  public static func buildOptional(_ columns: [Column]?) -> [Column] {
    // swiftlint:enable discouraged_optional_collection
    columns ?? []
  }

  /// Takes the columns of an `if` that has an `else`.
  public static func buildEither(first columns: [Column]) -> [Column] {
    columns
  }

  /// Takes the columns of an `else`.
  public static func buildEither(second columns: [Column]) -> [Column] {
    columns
  }

  /// Takes the columns of each round of a `for`.
  public static func buildArray(_ columns: [[Column]]) -> [Column] {
    columns.flatMap(\.self)
  }
}
