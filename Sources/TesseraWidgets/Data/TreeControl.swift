@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// How a ``TreeControl`` tells a folder from a file where the icon has no glyph.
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
@_spi(Kinds) public struct TreeControl: InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "tree" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("nodes", \.nodes)
    ]
  }

  /// The top-level items. A ``Tree`` makes them from its data when they are asked for,
  /// which only a described surface does.
  public var nodes: [TreeNode] {
    get {
      program?.nodes(program?.expanded ?? viewState.open) ?? ownNodes
    }
    set {
      ownNodes = newValue
      rows = TreeRows(newValue)
    }
  }

  private var ownNodes: [TreeNode]

  /// The rows the items show.
  private var rows: TreeRows

  /// What a ``Tree`` adds over its rows.
  private var program: TreeProgram?

  /// What the tree keeps for itself between events: its cursor, its folds and how far its
  /// rows are scrolled. The graph holds it for the node and writes it before anything
  /// reads the tree.
  package var viewState = TreeState()
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// Where the graph last laid the tree out: its size and the part of it on screen.
  package var laidOut: LaidOutGeometry?

  private var toggle: ((ValueKey, Bool) -> Void)?

  private var cursorMoved: ((ValueKey) -> Void)?

  private var activateAction: ((ValueKey) -> Void)?

  /// The id of the item the cursor is on, as the program states it, when it owns the
  /// cursor.
  private var cursor: ValueKey?

  /// Whether the program owns the cursor, which it then states with ``cursor(_:)``.
  private var ownsCursor = false

  /// Who owns the cursor, and the item it is on when the program does.
  private var source: TreeCursorSource {
    ownsCursor ? .stated(cursor) : .kept
  }

  /// The rows, who owns the cursor and what the program hears, as the state and the
  /// drawing read them.
  private var model: TreeModel {
    TreeModel(
      rows: rows, source: source, expanded: program?.expanded,
      foldsAreFixed: program?.foldsAreFixed == true,
      selectsHeir: program != nil,
      hearsCursor: cursorMoved != nil && (ownsCursor || program != nil))
  }

  package var takesFocus: Bool {
    true
  }

  package var keyBindings: [KeyDeclaration] {
    let model = model
    let (state, shape) = viewState.shaped(in: model)
    let rows = shape.rows
    guard !rows.isEmpty else {
      return []
    }
    let index = shape.index(of: state.shownCursor(in: model))
    // A cursor the program owns moves only where the program hears it.
    let moves = !ownsCursor || cursorMoved != nil
    var keys: [KeyDeclaration] = []
    func key(
      _ code: KeyCode, _ label: String, _ event: TreeEvent, _ priority: KeyLegendPriority,
      isListed: Bool = true, actsOnce: Bool = false
    ) {
      keys += RowKeys.declarations(
        code, label: label, event: event.described, priority: priority,
        isListed: isListed
      ).map { declaration in
        var declaration = declaration
        declaration.actsOnce = actsOnce
        return declaration
      }
    }
    // A move past the first or the last row moves nothing: it stays, unless the wheel
    // scrolled the cursor out of view, which the move then shows.
    func cursor(at target: Int) -> TreeEvent {
      let row = min(max(target, 0), rows.count - 1)
      if row == index, !cursorIsHidden(row, in: state) {
        return .stay
      }
      return .cursor(shape.name(of: row))
    }
    // A page moves the cursor by the rows in view less one, when some row is out of view;
    // at the last or the first row it only shows a cursor the wheel scrolled away.
    func pages() {
      guard let view = viewRows(of: state), view < rows.count else {
        return
      }
      let step = max(view - 1, 1)
      for (code, down) in [(KeyCode.pageUp, false), (.pageDown, true)] {
        let target = RowCursor.target(
          down ? .pageDown(step) : .pageUp(step), from: index, count: rows.count
        ) { _ in true }
        if let target {
          key(
            code, wording.legend.page,
            .page(shape.name(of: target), rows: down ? step : -step), 530)
        } else if let index, cursorIsHidden(index, in: state) {
          key(code, wording.legend.page, .cursor(shape.name(of: index)), 530)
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
    let name = shape.name(of: index)
    if moves {
      key(.up, wording.legend.move, cursor(at: index - 1), 550)
      key(.down, wording.legend.move, cursor(at: index + 1), 550)
      key(.home, "first", cursor(at: 0), 510, isListed: false)
      key(.end, "last", cursor(at: rows.count - 1), 510, isListed: false)
      pages()
    }
    if row.isParent {
      let folds = !model.foldsAreFixed
      if row.isOpen {
        if moves {
          // Into the branch, or nowhere when it has nothing in it.
          let hasItems = index + 1 < rows.count && rows[index + 1].depth > row.depth
          key(
            .right, wording.legend.openBranch, hasItems ? cursor(at: index + 1) : .stay,
            520)
        }
        if folds {
          key(.left, wording.legend.openBranch, .fold(name, collapsed: true), 520)
        }
      } else if folds {
        key(.right, wording.legend.openBranch, .fold(name, collapsed: false), 520)
      }
      if folds {
        key(
          .enter, "toggle", .fold(name, collapsed: row.isOpen), 520, isListed: false,
          actsOnce: true)
        key(
          .character(" "), "toggle", .fold(name, collapsed: row.isOpen), 520,
          isListed: false, actsOnce: true)
      }
    }
    if !row.isParent, activateAction != nil {
      key(.enter, wording.legend.open, .activate(name), 535, actsOnce: true)
    }
    if moves, !(row.isOpen && !model.foldsAreFixed),
      let parent = shape.index(of: row.parent)
    {
      key(.left, wording.legend.out, .cursor(shape.name(of: parent)), 520)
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
    let model = model
    // A tree of the program's data cannot tell a hidden selection from a missing one, so
    // it asks only while nothing is selected.
    guard ownsCursor, model.hearsCursor, program == nil || cursor == nil else {
      return nil
    }
    let (state, shape) = viewState.shaped(in: model)
    guard state.shownCursor(in: model) == nil, !shape.rows.isEmpty else {
      return nil
    }
    return TreeEvent.cursor(shape.name(of: 0)).described
  }

  /// The choice of the row that takes the place of the selected one when the program
  /// removes that one, sent once, and for a tree that keeps its selection the branch that
  /// closed over it.
  package var owedEvent: DescribedEvent? {
    let model = model
    guard model.selectsHeir, model.hearsCursor else {
      return nil
    }
    return viewState.owed(in: model).map { TreeEvent.cursor($0).described }
  }

  package var stateDescription: [String: DescriptionValue] {
    let model = model
    let state = settled(viewState)
    let shape = state.shaped(in: model).shape
    var description: [String: DescriptionValue] = [
      "open": .list(openNames(state, shape).map(DescriptionValue.string)),
      "content": .integer(shape.rows.count),
      "wheeled": .bool(state.wheeled),
    ]
    // The rows in view in the last layout, which can differ from the offset kept when the
    // layout scrolled them to the cursor: a view writes no state after layout.
    let window = window(state)
    description["scroll"] = .integer(window?.first ?? state.scroll.offset)
    description["viewport"] = .integer(window?.count ?? shape.rows.count)
    if let cursor = state.shownCursor(in: model) {
      description["cursor"] = .string(TreeRow.text(of: cursor))
      if let index = shape.index(of: cursor) {
        description["selectedRow"] = .integer(index)
      }
    }
    return description
  }

  // swiftlint:disable type_contents_order
  /// The open branches as text: every one of a tree of nodes, and those that show a row of
  /// a ``Tree``, whose closed branches are not read.
  private func openNames(_ state: TreeState, _ shape: TreeRows.Shape) -> [String] {
    guard program == nil else {
      return shape.rows.filter(\.isOpen).map(\.id).sorted()
    }
    let open = Set(state.open.filter(\.value).keys.map(TreeRow.text(of:)))
    var names: [String] = []
    func walk(_ nodes: [TreeNode]) {
      for node in nodes {
        if open.contains(node.id) {
          names.append(node.id)
        }
        walk(node.children)
      }
    }
    walk(ownNodes)
    return names.sorted()
  }
  // swiftlint:enable type_contents_order

  public var body: some View {
    EnvironmentReader { environment in
      if let text = program?.empty, rows.shaped(viewState, model: model).rows.isEmpty {
        ListEmptyLine(spans: text, look: environment.kindLooks.listEmpty)
      } else {
        TreeLeaf(
          drawing: TreeDrawing(
            model: model, state: viewState, isFocused: environment.isFocused))
      }
    }
  }

  /// A tree of the top-level items `nodes`.
  public init(_ nodes: [TreeNode]) {
    ownNodes = nodes
    rows = TreeRows(nodes)
  }

  /// The tree a ``Tree`` draws as: the rows of the program's data, with the row
  /// `selected` as its cursor when the program states it.
  init(
    program: TreeProgram, rows: TreeRows, selected: ValueKey??,
    onSelect: ((ValueKey) -> Void)?, onToggle: ((ValueKey, Bool) -> Void)?,
    onActivate: ((ValueKey) -> Void)?
  ) {
    ownNodes = []
    self.rows = rows
    self.program = program
    ownsCursor = selected != nil
    cursor = selected ?? nil  // swiftlint:disable:this redundant_nil_coalescing
    cursorMoved = onSelect
    toggle = onToggle
    activateAction = onActivate
  }

  /// This tree calling `action` with an item's id and whether it is now collapsed when a
  /// reader opens or closes it.
  public func onToggle(_ action: @escaping (_ id: String, _ collapsed: Bool) -> Void)
    -> Self
  {
    var copy = self
    copy.toggle = { key, collapsed in action(TreeRow.text(of: key), collapsed) }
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
    copy.cursor = id.map { ValueKey(value: $0) }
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
    copy.cursorMoved = { action(TreeRow.text(of: $0)) }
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
    copy.activateAction = { action(TreeRow.text(of: $0)) }
    return copy
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    var parts: [DescribedPart] = []
    let drawing = TreeDrawing(model: model, state: viewState, isFocused: true)
    let rows = drawing.rows
    let window = drawing.window(height: size.rows)
    let width = drawing.rowsWidth(size.columns, in: window)
    for (index, row) in rows.enumerated().dropFirst(window.first).prefix(window.count) {
      let line = index - window.first
      let label = row.item().label.labelText ?? row.id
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
    let drawing = TreeDrawing(model: model, state: viewState, isFocused: true)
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
    let (_, shape) = viewState.shaped(in: drawing.model)
    let rows = shape.rows
    // The rest of a click whose row has left acts on nothing, whatever row is under it now.
    if viewState.pressed?.hasLeft(
      pointer, keyAt: { rows.indices.contains($0) ? rows[$0].key : nil }) == true
    {
      return RowCursor.rest
    }
    let width = drawing.rowsWidth(pointer.size.columns, in: window)
    // The row drawn at a cell, and whether the cell is its chevron.
    func target(at position: TerminalPosition) -> (index: Int, isChevron: Bool)? {
      guard (0..<window.count).contains(position.row), position.column < width else {
        return nil
      }
      let index = window.first + position.row
      let row = rows[index]
      let chevron = TreeDrawing.gutter + TreeDrawing.indent * row.depth
      let isChevron =
        row.isParent && (chevron..<chevron + TreeDrawing.indent).contains(position.column)
      return (index, isChevron)
    }
    guard let (index, isChevron) = target(at: pointer.position) else {
      return nil
    }
    let row = rows[index]
    let name = shape.name(of: index)
    // What activating the row does: a branch folds or unfolds, as `Enter` does there.
    let activation =
      row.isParent ? TreeEvent.fold(name, collapsed: row.isOpen) : .activate(name)
    if case .release = pointer.kind {
      // Under `firstPress` the release of a single press on a label activates its row
      // when the press moved the cursor to that row, whatever moved since; a press on a
      // chevron folds and so never names a row.
      guard pointer.environment.rowActivation == .firstPress, pointer.clickCount == 1,
        !isChevron, pointer.pressEvent == TreeEvent.cursor(name).described
      else {
        return nil
      }
      return activation.described
    }
    if isChevron {
      return TreeEvent.fold(name, collapsed: row.isOpen).described
    }
    // Only the second press of a double press activates under `secondPress`; any later
    // press of a click only moves the cursor where it moved it.
    if pointer.clickCount == 2, pointer.environment.rowActivation == .secondPress {
      return activation.described
    }
    return TreeEvent.cursor(name).described
  }

  package func drawsHover(in environment: EnvironmentValues) -> Bool {
    environment.rowHover
  }

  /// The index of the row under the pointer, outside the scroll mark's column.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    let drawing = TreeDrawing(model: model, state: viewState, isFocused: true)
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
      TreeDrawing(model: model, state: state, isFocused: true)
        .window(height: geometry.size.rows)
    }
  }

  /// The rows of the tree in view and on screen, its view; `nil` before the first layout.
  private func viewRows(of state: TreeState) -> Int? {
    guard let geometry = laidOut, let window = window(state) else {
      return nil
    }
    let visible = geometry.visible
    return max(
      min(visible.origin.row + visible.size.rows, window.count)
        - max(visible.origin.row, 0), 0)
  }

  /// Whether the row `index` is out of the rows in view at the last layout.
  private func cursorIsHidden(_ index: Int, in state: TreeState) -> Bool {
    guard let window = window(state) else {
      return false
    }
    return !(window.first..<(window.first + window.count)).contains(index)
  }

  /// `state` reconciled with the tree and, once it is laid out, holding the offset its
  /// rows show at, the cursor shown.
  private func settled(_ state: TreeState) -> TreeState {
    let model = model
    var state = state.settled(in: model)
    let place = state.shownCursor(in: model)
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
    if event == RowCursor.rest {
      return .handled
    }
    // A row the tree chooses itself is not one a click acted on.
    let isOwed = event == owedEvent
    guard let event = TreeEvent(event) else {
      return .ignored
    }
    let model = model
    let settled = settled(state)
    let window = window(settled)
    if case .scroll(let rows) = event {
      guard let window, window.overflows else {
        return .ignored
      }
      let scroll = settled.scroll.scrolled(
        by: rows, count: settled.shaped(in: model).shape.rows.count,
        visible: window.count)
      guard scroll != settled.scroll else {
        return .ignored
      }
      state = settled
      state.scroll = scroll
      // Only a turn that leaves the cursor out of view keeps a resize from showing it.
      state.wheeled =
        TreeDrawing(model: model, state: state, isFocused: true)
        .cursorIndex.map {
          !(scroll.offset..<(scroll.offset + window.count)).contains($0)
        }
        ?? false
      return .handled
    }
    let outcome = settled.applying(event, in: model)
    guard outcome.isHandled else {
      return .ignored
    }
    state = outcome.state
    state.wheeled = false
    if !isOwed, let name = event.item {
      let shape = settled.shaped(in: model).shape
      state.pressed = shape.index(of: name).map {
        RowCursor.PressedRow(place: $0, key: shape.rows[$0].key)
      }
    }
    if let window, window.overflows {
      state.scroll = scrolled(settled, by: event, to: state, in: window)
    }
    state.shown = state.shownCursor(in: model)
    if let moved = outcome.moved {
      // A replacement the program does not take is not asked for again. A move off a
      // selection that a closed branch only hides leaves that one still to be replaced.
      if settled.shownCursor(in: model) == nil {
        state.memory?.isAsked = true
      }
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
    let model = model
    var scroll = settled.scroll
    let before = settled.shaped(in: model).shape
    let shown = before.index(of: settled.shownCursor(in: model))
    if case .page(_, let rows) = event, let shown,
      (window.first..<(window.first + window.count)).contains(shown)
    {
      scroll = scroll.scrolled(by: rows, count: before.rows.count, visible: window.count)
    }
    let after = state.shaped(in: model).shape
    // A cursor the program owns is still where it was until the program states the row the
    // event asks for, so the rows reveal the row it names: where a move, a page, or a fold
    // that shows its row, or an activation, puts the cursor.
    var target = after.index(of: state.shownCursor(in: model))
    switch event {
    case .activate(let name), .cursor(let name), .page(let name, _):
      target = after.index(of: name)
    case .fold(let name, _):
      target = after.index(of: name) ?? target
    case .scroll, .stay: break
    }
    if let target {
      return scroll.revealing(target, count: after.rows.count, visible: window.count)
    }
    return scroll.clamped(count: after.rows.count, visible: window.count)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }
}

extension TreeControl {
  /// The cursor's row, the width of the tree, while it is in view at the last layout; the
  /// whole tree before the first layout, while no row has the cursor, or while the wheel
  /// moved it out of view.
  package var revealRect: Rect? {
    let model = model
    let state = settled(viewState)
    guard let window = window(state),
      let index = state.shaped(in: model).shape.index(of: state.shownCursor(in: model)),
      (window.first..<window.first + window.count).contains(index)
    else {
      return nil
    }
    return Rect(column: 0, row: index - window.first, columns: Int.max, rows: 1)
  }
}

/// What a ``Tree`` adds over the rows its tree control shows.
struct TreeProgram {
  /// The text the tree shows while it has no rows.
  var empty: Spans?
  // swiftlint:disable discouraged_optional_collection
  /// The open branches, when the program states them.
  var expanded: [ValueKey: Bool]?
  // swiftlint:enable discouraged_optional_collection
  /// Whether the program's open branches cannot be written.
  var foldsAreFixed = false
  /// The whole tree as nodes, with the branches `open` shows, which reads every item.
  var nodes: (_ open: [ValueKey: Bool]) -> [TreeNode]
}

extension TreeRows {
  /// The rows `state` shows in `model`.
  func shaped(_ state: TreeState, model: TreeModel) -> Shape {
    state.shaped(in: model).shape
  }
}

extension TreeRows.Shape {
  /// The row `index` as an event names it: by its text alone when its identity is text,
  /// and by the place of its row too otherwise, which tells apart two of one text.
  func name(of index: Int) -> TreeName {
    let row = rows[index]
    return TreeName(row.id, row: row.key.value.base is String ? nil : index)
  }

  /// The index of the row `name` names, none when no row shows it.
  func index(of name: TreeName) -> Int? {
    guard let row = name.row else {
      if let index = index(of: ValueKey(value: name.text)) {
        return index
      }
      // A described surface names a row by its text alone, whatever its identity is. Text
      // that two rows print names neither.
      var match: Int?
      for index in rows.indices where rows[index].id == name.text {
        guard match == nil else {
          return nil
        }
        match = index
      }
      return match
    }
    return rows.indices.contains(row) && rows[row].id == name.text ? row : nil
  }
}

// MARK: - State

/// A tree's rows with who owns its cursor, as its state reads them.
struct TreeModel: Equatable, Sendable {
  let rows: TreeRows
  var source: TreeCursorSource = .kept
  // swiftlint:disable discouraged_optional_collection
  /// The open branches, when the program states them.
  var expanded: [ValueKey: Bool]?
  // swiftlint:enable discouraged_optional_collection
  var foldsAreFixed = false
  /// Whether a row that goes hands the cursor to a neighbor, rather than to the first row.
  var selectsHeir = false
  /// Whether the program hears where the cursor goes.
  var hearsCursor = false
}

/// Where a tree last showed its cursor, which finds the row that takes its place.
struct TreeMemory: Equatable, Sendable {
  /// The branches from the top down to the cursor's item, and the item.
  var path: [ValueKey]
  /// For each of `path`, how many rows stood before it under the same branch.
  var places: [Int]
  /// The rows that follow the item and each branch over it, nearest first.
  var following: [TreeFollower]
  var previous: ValueKey?
  /// Whether the program was asked to move from an item that is gone.
  var isAsked = false
}

/// A row that followed the cursor's item, or a branch over it, at the depth of that one.
struct TreeFollower: Equatable, Sendable {
  var key: ValueKey
  var depth: Int
}

/// A tree's cursor and which of its parents are open: what the tree keeps for itself.
///
/// An item starts closed unless it was declared open; a reader's toggles hold from then on,
/// and an item whose declared `open` changes takes the new value over them. A branch that
/// is not there keeps its fold for when it comes back.
package struct TreeState: Equatable, Sendable {
  /// The id of the item the cursor is on; none until the first row is reached.
  var cursor: ValueKey?
  /// Whether each parent shows its children now.
  var open: [ValueKey: Bool] = [:]
  /// What each item last declared, so a changed declaration is noticed.
  var declared: [ValueKey: Bool] = [:]
  /// How far the rows are scrolled: the index of the first row in view.
  var scroll = ListScroll()
  /// The row the cursor was on when the rows last scrolled to show it, so a cursor that
  /// has moved since is shown again.
  var shown: ValueKey?
  /// Whether the wheel moved the rows last, so that a change of height leaves a cursor it
  /// scrolled out of view where it is.
  var wheeled = false
  var memory: TreeMemory?
  /// The row last chosen, folded or activated.
  var pressed: RowCursor.PressedRow?

  package init() {}

  /// This state for `model`, a changed declaration applied and the tree's own cursor on a
  /// row that shows, with the rows its folds show.
  func shaped(in model: TreeModel) -> (state: Self, shape: TreeRows.Shape) {
    let shape = model.rows.shape(
      open: model.expanded ?? open,
      declared: model.expanded == nil ? declared : [:],
      appliesDeclarations: model.expanded == nil)
    var state = self
    state.open = shape.open
    state.declared = shape.declared
    // A tree of the program's data keeps its cursor while it has no rows, for when they
    // come back.
    if !shape.rows.isEmpty || !model.selectsHeir {
      state.cursor =
        cursor.flatMap { resolve($0, in: model, shape, selectsHeir: model.selectsHeir) }
        ?? shape.rows.first?.key
    }
    return (state, shape)
  }

  /// This state reconciled, remembering where the cursor shows. A tree that keeps a cursor
  /// its program hears of leaves it where it was until the program has been told.
  func settled(in model: TreeModel) -> Self {
    var (state, shape) = shaped(in: model)
    var selected: ValueKey?
    switch model.source {
    case .kept:
      if model.hearsCursor, let cursor, state.cursor != cursor {
        state.cursor = cursor
      }
      selected = state.cursor
    case .stated(let key):
      selected = key
    }
    guard let selected, let index = shape.index(of: selected) else {
      return state
    }
    let rows = shape.rows
    var path = [selected]
    var parent = rows[index].parent
    while let key = parent {
      path.append(key)
      parent = shape.index(of: key).flatMap { rows[$0].parent }
    }
    var following: [TreeFollower] = []
    var depth = rows[index].depth
    for row in rows[(index + 1)...] where row.depth <= depth {
      following.append(TreeFollower(key: row.key, depth: row.depth))
      depth = row.depth - 1
    }
    var places = [Int](repeating: 0, count: path.count)
    depth = rows[index].depth
    for row in rows[..<index].reversed() where row.depth <= depth {
      if row.depth == depth {
        places[depth] += 1
      } else {
        depth = row.depth
      }
    }
    state.memory = TreeMemory(
      path: path.reversed(), places: places, following: following,
      previous: index > 0 ? rows[index - 1].key : nil)
    return state
  }

  /// The row that carries the cursor `key` on the rows of `shape`: its own, the nearest
  /// branch over it while a closed one hides it, or, when it is gone and `selectsHeir`, its
  /// heir.
  private func resolve(
    _ key: ValueKey, in model: TreeModel, _ shape: TreeRows.Shape, selectsHeir: Bool
  ) -> ValueKey? {
    if shape.index(of: key) != nil {
      return key
    }
    var path = model.rows.content.ancestry(of: key)
    if path.isEmpty, let memory, memory.path.last == key {
      path = memory.path
    }
    if let index = path.reversed().lazy.compactMap({ shape.index(of: $0) }).first,
      !shape.rows[index].isOpen
    {
      return shape.rows[index].key
    }
    guard selectsHeir, let memory, memory.path.last == key, !shape.rows.isEmpty else {
      return nil
    }
    return heir(memory, shape)
  }

  /// The row that takes the place of the item of `memory`, which is gone from `shape`. It
  /// is chosen beside the highest row that went, as a list chooses: the row that was after
  /// it, or else the one before it, or else the one now where it was. A branch with no row
  /// left under it is the heir itself.
  private func heir(_ memory: TreeMemory, _ shape: TreeRows.Shape) -> ValueKey? {
    let standing = memory.path.indices.dropLast().last {
      shape.index(of: memory.path[$0]) != nil
    }
    let gone = standing.map { $0 + 1 } ?? 0
    // A row that followed a branch still standing is outside it.
    if let next = memory.following.first(where: {
      $0.depth >= gone && shape.index(of: $0.key) != nil
    }) {
      return next.key
    }
    let branch = standing.map { memory.path[$0] }
    if let previous = memory.previous, previous != branch,
      shape.index(of: previous) != nil
    {
      return previous
    }
    let start = shape.index(of: branch)
    let depth = start.map { shape.rows[$0].depth + 1 } ?? 0
    var before = memory.places[gone]
    var found = branch
    for index in (start.map { $0 + 1 } ?? 0)..<shape.rows.count {
      let row = shape.rows[index]
      guard row.depth >= depth else {
        break
      }
      if row.depth == depth {
        found = row.key
        guard before > 0 else {
          break
        }
        before -= 1
      }
    }
    return found
  }

  /// The row that carries the cursor of `model`, none when the program states no item of
  /// the tree.
  func shownCursor(in model: TreeModel) -> ValueKey? {
    let (state, shape) = shaped(in: model)
    switch model.source {
    case .kept:
      return shape.rows.isEmpty ? nil : state.cursor
    case .stated(let key):
      return key.flatMap { resolve($0, in: model, shape, selectsHeir: false) }
    }
  }

  /// The row the program is yet to be told the cursor went to.
  func owed(in model: TreeModel) -> TreeName? {
    let (state, shape) = shaped(in: model)
    let target: ValueKey?
    switch model.source {
    case .kept:
      target = cursor == nil || cursor == state.cursor ? nil : state.cursor
    case .stated(let key):
      guard let key, let memory, memory.path.last == key, !memory.isAsked,
        resolve(key, in: model, shape, selectsHeir: false) == nil
      else {
        return nil
      }
      target = resolve(key, in: model, shape, selectsHeir: true)
    }
    return shape.index(of: target).map { shape.name(of: $0) }
  }

  /// The outcome of `event` on the tree of `model` in this state. A cursor the program owns
  /// is never written: the outcome names the row it should come to rest on instead.
  func applying(_ event: TreeEvent, in model: TreeModel) -> TreeOutcome {
    var (state, shape) = shaped(in: model)
    let shown = shownCursor(in: model)
    var moved: ValueKey?
    // A move asks for a row unless the program already states it, so the row that stands
    // in for a hidden cursor can be asked for; a fold asks only when the bar is elsewhere,
    // so opening that row brings the bar to the hidden item without asking.
    func rest(on key: ValueKey, isMove: Bool) {
      switch model.source {
      case .kept:
        if model.hearsCursor, cursor != key {
          moved = key
        }
        state.cursor = key
      case .stated(let stated): moved = key == (isMove ? stated : shown) ? nil : key
      }
    }
    func handled(toggled: TreeToggle? = nil) -> TreeOutcome {
      TreeOutcome(state: state, moved: moved, toggled: toggled, isHandled: true)
    }
    let ignored = TreeOutcome(state: state, isHandled: false)

    switch event {
    case .cursor(let name), .page(let name, _):
      guard let index = shape.index(of: name) else {
        return ignored
      }
      rest(on: shape.rows[index].key, isMove: true)
      return handled()
    case .scroll, .stay:
      return ignored
    case .activate(let name):
      // Only a row that shows and is no branch activates; the cursor comes to it first.
      guard let index = shape.index(of: name), !shape.rows[index].isParent else {
        return ignored
      }
      rest(on: shape.rows[index].key, isMove: true)
      var outcome = handled()
      outcome.activated = shape.rows[index].key
      return outcome
    case .fold(let name, let collapsed):
      let index = shape.index(of: name)
      let key = index.map { shape.rows[$0].key } ?? ValueKey(value: name.text)
      let isBranch =
        index.map { shape.rows[$0].isParent } ?? model.rows.content.isHiddenBranch(key)
      guard isBranch, !model.foldsAreFixed else {
        return ignored
      }
      if index != nil {
        rest(on: key, isMove: false)
      }
      guard (state.open[key] == true) == collapsed else {
        return handled()
      }
      state.open[key] = !collapsed
      return handled(toggled: TreeToggle(key: key, collapsed: collapsed))
    }
  }
}

/// Who owns a tree's cursor.
enum TreeCursorSource: Equatable, Sendable {
  /// The tree keeps it.
  case kept
  /// The program states it, `nil` for no item, and hears where a reader asks it to go.
  case stated(ValueKey?)
}

/// What an event did to a tree: the state it left, the row the program is to put its
/// cursor on, the fold it reports, the row it activates, and whether the tree took the
/// event.
struct TreeOutcome: Equatable, Sendable {
  var state: TreeState
  var moved: ValueKey?
  var toggled: TreeToggle?
  var activated: ValueKey?
  var isHandled: Bool

  init(
    state: TreeState, moved: ValueKey? = nil, toggled: TreeToggle? = nil, isHandled: Bool
  ) {
    self.state = state
    self.moved = moved
    self.toggled = toggled
    self.isHandled = isHandled
  }
}

/// A fold a tree reports.
struct TreeToggle: Equatable, Sendable {
  var key: ValueKey
  var collapsed: Bool
}

/// A row as an event names it.
struct TreeName: Equatable, Sendable {
  var text: String
  /// The place of the row among those that show, where text does not tell rows apart.
  var row: Int?

  init(_ text: String, row: Int? = nil) {
    self.text = text
    self.row = row
  }
}

/// What a key or the pointer asks of a tree.
enum TreeEvent: Equatable, Sendable {
  /// An item that is no branch activated, the cursor brought to it first.
  case activate(TreeName)

  /// The cursor to the row of an item.
  case cursor(TreeName)

  /// A branch opened or closed, its cursor row included when it shows.
  case fold(TreeName, collapsed: Bool)

  /// A page key: the cursor to a row, and the rows scrolled the same number of rows down,
  /// or up when negative.
  case page(TreeName, rows: Int)

  /// A turn of the wheel: the rows scrolled that many rows down, or up when negative,
  /// leaving the cursor.
  case scroll(Int)

  /// A move that goes nowhere, which the tree leaves to the views around it.
  case stay

  /// The event as it describes: an activation and a cursor move name their row, a fold is
  /// the reference's `toggle` with the item's id as `key` and `collapsed`, a page names its
  /// row and how far the rows scroll, and a scroll how many rows. A row whose id is not
  /// text is named with its place too.
  var described: DescribedEvent {
    func row(_ name: TreeName) -> DescriptionValue {
      guard let row = name.row else {
        return .string(name.text)
      }
      return .record(["id": .string(name.text), "row": .integer(row)])
    }
    func record(_ fields: [String: DescriptionValue], _ name: TreeName)
      -> DescriptionValue
    {
      var fields = fields
      fields["index"] = name.row.map(DescriptionValue.integer)
      return .record(fields)
    }
    return switch self {
    case .activate(let name): DescribedEvent(name: "activate", value: row(name))
    case .cursor(let name): DescribedEvent(name: "cursor", value: row(name))
    case .page(let name, let rows):
      DescribedEvent(
        name: "page",
        value: record(["row": .string(name.text), "rows": .integer(rows)], name))
    case .scroll(let rows): DescribedEvent(name: "scroll", value: .integer(rows))
    case .stay: RowCursor.stay
    case .fold(let name, let collapsed):
      DescribedEvent(
        name: "toggle",
        value: record(
          ["key": .string(name.text), "collapsed": .bool(collapsed)], name))
    }
  }

  /// The item whose row the event chooses, folds or activates.
  var item: TreeName? {
    switch self {
    case .activate(let name), .cursor(let name), .fold(let name, _): name
    case .page, .scroll, .stay: nil
    }
  }

  /// The tree event `event` describes, none for an event the tree does not take.
  init?(_ event: DescribedEvent) {
    func row(_ value: DescriptionValue) -> TreeName? {
      switch value {
      case .string(let id): return TreeName(id)
      case .record(let fields):
        guard case .string(let id)? = fields["id"],
          case .integer(let row)? = fields["row"]
        else {
          return nil
        }
        return TreeName(id, row: row)
      default: return nil
      }
    }
    func named(_ text: String, _ fields: [String: DescriptionValue]) -> TreeName {
      guard case .integer(let row)? = fields["index"] else {
        return TreeName(text)
      }
      return TreeName(text, row: row)
    }
    switch (event.name, event.value) {
    case ("activate", let value?):
      guard let name = row(value) else {
        return nil
      }
      self = .activate(name)
    case ("cursor", let value?):
      guard let name = row(value) else {
        return nil
      }
      self = .cursor(name)
    case ("scroll", .integer(let rows)?): self = .scroll(rows)
    case ("move", .name("stay")?): self = .stay
    case ("page", .record(let fields)?):
      guard case .string(let id)? = fields["row"],
        case .integer(let rows)? = fields["rows"]
      else {
        return nil
      }
      self = .page(named(id, fields), rows: rows)
    case ("toggle", .record(let fields)?):
      guard case .string(let id)? = fields["key"],
        case .bool(let collapsed)? = fields["collapsed"]
      else {
        return nil
      }
      self = .fold(named(id, fields), collapsed: collapsed)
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

  let model: TreeModel
  let state: TreeState
  let isFocused: Bool

  /// The rows the folds show.
  var rows: [TreeRow] {
    state.shaped(in: model).shape.rows
  }

  /// The index of the row that carries the cursor.
  var cursorIndex: Int? {
    state.shaped(in: model).shape.index(of: state.shownCursor(in: model))
  }

  /// How many rows the folds show.
  var rowCount: Int {
    rows.count
  }

  func naturalWidth(in environment: EnvironmentValues) -> Int {
    lines(width: nil, in: environment).map(\.width).max() ?? 0
  }

  /// The rows in view at `height` lines; every row when `height` is `nil` or the rows fit.
  func window(height: Int?) -> RowWindow {
    let (state, shape) = state.shaped(in: model)
    let cursor = state.shownCursor(in: model)
    return RowWindow(
      count: shape.rows.count, room: height, scroll: state.scroll,
      cursor: shape.index(of: cursor),
      revealsCursor: cursor != state.shown || !state.wheeled)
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
    var lines = lines(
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
  private func lines(
    width: Int?, in environment: EnvironmentValues, range: Range<Int>? = nil
  ) -> [RowLine] {
    let roles = environment.styleRoles
    let charset = environment.charset
    let (state, shape) = state.shaped(in: model)
    let allRows = shape.rows
    let cursor = state.shownCursor(in: model)
    let slot = charset == .ascii ? 4 : 2
    let secondary = roles[.secondary]
    let accent = roles[.accent]
    let border = roles[.border]
    let primary = roles[.primary]
    let bar = GlyphMark.selectionBar.glyph(in: charset).text
    let rail = GlyphMark.rail.glyph(in: charset).text
    return (range ?? allRows.indices).map { index in
      let row = allRows[index]
      let item = row.item()
      let isCursor = row.key == cursor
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
      let glyph = item.icon.map { $0.glyph(in: charset) } ?? .none
      let tone = item.tone.map { roles[$0.role] }
      line.append(glyph.text, tone ?? accent)
      line.append(String(repeating: " ", count: max(slot - glyph.cells, 0)))
      var label = item.label.rowLine(
        base: glyph.isNone ? tone ?? primary : primary, in: environment)
      if environment.kindLooks.treeFolders == .trailingSlash,
        row.isParent || item.icon == .folder || item.icon == .folderOpen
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
