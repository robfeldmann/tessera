import TesseraCore

// MARK: - Rows of a program's values

/// The rows of a ``SearchPanel`` with the type of their values erased, as the panel's node
/// remembers them.
///
/// The values are only hashed and compared, and only by the graph's passes, which run one
/// at a time.
struct SearchPanelRows: Equatable, @unchecked Sendable {
  private let list: any SearchPanelRowList

  init<Value>(_ items: [SearchPanelItem<Value>]) {
    list = SearchPanelItems(items: items)
  }

  static func == (left: Self, right: Self) -> Bool {
    left.list.isSame(as: right.list)
  }

  /// The rows as they are drawn and sent, each with an id of its own.
  func named(keeping memory: [ValueKey: PickerName]) -> SearchPanelNames {
    list.named(keeping: memory, for: self)
  }
}

private protocol SearchPanelRowList {
  func isSame(as other: any SearchPanelRowList) -> Bool
  func named(
    keeping memory: [ValueKey: PickerName], for source: SearchPanelRows
  ) -> SearchPanelNames
}

private struct SearchPanelItems<Value: Hashable>: SearchPanelRowList {
  let items: [SearchPanelItem<Value>]

  /// The headers and the rows in the order shown, empty when no row names a section.
  private static func order(_ rows: [SearchPanelRow], sections: [String?])
    -> [SearchPanelOrder]
  {
    guard sections.contains(where: { $0 != nil }) else {
      return []
    }
    var order: [SearchPanelOrder] = []
    var last: String?
    var count = 0
    for (section, row) in zip(sections, rows) {
      if let section, section != last {
        last = section
        count += 1
        order.append(.group("\(count)", label: section))
      }
      order.append(.item(row.id))
    }
    return order
  }

  func isSame(as other: any SearchPanelRowList) -> Bool {
    (other as? Self)?.items == items
  }

  func named(
    keeping memory: [ValueKey: PickerName], for source: SearchPanelRows
  ) -> SearchPanelNames {
    let isTree = items.contains(where: \.isBranch)
    var levels: [Int] = []
    let items = isTree ? flattened(levels: &levels) : items
    let keys = items.map { ValueKey(value: $0.value) }
    var isNamedByLabel = false
    let bases = items.map { item in
      if let text = item.ownText {
        return text
      }
      isNamedByLabel = true
      return item.row.label.plainText
    }
    var memory = memory
    let texts: [String]
    if isNamedByLabel {
      let names = PickerNames(
        zip(keys, bases).map { PickerIdentity(value: $0, base: $1, text: $1) },
        keeping: memory)
      texts = names.texts
      memory = names.memory
    } else {
      var names = PickerTexts()
      texts = names.claim(bases)
    }
    var rows = isTree ? zip(items, levels).map { $0.row(at: $1) } : items.map(\.row)
    for index in rows.indices {
      rows[index].id = texts[index]
    }
    return SearchPanelNames(
      source: source, rows: rows, isTree: isTree,
      order: Self.order(
        rows,
        sections: items.indices.map { isTree && levels[$0] > 0 ? nil : items[$0].section }
      ),
      keys: keys, memory: memory)
  }

  /// The rows with each one's children after it, and in `levels` how deep each stands.
  private func flattened(levels: inout [Int]) -> [SearchPanelItem<Value>] {
    var flat: [SearchPanelItem<Value>] = []
    var rest = items.reversed().map { (item: $0, level: 0) }
    while let (item, level) = rest.popLast() {
      flat.append(item)
      levels.append(level)
      rest += item.children.reversed().map { ($0, level + 1) }
    }
    return flat
  }
}

/// The ids by which a panel sends, draws and answers the rows of a program's own values.
///
/// It is built when the rows change and never by a key. Two are equal when they are the
/// same one.
final class SearchPanelNames: Equatable, Sendable {
  let source: SearchPanelRows
  let rows: [SearchPanelRow]
  let isTree: Bool
  let order: [SearchPanelOrder]
  /// What each row that only its value tells apart was last called.
  let memory: [ValueKey: PickerName]
  /// The value of each row, in the order of ``rows``.
  let keys: [ValueKey]
  /// The place of each row, by its id.
  private let places: [String: Int]
  private let ids: [ValueKey: String]

  init(
    source: SearchPanelRows, rows: [SearchPanelRow], isTree: Bool,
    order: [SearchPanelOrder], keys: [ValueKey],
    memory: [ValueKey: PickerName]
  ) {
    self.source = source
    self.rows = rows
    self.isTree = isTree
    self.order = order
    self.keys = keys
    self.memory = memory
    places = Dictionary(uniqueKeysWithValues: rows.indices.map { (rows[$0].id, $0) })
    ids = Dictionary(zip(keys, rows.lazy.map(\.id))) { first, _ in first }
  }

