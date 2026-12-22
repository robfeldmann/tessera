import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a menubar made of an event: its new state, and what to tell the program.
struct MenubarOutcome: Equatable, Sendable {
  var state: OwnedMenuState
  var reports: [MenuReport] = []
  var isHandled = true
}

/// What a menubar is made of: the values of its props that decide how it draws and what
/// its events do.
struct MenubarModel: Equatable, Sendable {
  var menus: [MenubarMenu]
  var variant: MenubarVariant?
  var icon: IconName?
  var open: String?
  var active: String?
  /// Whether the strip is pinned to the bottom edge, its menus opening upward.
  var isDocked = false
}

/// How a menubar lays itself out: a variant, or a strip docked to the bottom edge.
enum MenubarLayout: Equatable, Sendable {
  /// A strip pinned to the bottom edge of the window, its menus opening upward.
  case dock
  case pill
  case strip
}

extension MenubarModel {
  /// The layout the variant and the dock make.
  var layout: MenubarLayout {
    switch variant {
    case .pill: .pill
    case .strip, nil: isDocked ? .dock : .strip
    }
  }

  /// The id of the menu showing in `state`: a person's choice once there is one, else the
  /// program's.
  func openID(_ state: OwnedMenuState) -> String? {
    state.hasOpened ? state.open : open
  }

  /// The menu showing in `state`, `nil` when the id names none.
  func openMenu(_ state: OwnedMenuState) -> MenubarMenu? {
    openID(state).flatMap { id in menus.first { $0.id == id } }
  }

  /// `state` with what no longer holds dropped: a program that has changed `open` since a
  /// person's choice takes the choice back, and a cursor on a row the open menu lacks
  /// starts over.
  func reconciled(_ state: OwnedMenuState) -> OwnedMenuState {
    if state.hasOpened, state.programOpen != open {
      return OwnedMenuState()
    }
    var state = state
    if let cursor = state.cursor, !hasRow(cursor, state: state) {
      state.cursor = nil
    }
    return state
  }

  /// The id of the title `offset` places from the open one, wrapping at the ends.
  func title(after openID: String, offset: Int) -> String? {
    guard let index = menus.firstIndex(where: { $0.id == openID }) else {
      return nil
    }
    return menus[(index + offset + menus.count) % menus.count].id
  }

  /// The rows of the open menu that can be chosen, by the row's place in the menu.
  private func isChoosable(_ menu: MenubarMenu) -> [Bool] {
    menu.items.map { item in
      if case .row(let facts) = item.shape {
        return !facts.isDisabled
      }
      return false
    }
  }

  /// The index in `menu` of the row the cursor is on in `state`: the row it names, else the
  /// `active` row, else the first row that can be chosen.
  func cursorIndex(in menu: MenubarMenu, state: OwnedMenuState) -> Int? {
    let choosable = isChoosable(menu)
    func index(of id: String?) -> Int? {
      id.flatMap { id in
        menu.items.firstIndex {
          if case .row(let facts) = $0.shape {
            return facts.id == id
          }
          return false
        }
      }
    }
    let preferred = index(of: state.cursor) ?? index(of: active)
    return MenuCursor.start(on: preferred, enabled: choosable).row
  }

  /// The id of the row at `index` of `menu`.
  private func rowID(at index: Int?, in menu: MenubarMenu) -> String? {
    guard let index, menu.items.indices.contains(index),
      case .row(let facts) = menu.items[index].shape
    else {
      return nil
    }
    return facts.id
  }

  /// `state` after `event`, with what to report: the one place a menubar changes.
  func applying(_ event: OwnedMenuEvent, to state: OwnedMenuState) -> MenubarOutcome {
    var outcome = MenubarOutcome(state: state)
    switch event {
    case .consume:
      break
    case .more:
      outcome.isHandled = false
    case .toggle(let id, let isOpen):
      guard menus.contains(where: { $0.id == id }) else {
        outcome.isHandled = false
        return outcome
      }
      outcome.state = OwnedMenuState(
        hasOpened: true, open: isOpen ? id : nil, programOpen: open)
      outcome.reports = [.toggle(id, open: isOpen)]
    case .move(let step):
      guard let menu = openMenu(state) else {
        outcome.isHandled = false
        return outcome
      }
      let current = MenuCursor(row: cursorIndex(in: menu, state: state))
      let moved = current.moved(step, enabled: isChoosable(menu))
      outcome.state.cursor = rowID(at: moved.row, in: menu)
    case .point(let id):
      guard let menu = openMenu(state) else {
        outcome.isHandled = false
        return outcome
      }
      let index = menu.items.firstIndex {
        if case .row(let facts) = $0.shape {
          return facts.id == id
        }
        return false
      }
      guard let index else {
        outcome.isHandled = false
        return outcome
      }
      let current = MenuCursor(row: cursorIndex(in: menu, state: state))
      let pointed = current.pointed(at: index, enabled: isChoosable(menu))
      outcome.state.cursor = rowID(at: pointed.row, in: menu)
    case .select(let id):
      guard let menu = openMenu(state), let index = choosableIndex(of: id, in: menu)
      else {
        outcome.isHandled = false
        return outcome
      }
      outcome.state = OwnedMenuState(
        hasOpened: true, open: nil, cursor: rowID(at: index, in: menu), programOpen: open)
      outcome.reports = [.action(id), .toggle(menu.id, open: false)]
    }
    return outcome
  }

