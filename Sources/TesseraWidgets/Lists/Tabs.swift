@_spi(Kinds) import TesseraCore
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
/// Each tab is its label with one blank cell on each side, and the tabs abut.
/// ``TesseraCore/View/tabsStyle(_:)`` sets the look. An underlined strip is two rows: the
/// labels, then a hairline across the full width that turns heavy under the active tab. A
/// segmented strip is one row, as wide as its segments, on a well, with the selected
/// segment solid between caps.
///
/// The strip keeps one row of tabs. When they do not all fit, it slides along with the
/// active tab: it shows neighbouring tabs in their order, the active one always among them,
/// with `‹` before them when tabs are cut there and `›` after them when tabs are cut there.
///
/// A strip takes no focus. An underlined strip declares `[` and `]`, which pick the
/// previous and the next tab, wrapping at the ends, whether the tab shows or is cut; a
/// segmented strip declares no key, for a filter's keys are the program's. A click on a
/// tab, the active one included, reports `select` with the tab's id to the action of
/// ``onSelect(_:)``, a click on a chevron reports it with the id of the nearest tab cut on
/// its side, and a click on the hairline reports nothing. The strip changes when the
/// program sets `selection`.
@_spi(Kinds) public struct Tabs: InteractiveKind, StyledView {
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

  private var style = TabsStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()
  private var selectAction: ((String) -> Void)?

  /// The look the strip is sent as, `nil` for the default one.
  package var variant: TabsVariant? {
    switch style.look {
    case .automatic: nil
    case .segmented: .segmented
    case .underline: .underline
    }
  }

  package var pointerEvents: PointerInterest {
    [.hover, .presses]
  }

  /// `[` and `]` while the program reads the pick with ``onSelect(_:)``, and none on a
  /// segmented strip or one with no tabs.
  package var keyBindings: [KeyDeclaration] {
    guard style != .segmented, !items.isEmpty, selectAction != nil else {
      return []
    }
    return [
      KeyDeclaration(
        KeyPattern(.character("[")), label: wording.legend.switchView,
        event: select(offset: -1),
        priority: 4),
      KeyDeclaration(
        KeyPattern(.character("]")), label: wording.legend.switchView,
        event: select(offset: 1),
        priority: 4),
    ]
  }

  public var body: some View {
    TabsLeaf(items: items, selection: selection, isSegmented: style == .segmented)
  }

  /// The tabs `items` in order, the one whose id is `selection` active.
  public init(_ items: [TabsItem], selection: String?) {
    self.items = items
    self.selection = selection
  }

  /// These tabs doing `action` with the id of the tab a key or a click picks.
  public func onSelect(_ action: @escaping (String) -> Void) -> Self {
    var tabs = self
    tabs.selectAction = action
    return tabs
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.tabsStyle
    wording = environment.wording
  }

  /// The `select` of the tab `offset` places from the active one, wrapping at the ends;
  /// with no active tab, the first for a step forward and the last for a step back.
  private func select(offset: Int) -> DescribedEvent {
    let current = selection.flatMap { id in items.firstIndex { $0.id == id } }
    let index =
      current.map { ($0 + offset + items.count) % items.count }
      ?? (offset > 0 ? 0 : items.count - 1)
    return select(items[index])
  }

  private func select(_ item: TabsItem) -> DescribedEvent {
    DescribedEvent(name: "select", value: .string(item.id))
  }
}

extension Tabs {
  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    TabsPlan(
      items, selection: selection, width: size.columns, charset: charset,
      wording: wording
    )
    .placements.map { placed in
      let item = items[placed.index]
      let rect = Rect(
        column: placed.columns.lowerBound, row: 0, columns: placed.columns.count,
        rows: 1)
      switch placed.part {
      case .next, .previous:
        return DescribedPart(
          role: "tabArrow",
          label: placed.part == .next ? wording.tabs.next : wording.tabs.previous,
          rect: rect, props: ["id": .string(item.id)])
      case .tab:
        return DescribedPart(
          role: "tab", label: item.label.labelText ?? item.id, rect: rect,
          props: ["id": .string(item.id), "active": .bool(item.id == selection)])
      }
    }
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard pointer.kind == .press(.left), pointer.position.row == 0 else {
      return nil
    }
    return TabsPlan(
      items, selection: selection, width: pointer.size.columns, charset: pointer.charset,
      wording: wording
    )
    .placements.first { $0.columns.contains(pointer.position.column) }
    .map { select(items[$0.index]) }
  }

  /// The index of the tab under the pointer; a chevron is none.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    guard pointer.position.row == 0 else {
      return nil
    }
    return TabsPlan(
      items, selection: selection, width: pointer.size.columns, charset: pointer.charset,
      wording: wording
    )
    .placements.first {
      $0.part == .tab && $0.columns.contains(pointer.position.column)
    }?.index
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "select", case .string(let id)? = event.value,
      items.contains(where: { $0.id == id })
    else {
      return .ignored
    }
    selectAction?(id)
    return .handled
  }
}

