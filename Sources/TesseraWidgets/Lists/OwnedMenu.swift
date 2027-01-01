import TesseraCore

/// What a person asks of a menu that a kind opens, moves in and closes by itself, by key or
/// by pointer: the same events both ways.
enum OwnedMenuEvent: Equatable, Sendable {
  /// A press that lands on the menu but on nothing it can act on, or a key that does
  /// nothing where it is pressed: taken, and nothing changes.
  case consume
  /// The menu of a tab bar's `More` item opens on the items with these ids, the ones the
  /// bar had no room for where it was pressed, or closes when `open` is false.
  case more(open: Bool, rows: [String])
  /// The cursor steps.
  case move(MenuCursor.Step)
  /// The cursor goes to the row with this id.
  case point(String)
  /// The item or row with this id is selected.
  case select(String)
  /// The menu of the group with this id opens, or closes when `open` is false.
  case toggle(String, open: Bool)

  /// The event as it describes.
  var described: DescribedEvent {
    switch self {
    case .consume:
      DescribedEvent(name: "consume")
    case .move(let step):
      DescribedEvent(name: "move", value: .name(Self.name(of: step)))
    case .point(let id):
      DescribedEvent(name: "point", value: .string(id))
    case .select(let id):
      DescribedEvent(name: "select", value: .string(id))
    case .toggle(let id, let open):
      DescribedEvent(
        name: "toggle", value: .record(["key": .string(id), "open": .bool(open)]))
    case .more(let open, let rows):
      DescribedEvent(
        name: "more",
        value: .record(
          rows.isEmpty
            ? ["open": .bool(open)]
            : ["open": .bool(open), "rows": .list(rows.map(DescriptionValue.string))]))
    }
  }

  /// The event `event` describes, `nil` for one such a kind does not take.
  init?(_ event: DescribedEvent) {
    switch (event.name, event.value) {
    case ("consume", nil):
      self = .consume
    case ("point", .string(let id)?):
      self = .point(id)
    case ("select", .string(let id)?):
      self = .select(id)
    case ("move", .name(let name)?):
      guard let step = Self.step(named: name) else {
        return nil
      }
      self = .move(step)
    case ("toggle", .record(let fields)?):
      guard case .string(let id)? = fields["key"], case .bool(let open)? = fields["open"]
      else {
        return nil
      }
      self = .toggle(id, open: open)
    case ("more", .record(let fields)?):
      guard case .bool(let open)? = fields["open"] else {
        return nil
      }
      var rows: [String] = []
      if case .list(let values)? = fields["rows"] {
        for value in values {
          guard case .string(let id) = value else {
            return nil
          }
          rows.append(id)
        }
      }
      self = .more(open: open, rows: rows)
    default:
      return nil
    }
  }

  static func name(of step: MenuCursor.Step) -> String {
    switch step {
    case .first: "first"
    case .last: "last"
    case .next: "next"
    case .previous: "previous"
    }
  }

  static func step(named name: String) -> MenuCursor.Step? {
    switch name {
    case "first": .first
    case "last": .last
    case "next": .next
    case "previous": .previous
    default: nil
    }
  }
}

/// What such a kind keeps for itself: which group is open once a person has opened or
/// closed one, and the row the cursor is on.
package struct OwnedMenuState: Equatable, Sendable {
  /// Whether a person has opened or closed a group, so `open` replaces the program's.
  package var hasOpened = false
  /// The id of the open group, after a person's change.
  package var open: String?
  /// The ids of the items the open `More` menu holds, empty while it is closed.
  package var more: [String]
  /// The id of the row the cursor is on in the open group.
  package var cursor: String?
  /// The group the program had open when a person last changed it: the program's `open`
  /// wins again once it differs from this.
  package var programOpen: String?

  package init(
    hasOpened: Bool = false, open: String? = nil, more: [String] = [],
    cursor: String? = nil, programOpen: String? = nil
  ) {
    self.hasOpened = hasOpened
    self.open = open
    self.more = more
    self.cursor = cursor
    self.programOpen = programOpen
  }

  /// Puts each id the state holds under its new text in `ids`, which is by the old one.
  mutating func rename(_ ids: [String: String]) {
    guard !ids.isEmpty else {
      return
    }
    self.open = self.open.map { ids[$0] ?? $0 }
    self.more = self.more.map { ids[$0] ?? $0 }
    self.cursor = self.cursor.map { ids[$0] ?? $0 }
    self.programOpen = self.programOpen.map { ids[$0] ?? $0 }
  }
}

/// What such a kind made of an event: its new state, and the id to tell the program.
struct OwnedMenuOutcome: Equatable, Sendable {
  var state: OwnedMenuState
  var selected: String?
  var isHandled = true
}

/// The menu a kind opens by itself: its groups with the ids of their rows, the ids it
/// selects without a menu, the ids its `More` item may hold, the group the program has
/// open and the row it points at.
struct OwnedMenuModel: Equatable, Sendable {
  /// A group with the ids of the rows of its menu, in order.
  struct Group: Equatable, Sendable {
    /// The group's id, empty for the `More` menu, which is no item.
    var id: String
    var rows: [String]
    /// Whether the group is the `More` menu, whose rows a person's press named.
    var isMore = false
  }

