import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A row of navigation items, one of them active, whose groups open menus (`nav`).
/// Choosing an item or a group's entry names it.
///
/// The digits `1` to `9` reach the first nine items, in order, whether or not the nav has
/// room to draw them: an item's digit selects it, and the digit of the active item, when it
/// is a group, opens the group's menu and closes it again. The nav takes all nine digits,
/// those past its items doing nothing, so on a screen with two navs the digits belong to
/// the first in document order and never reach the second. An open group takes every key,
/// as an open menubar menu does: ↑ and ↓ move its cursor, which starts on the active
/// sub-item and stops at the ends, Enter chooses the row, and Esc closes it.
///
/// The program's `open` opens a group; a person can always close it, with Esc, a press
/// outside or a choice, and the close holds until the program gives `open` another value.
/// Put the nav in a `ZStack` over the content: an open group is drawn over what is below
/// it, and in a `VStack` it would push the content down instead.
@_spi(Kinds) public struct Nav: InteractiveKind, StatefulView {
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

  /// The items, in order.
  public var items: [NavItem]
  /// The id of the active item.
  public var active: String?
  /// The id of the group whose menu is open.
  public var open: String?
  /// The nav's look.
  public var variant: NavVariant?

  private var isInert = false
  private var selected: ((String) -> Void)?

  public var body: some View {
    NavCells(model: model, state: viewState)
  }

  /// Whether a group is open, which takes every key until it closes.
  package var capturesKeys: Bool {
    !isInert && menu.openGroup(viewState) != nil
  }

  /// The nine digits while no group is open; while one is, the keys that move in its menu,
  /// choose a row and close it, its own digit among them.
  package var keyBindings: [KeyDeclaration] {
    guard !isInert else {
      return []
    }
    guard let open = menu.openGroup(viewState) else {
      return digitKeys
    }
    var declarations = [
      KeyDeclaration(
        KeyPattern(.up), label: "move", event: OwnedMenuEvent.move(.previous).described,
        priority: 2),
      KeyDeclaration(
        KeyPattern(.down), label: "move", event: OwnedMenuEvent.move(.next).described,
        priority: 2),
      KeyDeclaration(
        KeyPattern(.escape), label: "close",
        event: OwnedMenuEvent.toggle(open.id, open: false).described, priority: 3),
    ]
    if let row = menu.cursorIndex(in: open, state: viewState) {
      declarations.append(
        KeyDeclaration(
          KeyPattern(.enter), label: "choose",
          event: OwnedMenuEvent.select(open.rows[row]).described, priority: 4))
    }
    // The group's digit closes it as Esc does; the legend leaves it out, since Esc's entry
    // stands for it.
    if let position = items.prefix(9).firstIndex(where: { $0.id == open.id }) {
      declarations.append(
        KeyDeclaration(
          Self.digit(position), label: "close",
          event: OwnedMenuEvent.toggle(open.id, open: false).described,
          isListed: false))
    }
    return declarations
  }

  /// The nine digits: an item's selects it, and the active item's opens its group, or,
  /// when it is no group, is taken and does nothing, so the legend's one entry for the
  /// digits stays true whichever item is active. A digit past the items is taken and does
  /// nothing, and the legend leaves it out; so are all of them when the nav has one item
  /// and it is no group, which no digit changes.
  private var digitKeys: [KeyDeclaration] {
    let isListed = items.count > 1 || items.contains { !$0.items.isEmpty }
    return (0..<9).map { position in
      guard items.indices.contains(position) else {
        return KeyDeclaration(
          Self.digit(position), label: "section", event: OwnedMenuEvent.consume.described,
          isListed: false)
      }
      let item = items[position]
      let event: OwnedMenuEvent
      switch (model.isActive(item), item.items.isEmpty) {
      case (false, _): event = .select(item.id)
      case (true, false): event = .toggle(item.id, open: true)
      case (true, true): event = .consume
      }
      return KeyDeclaration(
        Self.digit(position), label: "section", event: event.described,
        isListed: isListed)
    }
  }

