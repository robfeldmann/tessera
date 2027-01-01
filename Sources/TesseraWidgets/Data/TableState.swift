@_spi(Kinds) import TesseraCore
import TesseraTerminalInput

// MARK: - Rows

extension TableControl {
  /// The ids of the rows that show picked, in row order.
  var pickedIDs: [String] {
    guard isMulti else {
      return []
    }
    return program == nil ? ordered(picked) : viewState.program.picked
  }

  /// Where the row whose id is `id` is, when a reader can act on it.
  func enabledRow(_ id: String?) -> Int? {
    source.index(of: id).flatMap { source.isEnabled($0) ? $0 : nil }
  }

  /// `ids` that name a row, in row order.
  func ordered(_ ids: [String]) -> [String] {
    let rows = source
    if case .sent(let rows) = rows {
      let wanted = Set(ids)
      return rows.map(\.id).filter(wanted.contains)
    }
    return Set(ids.compactMap { rows.index(of: $0) }).sorted().map { rows.id(at: $0) }
  }

  /// The id of the row a move goes to from the cursor of `state`, or from where it was
  /// when its row left the table.
  func start(of move: TableMove, from state: TableState) -> String? {
    let rows = source
    let place = rows.index(of: state.cursor)
    let gap = place == nil ? state.gap(in: self) : nil
    let target: Int?
    switch move {
    case .next: target = enabled(from: place.map { $0 + 1 } ?? gap ?? 0)
    case .previous: target = enabled(before: place ?? gap ?? rows.count)
    case .first: target = enabled(from: 0)
    case .last: target = enabled(before: rows.count)
    }
    return target.map { rows.id(at: $0) }
  }

  /// The first row at or after `place` that takes events.
  fileprivate func enabled(from place: Int) -> Int? {
    let rows = source
    return (place..<rows.count).first { rows.isEnabled($0) }
  }

  /// The last row before `place` that takes events.
  fileprivate func enabled(before place: Int) -> Int? {
    let rows = source
    return (0..<place).last { rows.isEnabled($0) }
  }
}

/// What the later presses of a multiple click do nothing to.
enum TableRest: Equatable, Sendable {
  /// The selection bar, which an earlier press opened under the pointer.
  case bar
  /// The whole table: an earlier press acted on a row, and another may be in its place.
  case everywhere
}

/// Where a key moves the cursor.
enum TableMove: Equatable, Sendable {
  case first
  case last
  case next
  case previous
}

// MARK: - State

