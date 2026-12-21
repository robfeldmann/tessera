import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// How a ``Tabs`` strip marks its active tab.
@_spi(Looks) public enum TabsMarkLook: KindLook {
  /// A heavy line under the active tab, on the strip's hairline, as the design page draws.
  case hairline
  /// A solid chip behind the active label, which takes no second row.
  case solidChip
}

/// A row of tabs, one of them active (`tabs`). Picking a tab names it; the program makes
/// it active.
///
/// Each tab is its label with one blank cell on each side, and the tabs abut. An
/// `underline` strip is two rows: the labels, then a hairline across the full width that
/// turns heavy under the active tab. A `segmented` strip is one row, as wide as its
/// segments, on a well, with the selected segment solid between caps.
///
/// The strip keeps one row of tabs. When they do not all fit, it ends in a `More N ˅` tab,
/// `N` the count of the tabs it holds: the longest run from the first tab that fits with
/// it shows, the active tab always among them in the last place before `More` when the
/// run leaves it out. A press on `More` opens a menu of the tabs it holds, in their order,
/// under the strip; the strip grows by the menu while it is open, so put it in a `ZStack`
/// over the content to draw the menu over what is below.
///
/// A strip takes no focus. An `underline` strip declares `[` and `]`, which pick the
/// previous and the next tab, wrapping at the ends, whether the tab shows or `More` holds
/// it; a `segmented` strip declares no key, for a filter's keys are the program's. `More`
/// opens by the pointer only, as a tab is clicked; while its menu is open it takes every
/// key, as a nav group's menu does: ↑ and ↓ move its cursor, Enter picks the row, and Esc
/// closes it. A click on a tab, the active one included, or on a row of the menu reports
/// `select` with the tab's id to the action of ``onSelect(_:)`` and closes the menu, and a
/// click on the hairline reports nothing. The strip changes when the program sets
/// `selection`.
@_spi(Kinds) public struct Tabs: InteractiveKind, StatefulView {
  package static var role: String { "tabs" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("selection", \.selection),
      KindProp("variant", \.variant),
    ]
  }

  /// The tabs, in order.
  public var items: [TabsItem]
  /// The id of the active tab.
  public var selection: String?
  /// The tabs' look.
  public var variant: TabsVariant?

  private var selectAction: ((String) -> Void)?

  /// What the strip keeps for itself: the tabs an open `More` holds and its cursor; the
  /// graph holds it per node.
  package var viewState = OwnedMenuState()

  /// Whether the `More` menu is open, which takes every key until it closes.
  package var capturesKeys: Bool {
    menu.openGroup(viewState) != nil
  }

  /// Presses and, while the `More` menu is open, the pointer's moves and the presses
  /// outside.
  package var pointerEvents: PointerInterest {
    menu.openGroup(viewState) == nil
      ? .presses : [.presses, .motion, .outsidePresses]
  }

  /// The keys of the open `More` menu; else `[` and `]` while the program reads the pick
  /// with ``onSelect(_:)``, and none on a segmented strip or one with no tabs.
  package var keyBindings: [KeyDeclaration] {
    if let open = menu.openGroup(viewState) {
      return menu.keys(of: open, state: viewState)
    }
    guard variant != .segmented, !items.isEmpty, selectAction != nil else {
      return []
    }
    return [
      KeyDeclaration(
        KeyPattern(.character("[")), label: "view", event: select(offset: -1),
        priority: 4),
      KeyDeclaration(
        KeyPattern(.character("]")), label: "view", event: select(offset: 1),
        priority: 4),
    ]
  }

  package var stateDescription: [String: DescriptionValue] {
    guard let group = menu.openGroup(viewState) else {
      return [:]
    }
    var described: [String: DescriptionValue] = [
      "more": .list(group.rows.map(DescriptionValue.string))
    ]
    if let row = menu.activeRow(viewState) {
      described["cursor"] = .string(row)
    }
    return described
  }

  public var body: some View {
    TabsLeaf(
      items: items, selection: selection, isSegmented: variant == .segmented,
      more: menu.openGroup(viewState)?.rows ?? [], cursor: menu.activeRow(viewState))
  }

  /// The menu the strip opens by itself: `More`'s, which may hold every tab but the
  /// active one; every tab is picked without a menu.
  private var menu: OwnedMenuModel {
    OwnedMenuModel(
      groups: [], selectable: items.map(\.id),
      moreable: items.map(\.id).filter { $0 != selection }, open: nil, active: selection)
  }

  /// The tabs `items` in order, the one whose id is `selection` active.
  public init(_ items: [TabsItem], selection: String?) {
    self.items = items
    self.selection = selection
  }

  /// These tabs' look.
  public func variant(_ variant: TabsVariant) -> Self {
    setting(\.variant, variant)
  }

  /// These tabs doing `action` with the id of the tab a key or a click picks.
  public func onSelect(_ action: @escaping (String) -> Void) -> Self {
    var tabs = self
    tabs.selectAction = action
    return tabs
  }

  /// The `select` of the tab `offset` places from the active one, wrapping at the ends;
  /// with no active tab, the first for a step forward and the last for a step back.
  private func select(offset: Int) -> DescribedEvent {
    let current = selection.flatMap { id in items.firstIndex { $0.id == id } }
    let index =
      current.map { ($0 + offset + items.count) % items.count }
      ?? (offset > 0 ? 0 : items.count - 1)
    return OwnedMenuEvent.select(items[index].id).described
  }

  /// The strip's plan at `width` cells with `looks`, as `state` has it.
  fileprivate func plan(
    width: Int?, state: OwnedMenuState, roles: StyleRoles, charset: Charset,
    looks: KindLooks
  ) -> TabsPlan {
    TabsPlan(
      items: items, selection: selection, more: menu.openGroup(state)?.rows ?? [],
      cursor: menu.activeRow(state), width: width,
      stripRows: variant == .segmented || looks.tabsMark == .solidChip ? 1 : 2,
      roles: roles, charset: charset)
  }
}

