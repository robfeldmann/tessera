import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a breadcrumb is made of: the values of its props that decide how it draws and what
/// its events do.
struct BreadcrumbModel: Equatable, Sendable {
  var items: [BreadcrumbItem]
  var variant: BreadcrumbVariant?
  var max: Int?
  var isOpen: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  var active: String?

  /// Whether the trail is a path: slashes, no icons, and a fold that opens nothing.
  var isPath: Bool {
    variant == .path
  }
}

extension BreadcrumbModel {
  /// The crumbs `max` folds: the ones between the first and the last `max - 1`.
  var maxFolded: Range<Int> {
    guard let max, max > 0 else {
      return 1..<1
    }
    let end = items.count - Swift.max(max - 1, 1)
    return end > 1 ? 1..<end : 1..<1
  }

  /// The crumbs the keys of an open fold walk, by index: the ones the person's opening
  /// named, which the width folded, else, while the program's `open` holds the fold open,
  /// the ones drawn in its menu where the trail was laid out, none before it was.
  func domain(_ state: BreadcrumbState, laidOut: LaidOutGeometry? = nil) -> [Int] {
    if state.hasOpened {
      return items.indices.filter { index in state.folded.contains(items[index].id) }
    }
    guard isOpen == true, !isPath, let laidOut else {
      return []
    }
    return Array(menuFold(state, laidOut: laidOut))
  }

  /// Whether the fold's menu shows in `state`: a person's choice once there is one, else
  /// the program's, and only in a trail with a fold to open. A trail that folds nothing at
  /// the size it was laid out in draws no menu, so it takes no key and no click.
  func isFoldOpen(_ state: BreadcrumbState, laidOut: LaidOutGeometry? = nil) -> Bool {
    wantsFold(state) && !domain(state, laidOut: laidOut).isEmpty
  }

  /// Whether the fold is asked to be open, whatever the width folds.
  func wantsFold(_ state: BreadcrumbState) -> Bool {
    !isPath && (state.hasOpened ? state.isOpen : isOpen == true)
  }

  /// The crumbs the fold's menu draws where the trail was laid out: none while the fold is
  /// closed, or before the first layout.
  func menuFold(_ state: BreadcrumbState, laidOut: LaidOutGeometry?) -> Range<Int> {
    openPlan(state, laidOut: laidOut)?.folded ?? 1..<1
  }

  /// The trail where it was laid out, while its fold's menu is open.
  func openPlan(_ state: BreadcrumbState, laidOut: LaidOutGeometry?) -> BreadcrumbPlan? {
    guard wantsFold(state), let laidOut else {
      return nil
    }
    let plan = BreadcrumbPlan(
      self, state: state, width: laidOut.size.columns, roles: StyleRoles(),
      charset: laidOut.charset)
    return plan.isOpen ? plan : nil
  }

  /// The trail at the width it was laid out in, or whole before it was.
  func trail(_ state: BreadcrumbState, laidOut: LaidOutGeometry?) -> BreadcrumbPlan {
    BreadcrumbPlan(
      self, state: state, width: laidOut?.size.columns, roles: StyleRoles(),
      charset: laidOut?.charset ?? .unicode)
  }

  /// Whether `item` is the crumb the program points at.
  func isActive(_ item: BreadcrumbItem) -> Bool {
    active.map(item.id.matches) ?? false
  }

  /// The index of the crumb the cursor is on among `rows` in `state`: the one it names, else
  /// the active one, else the first.
  func cursorIndex(in rows: [Int], state: BreadcrumbState) -> Int? {
    let named = state.cursor.flatMap { id in rows.first { items[$0].id == id } }
    let preferred = named ?? rows.first { isActive(items[$0]) }
    let offset = preferred.flatMap { rows.firstIndex(of: $0) }
    return MenuCursor.start(on: offset, enabled: rows.map { _ in true }).row
      .map { rows[$0] }
  }

  /// The id of the crumb the cursor is on in the open menu.
  func cursorID(state: BreadcrumbState, laidOut: LaidOutGeometry? = nil) -> BreadcrumbID?
  {
    guard isFoldOpen(state, laidOut: laidOut) else {
      return nil
    }
    return cursorIndex(in: domain(state, laidOut: laidOut), state: state)
      .map { items[$0].id }
  }

