import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// How a ``TableControl`` draws a button in a cell.
@_spi(Looks) public enum TableButtonLook: KindLook {
  /// The table's own chip: a faint fill in the colour of the button's role between squared
  /// caps, bare when quiet, dim when disabled.
  case chip
  /// The same cells drawn with a button's palette: a standard button's surface chip, a
  /// primary one solid, a danger one tinted only with colour, a disabled one dim.
  case palette
}

/// Rows of cells under column headers: rows that can be picked, sorted and acted on
/// (`table`).
///
/// The table never selects, picks, sorts or orders rows itself: the program states the
/// rows in order and the selection, the picks and the sort (`selected`, `picked`, `sort`),
/// and hears what a reader asks for in ``onSelect(_:)``, ``onActivate(_:)``,
/// ``onChange(_:)``, ``onAction(_:)`` and ``onSort(_:)``. A table that is picked from and
/// not selectable keeps a cursor of its own that the keys move. The arrow of a sorted
/// header follows the program's sort alone, as the order of the rows does.
///
/// A table takes the height it is offered, down to its header, a row and its selection bar.
/// Rows that do not fit scroll under the fixed header, with a scroll mark in the table's
/// last column beside them. The wheel scrolls them three rows a notch and leaves the
/// selection where it is; a key or a click on a row scrolls the rows to show the row it
/// acts on, and the rows scroll to show the selection when the program moves it.
///
/// A table that is selectable or picked from takes focus. `↓`, `↑`, `Home` and `End` move
/// to the next, previous, first and last enabled row, `PgDn` and `PgUp` move a view of rows
/// further and scroll the rows as far, so the cursor keeps its line, `Enter` activates the
/// cursor row, `Space` picks or unpicks it, and the keys of a button in the cursor row, or
/// of a button in the selection bar while rows are picked, press that button. A view is the
/// rows of the table in view and on screen, and a button cell's key is bound while its
/// column shows at the table's width.
@_spi(Kinds) public struct TableControl: InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "table" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("columns", \.columns),
      KindProp("rows", \.styledRows),
      KindProp("selectable", \.isSelectable),
      KindProp("selected", \.selectedID),
      KindProp("empty", \.empty),
      KindProp("sort", \.sort),
      KindProp("multi", \.isMulti),
      KindProp("picked", \.sentPicks),
      KindProp("variant", \.variant),
      KindProp("bar", \.styledBar),
      KindProp("hint", \.hint),
    ]
  }

  /// The columns, left to right.
  public var columns: [TableControlColumn]
  /// The rows, top to bottom.
  public var rows: [TableControlRow]
  /// Whether rows take clicks.
  public var isSelectable = false
  /// Which row is highlighted, by its id.
  public var selected: String?
  /// A quiet note that stands in for the rows of an empty table.
  public var empty: Spans?
  /// Which column orders the rows, and in which direction.
  public var sort: TableControlSort?
  /// Whether a reader can pick more than one row.
  public var isMulti = false
  /// The ids of the picked rows.
  public var picked: [String] = []
  /// The buttons of the selection bar, left to right.
  public var bar: [TableControlButton] = []
  /// A quiet remark in the selection bar, following the number of rows picked.
  public var hint: Spans?

  /// What the table keeps for itself between events: its cursor, the row picked last
  /// and how far its rows are scrolled. The graph holds it for the node and writes it
  /// before anything reads the table.
  package var viewState = TableState()

  /// Where the graph last laid the table out: its size and the part of it on screen.
  package var laidOut: LaidOutGeometry?

  /// The program's side of a ``Table``, `nil` in a table that a host sent.
  var program: TableProgram?
  private var handlers = TableHandlers()

  private var style = TableStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// The look of picks and sort the table is sent as. Both draw alike in cells, so no
  /// drawing reads it.
  package var variant: TableVariant? {
    style.variant
  }

  /// The style of the environment around the table, which its buttons draw in, are measured
  /// in and are sent in where they name none.
  private(set) var buttonStyle = ButtonStyle.automatic

  /// The rows as they are sent, each button cell in the style it draws in.
  private var styledRows: [TableControlRow] {
    let rows = source.all(columns)
    guard buttonStyle != .automatic else {
      return rows
    }
    return rows.map { row in
      var row = row
      row.cells = row.cells.mapValues { cell in
        guard case .button(let button) = cell.content else {
          return cell
        }
        return .button(button.styled(buttonStyle))
      }
      return row
    }
  }

  /// The selection bar's buttons as they are sent, each in the style it draws in.
  private var styledBar: [TableControlButton] {
    bar.map { $0.styled(buttonStyle) }
  }

  package var takesFocus: Bool {
    choosesRows
      || program != nil && (sortsHeads || viewState.overflows || keys.pressButtons)
  }

  package var keyBindings: [KeyDeclaration] {
    keys.declarations
  }

  /// Which events the program reads. That of a ``Table`` is told of each one, and has no
  /// use for an activation unless it says so.
  private var reads: TableReads {
    if let program {
      return TableReads(
        activation: program.activate != nil, change: true, action: true, selection: true)
    }
    return TableReads(
      activation: handlers.activation != nil, change: handlers.change != nil,
      action: handlers.action != nil, selection: handlers.selection != nil)
  }

  /// The table's keys, and those of the disabled buttons in the cursor row and in the
  /// selection bar.
  package var ownedKeys: [KeyPattern] {
    let keys = keys
    return keys.declarations.map(\.key) + keys.disabledButtons
  }

  private var keys: TableKeys {
    TableKeys(table: self, state: viewState, geometry: laidOut, reads: reads)
  }

  package var pointerEvents: PointerInterest {
    [.hover, .presses, .wheel]
  }

  /// The choice of the first row that can be chosen, sent as focus arrives while the
  /// program reads the selection of a selectable table and no row is selected, so the
  /// focused table shows where it stands; the first Down sends the same. A table that is
  /// only picked from keeps a cursor of its own on a row, and sends nothing.
  package var focusEvent: DescribedEvent? {
    guard isSelectable, choosesRows, reads.selection, viewState.cursor == nil,
      let first = start(of: .next, from: viewState)
    else {
      return nil
    }
    return TableEvent.select(first).described
  }

  package var stateDescription: [String: DescriptionValue] {
    var description: [String: DescriptionValue] = [:]
    if let cursor = viewState.cursor {
      description["cursor"] = .string(cursor)
    }
    if let head = keyedHead(in: viewState) {
      description["head"] = .string(head.id)
    }
    if let sort {
      description["sort"] = .string("\(sort.column) \(sort.direction)")
    }
    // The offset the rows show at in the last layout, which can differ from the one kept
    // when the layout scrolled them to the cursor: a view writes no state after layout.
    let drawing = TableDrawing(self, state: viewState, isFocused: true)
    let window = window(viewState)
    description["scroll"] = .integer(window?.first ?? viewState.scroll.offset)
    if let window {
      description["content"] = .integer(source.count)
      description["viewport"] = .integer(window.count)
      // The line of the table's frame its first visible row is drawn on: under the header.
      description["viewportLine"] = .integer(drawing.headLines)
    }
    if let cursor = viewState.cursor,
      let index = source.index(of: cursor)
    {
      description["selectedRow"] = .integer(index)
    }
    description["wheeled"] = .bool(viewState.wheeled)
    return description
  }

  public var body: some View {
    EnvironmentReader { environment in
      TableLeaf(
        drawing: TableDrawing(self, state: viewState, isFocused: environment.isFocused))
    }
  }

  /// A table with `columns` across and `rows` down, each in the order given. It has a
  /// header row if at least one column is headed.
  public init(columns: [TableControlColumn], rows: [TableControlRow]) {
    self.columns = columns
    self.rows = rows
  }

  /// The part of each of `lines`, given the targets of the rows in `hits`.
  ///
  /// A press selects the row only where no other target of the row takes it, so a row names
  /// the free cell nearest the middle, or none when buttons cover the row. `hits` is read
  /// once, whatever the number of rows.
  static func rowParts(
    lines: [TableRowLine], hits: some Sequence<TableHit>, width: Int
  ) -> [DescribedPart] {
    var othersByRow: [Int: [TableHit]] = [:]
    for hit in hits {
      if case .row = hit.target {
        continue
      }
      othersByRow[hit.row, default: []].append(hit)
    }
    let middle = width / 2
    return lines.map { line in
      let others = othersByRow[line.row] ?? []
      let free = (0..<width).filter { column in
        !others.contains { $0.columns.contains(column) }
      }
      let press: DescribedPart.Press =
        free.min { abs($0 - middle) < abs($1 - middle) }.map {
          .cell(TerminalPosition(column: $0, row: line.row))
        } ?? .nowhere
      return DescribedPart(
        role: "tableRow", label: line.id,
        rect: Rect(column: 0, row: line.row, columns: width, rows: 1),
        props: ["id": .string(line.id), "disabled": .bool(line.isDisabled)],
        press: press)
    }
  }

  /// This table calling `action` with the id of the row a reader selects, by a click or a
  /// move, when it is not the row already selected.
  public func onSelect(_ action: @escaping (_ id: String) -> Void) -> Self {
    var copy = self
    copy.handlers.selection = action
    return copy
  }

  /// This table calling `action` with the id of the row a reader activates, by `Enter` or
  /// the pointer: the second press of a double press, or, on a selectable table that is
  /// not ``multi(_:)``, the release of a single press under ``RowActivation/firstPress``
  /// (`rowActivates(on:)`). A row that is not selected is selected first, so
  /// ``onSelect(_:)`` hears it before `action` does.
  public func onActivate(_ action: @escaping (_ id: String) -> Void) -> Self {
    var copy = self
    copy.handlers.activation = action
    return copy
  }

  /// This table calling `action` with the ids of the rows that should now be picked, in row
  /// order, when a reader picks or unpicks one, picks a range, or clears the picks.
  public func onChange(_ action: @escaping (_ picked: [String]) -> Void) -> Self {
    var copy = self
    copy.handlers.change = action
    return copy
  }

  /// This table calling `action` with the act of a button a reader presses and the ids of
  /// the rows it is for: the row of a button cell, or the picked rows of a bar button.
  public func onAction(
    _ action: @escaping (_ action: ActionName, _ rows: [String]) -> Void
  ) -> Self {
    var copy = self
    copy.handlers.action = action
    return copy
  }

  /// This table calling `action` with the sort a reader asks for by clicking a sortable
  /// header: the other direction when the column is sorted, else ascending.
  public func onSort(_ action: @escaping (_ sort: TableControlSort) -> Void) -> Self {
    var copy = self
    copy.handlers.sorting = action
    return copy
  }

  /// This table whose rows take clicks when `selectable` is true.
  public func selectable(_ selectable: Bool = true) -> Self {
    setting(\.isSelectable, selectable)
  }

  /// This table with the row whose id is `id` drawn selected.
  public func selected(_ id: String?) -> Self {
    setting(\.selected, id)
  }

  /// This table saying `text`, quietly and in the middle, in place of missing rows.
  public func empty(_ text: some SpansConvertible) -> Self {
    setting(\.empty, text.spans)
  }

  /// This table sorted by `sort`, the column's header drawn with its arrow.
  public func sort(_ sort: TableControlSort?) -> Self {
    setting(\.sort, sort)
  }

  /// This table with any number of rows pickable, or none when `false`.
  public func multi(_ multi: Bool = true) -> Self {
    setting(\.isMulti, multi)
  }

  /// This table with the rows whose ids are `ids` picked.
  public func picked(_ ids: [String]) -> Self {
    setting(\.picked, ids)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    buttonStyle = environment.buttonStyle
    style = environment.tableStyle
    wording = environment.wording
  }

  /// This table with `buttons` in its selection bar, left to right.
  public func bar(_ buttons: [TableControlButton]) -> Self {
    setting(\.bar, buttons)
  }

  /// This table with `hint` after the count in its selection bar, muted.
  public func hint(_ hint: some SpansConvertible) -> Self {
    setting(\.hint, hint.spans)
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let environment = laidOut?.environment ?? EnvironmentValues(charset: charset)
    let frame = TableDrawing(self, state: viewState, isFocused: true)
      .frame(width: size.columns, height: size.rows, in: environment)
    var parts: [DescribedPart] = []
    for head in frame.heads {
      guard case .head(let id) = head.target,
        let column = columns.first(where: { $0.id == id })
      else {
        continue
      }
      parts.append(
        DescribedPart(
          role: "headerCell", label: column.head?.labelText ?? id,
          rect: Rect(
            column: head.columns.lowerBound, row: head.row, columns: head.columns.count,
            rows: 1),
          props: ["id": .string(id), "sortable": .bool(column.sortable)]))
    }
    parts += Self.rowParts(lines: frame.rowLines, hits: frame.hits, width: size.columns)
    return parts
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let state = viewState
    let environment = pointer.drawnEnvironment
    let drawing = TableDrawing(self, state: state, isFocused: true)
    switch pointer.kind {
    case .press(.left), .release(.left), .release(nil):
      break
    case .scroll(let direction):
      guard
        drawing.window(
          width: pointer.size.columns, height: pointer.size.rows, in: environment
        ).overflows
      else {
        return nil
      }
      switch direction {
      case .down: return TableEvent.scroll(ListScroll.wheelRows).described
      case .up: return TableEvent.scroll(-ListScroll.wheelRows).described
      default: return nil
      }
    default:
      return nil
    }
    // The rest of a click that acted on a row acts on nothing more, whatever row or button is
    // under it now.
    let isRest = pointer.clickCount > 1 || pointer.isNearLastPress
    if case .press = pointer.kind, state.rest == .everywhere, isRest {
      return TableEvent.consume.described
    }
    let frame = drawing.frame(
      width: pointer.size.columns, height: pointer.size.rows, in: environment)
    // The target at a cell: a button, a head or the bar before the row it lies on.
    func target(at position: TerminalPosition) -> TableTarget? {
      let hits = frame.hits.filter {
        $0.row == position.row && $0.columns.contains(position.column)
      }
      let specific = hits.first { hit in
        if case .row = hit.target {
          return false
        }
        return true
      }
      return (specific ?? hits.first)?.target
    }
    guard let hit = target(at: pointer.position) else {
      // A click that slips off its target goes on, so its next press is still the rest of it.
      if case .press = pointer.kind, state.rest != nil, isRest {
        return TableEvent.consume.described
      }
      return nil
    }
    if case .release = pointer.kind {
      return TableEvent.released(on: hit, pointer: pointer, table: self, state: state)?
        .described
    }
    // Nor does the rest of a click that opened the bar press a button of it.
    if state.rest == .bar, isRest {
      switch hit {
      case .bar, .clear: return TableEvent.consume.described
      case .button, .head, .row: break
      }
    }
    return TableEvent.pressed(hit, pointer: pointer, table: self, state: state)?.described
  }

  /// A press chooses a row, or picks it, only in a table that is ``selectable(_:)`` or
  /// ``multi(_:)``; the rows of any other table are only read, so they draw no hover.
  package func drawsHover(in environment: EnvironmentValues) -> Bool {
    environment.rowHover && choosesRows
  }

  /// The index of the enabled row under the pointer, whichever of its cells the pointer is
  /// on, outside the scroll mark's column.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    let environment = pointer.drawnEnvironment
    let row = TableDrawing(self, state: viewState, isFocused: true)
      .row(at: pointer.position, in: pointer.size, environment: environment)
    return row.flatMap { source.isEnabled($0) ? $0 : nil }
  }

  /// Activating a row acts for the app; choosing, picking and sorting do not. The buttons of
  /// a program act for it too, since a row may be gone after one; those of a host do not, as
  /// a ``Button`` does not.
  package func activates(by event: DescribedEvent) -> Bool {
    switch TableEvent(event) {
    case .activate: true
    case .action, .barAction, .change(_, nil): program != nil
    default: false
    }
  }

  package func reconcile(_ state: inout TableState, isFocused: Bool) {
    if !isFocused {
      state.head = nil
    }
    if let program {
      state.take(program)
    }
    state = keeping(state).settled(state)
  }

  /// This table with `state` for its own.
  private func keeping(_ state: TableState) -> Self {
    var table = self
    table.viewState = state
    return table
  }

  /// The rows in view in `state` at the last layout; `nil` before the first.
  private func window(_ state: TableState) -> RowWindow? {
    laidOut.map { geometry in
      let environment = geometry.environment
      return TableDrawing(self, state: state, isFocused: true)
        .window(width: geometry.size.columns, height: geometry.size.rows, in: environment)
    }
  }

  /// `state` reconciled with this table and, once it is laid out, holding the offset its
  /// rows show at, the cursor shown.
  private func settled(_ state: TableState) -> TableState {
    var state = state.reconciled(with: self)
    if state.cursor != state.shown {
      state.wheeled = false
    }
    if let window = window(state) {
      state.scroll = ListScroll(offset: window.first)
      state.overflows = window.overflows
      state.shown = state.cursor
    }
    return state
  }

  package func receive(_ event: DescribedEvent, state: inout TableState)
    -> EventDisposition
  {
    guard let event = TableEvent(event) else {
      return .ignored
    }
    return keeping(state).receive(event, state: &state)
  }

  private func receive(_ event: TableEvent, state: inout TableState) -> EventDisposition {
    let settled = settled(state)
    let window = window(settled)
    if case .scroll(let rows) = event {
      guard let window, window.overflows else {
        return .ignored
      }
      let scroll = settled.scroll.scrolled(
        by: rows, count: source.count, visible: window.count)
      // A turn that moves no row is left to the scroll view that holds the table.
      guard scroll != settled.scroll else {
        return .ignored
      }
      state = settled
      state.scroll = scroll
      // Only a turn that leaves the cursor out of view keeps a resize from showing it.
      let first = state.scroll.offset
      state.wheeled =
        TableDrawing(self, state: state, isFocused: true).cursorIndex.map {
          !(first..<(first + window.count)).contains($0)
        } ?? false
      return .handled
    }
    let outcome = settled.applying(event, to: self)
    guard outcome.isHandled else {
      return .ignored
    }
    var next = outcome.state
    if let window, window.overflows {
      next.scroll = scrolled(
        settled.scroll, by: event, from: settled.cursor, to: next.cursor, in: window)
      next.shown = next.cursor
    }
    // A key that moves nothing, and shows no cursor the wheel scrolled out of view, is
    // left to the views around the table: a scroll view scrolls, the program hears it.
    if event == .stay, next.scroll == settled.scroll {
      return .ignored
    }
    if event.row != nil || event == .stay || event == .head(nil) {
      next.wheeled = false
    }
    next.rest = settled.rest(after: event, on: self)
    state = next
    for report in outcome.reports {
      if let program {
        tell(program, report)
        continue
      }
      switch report {
      case .action(let action, let rows): handlers.action?(action, rows)
      case .activate(let id): handlers.activation?(id)
      case .change(let ids): handlers.change?(ids)
      case .clear: handlers.change?([])
      case .select(let id): handlers.selection?(id)
      case .sort(let sort): handlers.sorting?(sort)
      }
    }
    return .handled
  }
}