/// What a table keeps for itself: the cursor of a table that is picked from and not
/// selectable, the row picked last, and how far its rows are scrolled.
package struct TableState: Equatable, Sendable {
  /// The id of the row the cursor is on.
  var cursor: String?
  /// Where the row the cursor was last on is, which says where the cursor was once that row
  /// leaves the table.
  var last: TablePlace?
  /// The id of the row picked or unpicked last, where a range from a shift-click starts.
  var anchor: String?
  /// How far the rows are scrolled: the index of the first row in view.
  var scroll = ListScroll()
  /// The cursor the rows last scrolled to show, so the rows scroll to the cursor when it
  /// moves and not at every update.
  var shown: String?
  /// Whether the wheel moved the rows last, so a frame that shrinks or a bar that appears
  /// leaves the cursor where the reader scrolled it from; anything else that moves the rows
  /// shows the cursor.
  var wheeled = false
  /// Whether some row was out of view at the last layout.
  var overflows = false
  /// The column whose head the keys are on, `nil` while they are on the rows.
  var head: String?
  /// What the rest of the click that came last does nothing to, in the table of a program.
  var rest: TableRest?
  /// The rows and the selection of the program the table is written in.
  var program = TableProgramState()

  package init() {}

  /// What the rest of a click does nothing to once `event` changed `table`, which was in
  /// this state.
  func rest(after event: TableEvent, on table: TableControl) -> TableRest? {
    guard let program = table.program else {
      return nil
    }
    return switch event {
    case .action, .barAction, .change(_, nil): .everywhere
    case .activate: program.activate == nil ? rest : .everywhere
    case .change: table.pickedCount == 0 ? .bar : nil
    case .consume: rest
    // The table's own choice of a row in the place of one that is gone is no click.
    case .select: event.described == table.owedEvent ? rest : nil
    default: nil
    }
  }

  /// This state for `table`: the cursor on the row that is selected or, without a
  /// selection, on a row that shows and takes events, and an anchor that still names a row.
  func reconciled(with table: TableControl) -> Self {
    var state = self
    let rows = table.source
    if let anchor, rows.index(of: anchor) == nil {
      state.anchor = nil
    }
    if !table.keepsCursor {
      state.cursor = rows.index(of: table.selectedID).map { rows.id(at: $0) }
    } else if table.enabledRow(cursor) == nil {
      let heir = gap(in: table).flatMap {
        table.enabled(from: $0) ?? table.enabled(before: $0)
      }
      let picked = table.pickedIDs.first { table.enabledRow($0) != nil }
      state.cursor =
        heir.map { rows.id(at: $0) } ?? picked
        ?? table.enabled(from: 0).map { rows.id(at: $0) }
    }
    if let index = rows.index(of: state.cursor) {
      state.last = TablePlace(of: index, in: rows)
      state.program.shown = table.program?.selected
    } else if let last, rows.index(of: last.id) != nil {
      // The program selected no row, and the one it had selected is still there.
      state.last = nil
    }
    return state
  }

  /// The index in `table` of the first row after where the cursor was last.
  func gap(in table: TableControl) -> Int? {
    guard let last else {
      return nil
    }
    let rows = table.source
    return rows.index(of: last.next) ?? rows.index(of: last.previous).map { $0 + 1 }
      ?? min(last.index, rows.count)
  }

  /// The outcome of `event` on `table` in this state.
  func applying(_ event: TableEvent, to table: TableControl) -> TableOutcome {
    var state = reconciled(with: table)
    func handled(_ reports: [TableReport] = []) -> TableOutcome {
      TableOutcome(state: state, reports: reports, isHandled: true)
    }
    let refused = TableOutcome(state: state, reports: [], isHandled: false)

    switch event {
    case .consume, .stay, .scroll:
      return handled()
    case .press(let button):
      if case .cell(let row, _, _) = button, table.enabledRow(row) == nil {
        return refused
      }
      return handled()
    case .head(let column):
      if let column {
        guard table.sortsHeads,
          table.columns.contains(where: { $0.id == column && $0.sortable })
        else {
          return refused
        }
      }
      state.head = column
      return handled()
    case .page(let id, _):
      return applying(table.isSelectable ? .select(id) : .cursor(id), to: table)
    case .select(let id):
      guard table.isSelectable, table.choosesRows, table.enabledRow(id) != nil else {
        return refused
      }
      state.head = nil
      // A program that keeps its selection after this is not asked again.
      state.program.shown = nil
      state.cursor = id
      state.anchor = id
      return handled(table.selectedID == id ? [] : [.select(id)])
    case .cursor(let id):
      guard table.keepsCursor, table.enabledRow(id) != nil else {
        return refused
      }
      state.head = nil
      state.cursor = id
      return handled()
    case .activate(let id):
      guard table.choosesRows, table.enabledRow(id) != nil else {
        return refused
      }
      // A row that is not chosen is chosen first.
      var reports: [TableReport] = []
      if table.isSelectable, table.selectedID != id {
        state.anchor = id
        reports.append(.select(id))
      }
      state.cursor = id
      return handled(reports + [.activate(id)])
    case .change(let ids, let row):
      guard table.isMulti, table.choosesRows else {
        return refused
      }
      if row == nil, ids.isEmpty, table.program != nil {
        return handled([.clear])
      }
      var reports: [TableReport] = [.change(table.ordered(ids))]
      if let row {
        guard table.enabledRow(row) != nil else {
          return refused
        }
        state.anchor = row
        state.head = nil
        if table.isSelectable {
          if table.selectedID != row {
            reports.append(.select(row))
          }
        } else {
          state.cursor = row
        }
      }
      return handled(reports)
    case .action(let action, let item):
      guard table.enabledRow(item) != nil else {
        return refused
      }
      return handled([.action(action, [item])])
    case .barAction(let action, let picks):
      return handled([.action(action, picks)])
    case .sort(let sort):
      guard table.columns.contains(where: { $0.id == sort.column && $0.sortable }) else {
        return refused
      }
      if state.head != nil {
        state.head = sort.column
      }
      return handled([.sort(sort)])
    }
  }
}

