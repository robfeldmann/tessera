@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// How a ``Tree`` tells a folder from a file where the icon has no glyph.
@_spi(Looks) public enum TreeFoldersLook: KindLook {
  /// The icon slot stays blank; a folder with items reads by its chevron.
  case blankSlot
  /// A `/` ends the label of every folder, with or without items, so an empty folder
  /// reads as one.
  case trailingSlash
}

/// A tree of items that fold: files, folders, anything nested (`tree`).
///
/// One row for each visible item, indented by depth, with a chevron on every item that has
/// children. The tree has no selection, only a cursor that the keys act on: `↓` and `↑`
/// move it, `→` opens a closed parent or steps into an open one, `←` closes an open parent
/// or steps out to its parent, and `Enter` and `Space` toggle it. Opening or closing a
/// parent calls ``onToggle(_:)``, and a click on a row's chevron does the same.
///
/// The tree is as tall as its visible rows unless it is offered less height. Then it draws
/// the rows around its cursor, which it keeps in view as the cursor moves, as a parent
/// folds or unfolds and as the height changes, beside a scroll mark in its last column. A
/// turn of the wheel scrolls three rows and leaves the cursor where it is, `PageUp` and
/// `PageDown` move the cursor by the rows in view less one, and a press lands on the row
/// drawn under it.
///
/// The tree keeps the cursor itself, starting on the first row, and says nothing of it. A
/// program that wants to know where it is states it with ``cursor(_:)`` and hears every
/// move in ``onCursor(_:)``: the tree then never writes the cursor, it sends the row a
/// key or a click moves to and draws the bar where the program states it, and a program
/// that removes or folds away the cursor's row states the next one in the same update. A
/// program that draws anything from the cursor owns it. A fold that lands the cursor on
/// its row, such as a click on a chevron, sends the cursor first and the toggle after.
@_spi(Kinds) public struct Tree: InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "tree" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("nodes", \.nodes)
    ]
  }

  /// The top-level items.
  public var nodes: [TreeNode]

  /// What the tree keeps for itself between events: its cursor, its folds and how far its
  /// rows are scrolled. The graph holds it for the node and writes it before anything
  /// reads the tree.
  package var viewState = TreeState()
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// Where the graph last laid the tree out: its size and the part of it on screen.
  package var laidOut: LaidOutGeometry?

  private var toggle: ((String, Bool) -> Void)?

  private var cursorMoved: ((String) -> Void)?

  private var activateAction: ((String) -> Void)?

  /// The id of the item the cursor is on, as the program states it, when it owns the
  /// cursor.
  private var cursor: String?

  /// Whether the program owns the cursor, which it then states with ``cursor(_:)``.
  private var ownsCursor = false

  /// Who owns the cursor, and the item it is on when the program does.
  private var source: TreeCursorSource {
    ownsCursor ? .stated(cursor) : .kept
  }

  package var takesFocus: Bool {
    true
  }

  package var keyBindings: [KeyDeclaration] {
    let state = viewState.reconciled(with: nodes)
    let rows = TreeRow.visible(of: nodes, open: state.open)
    guard !rows.isEmpty else {
      return []
    }
    let shown = state.shownCursor(for: source, in: nodes)
    let index = shown.flatMap { id in rows.firstIndex { $0.id == id } }
    // A cursor the program owns moves only where the program hears it.
    let moves = !ownsCursor || cursorMoved != nil
    var keys: [KeyDeclaration] = []
    func key(
      _ code: KeyCode, _ label: String, _ event: TreeEvent, _ priority: KeyLegendPriority,
      isListed: Bool = true
    ) {
      keys += RowKeys.declarations(
        code, label: label, event: event.described, priority: priority,
        isListed: isListed)
    }
    // A move past the first or the last row moves nothing: it stays, unless the wheel
    // scrolled the cursor out of view, which the move then shows.
    func cursor(at target: Int) -> TreeEvent {
      let row = min(max(target, 0), rows.count - 1)
      if row == index, !cursorIsHidden(row, in: state, count: rows.count) {
        return .stay
      }
      return .cursor(rows[row].id)
    }
    // A page moves the cursor by the rows in view less one, when some row is out of view;
    // at the last or the first row it only shows a cursor the wheel scrolled away.
    func pages() {
      guard let view = viewRows(of: state, count: rows.count), view < rows.count else {
        return
      }
      let step = max(view - 1, 1)
      for (code, down) in [(KeyCode.pageUp, false), (.pageDown, true)] {
        let target = RowCursor.target(
          down ? .pageDown(step) : .pageUp(step), from: index,
          enabled: Array(repeating: true, count: rows.count))
        if let target {
          key(
            code, wording.legend.page, .page(rows[target].id, rows: down ? step : -step),
            530)
        } else if let index, cursorIsHidden(index, in: state, count: rows.count) {
          key(code, wording.legend.page, .cursor(rows[index].id), 530)
        }
      }
    }
    guard let index else {
      // No row carries the cursor: a move comes to the first row, or to the last one
      // from `↑`.
      if moves {
        key(.up, wording.legend.move, cursor(at: rows.count - 1), 550)
        key(.down, wording.legend.move, cursor(at: 0), 550)
        key(.home, "first", cursor(at: 0), 510, isListed: false)
        key(.end, "last", cursor(at: rows.count - 1), 510, isListed: false)
        pages()
      }
      return keys
    }
    let row = rows[index]
    if moves {
      key(.up, wording.legend.move, cursor(at: index - 1), 550)
      key(.down, wording.legend.move, cursor(at: index + 1), 550)
      key(.home, "first", cursor(at: 0), 510, isListed: false)
      key(.end, "last", cursor(at: rows.count - 1), 510, isListed: false)
      pages()
    }
    if row.isParent {
      if row.isOpen {
        if moves {
          key(.right, wording.legend.openBranch, cursor(at: index + 1), 520)
        }
        key(.left, wording.legend.openBranch, .fold(row.id, collapsed: true), 520)
      } else {
        key(.right, wording.legend.openBranch, .fold(row.id, collapsed: false), 520)
      }
      key(.enter, "toggle", .fold(row.id, collapsed: row.isOpen), 520, isListed: false)
      key(
        .character(" "), "toggle", .fold(row.id, collapsed: row.isOpen), 520,
        isListed: false)
    }
    if !row.isParent, activateAction != nil {
      key(.enter, wording.legend.open, .activate(row.id), 535)
    }
    if moves, !(row.isParent && row.isOpen), let parent = row.parent {
      key(.left, wording.legend.out, .cursor(parent), 520)
    }
    return keys
  }

  package var pointerEvents: PointerInterest {
    [.hover, .presses, .wheel]
  }

  /// The cursor's move to the first row, sent as focus arrives while the program owns the
  /// cursor, hears its moves, and states no row that shows, so the focused tree shows
  /// where it stands; the first Down sends the same. A tree that keeps its cursor itself
  /// has it on a row from the start, and sends nothing.
  package var focusEvent: DescribedEvent? {
    guard ownsCursor, cursorMoved != nil else {
      return nil
    }
    let state = viewState.reconciled(with: nodes)
    guard state.shownCursor(for: source, in: nodes) == nil,
      let first = TreeRow.visible(of: nodes, open: state.open).first
    else {
      return nil
    }
    return TreeEvent.cursor(first.id).described
  }

  package var stateDescription: [String: DescriptionValue] {
    let state = settled(viewState)
    let rows = TreeRow.visible(of: nodes, open: state.open)
    var description: [String: DescriptionValue] = [
      "open": .list(
        state.open.filter(\.value).keys.sorted().map(DescriptionValue.string)),
      "content": .integer(rows.count),
      "wheeled": .bool(state.wheeled),
    ]
    // The rows in view in the last layout, which can differ from the offset kept when the
    // layout scrolled them to the cursor: a view writes no state after layout.
    let window = window(state)
    description["scroll"] = .integer(window?.first ?? state.scroll.offset)
    description["viewport"] = .integer(window?.count ?? rows.count)
    if let cursor = state.shownCursor(for: source, in: nodes) {
      description["cursor"] = .string(cursor)
      if let index = rows.firstIndex(where: { $0.id == cursor }) {
        description["selectedRow"] = .integer(index)
      }
    }
    return description
  }

  public var body: some View {
    EnvironmentReader { environment in
      TreeLeaf(
        drawing: TreeDrawing(
          nodes: nodes, state: viewState, source: source,
          isFocused: environment.isFocused))
    }
  }

  /// A tree of the top-level items `nodes`.
  public init(_ nodes: [TreeNode]) {
    self.nodes = nodes
  }

  /// This tree calling `action` with an item's id and whether it is now collapsed when a
  /// reader opens or closes it.
  public func onToggle(_ action: @escaping (_ id: String, _ collapsed: Bool) -> Void)
    -> Self
  {
    var copy = self
    copy.toggle = action
    return copy
  }

  /// This tree with its cursor on the item whose id is `id`, which the program now owns.
  ///
  /// The tree draws the bar on that item and never moves it itself: a key or a click
  /// that asks for another row calls ``onCursor(_:)``, and the bar follows once the
  /// program states that row. An item that is not in the tree, or `nil`, draws no bar; an
  /// item that a closed parent hides draws it on the nearest parent that shows.
  public func cursor(_ id: String?) -> Self {
    var copy = self
    copy.cursor = id
    copy.ownsCursor = true
    return copy
  }

  /// This tree calling `action` with the id of the item a reader's key or click asks the
  /// cursor to come to rest on, when the program owns the cursor (``cursor(_:)``) and the
  /// item is not the one it states.
  ///
  /// A tree whose cursor the program does not own sends nothing. The keys that move the
  /// cursor are declared only where this is set; the keys that open and close a parent
  /// are declared either way.
  public func onCursor(_ action: @escaping (_ id: String) -> Void) -> Self {
    var copy = self
    copy.cursorMoved = action
    return copy
  }

  /// This tree calling `action` with the id of the item without children that a reader
  /// activates: by `Enter` on its row, or by the pointer, on the second press of a double
  /// press, or on the release of a single press under ``RowActivation/firstPress``
  /// (`rowActivates(on:)`).
  ///
  /// The cursor comes to the item first, so a program that owns the cursor hears
  /// ``onCursor(_:)`` before `action` when it states another row. An item with children
  /// never activates: the same presses fold or unfold it. `Enter` on an item without
  /// children is declared only where this is set.
  public func onActivate(_ action: @escaping (_ id: String) -> Void) -> Self {
    var copy = self
    copy.activateAction = action
    return copy
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    var parts: [DescribedPart] = []
    let rows = TreeRow.visible(of: nodes, open: viewState.open)
    var environment = EnvironmentValues()
    environment.charset = charset
    let drawing = TreeDrawing(
      nodes: nodes, state: viewState, source: source, isFocused: true)
    let window = drawing.window(height: size.rows)
    let width = drawing.rowsWidth(size.columns, in: window)
    for (index, row) in rows.enumerated().dropFirst(window.first).prefix(window.count) {
      let line = index - window.first
      let label = row.label.labelText ?? row.id
      // A press on the chevron folds the row, so the row part names the cell of its label,
      // or the gutter when the width leaves no room for the label.
      let chevron = TreeDrawing.gutter + TreeDrawing.indent * row.depth
      let labelColumn = chevron + TreeDrawing.indent
      parts.append(
        DescribedPart(
          role: "treeRow", label: label,
          rect: Rect(column: 0, row: line, columns: width, rows: 1),
          props: [
            "id": .string(row.id), "depth": .integer(row.depth),
            "open": .bool(row.isOpen),
          ],
          press: .cell(
            TerminalPosition(
              column: labelColumn < width ? labelColumn : 0, row: line))))
      if row.isParent {
        parts.append(
          DescribedPart(
            role: "treeFold", label: label,
            rect: Rect(column: chevron, row: line, columns: TreeDrawing.indent, rows: 1),
            props: ["id": .string(row.id), "open": .bool(row.isOpen)],
            press: .cell(TerminalPosition(column: chevron, row: line))))
      }
    }
    return parts
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let drawing = TreeDrawing(
      nodes: nodes, state: viewState, source: source, isFocused: true)
    let window = drawing.window(height: pointer.size.rows)
    switch pointer.kind {
    case .press(.left), .release(.left), .release(nil):
      break
    case .scroll(let direction):
      guard window.overflows else {
        return nil
      }
      switch direction {
      case .down: return TreeEvent.scroll(ListScroll.wheelRows).described
      case .up: return TreeEvent.scroll(-ListScroll.wheelRows).described
      default: return nil
      }
    default:
      return nil
    }
    let rows = TreeRow.visible(of: nodes, open: viewState.open)
    let width = drawing.rowsWidth(pointer.size.columns, in: window)
    // The row drawn at a cell, and whether the cell is its chevron.
    func target(at position: TerminalPosition) -> (row: TreeRow, isChevron: Bool)? {
      guard (0..<window.count).contains(position.row), position.column < width else {
        return nil
      }
      let row = rows[window.first + position.row]
      let chevron = TreeDrawing.gutter + TreeDrawing.indent * row.depth
      let isChevron =
        row.isParent && (chevron..<chevron + TreeDrawing.indent).contains(position.column)
      return (row, isChevron)
    }
    guard let (row, isChevron) = target(at: pointer.position) else {
      return nil
    }
    // What activating the row does: an item with children folds or unfolds, as `Enter`
    // does there.
    let activation =
      row.isParent ? TreeEvent.fold(row.id, collapsed: row.isOpen) : .activate(row.id)
    if case .release = pointer.kind {
      // Under `firstPress` the release of a single press on a label activates its row
      // when the press moved the cursor to that row, whatever moved since; a press on a
      // chevron folds and so never names a row.
      guard pointer.environment.rowActivation == .firstPress, pointer.clickCount == 1,
        !isChevron, pointer.pressEvent == TreeEvent.cursor(row.id).described
      else {
        return nil
      }
      return activation.described
    }
    if isChevron {
      return TreeEvent.fold(row.id, collapsed: row.isOpen).described
    }
    // Only the second press of a double press activates under `secondPress`; any later
    // press of a click only moves the cursor where it moved it.
    if pointer.clickCount == 2, pointer.environment.rowActivation == .secondPress {
      return activation.described
    }
    return TreeEvent.cursor(row.id).described
  }

  package func drawsHover(in environment: EnvironmentValues) -> Bool {
    environment.rowHover
  }

  /// The index of the row under the pointer, outside the scroll mark's column.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    let drawing = TreeDrawing(
      nodes: nodes, state: viewState, source: source, isFocused: true)
    let window = drawing.window(height: pointer.size.rows)
    let position = pointer.position
    guard (0..<window.count).contains(position.row),
      (0..<drawing.rowsWidth(pointer.size.columns, in: window)).contains(position.column)
    else {
      return nil
    }
    return window.first + position.row
  }

  /// Activating a row acts for the app; moving the cursor and folding do not.
  package func activates(by event: DescribedEvent) -> Bool {
    if case .activate? = TreeEvent(event) {
      return true
    }
    return false
  }

  package func reconcile(_ state: inout TreeState, isFocused: Bool) {
    state = settled(state)
  }

  /// The rows in view in `state` at the last layout; `nil` before the first.
  private func window(_ state: TreeState) -> RowWindow? {
    laidOut.map { geometry in
      TreeDrawing(nodes: nodes, state: state, source: source, isFocused: true)
        .window(height: geometry.size.rows)
    }
  }

  /// The rows of the tree in view and on screen, its view; `nil` before the first layout.
  private func viewRows(of state: TreeState, count: Int) -> Int? {
    guard let geometry = laidOut, let window = window(state) else {
      return nil
    }
    let visible = geometry.visible
    return max(
      min(visible.origin.row + visible.size.rows, window.count)
        - max(visible.origin.row, 0), 0)
  }

  /// Whether the row `index` is out of the rows in view at the last layout.
  private func cursorIsHidden(_ index: Int, in state: TreeState, count: Int) -> Bool {
    guard let window = window(state) else {
      return false
    }
    return !(window.first..<(window.first + window.count)).contains(index)
  }

  /// `state` reconciled with the tree and, once it is laid out, holding the offset its
  /// rows show at, the cursor shown.
  private func settled(_ state: TreeState) -> TreeState {
    var state = state.reconciled(with: nodes)
    let place = state.shownCursor(for: source, in: nodes)
    if place != state.shown {
      state.wheeled = false
    }
    if let window = window(state) {
      state.scroll = ListScroll(offset: window.first)
      state.shown = place
    }
    return state
  }

  package func receive(_ event: DescribedEvent, state: inout TreeState)
    -> EventDisposition
  {
    guard let event = TreeEvent(event) else {
      return .ignored
    }
    let settled = settled(state)
    let window = window(settled)
    if case .scroll(let rows) = event {
      guard let window, window.overflows else {
        return .ignored
      }
      let scroll = settled.scroll.scrolled(
        by: rows, count: TreeRow.visible(of: nodes, open: settled.open).count,
        visible: window.count)
      guard scroll != settled.scroll else {
        return .ignored
      }
      state = settled
      state.scroll = scroll
      // Only a turn that leaves the cursor out of view keeps a resize from showing it.
      state.wheeled =
        TreeDrawing(nodes: nodes, state: state, source: source, isFocused: true)
        .cursorIndex.map {
          !(scroll.offset..<(scroll.offset + window.count)).contains($0)
        }
        ?? false
      return .handled
    }
    let outcome = settled.applying(event, to: nodes, source: source)
    guard outcome.isHandled else {
      return .ignored
    }
    state = outcome.state
    state.wheeled = false
    if let window, window.overflows {
      state.scroll = scrolled(settled, by: event, to: state, in: window)
    }
    state.shown = state.shownCursor(for: source, in: nodes)
    if let moved = outcome.moved {
      cursorMoved?(moved)
    }
    if let toggled = outcome.toggled {
      toggle?(toggled.key, toggled.collapsed)
    }
    if let activated = outcome.activated {
      activateAction?(activated)
    }
    return .handled
  }

  /// The scroll of `settled` after `event` leaves the tree in `state`, with `window` in
  /// view: a page scrolls as many rows as it moves the cursor when the cursor was in view,
  /// then the least distance that shows the cursor.
  private func scrolled(
    _ settled: TreeState, by event: TreeEvent, to state: TreeState, in window: RowWindow
  ) -> ListScroll {
    var scroll = settled.scroll
    let before = TreeRow.visible(of: nodes, open: settled.open)
    let after = TreeRow.visible(of: nodes, open: state.open)
    if case .page(_, let rows) = event,
      let place = settled.shownCursor(for: source, in: nodes).flatMap({ id in
        before.firstIndex { $0.id == id }
      }),
      (window.first..<(window.first + window.count)).contains(place)
    {
      scroll = scroll.scrolled(by: rows, count: before.count, visible: window.count)
    }
    // A cursor the program owns is still where it was until the program states the row the
    // event asks for, so the rows reveal the row it names: where a move, a page, or a fold
    // that shows its row, or an activation, puts the cursor.
    var target = state.shownCursor(for: source, in: nodes)
    switch event {
    case .activate(let id), .cursor(let id), .page(let id, _): target = id
    case .fold(let id, _) where before.contains { $0.id == id }: target = id
    case .fold, .scroll, .stay: break
    }
    if let id = target, let row = after.firstIndex(where: { $0.id == id }) {
      return scroll.revealing(row, count: after.count, visible: window.count)
    }
    return scroll.clamped(count: after.count, visible: window.count)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }
}

