import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// What a nav is made of: the values of its props that decide how it draws and what its
/// events do.
struct NavModel: Equatable, Sendable {
  var items: [NavItem]
  var active: String?
  var open: String?
  var variant: NavVariant?
}

extension NavModel {
  /// The menu the nav opens by itself: each group's sub-items, and every item, which a
  /// click on an item or a digit on a group selects.
  var menu: OwnedMenuModel {
    OwnedMenuModel(
      groups: items.filter { !$0.items.isEmpty }
        .map { OwnedMenuModel.Group(id: $0.id, rows: $0.items.map(\.id)) },
      selectable: items.map(\.id),
      open: open, active: active)
  }

  /// The group whose menu is showing in `state`.
  func openItem(_ state: OwnedMenuState) -> NavItem? {
    menu.openGroup(state).flatMap { group in items.first { $0.id == group.id } }
  }

  /// Whether `item` is the active one: it is `active`, or it holds the active sub-item.
  func isActive(_ item: NavItem) -> Bool {
    item.id == active || item.items.contains { $0.id == active }
  }
}

// MARK: - Plan

/// Where a nav puts its items and its open menu, for a width and a charset: the one layout
/// the drawing and the pointer share.
struct NavPlan {
  /// A part of an item's cells.
  struct Part: Equatable {
    enum Kind: Equatable {
      case chevron
      case count
      case gap
      case icon(IconName)
      case label
    }

    var kind: Kind
    var text: String
  }

  /// An item as placed: its place in the nav, its cells and the cells it takes, padding
  /// included.
  struct Entry {
    var index: Int
    var columns: Range<Int>
    var parts: [Part]
    var isActive: Bool
    var isGroupOpen: Bool
  }

  /// What lies at a cell of the nav.
  enum Hit: Equatable {
    /// A group's item.
    case group(String)
    /// An item that is no group.
    case item(String)
    /// The row of the open menu with this id.
    case row(String)
    /// The open menu's ring or a cell inside it that is no row.
    case menu
    /// Nothing a pointer acts on.
    case none
  }

  var variant: NavVariant
  var entries: [Entry] = []
  /// The open group's item, among `entries`.
  var openEntry: Entry?
  /// The open menu's ring, where its top-left cell is.
  var popover: Popover?
  var popoverColumn = 0
  var popoverRow = 0
  /// The row of the links' hairline.
  var hairlineRow: Int?
  var size = TerminalSize(columns: 0, rows: 0)

  init(
    _ nav: NavModel, state: OwnedMenuState, width proposed: Int?, roles: StyleRoles,
    charset: Charset
  ) {
    variant = nav.variant ?? .pills
    let open = nav.openItem(state)
    var placed: [(index: Int, parts: [Part], isActive: Bool, isKept: Bool)] = []
    for (index, item) in nav.items.enumerated() {
      let isOpen = item.id == open?.id
      let parts = Self.parts(of: item, isOpen: isOpen, charset: charset)
      let isActive = nav.isActive(item)
      placed.append((index, parts, isActive, isActive || isOpen))
    }
    func total() -> Int {
      placed.reduce(0) { $0 + Self.width(of: $1.parts) }
    }
    // The active item and the open group stay: an open group dropped would hold the keys
    // with no menu drawn.
    while let proposed, total() > proposed,
      let drop = placed.lastIndex(where: { !$0.isKept })
    {
      placed.remove(at: drop)
    }
    var column = 0
    for entry in placed {
      let width = Self.width(of: entry.parts)
      entries.append(
        Entry(
          index: entry.index, columns: column..<column + width, parts: entry.parts,
          isActive: entry.isActive,
          isGroupOpen: open.map { $0.id == nav.items[entry.index].id } ?? false))
      column += width
    }
    openEntry = entries.first(where: \.isGroupOpen)
    var content = column
    if let open, let openEntry {
      let ring = Self.ring(
        of: open, cursor: nav.menu.activeRow(in: open, state: state), limit: proposed,
        roles: roles, charset: charset)
      popover = ring
      let limit = proposed ?? max(content, openEntry.columns.lowerBound + ring.width)
      popoverColumn = min(openEntry.columns.lowerBound, max(limit - ring.width, 0))
      content = max(content, popoverColumn + ring.width)
    }
    let ringHeight = popover?.height ?? 0
    switch variant {
    case .pills:
      popoverRow = 1
      size = TerminalSize(columns: content, rows: 1 + ringHeight)
    case .links:
      hairlineRow = 1
      popoverRow = 2
      size = TerminalSize(columns: proposed ?? content, rows: 2 + ringHeight)
    }
  }

