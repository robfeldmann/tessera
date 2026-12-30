@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalInput

/// Offers a list of commands behind a button (`menu`): the list pops up when it is pressed,
/// and picking a line performs that command.
///
/// The trigger is one row and draws as a ``Button``; it takes no focus. A click on it, or
/// the key it shows, opens the menu under it, or above it where there is no room below.
/// The open menu takes every key: the arrows, Home, End and the page keys move the
/// cursor, Enter and Space choose its row, a row's own keys choose that row, the right and
/// left arrows go into and out of a submenu, and Escape closes the submenu that shows,
/// else the menu. The pointer moves the cursor and chooses with a press; a press outside
/// the menu closes it.
///
/// The kind keeps whether it is open and where its cursor is. ``open(_:)`` wins over what
/// the person did until its value changes, and ``active(_:)`` moves the cursor when its
/// value changes. A menu with no rows never opens, and one that is disabled or loses its
/// rows while open closes without calling ``onToggle(_:)``. A row's id is unique across
/// the whole menu, its submenus included.
@_spi(Kinds) public struct Menu: Disablable, InteractiveKind, SizeAwareView, StyledView {
  package static var role: String { "menu" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("title", \.title),
      KindProp("icon", \.icon),
      KindProp("trigger", \.triggerVariant),
      KindProp("caret", \.hasCaret),
      KindProp("controlSize", \.controlSize),
      KindProp("variant", \.variant),
      KindProp("open", \.isOpen),
      KindProp("active", \.active),
      KindProp("align", \.align),
      KindProp("disabled", \.disabled),
    ]
  }

  /// The popover's rows.
  public var items: [MenuItem]
  /// The trigger's text.
  public var title: String?
  /// The icon in the trigger.
  public var icon: IconName?
  /// The keys that open the menu, drawn as a keycap in the trigger.
  public var keys: [String] = []
  /// What the trigger is for, which decides its look whatever the style around it.
  public var trigger: ButtonRole?
  /// Whether the trigger shows a caret.
  public var hasCaret = false
  /// The trigger's size.
  public var controlSize: ControlSize?
  /// Whether the popover is open.
  public var isOpen: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The id of the highlighted row.
  public var active: String?
  /// The edge of the trigger the popover lines up with.
  public var align: MenuAlign?
  /// Whether, and why, the menu is dimmed and cannot open.
  public var disabled: Disabling?

  package var viewState = MenuState()
  package var laidOut: LaidOutGeometry?

  /// The style of the environment around the menu, for its trigger.
  private var triggerStyle = ButtonStyle.automatic

  /// The look the trigger is drawn and sent as, `nil` for an ordinary button.
  private var triggerVariant: ButtonVariant? {
    ButtonVariant(role: trigger, style: triggerStyle)
  }

  private var style = MenuStyle.automatic
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// The look the popover is drawn and sent as.
  package var variant: MenuVariant? {
    style.variant
  }

  private var toggled: ((Bool) -> Void)?
  // swiftlint:disable:next discouraged_optional_boolean
  private var acted: ((String, Bool?) -> Void)?

  public var body: some View {
    EnvironmentReader { environment in
      let drawn = disabled(in: environment)
      let button = drawn.button(in: environment)
      let ring = MenuRing(
        label: title ?? environment.commonProps.help ?? Self.role,
        levels: drawn.isShowing ? viewState.levels(of: items) : [],
        isDense: variant == .dense)
      button.cells(in: environment)
        .layer(
          isOpen: drawn.isShowing, policy: .exclusive,
          placement: .besideOwner(
            .below, alignment: align == .end ? .trailing : .leading),
          closeEvent: { reason in
            reason == .escape ? MenuEvent.escape : MenuEvent.close
          },
          content: { ring })
    }
  }

  private var isShowing: Bool {
    viewState.isOpen && !items.isEmpty && disabled == nil
  }

  /// A menu of `items`, whose trigger shows `title` and `icon`.
  public init(_ title: String? = nil, icon: IconName? = nil, items: [MenuItem]) {
    self.title = title
    self.icon = icon
    self.items = items
  }

  /// This menu's trigger showing the key `key`, which opens and closes the menu.
  public func keyboardShortcut(_ key: String) -> Self {
    setting(\.keys, [key])
  }

  /// This menu's trigger showing the chord `keys`, which opens and closes the menu.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    setting(\.keys, keys)
  }

  /// This menu's trigger as a button for `role`. A trigger without one draws in the style
  /// ``TesseraCore/View/buttonStyle(_:)`` sets.
  public func trigger(_ role: ButtonRole) -> Self {
    setting(\.trigger, role)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    triggerStyle = environment.buttonStyle
    style = environment.menuStyle
    wording = environment.wording
  }

  /// This menu's trigger size.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size)
  }

  /// This menu's popover lined up with `alignment` of its trigger.
  public func align(_ alignment: MenuAlign) -> Self {
    setting(\.align, alignment)
  }

  /// This menu's trigger with a caret, when `caret` is true.
  public func caret(_ caret: Bool = true) -> Self {
    setting(\.hasCaret, caret)
  }

  /// This menu open when `open` is true, closed otherwise.
  public func open(_ open: Bool = true) -> Self {
    setting(\.isOpen, open)
  }

  /// This menu with the row whose id is `active` highlighted.
  public func active(_ active: String?) -> Self {
    setting(\.active, active)
  }

  /// This menu dimmed and unable to open when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? Disabling.yes : nil)
  }

  /// This menu dimmed and unable to open, with `reason` as its tooltip.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, Disabling.reason(reason))
  }

  /// This menu calling `perform` with whether it is now open, when a person opens or
  /// closes it.
  public func onToggle(_ perform: @escaping (Bool) -> Void) -> Self {
    var copy = self
    copy.toggled = perform
    return copy
  }

  // swiftlint:disable discouraged_optional_boolean
  /// This menu calling `perform` when a person chooses a row, with the row's id and, for a
  /// check or a radio row, whether it is now on.
  public func onAction(_ perform: @escaping (String, Bool?) -> Void) -> Self {
    var copy = self
    copy.acted = perform
    return copy
  }
  // swiftlint:enable discouraged_optional_boolean
}

