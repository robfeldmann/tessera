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
  /// The menu the nav opens by itself: each group's sub-items, every item, which a click
  /// on an item or a digit on a group selects, and the items `More` may hold, every one
  /// but the active one.
  var menu: OwnedMenuModel {
    OwnedMenuModel(
      groups: items.filter { !$0.items.isEmpty }
        .map { OwnedMenuModel.Group(id: $0.id, rows: $0.items.map(\.id)) },
      selectable: items.map(\.id),
      moreable: items.filter { !isActive($0) }.map(\.id),
      open: open, active: active)
  }

  /// The group whose menu is showing in `state`, `nil` while none is or `More`'s is.
  func openItem(_ state: OwnedMenuState) -> NavItem? {
    guard let group = menu.openGroup(state), !group.isMore else {
      return nil
    }
    return items.first { $0.id == group.id }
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

  /// An item as placed: its place in the nav, `nil` for `More`, its cells and the cells it
  /// takes, padding included; an item cut where `More` starts takes only the cells before
  /// it, and draws from its first.
  struct Entry {
    var index: Int?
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
    /// The `More` item.
    case more
    /// The row of the open menu with this id.
    case row(String)
    /// The open menu's ring or a cell inside it that is no row.
    case menu
    /// Nothing a pointer acts on.
    case none
  }

  var variant: NavVariant
  var entries: [Entry] = []
  /// The indices of the items `More` holds, in order; empty when every item shows.
  var hidden: [Int] = []
  /// The open group's item or `More`, among `entries`.
  var openEntry: Entry?
  /// The rows of the open menu, in order.
  var menuRows: [NavMenuRow] = []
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
    let menu = nav.menu
    let openGroup = menu.openGroup(state)
    let open = nav.openItem(state)
    let isMoreOpen = openGroup?.isMore == true
    let parts = nav.items.map { item in
      Self.parts(of: item, isOpen: item.id == open?.id, charset: charset)
    }
    let fit: NavFit
    if let openGroup, openGroup.isMore {
      // An open `More` keeps the items it opened on, so its menu and its keys stay what
      // the person pressed whatever the width does until it closes.
      let held = openGroup.rows.compactMap { id in nav.items.firstIndex { $0.id == id } }
      fit = NavFit(
        shown: nav.items.indices.filter { !held.contains($0) }, hidden: held)
    } else {
      // The active item and the open group show: an open group in `More` would hold the
      // keys with no menu drawn.
      fit = NavFit.fitting(
        widths: parts.map(Self.width(of:)),
        kept: nav.items.indices.filter { index in
          nav.isActive(nav.items[index]) || nav.items[index].id == open?.id
        },
        within: proposed, moreWidth: NavMore.width(count:))
    }
    hidden = fit.hidden
    let moreParts = Self.moreParts(
      count: hidden.count, isOpen: isMoreOpen, charset: charset)
    let columns = fit.columns(
      widths: parts.map(Self.width(of:)), moreWidth: Self.width(of: moreParts),
      within: proposed ?? .max)
    for (index, columns) in zip(fit.shown, columns) {
      entries.append(
        Entry(
          index: index, columns: columns, parts: parts[index],
          isActive: nav.isActive(nav.items[index]),
          isGroupOpen: nav.items[index].id == open?.id))
    }
    if !hidden.isEmpty, let columns = columns.last {
      entries.append(
        Entry(
          index: nil, columns: columns, parts: moreParts, isActive: false,
          isGroupOpen: isMoreOpen))
    }
    openEntry = entries.first(where: \.isGroupOpen)
    var content = columns.last?.upperBound ?? 0
    if let openEntry {
      if isMoreOpen {
        menuRows = hidden.map { index in
          let item = nav.items[index]
          return NavMenuRow(
            id: item.id, icon: item.icon,
            label: item.label ?? item.id,
            detail: item.count?.drawnText)
        }
      } else if let open {
        menuRows = open.items.map { sub in
          NavMenuRow(
            id: sub.id, icon: sub.icon,
            label: sub.label ?? sub.id,
            detail: sub.detail?.drawnText)
        }
      }
      let ring = Popover.navMenu(
        menuRows, cursor: menu.activeRow(state), limit: proposed, roles: roles,
        charset: charset)
      popover = ring
      popoverColumn = ring.column(under: openEntry.columns.lowerBound, limit: proposed)
      content = max(content, popoverColumn + ring.width)
    }
    let ringHeight = popover?.height ?? 0
    switch variant {
    case .pills:
      popoverRow = 1
      size = TerminalSize(
        columns: min(content, proposed ?? content), rows: 1 + ringHeight)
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
      let chevron = NavMore.chevron(isOpen: isOpen, charset: charset)
      parts.append(Part(kind: .chevron, text: chevron))
    }
    if let count = item.count {
      parts.append(Part(kind: .gap, text: " "))
      parts.append(Part(kind: .count, text: count.drawnText))
    }
    return parts
  }

  /// The parts of `More` holding `count` items: its label, the count, and its chevron.
  private static func moreParts(count: Int, isOpen: Bool, charset: Charset) -> [Part] {
    [
      Part(kind: .label, text: NavMore.label),
      Part(kind: .gap, text: " "),
      Part(kind: .count, text: String(count)),
      Part(kind: .gap, text: " "),
      Part(kind: .chevron, text: NavMore.chevron(isOpen: isOpen, charset: charset)),
    ]
  }
}