  /// `state` with what no longer holds dropped: a program that has changed `open` since a
  /// person's choice takes the choice back, a cursor on a crumb the fold does not hold
  /// starts over.
  func reconciled(_ state: BreadcrumbState, laidOut: LaidOutGeometry? = nil)
    -> BreadcrumbState
  {
    if state.hasOpened, state.programOpen != isOpen {
      return BreadcrumbState(stop: state.stop)
    }
    var state = state
    if let cursor = state.cursor,
      !domain(state, laidOut: laidOut).contains(where: { items[$0].id == cursor })
    {
      state.cursor = nil
    }
    return state
  }

  /// `state` after `event`, with the crumb to select: the one place a breadcrumb changes.
  func applying(
    _ event: BreadcrumbEvent, to state: BreadcrumbState, laidOut: LaidOutGeometry? = nil
  ) -> BreadcrumbOutcome {
    var outcome = BreadcrumbOutcome(state: state)
    let wasOpen = isFoldOpen(state, laidOut: laidOut)
    switch event {
    case .consume:
      break
    case .toggle(let open, let folded):
      // The pointer says which crumbs the width folded; an event that names none holds
      // the ones `max` folds.
      let ids =
        folded.isEmpty
        ? maxFolded.map { items[$0].id }
        : folded.filter { id in items.contains { $0.id == id } }
      guard !isPath, open ? !ids.isEmpty : wasOpen else {
        return unhandled(state)
      }
      outcome.state = BreadcrumbState(
        hasOpened: true, isOpen: open, folded: open ? ids : [], programOpen: isOpen,
        stop: open ? .fold : state.stop)
    case .walk(let step):
      let plan = trail(state, laidOut: laidOut)
      let stops = plan.stops
      guard !wasOpen,
        let current = plan.cursorStop(state).flatMap(stops.firstIndex(of:))
      else {
        return unhandled(state)
      }
      let next = current + (step == .previous ? -1 : 1)
      guard stops.indices.contains(next) else {
        return unhandled(state)
      }
      outcome.state.stop = stops[next]
    case .move(let step):
      guard wasOpen else {
        return unhandled(state)
      }
      let rows = domain(state, laidOut: laidOut)
      let current = cursorIndex(in: rows, state: state).flatMap(rows.firstIndex(of:))
      let moved = MenuCursor(row: current).moved(step, enabled: rows.map { _ in true })
      outcome.state.cursor = moved.row.map { items[rows[$0]].id }
    case .point(let id):
      guard wasOpen,
        domain(state, laidOut: laidOut).contains(where: { items[$0].id == id })
      else {
        return unhandled(state)
      }
      outcome.state.cursor = id
    case .select(let id):
      guard items.dropLast().contains(where: { $0.id == id }) else {
        return unhandled(state)
      }
      if wasOpen {
        outcome.state = BreadcrumbState(
          hasOpened: true, isOpen: false, programOpen: isOpen, stop: state.stop)
      } else {
        outcome.state.stop = .crumb(id)
      }
      outcome.selected = id
    }
    return outcome
  }

  private func unhandled(_ state: BreadcrumbState) -> BreadcrumbOutcome {
    BreadcrumbOutcome(state: state, isHandled: false)
  }
}

extension BreadcrumbID {
  /// The id a described value names.
  init?(_ value: DescriptionValue) {
    guard case .record(let fields) = value, fields.count == 1 else {
      return nil
    }
    switch (fields["string"], fields["number"]) {
    case (.string(let string)?, nil): self = .string(string)
    case (nil, .integer(let number)?): self = .number(number)
    default: return nil
    }
  }

  /// Whether `text` names this id: a string id as it is, a number id as its digits.
  func matches(_ text: String) -> Bool {
    switch self {
    case .string(let string): string == text
    case .number(let number): String(number) == text
    }
  }
}

// MARK: - State and events

/// A part of the trail the keys can press: a parent crumb or the fold.
package enum BreadcrumbStop: Equatable, Sendable {
  case crumb(BreadcrumbID)
  case fold
}