  /// The cells an item takes in: a blank, its parts, and a blank.
  private static func width(of parts: [Part]) -> Int {
    2 + parts.reduce(0) { $0 + cellWidth(of: $1.text) }
  }

  private static func parts(of item: NavItem, isOpen: Bool, charset: Charset) -> [Part] {
    var parts: [Part] = []
    if let icon = item.icon {
      let glyph = icon.glyph(in: charset)
      if !glyph.isNone {
        parts.append(Part(kind: .icon(icon), text: glyph.text))
        if !glyph.endsInGap {
          parts.append(Part(kind: .gap, text: " "))
        }
      }
    }
    parts.append(Part(kind: .label, text: item.label ?? item.id))
    if !item.items.isEmpty {
      parts.append(Part(kind: .gap, text: " "))
      let chevron = Self.chevron(isOpen: isOpen, charset: charset)
      parts.append(Part(kind: .chevron, text: chevron))
    }
    if let count = item.count {
      parts.append(Part(kind: .gap, text: " "))
      switch count {
      case .number(let number): parts.append(Part(kind: .count, text: "\(number)"))
      case .text(let text): parts.append(Part(kind: .count, text: text))
      }
    }
    return parts
  }

  /// The mark of a group: it points down when its menu is closed and up when it is open.
  private static func chevron(isOpen: Bool, charset: Charset) -> String {
    switch (isOpen, charset == .ascii) {
    case (false, false): "˅"
    case (true, false): "˄"
    case (false, true): "v"
    case (true, true): "^"
    }
  }

  /// The ring of `group`'s sub-items: icon, label, and the detail at the right edge, cut to
  /// what `limit` cells leave.
  private static func ring(
    of group: NavItem, cursor: String?, limit: Int?, roles: StyleRoles, charset: Charset
  ) -> Popover {
    var rows: [PopoverRow] = []
    for subitem in group.items {
      let isCurrent = subitem.id == cursor
      var row = PopoverRow(isCurrent: isCurrent)
      if let icon = subitem.icon {
        let glyph = icon.glyph(in: charset)
        if !glyph.isNone {
          row.left.append(
            PopoverText(glyph.text, isCurrent ? roles[.accent] : roles[icon.defaultRole]))
          if !glyph.endsInGap {
            row.left.append(PopoverText(" ", Style()))
          }
        }
      }
      row.left.append(PopoverText(subitem.label ?? subitem.id, Style()))
      if let detail = subitem.detail {
        let text: String
        switch detail {
        case .number(let number): text = "\(number)"
        case .text(let string): text = string
        }
        row.right = [PopoverText(text, roles[.secondary])]
      }
      rows.append(row)
    }
    let natural = Popover.naturalInnerWidth(of: rows)
    guard let limit, limit - 2 < natural else {
      return Popover(rows: rows, innerWidth: natural)
    }
    let inner = max(limit - 2, 0)
    let left = rows.map(\.leftWidth).max() ?? 0
    let room = inner - Popover.gutter - left - 2 - 1
    for index in rows.indices where !rows[index].right.isEmpty {
      guard room > 0, let detail = rows[index].right.first else {
        rows[index].right = []
        continue
      }
      rows[index].right = [
        PopoverText(
          CellText.cut(detail.text, to: room, mark: charset.cutMark), detail.style)
      ]
    }
    return Popover(rows: rows, innerWidth: inner)
  }
}

extension OwnedMenuModel {
  /// The id of the row the cursor is on in `group`, by `state`.
  func activeRow(in group: NavItem, state: OwnedMenuState) -> String? {
    guard let owned = groups.first(where: { $0.id == group.id }),
      let index = cursorIndex(in: owned, state: state)
    else {
      return nil
    }
    return owned.rows[index]
  }
}

// MARK: - Hits

