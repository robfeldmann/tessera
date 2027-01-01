@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

// MARK: - Tabs

/// Where each tab of a ``SearchPanelControl`` stands in the row over its rows, and which are in `More`.
struct SearchPanelTabRow {
  struct Cell {
    /// The tab's place, `nil` for `More`.
    var place: Int?
    var columns: Range<Int>
  }

  private(set) var cells: [Cell] = []
  /// The places of the tabs with no room.
  private(set) var hidden: [Int] = []

  init() {}

  /// The tabs of `face` in the cells of `columns` but the first; the one chosen always
  /// shows.
  init(_ face: SearchPanelFace, columns: Range<Int>, charset: Charset) {
    let widths = face.tabs.map {
      cellWidth(of: $0.text(in: charset, wording: face.wording)) + 2
    }
    let more = face.wording.searchPanel.moreTabs
    let room = max(columns.count - 1, 0)
    let active = face.tabs.firstIndex { $0.id == face.tab }
    let fit = OverflowFit.fitting(
      widths: widths, kept: active.map { [$0] } ?? [], within: room
    ) { OverflowItem.width(count: $0, label: more) }
    hidden = fit.hidden
    let start = columns.lowerBound + 1
    let ranges = fit.columns(
      widths: widths, moreWidth: OverflowItem.width(count: hidden.count, label: more),
      within: room)
    for (index, range) in ranges.enumerated() {
      let end = min(range.upperBound, room)
      guard range.lowerBound < end else {
        continue
      }
      cells.append(
        Cell(
          place: fit.shown.indices.contains(index) ? fit.shown[index] : nil,
          columns: start + range.lowerBound..<start + end))
    }
  }

  /// What stands at `column`.
  func target(at column: Int, in face: SearchPanelFace) -> SearchPanelTarget? {
    cells.first { $0.columns.contains(column) }.map { cell in
      cell.place.map { .tab(face.tabs[$0].id) } ?? .moreTabs
    }
  }
}

extension SearchPanelTabRecord {
  /// The name of the tab's row in a menu.
  func menuName(in wording: Wording) -> String {
    (label.labelText ?? id) + countText(in: wording)
  }

  private func countText(in wording: Wording) -> String {
    count.map { " \(wording.searchPanel.count($0))" } ?? ""
  }

  /// The label as `charset` draws it, with the count.
  func text(in charset: Charset, wording: Wording) -> String {
    label.drawnText(in: charset, wording: wording) + countText(in: wording)
  }
}

// MARK: - Strip

/// Where each chip of a ``SearchPanelControl``'s strip stands, and the control after them that stands
/// for those with no room.
struct SearchPanelStripRow {
  struct Cell {
    var place: Int
    var id: String
    var columns: Range<Int>
  }

  /// The control that opens a menu of the chips with no room.
  struct More {
    var columns: Range<Int>
    /// The truncation mark, and how many of those chips are on.
    var text: String
  }

  /// The cells a chip needs before the label gives it its room: its edges and some of its
  /// name.
  private static let leastChipColumns = 6

  private(set) var cells: [Cell] = []
  /// The places of the chips with no room.
  private(set) var cut: [Int] = []
  /// `nil` while every chip has room, or the strip has none for the control.
  private(set) var more: More?
  private(set) var labelColumn = 0
  /// The cells the label may take, none while the chips need its room.
  private(set) var labelColumns = 0

  init() {}

