import TesseraCore

/// Rows of cells in columns under a header, of which a person selects one or picks several.
///
/// ```swift
/// Table(animals, selection: $selected) {
///   TableColumn("Animal", value: \.name).grow()
///   TableColumn("Mood") { .badge($0.mood, tone: .success) }
///   TableColumn("Weight") { "\($0.weight) kg" }.trailing()
/// }
/// ```
///
/// Each element of the data is a row, and each ``TableColumn`` says which ``TableCell`` it
/// shows of it. Rows are known by their ids; no two should have the same one.
///
/// A table is as wide as its room and as high as its rows, and scrolls them under its header
/// when they do not fit. It redraws as quickly over ten thousand rows as over ten while the
/// data stays the same array. Keep that array and make it anew when the rows change, rather
/// than on every frame.
///
/// ### Selection
///
/// The binding a table is given says what a person can do with the rows.
///
/// - The id of one row: a click or the up and down arrows select a row, the page keys one a
///   screenful away, Home and End the first and the last. Focus that arrives while nothing
///   is selected selects the first row. When the selected row goes, the table selects the
///   one after it, or the one before it when it was the last.
/// - A set of ids: the same keys move a cursor, and Space or a click picks its row or lets go
///   of it. A click with Shift picks every row from the one picked last. While rows are
///   picked, a bar under the rows says how many and holds the buttons of
///   ``selectionBar(hint:_:)``, and Escape or its Clear lets go of them all.
/// - None: the rows are read, and the keys scroll them. With ``onActivate(_:)`` they move a
///   cursor.
///
/// The program owns the selection. A table given a plain value selects another row when the
/// program answers ``onSelect(_:)`` with it. A table over a constant binding shows its
/// choice, and a person cannot change it.
///
/// ### Sorting
///
/// ``sortOrder(_:)`` lets a person ask for another order by a click on a title, or from the
/// keyboard: Up from the first row goes to the titles, Left and Right move along those that
/// sort, Enter sorts, and Down goes back to the rows. The program puts the rows in the order.
///
/// `disabled(_:)` around the table stops its focus, keys and clicks.
public struct Table<Row, ID: Hashable>: View {
  private let rows: [Row]
  private let id: (Row) -> ID
  private let selection: Selection
  private let columns: [TableColumn<Row>]
  private var sort: Sort?
  private var buttons: [Button] = []
  private var hint: Spans?
  private var emptyText: Spans?
  private var isRowDisabled: ((Row) -> Bool)?
  private var selectAction: ((ID) -> Void)?
  private var activateAction: ((ID) -> Void)?

  public var body: some View {
    var control = TableControl(columns: controlColumns, rows: [])
    control.program = program
    control.isSelectable = selection.isOne
    control.isMulti = selection.isMany
    control.empty = emptyText
    control.hint = hint
    control.bar = buttons.indices.map {
      TableControlButton(buttons[$0], act: TableProgram.barAct($0))
    }
    if let sort, let key = sort.key,
      let place = columns.firstIndex(where: { $0.sortKey == key })
    {
      control.sort = TableControlSort(
        String(place), sort.isDescending ? .descending : .ascending)
    }
    return control
  }

  private var controlColumns: [TableControlColumn] {
    columns.indices.map { place in
      var column = columns[place].look
      column.id = String(place)
      column.sortable =
        sort.flatMap { sort in columns[place].sortKey.map(sort.takes) } ?? false
      return column
    }
  }

  private var program: TableProgram {
    let (rows, id, columns, sort) = (rows, id, columns, sort)
    let (isRowDisabled, selectAction) = (isRowDisabled, selectAction)
    var program = TableProgram(
      content: TableContent(
        values: TableValues(rows, id: id),
        cell: { columns[$1].cell(rows[$0]) },
        isDisabled: { isRowDisabled?(rows[$0]) ?? false }),
      selection: selection.erased)
    program.isConstant = selection.isConstant
    switch selection {
    case .none: break
    case .one(_, let write, _):
      program.select = {
        let id = id(rows[$0])
        write?(id)
        selectAction?(id)
      }
    case .many(let binding):
      program.change = { places, hasRow in
        let absent = binding.wrappedValue.filter { !hasRow(ValueKey(value: $0)) }
        binding.wrappedValue = absent.union(places.map { id(rows[$0]) })
      }
      program.clear = { binding.wrappedValue = [] }
    }
    program.activate = activateAction.map { action in { action(id(rows[$0])) } }
    program.sort = { place, isDescending in
      if let key = columns[place].sortKey {
        sort?.write(key, isDescending)
      }
    }
    program.actions = buttons.map(\.action)
    return program
  }

  private init(
    _ data: some RandomAccessCollection<Row>, id: @escaping (Row) -> ID,
    selection: Selection, columns: [TableColumn<Row>]
  ) {
    rows = Array(data)
    self.id = id
    self.selection = selection
    self.columns = columns
  }