  private func choosableIndex(of id: String, in menu: MenubarMenu) -> Int? {
    let choosable = isChoosable(menu)
    return menu.items.indices.first { index in
      if case .row(let facts) = menu.items[index].shape {
        return facts.id == id && choosable[index]
      }
      return false
    }
  }

  /// Whether the open menu has a row with this id.
  func hasRow(_ id: String, state: OwnedMenuState) -> Bool {
    openMenu(state)?.items.contains {
      if case .row(let facts) = $0.shape {
        return facts.id == id
      }
      return false
    } ?? false
  }

  /// The id of the row `Enter` chooses: the one the cursor is on.
  func chosenID(state: OwnedMenuState) -> String? {
    guard let menu = openMenu(state) else {
      return nil
    }
    return rowID(at: cursorIndex(in: menu, state: state), in: menu)
  }
}

// MARK: - Plan

/// Where a menubar puts its titles and its open menu, for a width and a charset: the one
/// layout the drawing and the pointer share.
struct MenubarPlan {
  /// A title as placed: its place in the menus and its cells, padding included.
  struct Title {
    var index: Int
    var label: String
    var columns: Range<Int>
  }

  var variant: MenubarLayout
  var titles: [Title] = []
  /// The row the titles are on.
  var titleRow = 0
  /// The row of the strip's hairline, `nil` in a pill.
  var hairlineRow: Int?
  /// The open title, among `titles`.
  var openTitle: Title?
  /// The open menu's ring, where its top-left cell is, and its rows' places in the menu.
  var popover: Popover?
  var popoverColumn = 0
  var popoverRow = 0
  /// For each row of the popover, the place of its item in the open menu.
  var itemIndexes: [Int] = []
  /// The pill's ring width, and the mark's cell.
  var pillWidth = 0
  var markColumn: Int?
  var markGlyph = ""
  var size = TerminalSize(columns: 0, rows: 0)

  /// The cell after the last title.
  private var titleEnd: Int {
    variant == .pill ? pillWidth : (titles.last?.columns.upperBound ?? 0)
  }

  init(
    _ menubar: MenubarModel, state: OwnedMenuState, width proposed: Int?,
    roles: StyleRoles,
    charset: Charset
  ) {
    variant = menubar.layout
    let open = menubar.openMenu(state)
    let labels = menubar.menus.map { $0.label ?? $0.id }
    placeTitles(menubar, labels: labels, open: open, proposed: proposed, charset: charset)
    var content = titleEnd
    if let open, let openTitle {
      var rows: [PopoverRow] = []
      itemIndexes = []
      let cursor = menubar.cursorIndex(in: open, state: state)
      Self.rows(of: open, cursor: cursor, roles: roles, charset: charset) {
        rows.append($0)
        itemIndexes.append($1)
      }
      let ring = Popover(rows: rows)
      popover = ring
      let limit = proposed ?? max(content, openTitle.columns.lowerBound + ring.width)
      popoverColumn = min(openTitle.columns.lowerBound, max(limit - ring.width, 0))
      content = max(content, popoverColumn + ring.width)
    }
    placeRows(width: variant == .pill ? content : proposed ?? content)
  }

  /// The rows of `menu` as a popover draws them, each with its item's place in the menu.
  static func rows(
    of menu: MenubarMenu, cursor: Int?, roles: StyleRoles, charset: Charset,
    emit: (PopoverRow, Int) -> Void
  ) {
    let shapes = menu.items.map(\.shape)
    let hasChecks = shapes.contains {
      if case .row(let facts) = $0 {
        return facts.checked != nil
      }
      return false
    }
    for (index, shape) in shapes.enumerated() {
      switch shape {
      case .separator:
        emit(.separator, index)
      case .header(let title):
        emit(PopoverRow(left: [PopoverText(title, roles[.secondary])]), index)
      case .row(let facts):
        emit(
          Self.row(
            facts, isCurrent: index == cursor, hasChecks: hasChecks, roles: roles,
            charset: charset),
          index)
      }
    }
  }

