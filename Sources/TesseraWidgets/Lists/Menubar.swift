import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A row of menus across the top of an app (`menubar`). Opening or closing a menu names
/// it and says whether it is now open.
@_spi(Kinds) public struct Menubar: InteractiveKind, StatefulView {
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
  public var menus: [MenubarMenu]
  /// The bar's look.
  public var variant: MenubarVariant?
  /// The icon at the bar's start.
  public var icon: IconName?
  /// The id of the menu showing.
  public var open: String?
  /// The id of the highlighted row of the open menu.
  public var active: String?

  private var isDocked = false
  private var toggled: ((String, Bool) -> Void)?
  private var acted: ((String) -> Void)?

  public var body: some View {
    MenubarCells(model: model, state: viewState)
  }

  /// Whether a menu is open, which takes every key until it closes.
  package var capturesKeys: Bool {
    model.openMenu != nil
  }

  /// The F10 key while no menu is open; while one is, the keys that move among the menus
  /// and rows, choose a row and close the menu.
  package var keyBindings: [KeyDeclaration] {
    guard let menu = model.openMenu else {
      guard let first = menus.first else {
        return []
      }
      return [
        KeyDeclaration(
          KeyPattern(.function(10)), label: "menu",
          event: OwnedMenuEvent.toggle(first.id, open: true).described, priority: 1)
      ]
    }
    var declarations: [KeyDeclaration] = []
    for (code, offset, label) in [(KeyCode.right, 1, "next"), (.left, -1, "previous")] {
      if let id = model.title(after: menu.id, offset: offset) {
        declarations.append(
          KeyDeclaration(
            KeyPattern(code), label: label,
            event: OwnedMenuEvent.toggle(id, open: true).described, priority: 1))
      }
    }
    declarations += [
      KeyDeclaration(
        KeyPattern(.down), label: "move", event: OwnedMenuEvent.move(.next).described,
        priority: 2),
      KeyDeclaration(
        KeyPattern(.up), label: "move", event: OwnedMenuEvent.move(.previous).described,
        priority: 2),
      KeyDeclaration(
        KeyPattern(.escape), label: "close",
        event: OwnedMenuEvent.toggle(menu.id, open: false).described, priority: 3),
    ]
    if let id = model.chosenID(state: viewState) {
      declarations.append(
        KeyDeclaration(
          KeyPattern(.enter), label: "choose", event: OwnedMenuEvent.select(id).described,
          priority: 4))
    }
    return declarations
  }

  /// Presses and, while a menu is open, the pointer's moves and the presses outside.
  package var pointerEvents: PointerInterest {
    model.openMenu == nil ? .presses : [.presses, .motion, .outsidePresses]
  }

  /// The cursor the menubar keeps for itself; the graph holds it per node.
  package var viewState = MenubarState()

  package var stateDescription: [String: DescriptionValue] {
    guard let cursor = model.chosenID(state: viewState) else {
      return [:]
    }
    return ["cursor": .string(cursor)]
  }

  private var model: MenubarModel {
    MenubarModel(
      menus: menus, variant: variant, icon: icon, open: open, active: active,
      isDocked: isDocked)
  }

  /// A menubar of `menus`.
  public init(_ menus: [MenubarMenu]) {
    self.menus = menus
  }

  /// This menubar's look.
  public func variant(_ variant: MenubarVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This strip pinned to the bottom edge of the window, its menus opening upward when
  /// `docked` is true. The edge belongs to the bar's row in the window, which a menubar
  /// does not yet learn, so this is how a fixture places one.
  @_spi(Kinds) public func docked(_ docked: Bool = true) -> Self {
    var copy = self
    copy.isDocked = docked
    return copy
  }

  /// This menubar led by `icon`.
  public func icon(_ icon: IconName?) -> Self {
    setting(\.icon, icon)
  }

  /// This menubar with the menu whose id is `open` showing. It wins over what the pointer
  /// did until it changes.
  public func open(_ open: String?) -> Self {
    setting(\.open, open)
  }

  /// This menubar with the row whose id is `active` highlighted in the open menu.
  public func active(_ active: String?) -> Self {
    setting(\.active, active)
  }

  /// This menubar calling `perform` with a menu's id and whether it is now open, when a
  /// person opens or closes it.
  public func onToggle(_ perform: @escaping (String, Bool) -> Void) -> Self {
    var copy = self
    copy.toggled = perform
    return copy
  }

  /// This menubar calling `perform` with a row's id when a person chooses the row.
  public func onAction(_ perform: @escaping (String) -> Void) -> Self {
    var copy = self
    copy.acted = perform
    return copy
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let plan = hitPlan(width: pointer.size.columns, charset: pointer.charset)
    let hit =
      pointer.isInside
      ? plan.hit(
        column: pointer.position.column, row: pointer.position.row, menubar: model)
      : .none
    let event: OwnedMenuEvent?
    switch (pointer.kind, hit) {
    case (.press(.left), .title(let id)):
      event = .toggle(id, open: model.open != id)
    case (.move, .title(let id)) where model.open != nil && model.open != id:
      event = .toggle(id, open: true)
    case (.move, .row(let id)):
      event = .point(id)
    case (.press(.left), .row(let id)):
      event = .select(id)
    case (.press(.left), .menu):
      event = .consume
    case (.press(.left), .none) where model.openMenu != nil:
      event = model.open.map { .toggle($0, open: false) }
    default:
      event = nil
    }
    return event?.described
  }

  /// A cursor that names no choosable row of the open menu starts over: the drawing and
  /// `chosenID` already resolve it, so the held cursor is kept only while it names one.
  package func reconcile(_ state: inout MenubarState, isFocused: Bool) {
    if let cursor = state.cursor, !model.hasRow(cursor) {
      state.cursor = nil
    }
  }

  package func receive(
    _ event: DescribedEvent, state: inout MenubarState
  ) -> EventDisposition {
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

  private func hitPlan(width: Int, charset: Charset) -> MenubarPlan {
    MenubarPlan(
      model, state: viewState, width: width, roles: StyleRoles(), charset: charset)
  }
}

/// The cells of a menubar: its titles, its hairline or ring, and its open menu.
private struct MenubarCells: Equatable, LeafView {
  typealias Body = Never

  let model: MenubarModel
  let state: MenubarState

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
      for: model, state: self.state, roles: environment.styleRoles,
      charset: environment.charset, looks: environment.kindLooks
    ).render(in: &region, base: environment.defaultStyle)
  }

  private func plan(_ width: Int?, _ environment: EnvironmentValues) -> MenubarPlan {
    MenubarPlan(
      model, state: state, width: width, roles: environment.styleRoles,
      charset: environment.charset)
  }
}