  /// A table of `data` whose rows are read, each known by its `id`.
  public init(
    _ data: some RandomAccessCollection<Row>, id: KeyPath<Row, ID>,
    @ColumnBuilder<TableColumn<Row>> columns: () -> [TableColumn<Row>]
  ) {
    self.init(data, id: { $0[keyPath: id] }, selection: .none, columns: columns())
  }

  /// A table of `data`, each row known by its `id`, with the row of `selection` selected.
  /// Another row is selected when the program answers ``onSelect(_:)`` with it.
  public init(
    _ data: some RandomAccessCollection<Row>, id: KeyPath<Row, ID>, selection: ID?,
    @ColumnBuilder<TableColumn<Row>> columns: () -> [TableColumn<Row>]
  ) {
    self.init(
      data, id: { $0[keyPath: id] }, selection: .one(selection, nil, isConstant: false),
      columns: columns())
  }

  /// A table of `data`, each row known by its `id`, with the row of `selection` selected.
  /// The id of the row a person selects is written to it.
  public init(
    _ data: some RandomAccessCollection<Row>, id: KeyPath<Row, ID>,
    selection: Binding<ID>,
    @ColumnBuilder<TableColumn<Row>> columns: () -> [TableColumn<Row>]
  ) {
    self.init(
      data, id: { $0[keyPath: id] }, selection: Selection(selection), columns: columns())
  }

  /// A table of `data`, each row known by its `id`, with the row of `selection` selected, and
  /// none while it is `nil`. The id of the row a person selects is written to it.
  public init(
    _ data: some RandomAccessCollection<Row>, id: KeyPath<Row, ID>,
    selection: Binding<ID?>,
    @ColumnBuilder<TableColumn<Row>> columns: () -> [TableColumn<Row>]
  ) {
    self.init(
      data, id: { $0[keyPath: id] }, selection: Selection(selection), columns: columns())
  }

  /// A table of `data`, each row known by its `id`, with the rows of `selection` picked. The
  /// ids of the rows a person picks are written to it, and an id that has no row stays in it.
  public init(
    _ data: some RandomAccessCollection<Row>, id: KeyPath<Row, ID>,
    selection: Binding<Set<ID>>,
    @ColumnBuilder<TableColumn<Row>> columns: () -> [TableColumn<Row>]
  ) {
    self.init(
      data, id: { $0[keyPath: id] }, selection: .many(selection), columns: columns())
  }

  // MARK: What it shows

  /// This table with the sort of `order`, an arrow at the title of its column.
  ///
  /// ```swift
  /// var order: TableSort<Trait>? { didSet { sortRows() } }
  ///
  /// Table(rows, selection: $selected) {
  ///   TableColumn("Animal", value: \.name).grow().sortable(by: Trait.name)
  ///   TableColumn("Weight") { "\($0.weight) kg" }.trailing().sortable(by: Trait.weight)
  /// }
  /// .sortOrder($order)
  /// ```
  ///
  /// A person asks for a sort by a column that is ``TableColumn/sortable(by:)`` a key of this
  /// type, forward at first and in the other direction when the table is sorted by it. It is
  /// written to `order`; the table never moves a row, so put the rows in that order. Over a
  /// constant binding the arrow shows and the titles are only read.
  public func sortOrder<Key: Hashable>(_ order: Binding<TableSort<Key>?>) -> Self {
    setting(\.sort, Sort(order))
  }

  /// This table with the buttons of `content` in the bar that shows under its rows while some
  /// are picked, and `hint` after the number of them.
  ///
  /// ```swift
  /// Table(animals, selection: $picked) {
  ///   TableColumn("Animal", value: \.name)
  /// }
  /// .selectionBar {
  ///   Button("Feed") { feed(picked) }.keyboardShortcut("f")
  /// }
  /// ```
  ///
  /// The key a button shows presses it while the table has the focus and the set is not
  /// empty, unless a button in the current row has the same key: then this one shows none.
  /// The bar counts all the ids in the set, also those that have no row now, so take the ids
  /// of rows you delete out of it.
  public func selectionBar(
    hint: (any SpansConvertible)? = nil, @ViewBuilder _ content: () -> some ButtonContent
  ) -> Self {
    setting(\.buttons, content()._attachedButtons().buttons.compactMap(\.own)).setting(
      \.hint, hint?.spans)
  }

  /// This table showing `text` under its header while it has no rows.
  public func empty(_ text: some SpansConvertible) -> Self {
    setting(\.emptyText, text.spans)
  }

  /// This table with the rows that `isDisabled` is true for dimmed, their buttons too. The
  /// keys pass by them, and a click does nothing.
  public func rowDisabled(_ isDisabled: @escaping (_ row: Row) -> Bool) -> Self {
    setting(\.isRowDisabled, isDisabled)
  }