extension Tree {
  /// The cursor's row, the width of the tree, while it is in view at the last layout; the
  /// whole tree before the first layout, while no row has the cursor, or while the wheel
  /// moved it out of view.
  package var revealRect: Rect? {
    let state = settled(viewState)
    guard let window = window(state),
      let cursor = state.shownCursor(for: source, in: nodes),
      let index = TreeRow.visible(of: nodes, open: state.open).firstIndex(where: {
        $0.id == cursor
      }),
      (window.first..<window.first + window.count).contains(index)
    else {
      return nil
    }
    return Rect(column: 0, row: index - window.first, columns: Int.max, rows: 1)
  }
}

// MARK: - State

/// A visible row of a tree.
struct TreeRow: Equatable, Sendable {
  var id: String
  var label: Spans
  var icon: IconName?
  var tone: Tone?
  var depth: Int
  var isParent: Bool
  var isOpen: Bool
  var parent: String?

  /// The id of the row that carries the cursor `id` the program states: the row itself,
  /// the nearest parent that shows when a closed parent hides it, or none when no item has
  /// the id.
  static func shown(_ id: String?, in nodes: [TreeNode], rows: [Self]) -> String? {
    func ancestry(of id: String, in nodes: [TreeNode]) -> [String] {
      for node in nodes {
        if node.id == id {
          return [id]
        }
        let rest = ancestry(of: id, in: node.children)
        if !rest.isEmpty {
          return [node.id] + rest
        }
      }
      return []
    }
    guard let id, case let path = ancestry(of: id, in: nodes), !path.isEmpty else {
      return nil
    }
    let showing = Set(rows.map(\.id))
    return path.last { showing.contains($0) }
  }

