@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore

// MARK: - Face

/// All a ``SearchPanelControl``'s sheet draws, whatever its size: a value the sheet makes from what the
/// program says and from its own state.
struct SearchPanelFace: Equatable {
  var wording = Wording()
  var size = SearchPanelSize.md
  var title: Spans?
  var subtitle: Spans?
  var icon: IconName?
  var state = SearchPanelState.ready
  /// The text of the error, or of a list with no rows.
  var message: Spans?
  /// Whether the query is what left the list without rows.
  var offersClear = false
  var query: QueryLine?
  var focus = SearchPanelFocus.list
  /// Whether a key can move the selection, and whether Enter chooses a row. The keys of a
  /// sheet that cannot are taken all the same, and no key legend lists them.
  var canMove = true
  var canChoose = true
  /// Whether a click on the mark of a folder opens or closes it; else it is one on its row.
  var canFold = true
  /// Whether the keys go into the row they are on, and out of it.
  var canGoIn = true
  var canGoOut = true
  /// Whether there is another scope and another tab to choose.
  var canSwitchScope = true
  var canSwitchTab = true
  /// Whether the yes of the question destroys something.
  var isConfirmDanger = true
  /// Whether an action of the panel's program asks it, not a host.
  var isAskedByAction = false
  /// The button of the question that Enter presses, marked with a cursor; `nil` where Enter
  /// says yes.
  var answer: SearchPanelAnswer?
  var listing = SearchPanelListing.empty
  /// The row drawn as selected.
  var selected: String?
  var current: Set<String> = []
  /// The parts of the labels a search matched, by row.
  var hits: [String: [SearchPanelHit]] = [:]
  /// The keys that moved the selection, after each of which its row comes into view.
  var keyMoves = 0
  var scroll = ListScroll()
  /// The lines the list keeps while the query changes.
  var heldLines: Int?
  /// The question that stands in the row ``questioned``.
  var confirm: SearchPanelConfirm?
  var questioned: String?
  var actions: [SearchPanelButton] = []
  var preview: SearchPanelPreview?
  /// Whether the preview holds more than it shows, so that keys can scroll it.
  var previewScrolls = false
  var scopes: [SearchPanelScopeRecord] = []
  /// The scope chosen.
  var scope: String?
  var scopeScroll = ListScroll()
  var tabs: [SearchPanelTabRecord] = []
  /// The tab chosen.
  var tab: String?
  var strip: SearchPanelStrip?
  /// The chip the keys of the strip are on.
  var chip: String?
  /// Whether they are on the control after the chips, past that one.
  var isOnStripMore = false
  /// The menu that is open over the sheet.
  var menu: SearchPanelMenu?

  var showsRows: Bool {
    state == .ready && !listing.rows.isEmpty
  }

  /// This face as a sheet of `size` shows it, with a preview that scrolls or not: the
  /// rows have focus in place of a part with no room.
  func shown(in size: TerminalSize, previewScrolls: Bool) -> Self {
    var face = self
    face.previewScrolls = showsRows && previewScrolls
    if face.focus != .list {
      let frame = SearchPanelFrame(face, size: size)
      if !frame.parts.contains(face.focus) {
        // The control in the head keeps focus, whatever it stands for at this size.
        face.focus = face.focus == .menu && frame.hasControl ? frame.controlPart : .list
      }
    }
    return face
  }

  /// The name of the control in the head of `frame`, and of the menu it opens.
  func controlName(_ frame: SearchPanelFrame) -> String {
    controlText(frame) { $0.labelText }
  }

  /// What the control in the head of `frame` draws in `charset`.
  func controlText(_ frame: SearchPanelFrame, in charset: Charset) -> String {
    controlText(frame) { $0.drawnText(in: charset, wording: wording) }
  }

  private func controlText(
    _ frame: SearchPanelFrame, scope text: (Spans) -> String?
  ) -> String {
    if !frame.hasScopesInHead {
      if frame.dropped.contains(.tabs) || frame.dropped.contains(.strip) {
        return wording.searchPanel.filter
      }
      if frame.dropped.contains(.bar) {
        return wording.searchPanel.actions
      }
    }
    // The scopes' control, and what it was called while its menu closes.
    guard let chosen = scopes.first(where: { $0.id == scope }) else {
      return wording.searchPanel.scopes
    }
    return text(chosen.label) ?? chosen.id
  }

