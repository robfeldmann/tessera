@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// The kind `tabs`: labels, one of them selected. It is one of the two elements a
/// ``TabBarControl`` is sent as, and draws the bar's cells without its keys and menus.
package struct TabsElement: KindView {
  package static var role: String { "tabs" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.contents.tabs),
      KindProp("selection", \.contents.selection),
      KindProp("variant", \.contents.tabsVariant),
    ]
  }

  let contents: TabBarContents

  package var body: some View {
    TabBarCells(contents: contents, state: OwnedMenuState())
  }
}

/// The kind `nav`: entries with icons, counts and menus, one of them active. It is the
/// other element a ``TabBarControl`` is sent as.
package struct NavElement: KindView {
  package static var role: String { "nav" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.contents.entries),
      KindProp("active", \.contents.selection),
      KindProp("open", \.contents.open),
      KindProp("variant", \.contents.navVariant),
    ]
  }

  let contents: TabBarContents

  package var body: some View {
    TabBarCells(contents: contents, state: OwnedMenuState())
  }
}

/// What a tab bar remembers: its open menu and cursor, and the texts its entries were sent
/// as.
package struct TabBarState: Equatable, Sendable {
  var menu = OwnedMenuState()
  var names: [ValueKey: PickerName] = [:]
}

/// What a ``TabBar`` is once its style is known: the bar's cells, keys and menus.
///
/// It is one view whichever element it is sent as, so an open menu and its cursor stay
/// when a changed entry or style turns `tabs` into `nav`.
package struct TabBarControl: SizeAwareView, StyledView {
  /// The digit of `More`.
  private static var moreDigit: KeyPattern { KeyPattern(.character("0")) }

  /// The bar's entries under the texts they are sent as now.
  package private(set) var contents: TabBarContents
  /// The bar's entries under the texts the program's bar knows them by.
  private let program: TabBarContents
  /// What tells the entries and rows apart, empty while no label names one.
  private let identities: [PickerIdentity]
  /// The program's text by the one sent now, where the two differ.
  private var given: [String: String] = [:]
  private let choose: ((String) -> Void)?

  /// The words of the environment the view sits in.
  private var wording = Wording()
  private var mark = TabBarMark.drawn

  /// Where the bar was last laid out, which tells the keys the entries `More` holds, and
  /// whether the open menu's entry is in it.
  package var laidOut: LaidOutGeometry?

  /// What the bar keeps for itself, the open menu a person chose, the entries an open
  /// `More` holds, and the cursor; the graph holds it per node.
  package var viewState = TabBarState() {
    didSet {
      if !viewState.names.isEmpty, !identities.isEmpty {
        take(PickerNames(identities, keeping: viewState.names).texts)
      }
    }
  }

  package var viewDescription: ViewDescription {
    contents.isNavigation
      ? NavElement(contents: contents).viewDescription
      : TabsElement(contents: contents).viewDescription
  }

  private var menu: OwnedMenuModel {
    contents.menu
  }

  package var body: some View {
    let group = menu.openGroup(viewState.menu)
    let close = group.map { OwnedMenuModel.closing($0).described }
    TabBarCells(contents: contents, state: viewState.menu)
      .layer(
        isOpen: group != nil, policy: .exclusive,
        placement: .besideOwner(part: anchorPart(group.map(entryLabel)), .below),
        closeEvent: { _ in close ?? OwnedMenuEvent.consume.described },
        content: {
          if let group, let close {
            popover(of: group, dismiss: close)
          }
        })
  }

  /// Where the layer hangs depends on the bar's width while a menu is open.
  package var bodyReadsLaidOutSize: Bool {
    menu.openGroup(viewState.menu) != nil
  }

  /// The keys that choose an entry while no menu is open; while one is, the keys that move
  /// in it, choose a row and close it, the digit that opened it among them.
  package var declaredKeys: [KeyDeclaration] {
    guard !contents.isInert else {
      return []
    }
    guard let open = menu.openGroup(viewState.menu) else {
      return switch contents.keys.choice {
      case .brackets: bracketKeys
      case .digits: digitKeys + moreKey
      case .none: []
      }
    }
    var declarations = menu.keys(of: open, state: viewState.menu, wording: wording)
    guard contents.keys == .digits else {
      return declarations
    }
    // The digit closes the menu as Esc does; the legend leaves it out, since Esc's entry
    // stands for it.
    if open.isMore {
      declarations.append(
        KeyDeclaration(
          Self.moreDigit, label: wording.legend.close,
          event: OwnedMenuEvent.more(open: false, rows: []).described, isListed: false))
    } else if let position = contents.entries.prefix(9)
      .firstIndex(where: { $0.id == open.id })
    {
      declarations.append(
        KeyDeclaration(
          Self.digit(position), label: wording.legend.close,
          event: OwnedMenuEvent.toggle(open.id, open: false).described,
          isListed: false))
    }
    return declarations
  }

  /// `[` and `]`, which select the place before and after the selected one, while the
  /// program reads the choice.
  private var bracketKeys: [KeyDeclaration] {
    guard choose != nil, let previous = contents.place(-1), let next = contents.place(1)
    else {
      return []
    }
    return [("[" as Character, previous), ("]", next)].map { character, id in
      KeyDeclaration(
        KeyPattern(.character(character)), label: wording.legend.switchView,
        event: OwnedMenuEvent.select(id).described, priority: 540)
    }
  }

  /// A digit for each of the first nine entries: an entry's selects it while the program
  /// reads the choice, and the current entry's opens its menu, or, when it has none, is
  /// taken and does nothing, so the legend's one line for the digits stays true whichever
  /// entry is current. None when the bar has one entry and it has no menu, which no digit
  /// changes.
  private var digitKeys: [KeyDeclaration] {
    let entries = contents.entries
    guard entries.count > 1 || entries.contains(where: { !$0.items.isEmpty }) else {
      return []
    }
    return entries.prefix(9).enumerated().compactMap { position, entry in
      let event: OwnedMenuEvent
      switch (contents.isActive(entry), entry.items.isEmpty) {
      case (true, false): event = .toggle(entry.id, open: true)
      case _ where choose == nil: return nil
      case (false, _): event = .select(entry.id)
      case (true, true): event = .consume
      }
      return KeyDeclaration(
        Self.digit(position), label: wording.legend.switchSection, event: event.described)
    }
  }

  /// `0`, which opens `More` on the entries it holds at the width the bar was laid out at;
  /// none when every entry shows. It opens them where `More` itself has no room too, so no
  /// entry is out of reach.
  ///
  /// It ranks above a menu bar's F10 and below the keys that switch views and quit, so a key
  /// legend as narrow as the bar still names it: no digit stands on the bar itself.
  private var moreKey: [KeyDeclaration] {
    guard let laidOut else {
      return []
    }
    let plan = hitPlan(width: laidOut.size.columns, charset: laidOut.charset)
    guard !plan.hidden.isEmpty else {
      return []
    }
    return [
      KeyDeclaration(
        Self.moreDigit, label: wording.legend.moreTabs,
        event: OwnedMenuEvent.more(open: true, rows: hiddenIDs(of: plan)).described,
        priority: 535)
    ]
  }

  /// Presses and the entry under the pointer, and nothing on an inert bar.
  package var pointerInterest: PointerInterest {
    contents.isInert ? [] : [.hover, .presses]
  }

  package var stateDescription: [String: DescriptionValue] {
    guard let group = menu.openGroup(viewState.menu) else {
      return [:]
    }
    var described: [String: DescriptionValue] =
      group.isMore
      ? ["more": .list(group.rows.map(DescriptionValue.string))]
      : ["open": .string(group.id)]
    if let row = menu.cursorIndex(in: group, state: viewState.menu) {
      described["cursor"] = .string(group.rows[row])
    }
    return described
  }

  /// The bar of `contents`, which hands the id of what a person chooses to `choose`.
  init(
    _ contents: TabBarContents, identities: [PickerIdentity],
    choose: ((String) -> Void)?
  ) {
    self.contents = contents
    program = contents
    self.identities = identities
    self.choose = choose
  }

  /// The digit of the entry at `position`: `1` for the first.
  private static func digit(_ position: Int) -> KeyPattern {
    KeyPattern(.character(Character(String(position + 1))))
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
    mark = environment.kindLooks.tabBarMark
  }

  package func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart]
  {
    let plan = hitPlan(width: size.columns, charset: charset)
    let select = OwnedMenuEvent.select("").described.name
    return plan.entries.compactMap { placed -> DescribedPart? in
      guard
        let rect = OverflowItem.shownRect(
          column: placed.columns.lowerBound, width: placed.columns.count,
          within: size.columns)
      else {
        return nil
      }
      guard let index = placed.index else {
        return DescribedPart(
          role: "tab", label: wording.tabBar.more, rect: rect,
          props: [
            "count": .integer(plan.hidden.count), "more": .bool(true),
            "open": .bool(placed.isMenuOpen),
          ], leadsTo: contents.keys == .brackets ? select : nil)
      }
      let entry = contents.entries[index]
      var props: [String: DescriptionValue] = [
        "id": .string(entry.id), "active": .bool(placed.isActive),
      ]
      guard !entry.items.isEmpty else {
        return DescribedPart(role: "tab", label: entry.name, rect: rect, props: props)
      }
      props["open"] = .bool(placed.isMenuOpen)
      let hasKey = contents.keys == .brackets || contents.keys == .digits && index < 9
      return DescribedPart(
        role: "tab", label: entry.name, rect: rect, props: props,
        leadsTo: hasKey ? select : nil)
    }
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard pointer.kind == .press(.left), pointer.isInside, pointer.position.row == 0
    else {
      return nil
    }
    let plan = hitPlan(width: pointer.size.columns, charset: pointer.charset)
    guard
      let placed = plan.entries.first(where: {
        $0.columns.contains(pointer.position.column)
      })
    else {
      return nil
    }
    let openGroup = menu.openGroup(viewState.menu)
    let event: OwnedMenuEvent
    if let index = placed.index {
      let entry = contents.entries[index]
      event =
        entry.items.isEmpty
        ? .select(entry.id)
        : .toggle(entry.id, open: openGroup?.isMore == true || openGroup?.id != entry.id)
    } else {
      event =
        openGroup?.isMore == true
        ? .more(open: false, rows: [])
        : .more(open: true, rows: hiddenIDs(of: plan))
    }
    return event.described
  }

  /// The index of the entry under the pointer, one past the last for `More`.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    guard pointer.position.row == 0 else {
      return nil
    }
    return hitPlan(width: pointer.size.columns, charset: pointer.charset)
      .entries.first { $0.columns.contains(pointer.position.column) }
      .map { $0.index ?? contents.entries.count }
  }

  /// Choosing an entry acts for the app; opening or closing a menu does not.
  package func activates(by event: DescribedEvent) -> Bool {
    if case .select? = OwnedMenuEvent(event) {
      return true
    }
    return false
  }

  package func reconcile(_ state: inout TabBarState, isFocused: Bool) {
    var control = self
    if !identities.isEmpty {
      // An entry keeps its text as others come and go, so an open menu and its cursor
      // stay on what they were on.
      let names = PickerNames(identities, keeping: state.names)
      state.names = names.memory
      state.menu.rename(names.renames)
      control.take(names.texts)
    }
    state.menu = control.menu.reconciled(state.menu)
  }

  /// Sends the entries and rows as `texts`, in the order of `identities`.
  private mutating func take(_ texts: [String]) {
    var renamed: [String: String] = [:]
    given = [:]
    for (identity, text) in zip(identities, texts) where identity.text != text {
      renamed[identity.text] = text
      given[text] = identity.text
    }
    contents = program.renamed(renamed)
  }

  package func receive(
    _ event: DescribedEvent, state: inout TabBarState
  ) -> EventDisposition {
    guard !contents.isInert, let event = OwnedMenuEvent(event) else {
      return .ignored
    }
    let outcome = menu.applying(event, to: state.menu)
    guard outcome.isHandled else {
      return .ignored
    }
    state.menu = outcome.state
    if let id = outcome.selected {
      choose?(given[id] ?? id)
    }
    return .handled
  }

  /// The name of the entry the menu of `group` opens from.
  private func entryLabel(of group: OwnedMenuModel.Group) -> String {
    guard !group.isMore,
      let entry = contents.entries.first(where: { $0.id == group.id })
    else {
      return wording.tabBar.more
    }
    return entry.name
  }

  /// The layer's rows for `group`, which the pointer moves to and chooses. They hang from
  /// what the menu opens from, past the bar's line, or from the whole bar where that is not
  /// drawn.
  func popover(
    of group: OwnedMenuModel.Group, dismiss: DescribedEvent
  ) -> MenuPopover {
    let label = entryLabel(of: group)
    let rowsOver = anchorPart(label) == nil ? 0 : contents.rows(marked: mark) - 1
    let rows = contents.menuRows(of: group)
    let lines = rows.map { row in
      MenuLine(
        label: row.label,
        props: ["id": .string(row.id), "active": .bool(row.id == contents.selection)],
        point: OwnedMenuEvent.point(row.id).described,
        select: OwnedMenuEvent.select(row.id).described)
    }
    return MenuPopover(
      role: "tabMenuItem", label: label,
      rows: .owned(rows, cursor: menu.activeRow(viewState.menu)), lines: lines,
      gap: .above(rowsOver), dismiss: dismiss)
  }

  private func hiddenIDs(of plan: TabBarPlan) -> [String] {
    plan.hidden.map { contents.entries[$0].id }
  }

  private func hitPlan(width: Int, charset: Charset) -> TabBarPlan {
    TabBarPlan(
      contents, state: viewState.menu, width: width, mark: mark, charset: charset,
      wording: wording)
  }
}

/// The cells of a tab bar: its entries, and its line when it is underlined.
private struct TabBarCells: Equatable, LeafView {
  typealias Body = Never

  let contents: TabBarContents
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
        contents.entries.indices.contains($0) ? $0 : nil
      },
      roles: environment.styleRoles, charset: environment.charset
    ).render(in: &region, base: environment.defaultStyle)
  }

  private func plan(_ width: Int?, _ environment: EnvironmentValues) -> TabBarPlan {
    TabBarPlan(
      contents, state: state, width: width, mark: environment.kindLooks.tabBarMark,
      chip: environment.kindLooks.tabBarChip, charset: environment.charset,
      wording: environment.wording)
  }
}