/// What a breadcrumb keeps for itself: whether a person has opened or closed its fold, so
/// `open` no longer decides, the crumb the cursor is on in the open menu, and the part of
/// the trail the keys are on.
package struct BreadcrumbState: Equatable, Sendable {
  /// Whether a person has opened or closed the fold.
  package var hasOpened = false
  /// Whether the fold is open, after a person's change.
  package var isOpen = false
  /// The id of the crumb the cursor is on in the open menu.
  package var cursor: BreadcrumbID?
  /// The ids of the crumbs the fold held when a person opened it.
  package var folded: [BreadcrumbID] = []
  /// What the program's `open` was when a person last changed the fold: the program's
  /// `open` wins again once it differs.
  package var programOpen: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The part of the trail a person last moved to or pressed.
  package var stop: BreadcrumbStop?

  package init(
    hasOpened: Bool = false, isOpen: Bool = false, cursor: BreadcrumbID? = nil,
    folded: [BreadcrumbID] = [],
    programOpen: Bool? = nil,  // swiftlint:disable:this discouraged_optional_boolean
    stop: BreadcrumbStop? = nil
  ) {
    self.hasOpened = hasOpened
    self.isOpen = isOpen
    self.cursor = cursor
    self.folded = folded
    self.programOpen = programOpen
    self.stop = stop
  }
}

/// What a person asks of a breadcrumb, by key or by pointer: the same events both ways.
enum BreadcrumbEvent: Equatable, Sendable {
  /// A press that lands on the breadcrumb but on nothing it can act on: taken, and
  /// nothing changes.
  case consume
  /// The cursor steps in the open menu.
  case move(MenuCursor.Step)
  /// The cursor goes to the crumb with this id.
  case point(BreadcrumbID)
  /// The crumb with this id is selected.
  case select(BreadcrumbID)
  /// The fold's menu opens, holding the crumbs `folded` names, or closes when `open` is
  /// false.
  case toggle(open: Bool, folded: [BreadcrumbID] = [])
  /// The cursor steps along the closed trail.
  case walk(MenuCursor.Step)

  /// The event as it describes.
  var described: DescribedEvent {
    switch self {
    case .consume:
      return DescribedEvent(name: "consume")
    case .move(let step):
      return DescribedEvent(name: "move", value: .name(OwnedMenuEvent.name(of: step)))
    case .point(let id):
      return DescribedEvent(name: "point", value: id.descriptionValue)
    case .select(let id):
      return DescribedEvent(name: "select", value: id.descriptionValue)
    case .toggle(let open, let folded):
      var fields: [String: DescriptionValue] = ["open": .bool(open)]
      if !folded.isEmpty {
        fields["folded"] = .list(folded.map(\.descriptionValue))
      }
      return DescribedEvent(name: "toggle", value: .record(fields))
    case .walk(let step):
      return DescribedEvent(name: "walk", value: .name(OwnedMenuEvent.name(of: step)))
    }
  }

  /// The event `event` describes, `nil` for one a breadcrumb does not take.
  init?(_ event: DescribedEvent) {
    switch (event.name, event.value) {
    case ("consume", nil):
      self = .consume
    case ("point", let value?):
      guard let id = BreadcrumbID(value) else {
        return nil
      }
      self = .point(id)
    case ("select", let value?):
      guard let id = BreadcrumbID(value) else {
        return nil
      }
      self = .select(id)
    case ("move", .name(let name)?):
      guard let step = OwnedMenuEvent.step(named: name) else {
        return nil
      }
      self = .move(step)
    case ("walk", .name(let name)?):
      guard let step = OwnedMenuEvent.step(named: name) else {
        return nil
      }
      self = .walk(step)
    case ("toggle", .record(let fields)?):
      guard case .bool(let open)? = fields["open"] else {
        return nil
      }
      var folded: [BreadcrumbID] = []
      if case .list(let values)? = fields["folded"] {
        let ids = values.compactMap(BreadcrumbID.init)
        guard ids.count == values.count else {
          return nil
        }
        folded = ids
      }
      self = .toggle(open: open, folded: folded)
    default:
      return nil
    }
  }
}

/// What a breadcrumb made of an event: its new state, and the crumb to tell the program.
struct BreadcrumbOutcome: Equatable, Sendable {
  var state: BreadcrumbState
  var selected: BreadcrumbID?
  var isHandled = true
}

// MARK: - Plan

/// Where a breadcrumb puts its crumbs, its fold and its open menu, for a width and a
/// charset: the one layout the drawing and the pointer share.
struct BreadcrumbPlan: Equatable {
  /// A part of a crumb's cells.
  struct Part: Equatable {
    var text: String
  }