  /// The chips of `face` in `columns` after the strip's label. With no room for all of
  /// them the first ones go until the one the keys are on is in sight, and the control
  /// follows the last one shown. A chip wider than the strip is cut.
  init(_ face: SearchPanelFace, columns: Range<Int>, charset: Charset) {
    guard let strip = face.strip else {
      return
    }
    labelColumn = columns.lowerBound + 1
    let end = columns.upperBound - 1
    labelColumns = max(end - labelColumn, 0)
    var start =
      labelColumn + (strip.label.map { $0.isEmpty ? 0 : cellWidth(of: $0) + 2 } ?? 0)
    let widths = strip.items.map {
      cellWidth(of: $0.text(in: charset, wording: face.wording)) + 2
    }
    let cursor = strip.items.firstIndex { $0.id == face.chip } ?? 0
    func place(to end: Int) {
      var first = 0
      while true {
        cells = []
        var column = start
        for place in first..<strip.items.count {
          let room = end - column
          // Its two edges and at least one letter.
          guard widths[place] <= room || cells.isEmpty && room > 2 else {
            break
          }
          let width = min(widths[place], room)
          cells.append(
            Cell(
              place: place, id: strip.items[place].id, columns: column..<column + width))
          column += width + 1
        }
        guard first < cursor, !cells.contains(where: { $0.place == cursor }) else {
          return
        }
        first += 1
      }
    }
    place(to: end)
    guard cells.count < strip.items.count else {
      return
    }
    let mark = charset.truncationMark
    var text = mark
    while true {
      let width = cellWidth(of: text) + 2
      if end - width - 1 - start < min(widths[cursor], Self.leastChipColumns) {
        start = labelColumn
        labelColumns = 0
      }
      place(to: end - width - 1)
      cut = strip.items.indices.filter { index in
        !cells.contains { $0.place == index }
      }
      let on = cut.count { strip.items[$0].isOn }
      let counted = on > 0 ? "\(mark) +\(on)" : mark
      let fits = cellWidth(of: counted) <= cellWidth(of: text)
      text = counted
      if fits {
        break
      }
    }
    let column = cells.last.map { $0.columns.upperBound + 1 } ?? start
    let width = min(cellWidth(of: text) + 2, end - column)
    if !cut.isEmpty, width > 2 {
      more = More(columns: column..<column + width, text: text)
    }
  }

  /// The chip at `column`.
  func chip(at column: Int) -> String? {
    cells.first { $0.columns.contains(column) }?.id
  }
}

extension SearchPanelStripItem {
  /// The mark before the label: the check of a chip that is on, else its dot, which ASCII
  /// does not draw.
  func mark(in charset: Charset) -> String {
    isOn ? charset.checkMark + " " : dot != nil && charset != .ascii ? "● " : ""
  }

  func text(in charset: Charset, wording: Wording) -> String {
    mark(in: charset) + label.drawnText(in: charset, wording: wording)
  }
}

// MARK: - Scopes

/// One line of the column of scopes.
enum SearchPanelScopeLine: Equatable {
  case blank
  case head(String)
  /// The scope at a place.
  case scope(Int)

  /// The lines of `scopes`: a head where a group starts, after a blank line.
  static func lines(of scopes: [SearchPanelScopeRecord]) -> [Self] {
    var lines: [Self] = []
    var group: String?
    for (index, scope) in scopes.enumerated() {
      if scope.group != group {
        group = scope.group
        if !lines.isEmpty {
          lines.append(.blank)
        }
        if let group {
          lines.append(.head(group))
        }
      }
      lines.append(.scope(index))
    }
    return lines
  }
}

// MARK: - Menu

/// A row of the menu that the control in a ``SearchPanelControl``'s head opens.
enum SearchPanelMenuRow: Equatable, Sendable {
  case action(String)
  case chip(String)
  case scope(String)
  case tab(String)

  /// The row's id in the menu, which is the part it is of and its id there.
  var id: String {
    switch self {
    case .action(let id): "action:\(id)"
    case .chip(let id): "chip:\(id)"
    case .scope(let id): "scope:\(id)"
    case .tab(let id): "tab:\(id)"
    }
  }

  init?(_ id: String) {
    guard let colon = id.firstIndex(of: ":") else {
      return nil
    }
    let name = String(id[id.index(after: colon)...])
    switch id[..<colon] {
    case "action": self = .action(name)
    case "chip": self = .chip(name)
    case "scope": self = .scope(name)
    case "tab": self = .tab(name)
    default: return nil
    }
  }
}

/// The menu of a ``SearchPanelControl`` that shows what has no room in its sheet: all that the head's
/// control stands for, the tabs that do not fit their row, or the chips that do not fit
/// the strip.
struct SearchPanelMenu: Equatable, Sendable {
  enum Kind: String, Sendable {
    case head
    case strip
    case tabs
  }

  /// The event of Enter, told from that of a click: a question it opens it must not answer.
  static let enterName = "enter"

