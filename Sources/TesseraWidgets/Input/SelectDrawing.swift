import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

// MARK: - Query

/// The query line of an open searchable select: the text being typed and the count at its
/// right.
struct SelectQueryField: Equatable {
  var entry: TextEntry
  var state: TextEntryState
  var placeholder: String?
  var count: String

  /// The query as it draws in a room of `columns` cells, scrolled to its caret.
  func drawing(columns: Int) -> TextEntryDrawing {
    let size = TerminalSize(columns: max(columns, 0), rows: 1)
    var state = state
    state.isFocused = true
    entry.revealCaret(&state, size: size)
    return TextEntryDrawing(entry, state: state, size: size)
  }

  /// Writes the query in the `columns` cells from `column`, with the terminal's cursor at
  /// its caret.
  func render(
    in region: inout RenderRegion, column: Int, row: Int, columns: Int, fill: Style,
    roles: StyleRoles
  ) {
    let drawing = drawing(columns: columns)
    let styles = TextEntryDrawing.Styles(
      value: fill.merging(roles[.primary]), secondary: fill.merging(roles[.secondary]),
      selection: roles[.primary].merging(roles[.selectionFill]))
    let runs = drawing.runs(
      row: 0, styles: styles, cutMark: "",
      placeholder: placeholder.map { [TextSpan($0)] } ?? [])
    for run in runs {
      region.write(
        run.text, at: TerminalPosition(column: column + run.column, row: row),
        style: run.style)
    }
    if let caret = drawing.caret {
      region.requestCursor(
        at: TerminalPosition(column: column + caret.column, row: row))
    }
  }
}

// MARK: - Trigger

/// What a select's trigger shows.
struct SelectFace: Equatable {
  var label: String?
  var icon: IconName?
  var value: String
  var isPlaceholder: Bool
  /// Whether the trigger is as wide as its value, with no fill.
  var isQuiet: Bool
  var isSmall: Bool
  var isOpen: Bool
  var disabled: Disabling?
  /// The query line that takes the value's place, in an open field that is typed in.
  var query: SelectQueryField?
}

/// The one row of a select's trigger, and under it the reason a disabled one gives.
struct SelectTrigger: Equatable, LeafView {
  typealias Body = Never

  /// The cells of a field nothing gives a width.
  private static let fieldColumns = 24

  /// The narrowest trigger that keeps its label.
  private static let fewestLabelledColumns = 12

  let face: SelectFace

  /// The cells the query takes in a trigger of `columns` cells.
  static func queryColumns(_ query: SelectQueryField, in columns: Int) -> Int {
    max(columns - 3 - cellWidth(of: query.count), 0)
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    var columns = proposal.width ?? Self.fieldColumns
    var rows = 1
    let note = ControlNote(hint: nil, disabled: face.disabled)
    if let hugging = huggingColumns(environment.charset) {
      // The reason under a trigger as narrow as its value may run past it.
      let widest = max(hugging, note.map { cellWidth(of: $0.text) + 1 } ?? 0)
      columns = min(widest, proposal.width ?? widest)
    }
    if note != nil {
      rows = 2
    }
    return TerminalSize(columns: columns, rows: min(rows, proposal.height ?? rows))
  }

  /// The cells of a trigger that is as wide as its value, the `quiet` and the `sm` ones;
  /// `nil` for one that fills the width it is offered.
  private func huggingColumns(_ charset: Charset) -> Int? {
    guard face.isQuiet || face.isSmall else {
      return nil
    }
    var columns = 4 + cellWidth(of: face.value)
    columns += face.label.map { cellWidth(of: $0) + 2 } ?? 0
    return columns + cellWidth(of: iconText(charset))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let width = region.bounds.size.columns
    let columns = min(huggingColumns(environment.charset) ?? width, width)
    guard columns > 1 else {
      return
    }
    let roles = environment.styleRoles
    let charset = environment.charset
    let isDisabled = face.disabled != nil
    let look = well(in: environment)

    func write(_ text: String, _ column: Int, _ style: Style) {
      region.write(text, at: TerminalPosition(column: column, row: 0), style: style)
    }
    func ink(_ role: StyleRole) -> Style {
      look.fill.merging(roles[isDisabled ? .disabled : role])
    }

    if look.fill != Style() {
      write(String(repeating: " ", count: columns), 0, look.fill)
    }
    write(look.edges.leading, 0, look.fill.merging(look.edge))
    write(look.edges.trailing, columns - 1, look.fill.merging(look.edge))

    if let query = face.query {
      query.render(
        in: &region, column: 1, row: 0,
        columns: Self.queryColumns(query, in: columns), fill: look.fill, roles: roles)
      write(
        query.count, max(columns - 1 - cellWidth(of: query.count), 1), ink(.secondary))
    } else {
      // The value stands one cell in and leaves a blank, the chevron and the edge.
      let end = columns - 3
      var column = 1
      let icon = iconText(charset)
      if let label = face.label, columns >= Self.fewestLabelledColumns,
        column + cellWidth(of: label) + 2 + cellWidth(of: icon) < end
      {
        write(label, column, ink(.secondary))
        column += cellWidth(of: label) + 2
      }
      if !icon.isEmpty, column + cellWidth(of: icon) < end {
        write(icon, column, ink(.accent))
        column += cellWidth(of: icon)
      }
      let value = CellText.cut(
        face.value, to: max(end - column, 0), mark: charset.truncationMark)
      write(value, column, ink(face.isPlaceholder ? .secondary : .primary))
      if columns > 2 {
        write(charset == .ascii ? "v" : "▾", columns - 2, ink(.secondary))
      }
    }

    if let note = ControlNote(hint: nil, disabled: face.disabled),
      region.bounds.size.rows > 1
    {
      region.write(
        CellText.cut(note.text, to: width - 1, mark: charset.truncationMark),
        at: TerminalPosition(column: 1, row: 1), style: note.style(in: roles))
    }
  }