  /// What a stretch of the trail is.
  enum Slot: Equatable {
    case crumb(Int)
    case separator
    case fold
  }

  /// A stretch of the trail and the cells it takes.
  struct Entry: Equatable {
    var slot: Slot
    var columns: Range<Int>
    var parts: [Part]
  }

  /// What lies at a cell of the breadcrumb.
  enum Hit: Equatable {
    /// A crumb of the trail.
    case crumb(Int)
    /// The fold.
    case fold
    /// Nothing a pointer acts on.
    case none
  }

  /// The cells of the separator between crumbs.
  static let separatorWidth = 3

  /// The cells a crumb must keep when the trail is too narrow for it: six, for a parent.
  private static let minimumParent = 6

  var model: BreadcrumbModel
  var entries: [Entry] = []
  /// The crumbs the fold holds.
  var folded: Range<Int> = 1..<1
  /// Whether the open menu is drawn: a person's choice once there is one, else the
  /// program's, in a trail that folds a crumb at this width.
  var isOpen = false
  var size = TerminalSize(columns: 0, rows: 0)

  init(
    _ model: BreadcrumbModel, state: BreadcrumbState, width proposed: Int?,
    roles: StyleRoles, charset: Charset
  ) {
    self.model = model
    let items = model.items
    guard !items.isEmpty else {
      return
    }
    var crumbs = items.indices.map {
      Self.parts(of: items[$0], model: model, charset: charset)
    }
    let foldWidth = Self.foldWidth(model: model, charset: charset)
    let last = items.count - 1
    // Fold middle crumbs, from the one after the first, until the trail fits.
    var foldEnd = model.maxFolded.upperBound
    func total(_ foldEnd: Int) -> Int {
      var cells = Self.width(of: crumbs[0])
      var pieces = 1
      if foldEnd > 1 {
        cells += foldWidth
        pieces += 1
      }
      for index in Swift.max(foldEnd, 1)...Swift.max(last, 1)
      where index <= last && index >= 1 {
        cells += Self.width(of: crumbs[index])
        pieces += 1
      }
      return cells + (pieces - 1) * Self.separatorWidth
    }
    if let proposed {
      while total(foldEnd) > proposed, foldEnd < last, last >= 2 {
        foldEnd = Swift.max(foldEnd + 1, 2)
      }
      // Cut parents in the middle, down to six cells each, then the current crumb.
      var excess = total(foldEnd) - proposed
      let parents = (0..<last).filter { $0 == 0 || $0 >= foldEnd }
      while excess > 0 {
        let widest = parents.max {
          Self.labelWidth(crumbs[$0]) < Self.labelWidth(crumbs[$1])
        }
        guard let widest, Self.labelWidth(crumbs[widest]) > Self.minimumParent else {
          break
        }
        // A cut that falls on a wide character gives up more than the one cell asked for.
        let before = Self.labelWidth(crumbs[widest])
        Self.cut(&crumbs[widest], by: 1, charset: charset)
        excess -= before - Self.labelWidth(crumbs[widest])
      }
      if excess > 0 {
        Self.cut(
          &crumbs[last], by: Swift.min(excess, Self.labelWidth(crumbs[last]) - 1),
          charset: charset)
      }
    }
    folded = foldEnd > 1 ? 1..<foldEnd : 1..<1
    var column = 0
    func place(_ slot: Slot, parts: [Part]) {
      let width = Self.width(of: parts)
      entries.append(Entry(slot: slot, columns: column..<(column + width), parts: parts))
      column += width
    }
    func separate() {
      place(.separator, parts: [Part(text: model.isPath ? " / " : " › ")])
      if charset == .ascii && !model.isPath {
        entries[entries.count - 1].parts = [Part(text: " > ")]
      }
    }
    place(.crumb(0), parts: crumbs[0])
    if !folded.isEmpty {
      separate()
      place(.fold, parts: Self.foldParts(model: model, charset: charset))
    }
    for index in Swift.max(foldEnd, 1)...Swift.max(last, 1)
    where index >= 1 && index <= last {
      separate()
      place(.crumb(index), parts: crumbs[index])
    }
    isOpen =
      !model.isPath && !folded.isEmpty
      && (state.hasOpened ? state.isOpen : model.isOpen == true)
    let content = column
    size = TerminalSize(
      columns: proposed.map { Swift.min(content, $0) } ?? content, rows: 1)
  }

