import Synchronization
import TesseraCore

// MARK: - The program's rows

/// The rows of a ``Table`` with the types of their values erased, as the table's node
/// remembers them.
///
/// The values are only read, hashed and compared, and only by the graph's passes, which run
/// one at a time.
struct TableValues: @unchecked Sendable {
  let count: Int
  /// What each row is known by, in order.
  let keys: () -> [ValueKey]
  private let rows: Any
  private let matches: (Any) -> Bool

  init<Row, ID: Hashable>(_ rows: [Row], id: @escaping (Row) -> ID) {
    count = rows.count
    keys = { rows.map { ValueKey(value: id($0)) } }
    self.rows = rows
    matches = { other in
      (other as? [Row]).map { Self.isSame(rows, $0) } ?? false
    }
  }

  private static func equals<Value: Equatable>(_ left: Value, _ right: Any) -> Bool {
    (right as? Value) == left
  }

  /// Whether two arrays are one array, or hold equal rows.
  private static func isSame<Row>(_ left: [Row], _ right: [Row]) -> Bool {
    guard left.count == right.count else {
      return false
    }
    let isOneArray = left.withUnsafeBufferPointer { left in
      right.withUnsafeBufferPointer { left.baseAddress == $0.baseAddress }
    }
    if isOneArray {
      return true
    }
    return ((left as Any) as? any Equatable).map { equals($0, right) } ?? false
  }

  func isSame(as other: Self) -> Bool {
    matches(other.rows)
  }
}

/// The rows of a program and how it fills them, made anew each time the program describes
/// the table. Two are equal when they are the same one.
final class TableContent: Equatable, @unchecked Sendable {
  let values: TableValues
  private let makeCell: (_ row: Int, _ column: Int) -> TableCell
  private let isOff: (_ row: Int) -> Bool

  init(
    values: TableValues, cell: @escaping (_ row: Int, _ column: Int) -> TableCell,
    isDisabled: @escaping (_ row: Int) -> Bool
  ) {
    self.values = values
    makeCell = cell
    isOff = isDisabled
  }

  static func == (left: TableContent, right: TableContent) -> Bool {
    left === right
  }

  /// The cell at a place, whose button answers to the place of its column.
  func cell(row: Int, column: Int) -> TableCell {
    makeCell(row, column).answering(to: TableProgram.cellAct(column))
  }

  func isDisabled(_ row: Int) -> Bool {
    isOff(row)
  }
}

/// The ids by which a table knows the rows of a program's own values, and how wide their
/// cells are.
///
/// It is built when the rows change and never by a key. Two are equal when they are the
/// same one.
final class TableData: Equatable, Sendable {
  let values: TableValues
  /// The id of each row, in order.
  let ids: [String]
  /// What each row is known by, in order.
  let keys: [ValueKey]
  let widths = TableWidths()
  /// What each value was last called.
  private let memory: [ValueKey: PickerName]
  private let places: [String: Int]

  /// The names of `values`, a row that `old` holds keeping the id it has there.
  init(_ values: TableValues, replacing old: TableData?) {
    self.values = values
    let keys = values.keys()
    if let old, old.keys == keys {
      self.keys = old.keys
      ids = old.ids
      memory = old.memory
      places = old.places
      return
    }
    let names = PickerNames(
      keys.map { key in
        let text = String(describing: key.value.base)
        return PickerIdentity(value: key, base: text, text: text)
      },
      keeping: old?.memory ?? [:])
    self.keys = keys
    ids = names.texts
    memory = names.memory
    places = Dictionary(zip(names.texts, names.texts.indices)) { first, _ in first }
  }

  static func == (left: TableData, right: TableData) -> Bool {
    left === right
  }

  func place(of id: String) -> Int? {
    places[id]
  }

  /// The place of the first row known by `key`.
  func place(of key: ValueKey) -> Int? {
    memory[key].flatMap { places[$0.text] }
  }
}