  static func == (left: SearchPanelNames, right: SearchPanelNames) -> Bool {
    left === right
  }

  func place(of id: String?) -> Int? {
    id.flatMap { places[$0] }
  }

  func key(of id: String?) -> ValueKey? {
    place(of: id).map { keys[$0] }
  }

  func id(of key: ValueKey) -> String? {
    ids[key]
  }
}

// MARK: - The program's side of a panel

/// The values of the branches a program holds expanded, as one to compare, and each by itself.
struct SearchPanelExpanded {
  let all: ValueKey
  let values: () -> Set<ValueKey>
}

/// What a ``SearchPanel`` tells its ``SearchPanelControl`` of the program it is written in,
/// which knows a row by its value. A host, which knows a row by its id, has none.
struct SearchPanelProgram {
  /// Who holds the selection.
  enum Selection {
    /// The panel, for a program that gave none.
    case panel
    /// The program: the value it has selected now. A constant one never changes.
    case program(ValueKey?, isConstant: Bool)
  }

  let rows: SearchPanelRows
  let selection: Selection
  var current: [ValueKey] = []
  /// The program's text in the search field, `nil` when the panel holds it.
  var query: String?
  /// Reads that text anew, right after an edit was written to it.
  var readQuery: (() -> String)?
  /// Whether that text never changes.
  var isQueryConstant = false
  /// The text the rows are the matches of, when the program does the matching.
  var matched: String?
  /// Whether the program does anything with a row a person chose.
  var isActivated = false
  /// Reads anew which branches the program holds expanded, `nil` when the panel does.
  var readExpanded: (() -> SearchPanelExpanded)?
  /// Expands a branch of the program's, or closes it.
  var expand: ((ValueKey, Bool) -> Void)?
  /// Whether those branches never change.
  var isExpandedConstant = false
  /// Tells the program of the row a person selected.
  let select: (ValueKey) -> Void
  /// Tells the program of the row a person chose.
  let activate: (ValueKey) -> Void
  /// Does the action at a place in the bar, on a row.
  let act: (Int, ValueKey?) -> Void

  /// What the action at a place in the bar asks about a row first, `nil` when it does not.
  var question: ((Int, ValueKey) -> String?)?
  var scope: SearchPanelChoice?
  var tab: SearchPanelChoice?

  var isInert: Bool {
    if case .program(_, isConstant: true) = selection { true } else { false }
  }
}

/// One of the two buttons of a question.
enum SearchPanelAnswer: Equatable, Sendable {
  case keep
  case yes
}

/// What the node of a panel keeps of the program it is written in.
struct SearchPanelProgramState: Equatable, Sendable {
  /// A question an action asks before it is done.
  struct Asking: Equatable, Sendable {
    let confirm: SearchPanelConfirm
    let action: String
    /// The actions with its label. An action has no name but that, and its id numbers those
    /// of one label, so another takes the id when one of them goes.
    let namesakes: [SearchPanelButton]
    /// The row it is about.
    let row: ValueKey
    /// The button Enter presses, which the arrows change, for a question that Enter may have
    /// opened: a key that is held must not answer it. `nil` where Enter says yes.
    var answer: SearchPanelAnswer?
  }

  var names: SearchPanelNames?
  /// The value the panel holds selected, for a program that gave no selection.
  var held: ValueKey?
  /// The value selected when the rows were last looked at, and the id it had. A row that
  /// went keeps its id here, which says whose place another takes.
  var selected: ValueKey?
  var selection: String?
  var current: [String] = []
  /// The branches that are expanded, by value: one whose row goes and comes back is so still.
  var expanded: Set<ValueKey> = []
  /// What the program last said of them.
  var expandedSent: ValueKey?
  /// The rows of ``expanded``.
  private(set) var expandedIDs: [String: Bool] = [:]
  /// Whether the rows are the matches of a text, which stand in expanded branches.
  var isSearched = false
  /// The question that is open.
  var asking: Asking?

  mutating func nameExpanded() {
    expandedIDs.removeAll(keepingCapacity: true)
    for key in expanded {
      if let id = names?.id(of: key) {
        expandedIDs[id] = true
      }
    }
  }
}

extension SearchPanelControl {
  /// The acts of the sheet itself, none of which can be the id of an action.
  static var ownActs: [String] {
    ["cancel", "clear", "close", "confirm", "ok", "scope", "strip", "tab", "toggle"]
  }