  private static func width(of parts: [Part]) -> Int {
    parts.reduce(0) { $0 + cellWidth(of: $1.text) }
  }

  private static func labelWidth(_ parts: [Part]) -> Int {
    cellWidth(of: parts.last?.text ?? "")
  }

  /// `parts` with its label cut `cells` shorter in the middle.
  private static func cut(_ parts: inout [Part], by cells: Int, charset: Charset) {
    guard let label = parts.last, cells > 0 else {
      return
    }
    parts[parts.count - 1].text = CellText.cutMiddle(
      label.text, to: cellWidth(of: label.text) - cells, mark: charset.cutMark)
  }

  /// The cells of a crumb: its icon and a blank, if the charset has a glyph for it, then its
  /// label. A path draws no icons.
  private static func parts(
    of item: BreadcrumbItem, model: BreadcrumbModel, charset: Charset
  ) -> [Part] {
    var parts: [Part] = []
    if !model.isPath, let icon = item.icon {
      let glyph = icon.glyph(in: charset)
      if !glyph.isNone {
        parts.append(Part(text: glyph.text + (glyph.endsInGap ? "" : " ")))
      }
    }
    parts.append(Part(text: item.label ?? idText(item.id)))
    return parts
  }

  private static func idText(_ id: BreadcrumbID) -> String {
    switch id {
    case .string(let string): string
    case .number(let number): String(number)
    }
  }

  /// The fold's cells: a chip on the surface in a chevron trail, a bare mark in a path.
  private static func foldParts(model: BreadcrumbModel, charset: Charset) -> [Part] {
    let mark = charset.foldMark
    guard !model.isPath else {
      return [Part(text: mark)]
    }
    let caps = CapShape.squared.caps(in: charset)
    return [Part(text: caps.leading + mark + caps.trailing)]
  }

  private static func foldWidth(model: BreadcrumbModel, charset: Charset) -> Int {
    width(of: foldParts(model: model, charset: charset))
  }

  /// The ring of the folded crumbs: icon and label, the label cut to what `limit` leaves.
  static func ring(
    model: BreadcrumbModel, folded: Range<Int>, state: BreadcrumbState, limit: Int?,
    roles: StyleRoles, charset: Charset
  ) -> Popover {
    let cursor = model.cursorIndex(in: Array(folded), state: state)
    var rows: [PopoverRow] = []
    let hasIcons = PopoverRow.hasIcons(
      folded.lazy.map { model.items[$0].icon }, charset: charset)
    for index in folded {
      let item = model.items[index]
      let isCurrent = index == cursor
      var row = PopoverRow(isCurrent: isCurrent)
      if hasIcons {
        row.left = PopoverRow.iconCells(item.icon, charset: charset) {
          isCurrent ? roles[.accent] : roles[$0.defaultRole]
        }
      }
      row.left.append(PopoverText(item.label ?? idText(item.id), Style()))
      rows.append(row)
    }
    let natural = Popover.naturalInnerWidth(of: rows)
    guard let limit, limit - 2 < natural else {
      return Popover(rows: rows, innerWidth: natural)
    }
    let inner = Swift.max(limit - 2, 0)
    for index in rows.indices {
      let room = inner - Popover.gutter - 1
      guard let label = rows[index].left.last, room > 0 else {
        continue
      }
      let used = rows[index].leftWidth - label.width
      rows[index].left[rows[index].left.count - 1] = PopoverText(
        CellText.cut(label.text, to: Swift.max(room - used, 0), mark: charset.cutMark),
        label.style)
    }
    return Popover(rows: rows, innerWidth: inner)
  }
}

// MARK: - Hits

extension BreadcrumbPlan {
  /// What lies at `column`, `row` of the breadcrumb.
  func hit(column: Int, row: Int) -> Hit {
    guard row == 0, let entry = entries.first(where: { $0.columns.contains(column) })
    else {
      return .none
    }
    switch entry.slot {
    case .crumb(let index): return .crumb(index)
    case .fold: return model.isPath ? .none : .fold
    case .separator: return .none
    }
  }
}