  var kind: Kind
  /// The ids of its rows.
  var rows: [String]
  /// The row the keys are on.
  var cursor: String?
  var keyMoves = 0
  /// The size of the sheet the menu opened over. Other rows at another size close it.
  var sheet: TerminalSize

  /// Takes `rows` in place of its own. The cursor stays on its row while that is one of
  /// the `enabled` ones, and else goes to the nearest of them that was beside it.
  mutating func replace(rows: [String], enabled: [String]) {
    let old = self.rows
    self.rows = rows
    if let cursor, enabled.contains(cursor) {
      return
    }
    let place = cursor.flatMap(old.firstIndex) ?? 0
    cursor =
      (0..<old.count).lazy
      .flatMap { [place + $0, place - $0] }
      .first { old.indices.contains($0) && enabled.contains(old[$0]) }
      .map { old[$0] } ?? enabled.first
    // The ring brings the row the cursor went to into sight.
    keyMoves &+= 1
  }

  /// Moves the cursor by `step` over the `enabled` rows, round from the last to the first.
  mutating func move(_ step: MenuCursor.Step, enabled: [String]) {
    keyMoves &+= 1
    let place = cursor.flatMap(enabled.firstIndex)
    let count = enabled.count
    guard count > 0 else {
      return
    }
    cursor =
      switch step {
      case .first: enabled[0]
      case .last: enabled[count - 1]
      case .next: enabled[place.map { ($0 + 1) % count } ?? 0]
      case .previous: enabled[place.map { ($0 + count - 1) % count } ?? count - 1]
      }
  }

  /// Moves the cursor by `rows` over the `enabled` rows, no further than either end.
  mutating func page(_ rows: Int, enabled: [String]) {
    keyMoves &+= 1
    guard !enabled.isEmpty else {
      return
    }
    let place = cursor.flatMap(enabled.firstIndex) ?? 0
    cursor = enabled[min(max(place + rows, 0), enabled.count - 1)]
  }
}

extension SearchPanelFace {
  /// The rows of the menu that is open, as `charset` draws them.
  func menuItems(in charset: Charset) -> [MenuEntry] {
    guard let menu else {
      return []
    }
    switch menu.kind {
    case .head, .strip:
      return headItems(
        Set(menu.rows.compactMap(SearchPanelMenuRow.init).map(\.id)), charset: charset)
    case .tabs:
      return tabs.filter { menu.rows.contains($0.id) }.map {
        .row(
          MenuEntryRow(
            action: ActionName($0.id), label: $0.text(in: charset, wording: wording),
            name: $0.menuName(in: wording)))
      }
    }
  }

  /// The rows of `frame`'s control: the scopes with no column, then the tabs, the chips
  /// and the actions with no row.
  func headRows(_ frame: SearchPanelFrame) -> [SearchPanelMenuRow] {
    var rows: [SearchPanelMenuRow] = []
    if frame.hasScopesInHead {
      rows += scopes.map { .scope($0.id) }
    }
    if frame.dropped.contains(.tabs) {
      rows += tabs.map { .tab($0.id) }
    }
    if frame.dropped.contains(.strip), let strip {
      rows += strip.items.map { .chip($0.id) }
    }
    if frame.dropped.contains(.bar) {
      rows += actions.map { .action($0.id) }
    }
    return rows
  }