  /// The chips that are on, which the control counts while the strip has no row.
  func chipsOn(_ frame: SearchPanelFrame) -> Int {
    frame.dropped.contains(.strip) ? strip?.items.count(where: \.isOn) ?? 0 : 0
  }
}

/// A place in a sheet that takes the pointer.
enum SearchPanelTarget: Hashable {
  case action(String)
  case chip(String)
  case clear
  case confirm(isOK: Bool)
  /// The control in the head that opens a menu.
  case control
  case escape
  /// The mark of the folder at a place.
  case folder(Int)
  /// The control after the chips that opens a menu of those with no room.
  case moreChips
  case moreTabs
  /// The cells of a part that do nothing but give it focus.
  case part(SearchPanelFocus)
  case query
  case row(Int)
  case scope(String)
  case tab(String)

  /// The part's number, by which the graph tells one hovered part from another.
  func hoverPart(in face: SearchPanelFace) -> Int? {
    switch self {
    case .folder(let place), .row(let place): place
    case .clear: -1
    case .confirm(let isOK): isOK ? -2 : -3
    case .action(let id):
      face.actions.firstIndex { $0.id == id }.map { -4 - $0 }
    case .scope(let id):
      face.scopes.firstIndex { $0.id == id }.map { -4 - face.actions.count - $0 }
    case .escape: .min
    // The rest count up from the least number, after `esc`.
    case .control: .min + 1
    case .moreTabs: .min + 2
    case .moreChips: .min + 3
    case .tab(let id): face.tabs.firstIndex { $0.id == id }.map { .min + 4 + $0 }
    case .chip(let id):
      face.strip?.items.firstIndex { $0.id == id }.map { .min + 4 + face.tabs.count + $0 }
    case .part, .query: nil
    }
  }
}

// MARK: - Plan

/// Where each part of a ``SearchPanelFace`` stands in a sheet of one size.
///
/// Drawing, the pointer and the description all read this one plan, so a press lands on
/// what was drawn. It looks at the lines in sight only.
struct SearchPanelPlan {
  struct PlacedButton {
    var target: SearchPanelTarget
    var button: Button
    var columns: Range<Int>
    var row: Int
    var isEnabled: Bool
    var hidesKeys: Bool
  }

  struct Fact {
    var index: Int
    var columns: Range<Int>
  }

  /// The cells a label keeps before a column of facts is left out.
  static let labelColumns = 16
  static let skeletonColumns = [14, 21, 15, 22, 16, 23, 17, 24]

  let face: SearchPanelFace
  let size: TerminalSize
  let environment: EnvironmentValues

  let frame: SearchPanelFrame
  /// Why the selected row is disabled, when the row itself has no room to say it.
  private(set) var barReason: String?
  private(set) var buttons: [PlacedButton] = []
  private(set) var facts: [Fact] = []
  /// Whether a line with the first group and the heads stands over the rows.
  private(set) var hasHeadLine = false
  /// The columns of `esc` in the ring's top edge.
  private(set) var escape: Range<Int>?
  /// The columns of the control that opens a menu, in the ring's top edge.
  private(set) var control: Range<Int>?
  private(set) var tabs = SearchPanelTabRow()
  private(set) var strip = SearchPanelStripRow()
  private(set) var scopes: [SearchPanelScopeLine] = []

  /// The columns and rows in which the list stands, its heads included.
  var list: SearchPanelArea { frame.list }

  /// The columns from side to side of the ring.
  var inner: Range<Int> { 1..<max(size.columns - 1, 1) }

  var charset: Charset { environment.charset }

  /// The rows that scroll.
  var lineRows: Range<Int> {
    min(
      list.rows.lowerBound + (hasHeadLine ? 1 : 0), list.rows.upperBound)..<list.rows
      .upperBound
  }