  /// Whether the rows are the matches of an earlier text than the one in the search field.
  func isBehind(_ state: SearchPanelViewState) -> Bool {
    program?.matched.map { $0 != state.query } ?? false
  }

  /// Shows what the node keeps of the program: the rows and the selection by their ids.
  mutating func show(_ kept: SearchPanelProgramState, query: String) {
    guard let program, let names = kept.names else {
      return
    }
    items = names.rows
    order = names.order
    if names.isTree {
      layout = .tree
    }
    selection = kept.selection
    current = kept.current
    self.query = query
    confirm = kept.asking?.confirm
    // A total says that the program does the matching.
    total = program.matched == nil ? nil : names.rows.count
  }

  /// Tells the program that the row `id` was selected.
  func tellSelected(_ id: String, _ state: inout SearchPanelViewState) {
    selected?(id)
    guard let program, let names = state.program.names, let place = names.place(of: id)
    else {
      return
    }
    if case .panel = program.selection {
      state.program.held = names.keys[place]
    }
    program.select(names.keys[place])
  }

  /// Tells the program that the row `id` was chosen.
  func tellActivated(_ id: String, _ state: SearchPanelViewState) {
    activated?(id)
    if let program, let key = state.program.names?.key(of: id) {
      program.activate(key)
    }
  }

  /// Tells the program that the action `id` was taken on the row `row`.
  func tellActed(_ id: String, on row: ValueKey?) {
    acted?(id)
    if let program, let action = actions.firstIndex(where: { $0.id == id }) {
      program.act(action, row)
    }
  }

  /// The actions with the label of `action`, whatever they look like for now.
  func namesakes(of action: SearchPanelButton) -> [SearchPanelButton] {
    actions.filter { $0.label == action.label }.map { button in
      var button = button
      button.disabled = nil
      button.isOn = false
      return button
    }
  }

  /// Opens the question the action `id` of a program asks about the row the keys are on.
  /// Answers whether it asks one. The question starts on the button that keeps the row when
  /// Enter opened it or could have.
  func ask(_ id: String, byEnter: Bool, _ state: inout SearchPanelViewState) -> Bool {
    guard let program, let row = state.pending,
      let key = state.program.names?.key(of: row),
      let place = actions.firstIndex(where: { $0.id == id }),
      let text = program.question?(place, key)
    else {
      return false
    }
    let action = actions[place]
    let confirm = SearchPanelConfirm(text, label: action.label)
    state.program.asking = .init(
      confirm: confirm, action: id, namesakes: namesakes(of: action), row: key,
      answer: byEnter || action.isEnter ? .keep : nil)
    state.question = .init(sent: confirm, row: row)
    state.awaitsMatch = false
    state.keyMoves &+= 1
    return true
  }
}

extension SearchPanelViewState {
  /// Takes in the rows, the selection and the query of `program`.
  mutating func take(_ program: SearchPanelProgram) {
    let hasNewRows = self.program.names?.source != program.rows
    if hasNewRows {
      let memory = self.program.names?.memory ?? [:]
      self.program.names = program.rows.named(keeping: memory)
    }
    takeExpanded(program, hasNewRows: hasNewRows)
    self.program.isSearched = program.matched?.isEmpty == false
    let selected =
      switch program.selection {
      case .panel: self.program.held
      case .program(let value, _): value
      }
    let id = selected.flatMap { self.program.names?.id(of: $0) }
    if id != nil || selected != self.program.selected {
      self.program.selection = id
    }
    self.program.selected = selected
    self.program.current = program.current.compactMap { self.program.names?.id(of: $0) }
    query = program.query ?? query
  }

  /// Takes in which branches of `program` are expanded.
  mutating func takeExpanded(_ program: SearchPanelProgram, hasNewRows: Bool = false) {
    let sent = program.readExpanded?()
    let isSame = sent?.all == self.program.expandedSent
    if let sent, !isSame {
      self.program.expandedSent = sent.all
      self.program.expanded = sent.values()
    }
    if hasNewRows || !isSame {
      self.program.nameExpanded()
    }
  }

  /// Expands the branch `id` of `program`, or closes it. A program has the last word.
  mutating func expand(
    _ id: String, _ isExpanded: Bool, in program: SearchPanelProgram
  ) {
    guard let key = self.program.names?.key(of: id) else {
      return
    }
    if let expand = program.expand {
      expand(key, isExpanded)
      takeExpanded(program)
      return
    }
    if isExpanded {
      self.program.expanded.insert(key)
    } else {
      self.program.expanded.remove(key)
    }
    self.program.nameExpanded()
  }
}