  /// The icon of the value and the gap after it. ASCII draws no icons: their names would
  /// not fit.
  private func iconText(_ charset: Charset) -> String {
    charset == .ascii ? "" : face.icon?.glyph(in: charset).beforeLabel ?? ""
  }

  /// The fill and the edges: those of an input's well, but a `quiet` trigger has no fill
  /// and no edges at rest.
  private func well(
    in environment: EnvironmentValues
  ) -> (fill: Style, edges: (leading: String, trailing: String), edge: Style) {
    let roles = environment.styleRoles
    let blank = (leading: " ", trailing: " ")
    guard face.disabled == nil else {
      let surface = roles[.surface]
      let fill = face.isQuiet ? Style() : surface
      let isBracketed =
        environment.charset == .ascii || roles.inputs.tier == .monochrome
      let edges =
        isBracketed
        ? (leading: "[", trailing: "]")
        : !face.isQuiet && surface.background == .default
          ? (leading: "│", trailing: "│") : blank
      return (fill, edges, roles[.disabled])
    }
    var status = TextEntryStatus()
    status.isFocused = environment.isFocused || face.isOpen
    status.isInvalid = environment.isFieldInvalid
    let look = TextEntryLook(status, in: environment)
    let isAtRest = !status.isFocused && !status.isInvalid
    return (
      face.isQuiet ? Style() : look.fill,
      face.isQuiet && isAtRest ? blank : look.edges, look.edge
    )
  }
}

// MARK: - Menu

/// The ring of a select's open menu in its layer.
///
/// The select keeps the cursor and takes the events: a press and a move over the options
/// make events nothing here takes, so the graph hands them to the select. The ring keeps
/// only where it is scrolled to.
struct SelectRing: DescribedView, StatefulView, SizeAwareView, Equatable {
  /// The lines a menu shows at a time.
  static let mostLines = 10

  var label: String
  /// Every option of the select, which the menu's width holds whatever the query leaves.
  var options: [SelectOption]
  var list: SelectList
  var selection: String?
  /// The value of the option the cursor is on.
  var cursor: String?
  var keyMoves: Int
  /// The query whose letters the labels mark.
  var query: String
  /// The query line at the head of the menu, when the field does not take it.
  var head: SelectQueryField?
  var emptyText: String
  /// The cells of the trigger, which the menu is at least as wide as.
  var anchorColumns: Int

  var viewState = RowRing.Position()
  var laidOut: LaidOutGeometry?

  private var headRows: Int {
    head == nil ? 0 : 2
  }

  /// The lines of the list the ring had room for at its last layout.
  private var visibleLines: Int? {
    laidOut.map { max($0.size.rows - 2 - headRows, 0) }
  }

  var bodyReadsLaidOutSize: Bool {
    true
  }

  var viewDescription: ViewDescription {
    ViewDescription(role: "selectMenu", label: label)
  }

  var pointerInterest: PointerInterest {
    [.motion, .presses, .wheel]
  }

  var declaredKeys: [KeyDeclaration] {
    guard cursor != nil, let visible = visibleLines else {
      return []
    }
    return RowRing.pageKeys(
      RowRing.page(list.lines, at: viewState.scroll, visible: visible))
  }

  var body: some View {
    SelectRingCells(ring: self, scroll: viewState.scroll)
  }