/// Where a row of a table is: its index, and the rows beside it.
struct TablePlace: Equatable, Sendable {
  var id: String
  var index: Int
  var previous: String?
  var next: String?

  init(of index: Int, in rows: TableRows) {
    id = rows.id(at: index)
    self.index = index
    previous = index > 0 ? rows.id(at: index - 1) : nil
    next = index + 1 < rows.count ? rows.id(at: index + 1) : nil
  }
}

/// What an event did to a table: the state it left, what it reports to the program, and
/// whether the table took the event.
struct TableOutcome: Equatable, Sendable {
  var state: TableState
  var reports: [TableReport]
  var isHandled: Bool
}

/// What a table tells its program.
enum TableReport: Equatable, Sendable {
  /// A button of a row or of the selection bar was pressed, for these rows.
  case action(ActionName, [String])
  /// A row was activated.
  case activate(String)
  /// The rows that should be picked.
  case change([String])
  /// Nothing should be picked any more: of a program's picks, also those without a row.
  case clear
  /// A row was selected.
  case select(String)
  /// A sort was asked for.
  case sort(TableControlSort)
}

// MARK: - Events

/// A button of a table that a press took, as its release knows it again.
///
/// The act is part of it, so a cell or a place in the bar whose button came to do something
/// else while the press was held is another button.
enum TablePress: Equatable, Sendable {
  /// The button at this index of the selection bar.
  case bar(Int, action: ActionName)
  /// The button cell of a column in a row.
  case cell(row: String, column: String, action: ActionName)
  /// `Clear` in the selection bar.
  case clear

  /// What the press sends the table, beside its name.
  fileprivate var value: DescriptionValue {
    switch self {
    case .bar(let index, let action):
      .record(["act": .name(action.name), "bar": .integer(index)])
    case .cell(let row, let column, let action):
      .record([
        "act": .name(action.name), "column": .string(column), "item": .string(row),
      ])
    case .clear:
      .name("clear")
    }
  }

  fileprivate init?(_ value: DescriptionValue) {
    if value == .name("clear") {
      self = .clear
      return
    }
    guard case .record(let fields) = value, case .name(let action)? = fields["act"] else {
      return nil
    }
    switch (fields["bar"], fields["item"], fields["column"]) {
    case (.integer(let index)?, nil, nil):
      self = .bar(index, action: ActionName(action))
    case (nil, .string(let row)?, .string(let column)?):
      self = .cell(row: row, column: column, action: ActionName(action))
    default:
      return nil
    }
  }
}

/// What a key or the pointer asks of a table.
enum TableEvent: Equatable, Sendable {
  /// A button of a row was clicked, or its key pressed.
  case action(ActionName, item: String)
  /// `Enter` or a double click on a row.
  case activate(String)
  /// A button of the selection bar was clicked, or its key pressed.
  case barAction(ActionName, picks: [String])
  /// The picks, and the row that was picked or unpicked to make them, none for a clear.
  case change([String], row: String?)
  /// A press on a disabled button: nothing changes, and the table keeps the press from
  /// the views around it.
  case consume
  /// The cursor of a table that is not selectable to a row.
  case cursor(String)
  /// The keys to the head of a column, or back to the rows.
  case head(String?)
  /// A page key: the cursor or the selection to a row, and the rows scrolled the same
  /// number of rows, down or, when negative, up.
  case page(String, rows: Int)
  /// A press on an enabled button: nothing changes until the release, which acts when it
  /// lands on the same button.
  case press(TablePress)
  /// The wheel: the rows scrolled down or, when negative, up, the selection left alone.
  case scroll(Int)
  /// A row selected.
  case select(String)
  /// A sortable head asked for a sort.
  case sort(TableControlSort)
  /// A move with nowhere to go: nothing changes but the rows, which scroll back to a cursor
  /// out of view. The table takes it only when they do.
  case stay