  /// The lines of the listing in sight.
  var linesInSight: Range<Int> {
    RowRing.view(
      of: face.listing.lines.count, at: face.scroll, visible: lineRows.count)
  }

  var showsRows: Bool { face.showsRows }

  /// Whether the keys of the strip are on the control after its chips, which is there.
  var isOnStripMore: Bool { face.isOnStripMore && strip.more != nil }

  /// The cells before a label: the bar and a blank, then the tile of a card or the lead.
  private var leadColumns: Int {
    let catalog = face.listing.catalog
    let hasLead =
      !face.current.isEmpty || catalog.hasMarks(in: charset)
      || catalog.hasNodes && face.listing.shape.layout == .timeline
    return switch face.listing.shape.layout {
    case .cards: catalog.hasTiles ? 7 : hasLead ? 4 : 2
    case .tree: 4
    case .rows, .timeline: hasLead ? 4 : 2
    }
  }

  /// The first column of a label, in a tree that of a row in no folder.
  var labelStart: Int {
    list.columns.lowerBound + leadColumns
  }

  /// The column after the last one a label and what follows it may take.
  var labelEnd: Int {
    facts.first.map { $0.columns.lowerBound - 2 } ?? list.columns.upperBound - 1
  }

  /// The lines of the scopes in sight.
  var scopesInSight: Range<Int> {
    RowRing.view(
      of: scopes.count, at: face.scopeScroll, visible: frame.scopes?.rows.count ?? 0)
  }

  init(_ face: SearchPanelFace, size: TerminalSize, environment: EnvironmentValues) {
    self.face = face
    self.size = size
    self.environment = environment
    frame = SearchPanelFrame(face, size: size)
    placeFacts()
    placeBar()
    placeListButtons()
    placeEscape()
    if frame.tabsRow != nil {
      tabs = SearchPanelTabRow(face, columns: list.columns, charset: charset)
    }
    if frame.stripRow != nil {
      strip = SearchPanelStripRow(face, columns: inner, charset: charset)
    }
    if frame.scopes != nil {
      scopes = SearchPanelScopeLine.lines(of: face.scopes)
    }
    control = SearchPanelPainter(self).title().control
  }

  /// The first column of the label of the row at `place`.
  func labelStart(at place: Int) -> Int {
    face.listing.shape.layout == .tree
      ? labelStart + 2 * face.listing.row(at: place).level : labelStart
  }

  /// The rows the menu of `kind` has in this sheet.
  func menuRows(_ kind: SearchPanelMenu.Kind) -> [String] {
    switch kind {
    case .head:
      face.headRows(frame).map(\.id)
    case .strip:
      strip.cut.compactMap { place in
        face.strip.map { SearchPanelMenuRow.chip($0.items[place].id).id }
      }
    case .tabs:
      tabs.hidden.map { face.tabs[$0].id }
    }
  }
}

// MARK: - Placing

extension SearchPanelPlan {
  /// The row the question stands in, when it is in sight.
  var confirmRow: Int? {
    guard face.confirm != nil, showsRows,
      let place = face.listing.place(of: face.questioned)
    else {
      return nil
    }
    let line = face.listing.line(of: place)
    return linesInSight.contains(line)
      ? lineRows.lowerBound + line - linesInSight.lowerBound : nil
  }

  private static func button(for action: SearchPanelButton) -> Button {
    let isDisabled = action.disabled != nil
    let role: ButtonRole? =
      action.isPrimary ? .primary : action.isDanger && !isDisabled ? .destructive : nil
    return Button(action.label ?? action.id, role: role)
      .ownStyle(action.isOn || isDisabled ? .automatic : .plain)
      .keyboardShortcut(action.keys)
      .pressed(action.isOn)
      .disabled(isDisabled)
  }