extension Tabs {
  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let plan = plan(
      width: size.columns, state: viewState, roles: StyleRoles(), charset: charset,
      looks: KindLooks())
    var parts = plan.placements.compactMap { placed -> DescribedPart? in
      guard
        let rect = StripMore.shownRect(
          column: placed.column, width: placed.width, within: size.columns)
      else {
        return nil
      }
      guard let index = placed.index else {
        return DescribedPart(
          role: "tab", label: StripMore.label, rect: rect,
          props: [
            "count": .integer(plan.hidden.count), "more": .bool(true),
            "open": .bool(!plan.menuRows.isEmpty),
          ])
      }
      let item = items[index]
      return DescribedPart(
        role: "tab", label: item.label.labelText ?? item.id, rect: rect,
        props: ["id": .string(item.id), "active": .bool(item.id == selection)])
    }
    if let popover = plan.popover {
      for (line, row) in plan.menuRows.enumerated()
      where popover.rows.indices.contains(line) {
        parts.append(
          DescribedPart(
            role: "tab", label: row.label.map(\.text).joined(),
            rect: Rect(
              column: plan.popoverColumn + 1, row: plan.popoverRow + 1 + line,
              columns: popover.innerWidth, rows: 1),
            props: ["id": .string(row.id), "active": .bool(row.id == selection)]))
      }
    }
    return parts
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let state = viewState
    let plan = plan(
      width: pointer.size.columns, state: state, roles: StyleRoles(),
      charset: pointer.charset, looks: pointer.environment.kindLooks)
    let hit =
      pointer.isInside
      ? plan.hit(column: pointer.position.column, row: pointer.position.row, items: items)
      : .none
    let isOpen = menu.openGroup(state) != nil
    let event: OwnedMenuEvent?
    switch (pointer.kind, hit) {
    case (.press(.left), .tab(let id)), (.press(.left), .row(let id)):
      event = .select(id)
    case (.press(.left), .more):
      event =
        isOpen
        ? .more(open: false, rows: [])
        : .more(open: true, rows: plan.hidden.map { items[$0].id })
    case (.move, .row(let id)):
      event = .point(id)
    case (.press(.left), .menu):
      event = .consume
    case (.press(.left), .none) where isOpen:
      event = .more(open: false, rows: [])
    default:
      event = nil
    }
    return event?.described
  }

  package func reconcile(_ state: inout OwnedMenuState, isFocused: Bool) {
    state = menu.reconciled(state)
  }

  package func receive(
    _ event: DescribedEvent, state: inout OwnedMenuState
  ) -> EventDisposition {
    guard let event = OwnedMenuEvent(event) else {
      return .ignored
    }
    let outcome = menu.applying(event, to: state)
    guard outcome.isHandled else {
      return .ignored
    }
    state = outcome.state
    if let id = outcome.selected {
      selectAction?(id)
    }
    return .handled
  }
}