// MARK: - Stops

extension BreadcrumbPlan {
  /// The parts of the trail that can be pressed, in order.
  var stops: [BreadcrumbStop] {
    entries.compactMap { entry in
      switch entry.slot {
      case .crumb(let index) where index < model.items.count - 1:
        .crumb(model.items[index].id)
      case .fold where !model.isPath:
        .fold
      case .crumb, .fold, .separator:
        nil
      }
    }
  }

  /// Where the keys are in `state`: the part it names while that is drawn, else the active
  /// crumb, else the nearest parent.
  func cursorStop(_ state: BreadcrumbState) -> BreadcrumbStop? {
    let stops = stops
    if let stop = state.stop, stops.contains(stop) {
      return stop
    }
    let active = model.items.first(where: model.isActive).map {
      BreadcrumbStop.crumb($0.id)
    }
    if let active, stops.contains(active) {
      return active
    }
    return stops.last
  }
}

// MARK: - Cells

extension BreadcrumbPlan {
  /// The canvas of the plan: the trail, the pointer on the crumb at `hovered`, the focus
  /// on `cursor`, and the open menu below it.
  func canvas(
    hovered: Int?, cursor: BreadcrumbStop?, roles: StyleRoles, charset: Charset
  ) -> CellCanvas {
    var canvas = CellCanvas(columns: size.columns, rows: size.rows)
    let secondary = roles[.secondary]
    for entry in entries {
      switch entry.slot {
      case .separator:
        canvas.put(
          entry.parts[0].text, column: entry.columns.lowerBound, row: 0, style: secondary)
      case .fold:
        drawFold(
          entry, isFocused: cursor == .fold, in: &canvas, roles: roles, charset: charset)
      case .crumb(let index):
        drawCrumb(
          entry, index: index, isFocused: cursor == .crumb(model.items[index].id),
          isHovered: index == hovered, in: &canvas, roles: roles)
      }
    }
    return canvas
  }

  private func drawFold(
    _ entry: Entry, isFocused: Bool, in canvas: inout CellCanvas, roles: StyleRoles,
    charset: Charset
  ) {
    let text = entry.parts[0].text
    let start = entry.columns.lowerBound
    guard !model.isPath else {
      canvas.put(text, column: start, row: 0, style: roles[.secondary])
      return
    }
    let rest = roles[.secondary].merging(roles[.surface])
    let fill = isFocused ? roles.solid(.focus) : rest
    let caps = CapShape.squared.caps(in: charset)
    let capStyle = caps.inFill ? fill.chipCaps : rest
    let mark = charset.foldMark
    canvas.put(
      capStyle == nil ? " " : caps.leading, column: start, row: 0, style: capStyle ?? fill
    )
    canvas.put(mark, column: start + 1, row: 0, style: fill)
    canvas.put(
      capStyle == nil ? " " : caps.trailing, column: start + 1 + cellWidth(of: mark),
      row: 0,
      style: capStyle ?? fill)
  }

  private func drawCrumb(
    _ entry: Entry, index: Int, isFocused: Bool, isHovered: Bool,
    in canvas: inout CellCanvas, roles: StyleRoles
  ) {
    let item = model.items[index]
    let isCurrent = index == model.items.count - 1
    var style =
      isCurrent ? roles[.primary].merging(Style(attributes: .bold)) : roles[.secondary]
    if item.href != nil {
      style = style.merging(Style(underlineStyle: .single))
    }
    if isFocused {
      // The underline tells it from the active crumb, which without colour is also
      // reverse video.
      style = roles.solid(.focus).merging(Style(underlineStyle: .single))
    } else if model.isActive(item) {
      let hover = roles[.hover]
      if hover.background == .default {
        // No fill can stand apart: the crumb turns reverse video, as a tinted fill does.
        style = Style(attributes: .reverse)
          .merging(item.href == nil ? Style() : Style(underlineStyle: .single))
      } else {
        style = style.merging(roles[.primary]).merging(hover)
          .merging(Style(underlineStyle: .single))
      }
    } else if isHovered {
      style = roles.hovered(style, isLabel: true)
    }
    var column = entry.columns.lowerBound
    for part in entry.parts {
      canvas.put(part.text, column: column, row: 0, style: style)
      column += cellWidth(of: part.text)
    }
  }
}