// MARK: - Trigger

extension Menu {
  /// The trigger but for its title and whether it is pressed, which its looks under the
  /// pointer and on the blank row beside it do not depend on.
  private var template: Button {
    var button = Button("")
    button.title = title
    button.icon = icon
    button.keys = keys
    button.role = trigger
    button.ownStyle = triggerStyle
    button.controlSize = controlSize
    button.disabled = disabled
    button.hasCaret = hasCaret
    return button
  }

  package var pointerEvents: PointerInterest {
    template.pointerEvents
  }

  /// A press does the same wherever it lands, so one on the trigger's label opens the menu.
  package var actsOnLabelPress: Bool {
    true
  }

  /// The button the trigger is. One with no title, icon or tooltip to show is `⋯`.
  private func button(in environment: EnvironmentValues) -> Button {
    let charset = environment.charset
    var shown = title
    if shown == nil, icon?.glyph(in: charset).isNone ?? true,
      environment.commonProps.help == nil
    {
      shown = charset == .ascii ? "..." : "⋯"
    }
    var button = template
    button.title = shown
    button.isPressed = isShowing
    // ASCII spells an icon as its name, which a trigger with a title does not need.
    if charset == .ascii, shown != nil {
      button.icon = nil
    }
    return button
  }

  package func hoverPart(at pointer: PointerEvent) -> Int? {
    template.hoverPart(at: pointer)
  }

  package func takesNearPresses(in environment: EnvironmentValues) -> Bool {
    template.takesNearPresses(in: environment)
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    template.describedEvent(for: pointer)
  }
}

// MARK: - Keys and events

extension Menu {
  package var stateDescription: [String: DescriptionValue] {
    guard isShowing, let cursor = viewState.cursor else {
      return [:]
    }
    return ["cursor": .string(cursor)]
  }

  /// The trigger's key, and, while the menu is open, the keys that move in it, choose a
  /// row and close it.
  package var keyBindings: [KeyDeclaration] {
    var declarations: [KeyDeclaration] = []
    if isShowing {
      func declare(
        _ key: KeyPattern, _ label: String, _ event: DescribedEvent,
        priority: Double = 0, isDrawn: Bool = false, isListed: Bool = true
      ) {
        guard !declarations.contains(where: { $0.key == key }) else {
          return
        }
        declarations.append(
          KeyDeclaration(
            key, label: label, event: event, priority: priority, isDrawn: isDrawn,
            isListed: isListed))
      }
      func move(_ step: MenuCursor.Step) -> DescribedEvent {
        OwnedMenuEvent.move(step).described
      }
      declare(KeyPattern(.up), wording.legend.move, move(.previous), priority: 2)
      declare(KeyPattern(.down), wording.legend.move, move(.next), priority: 2)
      declare(KeyPattern(.home), "first", move(.first), isListed: false)
      declare(KeyPattern(.end), "last", move(.last), isListed: false)
      if viewState.opensSubmenu(of: items) {
        declare(KeyPattern(.right), wording.legend.open, MenuEvent.into, priority: 1)
      }
      if viewState.showsSubmenu(of: items) {
        declare(KeyPattern(.left), wording.legend.back, MenuEvent.back, priority: 1)
      }
      // While a submenu shows, its layer declares Escape and hands it back to the menu:
      // routing offers it there first, so a legend must name that one.
      if !viewState.showsSubmenu(of: items) {
        declare(KeyPattern(.escape), wording.legend.close, MenuEvent.escape, priority: 3)
      }
      if let cursor = viewState.cursor {
        let choose = OwnedMenuEvent.select(cursor).described
        declare(KeyPattern(.enter), wording.legend.choose, choose, priority: 4)
        declare(
          KeyPattern(.character(" ")), wording.legend.choose, choose, isListed: false)
      }
      // The keys the rows show choose them; the legend leaves them out, since the rows
      // draw them.
      for facts in MenuState.rows(under: items) {
        guard !facts.isDisabled, facts.items.isEmpty,
          let key = KeyPattern(chord: facts.keys)
        else {
          continue
        }
        declare(
          key, facts.label, OwnedMenuEvent.select(facts.id).described, isDrawn: true)
      }
    }
    if let key = KeyPattern(chord: keys), !declarations.contains(where: { $0.key == key })
    {
      declarations.append(
        KeyDeclaration(
          key, label: title.map(wording.legend.buttonTitle) ?? wording.legend.menu,
          event: Button.click,
          isDrawn: true
        ))
    }
    return declarations
  }