/// Where a strip puts its tabs.
package enum TabsStrip {
  /// A tab as placed: its index among the items, `nil` for `More`, its first column and
  /// its width; a tab cut where `More` starts has the width before it.
  package struct Placement: Equatable {
    package var index: Int?
    package var column: Int
    package var width: Int
  }

  /// The cells of each tab: its label as it draws in `charset` and a blank cell on each
  /// side.
  package static func widths(of items: [TabsItem], charset: Charset) -> [Int] {
    items.map { cellWidth(of: drawnLabel($0, in: charset).map(\.content).joined()) + 2 }
  }

  /// The spans of `item`'s label as the strip draws them in `charset`.
  fileprivate static func drawnLabel(_ item: TabsItem, in charset: Charset) -> [TextSpan]
  {
    item.label.runs.drawnAsText(in: charset)
  }
}

/// A strip of tabs laid out at a width: the tabs that show and `More`, abutting from the
/// first column, the tabs `More` holds, and its open menu hung under it.
private struct TabsPlan {
  /// What lies under a cell of the strip.
  enum Hit: Equatable {
    case tab(String)
    case more
    /// The row of the open menu with this id.
    case row(String)
    /// The open menu, off its rows.
    case menu
    case none
  }

  var placements: [TabsStrip.Placement] = []
  /// The indices of the tabs `More` holds, in order; empty when every tab shows.
  var hidden: [Int] = []
  /// The text of `More`: its label, count and chevron.
  var moreText = ""
  /// The rows of the open `More` menu, in order.
  var menuRows: [StripMenuRow] = []
  var popover: Popover?
  var popoverColumn = 0
  var popoverRow: Int
  /// The cells the tabs and `More` take.
  var content = 0

  /// The cells the open menu adds below the strip.
  var menuRowsHeight: Int {
    popover?.height ?? 0
  }

  /// The columns the strip and its open menu need.
  var columns: Int {
    max(content, popover.map { popoverColumn + $0.width } ?? 0)
  }