/// Where a strip puts its tabs and its chevrons at a width: the one layout the drawing and
/// the pointer share.
private struct TabsPlan {
  /// What a strip draws at a place in its row.
  enum Part {
    /// The chevron after the tabs, which stands for those cut there.
    case next
    /// The chevron before the tabs, which stands for those cut there.
    case previous
    case tab
  }

  /// A part of the strip on the cells it draws, which are the cells that take its press.
  struct Placement {
    var part: Part
    /// The index of the tab the part draws, or, for a chevron, of the nearest tab cut on
    /// its side: the tab a press on the part picks.
    var index: Int
    var columns: Range<Int>
  }

  /// The cells of a chevron: its glyph at the strip's outer side, and a blank cell.
  private static let chevronWidth = 2

  /// The parts that show, from the first column on, abutting.
  private(set) var placements: [Placement] = []

  /// The plan of `items` in `width` cells.
  init(
    _ items: [TabsItem], selection: String?, width: Int, charset: Charset,
    wording: Wording
  ) {
    guard !items.isEmpty else {
      return
    }
    let widths = Self.widths(of: items, charset: charset, wording: wording)
    let shown = Self.shown(
      widths, active: items.firstIndex { $0.id == selection }, within: width)
    let limit = max(width, 0)
    let isCutBefore = shown.lowerBound > 0
    let isCutAfter = shown.upperBound < items.count
    let chevrons =
      (isCutBefore ? Self.chevronWidth : 0) + (isCutAfter ? Self.chevronWidth : 0)
    // Only a tab that shows alone can be wider than the room, so only it is cut.
    let room = max(limit - chevrons, 0)
    var column = 0
    if isCutBefore {
      place(.previous, shown.lowerBound - 1, width: Self.chevronWidth)
    }
    for index in shown {
      place(.tab, index, width: min(widths[index], room))
    }
    if isCutAfter {
      place(.next, shown.upperBound, width: Self.chevronWidth)
    }

    func place(_ part: Part, _ index: Int, width: Int) {
      let columns = column..<min(column + width, limit)
      if !columns.isEmpty {
        placements.append(Placement(part: part, index: index, columns: columns))
      }
      column = columns.upperBound
    }
  }

  /// The cells of each tab: its label as it draws in `charset` and a blank cell on each
  /// side.
  static func widths(
    of items: [TabsItem], charset: Charset, wording: Wording
  ) -> [Int] {
    items.map {
      cellWidth(of: label(of: $0, in: charset, wording: wording).map(\.content).joined())
        + 2
    }
  }

  /// The spans of `item`'s label as the strip draws them in `charset`.
  static func label(
    of item: TabsItem, in charset: Charset, wording: Wording
  ) -> [TextSpan] {
    item.label.runs.drawnAsText(in: charset, wording: wording)
  }

  /// The tabs, `widths` cells wide, that show in `available` cells: all of them when they
  /// fit; else the longest run from the first tab that holds the active one; else the
  /// longest run that ends at the active one, which may be too wide for the cells when it
  /// is that tab alone. With no active tab the strip shows the run from the first.
  private static func shown(
    _ widths: [Int], active: Int?, within available: Int
  ) -> Range<Int> {
    guard widths.reduce(0, +) > available else {
      return widths.indices
    }
    let active = active ?? 0
    var end = 0
    var used = chevronWidth
    while end < widths.count, used + widths[end] <= available {
      used += widths[end]
      end += 1
    }
    guard end <= active else {
      return 0..<end
    }
    var start = active
    used = chevronWidth + widths[active]
    if active < widths.count - 1 {
      used += chevronWidth
    }
    while start > 0, used + widths[start - 1] <= available {
      start -= 1
      used += widths[start]
    }
    return start..<active + 1
  }
}

