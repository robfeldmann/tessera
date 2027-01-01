@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A row of menu titles, each of which opens a menu of actions: the bar an app keeps along
/// the top of its window, or along the bottom.
///
/// ```swift
/// VStack(alignment: .leading, spacing: 0) {
///   MenuBar([
///     MenuBarMenu("File", items: [
///       MenuItem("New") { create() }.keyboardShortcut("ctrl", "n"),
///       MenuItem("Close") { close() },
///     ]),
///     MenuBarMenu("View", items: [
///       MenuItem("Sidebar") { showsSidebar.toggle() }.checked(showsSidebar)
///     ]),
///   ])
///   content
/// }
/// ```
///
/// The bar takes no focus. A click on a title, or F10 for the first, opens its menu, a layer
/// over the content. The open menu takes every key: the up and down arrows move the cursor,
/// the left and right ones go to the menu beside it, or out of and into a submenu, Enter
/// chooses the cursor's row, a row's own key chooses that row, and Escape closes the submenu
/// that shows, else the menu. The pointer opens the menu of the title it moves to, moves the
/// cursor and chooses with a press; a press outside the menu closes it.
///
/// The key of a row, ``MenuItem/keyboardShortcut(_:_:)``, chooses it while every menu is
/// closed as well. While one is open, only the keys of its own rows do.
///
/// A menu without rows never opens, and the keys pass over it. The bar keeps which menu is
/// open; ``open(_:)`` gives that to the program.
public struct MenuBar: InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "menubar" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("menus", \.menus),
      KindProp("variant", \.variant),
      KindProp("icon", \.icon),
      KindProp("open", \.shownID),
      KindProp("active", \.active),
    ]
  }

  /// The menus as they are drawn and sent, in order.
  package let menus: [MenuBarEntry]
  /// What the rows of each menu run.
  private let rows: [MenuItemRows]
  /// The icon at the bar's start.
  package var icon: IconName?
  /// The id of the menu the program has showing.
  package var shownID: String?
  /// The id of the highlighted row of the open menu.
  package var active: String?

  /// What the menus open and close with, when the program keeps that.
  private var shownBinding: Binding<String?>?
  private var style = MenuBarStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// The look the bar is sent as.
  package var variant: MenuBarVariant? {
    style.variant
  }

  private var isDocked = false
  private var acted: ((String) -> Void)?

  /// Where the bar was last laid out, which tells whether the open menu's title is in it.
  package var laidOut: LaidOutGeometry?

  /// The menu that shows and where its cursor is; the graph holds it per node.
  package var viewState = MenuBarState()

  private var model: MenuBarModel {
    MenuBarModel(menus: menus, variant: variant, icon: icon, isDocked: isDocked)
  }

  /// The menu that shows.
  private var shown: MenuBarEntry? {
    viewState.openMenu(of: menus)
  }

  public var body: some View {
    let model = model
    let shown = shown
    let close = OwnedMenuEvent.toggle(shown?.id ?? "", open: false).described
    let isAbove = model.layout == .dock
    MenuBarCells(model: model, shownID: shown?.id)
      .layer(
        isOpen: shown != nil, policy: .exclusive,
        placement: .besideOwner(
          part: anchorPart(shown?.title), isAbove ? .above : .below),
        closeEvent: { reason in
          reason == .escape ? MenuEvent.escape : close
        },
        content: {
          if let shown {
            MenuRing(
              label: shown.title, levels: viewState.menu.levels(of: shown.items),
              isDense: false, isBar: true, gap: isAbove ? .below(1) : .above(1),
              dismiss: close)
          }
        })
  }

  /// Where the layer hangs depends on the bar's width while a menu is open.
  package var bodyReadsLaidOutSize: Bool {
    shown != nil
  }

  /// The F10 key and the keys of every menu's rows while no menu is open; while one is, the
  /// keys that move among the menus and rows, choose a row and close the menu, and the keys
  /// its enabled rows show.
  package var keyBindings: [KeyDeclaration] {
    shown.map(shownKeys) ?? closedKeys
  }

  private var closedKeys: [KeyDeclaration] {
    guard let first = menus.first(where: \.canOpen) else {
      return []
    }
    var declarations = [
      KeyDeclaration(
        KeyPattern(.function(10)), label: wording.legend.menus,
        event: OwnedMenuEvent.toggle(first.id, open: true).described, priority: 530)
    ]
    for (menu, rows) in zip(menus, rows) {
      func runs(_ facts: MenuRowFacts) -> Bool {
        acted != nil || rows.hasAction(facts.id)
      }
      declarations += MenuEvent.closedKeys(
        of: menu.items, menu: menu.id, after: declarations.map(\.key),
        where: runs)
    }
    return declarations
  }

  /// The bar's keys, and those the rows of every menu show: disabled ones, those under them
  /// and those of a menu beside the open one too.
  package var ownedKeys: [KeyPattern] {
    keyBindings.map(\.key)
      + menus.flatMap { MenuState.leaves(under: $0.items) }
      .compactMap { KeyPattern(chord: $0.keys) }
  }

  /// Presses, the title under the pointer and, while a menu is open, the pointer's moves.
  package var pointerEvents: PointerInterest {
    shown == nil ? [.hover, .presses] : [.hover, .motion, .presses]
  }

  package var stateDescription: [String: DescriptionValue] {
    guard shown != nil, let cursor = viewState.menu.cursor else {
      return [:]
    }
    return ["cursor": .string(cursor)]
  }

  /// A bar of `menus`, in order.
  public init(_ menus: [MenuBarMenu]) {
    let rows = menus.map { MenuItemRows($0.items) }
    var names = PickerTexts(
      reserving: menus.compactMap { $0.isNamedByTitle ? nil : $0.id })
    var ids = names.claim(menus.filter(\.isNamedByTitle).map(\.id))[...]
    self.rows = rows
    self.menus = zip(menus, rows).map { menu, rows in
      MenuBarEntry(
        id: menu.isNamedByTitle ? ids.removeFirst() : menu.id, label: menu.label,
        items: rows.entries)
    }
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.menuBarStyle
    wording = environment.wording
  }

  /// The keys while `menu` shows.
  private func shownKeys(_ menu: MenuBarEntry) -> [KeyDeclaration] {
    let state = viewState.menu
    let legend = wording.legend
    var declarations: [KeyDeclaration] = []
    func declare(
      _ code: KeyCode, _ label: String, _ event: DescribedEvent,
      priority: KeyLegendPriority = .standard, isListed: Bool = true,
      actsOnce: Bool = false
    ) {
      declarations.append(
        KeyDeclaration(
          KeyPattern(code), label: label, event: event, priority: priority,
          isListed: isListed, actsOnce: actsOnce))
    }
    func beside(_ offset: Int) -> DescribedEvent {
      let id = model.title(after: menu.id, offset: offset) ?? menu.id
      return OwnedMenuEvent.toggle(id, open: true).described
    }
    if state.isInSubmenu {
      declare(.left, legend.back, MenuEvent.back, priority: 510)
    } else {
      declare(.left, legend.previous, beside(-1), priority: 510)
    }
    if state.opensSubmenu(of: menu.items) {
      declare(.right, legend.open, MenuEvent.into, priority: 510)
    } else {
      declare(.right, legend.next, beside(1), priority: 510)
    }
    declare(.up, legend.move, OwnedMenuEvent.move(.previous).described, priority: 520)
    declare(.down, legend.move, OwnedMenuEvent.move(.next).described, priority: 520)
    declare(.home, "first", OwnedMenuEvent.move(.first).described, isListed: false)
    declare(.end, "last", OwnedMenuEvent.move(.last).described, isListed: false)
    // While a submenu shows, its layer declares Escape and hands it back to the bar:
    // routing offers it there first, so a legend must name that one.
    if !state.showsSubmenu(of: menu.items) {
      declare(.escape, legend.close, MenuEvent.escape, priority: 530)
    }
    if let cursor = state.cursor {
      declare(
        .enter, legend.choose, OwnedMenuEvent.select(cursor).described, priority: 540,
        actsOnce: true)
      declare(
        .character(" "), legend.choose, OwnedMenuEvent.select(cursor).described,
        isListed: false, actsOnce: true)
    }
    // The keys an enabled row shows choose it, as Enter on it does; the legend leaves them
    // out, since the rows draw them.
    for facts in MenuState.runnableRows(under: menu.items) {
      guard let key = KeyPattern(chord: facts.keys),
        !declarations.contains(where: { $0.key == key })
      else {
        continue
      }
      declarations.append(
        KeyDeclaration(
          key, label: facts.label, event: OwnedMenuEvent.select(facts.id).described,
          isDrawn: true, isListed: false, actsOnce: true))
    }
    return declarations
  }

  /// This strip treated, when `docked` is true, as sitting at the foot of the window, so
  /// that its menus pop up above it. The edge belongs to the bar's row in the window, which
  /// a menu bar does not yet learn, so this is how a fixture places one.
  @_spi(Kinds) public func docked(_ docked: Bool = true) -> Self {
    setting(\.isDocked, docked)
  }

  /// This bar led by `icon`, which only a ``MenuBarStyle/pill`` draws.
  public func icon(_ icon: IconName?) -> Self {
    setting(\.icon, icon)
  }

  /// This bar showing the menu whose id is the value of `open`, or none for `nil`, and
  /// writing to it when a person opens or closes a menu. A menu's id is its title unless it
  /// was given another.
  public func open(_ open: Binding<String?>) -> Self {
    var copy = self
    copy.shownBinding = open
    copy.shownID = open.wrappedValue
    return copy
  }

  /// This menu bar with the menu whose id is `open` showing. It wins over what a person did
  /// when it changes; until then a person opens and closes the menus.
  @_spi(Kinds) public func open(_ open: String?) -> Self {
    var copy = self
    copy.shownBinding = nil
    copy.shownID = open
    return copy
  }

  /// This menu bar with the row whose id is `active` highlighted in the open menu.
  @_spi(Kinds) public func active(_ active: String?) -> Self {
    setting(\.active, active)
  }

  /// This menu bar calling `perform` with a row's id when a person chooses the row.
  @_spi(Kinds) public func onAction(_ perform: @escaping (String) -> Void) -> Self {
    var copy = self
    copy.acted = perform
    return copy
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let plan = hitPlan(width: size.columns, charset: charset)
    let shownID = shown?.id
    return plan.titles.map { title in
      let menu = model.menus[title.index]
      return DescribedPart(
        role: "menuTitle", label: title.label,
        rect: Rect(
          column: title.columns.lowerBound, row: plan.titleRow,
          columns: title.columns.count, rows: 1),
        props: ["id": .string(menu.id), "open": .bool(menu.id == shownID)])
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
    let menu = model.menus[title.index]
    guard menu.canOpen else {
      return nil
    }
    let id = menu.id
    let shownID = shown?.id
    switch pointer.kind {
    case .press(.left):
      return OwnedMenuEvent.toggle(id, open: shownID != id).described
    case .move where shownID != nil && shownID != id:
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
    event.name == "select"
  }

  package func reconcile(_ state: inout MenuBarState, isFocused: Bool) {
    state.reconcile(
      menus, showing: shownBinding.map(\.wrappedValue) ?? shownID,
      isBound: shownBinding != nil, active: active)
  }

  package func receive(
    _ event: DescribedEvent, state: inout MenuBarState
  ) -> EventDisposition {
    // A surface draws its own menus, and a row's key works while they are closed, so an act
    // runs its row whether or not that menu shows, and closes the menu when it does.
    if let action = event.action {
      guard let index = menus.firstIndex(where: { $0.id == action.item }),
        let facts = MenuState.runnableRow(event, under: menus[index].items)
      else {
        return .ignored
      }
      run(facts, ofMenuAt: index, &state)
      return .handled
    }
    if case .toggle(let id, let isOpen)? = OwnedMenuEvent(event) {
      guard menus.contains(where: { $0.id == id && (!isOpen || $0.canOpen) }) else {
        return .ignored
      }
      show(isOpen ? id : nil, &state)
      return .handled
    }
    guard let index = menus.firstIndex(where: { $0.id == state.openID }) else {
      return .ignored
    }
    let items = menus[index].items
    switch event {
    case MenuEvent.escape:
      guard state.menu.showsSubmenu(of: items) else {
        show(nil, &state)
        break
      }
      state.menu.closeSubmenu(of: items)
      state.menu.keyMoves &+= 1
    case MenuEvent.into:
      state.menu.enterSubmenu(of: items)
      state.menu.keyMoves &+= 1
    case MenuEvent.back:
      state.menu.closeSubmenu(of: items)
      state.menu.keyMoves &+= 1
    // The row of the submenu went out of sight: bringing it back would undo the scroll.
    case MenuEvent.lost:
      state.menu.closeSubmenu(of: items)
    default:
      if event.name == "page", case .integer(let rows)? = event.value {
        state.menu.move(by: rows, of: items)
        state.menu.keyMoves &+= 1
        break
      }
      switch OwnedMenuEvent(event) {
      case .consume?: break
      case .move(.next)?:
        state.menu.move(by: 1, of: items)
        state.menu.keyMoves &+= 1
      case .move(.previous)?:
        state.menu.move(by: -1, of: items)
        state.menu.keyMoves &+= 1
      case .move(let step)?:
        state.menu.move(step, of: items)
        state.menu.keyMoves &+= 1
      case .point(let id)?: state.menu.point(at: id, of: items)
      case .select(let id)?: return choose(id, ofMenuAt: index, &state)
      default: return .ignored
      }
    }
    return .handled
  }

  /// Chooses the row with id `id`: a row with a submenu opens or leaves it, and any other
  /// runs its act and closes the menu.
  private func choose(
    _ id: String, ofMenuAt index: Int, _ state: inout MenuBarState
  ) -> EventDisposition {
    let items = menus[index].items
    guard let facts = MenuState.rows(under: items).first(where: { $0.id == id }),
      !facts.isDisabled
    else {
      return .ignored
    }
    if facts.items.isEmpty {
      run(facts, ofMenuAt: index, &state)
    } else {
      state.menu.toggleSubmenu(of: id, in: items)
      state.menu.keyMoves &+= 1
    }
    return .handled
  }

  /// Runs the row of `facts`, then closes its menu if that shows.
  private func run(
    _ facts: MenuRowFacts, ofMenuAt index: Int, _ state: inout MenuBarState
  ) {
    rows[index].run(facts.id)
    acted?(facts.id)
    if state.openID == menus[index].id {
      show(nil, &state)
    }
  }

  /// Shows the menu with id `id`, or none, for a person, and tells the program.
  private func show(_ id: String?, _ state: inout MenuBarState) {
    state.show(id)
    shownBinding?.wrappedValue = id
  }

  private func hitPlan(width: Int, charset: Charset) -> MenuBarPlan {
    MenuBarPlan(model, shownID: shown?.id, width: width, charset: charset)
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

/// One menu of a ``MenuBar``: a title and the rows it opens. Without rows it does not open.
public struct MenuBarMenu {
  /// The id, which another menu may have too when it is the title.
  fileprivate let id: String
  fileprivate let isNamedByTitle: Bool
  fileprivate let label: String?
  fileprivate let items: [MenuItem]

  /// A menu titled `title` of `items`.
  ///
  /// - Parameters:
  ///   - title: What the bar shows.
  ///   - id: What ``MenuBar/open(_:)`` and a terminal that draws its own controls know the
  ///     menu by, different from that of every other menu in the bar; the title when `nil`.
  ///   - items: The rows of the menu.
  public init(_ title: String, id: String? = nil, items: [MenuItem]) {
    self.id = id ?? title
    isNamedByTitle = id == nil
    label = title
    self.items = items
  }

  /// A menu with id `id`, which is its title too.
  @_spi(Kinds) public init(id: String, items: [MenuItem]) {
    self.id = id
    isNamedByTitle = false
    label = nil
    self.items = items
  }
}

/// The cells of a menu bar: its titles and its hairline or ring.
private struct MenuBarCells: Equatable, LeafView {
  typealias Body = Never

  let model: MenuBarModel
  let shownID: String?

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
      model, shownID: shownID, width: width, charset: environment.charset)
  }
}
