import TesseraCore

/// Rows of cells under column headers: rows that can be picked, sorted and acted on
/// (`table`).
///
/// The table keeps no selection, picks or sort of its own: the program states them
/// (`selected`, `picked`, `sort`).
@_spi(Kinds) public struct Table: KindView {
  package static var role: String { "table" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("columns", \.columns),
      KindProp("rows", \.rows),
      KindProp("selectable", \.isSelectable),
      KindProp("selected", \.selected),
      KindProp("empty", \.empty),
      KindProp("sort", \.sort),
      KindProp("multi", \.isMulti),
      KindProp("picked", \.picked),
      KindProp("variant", \.variant),
      KindProp("bar", \.bar),
      KindProp("hint", \.hint),
    ]
  }

  /// The columns, left to right.
  public var columns: [TableColumn]
  /// The rows, top to bottom.
  public var rows: [TableRow]
  /// Whether rows take clicks.
  public var isSelectable = false
  /// The id of the row drawn selected.
  public var selected: String?
  /// The muted text shown when there are no rows.
  public var empty: Spans?
  /// The column the rows are sorted by.
  public var sort: TableSort?
  /// Whether rows are picked several at a time.
  public var isMulti = false
  /// The ids of the picked rows.
  public var picked: [String] = []
  /// How picks and the sort look.
  public var variant: TableVariant?
  /// The buttons of the selection bar, left to right.
  public var bar: [TableButton] = []
  /// The muted text after the count in the selection bar.
  public var hint: Spans?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A table of `rows`, top to bottom, under `columns`, left to right. The header row
  /// exists only when some column has a head.
  public init(columns: [TableColumn], rows: [TableRow]) {
    self.columns = columns
    self.rows = rows
  }

  /// This table whose rows take clicks when `selectable` is true.
  public func selectable(_ selectable: Bool = true) -> Self {
    setting(\.isSelectable, selectable)
  }

  /// This table with the row whose id is `id` drawn selected.
  public func selected(_ id: String?) -> Self {
    setting(\.selected, id)
  }

  /// This table with `text` shown, muted and centered, when it has no rows.
  public func empty(_ text: some SpansConvertible) -> Self {
    setting(\.empty, text.spans)
  }

  /// This table sorted by `sort`, the column's header drawn with its arrow.
  public func sort(_ sort: TableSort?) -> Self {
    setting(\.sort, sort)
  }

  /// This table whose rows are picked several at a time when `multi` is true.
  public func multi(_ multi: Bool = true) -> Self {
    setting(\.isMulti, multi)
  }

  /// This table with the rows whose ids are `ids` picked.
  public func picked(_ ids: [String]) -> Self {
    setting(\.picked, ids)
  }

  /// This table's look of picks and sort.
  public func variant(_ variant: TableVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This table with `buttons` in its selection bar, left to right.
  public func bar(_ buttons: [TableButton]) -> Self {
    setting(\.bar, buttons)
  }

  /// This table with `hint` after the count in its selection bar, muted.
  public func hint(_ hint: some SpansConvertible) -> Self {
    setting(\.hint, hint.spans)
  }
}