  /// The items of the rows with the ids `rows`, in sections under their heads. Scopes that
  /// stand alone have no head of their own.
  private func headItems(_ rows: Set<String>, charset: Charset) -> [MenuEntry] {
    let scopeItems = scopeItems(
      scopes.filter { rows.contains(SearchPanelMenuRow.scope($0.id).id) },
      charset: charset)
    let headTabs = tabs.filter { rows.contains(SearchPanelMenuRow.tab($0.id).id) }
    let tabItems = headTabs.map { tab -> MenuEntry in
      var row = MenuEntryRow(
        action: ActionName(SearchPanelMenuRow.tab(tab.id).id),
        label: tab.text(in: charset, wording: wording), name: tab.menuName(in: wording))
      row.radio = "tab"
      row.checked = tab.id == self.tab
      return .row(row)
    }
    let chipItems = (strip?.items ?? []).filter {
      rows.contains(SearchPanelMenuRow.chip($0.id).id)
    }.map { chip -> MenuEntry in
      var row = MenuEntryRow(
        action: ActionName(SearchPanelMenuRow.chip(chip.id).id),
        label: chip.label.drawnText(in: charset, wording: wording),
        name: chip.label.labelText ?? chip.id)
      row.checked = chip.isOn
      return .row(row)
    }
    let actionItems = actions.filter {
      rows.contains(SearchPanelMenuRow.action($0.id).id)
    }.map(actionItem)
    let isAlone = tabItems.isEmpty && chipItems.isEmpty && actionItems.isEmpty
    var items: [MenuEntry] = []
    if !scopeItems.isEmpty {
      if !isAlone, scopes.first?.group == nil {
        items.append(.header(wording.searchPanel.scopes))
      }
      items += scopeItems
    }
    let chipsHead =
      strip?.label.flatMap { $0.isEmpty ? nil : $0 } ?? wording.searchPanel.filters
    let sections = [
      (wording.searchPanel.tabs, tabItems), (chipsHead, chipItems),
      (wording.searchPanel.actions, actionItems),
    ]
    for (head, rows) in sections where !rows.isEmpty {
      items.append(.header(head))
      items += rows
    }
    return items
  }

  private func scopeItems(_ scopes: [SearchPanelScopeRecord], charset: Charset)
    -> [MenuEntry]
  {
    var items: [MenuEntry] = []
    var group: String?
    for scope in scopes {
      if scope.group != group {
        group = scope.group
        if let group {
          items.append(.header(group))
        }
      }
      let count = scope.count.map { "  \(wording.searchPanel.count($0))" } ?? ""
      var row = MenuEntryRow(
        action: ActionName(SearchPanelMenuRow.scope(scope.id).id),
        label: scope.label.drawnText(in: charset, wording: wording) + count,
        icon: scope.icon, name: (scope.label.labelText ?? scope.id) + count)
      row.radio = "scope"
      row.checked = scope.id == self.scope
      row.disabled = scope.disabled.map { disabled in
        ControlNote(disabled: disabled).map { .reason($0.text) } ?? .yes
      }
      items.append(.row(row))
    }
    return items
  }

  private func actionItem(_ action: SearchPanelButton) -> MenuEntry {
    var row = MenuEntryRow(
      action: ActionName(SearchPanelMenuRow.action(action.id).id),
      label: action.label ?? action.id)
    row.keys = action.keys
    row.checked = action.isOn ? true : nil
    row.isDestructive = action.isDanger
    row.disabled = action.disabled
    return .row(row)
  }
}

// MARK: - Drawing

extension SearchPanelPainter {
  /// `text` between the edges of a control with focus, on `fill`: heavy bars, which stay
  /// apart from a chip's caps without color, or `>` and `<` in ASCII. Where the fill is
  /// taken away the edges leave brackets around the one chosen among others, and blanks
  /// around any other control.
  static func focused(
    _ text: RowLine, fill: Style = Style(), isChosen: Bool = false,
    in environment: EnvironmentValues
  ) -> RowLine {
    var edge = environment.styleRoles[.focus]
    edge.attributes.insert(.bold)
    edge = fill.merging(edge)
    let isAscii = environment.charset == .ascii
    var line = RowLine()
    line.append(isAscii ? ">" : "┃", edge.ending(isChosen ? .openingBracket : .blank))
    line.append(text)
    line.append(isAscii ? "<" : "┃", edge.ending(isChosen ? .closingBracket : .blank))
    return line
  }