/// The strip drawn by ``Tabs``.
private struct TabsLeaf: Equatable, LeafView {
  var items: [TabsItem]
  var selection: String?
  var isSegmented: Bool

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let natural = TabsPlan.widths(
      of: items, charset: environment.charset, wording: environment.wording
    ).reduce(0, +)
    let offered = proposal.width ?? natural
    return TerminalSize(
      columns: isSegmented ? min(natural, offered) : offered,
      rows: isSegmented || environment.kindLooks.tabsMark == .solidChip ? 1 : 2)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let plan = TabsPlan(
      items, selection: selection, width: columns, charset: environment.charset,
      wording: environment.wording)
    if isSegmented {
      drawSegments(plan, in: &region, environment: environment)
    } else {
      drawTabs(plan, columns: columns, in: &region, environment: environment)
    }
  }

  /// The label of the tab `placed` between the tab's blank cells, ending in the cut mark
  /// when they leave it too little room, each run over `base`, or over `quiet`, which
  /// leaves out the label's weight, when the run styles itself, as a muted count does.
  private func writeLabel(
    _ placed: TabsPlan.Placement, base: Style, quiet: Style? = nil, flat: Bool,
    environment: EnvironmentValues, in region: inout RenderRegion
  ) {
    let runs = TabsPlan.label(
      of: items[placed.index], in: environment.charset, wording: environment.wording)
    var room = placed.columns.count - 2
    guard room > 0 else {
      return
    }
    if runs.reduce(0, { $0 + cellWidth(of: $1.content) }) > room {
      // The cut mark's cell.
      room -= 1
    }
    var column = placed.columns.lowerBound + 1
    for run in runs {
      let own = run.resolvedStyle(in: environment.styleRoles)
      let style = flat ? base : (own == Style() ? base : (quiet ?? base).merging(own))
      let width = cellWidth(of: run.content)
      guard width <= room else {
        region.write(
          CellText.cut(run.content, to: room, mark: "") + environment.charset.cutMark,
          at: TerminalPosition(column: column, row: 0), style: style)
        return
      }
      region.write(
        run.content, at: TerminalPosition(column: column, row: 0), style: style)
      column += width
      room -= width
    }
  }

  /// The chevron `placed`, its glyph at the strip's outer side and its blank cell toward
  /// the tabs.
  private func writeChevron(
    _ placed: TabsPlan.Placement, style: Style, charset: Charset,
    in region: inout RenderRegion
  ) {
    let glyphs = charset == .ascii ? ("<", ">") : ("‹", "›")
    region.write(
      placed.part == .next ? " " + glyphs.1 : glyphs.0 + " ",
      at: TerminalPosition(column: placed.columns.lowerBound, row: 0), style: style)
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
    var active: Range<Int>?
    for placed in plan.placements {
      guard placed.part == .tab else {
        writeChevron(
          placed, style: roles[.secondary], charset: environment.charset, in: &region)
        continue
      }
      guard items[placed.index].id == selection else {
        let isHovered = placed.index == environment.hoveredPart
        writeLabel(
          placed, base: roles[isHovered ? .primary : .secondary], flat: false,
          environment: environment, in: &region)
        continue
      }
      active = placed.columns
      if isChip {
        region.write(
          String(repeating: " ", count: placed.columns.count),
          at: TerminalPosition(column: placed.columns.lowerBound, row: 0), style: chip)
        writeLabel(
          placed, base: chip, flat: true, environment: environment, in: &region)
      } else {
        writeLabel(
          placed, base: roles[.primary].merging(bold), quiet: roles[.primary],
          flat: false, environment: environment, in: &region)
      }
    }
    guard !isChip else {
      return
    }
    region.write(
      String(repeating: isASCII ? "-" : "─", count: columns),
      at: TerminalPosition(column: 0, row: 1), style: roles[.border])
    if let active {
      region.write(
        String(repeating: isASCII ? "=" : "━", count: active.count),
        at: TerminalPosition(column: active.lowerBound, row: 1), style: roles[.accent])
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
      guard placed.part == .tab else {
        writeChevron(placed, style: well, charset: environment.charset, in: &region)
        continue
      }
      let position = TerminalPosition(column: placed.columns.lowerBound, row: 0)
      let blank = String(repeating: " ", count: placed.columns.count)
      guard items[placed.index].id == selection else {
        region.write(blank, at: position, style: well)
        let isHovered = placed.index == environment.hoveredPart
        writeLabel(
          placed, base: isHovered ? roles[.primary].merging(roles[.surface]) : well,
          flat: false, environment: environment, in: &region)
        continue
      }
      let capStyle = caps.inFill ? solid.chipCaps : roles[.accent]
      region.write(blank, at: position, style: solid)
      region.write(
        capText(caps.leading, style: capStyle).content, at: position,
        style: capStyle?.ending(.openingBracket) ?? solid)
      if placed.columns.count > 1 {
        region.write(
          capText(caps.trailing, style: capStyle).content,
          at: TerminalPosition(column: placed.columns.upperBound - 1, row: 0),
          style: capStyle?.ending(.closingBracket) ?? solid)
      }
      writeLabel(
        placed, base: solid, flat: true, environment: environment, in: &region)
    }
  }
}
