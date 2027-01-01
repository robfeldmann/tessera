@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalInput

/// A list of actions behind a button: the list opens beside the button, and choosing a row
/// runs that row's action and closes the list.
///
/// ```swift
/// Menu("Actions", items: [
///   MenuItem("Rename", icon: .edit) { rename() }.keyboardShortcut("r"),
///   .separator,
///   MenuItem("Delete", icon: .trash) { delete() }.destructive(),
/// ])
/// .keyboardShortcut("a")
/// ```
///
/// The trigger, the button that opens the menu, is one row and draws as a ``Button``; it
/// takes no focus. A click on it, or the key it shows, opens the menu under it, or above it
/// where there is no room below. The open menu takes every key: the arrows, Home, End and
/// the page keys move the cursor, Enter and Space choose its row, a row's own key chooses
/// that row, the right and left arrows go into and out of a submenu, and Escape closes the
/// submenu that shows, else the menu. The pointer moves the cursor and chooses with a
/// press; a press outside the menu closes it.
///
/// The key of a row, ``MenuItem/keyboardShortcut(_:_:)``, chooses it while the menu is
/// closed as well, also while the trigger is scrolled out of sight or dropped by a
/// ``Buttons`` group too narrow for it. The key that opens the menu works only while the
/// trigger is on screen, and a disabled menu takes no key.
///
/// The menu keeps whether it is open and where its cursor is; ``open(_:)-(Binding<Bool>)``
/// gives that to the program. A menu with no rows never opens, and one that is disabled or
/// loses its rows while open closes without calling ``onToggle(_:)``.
public struct Menu: Disablable, InteractiveKind, SizeAwareView, StyledView {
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

  /// The popover's rows, with what each runs.
  private let rows: MenuItemRows
  /// The popover's rows as they are drawn and sent.
  package var items: [MenuEntry] { rows.entries }
  /// The trigger's text.
  package var title: String?
  /// The icon in the trigger.
  package var icon: IconName?
  /// The keys that open the menu, drawn as a keycap in the trigger.
  package var keys: [String] = []
  /// What the trigger is for, which decides its look whatever the style around it.
  package var triggerRole: ButtonRole?
  /// Whether the trigger shows a caret.
  package var hasCaret = false
  /// The trigger's size.
  package var controlSize: ControlSize?
  /// Whether the program has the popover open.
  package var isOpen: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// What the popover opens and closes with, when the program keeps that.
  private var openBinding: Binding<Bool>?
  /// The id of the highlighted row.
  package var active: String?
  /// The edge of the trigger the popover lines up with.
  package var align: MenuAlign?
  /// Whether, and why, the menu is dimmed and cannot open.
  package var disabled: Disabling?

  package var viewState = MenuState()
  package var laidOut: LaidOutGeometry?

  /// The style of the environment around the menu, for its trigger.
  private var triggerStyle = ButtonStyle.automatic

  /// The look the trigger is drawn and sent as, `nil` for an ordinary button.
  private var triggerVariant: ButtonVariant? {
    ButtonVariant(role: triggerRole, style: triggerStyle)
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
    rows = MenuItemRows(items)
  }

  /// This menu opened and closed by the key `first`, or by the chord of `first` and `more`,
  /// which its trigger shows as a ``Button`` does.
  public func keyboardShortcut(_ first: String, _ more: String...) -> Self {
    setting(\.keys, [first] + more)
  }