  mutating func paintTabs() {
    guard let row = plan.frame.tabsRow else {
      return
    }
    let surface = roles[.surface]
    let quiet = surface.merging(Style(foreground: roles[.secondary].foreground))
    for cell in plan.tabs.cells {
      var line = RowLine()
      if let place = cell.place {
        let tab = face.tabs[place]
        if tab.id == face.tab {
          line =
            face.focus == .tabs
            ? Self.focused(
              RowLine([
                RowRun(
                  text: tab.text(in: charset, wording: face.wording),
                  style: RoleFill.solid(.accent).style(in: roles))
              ]), isChosen: true, in: environment)
            : quietChosen(tab.text(in: charset, wording: face.wording))
        } else {
          line.append(" \(tab.text(in: charset, wording: face.wording)) ", quiet)
        }
        if hovered == SearchPanelTarget.tab(tab.id).hoverPart(in: face) {
          line = line.underlined(1..<line.width - 1)
        }
      } else {
        let isOpen = face.menu?.kind == .tabs
        let chevron = OverflowItem.chevron(isOpen: isOpen, charset: charset)
        line.append(
          " \(face.wording.searchPanel.moreTabs) \(plan.tabs.hidden.count) \(chevron) ",
          quiet)
        if hovered == SearchPanelTarget.moreTabs.hoverPart(in: face) {
          line = line.underlined(1..<line.width - 1)
        }
      }
      put(line.cropped(to: cell.columns.count), column: cell.columns.lowerBound, row: row)
    }
  }

  mutating func paintStrip() {
    guard let row = plan.frame.stripRow, let strip = face.strip else {
      return
    }
    if let label = strip.label, plan.strip.labelColumns > 0 {
      canvas.put(
        CellText.cut(label, to: plan.strip.labelColumns, mark: charset.truncationMark),
        column: plan.strip.labelColumn, row: row, style: roles[.secondary])
    }
    for cell in plan.strip.cells {
      put(
        stripChip(strip.items[cell.place], columns: cell.columns.count),
        column: cell.columns.lowerBound, row: row)
    }
    if let more = plan.strip.more {
      put(stripMore(more), column: more.columns.lowerBound, row: row)
    }
  }

  private func stripMore(_ more: SearchPanelStripRow.More) -> RowLine {
    let text = CellText.cut(
      more.text, to: more.columns.count - 2, mark: charset.truncationMark)
    let surface = roles[.surface]
    var line: RowLine
    if face.focus == .strip, plan.isOnStripMore {
      line = Self.focused(
        RowLine([RowRun(text: text, style: surface)]), in: environment)
    } else {
      line = RowLine()
      line.append(
        " \(text) ", surface.merging(Style(foreground: roles[.secondary].foreground)))
    }
    if hovered == SearchPanelTarget.moreChips.hoverPart(in: face) {
      line = line.underlined(1..<line.width - 1)
    }
    return line
  }

  private func stripChip(_ item: SearchPanelStripItem, columns: Int) -> RowLine {
    let text = CellText.cut(
      item.text(in: charset, wording: face.wording), to: columns - 2,
      mark: charset.truncationMark)
    let fill = item.isOn ? RoleFill.faint(.accent).style(in: roles) : roles[.surface]
    var line =
      face.focus == .strip && item.id == face.chip && !plan.isOnStripMore
      ? Self.focused(
        RowLine([RowRun(text: text, style: fill)]), isChosen: item.isOn, in: environment)
      : item.isOn && face.focus != .strip
        ? quietChosen(text)
        : .capped(
          text, fillStyle: fill, role: item.isOn ? .accent : .primary,
          isChosen: item.isOn,
          in: environment)
    if !item.isOn, let dot = item.dot, charset != .ascii {
      var cells = line.cells
      cells[1].style = cells[1].style.merging(
        Style(foreground: roles[dot.role].foreground))
      line = RowLine(cells: cells)
    }
    if hovered == SearchPanelTarget.chip(item.id).hoverPart(in: face) {
      line = line.underlined(1..<line.width - 1)
    }
    return line
  }

  /// The chosen tab, or a chip that is on, while its row has no focus: a neutral fill under
  /// a bold label, and brackets where nothing can be filled, so that neither looks like the
  /// part with focus.
  private func quietChosen(_ text: String) -> RowLine {
    var fill = roles[.selectionInactive]
    fill.attributes.remove(.dim)
    // Sixteen colours have no quiet fill, and every other item stands on the surface's.
    if fill.background == .default, roles[.surface].background != .default {
      fill.attributes.insert(.reverse)
    }
    let isReversed = fill.attributes.contains(.reverse)
    var label = isReversed ? fill : fill.merging(roles[.primary])
    label.attributes.insert(.bold)
    guard charset != .ascii, isReversed || fill.background != .default else {
      return RowLine([RowRun(text: "[\(text)]", style: label)])
    }
    return .capped(
      text, fillStyle: label, role: .primary, isChosen: true, in: environment)
  }