  /// The event as it describes.
  var described: DescribedEvent {
    switch self {
    case .action(let action, let item):
      DescribedEvent(
        name: "action",
        value: .record(["act": .name(action.name), "item": .string(item)]))
    case .activate(let id):
      DescribedEvent(name: "activate", value: .string(id))
    case .barAction(let action, let picks):
      DescribedEvent(
        name: "action",
        value: .record([
          "act": .name(action.name), "value": .list(picks.map(DescriptionValue.string)),
        ]))
    case .change(let ids, let row):
      DescribedEvent(
        name: "change",
        value: .record(
          [
            "value": .list(ids.map(DescriptionValue.string)),
            "row": row.map(DescriptionValue.string),
          ].compactMapValues { $0 }))
    case .consume:
      DescribedEvent(name: "consume")
    case .cursor(let id):
      DescribedEvent(name: "cursor", value: .string(id))
    case .head(let column):
      DescribedEvent(name: "head", value: column.map(DescriptionValue.string))
    case .page(let id, let rows):
      DescribedEvent(
        name: "page", value: .record(["row": .string(id), "rows": .integer(rows)]))
    case .press(let button):
      DescribedEvent(name: "press", value: button.value)
    case .scroll(let rows):
      DescribedEvent(name: "scroll", value: .integer(rows))
    case .select(let id):
      DescribedEvent(name: "select", value: .string(id))
    case .sort(let sort):
      DescribedEvent(
        name: "action",
        value: .record([
          "act": .name("sort"), "column": .string(sort.column),
          "direction": sort.direction.descriptionValue,
        ]))
    case .stay:
      RowCursor.stay
    }
  }

  /// The row a key or a press on it acts on, which the rows scroll to show: none for the
  /// wheel, a sort, the selection bar and `Clear`.
  var row: String? {
    switch self {
    case .action(_, let item): item
    case .activate(let id), .cursor(let id), .page(let id, _), .select(let id): id
    case .change(_, let row): row
    case .barAction, .consume, .head, .press, .scroll, .sort, .stay: nil
    }
  }

  /// The table event `event` describes, none for an event the table does not take.
  init?(_ event: DescribedEvent) {
    if let action = event.action {
      self.init(running: action)
      return
    }
    switch (event.name, event.value) {
    case ("move", .name("stay")?):
      self = .stay
    case ("consume", nil):
      self = .consume
    case ("press", let value?):
      guard let button = TablePress(value) else {
        return nil
      }
      self = .press(button)
    case ("select", .string(let id)?):
      self = .select(id)
    case ("head", nil):
      self = .head(nil)
    case ("head", .string(let column)?):
      self = .head(column)
    case ("cursor", .string(let id)?):
      self = .cursor(id)
    case ("page", .record(let fields)?):
      guard case .string(let id)? = fields["row"],
        case .integer(let rows)? = fields["rows"]
      else {
        return nil
      }
      self = .page(id, rows: rows)
    case ("scroll", .integer(let rows)?):
      self = .scroll(rows)
    case ("activate", .string(let id)?):
      self = .activate(id)
    case ("change", let value?):
      // The table's own form names the toggled row beside the picks; a terminal sends
      // the picks alone.
      var picks = value
      var row: String?
      if case .record(let fields) = value, let carried = fields["value"] {
        picks = carried
        if case .string(let id)? = fields["row"] {
          row = id
        }
      }
      guard let ids = Self.ids(picks) else {
        return nil
      }
      self = .change(ids, row: row)
    default:
      return nil
    }
  }