  private static func row(
    _ facts: MenuRowFacts, isCurrent: Bool, hasChecks: Bool, roles: StyleRoles,
    charset: Charset
  ) -> PopoverRow {
    var row = PopoverRow(isCurrent: isCurrent)
    let accent = roles[.accent]
    let textStyle: Style
    if facts.isDisabled {
      textStyle = roles[.disabled]
    } else if facts.isDanger {
      textStyle = roles[.destructive]
    } else {
      textStyle = Style()
    }
    if hasChecks {
      let isChecked = facts.checked == true
      row.left.append(
        PopoverText(
          isChecked ? charset.checkMark : " ",
          isChecked ? (facts.isDisabled ? roles[.disabled] : accent) : Style()))
      row.left.append(PopoverText(" ", Style()))
    }
    if let icon = facts.icon {
      let glyph = icon.glyph(in: charset)
      if !glyph.isNone {
        let style =
          facts.isDisabled
          ? roles[.disabled] : isCurrent ? accent : roles[icon.defaultRole]
        row.left.append(PopoverText(glyph.text, style))
        if !glyph.endsInGap {
          row.left.append(PopoverText(" ", Style()))
        }
      }
    }
    row.left.append(PopoverText(facts.label, textStyle))
    if !facts.keys.isEmpty {
      let keys = Self.chord(facts.keys, charset: charset)
      row.right = [
        PopoverText(keys, facts.isDisabled ? roles[.disabled] : roles[.secondary])
      ]
    }
    return row
  }

  /// A row's keys as it shows them: `⌘n`, `⌘⇧n` for a capital, or `cmd-n` in ASCII; one
  /// letter draws lower case.
  static func chord(_ keys: [String], charset: Charset) -> String {
    KeyGlyph.keycapLabels(keys, in: charset)
      .joined(separator: charset == .ascii ? "-" : "")
  }

  private mutating func placeTitles(
    _ menubar: MenubarModel, labels: [String], open: MenubarMenu?, proposed: Int?,
    charset: Charset
  ) {
    var shown = Array(labels.indices)
    var start = 0
    if variant == .pill {
      let glyph = menubar.icon?.glyph(in: charset) ?? .none
      if !glyph.isNone {
        markGlyph = glyph.text
        markColumn = 2
        start = 2 + glyph.cells
      } else {
        start = 1
      }
      func total() -> Int {
        start + shown.reduce(0) { $0 + cellWidth(of: labels[$1]) + 2 } + 1
      }
      let openIndex = open.flatMap { open in menubar.menus.firstIndex { $0.id == open.id }
      }
      while let proposed, total() > proposed,
        let drop = shown.last(where: { $0 != openIndex })
      {
        shown.removeAll { $0 == drop }
      }
      pillWidth = total()
    }
    var column = start
    for index in shown {
      let width = cellWidth(of: labels[index]) + 2
      titles.append(
        Title(index: index, label: labels[index], columns: column..<column + width))
      column += width
    }
    openTitle = open.flatMap { open in
      titles.first { menubar.menus[$0.index].id == open.id }
    }
  }

  private mutating func placeRows(width: Int) {
    let ringHeight = popover?.height ?? 0
    switch variant {
    case .pill:
      titleRow = 1
      popoverRow = 3
      size = TerminalSize(columns: width, rows: 3 + ringHeight)
    case .dock:
      popoverRow = 0
      hairlineRow = ringHeight
      titleRow = ringHeight + 1
      size = TerminalSize(columns: width, rows: ringHeight + 2)
    case .strip:
      titleRow = 0
      hairlineRow = 1
      popoverRow = 2
      size = TerminalSize(columns: width, rows: 2 + ringHeight)
    }
  }
}

// MARK: - Hits

extension MenubarPlan {
  /// What a cell of the menubar is.
  enum Hit: Equatable {
    /// The title of the menu with this id.
    case title(String)
    /// The enabled row of the open menu with this id.
    case row(String)
    /// The open menu's ring, a header, a separator or a disabled row: taken, no act.
    case menu
    /// Nothing a pointer acts on: the hairline, blank cells.
    case none
  }

