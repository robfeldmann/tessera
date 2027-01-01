@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

// MARK: - Query

/// A query on one line with its count at the right: the line a searchable picker is typed
/// in, with its label and search icon before the query, and the query line of a picker.
struct QueryLine: Equatable {
  /// Where the parts of a line stand, in cells from its start.
  private struct Parts {
    /// The label, when it shows, which stands at the start.
    var label: String?
    /// The icon and the gap after it; empty when it does not show.
    var icon: String
    var iconColumn: Int
    var queryColumn: Int
    var queryColumns: Int
    var showsCount: Bool
  }

  /// The fewest cells a query keeps beside the other parts of its line.
  fileprivate static let fewestColumns = 8

  var entry: TextEntry
  var state: TextEntryState
  /// What shows while the query is empty.
  var placeholder: String?
  var count: String

  /// The search icon and the gap after it, in the charsets that have its glyph.
  static func icon(_ charset: Charset) -> String {
    IconName.search.glyph(in: charset).beforeLabel
  }

  /// The parts of a line of `room` cells. As it narrows the count gives way first, then
  /// the label, then the icon, so the query keeps its room the longest. The count shows
  /// wherever the parts that stay leave it room.
  private func parts(room: Int, label: String?, icon: String) -> Parts {
    var label = label
    var icon = icon
    var lead = label.map { cellWidth(of: $0) + 2 } ?? 0
    if room - lead - cellWidth(of: icon) < Self.fewestColumns {
      label = nil
      lead = 0
      if room - cellWidth(of: icon) < Self.fewestColumns {
        icon = ""
      }
    }
    let column = lead + cellWidth(of: icon)
    let beside = room - column - cellWidth(of: count) - 1
    let showsCount = beside >= Self.fewestColumns
    return Parts(
      label: label, icon: icon, iconColumn: lead, queryColumn: column,
      queryColumns: showsCount ? beside : max(room - column, 0), showsCount: showsCount)
  }

  /// The query as it draws in a room of `columns` cells, scrolled to its caret.
  private func drawing(columns: Int) -> TextEntryDrawing {
    let size = TerminalSize(columns: max(columns, 0), rows: 1)
    var state = state
    state.isFocused = true
    entry.revealCaret(&state, size: size)
    return TextEntryDrawing(entry, state: state, size: size)
  }

  /// The event that puts the caret where a press on the cell `column` of a line of `room`
  /// cells lands; one before the query puts it on the first character that shows.
  func place(
    at column: Int, room: Int, label: String? = nil, icon: String = ""
  ) -> DescribedEvent {
    let parts = parts(room: room, label: label, icon: icon)
    let cell = TerminalPosition(column: max(column - parts.queryColumn, 0), row: 0)
    return entry.place(drawing(columns: parts.queryColumns).character(at: cell).place)
  }

  /// Writes the line in the `room` cells from `column` on `fill`, with the terminal's
  /// cursor at the query's caret when `showsCaret`. A placeholder too long for its room
  /// ends in `cutMark`.
  func render(
    in region: inout RenderRegion, column: Int, row: Int, room: Int, label: String? = nil,
    icon: String = "", cutMark: String = "", fill: Style, roles: StyleRoles,
    showsCaret: Bool = true
  ) {
    let parts = parts(room: room, label: label, icon: icon)
    let secondary = fill.merging(roles[.secondary])
    func write(_ text: String, _ offset: Int, _ style: Style) {
      region.write(
        text, at: TerminalPosition(column: column + offset, row: row), style: style)
    }
    if let label = parts.label {
      write(label, 0, secondary)
    }
    if !parts.icon.isEmpty {
      write(parts.icon, parts.iconColumn, secondary)
    }
    let drawing = drawing(columns: parts.queryColumns)
    let styles = TextEntryDrawing.Styles(
      value: fill.merging(roles[.primary]), secondary: secondary,
      selection: roles[.primary].merging(roles.selectionFill(on: fill)))
    let runs = drawing.runs(
      row: 0, styles: styles, cutMark: cutMark,
      placeholder: placeholder.map { [TextSpan($0)] } ?? [])
    for run in runs {
      write(run.text, parts.queryColumn + run.column, run.style)
    }
    if parts.showsCount {
      write(count, room - cellWidth(of: count), secondary)
    }
    if showsCaret, let caret = drawing.caret {
      region.requestCursor(
        at: TerminalPosition(
          column: column + parts.queryColumn + caret.column, row: row))
    }
  }
}

// MARK: - Trigger

/// What a picker's trigger shows.
struct PickerMenuFace: Equatable {
  var label: String?
  var icon: IconName?
  var value: String
  var isPlaceholder: Bool
  /// Whether the picker takes focus. A trigger that takes none is passed the focus around
  /// it, which it leaves undrawn.
  var isFocusable: Bool
  /// Whether the trigger is as wide as its value, with no fill.
  var isQuiet: Bool
  var isSmall: Bool
  var isOpen: Bool
  var disabled: Disabling?
  /// The query line that takes the value's place, in an open field that is typed in.
  var query: QueryLine?
}