  /// The event of an act on the table: a sort, or a button of a row or of the bar.
  private init?(running action: DescribedAction) {
    if action.name == "sort" {
      // A terminal sends `{col, dir}`, any `dir` but `desc` ascending; the table's own
      // form writes the column and the direction beside the act.
      if case .record(let data)? = action.data, case .string(let column)? = data["col"] {
        let isDescending = data["dir"] == .string("desc")
        self = .sort(TableControlSort(column, isDescending ? .descending : .ascending))
        return
      }
      if case .string(let column)? = action.fields["column"] {
        guard case .name(let direction)? = action.fields["direction"] else {
          return nil
        }
        self = .sort(
          TableControlSort(column, direction == "descending" ? .descending : .ascending))
        return
      }
    }
    if let item = action.item {
      // A terminal sends the two halves of an act written `name=value` apart.
      guard case .string(let value)? = action.data else {
        self = .action(ActionName(action.name), item: item)
        return
      }
      self = .action(ActionName("\(action.name)=\(value)"), item: item)
    } else if let picks = Self.ids(action.data) {
      self = .barAction(ActionName(action.name), picks: picks)
    } else {
      return nil
    }
  }

  // swiftlint:disable discouraged_optional_collection
  /// The row ids `value` lists, `nil` when it is anything else. A terminal may write an
  /// empty list as `{}`.
  private static func ids(_ value: DescriptionValue?) -> [String]? {
    switch value {
    case .record(let fields)? where fields.isEmpty:
      return []
    case .list(let values)?:
      var ids: [String] = []
      ids.reserveCapacity(values.count)
      for value in values {
        guard case .string(let id) = value else {
          return nil
        }
        ids.append(id)
      }
      return ids
    default:
      return nil
    }
  }
  // swiftlint:enable discouraged_optional_collection

  /// The act a button runs: `click` when it names none.
  static func action(of button: TableControlButton) -> ActionName {
    button.action ?? ActionName("click")
  }

  /// The event a release on `target` sends, none when it does nothing.
  ///
  /// A button acts when the press was on it, whatever moved since. Under
  /// ``RowActivation/firstPress``, the release of a single press that selected a row
  /// activates that row when it is the row under the release, whatever moved since. Only
  /// a table that is selectable and not picked from selects a row with a single press.
  static func released(
    on target: TableTarget, pointer: PointerEvent, table: TableControl, state: TableState
  ) -> Self? {
    if case .row(let id) = target {
      guard pointer.clickCount == 1, pointer.environment.rowActivation == .firstPress,
        let chosen = Self.chosen(id, in: table), !table.isMulti,
        pointer.pressEvent == chosen.described
      else {
        return nil
      }
      return .activate(id)
    }
    guard pointer.isOnPressedView,
      let pressed = pressed(target, pointer: pointer, table: table, state: state),
      case .press(let button) = pressed, pointer.pressEvent == pressed.described
    else {
      return nil
    }
    switch button {
    case .bar(_, let action): return .barAction(action, picks: table.pickedIDs)
    case .cell(let row, _, let action): return .action(action, item: row)
    case .clear: return .change([], row: nil)
    }
  }

  /// The event a press on `target` sends, none when the press does nothing.
  static func pressed(
    _ target: TableTarget, pointer: PointerEvent, table: TableControl, state: TableState
  ) -> Self? {
    switch target {
    case .head(let column):
      return .sort(table.nextSort(by: column))
    case .button(let row, let column):
      guard case .button(let button)? = table.cell(row, column)?.content else {
        return nil
      }
      return button.disabled
        ? .consume : .press(.cell(row: row, column: column, action: action(of: button)))
    case .bar(let index):
      return .press(.bar(index, action: action(of: table.bar[index])))
    case .clear:
      return .press(.clear)
    case .row(let id):
      // The row as chosen, which is all a later press of a click does.
      let chosen = chosen(id, in: table)
      switch pointer.clickCount {
      case 1:
        if table.isMulti, table.choosesRows {
          return picking(id, shift: pointer.modifiers.contains(.shift), table, state)
        }
        return chosen
      case 2 where table.isMulti || pointer.environment.rowActivation == .secondPress:
        return chosen.map { _ in .activate(id) }
      default:
        return chosen
      }
    }
  }