extension NavPlan {
  /// What lies at `column`, `row` of the nav.
  func hit(column: Int, row: Int, nav: NavModel) -> Hit {
    if row == 0,
      let entry = entries.first(where: { $0.columns.contains(column) })
    {
      let item = nav.items[entry.index]
      return item.items.isEmpty ? .item(item.id) : .group(item.id)
    }
    guard let popover, let open = openEntry else {
      return .none
    }
    let line = row - popoverRow - 1
    guard popover.rows.indices.contains(line),
      (popoverColumn + 1..<popoverColumn + 1 + popover.innerWidth).contains(column)
    else {
      return popover.covers(column: column, row: row, origin: (popoverColumn, popoverRow))
        ? .menu : .none
    }
    return .row(nav.items[open.index].items[line].id)
  }
}

// MARK: - Cells

extension NavPlan {
  /// The canvas of the plan: the items, the hairline, and the open menu.
  func canvas(roles: StyleRoles, charset: Charset, looks: KindLooks) -> CellCanvas {
    var canvas = CellCanvas(columns: size.columns, rows: size.rows)
    if variant == .links, let hairlineRow {
      let border = roles[.border]
      canvas.put(
        String(
          repeating: GlyphMark.hairline.glyph(in: charset).text, count: size.columns),
        column: 0, row: hairlineRow, style: border)
      if let active = entries.first(where: \.isActive) {
        canvas.put(
          String(
            repeating: BarGlyph.fillSmall.glyph(in: charset).text,
            count: active.columns.count),
          column: active.columns.lowerBound, row: hairlineRow, style: roles[.accent])
      }
    }
    for entry in entries {
      switch variant {
      case .pills:
        drawPill(entry, in: &canvas, roles: roles, charset: charset, looks: looks)
      case .links: drawLink(entry, in: &canvas, roles: roles)
      }
    }
    if let popover {
      popover.draw(
        in: &canvas, column: popoverColumn, row: popoverRow, roles: roles,
        charset: charset)
    }
    return canvas
  }

  private func drawPill(
    _ entry: Entry, in canvas: inout CellCanvas, roles: StyleRoles, charset: Charset,
    looks: KindLooks
  ) {
    let start = entry.columns.lowerBound
    if entry.isActive {
      let fill: Style
      switch looks.navActivePill {
      case .solidAccent:
        fill = RoleFill.solid(.accent).style(in: roles)
      case .neutralRaised:
        fill = roles[.primary].merging(roles[.hover]).merging(Style(attributes: .bold))
      }
      let caps = CapShape.squared.caps(in: charset)
      let capStyle = fill.chipCaps
      canvas.put(
        capStyle == nil ? " " : caps.leading, column: start, row: 0,
        style: capStyle ?? fill)
      var column = start + 1
      for part in entry.parts {
        canvas.put(part.text, column: column, row: 0, style: fill)
        column += cellWidth(of: part.text)
      }
      canvas.put(
        capStyle == nil ? " " : caps.trailing, column: column, row: 0,
        style: capStyle ?? fill)
      return
    }
    let well = roles[.primary].merging(roles[.surface])
    canvas.put(" ", column: start, row: 0, style: well)
    var column = start + 1
    for part in entry.parts {
      let style: Style
      switch part.kind {
      case .icon(let icon): style = roles[icon.defaultRole].merging(roles[.surface])
      case .count: style = roles[.secondary].merging(roles[.surface])
      case .chevron, .gap, .label: style = well
      }
      canvas.put(part.text, column: column, row: 0, style: style)
      column += cellWidth(of: part.text)
    }
    canvas.put(" ", column: column, row: 0, style: well)
  }

  private func drawLink(_ entry: Entry, in canvas: inout CellCanvas, roles: StyleRoles) {
    var column = entry.columns.lowerBound + 1
    let strong = roles[.primary].merging(Style(attributes: .bold))
    for part in entry.parts {
      let style: Style
      switch part.kind {
      case .icon(let icon): style = roles[icon.defaultRole]
      case .count, .chevron: style = roles[.secondary]
      case .gap, .label: style = entry.isActive ? strong : Style()
      }
      canvas.put(part.text, column: column, row: 0, style: style)
      column += cellWidth(of: part.text)
    }
  }
}