  /// The rows the items show, each followed by its children while it is open.
  static func visible(of nodes: [TreeNode], open: [String: Bool]) -> [Self] {
    var rows: [Self] = []
    func walk(_ nodes: [TreeNode], depth: Int, parent: String?) {
      for node in nodes {
        let isParent = !node.children.isEmpty
        let isOpen = isParent && open[node.id] == true
        rows.append(
          Self(
            id: node.id, label: node.label, icon: node.icon, tone: node.tone,
            depth: depth,
            isParent: isParent, isOpen: isOpen, parent: parent))
        if isOpen {
          walk(node.children, depth: depth + 1, parent: node.id)
        }
      }
    }
    walk(nodes, depth: 0, parent: nil)
    return rows
  }
}

/// A tree's cursor and which of its parents are open: what the tree keeps for itself.
///
/// An item starts closed unless it was declared open; a reader's toggles hold from then on,
/// and an item whose declared `open` changes takes the new value over them.
package struct TreeState: Equatable, Sendable {
  /// The id of the item the cursor is on; none until the first row is reached.
  var cursor: String?
  /// Whether each parent shows its children now.
  var open: [String: Bool] = [:]
  /// What each item last declared, so a changed declaration is noticed.
  var declared: [String: Bool] = [:]
  /// How far the rows are scrolled: the index of the first row in view.
  var scroll = ListScroll()
  /// The row the cursor was on when the rows last scrolled to show it, so a cursor that
  /// has moved since is shown again.
  var shown: String?
  /// Whether the wheel moved the rows last, so that a change of height leaves a cursor it
  /// scrolled out of view where it is.
  var wheeled = false

  package init() {}

  /// This state for `nodes`: a changed declaration applied, items that left dropped, and the
  /// tree's own cursor on a row that shows: the nearest parent that shows when its row
  /// folded away under a closed parent, the first row when its item is gone.
  func reconciled(with nodes: [TreeNode]) -> Self {
    var state = self
    var declared: [String: Bool] = [:]
    var parents: [String: String] = [:]
    var ids: Set<String> = []
    func walk(_ nodes: [TreeNode], parent: String?) {
      for node in nodes {
        ids.insert(node.id)
        parents[node.id] = parent
        if let isOpen = node.isOpen {
          declared[node.id] = isOpen
          if self.declared[node.id] != isOpen {
            state.open[node.id] = isOpen
          }
        }
        walk(node.children, parent: node.id)
      }
    }
    walk(nodes, parent: nil)
    state.declared = declared
    state.open = state.open.filter { ids.contains($0.key) }
    let rows = TreeRow.visible(of: nodes, open: state.open)
    var cursor = state.cursor
    while let current = cursor, !rows.contains(where: { $0.id == current }) {
      cursor = parents[current]
    }
    state.cursor = cursor ?? rows.first?.id
    return state
  }

  /// The id of the row that carries the cursor of `source` on a tree of `nodes`.
  func shownCursor(for source: TreeCursorSource, in nodes: [TreeNode]) -> String? {
    let state = reconciled(with: nodes)
    switch source {
    case .kept:
      return state.cursor
    case .stated(let id):
      return TreeRow.shown(
        id, in: nodes, rows: TreeRow.visible(of: nodes, open: state.open))
    }
  }

  /// The outcome of `event` on a tree of `nodes` in this state. A cursor that `source`
  /// says the program owns is never written: the outcome names the row it should come to
  /// rest on instead.
  func applying(
    _ event: TreeEvent, to nodes: [TreeNode], source: TreeCursorSource = .kept
  ) -> TreeOutcome {
    var state = reconciled(with: nodes)
    let rows = TreeRow.visible(of: nodes, open: state.open)
    let shown = self.shownCursor(for: source, in: nodes)
    var moved: String?
    // A move asks for a row unless the program already states it, so the row that stands
    // in for a hidden cursor can be asked for; a fold asks only when the bar is elsewhere,
    // so opening that row brings the bar to the hidden item without asking.
    func rest(on id: String, isMove: Bool) {
      switch source {
      case .kept: state.cursor = id
      case .stated(let stated): moved = id == (isMove ? stated : shown) ? nil : id
      }
    }
    func handled(toggled: TreeToggle? = nil) -> TreeOutcome {
      TreeOutcome(state: state, moved: moved, toggled: toggled, isHandled: true)
    }

    switch event {
    case .cursor(let id), .page(let id, _):
      guard rows.contains(where: { $0.id == id }) else {
        return TreeOutcome(state: state, isHandled: false)
      }
      rest(on: id, isMove: true)
      return handled()
    case .scroll, .stay:
      return TreeOutcome(state: state, isHandled: false)
    case .activate(let id):
      // Only a row that shows and has no children activates; the cursor comes to it
      // first.
      guard rows.contains(where: { $0.id == id }), !TreeRow.isParent(id, in: nodes) else {
        return TreeOutcome(state: state, isHandled: false)
      }
      rest(on: id, isMove: true)
      var outcome = handled()
      outcome.activated = id
      return outcome
    case .fold(let id, let collapsed):
      guard TreeRow.isParent(id, in: nodes) else {
        return TreeOutcome(state: state, isHandled: false)
      }
      if rows.contains(where: { $0.id == id }) {
        rest(on: id, isMove: false)
      }
      guard (state.open[id] == true) == collapsed else {
        return handled()
      }
      state.open[id] = !collapsed
      return handled(toggled: TreeToggle(key: id, collapsed: collapsed))
    }
  }
}

