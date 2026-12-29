@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// The line of menu titles a program keeps along an edge, usually the top (`menuBar`). When
/// a menu opens or closes, the program hears which one and its new state.
///
/// The program's `open` opens a menu; a person can always close it, with Esc, a press
/// outside or a choice, and the close holds until the program gives `open` another value.
/// Where the bar sits, at the top or the bottom of a window, comes from its place in the
/// layout. An open menu is a layer beside its title, drawn over the page: it takes no room
/// in the layout, so the bar can lie in a `VStack` with the content under it.
@_spi(Kinds) public struct MenuBar: InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "menubar" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("menus", \.menus),
      KindProp("variant", \.variant),
      KindProp("icon", \.icon),
      KindProp("open", \.open),
      KindProp("active", \.active),
    ]
  }

  /// The menus, in order.
  public var menus: [MenuBarMenu]
  /// The icon at the bar's start.
  public var icon: IconName?
  /// The id of the menu showing.
  public var open: String?
  /// The id of the highlighted row of the open menu.
  public var active: String?

  private var style = MenuBarStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// The look the bar is sent as.
  package var variant: MenuBarVariant? {
    style.variant
  }

  private var isDocked = false
  private var toggled: ((String, Bool) -> Void)?
  private var acted: ((String) -> Void)?

  /// Where the bar was last laid out, which tells whether the open menu's title is in it.
  package var laidOut: LaidOutGeometry?

  public var body: some View {
    let model = model
    let open = model.openMenu(viewState)
    let id = open?.id ?? ""
    let close = OwnedMenuEvent.toggle(id, open: false).described
    MenuBarCells(model: model, state: viewState)
      .layer(
        isOpen: open != nil, policy: .exclusive,
        placement: .besideOwner(
          part: anchorPart(open.map { $0.label ?? $0.id }),
          model.layout == .dock ? .above : .below),
        closeEvent: { _ in close },
        content: {
          if let open {
            popover(of: open, dismiss: close)
          }
        })
  }

  /// Where the layer hangs depends on the bar's width while a menu is open.
  package var bodyReadsLaidOutSize: Bool {
    model.openID(viewState) != nil
  }

  /// The F10 key while no menu is open; while one is, the keys that move among the menus
  /// and rows, choose a row and close the menu, and the keys its enabled rows show.
  package var keyBindings: [KeyDeclaration] {
    guard let menu = model.openMenu(viewState) else {
      guard let first = menus.first else {
        return []
      }
      return [
        KeyDeclaration(
          KeyPattern(.function(10)), label: wording.legend.menus,
          event: OwnedMenuEvent.toggle(first.id, open: true).described, priority: 3)
      ]
    }
    var declarations: [KeyDeclaration] = []
    for (code, offset, label) in [
      (KeyCode.left, -1, wording.legend.previous), (.right, 1, wording.legend.next),
    ] {
      if let id = model.title(after: menu.id, offset: offset) {
        declarations.append(
          KeyDeclaration(
            KeyPattern(code), label: label,
            event: OwnedMenuEvent.toggle(id, open: true).described, priority: 1))
      }
    }
    declarations += [
      KeyDeclaration(
        KeyPattern(.up), label: wording.legend.move,
        event: OwnedMenuEvent.move(.previous).described,
        priority: 2),
      KeyDeclaration(
        KeyPattern(.down), label: wording.legend.move,
        event: OwnedMenuEvent.move(.next).described,
        priority: 2),
      KeyDeclaration(
        KeyPattern(.escape), label: wording.legend.close,
        event: OwnedMenuEvent.toggle(menu.id, open: false).described, priority: 3),
    ]
    if let id = model.chosenID(state: viewState) {
      declarations.append(
        KeyDeclaration(
          KeyPattern(.enter), label: wording.legend.choose,
          event: OwnedMenuEvent.select(id).described,
          priority: 4))
    }
    // The keys an enabled row shows choose it, as Enter on it does; the legend leaves them
    // out, since the rows draw them.
    for item in menu.items {
      guard case .row(let facts) = item.shape, !facts.isDisabled,
        let key = KeyPattern(chord: facts.keys),
        !declarations.contains(where: { $0.key == key })
      else {
        continue
      }
      declarations.append(
        KeyDeclaration(
          key, label: facts.label, event: OwnedMenuEvent.select(facts.id).described,
          isDrawn: true))
    }
    return declarations
  }

  /// The bar's keys, and those the disabled rows of its open menu show.
  package var ownedKeys: [KeyPattern] {
    let items = model.openMenu(viewState)?.items ?? []
    return keyBindings.map(\.key)
      + items.compactMap { item in
        guard case .row(let facts) = item.shape, facts.isDisabled else {
          return nil
        }
        return KeyPattern(chord: facts.keys)
      }
  }

  /// Presses, the title under the pointer and, while a menu is open, the pointer's moves.
  package var pointerEvents: PointerInterest {
    model.openMenu(viewState) == nil ? [.hover, .presses] : [.hover, .motion, .presses]
  }

  /// The cursor the menu bar keeps for itself; the graph holds it per node.
  package var viewState = OwnedMenuState()

  package var stateDescription: [String: DescriptionValue] {
    guard let cursor = model.chosenID(state: viewState) else {
      return [:]
    }
    return ["cursor": .string(cursor)]
  }

  private var model: MenuBarModel {
    MenuBarModel(
      menus: menus, variant: variant, icon: icon, open: open, active: active,
      isDocked: isDocked)
  }

  /// A menu bar of `menus`.
  public init(_ menus: [MenuBarMenu]) {
    self.menus = menus
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.menuBarStyle
    wording = environment.wording
  }

  /// This strip treated, when `docked` is true, as sitting at the foot of the window, so
  /// that its menus pop up above it. The edge belongs to the bar's row in the window, which
  /// a menu bar does not yet learn, so this is how a fixture places one.
  @_spi(Kinds) public func docked(_ docked: Bool = true) -> Self {
    var copy = self
    copy.isDocked = docked
    return copy
  }

  /// This menu bar led by `icon`.
  public func icon(_ icon: IconName?) -> Self {
    setting(\.icon, icon)
  }

  /// This menu bar with the menu whose id is `open` showing. It wins over what the pointer
  /// did until it changes.
  public func open(_ open: String?) -> Self {
    setting(\.open, open)
  }

  /// This menu bar with the row whose id is `active` highlighted in the open menu.
  public func active(_ active: String?) -> Self {
    setting(\.active, active)
  }

  /// This menu bar calling `perform` with a menu's id and whether it is now open, when a
  /// person opens or closes it.
  public func onToggle(_ perform: @escaping (String, Bool) -> Void) -> Self {
    var copy = self
    copy.toggled = perform
    return copy
  }

  /// This menu bar calling `perform` with a row's id when a person chooses the row.
  public func onAction(_ perform: @escaping (String) -> Void) -> Self {
    var copy = self
    copy.acted = perform
    return copy
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let plan = hitPlan(width: size.columns, charset: charset)
    let openID = model.openID(viewState)
    return plan.titles.map { title in
      let menu = model.menus[title.index]
      return DescribedPart(
        role: "menuTitle", label: title.label,
        rect: Rect(
          column: title.columns.lowerBound, row: plan.titleRow,
          columns: title.columns.count, rows: 1),
        props: ["id": .string(menu.id), "open": .bool(menu.id == openID)])
    }
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let plan = hitPlan(width: pointer.size.columns, charset: pointer.charset)
    guard pointer.isInside,
      let title = plan.title(
        column: pointer.position.column, row: pointer.position.row)
    else {
      return nil
    }
    let id = model.menus[title.index].id
    let openID = model.openID(viewState)
    switch pointer.kind {
    case .press(.left):
      return OwnedMenuEvent.toggle(id, open: openID != id).described
    case .move where openID != nil && openID != id:
      return OwnedMenuEvent.toggle(id, open: true).described
    default:
      return nil
    }
  }

  /// The index of the menu whose title is under the pointer.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    let plan = hitPlan(width: pointer.size.columns, charset: pointer.charset)
    return plan.title(column: pointer.position.column, row: pointer.position.row)?.index
  }

  /// Choosing a menu's row acts for the app; opening or closing a menu does not.
  package func activates(by event: DescribedEvent) -> Bool {
    if case .select? = OwnedMenuEvent(event) {
      return true
    }
    return false
  }

  package func reconcile(_ state: inout OwnedMenuState, isFocused: Bool) {
    state = model.reconciled(state)
  }

  package func receive(
    _ event: DescribedEvent, state: inout OwnedMenuState
  ) -> EventDisposition {
    if let action = event.action {
      return run(action, state: &state)
    }
    guard let event = OwnedMenuEvent(event) else {
      return .ignored
    }
    let outcome = model.applying(event, to: state)
    guard outcome.isHandled else {
      return .ignored
    }
    state = outcome.state
    for report in outcome.reports {
      switch report {
      case .action(let id): acted?(id)
      case .toggle(let id, let isOpen): toggled?(id, isOpen)
      }
    }
    return .handled
  }

  /// Runs the row a surface's act names in the menu its `item` names. A surface draws its
  /// own menus, so the row runs whether or not that menu is open in this state, and closes
  /// it when it is.
  private func run(
    _ action: DescribedAction, state: inout OwnedMenuState
  ) -> EventDisposition {
    guard let menu = menus.first(where: { $0.id == action.item }),
      let facts = MenuState.runnableRow(action.name, under: menu.items)
    else {
      return .ignored
    }
    acted?(facts.id)
    guard model.openID(state) == menu.id else {
      return .handled
    }
    return receive(OwnedMenuEvent.toggle(menu.id, open: false).described, state: &state)
  }

  /// The layer's rows for `menu`, which the pointer moves to and chooses.
  func popover(of menu: MenuBarMenu, dismiss: DescribedEvent) -> MenuPopover {
    let lines = menu.items.map { item -> MenuLine in
      guard case .row(let facts) = item.shape else {
        return .blank
      }
      return MenuLine(
        label: facts.label,
        props: ["id": .string(facts.id), "disabled": .bool(facts.isDisabled)],
        point: facts.isDisabled ? nil : OwnedMenuEvent.point(facts.id).described,
        select: facts.isDisabled ? nil : OwnedMenuEvent.select(facts.id).described)
    }
    return MenuPopover(
      role: "menuRow", label: menu.label ?? menu.id,
      rows: .menuBar(menu, cursor: model.cursorIndex(in: menu, state: viewState)),
      lines: lines, gap: model.layout == .dock ? .below(1) : .above(1), dismiss: dismiss)
  }

  private func hitPlan(width: Int, charset: Charset) -> MenuBarPlan {
    MenuBarPlan(
      model, state: viewState, width: width, roles: StyleRoles(), charset: charset)
  }
}

/// The cells of a menu bar: its titles and its hairline or ring.
private struct MenuBarCells: Equatable, LeafView {
  typealias Body = Never

  let model: MenuBarModel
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
      hovered: environment.hoveredPart,
      roles: environment.styleRoles, charset: environment.charset,
      looks: environment.kindLooks
    ).render(in: &region, base: environment.defaultStyle)
  }

  private func plan(_ width: Int?, _ environment: EnvironmentValues) -> MenuBarPlan {
    MenuBarPlan(
      model, state: state, width: width, roles: environment.styleRoles,
      charset: environment.charset)
  }
}