/// The one row of a picker's trigger.
struct PickerMenuTrigger: Equatable, LeafView {
  typealias Body = Never

  /// The cells of a field nothing gives a width.
  private static let fieldColumns = 24

  /// The narrowest trigger that keeps its label.
  private static let fewestLabelledColumns = 12

  let face: PickerMenuFace

  /// The cells between the edges of a trigger of `columns` cells, which the line of a query
  /// takes.
  static func queryRoom(in columns: Int) -> Int {
    columns - 2
  }

  /// The icon of a value or an option and the gap after it. ASCII draws none: the names
  /// that stand for them would not fit.
  fileprivate static func iconText(_ icon: IconName?, _ charset: Charset) -> String {
    charset == .ascii ? "" : icon?.glyph(in: charset).beforeLabel ?? ""
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    var columns = proposal.width ?? Self.fieldColumns
    if let hugging = huggingColumns(environment.charset) {
      columns = min(hugging, proposal.width ?? hugging)
    }
    return TerminalSize(columns: columns, rows: min(1, proposal.height ?? 1))
  }

  /// The cells of a trigger that is as wide as its value, the `quiet` and the `sm` ones;
  /// `nil` for one that fills the width it is offered.
  private func huggingColumns(_ charset: Charset) -> Int? {
    guard face.isQuiet || face.isSmall else {
      return nil
    }
    var columns = 4 + cellWidth(of: face.value)
    columns += face.label.map { cellWidth(of: $0) + 2 } ?? 0
    return columns + cellWidth(of: Self.iconText(face.icon, charset))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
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

    // A disabled well's blank cells are `disabled` as its text is, as an input's are.
    let blank = isDisabled && !face.isQuiet ? ink(.disabled) : look.fill
    if blank != Style() {
      write(String(repeating: " ", count: columns), 0, blank)
    }
    write(look.edges.leading, 0, look.fill.merging(look.edge))
    write(look.edges.trailing, columns - 1, look.fill.merging(look.edge))

    if let query = face.query {
      query.render(
        in: &region, column: 1, row: 0, room: Self.queryRoom(in: columns),
        label: face.label, icon: QueryLine.icon(charset),
        cutMark: charset.truncationMark, fill: look.fill, roles: roles)
    } else {
      // The value stands one cell in and leaves a blank, the chevron and the edge.
      let end = columns - 3
      var column = 1
      let icon = Self.iconText(face.icon, charset)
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
    status.isFocused = face.isFocusable && environment.isFocused || face.isOpen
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

/// The ring of a picker's open menu in its layer.
///
/// The picker keeps the cursor and takes the events: a press and a move over the options
/// make events nothing here takes, so the graph hands them to the picker. The ring keeps
/// only where it is scrolled to.
struct PickerMenuRing: DescribedView, StyledView, StatefulView, SizeAwareView, Equatable {
  /// The lines a menu shows at a time.
  static let mostLines = 10

  var label: String
  /// Every option of the picker, which the menu's width holds whatever the query leaves.
  var options: [PickerMenuOption]
  var list: PickerMenuList
  var selection: String?
  /// The value of the option the cursor is on.
  var cursor: String?
  var keyMoves: Int
  /// The query whose letters the labels mark.
  var query: String
  var isSearchable: Bool
  /// The query line at the head of the menu, when the field does not take it.
  var head: QueryLine?
  var emptyText: String
  /// The cells of the trigger, which the menu is at least as wide as.
  var anchorColumns: Int

  /// The words of the environment the view sits in.
  var wording = Wording()
  var viewState = RowRing.Position()
  var laidOut: LaidOutGeometry?

  /// The lines of the list the ring had room for at its last layout.
  private var visibleLines: Int? {
    laidOut.map { visibleLines(in: $0.size.rows) }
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
    // While no option shows, no key moves the cursor or chooses what nobody can see.
    guard let cursor, let visible = visibleLines, visible > 0 else {
      return []
    }
    func declare(
      _ key: KeyPattern, _ label: String, _ event: OwnedMenuEvent,
      priority: KeyLegendPriority = .standard, isListed: Bool = true,
      actsOnce: Bool = false
    ) -> KeyDeclaration {
      KeyDeclaration(
        key, label: label, event: event.described, priority: priority,
        isListed: isListed, actsOnce: actsOnce)
    }
    var keys = [
      declare(KeyPattern(.up), wording.legend.move, .move(.previous), priority: 520),
      declare(KeyPattern(.down), wording.legend.move, .move(.next), priority: 520),
      declare(
        KeyPattern(.enter), wording.legend.choose, .select(cursor), priority: 540,
        actsOnce: true),
    ]
    if !isSearchable {
      keys += [
        declare(
          KeyPattern(.character(" ")), wording.legend.choose, .select(cursor),
          isListed: false, actsOnce: true),
        declare(KeyPattern(.home), "first", .move(.first), isListed: false),
        declare(KeyPattern(.end), "last", .move(.last), isListed: false),
      ]
    }
    return keys
      + RowRing.pageKeys(
        RowRing.page(list.lines, at: viewState.scroll, visible: visible), wording: wording
      )
  }

  var body: some View {
    PickerMenuRingCells(ring: self, scroll: viewState.scroll)
  }

  /// The cells the line of a query at the head of a menu of `columns` cells takes, from the
  /// third one.
  fileprivate static func headRoom(in columns: Int) -> Int {
    columns - 4
  }

  /// The rows the query takes at the head of a ring of `rows` rows. Where no option would
  /// show under it and its rule, the rule goes first and then the query.
  fileprivate func headRows(in rows: Int) -> Int {
    head == nil ? 0 : min(max(rows - 3, 0), 2)
  }

  /// The lines of the list a ring of `rows` rows shows.
  fileprivate func visibleLines(in rows: Int) -> Int {
    max(rows - 2 - headRows(in: rows), 0)
  }

  mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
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
    if let head, headRows(in: pointer.size.rows) > 0, case .press(.left) = pointer.kind,
      pointer.position.row == 1,
      (1..<pointer.size.columns - 1).contains(pointer.position.column)
    {
      return head.place(
        at: pointer.position.column - 2,
        room: Self.headRoom(in: pointer.size.columns),
        icon: QueryLine.icon(pointer.environment.charset))
    }
    return RowRing.describedEvent(
      for: pointer, list.lines, at: viewState.scroll,
      head: headRows(in: pointer.size.rows))
  }

  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart] {
    guard size.columns > 2 else {
      return []
    }
    let lines = list.lines
    let headRows = headRows(in: size.rows)
    let view = RowRing.view(
      of: lines.count, at: viewState.scroll, visible: visibleLines(in: size.rows))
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
      // Never narrower than what keeps the count beside a short query.
      let words = max(
        cellWidth(of: head.entry.text), head.placeholder.map { cellWidth(of: $0) } ?? 0,
        QueryLine.fewestColumns)
      let icon = cellWidth(of: QueryLine.icon(charset))
      inner = max(inner, icon + words + cellWidth(of: head.count) + 5)
    }
    return inner + 2
  }
}

