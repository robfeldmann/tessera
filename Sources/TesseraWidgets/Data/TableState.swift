@_spi(Kinds) import TesseraCore
import TesseraTerminalInput

// MARK: - Rows

extension Table {
  /// The ids of the rows that show picked, in row order.
  var pickedIDs: [String] {
    isMulti ? ordered(picked) : []
  }

  /// The row whose id is `id`.
  fileprivate func row(_ id: String) -> TableRow? {
    rows.first { $0.id == id }
  }

  /// The row whose id is `id`, when a reader can act on it.
  fileprivate func enabledRow(_ id: String) -> TableRow? {
    row(id).flatMap { $0.disabled == nil ? $0 : nil }
  }

  /// `ids` that name a row, in row order.
  func ordered(_ ids: [String]) -> [String] {
    let wanted = Set(ids)
    return rows.map(\.id).filter(wanted.contains)
  }

  /// The id of the row the cursor starts on, as keys and clicks move it.
  func start(of move: TableMove, from cursor: String?) -> String? {
    let enabled = rows.indices.filter { rows[$0].disabled == nil }
    let place = cursor.flatMap { id in rows.firstIndex { $0.id == id } }
    let target: Int?
    switch move {
    case .next: target = enabled.first { $0 > (place ?? -1) }
    case .previous: target = enabled.last { $0 < (place ?? rows.count) }
    case .first: target = enabled.first
    case .last: target = enabled.last
    }
    return target.map { rows[$0].id }
  }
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
/// selectable, the row picked last, the sort a reader asked for, and how far its rows are
/// scrolled.
package struct TableState: Equatable, Sendable {
  /// The id of the row the cursor is on.
  var cursor: String?
  /// The id of the row picked or unpicked last, where a range from a shift-click starts.
  var anchor: String?
  /// The sort the table shows: the program's, until a reader asks for another.
  var sort: TableSort?
  /// The sort the program last stated, so that a changed one is noticed.
  var declaredSort: TableSort?
  /// How far the rows are scrolled: the index of the first row in view.
  var scroll = ListScroll()
  /// The cursor the rows last scrolled to show, so the rows scroll to the cursor when it
  /// moves and not at every update.
  var shown: String?
  /// Whether the wheel moved the rows last, so a frame that shrinks or a bar that appears
  /// leaves the cursor where the reader scrolled it from; anything else that moves the rows
  /// shows the cursor.
  var wheeled = false

  package init() {}

  /// This state for `table`: the program's sort once it changes, the cursor on the row
  /// that is selected or, without a selection, on a row that shows and takes events, and an
  /// anchor that still names a row.
  func reconciled(with table: Table) -> Self {
    var state = self
    if declaredSort != table.sort {
      state.sort = table.sort
      state.declaredSort = table.sort
    }
    if let anchor, table.row(anchor) == nil {
      state.anchor = nil
    }
    if table.isSelectable || !table.isMulti {
      state.cursor = table.selected.flatMap { table.row($0)?.id }
    } else if cursor.flatMap({ table.enabledRow($0) }) == nil {
      let enabled = table.rows.filter { $0.disabled == nil }
      let picks = Set(table.pickedIDs)
      state.cursor = (enabled.first { picks.contains($0.id) } ?? enabled.first)?.id
    }
    return state
  }

  /// The outcome of `event` on `table` in this state.
  func applying(_ event: TableEvent, to table: Table) -> TableOutcome {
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
    case .page(let id, _):
      return applying(table.isSelectable ? .select(id) : .cursor(id), to: table)
    case .select(let id):
      guard table.isSelectable, table.enabledRow(id) != nil else {
        return refused
      }
      state.cursor = id
      state.anchor = id
      return handled(table.selected == id ? [] : [.select(id)])
    case .cursor(let id):
      guard !table.isSelectable, table.isMulti, table.enabledRow(id) != nil else {
        return refused
      }
      state.cursor = id
      return handled()
    case .activate(let id):
      guard table.takesFocus, table.enabledRow(id) != nil else {
        return refused
      }
      // A row that is not chosen is chosen first.
      var reports: [TableReport] = []
      if table.isSelectable, table.selected != id {
        state.anchor = id
        reports.append(.select(id))
      }
      state.cursor = id
      return handled(reports + [.activate(id)])
    case .change(let ids, let row):
      guard table.isMulti else {
        return refused
      }
      var reports: [TableReport] = [.change(table.ordered(ids))]
      if let row {
        guard table.enabledRow(row) != nil else {
          return refused
        }
        state.anchor = row
        if table.isSelectable {
          if table.selected != row {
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
      state.sort = sort
      return handled([.sort(sort)])
    }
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
  /// A row was selected.
  case select(String)
  /// A sort was asked for.
  case sort(TableSort)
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
  case sort(TableSort)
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
    case .barAction, .consume, .press, .scroll, .sort, .stay: nil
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
        self = .sort(TableSort(column, isDescending ? .descending : .ascending))
        return
      }
      if case .string(let column)? = action.fields["column"] {
        guard case .name(let direction)? = action.fields["direction"] else {
          return nil
        }
        self = .sort(
          TableSort(column, direction == "descending" ? .descending : .ascending))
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
  static func action(of button: TableButton) -> ActionName {
    button.action ?? ActionName("click")
  }

  /// The event a release on `target` sends, none when it does nothing.
  ///
  /// A button acts when the press was on it, whatever moved since. Under
  /// ``RowActivation/firstPress``, the release of a single press that selected a row
  /// activates that row when it is the row under the release, whatever moved since. Only
  /// a table that is selectable and not picked from selects a row with a single press.
  static func released(
    on target: TableTarget, pointer: PointerEvent, table: Table, state: TableState
  ) -> Self? {
    if case .row(let id) = target {
      guard pointer.clickCount == 1, pointer.environment.rowActivation == .firstPress,
        pointer.pressEvent == Self.select(id).described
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
    _ target: TableTarget, pointer: PointerEvent, table: Table, state: TableState
  ) -> Self? {
    switch target {
    case .head(let column):
      let direction: TableSortDirection =
        state.sort?.column == column && state.sort?.direction == .ascending
        ? .descending : .ascending
      return .sort(TableSort(column, direction))
    case .button(let row, let column):
      guard case .button(let button)? = table.row(row)?.cells[column]?.content else {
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
      let chosen: Self? =
        table.isSelectable ? .select(id) : table.isMulti ? .cursor(id) : nil
      switch pointer.clickCount {
      case 1:
        if table.isMulti {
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

  /// The picks after the row `id` is clicked: toggled, or with the enabled rows from the one
  /// picked last up to it added when `shift` is held.
  static func picking(_ id: String, shift: Bool, _ table: Table, _ state: TableState)
    -> Self
  {
    var picks = Set(table.pickedIDs)
    if shift, let anchor = state.anchor,
      let from = table.rows.firstIndex(where: { $0.id == anchor }),
      let to = table.rows.firstIndex(where: { $0.id == id })
    {
      for row in table.rows[min(from, to)...max(from, to)] where row.disabled == nil {
        picks.insert(row.id)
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
  let table: Table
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
    return (table.isSelectable && !reads.selection ? [] : navigation) + commands + buttons
  }

  private var navigation: [KeyDeclaration] {
    var keys =
      key(.up, words.move, move(.previous), 550)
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
      keys += key(.enter, words.open, .activate(id), 535)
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
      button.keys.compactMap(Self.pattern).map { pattern in
        KeyDeclaration(
          pattern, label: button.text ?? TableEvent.action(of: button).name,
          event: event.described, priority: 520, isDrawn: true)
      }
    }
  }

  /// The keys the disabled buttons in the cursor row and in the selection bar show.
  var disabledButtons: [KeyPattern] {
    guard table.takesFocus else {
      return []
    }
    return keyedButtons.filter(\.button.disabled)
      .flatMap { $0.button.keys.compactMap(Self.pattern) }
  }

  /// The buttons whose keys the table binds while they are enabled, each with the event it
  /// sends: those in the cursor row and in the selection bar.
  private var keyedButtons: [(button: TableButton, event: TableEvent)] {
    var buttons: [(button: TableButton, event: TableEvent)] = []
    guard reads.action else {
      return buttons
    }
    if let id = state.cursor, table.enabledRow(id) != nil,
      let row = table.rows.first(where: { $0.id == id })
    {
      let cells = table.columns.compactMap { column -> (String, TableButton)? in
        if case .button(let button)? = row.cells[column.id]?.content, !button.keys.isEmpty
        {
          return (column.id, button)
        }
        return nil
      }
      let shown = cells.isEmpty ? [] : shownColumns
      for (column, button) in cells where shown.contains(column) {
        buttons.append((button, .action(TableEvent.action(of: button), item: id)))
      }
    }
    let picks = table.pickedIDs
    if !picks.isEmpty {
      for button in table.bar {
        buttons.append((button, .barAction(TableEvent.action(of: button), picks: picks)))
      }
    }
    return buttons
  }

  /// The ids of the columns drawn at least in part on screen; every column before the
  /// first layout.
  private var shownColumns: Set<String> {
    guard let geometry else {
      return Set(table.columns.map(\.id))
    }
    let environment = EnvironmentValues(charset: geometry.charset)
    return TableDrawing(table, state: state, isFocused: true)
      .shownColumns(
        size: geometry.size, visible: geometry.visible.columnRange, in: environment)
  }

  /// Whether the cursor row is out of the rows in view at the last layout.
  private var cursorIsHidden: Bool {
    guard let geometry else {
      return false
    }
    let environment = EnvironmentValues(charset: geometry.charset)
    let drawing = TableDrawing(table, state: state, isFocused: true)
    let window = drawing.window(
      width: geometry.size.columns, height: geometry.size.rows, in: environment)
    guard let index = drawing.cursorIndex else {
      return false
    }
    return !(window.first..<(window.first + window.count)).contains(index)
  }

  /// The rows of the table in view and on screen, its view; `nil` before the first layout.
  private var viewRows: Int? {
    geometry.map {
      TableDrawing(table, state: state, isFocused: true)
        .viewRows(
          in: $0.visible, size: $0.size, in: EnvironmentValues(charset: $0.charset))
    }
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
    guard let id = table.start(of: move, from: state.cursor) else {
      return .stay
    }
    if id == state.cursor, move == .first || move == .last {
      return .stay
    }
    return table.isSelectable ? .select(id) : .cursor(id)
  }

  /// A page's move of `rows` rows: the cursor moves that many rows, and the rows scroll as
  /// many, so the cursor keeps its line. At the last or the first row it only scrolls the
  /// rows back to a cursor out of view, and is not declared when the cursor shows.
  private func page(_ rows: Int, down: Bool) -> TableEvent? {
    let place = state.cursor.flatMap { id in table.rows.firstIndex { $0.id == id } }
    let target = RowCursor.target(
      down ? .pageDown(rows) : .pageUp(rows), from: place,
      enabled: table.rows.map { $0.disabled == nil })
    guard let target else {
      return cursorIsHidden ? .stay : nil
    }
    return .page(table.rows[target].id, rows: down ? rows : -rows)
  }
}