  /// This menu opened and closed by the chord `keys`, which its trigger shows as a
  /// ``Button`` does. An empty chord is none.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    setting(\.keys, keys)
  }

  /// This menu's trigger as a button for `role`. A trigger without one draws in the style
  /// ``TesseraCore/View/buttonStyle(_:)`` sets.
  public func role(_ role: ButtonRole?) -> Self {
    setting(\.triggerRole, role)
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    triggerStyle = environment.buttonStyle
    style = environment.menuStyle
    wording = environment.wording
  }

  /// This menu's trigger size: `.xs` is the small one and `.lg` the standard one.
  @_spi(Kinds) public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size.cappedAtStandard)
  }

  /// This menu's popover lined up with `alignment` of its trigger.
  public func align(_ alignment: MenuAlign) -> Self {
    setting(\.align, alignment)
  }

  /// This menu's trigger with a caret, when `caret` is true.
  public func caret(_ caret: Bool = true) -> Self {
    setting(\.hasCaret, caret)
  }

  /// This menu open while `open` is true, and writing to it when a person opens or closes
  /// the menu. A menu that is disabled or has no rows does not show while `open` is true;
  /// it shows once it can.
  public func open(_ open: Binding<Bool>) -> Self {
    var copy = self
    copy.openBinding = open
    copy.isOpen = open.wrappedValue
    return copy
  }

  /// This menu open when `open` is true, closed otherwise. It wins over what a person did
  /// when it changes; until then a person opens and closes the menu.
  public func open(_ open: Bool = true) -> Self {
    var copy = self
    copy.openBinding = nil
    copy.isOpen = open
    return copy
  }

  /// This menu with the row whose id is `active` highlighted.
  @_spi(Kinds) public func active(_ active: String?) -> Self {
    setting(\.active, active)
  }

  /// This menu dimmed and unable to open when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? Disabling.yes : nil)
  }

  /// This menu dimmed and unable to open, because of `reason`. A terminal draws nothing of
  /// the reason: put it beside the menu where a person needs to read it.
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
  @_spi(Kinds)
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
    button.role = triggerRole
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

  /// The trigger's key and the keys of the rows, and, while the menu is open, the keys that
  /// move in it, choose a row and close it.
  ///
  /// A menu scrolled out of sight has the keys of its rows alone: its list would open beside
  /// a trigger nobody sees.
  package var keyBindings: [KeyDeclaration] {
    let trigger = KeyPattern(chord: keys)
    if let laidOut, laidOut.visible.isEmpty {
      return MenuEvent.closedKeys(
        of: items, after: trigger.map { [$0] } ?? [],
        where: runs)
    }
    var declarations: [KeyDeclaration] = []
    if isShowing {
      func declare(
        _ key: KeyPattern, _ label: String, _ event: DescribedEvent,
        priority: KeyLegendPriority = .standard, isDrawn: Bool = false,
        isListed: Bool = true, actsOnce: Bool = false
      ) {
        guard !declarations.contains(where: { $0.key == key }) else {
          return
        }
        declarations.append(
          KeyDeclaration(
            key, label: label, event: event, priority: priority, isDrawn: isDrawn,
            isListed: isListed, actsOnce: actsOnce))
      }
      func move(_ step: MenuCursor.Step) -> DescribedEvent {
        OwnedMenuEvent.move(step).described
      }
      declare(KeyPattern(.up), wording.legend.move, move(.previous), priority: 520)
      declare(KeyPattern(.down), wording.legend.move, move(.next), priority: 520)
      declare(KeyPattern(.home), "first", move(.first), isListed: false)
      declare(KeyPattern(.end), "last", move(.last), isListed: false)
      if viewState.opensSubmenu(of: items) {
        declare(KeyPattern(.right), wording.legend.open, MenuEvent.into, priority: 510)
      }
      if viewState.showsSubmenu(of: items) {
        declare(KeyPattern(.left), wording.legend.back, MenuEvent.back, priority: 510)
      }
      // While a submenu shows, its layer declares Escape and hands it back to the menu:
      // routing offers it there first, so a legend must name that one.
      if !viewState.showsSubmenu(of: items) {
        declare(
          KeyPattern(.escape), wording.legend.close, MenuEvent.escape, priority: 530)
      }
      if let cursor = viewState.cursor {
        let choose = OwnedMenuEvent.select(cursor).described
        declare(
          KeyPattern(.enter), wording.legend.choose, choose, priority: 540, actsOnce: true
        )
        declare(
          KeyPattern(.character(" ")), wording.legend.choose, choose, isListed: false,
          actsOnce: true)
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
          key, facts.label, OwnedMenuEvent.select(facts.id).described, isDrawn: true,
          isListed: false, actsOnce: true)
      }
    }
    if let key = trigger, !declarations.contains(where: { $0.key == key }) {
      declarations.append(
        KeyDeclaration(
          key, label: title.map(wording.legend.buttonTitle) ?? wording.legend.menu,
          event: Button.click,
          isDrawn: true, isListed: !isShowing
        ))
    }
    if !isShowing {
      declarations += MenuEvent.closedKeys(
        of: items, after: declarations.map(\.key),
        where: runs)
    }
    return declarations
  }

  /// A menu scrolled out of sight keeps the keys of its rows, as a button keeps its key.
  package var keepsKeysWhileScrolledAway: Bool {
    true
  }

  /// The rows that have a key and run an act, each as a button that a container declares
  /// the key of while it does not draw this menu, with what a key legend lists the key as.
  /// A row with the key of the trigger is none.
  var keyedRows: [(button: Button, legend: MenuRowLegend?)] {
    let trigger = KeyPattern(chord: keys)
    return MenuState.leaves(under: items).compactMap { facts in
      guard let key = KeyPattern(chord: facts.keys), key != trigger
      else {
        return nil
      }
      var button = Button(facts.label) { run(facts) }
      button.keys = facts.keys
      button.disabled = disabled ?? (facts.isDisabled || !runs(facts) ? .yes : nil)
      return (button, facts.legend)
    }
  }

  /// The menu's keys, and those its rows show, disabled ones and those under them too.
  package var ownedKeys: [KeyPattern] {
    keyBindings.map(\.key)
      + MenuState.leaves(under: items).compactMap { KeyPattern(chord: $0.keys) }
  }

  package func reconcile(_ state: inout MenuState, isFocused: Bool) {
    // The last layout holds the environment the node has now, so content disabled around
    // an open menu closes it, as its own `disabled` does. Before the first layout only
    // its own `disabled` is known.
    let isDisabled =
      disabled != nil
      ? true : laidOut.map { disabled(in: $0.environment).disabled != nil }
    state.reconcile(
      items: items, isOpen: openBinding?.wrappedValue ?? isOpen,
      isBound: openBinding != nil, active: active, isDisabled: isDisabled)
  }

  package func receive(
    _ event: DescribedEvent, state: inout MenuState
  ) -> EventDisposition {
    guard disabled == nil else {
      return .ignored
    }
    // A surface draws its own popover, so its act runs a row whether or not this one's
    // state is open.
    if event.action != nil {
      guard let facts = MenuState.runnableRow(event, under: items) else {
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
      tellToggled(state.isOpen)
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

  /// Tells the program that a person opened or closed the menu.
  private func tellToggled(_ isOpen: Bool) {
    openBinding?.wrappedValue = isOpen
    toggled?(isOpen)
  }

  private func close(_ state: inout MenuState) {
    state.setOpen(false)
    tellToggled(false)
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

  /// Whether choosing the row of `facts` does something: it has an action, or a host is
  /// told of it.
  private func runs(_ facts: MenuRowFacts) -> Bool {
    acted != nil || rows.hasAction(facts.id)
  }

  private func run(_ facts: MenuRowFacts) {
    rows.run(facts.id)
    acted?(facts.id, facts.radio != nil ? true : facts.checked.map { !$0 })
  }
}