  /// The plan of `items` in `width` cells, `nil` for as many as they take, with `More`
  /// open on the tabs whose ids are `more`, the one whose id is `cursor` current.
  init(
    items: [TabsItem], selection: String?, more: [String], cursor: String?, width: Int?,
    stripRows: Int, roles: StyleRoles, charset: Charset
  ) {
    popoverRow = stripRows
    let widths = TabsStrip.widths(of: items, charset: charset)
    let fit: StripFit
    if more.isEmpty {
      let active = items.indices.filter { items[$0].id == selection }
      fit = StripFit.fitting(
        widths: widths, kept: active, within: width, moreWidth: StripMore.width(count:))
    } else {
      // An open `More` keeps the tabs it opened on, so its menu stays what the person
      // pressed whatever the width does until it closes.
      let held = more.compactMap { id in items.firstIndex { $0.id == id } }
      fit = StripFit(shown: items.indices.filter { !held.contains($0) }, hidden: held)
    }
    hidden = fit.hidden
    let columns = fit.columns(
      widths: widths, moreWidth: StripMore.width(count: hidden.count),
      within: width ?? .max)
    for (index, columns) in zip(fit.shown, columns) {
      placements.append(
        TabsStrip.Placement(
          index: index, column: columns.lowerBound, width: columns.count))
    }
    content = columns.last?.upperBound ?? 0
    guard !hidden.isEmpty, let moreColumns = columns.last else {
      return
    }
    let chevron = StripMore.chevron(isOpen: !more.isEmpty, charset: charset)
    moreText = "\(StripMore.label) \(hidden.count) \(chevron)"
    let moreColumn = moreColumns.lowerBound
    placements.append(
      TabsStrip.Placement(index: nil, column: moreColumn, width: moreColumns.count))
    guard !more.isEmpty else {
      return
    }
    menuRows = hidden.map { index in
      StripMenuRow(
        id: items[index].id, icon: nil,
        label: TabsStrip.drawnLabel(items[index], in: charset).map { run in
          PopoverText(run.content, run.resolvedStyle(in: roles))
        },
        detail: nil)
    }
    let ring = Popover.stripMenu(
      menuRows, cursor: cursor, limit: width, roles: roles, charset: charset)
    popover = ring
    popoverColumn = ring.column(under: moreColumn, limit: width)
  }