  /// What makes the row `id` the current one, `nil` where no row can be.
  private static func chosen(_ id: String, in table: TableControl) -> Self? {
    guard table.choosesRows else {
      return nil
    }
    return table.isSelectable ? .select(id) : .cursor(id)
  }

  /// The picks after the row `id` is clicked: toggled, or with the enabled rows from the one
  /// picked last up to it added when `shift` is held.
  static func picking(
    _ id: String, shift: Bool, _ table: TableControl, _ state: TableState
  )
    -> Self
  {
    var picks = Set(table.pickedIDs)
    let rows = table.source
    if shift, let from = rows.index(of: state.anchor), let to = rows.index(of: id) {
      for row in min(from, to)...max(from, to) where rows.isEnabled(row) {
        picks.insert(rows.id(at: row))
      }
    } else if picks.contains(id) {
      picks.remove(id)
    } else {
      picks.insert(id)
    }
    return .change(table.ordered(Array(picks)), row: id)
  }
}

// MARK: - Keys

/// The keys a table declares in a state.
struct TableKeys {
  let table: TableControl
  let state: TableState
  /// Where the table was last laid out; `nil` before its first layout.
  let geometry: LaidOutGeometry?
  /// The events the program reads: a move on a selectable table, Enter, Space and a
  /// button's key are declared only for an event it reads.
  let reads: TableReads

  private var words: Wording.Legend { table.wording.legend }

  var declarations: [KeyDeclaration] {
    guard table.takesFocus else {
      return []
    }
    let pressed = buttons
    var keys = pressed
    if table.program != nil, table.choosesRows, table.pickedCount > 0 {
      var clear = KeyDeclaration(
        KeyPattern(.escape), label: table.wording.table.clear,
        event: TableEvent.change([], row: nil).described, priority: 520, isDrawn: true)
      clear.actsOnce = true
      keys.append(clear)
    }
    let moves: [KeyDeclaration] =
      if let head {
        headKeys(head)
      } else if table.choosesRows {
        (table.isSelectable && !reads.selection ? [] : navigation) + commands
      } else {
        scrolling
      }
    let taken = table.program == nil ? [] : pressed.map(\.key) + disabledButtons
    guard !taken.isEmpty else {
      return moves + keys
    }
    // A letter that stands for a key gives way to a button that shows it.
    return moves.filter { move in
      guard case .character(let letter) = move.key.code, letter != " " else {
        return true
      }
      return !taken.contains(move.key)
    } + keys
  }

  /// Whether some key presses a button.
  var pressButtons: Bool { !buttons.isEmpty }

  private var navigation: [KeyDeclaration] {
    var keys =
      key(.up, words.move, up, 550)
      + key(.down, words.move, move(.next), 550)
      + key(.home, "first", move(.first), 510, isListed: false)
      + key(.end, "last", move(.last), 510, isListed: false)
    if let rows = viewRows {
      if let event = page(rows, down: false) {
        keys += key(.pageUp, words.page, event, 530)
      }
      if let event = page(rows, down: true) {
        keys += key(.pageDown, words.page, event, 530)
      }
    }
    return keys
  }

  private var commands: [KeyDeclaration] {
    guard let id = state.cursor, table.enabledRow(id) != nil else {
      return []
    }
    var keys: [KeyDeclaration] = []
    if reads.activation {
      keys += key(.enter, words.open, .activate(id), 535).map { declaration in
        var declaration = declaration
        declaration.actsOnce = table.program != nil
        return declaration
      }
    }
    if table.isMulti, reads.change {
      let picks = Set(table.pickedIDs)
      var next = picks
      if picks.contains(id) {
        next.remove(id)
      } else {
        next.insert(id)
      }
      keys += key(
        .character(" "), words.pickRow, .change(table.ordered(Array(next)), row: id), 520)
    }
    return keys
  }