/// How wide the cells of each column are, kept so that a key measures only the rows in view.
final class TableWidths: Sendable {
  /// What a width depends on beside the cell.
  struct Terms: Equatable, Sendable {
    var charset: Charset
    var buttonStyle: ButtonStyle
    var looks: KindLooks
    var wording: Wording
    var columns: [TableControlColumn]
  }

  private struct Measured {
    var terms: Terms?
    /// The width of the cell in each row, by the place of the column.
    var columns: [Int: [Int]] = [:]
    var widest: [Int: Int] = [:]
  }

  private let measured = Mutex(Measured())

  /// The width of the widest cell of the column at `column`. The cells of `sight` are
  /// measured each time, and the others again when one of those is as wide no more.
  func widest(
    column: Int, count: Int, sight: Range<Int>, terms: Terms, measure: (Int) -> Int
  ) -> Int {
    measured.withLock { measured in
      if measured.terms != terms {
        measured = Measured(terms: terms)
      }
      if let widths = measured.columns[column], let widest = measured.widest[column],
        sight.allSatisfy({ measure($0) == widths[$0] })
      {
        return widest
      }
      let widths = (0..<count).map(measure)
      let widest = widths.max() ?? 0
      measured.columns[column] = widths
      measured.widest[column] = widest
      return widest
    }
  }
}

// MARK: - The program's side of a table

/// What a ``Table`` tells its ``TableControl`` of the program it is written in, which knows
/// a row by its value. A host, which knows a row by its id, has none.
struct TableProgram {
  /// What the program lets a person choose.
  enum Selection {
    case none
    /// One row: what the program has selected now.
    case one(ValueKey?)
    /// Any number of rows: the set the program holds.
    case many(TablePicks)
  }

  let content: TableContent
  let selection: Selection
  /// Whether the selection never changes, so that no key or click asks for another.
  var isConstant = false

  /// The value the program has selected, in a table that shows one selected row.
  var selected: ValueKey? {
    if case .one(let key) = selection { key } else { nil }
  }

  /// Tells the program of the row at a place that a person selected.
  var select: ((Int) -> Void)?
  /// Tells the program of the rows at these places that are picked now, and which of the
  /// values it holds have a row: it keeps the others.
  var change: ((_ rows: [Int], _ hasRow: (ValueKey) -> Bool) -> Void)?
  /// Tells the program that nothing is picked any more, with a row or without.
  var clear: (() -> Void)?
  /// Tells the program of the row at a place that a person activated.
  var activate: ((Int) -> Void)?
  /// Asks the program for a sort by the column at a place, and whether it is descending.
  var sort: ((_ column: Int, _ isDescending: Bool) -> Void)?
  /// Does what the button at a place of the selection bar does.
  var actions: [(() -> Void)?] = []

  /// What the button of a cell in the column at `place` is sent and answered as.
  static func cellAct(_ place: Int) -> ActionName {
    ActionName("button-\(place)")
  }

  /// What the button at `place` in the selection bar is sent and answered as.
  static func barAct(_ place: Int) -> ActionName {
    ActionName("bar-\(place)")
  }
}

/// The set of picks a program holds, with the type of its values erased.
struct TablePicks: Equatable, @unchecked Sendable {
  let count: Int
  /// What the picked rows are known by, in no order.
  let keys: () -> [ValueKey]
  private let picks: Any
  private let matches: (Any) -> Bool

  init(_ picks: Set<some Hashable>) {
    count = picks.count
    keys = { picks.map { ValueKey(value: $0) } }
    self.picks = picks
    matches = { Self.equals(picks, $0) }
  }

  private static func equals<Value: Equatable>(_ left: Value, _ right: Any) -> Bool {
    (right as? Value) == left
  }

  static func == (left: Self, right: Self) -> Bool {
    left.matches(right.picks)
  }
}