  // MARK: What a person does

  /// This table doing `perform` with the id of the row that a key or a click selects, that
  /// focus arriving selects, or that takes the place of one that went, after it is written to
  /// the binding. The row already selected is not reported again. A table of picks selects
  /// none.
  public func onSelect(_ perform: @escaping (_ id: ID) -> Void) -> Self {
    setting(\.selectAction, perform)
  }

  /// This table doing `perform` with the id of the row that Enter or a double click
  /// activates, or a single click under ``RowActivation/firstPress``. A row that is not
  /// selected is selected first, so ``onSelect(_:)`` hears it before `perform` does.
  public func onActivate(_ perform: @escaping (_ id: ID) -> Void) -> Self {
    setting(\.activateAction, perform)
  }

  private func setting<Setting>(
    _ keyPath: WritableKeyPath<Self, Setting>, _ value: Setting
  ) -> Self {
    var copy = self
    copy[keyPath: keyPath] = value
    return copy
  }
}

extension Table {
  /// The selection as the program gave it.
  private enum Selection {
    case many(Binding<Set<ID>>)
    case none
    case one(ID?, ((ID) -> Void)?, isConstant: Bool)

    var isOne: Bool {
      if case .one = self { true } else { false }
    }

    var isMany: Bool {
      if case .many = self { true } else { false }
    }

    var isConstant: Bool {
      switch self {
      case .many(let binding): binding.isConstant
      case .none: false
      case .one(_, _, let isConstant): isConstant
      }
    }

    var erased: TableProgram.Selection {
      switch self {
      case .many(let binding): .many(TablePicks(binding.wrappedValue))
      case .none: .none
      case .one(let id, _, _): .one(id.map { ValueKey(value: $0) })
      }
    }

    init(_ binding: Binding<ID>) {
      self = .one(
        binding.wrappedValue, { binding.wrappedValue = $0 },
        isConstant: binding.isConstant)
    }

    init(_ binding: Binding<ID?>) {
      self = .one(
        binding.wrappedValue, { binding.wrappedValue = $0 },
        isConstant: binding.isConstant)
    }
  }

  /// The sort as the program gave it, with the type of its keys erased.
  private struct Sort {
    let key: AnyHashable?
    let isDescending: Bool
    /// Whether a person can sort by the column of a key.
    let takes: (AnyHashable) -> Bool
    let write: (AnyHashable, _ isDescending: Bool) -> Void

    init<Key: Hashable>(_ order: Binding<TableSort<Key>?>) {
      let sort = order.wrappedValue
      key = sort.map { AnyHashable($0.key) }
      isDescending = sort?.order == .reverse
      takes = { !order.isConstant && $0.base is Key }
      write = { key, isDescending in
        if let key = key.base as? Key {
          order.wrappedValue = TableSort(key, order: isDescending ? .reverse : .forward)
        }
      }
    }
  }
}

extension Table where Row: Identifiable, ID == Row.ID {
  /// A table of `data` whose rows are read.
  public init(
    _ data: some RandomAccessCollection<Row>,
    @ColumnBuilder<TableColumn<Row>> columns: () -> [TableColumn<Row>]
  ) {
    self.init(data, id: \.id, columns: columns)
  }

  /// A table of `data` with the row of `selection` selected. Another row is selected when the
  /// program answers ``onSelect(_:)`` with it.
  public init(
    _ data: some RandomAccessCollection<Row>, selection: ID?,
    @ColumnBuilder<TableColumn<Row>> columns: () -> [TableColumn<Row>]
  ) {
    self.init(data, id: \.id, selection: selection, columns: columns)
  }

  /// A table of `data` with the row of `selection` selected. The id of the row a person
  /// selects is written to it.
  public init(
    _ data: some RandomAccessCollection<Row>, selection: Binding<ID>,
    @ColumnBuilder<TableColumn<Row>> columns: () -> [TableColumn<Row>]
  ) {
    self.init(data, id: \.id, selection: selection, columns: columns)
  }

  /// A table of `data` with the row of `selection` selected, and none while it is `nil`. The
  /// id of the row a person selects is written to it.
  public init(
    _ data: some RandomAccessCollection<Row>, selection: Binding<ID?>,
    @ColumnBuilder<TableColumn<Row>> columns: () -> [TableColumn<Row>]
  ) {
    self.init(data, id: \.id, selection: selection, columns: columns)
  }

  /// A table of `data` with the rows of `selection` picked. The ids of the rows a person picks
  /// are written to it, and an id that has no row stays in it.
  public init(
    _ data: some RandomAccessCollection<Row>, selection: Binding<Set<ID>>,
    @ColumnBuilder<TableColumn<Row>> columns: () -> [TableColumn<Row>]
  ) {
    self.init(data, id: \.id, selection: selection, columns: columns)
  }
}