  /// The keys of the enabled buttons in the cursor row and in the selection bar.
  private var buttons: [KeyDeclaration] {
    keyedButtons.filter { !$0.button.disabled }.flatMap { button, event in
      Self.patterns(button).map { pattern in
        var declaration = KeyDeclaration(
          pattern, label: button.text ?? TableEvent.action(of: button).name,
          event: event.described, priority: 520, isDrawn: true)
        declaration.actsOnce = table.program != nil
        return declaration
      }
    }
  }

  /// The keys the disabled buttons in the cursor row and in the selection bar show.
  var disabledButtons: [KeyPattern] {
    guard table.takesFocus else {
      return []
    }
    return keyedButtons.filter(\.button.disabled)
      .flatMap { Self.patterns($0.button) }
  }

  /// The buttons whose keys the table binds while they are enabled, each with the event it
  /// sends: those in the cursor row and in the selection bar.
  private var keyedButtons: [(button: TableControlButton, event: TableEvent)] {
    var buttons: [(button: TableControlButton, event: TableEvent)] = []
    guard reads.action else {
      return buttons
    }
    if let id = state.cursor {
      buttons += table.keyedRowButtons(in: state) { !$0.keys.isEmpty }.map { _, button in
        (button, .action(TableEvent.action(of: button), item: id))
      }
    }
    if table.pickedCount > 0 {
      let picks = table.pickedIDs
      for button in table.bar(in: state) {
        buttons.append((button, .barAction(TableEvent.action(of: button), picks: picks)))
      }
    }
    return buttons
  }

  /// The rows in view at the last layout; `nil` before the first.
  private var window: RowWindow? {
    geometry.map {
      TableDrawing(table, state: state, isFocused: true)
        .window(width: $0.size.columns, height: $0.size.rows, in: $0.environment)
    }
  }

  /// Whether the cursor row is out of the rows in view at the last layout.
  private var cursorIsHidden: Bool {
    guard let window, let index = table.source.index(of: state.cursor) else {
      return false
    }
    return !(window.first..<(window.first + window.count)).contains(index)
  }

  /// The rows of the table in view and on screen, its view; `nil` before the first layout.
  private var viewRows: Int? {
    geometry.map {
      TableDrawing(table, state: state, isFocused: true)
        .viewRows(
          in: $0.visible, size: $0.size, in: $0.environment)
    }
  }

  /// The keys that press `button`, each by itself.
  static func patterns(_ button: TableControlButton) -> [KeyPattern] {
    if button.isChord {
      return KeyPattern(chord: button.keys).map { [$0] } ?? []
    }
    return button.keys.compactMap(pattern)
  }

  /// The key a button's text names: a character as written, a name, or a chord of
  /// modifiers and one of these joined by `+`.
  static func pattern(_ text: String) -> KeyPattern? {
    var parts = text.split(separator: "+", omittingEmptySubsequences: false).map {
      String($0)
    }
    guard let name = parts.popLast(), !name.isEmpty else {
      return nil
    }
    var modifiers: Modifiers = []
    for part in parts {
      switch part.lowercased() {
      case "alt", "option": modifiers.insert(.alt)
      case "cmd", "command", "super": modifiers.insert(.super)
      case "ctrl", "control": modifiers.insert(.control)
      case "meta": modifiers.insert(.meta)
      case "shift": modifiers.insert(.shift)
      default: return nil
      }
    }
    let code: KeyCode
    switch name.lowercased() {
    case "backspace": code = .backspace
    case "delete": code = .delete
    case "down": code = .down
    case "end": code = .end
    case "enter", "return": code = .enter
    case "esc", "escape": code = .escape
    case "home": code = .home
    case "left": code = .left
    case "right": code = .right
    case "space": code = .character(" ")
    case "tab": code = .tab
    case "up": code = .up
    default:
      guard name.count == 1, let character = name.lowercased().first else {
        return nil
      }
      code = .character(character)
    }
    return KeyPattern(code, modifiers: modifiers)
  }