  private mutating func placeFacts() {
    guard showsRows else {
      return
    }
    let catalog = face.listing.catalog
    let end = list.columns.upperBound - 1
    var shown = Array(catalog.columns.indices)
    func width() -> Int {
      shown.reduce(0) { $0 + catalog.columnWidths[$1] + 2 }
    }
    // The heads share their line with a group, whose name starts two cells in.
    let labelEnd = max(
      labelStart + min(catalog.labelWidth, Self.labelColumns),
      list.columns.lowerBound + 2 + min(catalog.groupWidth, Self.labelColumns))
    let room = end - labelEnd
    while !shown.isEmpty, width() > room {
      let least = shown.min { left, right in
        let (first, second) =
          (
            catalog.columns[left].priority ?? .max,
            catalog.columns[right].priority ?? .max
          )
        return first == second ? left > right : first < second
      }
      shown.removeAll { $0 == least }
    }
    var column = end
    for index in shown.reversed() {
      let start = column - catalog.columnWidths[index]
      facts.insert(Fact(index: index, columns: start..<column), at: 0)
      column = start - 2
    }
    hasHeadLine =
      list.rows.count > SearchPanelFrame.fewestRows(of: face)
      && (face.listing.startsWithGroup
        || facts.contains { catalog.columns[$0.index].head?.isEmpty == false })
  }

  private mutating func placeBar() {
    guard let barRow = frame.barRow else {
      return
    }
    barReason = reasonForBar()
    var room = inner.count - 2
    if let barReason {
      room -= cellWidth(of: barReason) + 2
    }
    var actions =
      face.actions.filter { !$0.isPrimary } + face.actions.filter(\.isPrimary)
    var hidesKeys = false
    func placed() -> [PlacedButton] {
      place(
        actions.map { (.action($0.id), Self.button(for: $0), $0.disabled == nil) },
        row: barRow, end: inner.upperBound, hidesKeys: hidesKeys)
    }
    func isTooWide(_ buttons: [PlacedButton]) -> Bool {
      buttons.first.map { $0.columns.lowerBound < inner.upperBound - 1 - room }
        ?? false
    }
    buttons = placed()
    if isTooWide(buttons) {
      actions.removeAll(where: \.closes)
      buttons = placed()
    }
    if barReason != nil {
      // A reason is cut before the buttons lose their keys.
      room = inner.count - 2
    }
    if isTooWide(buttons) {
      hidesKeys = true
      buttons = placed()
    }
    // With no room left the buttons go from the left, the main one last.
    while isTooWide(buttons), actions.count > 1 {
      actions.remove(at: actions.firstIndex { !$0.isPrimary } ?? 0)
      buttons = placed()
    }
  }

  private func reasonForBar() -> String? {
    guard showsRows, face.confirm == nil,
      let place = face.listing.place(of: face.selected),
      let reason = face.listing.row(at: place).reason,
      !SearchPanelPainter(self).rowLine(
        at: place, part: face.listing.linesPerRow - 1
      ).showsReason
    else {
      return nil
    }
    return reason
  }

  /// The buttons that end `row` at `end`, two cells from one to the next.
  private func place(
    _ buttons: [(target: SearchPanelTarget, button: Button, isEnabled: Bool)], row: Int,
    end: Int, hidesKeys: Bool
  ) -> [PlacedButton] {
    var end = end
    var gap = 1
    var placed: [PlacedButton] = []
    for entry in buttons.reversed() {
      end -= gap
      let button = hidesKeys ? entry.button.setting(\.keys, []) : entry.button
      let start = end - button.width(in: environment)
      placed.insert(
        PlacedButton(
          target: entry.target, button: button, columns: start..<end, row: row,
          isEnabled: entry.isEnabled, hidesKeys: hidesKeys), at: 0)
      end = start
      gap = 2
    }
    return placed
  }