/// What the node of a table keeps of the program it is written in.
struct TableProgramState: Equatable, Sendable {
  var data: TableData?
  /// The set of picks when it was last read, and the ids of its rows in row order.
  var picks: TablePicks?
  var picked: [String] = []
  /// The id of the selected row, while a row has the selected value.
  var selected: String?
  /// The value whose row was last shown selected. While the program still selects it after
  /// its row left, the table owes the program the row that took its place.
  var shown: ValueKey?
}

extension TableState {
  /// Takes in the rows and the selection of `program`.
  mutating func take(_ program: TableProgram) {
    let old = self.program.data
    let data: TableData
    if let old, old.values.isSame(as: program.content.values) {
      data = old
    } else {
      data = TableData(program.content.values, replacing: old)
      self.program.data = data
    }
    switch program.selection {
    case .none:
      self.program.selected = nil
      self.program.picks = nil
      self.program.picked = []
    case .one(let key):
      self.program.selected = key.flatMap { data.place(of: $0) }.map { data.ids[$0] }
    case .many(let picks):
      if data !== old || self.program.picks != picks {
        self.program.picks = picks
        self.program.picked = Set(picks.keys().compactMap { data.place(of: $0) }).sorted()
          .map { data.ids[$0] }
      }
    }
  }
}

extension TableControl {
  /// The rows, by their ids and places.
  var source: TableRows {
    guard let content = program?.content else {
      return .sent(rows)
    }
    if let data = viewState.program.data, data.values.count == content.values.count {
      return .program(content, data)
    }
    return .program(content, TableData(content.values, replacing: viewState.program.data))
  }

  /// The id of the selected row.
  var selectedID: String? {
    program == nil ? selected : viewState.program.selected
  }

  /// The ids of the picked rows, as they are sent.
  var sentPicks: [String] {
    program == nil ? picked : viewState.program.picked
  }

  /// Whether a person moves a cursor of the table's own, which the program does not read:
  /// where rows are picked or activated and none is selected.
  var keepsCursor: Bool {
    !isInert && !isSelectable && (isMulti || program?.activate != nil)
  }

  /// Whether a person can select, pick or activate a row.
  var choosesRows: Bool {
    !isInert && (isSelectable || isMulti || keepsCursor)
  }

  /// How many are picked: of a program's, all it holds, also those that have no row now.
  var pickedCount: Int {
    guard let program else {
      return pickedIDs.count
    }
    return if case .many(let picks) = program.selection { picks.count } else { 0 }
  }

  /// Whether the selection bar can clear the picks.
  var clears: Bool { program == nil || choosesRows }

  /// Whether the program's selection never changes.
  private var isInert: Bool { program?.isConstant ?? false }

  /// Whether the keys reach the heads, to sort by one. A host is sent no such move.
  var sortsHeads: Bool {
    program != nil && columns.contains(where: \.sortable)
      && columns.contains { $0.head != nil }
  }

  /// Whether the table keeps cells on its left for the bar of a current row or head.
  var hasBar: Bool {
    isSelectable || selectedID != nil || keepsCursor || sortsHeads
  }

  /// The head the keys go to first: the sorted column's, or the first that sorts.
  var firstHead: String? {
    guard sortsHeads else {
      return nil
    }
    let sortable = columns.filter(\.sortable).map(\.id)
    return sort.map(\.column).flatMap { sortable.contains($0) ? $0 : nil }
      ?? sortable.first
  }

  /// The choice of the row that takes the place of the selected one, sent once when that
  /// one leaves the rows and the program still selects it: the row that was after it, or
  /// else the one before.
  package var owedEvent: DescribedEvent? {
    guard let program, choosesRows, let selected = program.selected,
      selected == viewState.program.shown, viewState.cursor == nil,
      let gap = viewState.gap(in: self)
    else {
      return nil
    }
    let rows = source
    let heir =
      (gap..<max(rows.count, gap)).first { rows.isEnabled($0) }
      ?? (0..<gap).last { rows.isEnabled($0) }
    return heir.map { TableEvent.select(rows.id(at: $0)).described }
  }