  /// What lies under `column`, `row`.
  func hit(column: Int, row: Int, items: [TabsItem]) -> Hit {
    if row == 0,
      let placed = placements.first(where: {
        ($0.column..<($0.column + $0.width)).contains(column)
      })
    {
      return placed.index.map { .tab(items[$0].id) } ?? .more
    }
    guard let popover else {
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

/// The strip drawn by ``Tabs``.
private struct TabsLeaf: Equatable, LeafView {
  var items: [TabsItem]
  var selection: String?
  var isSegmented: Bool
  /// The ids of the tabs the open `More` menu holds, empty while it is closed.
  var more: [String]
  var cursor: String?

  private func rows(in environment: EnvironmentValues) -> Int {
    isSegmented || environment.kindLooks.tabsMark == .solidChip ? 1 : 2
  }

  private func plan(_ width: Int?, _ environment: EnvironmentValues) -> TabsPlan {
    TabsPlan(
      items: items, selection: selection, more: more, cursor: cursor, width: width,
      stripRows: rows(in: environment), roles: environment.styleRoles,
      charset: environment.charset)
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let plan = plan(proposal.width, environment)
    let natural = TabsStrip.widths(of: items, charset: environment.charset).reduce(0, +)
    var width: Int
    if isSegmented {
      width = min(natural, proposal.width ?? natural)
    } else {
      width = proposal.width ?? natural
    }
    width = min(max(width, plan.columns), proposal.width ?? .max)
    return TerminalSize(columns: width, rows: rows(in: environment) + plan.menuRowsHeight)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let plan = plan(columns, environment)
    if isSegmented {
      drawSegments(plan, in: &region, environment: environment)
    } else {
      drawTabs(plan, columns: columns, in: &region, environment: environment)
    }
    if let popover = plan.popover {
      var canvas = CellCanvas(columns: columns, rows: region.bounds.size.rows)
      popover.draw(
        in: &canvas, column: plan.popoverColumn, row: plan.popoverRow,
        roles: environment.styleRoles, charset: environment.charset)
      canvas.render(in: &region, base: environment.defaultStyle)
    }
  }

  /// The label of the tab at `index` written from `column`, each run over `base`, or over
  /// `quiet`, which leaves out the label's weight, when the run styles itself, as a muted
  /// count does.
  private func writeLabel(
    _ index: Int, at column: Int, base: Style, quiet: Style? = nil, flat: Bool,
    roles: StyleRoles, charset: Charset, in region: inout RenderRegion
  ) {
    var column = column
    for run in TabsStrip.drawnLabel(items[index], in: charset) {
      let own = run.resolvedStyle(in: roles)
      let style = flat ? base : (own == Style() ? base : (quiet ?? base).merging(own))
      region.write(
        run.content, at: TerminalPosition(column: column, row: 0), style: style)
      column += cellWidth(of: run.content)
    }
  }

  private func drawTabs(
    _ plan: TabsPlan, columns: Int, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let isChip = environment.kindLooks.tabsMark == .solidChip
    let isASCII = environment.charset == .ascii
    let bold = Style(attributes: .bold)
    let chip = RoleFill.solid(.accent).style(in: roles)
    for placed in plan.placements {
      guard let index = placed.index else {
        // `More` drawn over the end of a tab cut where it starts.
        region.write(
          String(repeating: " ", count: placed.width),
          at: TerminalPosition(column: placed.column, row: 0), style: Style())
        region.write(
          plan.moreText, at: TerminalPosition(column: placed.column + 1, row: 0),
          style: roles[.secondary])
        continue
      }
      let isActive = items[index].id == selection
      if isActive && isChip {
        region.write(
          String(repeating: " ", count: placed.width),
          at: TerminalPosition(column: placed.column, row: 0), style: chip)
        writeLabel(
          index, at: placed.column + 1, base: chip, flat: true, roles: roles,
          charset: environment.charset, in: &region)
      } else {
        let base = isActive ? roles[.primary].merging(bold) : roles[.secondary]
        writeLabel(
          index, at: placed.column + 1, base: base,
          quiet: isActive ? roles[.primary] : nil, flat: false, roles: roles,
          charset: environment.charset, in: &region)
      }
    }
    guard !isChip else {
      return
    }
    region.write(
      String(repeating: isASCII ? "-" : "─", count: columns),
      at: TerminalPosition(column: 0, row: 1), style: roles[.border])
    if let active = plan.placements.first(where: { placed in
      placed.index.map { items[$0].id == selection } ?? false
    }) {
      region.write(
        String(repeating: isASCII ? "=" : "━", count: active.width),
        at: TerminalPosition(column: active.column, row: 1), style: roles[.accent])
    }
  }

  private func drawSegments(
    _ plan: TabsPlan, in region: inout RenderRegion, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let caps = CapShape.squared.caps(in: environment.charset)
    let well = roles[.secondary].merging(roles[.surface])
    let solid = RoleFill.solid(.accent).style(in: roles)
    for placed in plan.placements {
      let position = TerminalPosition(column: placed.column, row: 0)
      guard let index = placed.index else {
        region.write(
          String(repeating: " ", count: placed.width), at: position, style: well)
        region.write(
          plan.moreText, at: TerminalPosition(column: placed.column + 1, row: 0),
          style: well)
        continue
      }
      guard items[index].id == selection else {
        region.write(
          String(repeating: " ", count: placed.width), at: position, style: well)
        writeLabel(
          index, at: placed.column + 1, base: well, flat: false, roles: roles,
          charset: environment.charset, in: &region)
        continue
      }
      let capStyle = caps.inFill ? solid.chipCaps : roles[.accent]
      region.write(
        String(repeating: " ", count: placed.width), at: position, style: solid)
      region.write(
        capText(caps.leading, style: capStyle).content, at: position,
        style: capStyle ?? solid)
      if placed.width > 1 {
        region.write(
          capText(caps.trailing, style: capStyle).content,
          at: TerminalPosition(column: placed.column + placed.width - 1, row: 0),
          style: capStyle ?? solid)
      }
      writeLabel(
        index, at: placed.column + 1, base: solid, flat: true, roles: roles,
        charset: environment.charset, in: &region)
    }
  }
}
