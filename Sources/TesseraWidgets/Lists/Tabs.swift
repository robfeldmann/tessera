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
/// segments, on a well, with the selected segment solid between caps. A strip too narrow
/// for its tabs drops whole tabs from the end, never the active one.
///
/// A strip takes no focus. An `underline` strip declares `[` and `]`, which pick the
/// previous and the next tab, wrapping at the ends; a `segmented` strip declares no key,
/// for a filter's keys are the program's. A click on a tab, the active one included,
/// reports `select` with the tab's id to the action of ``onSelect(_:)``, and a click on
/// the hairline reports nothing. The strip changes when the program sets `selection`.
@_spi(Kinds) public struct Tabs: InteractiveKind {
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

  package var pointerEvents: PointerInterest {
    .presses
  }

  /// `[` and `]` while the program reads the pick with ``onSelect(_:)``, and none on a
  /// segmented strip or one with no tabs.
  package var keyBindings: [KeyDeclaration] {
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

  public var body: some View {
    TabsLeaf(items: items, selection: selection, isSegmented: variant == .segmented)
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
    return DescribedEvent(name: "select", value: .string(items[index].id))
  }
}

extension Tabs {
  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let placements = TabsStrip.placements(
      of: items, selection: selection, within: size.columns, charset: charset)
    return placements.map { placed in
      let item = items[placed.index]
      return DescribedPart(
        role: "tab", label: item.label.labelText ?? item.id,
        rect: Rect(column: placed.column, row: 0, columns: placed.width, rows: 1),
        props: ["id": .string(item.id), "active": .bool(item.id == selection)])
    }
  }

  /// A press is placed as the Unicode charset draws the strip, for a pointer event carries
  /// no charset: a label that draws a different width in another charset hits as it would
  /// in Unicode.
  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard pointer.kind == .press(.left), pointer.position.row == 0,
      let placed = TabsStrip.placements(
        of: items, selection: selection, within: pointer.size.columns, charset: .unicode
      ).first(where: {
        ($0.column..<($0.column + $0.width)).contains(pointer.position.column)
      })
    else {
      return nil
    }
    return DescribedEvent(name: "select", value: .string(items[placed.index].id))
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

/// Where a strip puts its tabs.
package enum TabsStrip {
  /// A tab as placed: its index among the items, its first column and its width.
  package struct Placement: Equatable {
    package var index: Int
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

  /// The indices of the tabs that stay when the strip has `available` cells: tabs leave
  /// from the end until the rest fit, and the one at `active` never leaves.
  package static func kept(widths: [Int], active: Int?, within available: Int) -> [Int] {
    var kept = Array(widths.indices)
    var total = widths.reduce(0, +)
    while total > available, let drop = kept.last(where: { $0 != active }) {
      kept.removeAll { $0 == drop }
      total -= widths[drop]
    }
    return kept
  }

  /// The tabs that stay in `available` cells, abutting from the first column.
  package static func placements(
    of items: [TabsItem], selection: String?, within available: Int, charset: Charset
  ) -> [Placement] {
    let widths = widths(of: items, charset: charset)
    let active = selection.flatMap { id in items.firstIndex { $0.id == id } }
    var column = 0
    var placed: [Placement] = []
    for index in kept(widths: widths, active: active, within: available) {
      placed.append(Placement(index: index, column: column, width: widths[index]))
      column += widths[index]
    }
    return placed
  }
}

/// The strip drawn by ``Tabs``.
private struct TabsLeaf: Equatable, LeafView {
  var items: [TabsItem]
  var selection: String?
  var isSegmented: Bool

  private func rows(in environment: EnvironmentValues) -> Int {
    isSegmented || environment.kindLooks.tabsMark == .solidChip ? 1 : 2
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    let natural = TabsStrip.widths(of: items, charset: environment.charset).reduce(0, +)
    let width: Int
    if isSegmented {
      width = min(natural, proposal.width ?? natural)
    } else {
      width = proposal.width ?? natural
    }
    return TerminalSize(columns: width, rows: rows(in: environment))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let placements = TabsStrip.placements(
      of: items, selection: selection, within: columns, charset: environment.charset)
    if isSegmented {
      drawSegments(placements, in: &region, environment: environment)
    } else {
      drawTabs(placements, columns: columns, in: &region, environment: environment)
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
    _ placements: [TabsStrip.Placement], columns: Int, in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let isChip = environment.kindLooks.tabsMark == .solidChip
    let isASCII = environment.charset == .ascii
    let bold = Style(attributes: .bold)
    let chip = RoleFill.solid(.accent).style(in: roles)
    for placed in placements {
      let isActive = items[placed.index].id == selection
      if isActive && isChip {
        region.write(
          String(repeating: " ", count: placed.width),
          at: TerminalPosition(column: placed.column, row: 0), style: chip)
        writeLabel(
          placed.index, at: placed.column + 1, base: chip, flat: true, roles: roles,
          charset: environment.charset, in: &region)
      } else {
        let base = isActive ? roles[.primary].merging(bold) : roles[.secondary]
        writeLabel(
          placed.index, at: placed.column + 1, base: base,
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
    if let active = placements.first(where: { items[$0.index].id == selection }) {
      region.write(
        String(repeating: isASCII ? "=" : "━", count: active.width),
        at: TerminalPosition(column: active.column, row: 1), style: roles[.accent])
    }
  }

  private func drawSegments(
    _ placements: [TabsStrip.Placement], in region: inout RenderRegion,
    environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let caps = CapShape.squared.caps(in: environment.charset)
    let well = roles[.secondary].merging(roles[.surface])
    let solid = RoleFill.solid(.accent).style(in: roles)
    for placed in placements {
      let position = TerminalPosition(column: placed.column, row: 0)
      guard items[placed.index].id == selection else {
        region.write(
          String(repeating: " ", count: placed.width), at: position, style: well)
        writeLabel(
          placed.index, at: placed.column + 1, base: well, flat: false, roles: roles,
          charset: environment.charset, in: &region)
        continue
      }
      let capStyle = caps.inFill ? solid.chipCaps : roles[.accent]
      region.write(
        String(repeating: " ", count: placed.width), at: position, style: solid)
      region.write(
        capText(caps.leading, style: capStyle).content, at: position,
        style: capStyle ?? solid)
      region.write(
        capText(caps.trailing, style: capStyle).content,
        at: TerminalPosition(column: placed.column + placed.width - 1, row: 0),
        style: capStyle ?? solid)
      writeLabel(
        placed.index, at: placed.column + 1, base: solid, flat: true, roles: roles,
        charset: environment.charset, in: &region)
    }
  }
}