  /// The buttons of the selection bar as they show in `state`: a program's without the keys
  /// that press a button in the cursor's row, which has them first.
  func bar(in state: TableState) -> [TableControlButton] {
    guard program != nil, pickedCount > 0 else {
      return bar
    }
    let shown = bar.flatMap(TableKeys.patterns)
    guard !shown.isEmpty else {
      return bar
    }
    let taken = keyedRowButtons(in: state) { button in
      !button.disabled && TableKeys.patterns(button).contains(where: shown.contains)
    }
    .flatMap { TableKeys.patterns($0.button) }
    guard !taken.isEmpty else {
      return bar
    }
    return bar.map { button in
      var button = button
      if TableKeys.patterns(button).contains(where: taken.contains) {
        button.keys = []
      }
      return button
    }
  }

  /// The buttons in the cursor's row that `isWanted` is true for and whose keys the table
  /// binds in `state`, each with the id of its column: while the keys are on the rows, those
  /// drawn at least in part on screen, and all before the first layout.
  func keyedRowButtons(
    in state: TableState, where isWanted: (TableControlButton) -> Bool
  ) -> [(column: String, button: TableControlButton)] {
    guard let row = enabledRow(state.cursor) else {
      return []
    }
    let rows = source
    var buttons: [(column: String, button: TableControlButton)] = []
    for (place, column) in columns.enumerated() {
      if case .button(let button)? = rows.cell(row, place, column)?.content,
        isWanted(button)
      {
        buttons.append((column.id, button))
      }
    }
    guard !buttons.isEmpty, !choosesRows || keyedHead(in: state) == nil else {
      return []
    }
    guard let laidOut else {
      return buttons
    }
    // The bar as the program wrote it, since its keys depend on what this answers.
    let shown = TableDrawing(self, state: state, isFocused: true, barAsWritten: true)
      .shownColumns(
        size: laidOut.size, visible: laidOut.visible.columnRange, in: laidOut.environment)
    return buttons.filter { shown.contains($0.column) }
  }

  /// The head the keys want in `state`, `nil` while they are on the rows. They want a head
  /// from the start where the rows have nothing for them to do. It may not show:
  /// ``keyedHead(in:)`` is the one they are on.
  func wantedHead(in state: TableState) -> String? {
    guard sortsHeads else {
      return nil
    }
    if let head = state.head, columns.contains(where: { $0.id == head && $0.sortable }) {
      return head
    }
    let rowsTakeKeys = !source.isEmpty && (choosesRows || state.overflows)
    return rowsTakeKeys ? nil : firstHead
  }

  /// The heads the keys reach at the width the table was last laid out at, left to right,
  /// each with its cells; without them before the first layout.
  func reachedHeads(in state: TableState) -> [(id: String, columns: Range<Int>?)] {
    guard sortsHeads else {
      return []
    }
    guard let laidOut else {
      return columns.filter(\.sortable).map { ($0.id, nil) }
    }
    // The bar as the program wrote it, since its keys depend on what this answers.
    return TableDrawing(self, state: state, isFocused: true, barAsWritten: true)
      .sortableHeads(size: laidOut.size, in: laidOut.environment)
      .map { ($0.id, $0.columns) }
  }

  /// The head the keys are on in `state`, which draws as current: of those that show, the
  /// one nearest to the one they want.
  func keyedHead(in state: TableState) -> (id: String, columns: Range<Int>?)? {
    guard let wanted = wantedHead(in: state) else {
      return nil
    }
    let heads = reachedHeads(in: state)
    let head = columns.nearest(to: wanted, of: heads.map(\.id))
    return heads.first { $0.id == head }
  }

  /// The sort a person asks for on the head of `column`: the other direction when the
  /// column is sorted, else ascending.
  func nextSort(by column: String) -> TableControlSort {
    let isAscending = sort?.column == column && sort?.direction == .ascending
    return TableControlSort(column, isAscending ? .descending : .ascending)
  }

