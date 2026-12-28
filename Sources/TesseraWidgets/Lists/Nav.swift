@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A row of navigation items, one of them active, whose groups open menus (`nav`).
/// Choosing an item or a group's entry names it.
///
/// The digits `1` to `9` reach the first nine items, in order, whether or not the nav has
/// room to draw them: an item's digit selects it, and the digit of the active item, when it
/// is a group, opens the group's menu and closes it again. A digit past the items is left
/// to the program, so a screen should hold one live nav: a second one's items past the
/// first's count take the later digits. A nav of one item that is no group declares no
/// digit, since none changes anything. An open group takes every key,
/// as an open menubar menu does: ↑ and ↓ move its cursor, which starts on the active
/// sub-item and stops at the ends, Enter chooses the row, and Esc closes it.
///
/// The nav keeps one row. When its items do not all fit, it ends in a `More N ˅` item,
/// `N` the count of the items it holds: the longest run from the first item that fits
/// with it shows, the active item always among them in the last place before `More` when
/// the run leaves it out. Too narrow for the active item and `More`, the nav keeps
/// `More` whole in its last cells and cuts the active item where `More` starts. A press
/// on `More` or `0` opens a menu of the items it holds, in their order, driven as a
/// group's menu is, and `0` closes it again; choosing one selects it and closes the menu.
/// `0` is no key of a nav whose items all fit. An item that is a group is chosen whole
/// from that menu: it becomes active and shows in the strip, where its own menu opens.
///
/// The program's `open` opens a group; a person can always close it, with Esc, a press
/// outside or a choice, and the close holds until the program gives `open` another value.
/// An open group's menu is a layer beside its item, drawn over the page: it takes no room
/// in the layout, so the nav can lie in a `VStack` with the content under it.
@_spi(Kinds) public struct Nav: InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "nav" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("active", \.active),
      KindProp("open", \.open),
      KindProp("variant", \.variant),
    ]
  }

  /// The digit of `More`.
  private static let moreDigit = KeyPattern(.character("0"))

  /// The items, in order.
  public var items: [NavItem]
  /// The id of the active item.
  public var active: String?
  /// The id of the group whose menu is open.
  public var open: String?

  private var style = NavStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// The look the nav is sent as.
  package var variant: NavVariant? {
    style.variant
  }

  private var selected: ((String) -> Void)?

  /// Where the nav was last laid out, which tells the keys the items `More` holds, and
  /// whether the open group's pill is in it.
  package var laidOut: LaidOutGeometry?

  public var body: some View {
    let group = menu.openGroup(viewState)
    let close = group.map { OwnedMenuModel.closing($0).described }
    NavCells(model: model, state: viewState)
      .layer(
        isOpen: group != nil, policy: .exclusive,
        placement: .besideOwner(part: anchorPart(group.map(itemLabel)), .below),
        closeEvent: { _ in close ?? OwnedMenuEvent.consume.described },
        content: {
          if let group, let close {
            popover(of: group, dismiss: close)
          }
        })
  }

  /// Where the layer hangs depends on the nav's width while a group is open.
  package var bodyReadsLaidOutSize: Bool {
    menu.openGroup(viewState) != nil
  }

  /// The digits of the first nine items, and `0` while `More` holds items, while no group
  /// is open; while one is, the keys that move in its menu, choose a row and close it, its
  /// own digit among them.
  package var keyBindings: [KeyDeclaration] {
    guard let open = menu.openGroup(viewState) else {
      return digitKeys + moreKey
    }
    var declarations = menu.keys(of: open, state: viewState, wording: wording)
    // The group's digit closes it as Esc does; the legend leaves it out, since Esc's entry
    // stands for it.
    if open.isMore {
      declarations.append(
        KeyDeclaration(
          Self.moreDigit, label: wording.legend.close,
          event: OwnedMenuEvent.more(open: false, rows: []).described, isListed: false))
    } else if let position = items.prefix(9).firstIndex(where: { $0.id == open.id }) {
      declarations.append(
        KeyDeclaration(
          Self.digit(position), label: wording.legend.close,
          event: OwnedMenuEvent.toggle(open.id, open: false).described,
          isListed: false))
    }
    return declarations
  }

  /// A digit for each of the first nine items: an item's selects it, and the active item's
  /// opens its group, or, when it is no group, is taken and does nothing, so the legend's
  /// one entry for the digits stays true whichever item is active. None when the nav has
  /// one item and it is no group, which no digit changes.
  private var digitKeys: [KeyDeclaration] {
    guard items.count > 1 || items.contains(where: { !$0.items.isEmpty }) else {
      return []
    }
    return items.prefix(9).enumerated().map { position, item in
      let event: OwnedMenuEvent
      switch (model.isActive(item), item.items.isEmpty) {
      case (false, _): event = .select(item.id)
      case (true, false): event = .toggle(item.id, open: true)
      case (true, true): event = .consume
      }
      return KeyDeclaration(
        Self.digit(position), label: wording.legend.switchSection, event: event.described)
    }
  }

  /// `0`, which opens `More` on the items it holds at the width the nav was laid out at;
  /// none when every item shows.
  ///
  /// It ranks above a menubar's F10 and below the keys that switch views and quit, so a key
  /// legend as narrow as the strip still names it: no digit stands on the strip itself.
  private var moreKey: [KeyDeclaration] {
    guard let laidOut else {
      return []
    }
    let plan = hitPlan(
      width: laidOut.size.columns, state: viewState, charset: laidOut.charset)
    guard !plan.hidden.isEmpty else {
      return []
    }
    let rows = plan.hidden.map { items[$0].id }
    return [
      KeyDeclaration(
        Self.moreDigit, label: wording.legend.moreItems,
        event: OwnedMenuEvent.more(open: true, rows: rows).described, priority: 3.5)
    ]
  }

  /// Presses and the item under the pointer.
  package var pointerEvents: PointerInterest {
    [.hover, .presses]
  }

  /// What the nav keeps for itself, the open group a person chose, the items an open
  /// `More` holds, and the cursor; the graph holds it per node.
  package var viewState = OwnedMenuState()

  package var stateDescription: [String: DescriptionValue] {
    guard let group = menu.openGroup(viewState) else {
      return [:]
    }
    var described: [String: DescriptionValue] =
      group.isMore
      ? ["more": .list(group.rows.map(DescriptionValue.string))]
      : ["open": .string(group.id)]
    if let row = menu.cursorIndex(in: group, state: viewState) {
      described["cursor"] = .string(group.rows[row])
    }
    return described
  }

  private var model: NavModel {
    NavModel(items: items, active: active, open: open, variant: variant)
  }

  var menu: OwnedMenuModel {
    model.menu
  }

  /// A nav of `items`, the one whose id is `active` active.
  public init(_ items: [NavItem], active: String? = nil) {
    self.items = items
    self.active = active
  }

  /// The digit of the item at `position`: `1` for the first.
  private static func digit(_ position: Int) -> KeyPattern {
    KeyPattern(.character(Character(String(position + 1))))
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.navStyle
    wording = environment.wording
  }

  /// This nav with the menu of the group whose id is `open` showing. It wins over what
  /// the pointer did until it changes.
  public func open(_ open: String?) -> Self {
    setting(\.open, open)
  }

  /// This nav calling `perform` with an item's id, or a group entry's, when a person
  /// selects it. A group's own id comes from its digit, which selects the group while it
  /// is not active; the program decides what that shows, such as the group's first entry.
  public func onSelect(_ perform: @escaping (String) -> Void) -> Self {
    var copy = self
    copy.selected = perform
    return copy
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let plan = hitPlan(width: size.columns, state: viewState, charset: charset)
    let parts = plan.entries.compactMap { entry -> DescribedPart? in
      guard
        let rect = NavMore.shownRect(
          column: entry.columns.lowerBound, width: entry.columns.count,
          within: size.columns)
      else {
        return nil
      }
      guard let index = entry.index else {
        return DescribedPart(
          role: "navPill", label: wording.nav.more, rect: rect,
          props: [
            "count": .integer(plan.hidden.count), "more": .bool(true),
            "open": .bool(entry.isGroupOpen),
          ])
      }
      let item = model.items[index]
      return DescribedPart(
        role: "navPill", label: item.label ?? item.id, rect: rect,
        props: [
          "id": .string(item.id), "active": .bool(entry.isActive),
          "open": .bool(entry.isGroupOpen),
        ])
    }
    return parts
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let state = viewState
    let plan = hitPlan(
      width: pointer.size.columns, state: state, charset: pointer.charset)
    guard pointer.kind == .press(.left), pointer.isInside,
      let hit = plan.hit(
        column: pointer.position.column, row: pointer.position.row, nav: model)
    else {
      return nil
    }
    let openGroup = menu.openGroup(state)
    let openID = openGroup.flatMap { $0.isMore ? nil : $0.id }
    let event: OwnedMenuEvent
    switch hit {
    case .group(let id):
      event = .toggle(id, open: openID != id)
    case .more:
      event =
        openGroup?.isMore == true
        ? .more(open: false, rows: [])
        : .more(open: true, rows: plan.hidden.map { model.items[$0].id })
    case .item(let id):
      event = .select(id)
    }
    return event.described
  }

  /// The index of the item under the pointer, one past the last for `More`.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    guard pointer.position.row == 0 else {
      return nil
    }
    let plan = hitPlan(
      width: pointer.size.columns, state: viewState, charset: pointer.charset)
    return plan.entries.first { $0.columns.contains(pointer.position.column) }
      .map { $0.index ?? items.count }
  }

  /// Choosing an item acts for the app; opening or closing a group does not.
  package func activates(by event: DescribedEvent) -> Bool {
    if case .select? = OwnedMenuEvent(event) {
      return true
    }
    return false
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
      selected?(id)
    }
    return .handled
  }

  /// The name of the item the menu of `group` opens from.
  private func itemLabel(of group: OwnedMenuModel.Group) -> String {
    guard !group.isMore, let item = items.first(where: { $0.id == group.id }) else {
      return wording.nav.more
    }
    return item.label ?? item.id
  }

  /// The layer's rows for `group`, which the pointer moves to and chooses.
  func popover(
    of group: OwnedMenuModel.Group, dismiss: DescribedEvent
  ) -> MenuPopover {
    let rows = model.menuRows(of: group)
    let lines = rows.map { row in
      MenuLine(
        label: row.label,
        props: ["id": .string(row.id), "active": .bool(row.id == model.active)],
        point: OwnedMenuEvent.point(row.id).described,
        select: OwnedMenuEvent.select(row.id).described)
    }
    return MenuPopover(
      role: "navItem", label: itemLabel(of: group),
      rows: .nav(rows, cursor: menu.activeRow(viewState)), lines: lines,
      gap: .above(variant == .links ? 1 : 0), dismiss: dismiss)
  }

  private func hitPlan(width: Int, state: OwnedMenuState, charset: Charset) -> NavPlan {
    NavPlan(
      model, state: state, width: width, roles: StyleRoles(), charset: charset,
      wording: wording)
  }
}

/// The cells of a nav: its items and its hairline.
private struct NavCells: Equatable, LeafView {
  typealias Body = Never

  let model: NavModel
  let state: OwnedMenuState

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    plan(proposal.width, environment).size
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let plan = plan(region.bounds.size.columns, environment)
    plan.canvas(
      hovered: environment.hoveredPart.map {
        model.items.indices.contains($0) ? $0 : nil
      },
      roles: environment.styleRoles, charset: environment.charset,
      looks: environment.kindLooks
    ).render(in: &region, base: environment.defaultStyle)
  }

  private func plan(_ width: Int?, _ environment: EnvironmentValues) -> NavPlan {
    NavPlan(
      model, state: state, width: width, roles: environment.styleRoles,
      charset: environment.charset, wording: environment.wording)
  }
}