extension OwnedMenuModel {
  /// The id of the row the cursor is on in the open group, by `state`.
  func activeRow(_ state: OwnedMenuState) -> String? {
    guard let group = openGroup(state), let index = cursorIndex(in: group, state: state)
    else {
      return nil
    }
    return group.rows[index]
  }
}

// MARK: - Hits

extension NavPlan {
  /// What lies at `column`, `row` of the nav.
  func hit(column: Int, row: Int, nav: NavModel) -> Hit {
    if row == 0,
      let entry = entries.first(where: { $0.columns.contains(column) })
    {
      guard let index = entry.index else {
        return .more
      }
      let item = nav.items[index]
      return item.items.isEmpty ? .item(item.id) : .group(item.id)
    }
    guard let popover, openEntry != nil else {
      return .none
    }
    let line = row - popoverRow - 1
    guard popover.rows.indices.contains(line),
      (popoverColumn + 1..<popoverColumn + 1 + popover.innerWidth).contains(column)
    else {
      return popover.covers(column: column, row: row, origin: (popoverColumn, popoverRow))
        ? .menu : .none
    }
    return .row(menuRows[line].id)
  }
}

// MARK: - Cells

extension NavPlan {
  /// The canvas of the plan: the items, the hairline, and the open menu. `hovered` holds
  /// the index of the entry the pointer rests on, `nil` inside it for `More`.
  func canvas(
    hovered: Int??, roles: StyleRoles, charset: Charset, looks: KindLooks
  ) -> CellCanvas {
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
      let isHovered = hovered.map { $0 == entry.index } ?? false
      switch variant {
      case .pills:
        drawPill(
          entry, isHovered: isHovered, in: &canvas, roles: roles, charset: charset,
          looks: looks)
      case .links: drawLink(entry, isHovered: isHovered, in: &canvas, roles: roles)
      }
    }
    if let popover {
      popover.draw(
        in: &canvas, column: popoverColumn, row: popoverRow, roles: roles,
        charset: charset)
    }
    return canvas
  }

  /// The pill of `entry`. The active one keeps its fill under the pointer, as a selected
  /// row does.
  private func drawPill(
    _ entry: Entry, isHovered: Bool, in canvas: inout CellCanvas, roles: StyleRoles,
    charset: Charset, looks: KindLooks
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
    let blank = isHovered ? roles.hovered(well) : well
    canvas.put(" ", column: start, row: 0, style: blank)
    var column = start + 1
    for part in entry.parts {
      let style: Style
      switch part.kind {
      case .icon(let icon): style = roles[icon.defaultRole].merging(roles[.surface])
      case .count: style = roles[.secondary].merging(roles[.surface])
      case .chevron, .gap, .label: style = well
      }
      canvas.put(
        part.text, column: column, row: 0,
        style: isHovered ? roles.hovered(style, isLabel: part.kind == .label) : style)
      column += cellWidth(of: part.text)
    }
    canvas.put(" ", column: column, row: 0, style: blank)
  }

  private func drawLink(
    _ entry: Entry, isHovered: Bool, in canvas: inout CellCanvas, roles: StyleRoles
  ) {
    if isHovered {
      canvas.blank(entry.columns, row: 0, style: roles.hovered(Style()))
    } else if entry.index == nil {
      // `More` drawn over the end of an item cut where it starts.
      canvas.blank(entry.columns, row: 0, style: Style())
    }
    var column = entry.columns.lowerBound + 1
    let strong = roles[.primary].merging(Style(attributes: .bold))
    for part in entry.parts {
      let style: Style
      switch part.kind {
      case .icon(let icon): style = roles[icon.defaultRole]
      case .count, .chevron: style = roles[.secondary]
      case .gap, .label: style = entry.isActive ? strong : Style()
      }
      canvas.put(
        part.text, column: column, row: 0,
        style: isHovered ? roles.hovered(style, isLabel: part.kind == .label) : style)
      column += cellWidth(of: part.text)
    }
  }
}
