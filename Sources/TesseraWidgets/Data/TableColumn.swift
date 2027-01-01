import TesseraCore

/// A column of a ``Table``: its title, and what it shows of each row.
///
/// ```swift
/// Table(animals) {
///   TableColumn("Animal", value: \.name).grow()
///   TableColumn("Mood") { .badge($0.mood, tone: .success) }
///   TableColumn("Weight") { "\($0.weight) kg" }.trailing().priority(-1)
/// }
/// ```
///
/// A column is as wide as its widest cell. While the table is too narrow for all of them,
/// whole columns go, those of the smallest ``priority(_:)`` first and, among equals, from the
/// right. When no more can go, the columns that ``grow(_:)`` cut their cells, down to 24
/// cells wide. In a table wider than its columns, those share what is left.
public struct TableColumn<Row> {
  /// How the column is drawn and sent, but for its id.
  private(set) var look: TableControlColumn
  /// What the column shows of a row.
  let cell: (Row) -> TableCell
  /// What the program calls a sort by the column.
  private(set) var sortKey: AnyHashable?

  /// A column titled `title` that shows the text `value` of each row.
  ///
  /// A table whose columns all have an empty title draws no header.
  public init(_ title: some SpansConvertible, value: KeyPath<Row, String>) {
    self.init(title) { TableCell($0[keyPath: value]) }
  }

  /// A column titled `title` that shows the cell `cell` makes of each row.
  ///
  /// The table makes the cells of a row while the row is in sight, and those of every row
  /// when the rows change, to learn how wide the column is.
  public init(_ title: some SpansConvertible, cell: @escaping (_ row: Row) -> TableCell) {
    let head = title.spans
    look = TableControlColumn("", head: head.labelText == nil ? nil : head)
    self.cell = cell
  }

  /// This column taking `share` of the width the table has left over, in proportion to the
  /// shares of the other columns.
  public func grow(_ share: Double = 1) -> Self {
    changing { $0.look.grow = share }
  }

  /// This column with its title and cells at its trailing edge, as suits numbers, or at its
  /// leading edge when `trailing` is `false`.
  public func trailing(_ trailing: Bool = true) -> Self {
    changing { $0.look.alignment = trailing ? .trailing : .leading }
  }

  /// This column cutting a cell it is too narrow for where `mode` says, at its end when
  /// nothing does.
  public func truncationMode(_ mode: TruncationMode) -> Self {
    changing { $0.look.truncation = mode }
  }

  /// This column staying longer in a narrow table the higher `priority` is. It is 0 when
  /// nothing sets it.
  public func priority(_ priority: Int) -> Self {
    changing { $0.look.priority = priority }
  }

  /// This column sorted by from its title, as `key` in the binding of
  /// ``Table/sortOrder(_:)``. In a table without that binding the title is only read.
  public func sortable(by key: some Hashable) -> Self {
    changing { $0.sortKey = AnyHashable(key) }
  }

  private func changing(_ change: (inout Self) -> Void) -> Self {
    var copy = self
    change(&copy)
    return copy
  }
}

/// Which column a ``Table`` is sorted by, and in which direction.
///
/// ```swift
/// enum Trait { case name, weight }
///
/// @State var sort: TableSort<Trait>? = TableSort(.weight, order: .reverse)
/// ```
public struct TableSort<Key: Hashable>: Hashable {
  /// What the program calls the column, as in ``TableColumn/sortable(by:)``.
  public var key: Key
  /// The direction.
  public var order: TableSortOrder

  /// A sort by the column `key` names, in `order`.
  public init(_ key: Key, order: TableSortOrder = .forward) {
    self.key = key
    self.order = order
  }
}

extension TableSort: Sendable where Key: Sendable {}

/// The direction of a ``TableSort``.
public enum TableSortOrder: Hashable, Sendable {
  /// The smallest first, with an arrow up.
  case forward
  /// The largest first, with an arrow down.
  case reverse
}