/// The cells of a picker's ring and of the lines in view.
private struct PickerMenuRingCells: Equatable, LeafView {
  typealias Body = Never

  let ring: PickerMenuRing
  let scroll: ListScroll

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let width = max(ring.naturalColumns(environment.charset), ring.anchorColumns)
    let height =
      min(ring.list.lines.count, PickerMenuRing.mostLines) + 2
      + (ring.head == nil ? 0 : 2)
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
    let headRows = ring.headRows(in: size.rows)
    let visible = ring.visibleLines(in: size.rows)
    let view = RowRing.view(of: lines.count, at: scroll, visible: visible)
    let inner = max(size.columns - 2, 0)
    let marks = ring.hasMarks(charset)
    var rows = Array([PopoverRow(), .separator].prefix(headRows))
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
    canvas.render(in: &region, base: environment.defaultStyle)
    if let head = ring.head, headRows > 0 {
      head.render(
        in: &region, column: 2, row: 1, room: PickerMenuRing.headRoom(in: size.columns),
        icon: QueryLine.icon(charset), cutMark: charset.truncationMark,
        fill: environment.defaultStyle, roles: roles)
    }
  }

  private func row(
    _ line: PickerMenuList.Line, innerWidth: Int, marks: Bool, roles: StyleRoles,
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
      // The cells of the label beside a mark and no detail.
      var room = innerWidth - Popover.gutter - 1 - row.leftWidth
      // A detail that leaves its label no room for so much as the mark of a cut is dropped.
      if let detail = option.detail,
        room - cellWidth(of: detail) - 2 >= cellWidth(of: charset.truncationMark)
      {
        row.right = [PopoverText(detail, secondary)]
        room -= row.rightWidth + 2
      }
      row.left += label(
        option.title, room: max(room, 0), style: text,
        match: option.isDisabled ? nil : roles[.accent], charset: charset)
      return row
    }
  }

  /// The two cells of the mark column: the check of the value, else the option's icon.
  private func mark(
    of option: PickerMenuOption, roles: StyleRoles, charset: Charset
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
    guard var match,
      let found = PickerMenuList.match(
        of: PickerMenuList.letters(of: ring.query), in: title)
    else {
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