extension TreeRow {
  /// The item with `id` that has children, anywhere in `nodes`.
  fileprivate static func isParent(_ id: String, in nodes: [TreeNode]) -> Bool {
    nodes.contains { node in
      node.id == id ? !node.children.isEmpty : isParent(id, in: node.children)
    }
  }
}

/// Who owns a tree's cursor.
enum TreeCursorSource: Equatable, Sendable {
  /// The tree keeps it and says nothing of it.
  case kept
  /// The program states it, `nil` for no item, and hears where a reader asks it to go.
  case stated(String?)
}

/// What an event did to a tree: the state it left, the row the program is to put its
/// cursor on, the fold it reports, the row it activates, and whether the tree took the
/// event.
struct TreeOutcome: Equatable, Sendable {
  var state: TreeState
  var moved: String?
  var toggled: TreeToggle?
  var activated: String?
  var isHandled: Bool

  init(
    state: TreeState, moved: String? = nil, toggled: TreeToggle? = nil, isHandled: Bool
  ) {
    self.state = state
    self.moved = moved
    self.toggled = toggled
    self.isHandled = isHandled
  }
}

/// A fold a tree reports.
struct TreeToggle: Equatable, Sendable {
  var key: String
  var collapsed: Bool
}

/// What a key or the pointer asks of a tree.
enum TreeEvent: Equatable, Sendable {
  /// An item without children activated, the cursor brought to it first.
  case activate(String)