  /// The cell of the row whose id is `row` in the column whose id is `column`.
  func cell(_ row: String, _ column: String) -> TableCell? {
    let rows = source
    guard let index = rows.index(of: row),
      let place = columns.firstIndex(where: { $0.id == column })
    else {
      return nil
    }
    return rows.cell(index, place, columns[place])
  }

  /// Does what `report` asks of the program.
  func tell(_ program: TableProgram, _ report: TableReport) {
    let rows = source
    switch report {
    case .action(let act, let ids):
      if let place = bar.firstIndex(where: { $0.action == act }) {
        program.actions[place]?()
      } else if let row = rows.index(of: ids.first),
        let column = columns.indices.first(where: { TableProgram.cellAct($0) == act })
      {
        program.content.cell(row: row, column: column).press?()
      }
    case .activate(let id):
      if let row = rows.index(of: id) {
        program.activate?(row)
      }
    case .change(let ids):
      program.change?(ids.compactMap { rows.index(of: $0) }) { key in
        if case .program(_, let data) = rows { data.place(of: key) != nil } else { false }
      }
    case .clear:
      program.clear?()
    case .select(let id):
      if let row = rows.index(of: id) {
        program.select?(row)
      }
    case .sort(let sort):
      if let column = columns.firstIndex(where: { $0.id == sort.column }) {
        program.sort?(column, sort.direction == .descending)
      }
    }
  }
}

extension [TableControlColumn] {
  /// The one of `heads` nearest to the column `wanted`, which may not show.
  func nearest(to wanted: String?, of heads: [String]) -> String? {
    guard let wanted, let place = firstIndex(where: { $0.id == wanted }) else {
      return nil
    }
    return indices.filter { heads.contains(self[$0].id) }
      .min { abs($0 - place) < abs($1 - place) }
      .map { self[$0].id }
  }
}

// MARK: - Rows of either kind

/// The rows of a table: those a host sent, or those of a program, whose cells are made when
/// they are looked at.
enum TableRows: Equatable, Sendable {
  case program(TableContent, TableData)
  case sent([TableControlRow])

  var count: Int {
    switch self {
    case .program(_, let data): data.ids.count
    case .sent(let rows): rows.count
    }
  }

  var isEmpty: Bool {
    switch self {
    case .program(_, let data): data.ids.isEmpty
    case .sent(let rows): rows.isEmpty
    }
  }

  func id(at index: Int) -> String {
    switch self {
    case .program(_, let data): data.ids[index]
    case .sent(let rows): rows[index].id
    }
  }

  func index(of id: String?) -> Int? {
    guard let id else {
      return nil
    }
    switch self {
    case .program(_, let data): return data.place(of: id)
    case .sent(let rows): return rows.firstIndex { $0.id == id }
    }
  }

  /// Whether the row at `index` takes events.
  func isEnabled(_ index: Int) -> Bool {
    switch self {
    case .program(let content, _): !content.isDisabled(index)
    case .sent(let rows): rows[index].disabled == nil
    }
  }

  /// The cell of the row at `index` in `column`, which is at `place`.
  func cell(_ index: Int, _ place: Int, _ column: TableControlColumn) -> TableCell? {
    switch self {
    case .program(let content, _): content.cell(row: index, column: place)
    case .sent(let rows): rows[index].cells[column.id]
    }
  }

  /// Every row with its cells, as a surface that draws the table itself is sent them.
  func all(_ columns: [TableControlColumn]) -> [TableControlRow] {
    switch self {
    case .sent(let rows):
      return rows
    case .program(let content, let data):
      return data.ids.indices.map { index in
        TableControlRow(
          data.ids[index],
          cellPairs: columns.indices.map {
            (columns[$0].id, content.cell(row: index, column: $0))
          }
        )
        .disabled(content.isDisabled(index))
      }
    }
  }
}