extension TableControl {
  /// The head the keys are on, else the cursor's row, the width of the table, while it is in
  /// view at the last layout; the whole table before the first layout, while no row has the
  /// cursor, or while the wheel moved it out of view.
  package var revealRect: Rect? {
    if let head = keyedHead(in: viewState)?.columns {
      // From the bar beside it on.
      let start = max(head.lowerBound - 2, 0)
      return Rect(column: start, row: 0, columns: head.upperBound - start, rows: 1)
    }
    guard let geometry = laidOut, let cursor = viewState.cursor,
      let index = source.index(of: cursor)
    else {
      return nil
    }
    let drawing = TableDrawing(self, state: viewState, isFocused: true)
    let environment = geometry.environment
    let window = drawing.window(
      width: geometry.size.columns, height: geometry.size.rows, in: environment)
    guard (window.first..<window.first + window.count).contains(index) else {
      return nil
    }
    return Rect(
      column: 0, row: drawing.headLines + index - window.first, columns: Int.max, rows: 1)
  }
}

extension TableControl {
  /// `scroll` after `event` moves the cursor from `previous` to `cursor`, with `window` in
  /// view: a page scrolled as many rows as it moves the cursor when the cursor was in view,
  /// then moved the least distance that shows the row the event acts on, or the cursor for
  /// a key that moves nothing.
  fileprivate func scrolled(
    _ scroll: ListScroll, by event: TableEvent, from previous: String?,
    to cursor: String?,
    in window: RowWindow
  ) -> ListScroll {
    var scroll = scroll
    if case .page(_, let rows) = event, let place = source.index(of: previous),
      (window.first..<(window.first + window.count)).contains(place)
    {
      scroll = scroll.scrolled(by: rows, count: source.count, visible: window.count)
    }
    let isBack = event == .stay || event == .head(nil)
    if let row = source.index(of: event.row ?? (isBack ? cursor : nil)) {
      scroll = scroll.revealing(row, count: source.count, visible: window.count)
    }
    return scroll
  }
}

/// Which of a table's events the program reads: a key whose event nobody reads does
/// nothing, so the table does not declare it.
struct TableReads {
  var activation: Bool
  var change: Bool
  var action: Bool
  var selection: Bool
}

private struct TableHandlers {
  var activation: ((String) -> Void)?
  var action: ((ActionName, [String]) -> Void)?
  var change: (([String]) -> Void)?
  var selection: ((String) -> Void)?
  var sorting: ((TableControlSort) -> Void)?
}