  /// The cursor to the row of an item.
  case cursor(String)

  /// A parent opened or closed, its cursor row included when it shows.
  case fold(String, collapsed: Bool)

  /// A page key: the cursor to a row, and the rows scrolled the same number of rows down,
  /// or up when negative.
  case page(String, rows: Int)

  /// A turn of the wheel: the rows scrolled that many rows down, or up when negative,
  /// leaving the cursor.
  case scroll(Int)

  /// A move that goes nowhere, which the tree leaves to the views around it.
  case stay

  /// The event as it describes: an activation and a cursor move name their row, a fold is
  /// the reference's `toggle` with the item's id as `key` and `collapsed`, a page names its
  /// row and how far the rows scroll, and a scroll how many rows.
  var described: DescribedEvent {
    switch self {
    case .activate(let id): DescribedEvent(name: "activate", value: .string(id))
    case .cursor(let id): DescribedEvent(name: "cursor", value: .string(id))
    case .page(let id, let rows):
      DescribedEvent(
        name: "page", value: .record(["row": .string(id), "rows": .integer(rows)]))
    case .scroll(let rows): DescribedEvent(name: "scroll", value: .integer(rows))
    case .stay: RowCursor.stay
    case .fold(let id, let collapsed):
      DescribedEvent(
        name: "toggle",
        value: .record(["key": .string(id), "collapsed": .bool(collapsed)]))
    }
  }