  /// The column the count of a query at the head of a menu of `columns` cells starts in.
  fileprivate static func countColumn(
    _ query: SelectQueryField, in columns: Int
  ) -> Int {
    max(columns - 2 - cellWidth(of: query.count), 2)
  }

  /// The cells that query takes, from the third one.
  private static func headQueryColumns(
    _ query: SelectQueryField, in columns: Int
  ) -> Int {
    countColumn(query, in: columns) - 3
  }

  func reconcile(_ state: inout RowRing.Position, isFocused: Bool) {
    guard let visible = visibleLines else {
      return
    }
    state.reconcile(
      list.lines, cursor: cursor, keyMoves: keyMoves, visible: visible,
      centersFirst: true)
  }

  func receive(
    _ event: DescribedEvent, state: inout RowRing.Position
  ) -> EventDisposition {
    guard event.name == "scroll", case .integer(let rows)? = event.value,
      let visible = visibleLines
    else {
      return .ignored
    }
    state.scroll = state.scroll.scrolled(
      by: rows, count: list.lines.count, visible: visible)
    return .handled
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }

  func activates(by event: DescribedEvent) -> Bool {
    event.name == "select"
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    if let head, case .press(.left) = pointer.kind, pointer.position.row == 1,
      (1..<pointer.size.columns - 1).contains(pointer.position.column)
    {
      let columns = Self.headQueryColumns(head, in: pointer.size.columns)
      let drawing = head.drawing(columns: columns)
      let cell = TerminalPosition(column: pointer.position.column - 2, row: 0)
      return head.entry.place(drawing.character(at: cell).place)
    }
    return RowRing.describedEvent(
      for: pointer, list.lines, at: viewState.scroll, head: headRows)
  }

  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart] {
    guard size.columns > 2 else {
      return []
    }
    let lines = list.lines
    let view = RowRing.view(
      of: lines.count, at: viewState.scroll,
      visible: max(size.rows - 2 - headRows, 0))
    return view.compactMap { index in
      lines[index].option.map { option in
        DescribedPart(
          role: "selectOption", label: option.title,
          rect: Rect(
            column: 1, row: index - view.lowerBound + 1 + headRows,
            columns: size.columns - 2, rows: 1),
          props: [
            "value": .string(option.value), "disabled": .bool(option.isDisabled),
          ])
      }
    }
  }

  /// Whether the options have a mark column: for the check of the value or for an icon.
  func hasMarks(_ charset: Charset) -> Bool {
    options.contains { $0.value == selection || charset != .ascii && $0.icon != nil }
  }

  /// The cells of the menu with its ring, before its trigger's width and the window's.
  func naturalColumns(_ charset: Charset) -> Int {
    let marks = hasMarks(charset)
    let mark = marks ? 2 : 0
    let trailing = marks ? 1 : 2
    var inner = 0
    for option in options {
      let detail = option.detail.map { cellWidth(of: $0) + 3 }
      inner = max(
        inner,
        Popover.gutter + mark + cellWidth(of: option.title) + (detail ?? trailing))
      if let group = option.group {
        inner = max(inner, Popover.gutter + cellWidth(of: group) + trailing)
      }
    }
    if list.options.isEmpty {
      inner = max(inner, cellWidth(of: emptyText) + 2)
    }
    if let head {
      let words = max(
        cellWidth(of: head.entry.text), head.placeholder.map { cellWidth(of: $0) } ?? 0)
      inner = max(inner, words + cellWidth(of: head.count) + 5)
    }
    return inner + 2
  }
}

/// The cells of a select's ring and of the lines in view.
private struct SelectRingCells: Equatable, LeafView {
  typealias Body = Never

  let ring: SelectRing
  let scroll: ListScroll