  var groups: [Group]
  /// The ids of the items selected without a menu, by a click or a key.
  var selectable: [String]
  /// The ids of the items a `More` menu may hold: every item but the active one, which
  /// always shows in the bar.
  var moreable: [String] = []
  /// The id of the group the program has open.
  var open: String?
  /// The id of the row the cursor starts on.
  var active: String?

  /// The group showing in `state`: the person's, once there is one, else the program's. A
  /// group with no rows has no menu to show.
  func openGroup(_ state: OwnedMenuState) -> Group? {
    if state.hasOpened, !state.more.isEmpty {
      return Group(id: "", rows: state.more, isMore: true)
    }
    let id = state.hasOpened ? state.open : open
    return id.flatMap { id in groups.first { $0.id == id && !$0.rows.isEmpty } }
  }

  /// `state` with what no longer exists dropped: an open group that is gone, a `More`
  /// menu whose items are all gone or active, or a program that has changed `open` since
  /// a person's choice, hands the choice back to the program; a `More` menu drops the
  /// items that are gone or active and lists the rest in the items' order, and a cursor on
  /// a row the open group lost starts over.
  func reconciled(_ state: OwnedMenuState) -> OwnedMenuState {
    var state = state
    if state.hasOpened, state.programOpen != open {
      return OwnedMenuState()
    }
    if state.hasOpened, let id = state.open, !groups.contains(where: { $0.id == id }) {
      return OwnedMenuState()
    }
    if !state.more.isEmpty {
      state.more = moreable.filter(Set(state.more).contains)
      if state.more.isEmpty {
        return OwnedMenuState()
      }
    }
    if let cursor = state.cursor, openGroup(state)?.rows.contains(cursor) != true {
      state.cursor = nil
    }
    return state
  }

  /// The index in `group` of the row the cursor is on in `state`: the row it names, else
  /// the `active` row, else the first.
  func cursorIndex(in group: Group, state: OwnedMenuState) -> Int? {
    let preferred =
      state.cursor.flatMap { group.rows.firstIndex(of: $0) }
      ?? active.flatMap { group.rows.firstIndex(of: $0) }
    return MenuCursor.start(on: preferred, enabled: group.rows.map { _ in true }).row
  }

  /// `state` after `event`, with the id to select: the one place such a kind changes.
  func applying(_ event: OwnedMenuEvent, to state: OwnedMenuState) -> OwnedMenuOutcome {
    var outcome = OwnedMenuOutcome(state: state)
    let group = openGroup(state)
    switch event {
    case .consume:
      break
    case .toggle(let id, let isOpen):
      guard groups.contains(where: { $0.id == id }),
        isOpen || (group?.id == id && group?.isMore == false)
      else {
        return unhandled(state)
      }
      outcome.state = OwnedMenuState(
        hasOpened: true, open: isOpen ? id : nil, programOpen: open)
    case .more(let isOpen, let rows):
      let held = rows.filter(Set(moreable).contains)
      guard isOpen ? !held.isEmpty : group?.isMore == true else {
        return unhandled(state)
      }
      outcome.state = OwnedMenuState(
        hasOpened: true, more: isOpen ? held : [], programOpen: open)
    case .move(let step):
      guard let group else {
        return unhandled(state)
      }
      let moved = MenuCursor(row: cursorIndex(in: group, state: state))
        .moved(step, enabled: group.rows.map { _ in true })
      outcome.state.cursor = moved.row.map { group.rows[$0] }
    case .point(let id):
      guard let group, group.rows.contains(id) else {
        return unhandled(state)
      }
      outcome.state.cursor = id
    case .select(let id):
      // Only a row of the open menu or an item is a choice. A choice closes the menu it
      // came from; any choice closes `More`, whose items the choice reorders.
      let isRow = group?.rows.contains(id) == true
      guard isRow || selectable.contains(id) else {
        return unhandled(state)
      }
      if let group, group.isMore || isRow {
        outcome.state = OwnedMenuState(hasOpened: true, open: nil, programOpen: open)
      }
      outcome.selected = id
    }
    return outcome
  }

  private func unhandled(_ state: OwnedMenuState) -> OwnedMenuOutcome {
    OwnedMenuOutcome(state: state, isHandled: false)
  }
}

extension SizeAwareView where Self: DescribedView {
  /// The part a menu's layer follows: the one named `label` while the width the control
  /// was laid out at has a cell of it, and `nil` past that width, so the menu hangs beside
  /// the whole control instead of closing with its title out of sight. A view that asks
  /// reads its laid-out size while the menu is open.
  func anchorPart(_ label: String?) -> String? {
    guard let label, let laidOut else {
      return label
    }
    let isShown = describedParts(in: laidOut.size, charset: laidOut.charset).contains {
      $0.label == label && $0.rect.origin.column < laidOut.size.columns
    }
    return isShown ? label : nil
  }
}