  /// The tree event `event` describes, none for an event the tree does not take.
  init?(_ event: DescribedEvent) {
    switch (event.name, event.value) {
    case ("activate", .string(let id)?): self = .activate(id)
    case ("cursor", .string(let id)?): self = .cursor(id)
    case ("scroll", .integer(let rows)?): self = .scroll(rows)
    case ("move", .name("stay")?): self = .stay
    case ("page", .record(let fields)?):
      guard case .string(let id)? = fields["row"],
        case .integer(let rows)? = fields["rows"]
      else {
        return nil
      }
      self = .page(id, rows: rows)
    case ("toggle", .record(let fields)?):
      guard case .string(let id)? = fields["key"],
        case .bool(let collapsed)? = fields["collapsed"]
      else {
        return nil
      }
      self = .fold(id, collapsed: collapsed)
    default: return nil
    }
  }
}

// MARK: - Drawing

/// A tree's rows drawn in a state.
///
/// Given a height its rows do not fit, the tree draws the rows from its offset, moved the
/// least distance that shows the cursor unless the wheel moved the rows last, with a scroll
/// mark in its last column beside them.
struct TreeDrawing: Equatable, Sendable {
  /// The cells before the first level: the bar and a blank.
  static let gutter = 2
  /// The cells one level of depth takes, and the chevron and its blank.
  static let indent = 2
  /// The fewest cells a tree draws its scroll mark in: a cell of row and the mark's.
  static let markCells = 2

