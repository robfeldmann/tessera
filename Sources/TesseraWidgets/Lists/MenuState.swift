import TesseraCore

/// What an open menu keeps for itself: whether it shows, the row its cursor is on, and the
/// submenus the cursor is inside.
package struct MenuState: Equatable, Sendable {
  /// A submenu row the cursor is inside.
  struct Step: Equatable, Sendable {
    var id: String
    /// The row's place among the rows of its ring that can be chosen.
    var place: Int
  }

  package var isOpen = false
  /// Whether the open menu has had rows and been enabled, so taking either closes it.
  var isShown = false
  /// The `open` the menu was last given, which wins when it changes.
  var programOpen: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The `active` the cursor was last moved to.
  var active: String?
  /// The submenu rows the cursor is inside, outermost first.
  var path: [Step] = []
  /// The id of the row the cursor is on.
  package var cursor: String?
  /// The cursor's place among the rows that can be chosen, where it goes when its row is
  /// gone.
  var cursorPlace = 0
  /// Whether the submenu of the cursor's row shows.
  var isPeeking = true
  /// Counts the keys taken in the open menu, each of which brings the lit rows into
  /// sight, even one that leaves the cursor where it is.
  var keyMoves = 0

  /// Whether the cursor is inside a submenu.
  var isInSubmenu: Bool { !path.isEmpty }

  package init() {}

  /// Every row of `items` and of the submenus of their enabled rows.
  static func rows(under items: [MenuEntry]) -> [MenuRowFacts] {
    rows(of: items).flatMap { [$0] + ($0.isDisabled ? [] : rows(under: $0.items)) }
  }

  /// The rows of `items` and of all their submenus that have no submenu, each disabled where
  /// it or a row it is under is.
  static func leaves(
    under items: [MenuEntry], isDisabled: Bool = false
  ) -> [MenuRowFacts] {
    rows(of: items).flatMap { facts in
      var facts = facts
      facts.isDisabled = facts.isDisabled || isDisabled
      return facts.items.isEmpty
        ? [facts] : leaves(under: facts.items, isDisabled: facts.isDisabled)
    }
  }

  /// The ``leaves(under:isDisabled:)`` that run an act: the enabled ones.
  static func runnableRows(under items: [MenuEntry]) -> [MenuRowFacts] {
    leaves(under: items).filter { !$0.isDisabled }
  }

  /// The row of `items` the act `event` runs, `nil` when there is none.
  static func runnableRow(
    _ event: DescribedEvent, under items: [MenuEntry]
  ) -> MenuRowFacts? {
    let rows = runnableRows(under: items)
    let act = event.action(among: rows.map(\.action))
    return rows.first { $0.action == act }
  }

  /// The rows of one ring.
  private static func rows(of items: [MenuEntry]) -> [MenuRowFacts] {
    items.compactMap { item in
      guard case .row(let facts) = item.shape else {
        return nil
      }
      return facts
    }
  }

  // swiftlint:disable discouraged_optional_collection
  /// The ids of the submenu rows that lead to the row with id `id`, `nil` when there is no
  /// such row.
  private static func lead(to id: String, in items: [MenuEntry]) -> [String]? {
    for facts in rows(of: items) {
      if facts.id == id {
        return []
      }
      if !facts.isDisabled, let lead = lead(to: id, in: facts.items) {
        return [facts.id] + lead
      }
    }
    return nil
  }
  // swiftlint:enable discouraged_optional_collection

  /// The entries of the ring the cursor is in.
  private func ring(of items: [MenuEntry]) -> [MenuEntry] {
    path.reduce(items) { items, step in
      Self.rows(of: items).first { $0.id == step.id }?.items ?? items
    }
  }

  private func enabled(in items: [MenuEntry]) -> [MenuRowFacts] {
    Self.rows(of: ring(of: items)).filter { !$0.isDisabled }
  }

  /// The row the cursor is on.
  private func cursorRow(of items: [MenuEntry]) -> MenuRowFacts? {
    enabled(in: items).first { $0.id == cursor }
  }

  /// Whether the cursor is on a row with a submenu.
  func opensSubmenu(of items: [MenuEntry]) -> Bool {
    !(cursorRow(of: items)?.items.isEmpty ?? true)
  }

  /// Whether a submenu shows.
  func showsSubmenu(of items: [MenuEntry]) -> Bool {
    !path.isEmpty || isPeeking && opensSubmenu(of: items)
  }

  /// The rings the menu shows: its own, then each submenu open from it.
  func levels(of items: [MenuEntry]) -> [MenuLevel] {
    var levels: [MenuLevel] = []
    var ring = items
    for step in path {
      guard let facts = Self.rows(of: ring).first(where: { $0.id == step.id }) else {
        break
      }
      levels.append(
        MenuLevel(
          items: ring, cursor: step.id, isCursorInSubmenu: true, keyMoves: keyMoves))
      ring = facts.items
    }
    levels.append(MenuLevel(items: ring, cursor: cursor, keyMoves: keyMoves))
    if isPeeking, let facts = cursorRow(of: items), !facts.items.isEmpty {
      levels.append(MenuLevel(items: facts.items, cursor: nil, keyMoves: keyMoves))
    }
    return levels
  }

  mutating func setOpen(_ isOpen: Bool) {
    self.isOpen = isOpen
    path = []
    cursor = nil
    cursorPlace = 0
    active = nil
    isPeeking = true
    isShown = false
  }

  /// Brings the state in line with the menu's rows, its `open` and its `active`, and
  /// closes a menu that showed and is now disabled or has no rows, unless its `open` is
  /// bound, which it follows whatever a person does. `isDisabled` is `nil`
  /// while it is not yet known, and the menu has not shown until it is.
  mutating func reconcile(
    items: [MenuEntry],
    isOpen programOpen: Bool?,  // swiftlint:disable:this discouraged_optional_boolean
    isBound: Bool = false,
    active: String?,
    isDisabled: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  ) {
    if self.programOpen != programOpen || isBound {
      self.programOpen = programOpen
      if let programOpen, programOpen != isOpen {
        setOpen(programOpen)
      }
    }
    guard isOpen else {
      return
    }
    guard !items.isEmpty, isDisabled != true else {
      // One that never showed waits for its rows.
      if isShown, !isBound {
        setOpen(false)
      }
      return
    }
    isShown = isDisabled == false
    if self.active != active {
      self.active = active
      if let active, let lead = Self.lead(to: active, in: items) {
        path = lead.map { Step(id: $0, place: 0) }
        cursor = active
        isPeeking = true
      }
    }
    // A submenu whose row is gone or can no longer be chosen closes, and the cursor goes
    // to the row, or to the place it had.
    var ring = items
    for (depth, step) in path.enumerated() {
      let rows = Self.rows(of: ring)
      guard
        let facts = rows.first(where: { $0.id == step.id }), !facts.isDisabled,
        !facts.items.isEmpty
      else {
        path.removeSubrange(depth...)
        cursor = step.id
        cursorPlace = step.place
        break
      }
      path[depth].place =
        rows.filter { !$0.isDisabled }.firstIndex { $0.id == step.id } ?? 0
      ring = facts.items
    }
    let enabled = enabled(in: items)
    if let index = enabled.firstIndex(where: { $0.id == cursor }) {
      cursorPlace = index
    } else {
      let place = cursor == nil ? 0 : min(cursorPlace, max(enabled.count - 1, 0))
      cursor = enabled.indices.contains(place) ? enabled[place].id : nil
      cursorPlace = place
    }
  }

  /// Moves the cursor a step, round from the last row to the first and back.
  mutating func move(_ step: MenuCursor.Step, of items: [MenuEntry]) {
    let enabled = enabled(in: items)
    let current = enabled.firstIndex { $0.id == cursor }
    let index =
      switch step {
      case .first: 0
      case .last: enabled.count - 1
      case .next: current.map { ($0 + 1) % enabled.count } ?? 0
      case .previous:
        current.map { ($0 + enabled.count - 1) % enabled.count } ?? enabled.count - 1
      }
    put(index, among: enabled)
  }

  /// Moves the cursor `rows` rows, stopping at the first and the last.
  mutating func move(by rows: Int, of items: [MenuEntry]) {
    let enabled = enabled(in: items)
    let current = enabled.firstIndex { $0.id == cursor } ?? 0
    put(min(max(current + rows, 0), enabled.count - 1), among: enabled)
  }

  private mutating func put(_ index: Int, among enabled: [MenuRowFacts]) {
    guard enabled.indices.contains(index) else {
      return
    }
    cursor = enabled[index].id
    cursorPlace = index
    isPeeking = true
  }

  /// Puts the cursor on the row the pointer is over, in whichever ring shows it. Coming
  /// back to the row of a submenu takes the cursor out of the submenu, which stays open.
  mutating func point(at id: String, of items: [MenuEntry]) {
    for (depth, level) in levels(of: items).enumerated()
    where Self.rows(of: level.items).contains(where: { $0.id == id && !$0.isDisabled }) {
      path.removeSubrange(min(depth, path.count)...)
      // A ring that only peeks is that of the cursor's row.
      if depth > path.count, let cursor {
        path.append(Step(id: cursor, place: cursorPlace))
      }
      cursor = id
      cursorPlace = enabled(in: items).firstIndex { $0.id == id } ?? 0
      isPeeking = true
      return
    }
  }

  /// Moves the cursor into the submenu of its row.
  mutating func enterSubmenu(of items: [MenuEntry]) {
    guard let facts = cursorRow(of: items), !facts.items.isEmpty else {
      return
    }
    path.append(Step(id: facts.id, place: cursorPlace))
    cursor = nil
    cursorPlace = 0
    move(.first, of: items)
  }

  /// Closes the deepest submenu that shows; a cursor inside it goes back to its row.
  mutating func closeSubmenu(of items: [MenuEntry]) {
    if !(isPeeking && opensSubmenu(of: items)) {
      guard !path.isEmpty else {
        return
      }
      cursor = path.removeLast().id
      cursorPlace = enabled(in: items).firstIndex { $0.id == cursor } ?? 0
    }
    isPeeking = false
  }

  /// Opens the submenu of the row with id `id` and goes into it, or leaves it when the
  /// cursor is already inside.
  mutating func toggleSubmenu(of id: String, in items: [MenuEntry]) {
    if let depth = path.firstIndex(where: { $0.id == id }) {
      path.removeSubrange(depth...)
      cursor = id
      cursorPlace = enabled(in: items).firstIndex { $0.id == id } ?? 0
      isPeeking = false
      return
    }
    point(at: id, of: items)
    enterSubmenu(of: items)
  }
}
