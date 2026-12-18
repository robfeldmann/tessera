import TesseraCore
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
/// parent calls ``onToggle(_:)``, and a click on a row's chevron does the same. The tree
/// is as tall as its visible rows and never scrolls itself.
///
/// The tree keeps the cursor itself, starting on the first row, and says nothing of it. A
/// program that wants to know where it is states it with ``cursor(_:)`` and hears every
/// move in ``onCursor(_:)``: the tree then never writes the cursor, it sends the row a
/// key or a click moves to and draws the bar where the program states it, and a program
/// that removes or folds away the cursor's row states the next one in the same update. A
/// program that draws anything from the cursor owns it. A fold that lands the cursor on
/// its row, such as a click on a chevron, sends the cursor first and the toggle after.
@_spi(Kinds) public struct Tree: InteractiveKind, StatefulView {
  package static var role: String { "tree" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("nodes", \.nodes)
    ]
  }

  /// The top-level items.
  public var nodes: [TreeNode]

  /// What the tree keeps for itself between events: its cursor and its folds. The graph
  /// holds it for the node and writes it before anything reads the tree.
  package var viewState = TreeState()

  private var toggle: ((String, Bool) -> Void)?

  private var cursorMoved: ((String) -> Void)?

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
      _ code: KeyCode, _ label: String, _ event: TreeEvent, _ priority: Double,
      isListed: Bool = true
    ) {
      keys.append(
        KeyDeclaration(
          KeyPattern(code), label: label, event: event.described, priority: priority,
          isListed: isListed))
    }
    func cursor(at target: Int) -> TreeEvent {
      .cursor(rows[min(max(target, 0), rows.count - 1)].id)
    }
    guard let index else {
      // No row carries the cursor: a move comes to the first row, or to the last one
      // from `↑`.
      if moves {
        key(.up, "move", cursor(at: rows.count - 1), 5)
        key(.down, "move", cursor(at: 0), 5)
        key(.home, "first", cursor(at: 0), 1, isListed: false)
        key(.end, "last", cursor(at: rows.count - 1), 1, isListed: false)
      }
      return keys
    }
    let row = rows[index]
    if moves {
      key(.up, "move", cursor(at: index - 1), 5)
      key(.down, "move", cursor(at: index + 1), 5)
      key(.home, "first", cursor(at: 0), 1, isListed: false)
      key(.end, "last", cursor(at: rows.count - 1), 1, isListed: false)
    }
    if row.isParent {
      if row.isOpen {
        if moves {
          key(.right, "open", cursor(at: index + 1), 2)
        }
        key(.left, "open", .fold(row.id, collapsed: true), 2)
      } else {
        key(.right, "open", .fold(row.id, collapsed: false), 2)
      }
      key(.enter, "toggle", .fold(row.id, collapsed: row.isOpen), 2, isListed: false)
      key(
        .character(" "), "toggle", .fold(row.id, collapsed: row.isOpen), 2,
        isListed: false)
    }
    if moves, !(row.isParent && row.isOpen), let parent = row.parent {
      key(.left, "out", .cursor(parent), 2)
    }
    return keys
  }

  package var pointerEvents: PointerInterest {
    .presses
  }

  package var stateDescription: [String: DescriptionValue] {
    var description: [String: DescriptionValue] = [
      "open": .list(
        viewState.open.filter(\.value).keys.sorted().map(DescriptionValue.string))
    ]
    if let cursor = viewState.shownCursor(for: source, in: nodes) {
      description["cursor"] = .string(cursor)
    }
    return description
  }

  public var body: some View {
    EnvironmentReader { environment in
      RowsLeaf(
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

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    var parts: [DescribedPart] = []
    let rows = TreeRow.visible(of: nodes, open: viewState.open)
    for (line, row) in rows.enumerated().prefix(size.rows) {
      let label = row.label.labelText ?? row.id
      // A press on the chevron folds the row, so the row part names the cell of its label,
      // or the gutter when the width leaves no room for the label.
      let chevron = TreeDrawing.gutter + TreeDrawing.indent * row.depth
      let labelColumn = chevron + TreeDrawing.indent
      parts.append(
        DescribedPart(
          role: "treeRow", label: label,
          rect: Rect(column: 0, row: line, columns: size.columns, rows: 1),
          props: [
            "id": .string(row.id), "depth": .integer(row.depth),
            "open": .bool(row.isOpen),
          ],
          press: .cell(
            TerminalPosition(
              column: labelColumn < size.columns ? labelColumn : 0, row: line))))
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
    guard case .press(.left) = pointer.kind else {
      return nil
    }
    let rows = TreeRow.visible(of: nodes, open: viewState.open)
    guard rows.indices.contains(pointer.position.row) else {
      return nil
    }
    let row = rows[pointer.position.row]
    let chevron = TreeDrawing.gutter + TreeDrawing.indent * row.depth
    if row.isParent,
      (chevron..<chevron + TreeDrawing.indent).contains(pointer.position.column)
    {
      return TreeEvent.fold(row.id, collapsed: row.isOpen).described
    }
    return TreeEvent.cursor(row.id).described
  }

  package func reconcile(_ state: inout TreeState, isFocused: Bool) {
    state = state.reconciled(with: nodes)
  }

  package func receive(_ event: DescribedEvent, state: inout TreeState)
    -> EventDisposition
  {
    guard let event = TreeEvent(event) else {
      return .ignored
    }
    let outcome = state.applying(event, to: nodes, source: source)
    guard outcome.isHandled else {
      return .ignored
    }
    state = outcome.state
    if let moved = outcome.moved {
      cursorMoved?(moved)
    }
    if let toggled = outcome.toggled {
      toggle?(toggled.key, toggled.collapsed)
    }
    return .handled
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
    case .cursor(let id):
      guard rows.contains(where: { $0.id == id }) else {
        return TreeOutcome(state: state, isHandled: false)
      }
      rest(on: id, isMove: true)
      return handled()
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
/// cursor on, the fold it reports, and whether the tree took the event.
struct TreeOutcome: Equatable, Sendable {
  var state: TreeState
  var moved: String?
  var toggled: TreeToggle?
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
  /// The cursor to the row of an item.
  case cursor(String)

  /// A parent opened or closed, its cursor row included when it shows.
  case fold(String, collapsed: Bool)

  /// The event as it describes: a cursor move names its row, a fold is the reference's
  /// `toggle` with the item's id as `key` and `collapsed`.
  var described: DescribedEvent {
    switch self {
    case .cursor(let id): DescribedEvent(name: "cursor", value: .string(id))
    case .fold(let id, let collapsed):
      DescribedEvent(
        name: "toggle",
        value: .record(["key": .string(id), "collapsed": .bool(collapsed)]))
    }
  }

  /// The tree event `event` describes, none for an event the tree does not take.
  init?(_ event: DescribedEvent) {
    switch (event.name, event.value) {
    case ("cursor", .string(let id)?): self = .cursor(id)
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
struct TreeDrawing: RowsDrawing {
  /// The cells before the first level: the bar and a blank.
  static let gutter = 2
  /// The cells one level of depth takes, and the chevron and its blank.
  static let indent = 2

  let nodes: [TreeNode]
  let state: TreeState
  let source: TreeCursorSource
  let isFocused: Bool

  func naturalWidth(in environment: EnvironmentValues) -> Int {
    rows(width: nil, in: environment).map(\.width).max() ?? 0
  }

  func lines(width: Int, in environment: EnvironmentValues) -> [RowLine] {
    rows(width: width, in: environment)
  }

  /// The rows at `width` cells, or as long as their labels when `width` is `nil`, in which
  /// case the cursor row's fill is not drawn.
  private func rows(width: Int?, in environment: EnvironmentValues) -> [RowLine] {
    let roles = environment.styleRoles
    let charset = environment.charset
    let state = state.reconciled(with: nodes)
    let cursor = state.shownCursor(for: source, in: nodes)
    let slot = charset == .ascii ? 4 : 2
    let secondary = roles[.secondary]
    let accent = roles[.accent]
    let border = roles[.border]
    let primary = roles[.primary]
    let bar = GlyphMark.selectionBar.glyph(in: charset).text
    let rail = GlyphMark.rail.glyph(in: charset).text
    return TreeRow.visible(of: nodes, open: state.open).map { row in
      let isCursor = row.id == cursor
      var line = RowLine()
      line.append(
        isCursor ? bar : " ", isCursor ? (isFocused ? accent : secondary) : Style())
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
      line.append(label)
      guard let width else {
        return line
      }
      line = line.cropped(to: width)
      guard isCursor else {
        return line
      }
      let fill = roles[isFocused ? .selectionFill : .selectionInactive]
      return line.filled(fill, from: 1, to: width)
    }
  }
}