  /// Presses and, while a group is open, the pointer's moves and the presses outside.
  package var pointerEvents: PointerInterest {
    if isInert {
      return []
    }
    return menu.openGroup(viewState) == nil
      ? .presses : [.presses, .motion, .outsidePresses]
  }

  /// What the nav keeps for itself, the open group a person chose and its cursor; the graph
  /// holds it per node.
  package var viewState = OwnedMenuState()

  package var stateDescription: [String: DescriptionValue] {
    guard let group = menu.openGroup(viewState) else {
      return [:]
    }
    var described: [String: DescriptionValue] = ["open": .string(group.id)]
    if let row = menu.cursorIndex(in: group, state: viewState) {
      described["cursor"] = .string(group.rows[row])
    }
    return described
  }

  private var model: NavModel {
    NavModel(items: items, active: active, open: open, variant: variant)
  }

  private var menu: OwnedMenuModel {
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

  /// This nav as a picture when `inert` is true: it draws as it would, open group
  /// included, but declares no key, captures none and takes no pointer input, so a group
  /// drawn open does not hold the keys of the app it is shown in.
  @_spi(Kinds) public func inert(_ inert: Bool = true) -> Self {
    var copy = self
    copy.isInert = inert
    return copy
  }

  /// This nav's look.
  public func variant(_ variant: NavVariant) -> Self {
    setting(\.variant, variant)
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
    var parts = plan.entries.map { entry in
      let item = model.items[entry.index]
      return DescribedPart(
        role: "navPill", label: item.label ?? item.id,
        rect: Rect(
          column: entry.columns.lowerBound, row: 0, columns: entry.columns.count, rows: 1),
        props: [
          "id": .string(item.id), "active": .bool(entry.isActive),
          "open": .bool(entry.isGroupOpen),
        ])
    }
    if let popover = plan.popover, let open = plan.openEntry {
      for (line, sub) in model.items[open.index].items.enumerated()
      where popover.rows.indices.contains(line) {
        parts.append(
          DescribedPart(
            role: "navItem", label: sub.label ?? sub.id,
            rect: Rect(
              column: plan.popoverColumn + 1, row: plan.popoverRow + 1 + line,
              columns: popover.innerWidth, rows: 1),
            props: ["id": .string(sub.id), "active": .bool(sub.id == model.active)]))
      }
    }
    return parts
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let state = viewState
    let plan = hitPlan(
      width: pointer.size.columns, state: state, charset: pointer.charset)
    let hit =
      pointer.isInside
      ? plan.hit(
        column: pointer.position.column, row: pointer.position.row, nav: model)
      : .none
    let openID = menu.openGroup(state)?.id
    let event: OwnedMenuEvent?
    switch (pointer.kind, hit) {
    case (.press(.left), .group(let id)):
      event = .toggle(id, open: openID != id)
    case (.press(.left), .item(let id)), (.press(.left), .row(let id)):
      event = .select(id)
    case (.move, .row(let id)):
      event = .point(id)
    case (.press(.left), .menu):
      event = .consume
    case (.press(.left), .none) where openID != nil:
      event = openID.map { .toggle($0, open: false) }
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
      selected?(id)
    }
    return .handled
  }

  private func hitPlan(width: Int, state: OwnedMenuState, charset: Charset) -> NavPlan {
    NavPlan(model, state: state, width: width, roles: StyleRoles(), charset: charset)
  }
}

/// The cells of a nav: its items, its hairline, and its open menu.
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
      roles: environment.styleRoles, charset: environment.charset,
      looks: environment.kindLooks
    ).render(in: &region, base: environment.defaultStyle)
  }

  private func plan(_ width: Int?, _ environment: EnvironmentValues) -> NavPlan {
    NavPlan(
      model, state: state, width: width, roles: environment.styleRoles,
      charset: environment.charset)
  }
}