  /// What lies at `column`, `row` of the menubar.
  func hit(column: Int, row: Int, menubar: MenubarModel, state: OwnedMenuState) -> Hit {
    if row == titleRow,
      let title = titles.first(where: { $0.columns.contains(column) })
    {
      return .title(menubar.menus[title.index].id)
    }
    guard let popover, let open = menubar.openMenu(state) else {
      return .none
    }
    let line = row - popoverRow - 1
    guard popover.rows.indices.contains(line),
      (popoverColumn + 1..<popoverColumn + 1 + popover.innerWidth).contains(column),
      case .row(let facts) = open.items[itemIndexes[line]].shape, !facts.isDisabled
    else {
      return popover.covers(column: column, row: row, origin: (popoverColumn, popoverRow))
        ? .menu : .none
    }
    return .row(facts.id)
  }
}

// MARK: - Cells

extension MenubarPlan {
  /// The canvas of the plan: the titles, the pointer on that of the menu at `hovered`, the
  /// hairline or the pill's ring, and the open menu.
  func canvas(
    for menubar: MenubarModel, state: OwnedMenuState, hovered: Int?, roles: StyleRoles,
    charset: Charset, looks: KindLooks
  ) -> CellCanvas {
    var canvas = CellCanvas(columns: size.columns, rows: size.rows)
    let border = roles[.border]
    // The bar row covers what lies under it, so a bar over content hides the content.
    if variant == .pill {
      canvas.blank(1..<max(pillWidth - 1, 1), row: titleRow, style: Style())
    } else {
      canvas.blank(0..<size.columns, row: titleRow, style: Style())
    }
    let hairline = GlyphMark.hairline.glyph(in: charset).text
    if let hairlineRow {
      canvas.put(
        String(repeating: hairline, count: size.columns), column: 0, row: hairlineRow,
        style: border)
    }
    if variant == .pill {
      drawPillRing(in: &canvas, style: border, charset: charset)
      if let markColumn {
        canvas.put(markGlyph, column: markColumn, row: titleRow, style: roles[.accent])
      }
    }
    drawTitles(
      in: &canvas, hovered: hovered, roles: roles, charset: charset, looks: looks)
    if let popover {
      popover.draw(
        in: &canvas, column: popoverColumn, row: popoverRow, roles: roles,
        charset: charset)
    }
    return canvas
  }

  private func drawPillRing(in canvas: inout CellCanvas, style: Style, charset: Charset) {
    let glyphs = BorderStyle.rounded.glyphs(in: charset)
    let rule = String(repeating: String(glyphs.horizontal), count: max(pillWidth - 2, 0))
    canvas.put(
      String(glyphs.topLeading) + rule + String(glyphs.topTrailing), column: 0, row: 0,
      style: style)
    canvas.put(String(glyphs.vertical), column: 0, row: 1, style: style)
    canvas.put(String(glyphs.vertical), column: pillWidth - 1, row: 1, style: style)
    canvas.put(
      String(glyphs.bottomLeading) + rule + String(glyphs.bottomTrailing), column: 0,
      row: 2, style: style)
  }

  private func drawTitles(
    in canvas: inout CellCanvas, hovered: Int?, roles: StyleRoles, charset: Charset,
    looks: KindLooks
  ) {
    let caps = CapShape.squared.caps(in: charset)
    for title in titles {
      let start = title.columns.lowerBound
      guard title.index == openTitle?.index else {
        guard title.index == hovered else {
          canvas.put(
            " " + title.label + " ", column: start, row: titleRow, style: roles[.primary])
          continue
        }
        canvas.blank(title.columns, row: titleRow, style: roles.hovered(roles[.primary]))
        canvas.put(
          title.label, column: start + 1, row: titleRow,
          style: roles.hovered(roles[.primary], isLabel: true))
        continue
      }
      let fill: Style
      let label: Style
      if variant == .pill || looks.menubarOpenTitle == .faintAccent {
        fill = RoleFill.faint(.accent).style(in: roles)
        label = fill.merging(Style(attributes: .bold))
      } else {
        let surface = roles[.surface]
        fill = surface.background == .default ? Style(attributes: .reverse) : surface
        label = roles[.primary].merging(fill).merging(Style(attributes: .bold))
      }
      let capStyle = fill.chipCaps
      canvas.put(
        capStyle == nil ? " " : caps.leading, column: start, row: titleRow,
        style: capStyle ?? Style())
      canvas.put(title.label, column: start + 1, row: titleRow, style: label)
      canvas.put(
        capStyle == nil ? " " : caps.trailing, column: title.columns.upperBound - 1,
        row: titleRow, style: capStyle ?? Style())
    }
  }
}