  private var headRows: Int {
    ring.head == nil ? 0 : 2
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let width = max(ring.naturalColumns(environment.charset), ring.anchorColumns)
    let height = min(ring.list.lines.count, SelectRing.mostLines) + 2 + headRows
    return TerminalSize(
      columns: min(width, proposal.width ?? width),
      rows: min(height, proposal.height ?? height))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    let roles = environment.styleRoles
    let charset = environment.charset
    let lines = ring.list.lines
    let visible = max(size.rows - 2 - headRows, 0)
    let view = RowRing.view(of: lines.count, at: scroll, visible: visible)
    let inner = max(size.columns - 2, 0)
    let marks = ring.hasMarks(charset)
    var rows = ring.head == nil ? [] : [PopoverRow(), .separator]
    rows += lines[view].map {
      row($0, innerWidth: inner, marks: marks, roles: roles, charset: charset)
    }
    let popover = Popover(rows: rows, innerWidth: inner)
    var canvas = CellCanvas(columns: popover.width, rows: popover.height)
    popover.draw(in: &canvas, column: 0, row: 0, roles: roles, charset: charset)
    if ring.list.options.isEmpty, visible > 0 {
      canvas.put(
        CellText.cut(
          ring.emptyText, to: inner - 2, mark: charset.truncationMark),
        column: 2, row: 1 + headRows, style: roles[.secondary])
    }
    RowRing.drawThumb(
      in: &canvas, column: popover.width - 1, row: 1 + headRows, count: lines.count,
      visible: visible, offset: view.lowerBound, style: roles[.accent],
      charset: charset)
    if environment.kindLooks.selectEdge == .joined {
      join(&canvas, roles: roles, charset: charset)
    }
    canvas.render(in: &region, base: environment.defaultStyle)
    if let head = ring.head, size.rows > 2 {
      let countColumn = SelectRing.countColumn(head, in: size.columns)
      head.render(
        in: &region, column: 2, row: 1, columns: countColumn - 3, fill: Style(),
        roles: roles)
      region.write(
        head.count, at: TerminalPosition(column: countColumn, row: 1),
        style: environment.defaultStyle.merging(roles[.secondary]))
    }
  }

  /// Runs the heavy edges of the trigger above into the ring's top side.
  private func join(_ canvas: inout CellCanvas, roles: StyleRoles, charset: Charset) {
    var style = roles[.focus]
    style.attributes.insert(.bold)
    let ascii = charset == .ascii
    canvas.put(ascii ? "+" : "┞", column: 0, row: 0, style: style)
    let end = min(ring.anchorColumns, canvas.size.columns) - 1
    let isCorner = end == canvas.size.columns - 1
    canvas.put(ascii ? "+" : isCorner ? "┦" : "┸", column: end, row: 0, style: style)
  }

  private func row(
    _ line: SelectList.Line, innerWidth: Int, marks: Bool, roles: StyleRoles,
    charset: Charset
  ) -> PopoverRow {
    switch line.content {
    case .empty:
      return PopoverRow()
    case .separator:
      return .separator
    case .header(let group):
      return PopoverRow(left: [PopoverText(group, roles[.secondary])])
    case .option(let option):
      var row = PopoverRow(
        isCurrent: !option.isDisabled && option.value == ring.cursor)
      let secondary = roles[option.isDisabled ? .disabled : .secondary]
      let text = option.isDisabled ? roles[.disabled] : Style()
      if marks {
        row.left = mark(of: option, roles: roles, charset: charset)
      }
      if let detail = option.detail {
        row.right = [PopoverText(detail, secondary)]
      }
      let room =
        innerWidth - Popover.gutter - 1 - row.leftWidth
        - (row.right.isEmpty ? 0 : row.rightWidth + 2)
      row.left += label(
        option.title, room: max(room, 0), style: text,
        match: option.isDisabled ? nil : roles[.accent], charset: charset)
      return row
    }
  }

  /// The two cells of the mark column: the check of the value, else the option's icon.
  private func mark(
    of option: SelectOption, roles: StyleRoles, charset: Charset
  ) -> [PopoverText] {
    let style = roles[option.isDisabled ? .disabled : .accent]
    if option.value == ring.selection {
      return [PopoverText(charset.checkMark + " ", style)]
    }
    guard charset != .ascii, let icon = option.icon?.glyph(in: charset), !icon.isNone
    else {
      return [PopoverText("  ", Style())]
    }
    return [PopoverText(icon.beforeLabel, style)]
  }

  /// `title` cut to `room` cells, with the letters of the query bold in `match`.
  private func label(
    _ title: String, room: Int, style: Style, match: Style?, charset: Charset
  ) -> [PopoverText] {
    let cut = CellText.cut(title, to: room, mark: charset.truncationMark)
    guard var match, let found = SelectList.match(of: ring.query, in: title) else {
      return [PopoverText(cut, style)]
    }
    match.attributes.insert(.bold)
    // A cut label keeps its marks on the letters it still shows.
    let shown =
      cut == title
      ? title.count : max(cut.count - charset.truncationMark.count, 0)
    let start = min(found.lowerBound, shown)
    let end = min(found.upperBound, shown)
    let pieces = [
      (cut.prefix(start), style), (cut.dropFirst(start).prefix(end - start), match),
      (cut.dropFirst(end), style),
    ]
    return pieces.compactMap { piece, style in
      piece.isEmpty ? nil : PopoverText(String(piece), style)
    }
  }
}