  /// The button under the message of an empty list, and those of a question in its row.
  private mutating func placeListButtons() {
    if face.offersClear, face.state == .ready, face.listing.rows.isEmpty,
      list.rows.count > 1
    {
      let button = Button(face.wording.searchPanel.clearSearch)
      let start = list.columns.lowerBound + 1
      buttons.append(
        PlacedButton(
          target: .clear, button: button,
          columns: start..<start + button.width(in: environment),
          row: list.rows.lowerBound + 1, isEnabled: true, hidesKeys: true))
    }
    guard let confirm = face.confirm, let row = confirmRow else {
      return
    }
    let action = confirm.label ?? face.wording.searchPanel.remove
    let entries: [(SearchPanelTarget, Button, Bool)] = [
      (
        .confirm(isOK: false),
        Button(face.wording.searchPanel.keep).ownStyle(.plain).keyboardShortcut("esc"),
        true
      ),
      (
        .confirm(isOK: true),
        Button(action, role: face.isConfirmDanger ? .destructive : .primary)
          .keyboardShortcut(face.answer == nil ? ["enter"] : []), true
      ),
    ]
    let textEnd = list.columns.lowerBound + 2 + cellWidth(of: confirm.text) + 1
    let end = list.columns.upperBound
    var placed = place(entries, row: row, end: end, hidesKeys: false)
    if placed[0].columns.lowerBound < textEnd {
      placed = place(entries, row: row, end: end, hidesKeys: true)
    }
    buttons += placed
  }

  private mutating func placeEscape() {
    let isShown = buttons.contains { button in
      button.isEnabled
        && face.actions.contains { $0.closes && button.target == .action($0.id) }
    }
    // The label, a blank on both sides of it and the corner.
    let end = size.columns - 2
    let width = cellWidth(of: face.wording.keys.escape)
    if !isShown, end - width > 3 {
      escape = end - width..<end
    }
  }
}

extension SearchPanelButton {
  /// Whether its key is Escape, so that it closes the sheet.
  var closes: Bool {
    KeyPattern(chord: keys) == KeyPattern(.escape)
  }
}

// MARK: - Pointer

extension SearchPanelPlan {
  /// The columns of the text of the query line, from its first cell.
  var queryColumns: Range<Int> {
    let start = inner.lowerBound + 1
    return start..<max(inner.upperBound - 1, start)
  }

  /// What stands at `position`, `nil` where nothing takes a press.
  func target(at position: TerminalPosition) -> SearchPanelTarget? {
    let (column, row) = (position.column, position.row)
    if row == 0 {
      if control?.contains(column) == true {
        return .control
      }
      return escape.map { ($0.lowerBound - 1..<$0.upperBound + 1).contains(column) }
        == true
        ? .escape : nil
    }
    if let button = buttons.first(where: { $0.row == row && $0.columns.contains(column) })
    {
      return button.isEnabled ? button.target : nil
    }
    guard inner.contains(column) else {
      return nil
    }
    if row == frame.queryRow {
      return .query
    }
    if row == frame.stripRow {
      if strip.more?.columns.contains(column) == true {
        return .moreChips
      }
      return strip.chip(at: column).map { .chip($0) } ?? .part(.strip)
    }
    if let area = frame.scopes, area.contains(column, row) {
      let line = scopesInSight.lowerBound + row - area.rows.lowerBound
      guard scopesInSight.contains(line), case .scope(let index) = scopes[line],
        face.scopes[index].disabled == nil
      else {
        return .part(.scopes)
      }
      return .scope(face.scopes[index].id)
    }
    if frame.preview?.contains(column, row) == true {
      return frame.parts.contains(.preview) ? .part(.preview) : nil
    }
    if row == frame.tabsRow, list.columns.contains(column) {
      return tabs.target(at: column, in: face) ?? .part(.tabs)
    }
    // The rows wait for the answer to a question.
    return face.confirm == nil ? rowTarget(at: column, row) : nil
  }

  private func rowTarget(at column: Int, _ row: Int) -> SearchPanelTarget? {
    guard showsRows, list.columns.contains(column), lineRows.contains(row) else {
      return nil
    }
    let line = linesInSight.lowerBound + row - lineRows.lowerBound
    guard linesInSight.contains(line),
      case .row(let place, _) = face.listing.lines[line].content
    else {
      return nil
    }
    let start = labelStart(at: place)
    if face.canFold, face.listing.isOpen(at: place) != nil,
      (start - 2..<start).contains(column)
    {
      return .folder(place)
    }
    return .row(place)
  }
}

extension SearchPanelArea {
  func contains(_ column: Int, _ row: Int) -> Bool {
    columns.contains(column) && rows.contains(row)
  }
}