  /// The key `code` and, for ↑, ↓, Home and End, the letter that stands for it.
  private func key(
    _ code: KeyCode, _ label: String, _ event: TableEvent, _ priority: KeyLegendPriority,
    isListed: Bool = true
  ) -> [KeyDeclaration] {
    RowKeys.declarations(
      code, label: label, event: event.described, priority: priority,
      isListed: isListed)
  }

  /// A move to `move`'s row: a select or a cursor, or nowhere.
  private func move(_ move: TableMove) -> TableEvent {
    guard let id = table.start(of: move, from: state) else {
      return .stay
    }
    if id == state.cursor, move == .first || move == .last {
      return .stay
    }
    return table.isSelectable ? .select(id) : .cursor(id)
  }

}

// MARK: - Heads

extension TableKeys {
  /// The columns whose heads the keys reach at the width of the table, left to right.
  private var shownHeads: [String] { table.reachedHeads(in: state).map(\.id) }

  /// The column whose head the keys are on.
  private var head: String? { table.keyedHead(in: state)?.id }

  /// A move up: to the row before, and from the first one to the heads.
  private var up: TableEvent {
    let event = move(.previous)
    guard event == .stay, !cursorIsHidden,
      let head = table.columns.nearest(to: table.firstHead, of: shownHeads)
    else {
      return event
    }
    return .head(head)
  }

  /// The keys while they are on the head of the column `head`. A key that moves nowhere is
  /// left to the views around the table.
  private func headKeys(_ head: String) -> [KeyDeclaration] {
    let heads = shownHeads
    let place = heads.firstIndex(of: head) ?? 0
    let sort = TableEvent.sort(table.nextSort(by: head))
    var keys =
      key(.enter, words.sort, sort, 535)
      + key(.character(" "), words.sort, sort, 520, isListed: false)
    if place > 0 {
      keys += key(.left, words.move, .head(heads[place - 1]), 550)
    }
    if place + 1 < heads.count {
      keys += key(.right, words.move, .head(heads[place + 1]), 550)
    }
    if state.head != nil, !table.source.isEmpty {
      let first = table.choosesRows && state.cursor == nil ? move(.next) : .stay
      keys += key(.down, words.move, first == .stay ? .head(nil) : first, 550)
    }
    return keys
  }

}

// MARK: - Scrolling

extension TableKeys {
  /// The keys that scroll rows nobody can choose, none while they all show. From the first
  /// row, up goes to the heads.
  private var scrolling: [KeyDeclaration] {
    guard state.overflows, let visible = window?.count else {
      return []
    }
    let count = table.source.count
    let isAtEnd = state.scroll.offset >= count - visible
    let page = max(visible - 1, 1)
    let head =
      state.scroll.offset == 0
      ? table.columns.nearest(to: table.firstHead, of: shownHeads) : nil
    func scroll(_ code: KeyCode, by rows: Int, isListed: Bool = false) -> [KeyDeclaration]
    {
      key(code, words.scroll, .scroll(rows), 530, isListed: isListed)
    }
    return
      (head.map { key(.up, words.move, .head($0), 530, isListed: false) }
      ?? scroll(.up, by: -1)) + scroll(.down, by: 1)
      + scroll(.home, by: -count) + scroll(.end, by: count)
      + scroll(.pageUp, by: -page, isListed: isAtEnd)
      + scroll(.pageDown, by: page, isListed: !isAtEnd)
  }

  /// A page's move of `rows` rows: the cursor moves that many rows, and the rows scroll as
  /// many, so the cursor keeps its line. At the last or the first row it only scrolls the
  /// rows back to a cursor out of view, and is not declared when the cursor shows.
  private func page(_ rows: Int, down: Bool) -> TableEvent? {
    let source = table.source
    let target = RowCursor.target(
      down ? .pageDown(rows) : .pageUp(rows), from: source.index(of: state.cursor),
      count: source.count, isEnabled: source.isEnabled)
    guard let target else {
      return cursorIsHidden ? .stay : nil
    }
    return .page(source.id(at: target), rows: down ? rows : -rows)
  }
}