  let nodes: [TreeNode]
  let state: TreeState
  let source: TreeCursorSource
  let isFocused: Bool

  /// The state reconciled with the nodes, the rows the folds show, and the id of the row
  /// that carries the cursor.
  private var shape: (state: TreeState, rows: [TreeRow], cursor: String?) {
    let state = state.reconciled(with: nodes)
    return (
      state, TreeRow.visible(of: nodes, open: state.open),
      state.shownCursor(for: source, in: nodes)
    )
  }

  /// The index of the row that carries the cursor.
  var cursorIndex: Int? {
    let shape = shape
    return shape.cursor.flatMap { id in shape.rows.firstIndex { $0.id == id } }
  }

  /// How many rows the folds show.
  var rowCount: Int {
    shape.rows.count
  }

  func naturalWidth(in environment: EnvironmentValues) -> Int {
    rows(width: nil, in: environment).map(\.width).max() ?? 0
  }

  /// The rows in view at `height` lines; every row when `height` is `nil` or the rows fit.
  func window(height: Int?) -> RowWindow {
    let shape = shape
    return RowWindow(
      count: shape.rows.count, room: height, scroll: shape.state.scroll,
      cursor: cursorIndex,
      revealsCursor: shape.cursor != shape.state.shown || !shape.state.wheeled)
  }

