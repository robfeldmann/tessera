import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// How a ``Table`` draws a button in a cell.
@_spi(Looks) public enum TableButtonLook: KindLook {
  /// The table's own chip: a faint fill in the variant's colour between squared caps, bare
  /// when quiet, dim when disabled.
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
/// not selectable keeps a cursor of its own that the keys move; a sorted header a reader
/// clicks turns its arrow at once, and holds until the program states another sort.
///
/// A table that is selectable or picked from takes focus. `↓`, `↑`, `Home` and `End` move
/// to the next, previous, first and last enabled row, `PgDn` and `PgUp` move a view of rows
/// further, `Enter` activates the cursor row, `Space` picks or unpicks it, and the keys of
/// a button in the cursor row, or of a button in the selection bar while rows are picked,
/// press that button. A view is the rows of the table that show on screen, and a button
/// cell's key is bound while its column shows at the table's width.
@_spi(Kinds) public struct Table: InteractiveKind, SizeAwareView {
  package static var role: String { "table" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("columns", \.columns),
      KindProp("rows", \.rows),
      KindProp("selectable", \.isSelectable),
      KindProp("selected", \.selected),
      KindProp("empty", \.empty),
      KindProp("sort", \.sort),
      KindProp("multi", \.isMulti),
      KindProp("picked", \.picked),
      KindProp("variant", \.variant),
      KindProp("bar", \.bar),
      KindProp("hint", \.hint),
    ]
  }

  /// The columns, left to right.
  public var columns: [TableColumn]
  /// The rows, top to bottom.
  public var rows: [TableRow]
  /// Whether rows take clicks.
  public var isSelectable = false
  /// The id of the row drawn selected.
  public var selected: String?
  /// The muted text shown when there are no rows.
  public var empty: Spans?
  /// The column the rows are sorted by.
  public var sort: TableSort?
  /// Whether rows are picked several at a time.
  public var isMulti = false
  /// The ids of the picked rows.
  public var picked: [String] = []
  /// How picks and the sort look.
  public var variant: TableVariant?
  /// The buttons of the selection bar, left to right.
  public var bar: [TableButton] = []
  /// The muted text after the count in the selection bar.
  public var hint: Spans?

  /// What the table keeps for itself between events: its cursor, the row picked last and
  /// the sort a reader asked for. The graph holds it for the node and writes it before
  /// anything reads the table.
  package var viewState = TableState()

  /// Where the graph last laid the table out: its size and the part of it on screen.
  package var laidOut: LaidOutGeometry?

  private var handlers = TableHandlers()

  package var takesFocus: Bool {
    isSelectable || isMulti
  }

  package var keyBindings: [KeyDeclaration] {
    TableKeys(
      table: self, state: viewState, geometry: laidOut,
      reads: TableReads(
        activation: handlers.activation != nil, change: handlers.change != nil,
        action: handlers.action != nil, selection: handlers.selection != nil)
    ).declarations
  }

  package var pointerEvents: PointerInterest {
    .presses
  }

  package var stateDescription: [String: DescriptionValue] {
    var description: [String: DescriptionValue] = [:]
    if let cursor = viewState.cursor {
      description["cursor"] = .string(cursor)
    }
    if let sort = viewState.sort {
      description["sort"] = .string("\(sort.column) \(sort.direction)")
    }
    return description
  }

  public var body: some View {
    EnvironmentReader { environment in
      RowsLeaf(
        drawing: TableDrawing(self, state: viewState, isFocused: environment.isFocused))
    }
  }

  /// A table of `rows`, top to bottom, under `columns`, left to right. The header row
  /// exists only when some column has a head.
  public init(columns: [TableColumn], rows: [TableRow]) {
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
  /// move.
  public func onSelect(_ action: @escaping (_ id: String) -> Void) -> Self {
    var copy = self
    copy.handlers.selection = action
    return copy
  }

  /// This table calling `action` with the id of the row a reader activates, by `Enter` or a
  /// double click.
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
  public func onAction(_ action: @escaping (_ act: Act, _ rows: [String]) -> Void) -> Self
  {
    var copy = self
    copy.handlers.action = action
    return copy
  }

  /// This table calling `action` with the sort a reader asks for by clicking a sortable
  /// header: the other direction when the column is sorted, else ascending.
  public func onSort(_ action: @escaping (_ sort: TableSort) -> Void) -> Self {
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

  /// This table with `text` shown, muted and centered, when it has no rows.
  public func empty(_ text: some SpansConvertible) -> Self {
    setting(\.empty, text.spans)
  }

  /// This table sorted by `sort`, the column's header drawn with its arrow.
  public func sort(_ sort: TableSort?) -> Self {
    setting(\.sort, sort)
  }

  /// This table whose rows are picked several at a time when `multi` is true.
  public func multi(_ multi: Bool = true) -> Self {
    setting(\.isMulti, multi)
  }

  /// This table with the rows whose ids are `ids` picked.
  public func picked(_ ids: [String]) -> Self {
    setting(\.picked, ids)
  }

  /// This table's look of picks and sort.
  public func variant(_ variant: TableVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This table with `buttons` in its selection bar, left to right.
  public func bar(_ buttons: [TableButton]) -> Self {
    setting(\.bar, buttons)
  }

  /// This table with `hint` after the count in its selection bar, muted.
  public func hint(_ hint: some SpansConvertible) -> Self {
    setting(\.hint, hint.spans)
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    var environment = EnvironmentValues()
    environment.charset = charset
    let frame = TableDrawing(self, state: viewState, isFocused: true)
      .frame(width: size.columns, in: environment)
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
    guard case .press(.left) = pointer.kind else {
      return nil
    }
    let state = viewState
    var environment = EnvironmentValues()
    environment.charset = pointer.charset
    let frame = TableDrawing(self, state: state, isFocused: true)
      .frame(width: pointer.size.columns, in: environment)
    let hits = frame.hits.filter {
      $0.row == pointer.position.row && $0.columns.contains(pointer.position.column)
    }
    let specific = hits.first { hit in
      if case .row = hit.target {
        return false
      }
      return true
    }
    guard let hit = specific ?? hits.first else {
      return nil
    }
    return TableEvent.pressed(hit.target, pointer: pointer, table: self, state: state)?
      .described
  }

  package func reconcile(_ state: inout TableState, isFocused: Bool) {
    state = state.reconciled(with: self)
  }

  package func receive(_ event: DescribedEvent, state: inout TableState)
    -> EventDisposition
  {
    guard let event = TableEvent(event) else {
      return .ignored
    }
    let outcome = state.applying(event, to: self)
    guard outcome.isHandled else {
      return .ignored
    }
    state = outcome.state
    for report in outcome.reports {
      switch report {
      case .action(let act, let rows): handlers.action?(act, rows)
      case .activate(let id): handlers.activation?(id)
      case .change(let ids): handlers.change?(ids)
      case .select(let id): handlers.selection?(id)
      case .sort(let sort): handlers.sorting?(sort)
      }
    }
    return .handled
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
  var action: ((Act, [String]) -> Void)?
  var change: (([String]) -> Void)?
  var selection: ((String) -> Void)?
  var sorting: ((TableSort) -> Void)?
}