  mutating func paintScopes() {
    guard let area = plan.frame.scopes else {
      return
    }
    let sight = plan.scopesInSight
    let hasLead = charset != .ascii && face.scopes.contains { $0.symbol != nil }
    for index in sight {
      let row = area.rows.lowerBound + index - sight.lowerBound
      switch plan.scopes[index] {
      case .blank:
        break
      case .head(let text):
        canvas.put(
          CellText.cut(text, to: area.columns.count - 3, mark: charset.truncationMark),
          column: area.columns.lowerBound + 2, row: row, style: roles[.secondary])
      case .scope(let place):
        put(
          scopeLine(face.scopes[place], width: area.columns.count, hasLead: hasLead),
          column: area.columns.lowerBound, row: row)
      }
    }
    RowRing.drawThumb(
      in: &canvas, column: area.columns.upperBound, row: area.rows.lowerBound,
      count: plan.scopes.count, visible: area.rows.count, offset: sight.lowerBound,
      style: roles[.accent], charset: charset)
  }

  private func scopeLine(_ scope: SearchPanelScopeRecord, width: Int, hasLead: Bool)
    -> RowLine
  {
    let isChosen = scope.id == face.scope
    let isFocused = face.focus == .scopes
    let isDisabled = scope.disabled != nil
    let isHovered =
      !isChosen && !isDisabled && hovered != nil
      && hovered == SearchPanelTarget.scope(scope.id).hoverPart(in: face)
    let fill = isChosen ? roles.currentRowFill(isFocused: isFocused) : Style()
    let secondary = roles[isDisabled ? .disabled : .secondary]
    var line = RowLine()
    line.append(
      isChosen ? GlyphMark.selectionBar.glyph(in: charset).text : " ",
      isChosen ? roles.currentRowBar(isFocused: isFocused) : Style())
    line.append(" ")
    if hasLead {
      if let symbol = scope.symbol {
        line.append(
          symbol.text,
          roles[
            isDisabled
              ? .disabled
              : isChosen && !isFocused && symbol.role == .accent
                ? .secondary : symbol.role])
      }
      line = line.padded(to: 4)
    }
    var end = RowLine()
    if isDisabled {
      end.append(IconName.lock.glyph(in: charset).text, secondary)
    } else if let count = scope.count {
      end.append(environment.wording.searchPanel.count(count), secondary)
    }
    var label = isDisabled ? roles[.disabled] : Style()
    if isHovered {
      label = roles.hovered(label, isLabel: true)
    }
    let room = width - 1 - line.width - (end.width > 0 ? end.width + 1 : 0)
    line.append(
      scope.label.rowLine(base: label, in: environment)
        .truncated(to: max(room, 0), mark: charset.truncationMark))
    line = line.padded(to: width - 1 - end.width)
    line.append(end)
    if isChosen {
      return line.filled(
        fill, from: fill.attributes.contains(.reverse) ? 1 : 0, to: width)
    }
    return isHovered ? line.hovered(to: width, roles: roles) : line
  }
}

extension SearchPanelScopeRecord {
  /// Its icon, else its dot, which stand before the label; ASCII draws neither.
  fileprivate var symbol: (text: String, role: StyleRole)? {
    if let icon = (icon ?? mark?.icon)?.glyph(in: .unicode), !icon.isNone {
      return (icon.text, .accent)
    }
    return dot.map { ("●", $0.role) }
  }
}

extension RowLine {
  /// This row with the cells of `columns` underlined, as a label under the pointer is.
  fileprivate func underlined(_ columns: Range<Int>) -> Self {
    var column = 0
    return Self(
      cells: cells.map { cell in
        defer { column += cell.width }
        guard columns.contains(column) else {
          return cell
        }
        var cell = cell
        cell.style = cell.style.merging(Style(underlineStyle: .single))
        return cell
      })
  }
}