  /// The cells the rows of `window` take of `width`: the scroll mark takes the last.
  func rowsWidth(_ width: Int, in window: RowWindow) -> Int {
    window.overflows && width >= Self.markCells ? width - 1 : width
  }

  /// The rows at `width` cells and `height` lines: the rows in view, and the scroll mark
  /// beside them when the rows overflow.
  func frame(width: Int, height: Int?, in environment: EnvironmentValues) -> [RowLine] {
    let window = window(height: height)
    let rowsWidth = rowsWidth(width, in: window)
    var lines = rows(
      width: rowsWidth, in: environment,
      range: window.first..<(window.first + window.count))
    guard rowsWidth < width else {
      return lines
    }
    let indicator = ScrollIndicator(
      axis: .vertical, contentExtent: rowCount, viewportExtent: window.count,
      effectiveOffset: window.first)
    let thumb = indicator.thumb(track: window.count)
    for row in lines.indices {
      // The rows are drawn on no fill but their own, and the bar with them.
      let mark = indicator.cell(row, of: thumb, on: .default, in: environment)
      lines[row] =
        lines[row].padded(to: rowsWidth)
        + RowLine([RowRun(text: mark.text, style: mark.style)])
    }
    return lines
  }

  /// The rows at `width` cells, or as long as their labels when `width` is `nil`, in which
  /// case the cursor row's fill is not drawn; only those at `range`, or every row when it
  /// is `nil`.
  private func rows(
    width: Int?, in environment: EnvironmentValues, range: Range<Int>? = nil
  ) -> [RowLine] {
    let roles = environment.styleRoles
    let charset = environment.charset
    let (_, allRows, cursor) = shape
    let slot = charset == .ascii ? 4 : 2
    let secondary = roles[.secondary]
    let accent = roles[.accent]
    let border = roles[.border]
    let primary = roles[.primary]
    let bar = GlyphMark.selectionBar.glyph(in: charset).text
    let rail = GlyphMark.rail.glyph(in: charset).text
    return (range ?? allRows.indices).map { index in
      let row = allRows[index]
      let isCursor = row.id == cursor
      let isHovered = !isCursor && index == environment.hoveredPart
      var line = RowLine()
      line.append(
        isCursor ? bar : " ",
        isCursor ? roles.currentRowBar(isFocused: isFocused) : Style())
      line.append(" ")
      for _ in 0..<row.depth {
        line.append(rail, border)
        line.append(" ")
      }
      if row.isParent {
        let mark = row.isOpen ? GlyphMark.disclosureExpanded : .disclosureCollapsed
        line.append(mark.glyph(in: charset).text, secondary)
      } else {
        line.append(" ")
      }
      line.append(" ")
      let glyph = row.icon.map { $0.glyph(in: charset) } ?? .none
      let tone = row.tone.map { roles[$0.role] }
      line.append(glyph.text, tone ?? accent)
      line.append(String(repeating: " ", count: max(slot - glyph.cells, 0)))
      var label = row.label.rowLine(
        base: glyph.isNone ? tone ?? primary : primary, in: environment)
      if environment.kindLooks.treeFolders == .trailingSlash,
        row.isParent || row.icon == .folder || row.icon == .folderOpen
      {
        label.append("/", secondary)
      }
      if let width {
        label = label.truncated(
          to: max(width - line.width, 0), mark: charset.truncationMark)
      }
      if isHovered {
        label = label.restyled(roles.hovered(Style(), isLabel: true), from: 0)
      }
      line.append(label)
      guard let width else {
        return line
      }
      line = line.cropped(to: width)
      guard isCursor else {
        return isHovered ? line.hovered(to: width, roles: roles) : line
      }
      return line.filled(roles.currentRowFill(isFocused: isFocused), from: 1, to: width)
    }
  }
}

/// A tree drawn in the cells it is given: the width it is offered, and the height it is
/// offered down to one row, scrolling the rows that do not fit.
struct TreeLeaf: Equatable, LeafView {
  typealias Body = Never

  let drawing: TreeDrawing

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let natural = drawing.rowCount
    let height = proposal.height.map { max(min(natural, $0), min(natural, 1)) } ?? natural
    let window = drawing.window(height: height)
    // The scroll mark takes a column of its own, so a tree of no set width is that wider.
    let width =
      proposal.width ?? drawing.naturalWidth(in: environment) + (window.overflows ? 1 : 0)
    return TerminalSize(columns: width, rows: height)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let lines = drawing.frame(width: size.columns, height: size.rows, in: environment)
    for (row, line) in lines.enumerated() where row < size.rows {
      var column = 0
      for run in line.runs {
        region.write(
          run.text, at: TerminalPosition(column: column, row: row), style: run.style)
        column += cellWidth(of: run.text)
      }
    }
  }
}