  /// The menu's keys, and those its disabled rows show while it is open.
  package var ownedKeys: [KeyPattern] {
    let rows = isShowing ? MenuState.rows(under: items) : []
    return keyBindings.map(\.key)
      + rows.filter(\.isDisabled).compactMap { KeyPattern(chord: $0.keys) }
  }

  package func reconcile(_ state: inout MenuState, isFocused: Bool) {
    // The last layout holds the environment the node has now, so content disabled around
    // an open menu closes it, as its own `disabled` does. Before the first layout only
    // its own `disabled` is known.
    let isDisabled =
      disabled != nil
      ? true : laidOut.map { disabled(in: $0.environment).disabled != nil }
    state.reconcile(items: items, isOpen: isOpen, active: active, isDisabled: isDisabled)
  }

  package func receive(
    _ event: DescribedEvent, state: inout MenuState
  ) -> EventDisposition {
    guard disabled == nil else {
      return .ignored
    }
    // A surface draws its own popover, so its act runs a row whether or not this one's
    // state is open.
    if let action = event.action {
      guard let facts = MenuState.runnableRow(action.name, under: items) else {
        return .ignored
      }
      run(facts)
      if state.isOpen {
        close(&state)
      }
      return .handled
    }
    switch event {
    case Button.press:
      return .handled
    case Button.click:
      guard state.isOpen || !items.isEmpty else {
        return .handled
      }
      state.setOpen(!state.isOpen)
      toggled?(state.isOpen)
      return .handled
    default:
      break
    }
    guard state.isOpen, !items.isEmpty else {
      return .ignored
    }
    switch event {
    case MenuEvent.close:
      close(&state)
    case MenuEvent.escape:
      if state.showsSubmenu(of: items) {
        state.closeSubmenu(of: items)
        state.keyMoves &+= 1
      } else {
        close(&state)
      }
    case MenuEvent.into:
      state.enterSubmenu(of: items)
      state.keyMoves &+= 1
    case MenuEvent.back:
      state.closeSubmenu(of: items)
      state.keyMoves &+= 1
    // The row of the submenu went out of sight: bringing it back would undo the scroll.
    case MenuEvent.lost:
      state.closeSubmenu(of: items)
    default:
      if event.name == "page", case .integer(let rows)? = event.value {
        state.move(by: rows, of: items)
        state.keyMoves &+= 1
        break
      }
      switch OwnedMenuEvent(event) {
      case .consume?: break
      case .move(let step)?:
        state.move(step, of: items)
        state.keyMoves &+= 1
      case .point(let id)?: state.point(at: id, of: items)
      case .select(let id)?:
        choose(id, &state)
        state.keyMoves &+= 1
      default: return .ignored
      }
    }
    return .handled
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }

  private func close(_ state: inout MenuState) {
    state.setOpen(false)
    toggled?(false)
  }

  /// Chooses the row with id `id`: a row with a submenu opens or leaves it, and any other
  /// runs its act and closes the menu.
  private func choose(_ id: String, _ state: inout MenuState) {
    guard let facts = MenuState.rows(under: items).first(where: { $0.id == id }),
      !facts.isDisabled
    else {
      return
    }
    guard facts.items.isEmpty else {
      state.toggleSubmenu(of: id, in: items)
      return
    }
    run(facts)
    close(&state)
  }

  private func run(_ facts: MenuRowFacts) {
    acted?(facts.id, facts.radio != nil ? true : facts.checked.map { !$0 })
  }
}
