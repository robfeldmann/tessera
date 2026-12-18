import TesseraCore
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
  fileprivate func start(of move: TableMove, from cursor: String?) -> String? {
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

extension Table {
  /// The id of the enabled row a page of `count` rows from `cursor` lands on, going down
  /// or up: the first enabled row that far or further, else the last one that way. `nil`
  /// when no enabled row lies further that way.
  fileprivate func start(page count: Int, down: Bool, from cursor: String?) -> String? {
    let enabled = rows.indices.filter { rows[$0].disabled == nil }
    let place = cursor.flatMap { id in rows.firstIndex { $0.id == id } }
    let step = max(count, 1)
    let target: Int?
    if down {
      let from = (place ?? -1) + step
      target =
        enabled.first { $0 >= from }
        ?? enabled.last.flatMap { $0 > (place ?? -1) ? $0 : nil }
    } else {
      let from = (place ?? rows.count) - step
      target =
        enabled.last { $0 <= from }
        ?? enabled.first.flatMap { $0 < (place ?? rows.count) ? $0 : nil }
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
/// selectable, the row picked last, and the sort a reader asked for.
package struct TableState: Equatable, Sendable {
  /// The id of the row the cursor is on.
  var cursor: String?
  /// The id of the row picked or unpicked last, where a range from a shift-click starts.
  var anchor: String?
  /// The sort the table shows: the program's, until a reader asks for another.
  var sort: TableSort?
  /// The sort the program last stated, so that a changed one is noticed.
  var declaredSort: TableSort?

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
    case .stay:
      return handled()
    case .select(let id):
      guard table.isSelectable, table.enabledRow(id) != nil else {
        return refused
      }
      state.cursor = id
      state.anchor = id
      return handled([.select(id)])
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
      return handled([.activate(id)])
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
    case .action(let act, let item):
      guard table.enabledRow(item) != nil else {
        return refused
      }
      return handled([.action(act, [item])])
    case .barAction(let act, let picks):
      return handled([.action(act, picks)])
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
  case action(Act, [String])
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

/// What a key or the pointer asks of a table.
enum TableEvent: Equatable, Sendable {
  /// A button of a row was pressed.
  case action(Act, item: String)
  /// `Enter` or a double click on a row.
  case activate(String)
  /// A button of the selection bar was pressed.
  case barAction(Act, picks: [String])
  /// The picks, and the row that was picked or unpicked to make them, none for a clear.
  case change([String], row: String?)
  /// The cursor of a table that is not selectable to a row.
  case cursor(String)
  /// A row selected.
  case select(String)
  /// A sortable head asked for a sort.
  case sort(TableSort)
  /// A move with nowhere to go: consumed, and nothing changes.
  case stay

  /// The event as it describes.
  var described: DescribedEvent {
    switch self {
    case .action(let act, let item):
      DescribedEvent(
        name: "action", value: .record(["act": .name(act.name), "item": .string(item)]))
    case .activate(let id):
      DescribedEvent(name: "activate", value: .string(id))
    case .barAction(let act, let picks):
      DescribedEvent(
        name: "action",
        value: .record([
          "act": .name(act.name), "value": .list(picks.map(DescriptionValue.string)),
        ]))
    case .change(let ids, let row):
      DescribedEvent(
        name: "change",
        value: .record(
          [
            "value": .list(ids.map(DescriptionValue.string)),
            "row": row.map(DescriptionValue.string),
          ].compactMapValues { $0 }))
    case .cursor(let id):
      DescribedEvent(name: "cursor", value: .string(id))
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
      DescribedEvent(name: "move", value: .name("stay"))
    }
  }

  /// The table event `event` describes, none for an event the table does not take.
  init?(_ event: DescribedEvent) {
    switch (event.name, event.value) {
    case ("move", .name("stay")?):
      self = .stay
    case ("select", .string(let id)?):
      self = .select(id)
    case ("cursor", .string(let id)?):
      self = .cursor(id)
    case ("activate", .string(let id)?):
      self = .activate(id)
    case ("change", .record(let fields)?):
      guard case .list(let values)? = fields["value"] else {
        return nil
      }
      var ids: [String] = []
      for value in values {
        guard case .string(let id) = value else {
          return nil
        }
        ids.append(id)
      }
      var row: String?
      if case .string(let id)? = fields["row"] {
        row = id
      }
      self = .change(ids, row: row)
    case ("action", .record(let fields)?):
      guard case .name(let act)? = fields["act"] else {
        return nil
      }
      if act == "sort", case .string(let column)? = fields["column"] {
        guard case .name(let direction)? = fields["direction"] else {
          return nil
        }
        self = .sort(
          TableSort(column, direction == "descending" ? .descending : .ascending))
      } else if case .string(let item)? = fields["item"] {
        self = .action(Act(act), item: item)
      } else if case .list(let values)? = fields["value"] {
        let picks = values.compactMap { value -> String? in
          if case .string(let id) = value {
            return id
          }
          return nil
        }
        self = .barAction(Act(act), picks: picks)
      } else {
        return nil
      }
    default:
      return nil
    }
  }

  /// The act a button runs: `click` when it names none.
  static func act(of button: TableButton) -> Act {
    button.act ?? Act("click")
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
      return .action(act(of: button), item: row)
    case .bar(let index):
      return .barAction(act(of: table.bar[index]), picks: table.pickedIDs)
    case .clear:
      return .change([], row: nil)
    case .row(let id):
      if pointer.clickCount >= 2, table.takesFocus {
        return .activate(id)
      }
      if table.isMulti {
        return picking(id, shift: pointer.modifiers.contains(.shift), table, state)
      }
      return table.isSelectable ? .select(id) : nil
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

  var declarations: [KeyDeclaration] {
    guard table.takesFocus else {
      return []
    }
    return navigation + commands + buttons
  }

  private var navigation: [KeyDeclaration] {
    var keys = [
      key(.down, "move", move(.next), 3),
      key(.up, "move", move(.previous), 3),
      key(.home, "first", move(.first), 1),
      key(.end, "last", move(.last), 1),
    ]
    if let rows = viewRows {
      if let event = page(rows, down: true) {
        keys.append(key(.pageDown, "page", event, 1))
      }
      if let event = page(rows, down: false) {
        keys.append(key(.pageUp, "page", event, 1))
      }
    }
    return keys
  }

  private var commands: [KeyDeclaration] {
    guard let id = state.cursor, table.enabledRow(id) != nil else {
      return []
    }
    var keys = [key(.enter, "open", .activate(id), 2)]
    if table.isMulti {
      let picks = Set(table.pickedIDs)
      var next = picks
      if picks.contains(id) {
        next.remove(id)
      } else {
        next.insert(id)
      }
      keys.append(
        key(.character(" "), "pick", .change(table.ordered(Array(next)), row: id), 2))
    }
    return keys
  }

  /// The keys of the buttons in the cursor row and in the selection bar.
  private var buttons: [KeyDeclaration] {
    var keys: [KeyDeclaration] = []
    let shown = geometry.map { geometry in
      var environment = EnvironmentValues()
      environment.charset = geometry.charset
      return TableDrawing(table, state: state, isFocused: true)
        .shownColumns(width: geometry.size.columns, in: environment)
    }
    func declare(_ button: TableButton, _ event: TableEvent) {
      guard !button.disabled else {
        return
      }
      for text in button.keys {
        guard let pattern = Self.pattern(text) else {
          continue
        }
        keys.append(
          KeyDeclaration(
            pattern, label: button.text ?? TableEvent.act(of: button).name,
            event: event.described, priority: 2, isDrawn: true))
      }
    }
    if let id = state.cursor, table.enabledRow(id) != nil,
      let row = table.rows.first(where: { $0.id == id })
    {
      for column in table.columns where shown?.contains(column.id) ?? true {
        if case .button(let button)? = row.cells[column.id]?.content {
          declare(button, .action(TableEvent.act(of: button), item: id))
        }
      }
    }
    let picks = table.pickedIDs
    if !picks.isEmpty {
      for button in table.bar {
        declare(button, .barAction(TableEvent.act(of: button), picks: picks))
      }
    }
    return keys
  }

  /// The rows of the table that show on screen, its view; `nil` before the first layout.
  private var viewRows: Int? {
    geometry.map {
      TableDrawing(table, state: state, isFocused: true).visibleRows(in: $0.visible)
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

  private func key(
    _ code: KeyCode, _ label: String, _ event: TableEvent, _ priority: Double
  ) -> KeyDeclaration {
    KeyDeclaration(
      KeyPattern(code), label: label, event: event.described, priority: priority)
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

  /// A page's move of `rows` rows, declared only where it goes somewhere.
  private func page(_ rows: Int, down: Bool) -> TableEvent? {
    guard let id = table.start(page: rows, down: down, from: state.cursor) else {
      return nil
    }
    return table.isSelectable ? .select(id) : .cursor(id)
  }
}
