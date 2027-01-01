import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput

/// Where the list of a ``SearchPanelRing`` is scrolled to.
struct SearchPanelPosition: Equatable, Sendable {
  /// What the scroll last brought into view, and after which key.
  private struct Sight: Equatable {
    var row: String
    var keyMoves: Int
  }

  var scroll = ListScroll()
  /// The row last chosen or activated.
  var pressed: RowCursor.PressedRow?
  /// Where the column of scopes is scrolled to.
  var scopeScroll = ListScroll()
  private var shownScope: String?
  private var revealed: Sight?
  private var hasRevealed = false
  /// The line the row in ``revealed`` was on.
  private var line = 0
  private var visible = 0

  /// Brings the scope chosen into view when another is.
  mutating func reconcileScopes(_ plan: SearchPanelPlan) {
    let (count, visible) = (plan.scopes.count, plan.frame.scopes?.rows.count ?? 0)
    guard visible > 0 else {
      return
    }
    scopeScroll = scopeScroll.clamped(count: count, visible: visible)
    guard shownScope != plan.face.scope else {
      return
    }
    shownScope = plan.face.scope
    let line = plan.scopes.firstIndex { line in
      if case .scope(let place) = line {
        plan.face.scopes[place].id == shownScope
      } else {
        false
      }
    }
    if let line {
      scopeScroll = scopeScroll.revealing(line, count: count, visible: visible)
    }
  }

  /// Brings the selected row into view when another is, after a key and in a smaller
  /// window. It stays where it is on the screen when lines come or go over it.
  mutating func reconcile(_ face: SearchPanelFace, visible: Int) {
    let listing = face.listing
    let count = listing.lines.count
    let hasShrunk = visible < self.visible
    self.visible = visible
    guard let row = face.selected, let place = listing.place(of: row), visible > 0 else {
      revealed = nil
      scroll = scroll.clamped(count: count, visible: visible)
      return
    }
    let first = listing.line(of: place)
    let sight = Sight(row: row, keyMoves: face.keyMoves)
    if revealed == sight, !hasShrunk {
      scroll = ListScroll(offset: scroll.offset + first - line)
        .clamped(count: count, visible: visible)
    } else {
      if !hasRevealed {
        scroll = ListScroll(offset: first - (visible - 1) / 2)
      }
      // The last line first, so that a list too short for the row keeps its first.
      scroll = scroll.revealing(
        first + listing.linesPerRow - 1, count: count, visible: visible
      ).revealing(first, count: count, visible: visible)
    }
    line = first
    revealed = sight
    hasRevealed = true
  }
}

/// The ring of a ``SearchPanelControl`` over the page: it draws a ``SearchPanelFace``, scrolls it, and makes
/// keys and presses the events it hands to the picker, which decides what they do.
///
/// It keeps what depends on the room there is, and nothing the picker reports.
struct SearchPanelRing<Preview: View>: DescribedView, StatefulView, SizeAwareView,
  _ScrollEdgeHost
{
  typealias Position = SearchPanelPosition

  var face: SearchPanelFace

  private var wording: Wording { face.wording }

  var viewState = Position()
  var laidOut: LaidOutGeometry?
  /// Reads the scroll view of the preview, while it holds more than it shows.
  var edgeRide: (() -> _ScrollEdgeRide?)?

  private let preview: Preview

  var bodyReadsLaidOutSize: Bool { true }

  /// The menu over the sheet and what it asks for are the picker's.
  var handsDownDeclinedEvents: Bool { true }

  private var shownPlan: SearchPanelPlan? {
    laidOut.map { plan(in: $0.size, $0.environment) }
  }

  var body: some View {
    let shown = laidOut.map { shownFace(in: $0.size, $0.environment) } ?? face
    let menu = face.menu
    // The scroll view can take keys before it is known to have any use for them.
    let offersKeys =
      face.focus == .preview
      && laidOut.map { SearchPanelFrame(shown, size: $0.size).preview != nil } == true
    return EnvironmentReader { outer in
      SearchPanelCells(face: scrolled(face), ride: edgeRide).overlay {
        SearchPanelPreviewLayout(face: shown) {
          // The thumb on the ring shows that the preview scrolls, and whether it has
          // focus, whatever the views around the sheet say of indicators.
          ScrollViewport {
            Slot(preview).inert()
              .environment(
                \.askedScrollIndicatorVisibility, outer.askedScrollIndicatorVisibility
              )
              .environment(
                \.askedScrollIndicatorPlacement, outer.askedScrollIndicatorPlacement)
          }
          .offeringKeys(offersKeys)
          .scrollIndicators(.automatic)
          .scrollIndicatorPlacement(.border)
          .id(shown.selected)
          .hidden(!shown.showsRows)
        }
      }
      .layer(
        isOpen: menu != nil, policy: .exclusive,
        placement: .besideOwner(part: menu.map(anchorLabel), .below),
        closeEvent: { reason in
          reason == .escape ? MenuEvent.escape : MenuEvent.close
        },
        content: {
          MenuRing(
            label: menu.map { controlLabel($0.kind) } ?? "",
            levels: menu == nil
              ? []
              : [
                MenuLevel(
                  items: face.menuItems(in: outer.charset), cursor: menu?.cursor,
                  keyMoves: menu?.keyMoves ?? 0)
              ],
            isDense: false)
        })
    }
  }

  init(_ face: SearchPanelFace, preview: Preview) {
    self.face = face
    self.preview = preview
  }

  /// The face scrolled to where the sheet is.
  private func scrolled(_ face: SearchPanelFace) -> SearchPanelFace {
    var face = face
    face.scroll = viewState.scroll
    face.scopeScroll = viewState.scopeScroll
    return face
  }

  /// What the sheet draws at `size`.
  private func shownFace(
    in size: TerminalSize, _ environment: EnvironmentValues
  ) -> SearchPanelFace {
    scrolled(face).shown(in: size, previewScrolls: edgeRide?()?.rows.isEmpty == false)
  }

  /// What stands where in a sheet of `size`.
  private func plan(in size: TerminalSize, _ environment: EnvironmentValues)
    -> SearchPanelPlan
  {
    SearchPanelPlan(
      shownFace(in: size, environment), size: size, environment: environment)
  }

  func edgeInset(columns: Int, surfaceColumns: Int) -> Int {
    // The ring, and the blank inside it.
    2
  }

  /// The name of the control that opens the menu of `kind`, beside which it stands.
  private func controlLabel(_ kind: SearchPanelMenu.Kind) -> String {
    switch kind {
    case .head: shownPlan.map { face.controlName($0.frame) } ?? ""
    case .strip: face.wording.searchPanel.moreFilters
    case .tabs: face.wording.searchPanel.moreTabs
    }
  }

  /// The name of the part the menu that is open stands beside. A sheet of another size
  /// than it opened over that has other rows for it, and one that has none, make it no
  /// part's, so the layer asks to be closed. The program's data changes the rows of a menu
  /// that stays open.
  private func anchorLabel(_ menu: SearchPanelMenu) -> String {
    let isCurrent =
      shownPlan.map { plan in
        let rows = plan.menuRows(menu.kind)
        return rows == menu.rows || !rows.isEmpty && plan.size == menu.sheet
      } ?? true
    return isCurrent ? controlLabel(menu.kind) : ""
  }

  func reconcile(_ state: inout Position, isFocused: Bool) {
    guard let plan = shownPlan else {
      return
    }
    state.reconcile(face, visible: plan.showsRows ? plan.lineRows.count : 0)
    state.reconcileScopes(plan)
  }

  func receive(_ event: DescribedEvent, state: inout Position) -> EventDisposition {
    guard face.menu == nil else {
      return .ignored
    }
    // Which row a click acts on, a branch it folds included.
    if event.name == "select" || event.name == "activate" || event.name == "fold",
      case .string(let id)? = event.value,
      let place = face.listing.place(of: id)
    {
      state.pressed = RowCursor.PressedRow(
        place: place, key: ValueKey(value: AnyHashable(id)))
    }
    switch SearchPanelEvent(event) {
    case .hold?:
      return .handled
    case .scroll(let lines)?:
      if let plan = shownPlan {
        state.scroll = state.scroll.scrolled(
          by: lines, count: face.listing.lines.count, visible: plan.lineRows.count)
      }
      return .handled
    case .scrollScopes(let lines)?:
      if let plan = shownPlan {
        state.scopeScroll = state.scopeScroll.scrolled(
          by: lines, count: plan.scopes.count,
          visible: plan.frame.scopes?.rows.count ?? 0)
      }
      return .handled
    default:
      return .ignored
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

// MARK: - Keys

extension SearchPanelRing {
  var viewDescription: ViewDescription {
    ViewDescription(role: "pickerSheet", label: face.title?.labelText)
  }

  var declaredKeys: [KeyDeclaration] {
    guard let plan = shownPlan else {
      return []
    }
    if let confirm = face.confirm {
      // A narrow legend keeps the safe answer longest, then `y`, then the arrows.
      let keep = Self.key(
        KeyPattern(.escape), wording.legend.keep, .confirm(isOK: false), priority: 520,
        actsOnce: true)
      guard plan.confirmRow != nil else {
        return [keep]
      }
      let yes = confirm.label ?? wording.legend.remove
      let isYes = face.answer == .yes
      let other = SearchPanelEvent.answer(isYes ? .keep : .yes)
      return [
        Self.key(
          KeyPattern(.enter), isYes ? yes : wording.legend.keep, .confirm(isOK: isYes),
          priority: 520, actsOnce: true, waitsForPause: true),
        Self.key(
          KeyPattern(.character("y")), yes, .confirm(isOK: true), priority: 510,
          // A button too narrow for its key leaves it to the legend.
          isDrawn: plan.buttons.contains {
            $0.target == .confirm(isOK: true) && !$0.hidesKeys
          }, actsOnce: true),
        Self.key(KeyPattern(.left), wording.legend.move, .answer(.keep)),
        Self.key(KeyPattern(.right), wording.legend.move, .answer(.yes)),
        keep,
        Self.key(KeyPattern(.tab), wording.legend.next, other, isListed: false),
        Self.key(
          KeyPattern(.tab, modifiers: .shift), wording.legend.next, other, isListed: false
        ),
      ]
    }
    if let menu = face.menu {
      return menuKeys(menu)
    }
    // The keys of the part with focus come first, then those of the actions, which come
    // before those of the rows and Tab.
    var keys = partKeys(plan) + actionKeys(plan)
    if plan.showsRows, plan.face.focus == .list {
      keys += rowKeys(plan)
    }
    if face.focus != .list, plan.face.focus == .list {
      keys += editKeys(plan)
    }
    keys += focusKeys(plan)
    keys.append(
      Self.key(
        KeyPattern(.escape), wording.legend.close, .close, isListed: false, actsOnce: true
      ))
    return keys
  }

  /// The keys the picker declares, and those of every action, which it draws whether the
  /// action is disabled and while a question or a menu takes the keys.
  var ownedKeys: [KeyPattern] {
    guard shownPlan != nil else {
      return []
    }
    return declaredKeys.map(\.key)
      + face.actions.compactMap { $0.pattern(whileTyping: false) }
  }

  private static func key(
    _ key: KeyPattern, _ label: String, _ event: SearchPanelEvent,
    priority: KeyLegendPriority = .standard,
    isListed: Bool = true, isDrawn: Bool = false, actsOnce: Bool = false,
    waitsForPause: Bool = false
  ) -> KeyDeclaration {
    KeyDeclaration(
      key, label: label, event: event.described, priority: priority, isDrawn: isDrawn,
      isListed: isListed, actsOnce: actsOnce, waitsForPause: waitsForPause)
  }

  private func menuKeys(_ menu: SearchPanelMenu) -> [KeyDeclaration] {
    func key(
      _ code: KeyCode, _ label: String, _ event: DescribedEvent,
      priority: KeyLegendPriority = .standard, actsOnce: Bool = false
    ) -> KeyDeclaration {
      KeyDeclaration(
        KeyPattern(code), label: label, event: event, priority: priority,
        isListed: priority > .standard, actsOnce: actsOnce)
    }
    var keys = [
      key(
        .up, wording.legend.move, OwnedMenuEvent.move(.previous).described, priority: 520),
      key(
        .down, wording.legend.move, OwnedMenuEvent.move(.next).described, priority: 520),
      key(.home, "first", OwnedMenuEvent.move(.first).described),
      key(.end, "last", OwnedMenuEvent.move(.last).described),
      key(.escape, wording.legend.close, MenuEvent.escape, priority: 530, actsOnce: true),
    ]
    if let cursor = menu.cursor {
      let choose = OwnedMenuEvent.select(cursor).described
      keys.append(
        key(.enter, wording.legend.choose, choose, priority: 540, actsOnce: true))
      keys.append(key(.character(" "), wording.legend.choose, choose, actsOnce: true))
    }
    return keys
  }

  private func openMenu(
    _ kind: SearchPanelMenu.Kind, _ plan: SearchPanelPlan
  ) -> SearchPanelEvent {
    .openMenu(kind, rows: plan.menuRows(kind), sheet: plan.size)
  }

  /// The keys of the part with focus that is not the rows. A preview has none: the scroll
  /// view it is in takes the keys nothing else does.
  private func partKeys(_ plan: SearchPanelPlan) -> [KeyDeclaration] {
    if plan.frame.hasControl, plan.face.focus == plan.frame.controlPart {
      let open = openMenu(.head, plan)
      let label =
        plan.frame.hasScopesInHead
        ? wording.legend.scopes
        : wording.legend.buttonTitle(face.controlName(plan.frame))
      return [
        Self.key(KeyPattern(.enter), label, open, priority: 540),
        Self.key(KeyPattern(.down), label, open, isListed: false),
      ]
    }
    switch plan.face.focus {
    case .list, .menu, .preview:
      return []
    case .scopes:
      return [
        Self.key(
          KeyPattern(.up), wording.legend.switchScope, .stepScope(-1), priority: 520,
          isListed: face.canSwitchScope),
        Self.key(
          KeyPattern(.down), wording.legend.switchScope, .stepScope(1), priority: 520,
          isListed: face.canSwitchScope),
      ]
    case .strip:
      let hasMore = plan.strip.more != nil
      // Left from the control after the chips goes to the one beside it, whichever chip
      // the keys were on last.
      let back: SearchPanelEvent =
        if plan.isOnStripMore, let last = plan.strip.cells.last {
          .leaveStripMore(last.id)
        } else {
          .stepChip(-1, hasMore: hasMore)
        }
      let steps = [
        Self.key(KeyPattern(.left), wording.legend.move, back, priority: 520),
        Self.key(
          KeyPattern(.right), wording.legend.move, .stepChip(1, hasMore: hasMore),
          priority: 520),
      ]
      guard plan.isOnStripMore else {
        return steps + [
          Self.key(
            KeyPattern(.character(" ")), wording.legend.turnOnOrOff, .toggle(nil),
            priority: 540, actsOnce: true),
          Self.key(
            KeyPattern(.enter), wording.legend.turnOnOrOff, .toggle(nil), isListed: false,
            actsOnce: true),
        ]
      }
      let open = openMenu(.strip, plan)
      return steps + [
        Self.key(KeyPattern(.enter), wording.legend.moreFilters, open, priority: 540),
        Self.key(KeyPattern(.down), wording.legend.moreFilters, open, isListed: false),
        Self.key(
          KeyPattern(.character(" ")), wording.legend.moreFilters, open, isListed: false),
      ]
    case .tabs:
      return [
        Self.key(
          KeyPattern(.left), wording.legend.switchTab, .stepTab(-1), priority: 520,
          isListed: face.canSwitchTab),
        Self.key(
          KeyPattern(.right), wording.legend.switchTab, .stepTab(1), priority: 520,
          isListed: face.canSwitchTab),
      ]
    }
  }

  /// Tab and Shift-Tab, but for one that is an action's.
  private func focusKeys(_ plan: SearchPanelPlan) -> [KeyDeclaration] {
    let parts = plan.frame.parts
    guard parts.count > 1 else {
      return []
    }
    let (next, last) = (KeyPattern(.tab), KeyPattern(.tab, modifiers: .shift))
    let focus = plan.face.focus
    return [
      Self.key(
        next, wording.legend.nextPart, .focus(focus.following(by: 1, in: parts)),
        priority: 510),
      Self.key(
        last, "last part", .focus(focus.following(by: -1, in: parts)), isListed: false),
    ].filter { key in
      !face.actions.contains {
        $0.disabled == nil && $0.pattern(whileTyping: false) == key.key
      }
    }
  }

  /// The keys of the actions, the first to be asked.
  private func actionKeys(_ plan: SearchPanelPlan) -> [KeyDeclaration] {
    let isTyping = face.query != nil && plan.face.focus == .list
    return face.actions.compactMap { action in
      guard action.disabled == nil, let pattern = action.pattern(whileTyping: isTyping)
      else {
        return nil
      }
      let isDrawn = plan.buttons.contains {
        $0.target == .action(action.id) && !$0.hidesKeys
      }
      return Self.key(
        pattern, wording.legend.buttonTitle(action.label ?? action.id),
        action.closes ? .close : .action(action.id), priority: 530, isDrawn: isDrawn,
        actsOnce: true)
    }
  }

  /// The keys that edit the query while the rows have the focus of a part with no room: the
  /// picker cannot tell that they do, and takes only what types a letter.
  private func editKeys(_ plan: SearchPanelPlan) -> [KeyDeclaration] {
    guard let query = face.query else {
      return []
    }
    var patterns =
      TextEditKeys.bindings(for: query.entry.rules).map(\.key)
      + TextEditKeys.historyKeys.map(\.key)
      + face.actions.compactMap { $0.pattern(whileTyping: false) }
    patterns.append(KeyPattern(.character(" ")))
    return patterns.compactMap { pattern in
      let key = Key(code: pattern.code, modifiers: pattern.modifiers)
      return plan.face.edit(for: .key(key)).map {
        KeyDeclaration(pattern, label: "edit", event: $0, isListed: false)
      }
    }
  }

  private func rowKeys(_ plan: SearchPanelPlan) -> [KeyDeclaration] {
    let page = max(plan.lineRows.count / face.listing.linesPerRow, 1)
    var keys = [
      Self.key(
        KeyPattern(.up), wording.legend.move, .move(-1), priority: 520,
        isListed: face.canMove),
      Self.key(
        KeyPattern(.down), wording.legend.move, .move(1), priority: 520,
        isListed: face.canMove),
      Self.key(
        KeyPattern(.enter), wording.legend.choose, .activate(nil), priority: 540,
        isListed: face.canChoose, actsOnce: true),
      Self.key(KeyPattern(.pageUp), wording.legend.page, .move(-page), isListed: false),
      Self.key(KeyPattern(.pageDown), wording.legend.page, .move(page), isListed: false),
    ]
    if face.listing.shape.layout == .tree, face.query?.entry.text.isEmpty ?? true {
      keys.append(
        Self.key(
          KeyPattern(.right), wording.legend.openBranch, .expand, priority: 510,
          isListed: face.canGoIn))
      keys.append(
        Self.key(
          KeyPattern(.left), wording.legend.closeBranch, .collapse, priority: 510,
          isListed: face.canGoOut))
    }
    let ends: [(KeyCode, String, Int)] = [
      (.home, "first", -Int.max), (.end, "last", Int.max),
    ]
    for (code, label, rows) in ends {
      keys.append(
        Self.key(
          KeyPattern(code, modifiers: .control), label, .move(rows), isListed: false))
      if face.query == nil {
        keys.append(Self.key(KeyPattern(code), label, .move(rows), isListed: false))
      }
    }
    return keys
  }
}

// MARK: - Pointer

extension SearchPanelRing {
  var pointerInterest: PointerInterest {
    [.hover, .presses, .wheel]
  }

  func hoverPart(at pointer: PointerEvent) -> Int? {
    let plan = plan(in: pointer.size, pointer.environment)
    guard let target = plan.target(at: pointer.position) else {
      return nil
    }
    switch target {
    case .folder(let place), .row(let place):
      return face.listing.row(at: place).disabled == nil
        ? target.hoverPart(in: face) : nil
    default:
      return target.hoverPart(in: face)
    }
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let plan = plan(in: pointer.size, pointer.environment)
    let target = pointer.isInside ? plan.target(at: pointer.position) : nil
    switch pointer.kind {
    case .press(.left):
      return press(target, pointer, plan)
    case .release(.left), .release(nil):
      return target.flatMap { release($0, pointer) }?.described
    case .scroll(let direction) where direction == .up || direction == .down:
      let (column, row) = (pointer.position.column, pointer.position.row)
      let lines = direction == .down ? ListScroll.wheelRows : -ListScroll.wheelRows
      if plan.frame.scopes?.contains(column, row) == true {
        return SearchPanelEvent.scrollScopes(lines).described
      }
      return plan.showsRows && plan.list.contains(column, row)
        ? SearchPanelEvent.scroll(lines).described : nil
    default:
      return nil
    }
  }

  /// Whether `pointer` is the rest of a click whose row has left.
  private func hasLostPressedRow(_ pointer: PointerEvent) -> Bool {
    let listing = face.listing
    return viewState.pressed?.hasLeft(pointer) { place in
      place < listing.rows.count
        ? ValueKey(value: AnyHashable(listing.row(at: place).id)) : nil
    } == true
  }

  private func press(
    _ target: SearchPanelTarget?, _ pointer: PointerEvent, _ plan: SearchPanelPlan
  ) -> DescribedEvent {
    switch target {
    // The rest of a click whose row has left acts on nothing, whatever row is under it now.
    case .row? where hasLostPressedRow(pointer),
      .folder? where hasLostPressedRow(pointer):
      return SearchPanelEvent.hold("").described
    case .row(let place)?:
      let id = face.listing.row(at: place).id
      let isSecond =
        pointer.environment.rowActivation == .secondPress && pointer.clickCount == 2
      return (isSecond ? SearchPanelEvent.activate(id) : .select(id)).described
    case .query?:
      if let query = face.query {
        let room = plan.queryColumns
        return query.place(
          at: pointer.position.column - room.lowerBound, room: room.count)
      }
    case .chip(let id)?:
      return SearchPanelEvent.toggle(id).described
    case .folder(let place)?:
      return SearchPanelEvent.fold(face.listing.row(at: place).id).described
    case .moreChips?:
      return openMenu(.strip, plan).described
    case .moreTabs?:
      return openMenu(.tabs, plan).described
    case .part(let part)?:
      return SearchPanelEvent.focus(part).described
    case .scope(let id)?:
      return SearchPanelEvent.scope(id).described
    case .control?:
      return openMenu(.head, plan).described
    case .tab(let id)?:
      return SearchPanelEvent.tab(id).described
    case .confirm? where face.isAskedByAction && pointer.isTooSoonToAnswer:
      var refused = SearchPanelEvent.hold("").described
      refused.isTooSoon = true
      return refused
    case let button?:
      return SearchPanelEvent.hold(button.name).described
    case nil:
      break
    }
    return SearchPanelEvent.hold("").described
  }

  /// What letting go on `target` does, when it was pressed too.
  private func release(_ target: SearchPanelTarget, _ pointer: PointerEvent)
    -> SearchPanelEvent?
  {
    if case .row(let place) = target {
      let id = face.listing.row(at: place).id
      return pointer.environment.rowActivation == .firstPress
        && pointer.pressEvent == SearchPanelEvent.select(id).described
        ? .activate(id) : nil
    }
    guard pointer.pressEvent == SearchPanelEvent.hold(target.name).described else {
      return nil
    }
    switch target {
    case .action(let id): return .action(id)
    case .clear: return .clear
    case .confirm(let isOK): return .confirm(isOK: isOK)
    case .escape: return .close
    case .chip, .control, .folder, .moreChips, .moreTabs, .part, .query, .row, .scope,
      .tab:
      return nil
    }
  }
}

extension SearchPanelTarget {
  /// The name by which a release is told to be on the button that was pressed, empty for
  /// what acts on the press.
  fileprivate var name: String {
    switch self {
    case .action(let id): "action:\(id)"
    case .clear: "clear"
    case .confirm(let isOK): isOK ? "ok" : "cancel"
    case .escape: "esc"
    case .chip, .control, .folder, .moreChips, .moreTabs, .part, .query, .row, .scope,
      .tab:
      ""
    }
  }
}

// MARK: - Description

extension SearchPanelRing {
  private static func part(
    _ role: String, _ label: String, columns: Range<Int>, row: Int, rows: Int = 1,
    props: [String: DescriptionValue], takesPress: Bool = true
  ) -> DescribedPart {
    DescribedPart(
      role: role, label: label,
      rect: Rect(
        column: columns.lowerBound, row: row, columns: columns.count, rows: rows),
      props: props, press: takesPress ? .middle : .nowhere)
  }

  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart] {
    guard size.columns > 2, size.rows > 1, let environment = laidOut?.environment else {
      return []
    }
    let plan = plan(in: size, environment)
    // The controls that open a menu come first: a menu stands beside the first part with
    // its name.
    var parts = controlParts(plan) + scopeParts(plan)
    if plan.showsRows {
      for index in plan.linesInSight {
        guard case .row(let place, part: 0) = face.listing.lines[index].content else {
          continue
        }
        let item = face.listing.row(at: place)
        let row = plan.lineRows.lowerBound + index - plan.linesInSight.lowerBound
        var props: [String: DescriptionValue] = [
          "id": .string(item.id), "selected": .bool(item.id == face.selected),
          "disabled": .bool(item.disabled != nil),
        ]
        if let isOpen = face.listing.isOpen(at: place) {
          props["open"] = .bool(isOpen)
        }
        parts.append(
          Self.part(
            "pickerRow", item.label.labelText ?? item.id, columns: plan.list.columns,
            row: row,
            rows: min(face.listing.linesPerRow, plan.lineRows.upperBound - row),
            props: props, takesPress: face.confirm == nil))
      }
    }
    if let escape = plan.escape {
      parts.append(
        Self.part(
          "pickerButton", wording.overlay.close, columns: escape, row: 0,
          props: ["disabled": .bool(false)]))
    }
    for button in plan.buttons {
      parts.append(
        Self.part(
          "pickerButton", button.button.title ?? "", columns: button.columns,
          row: button.row, props: ["disabled": .bool(!button.isEnabled)],
          takesPress: button.isEnabled))
    }
    return parts
  }

  /// The control in the head, the tabs with `More`, and the chips with their control.
  private func controlParts(_ plan: SearchPanelPlan) -> [DescribedPart] {
    var parts: [DescribedPart] = []
    if let columns = plan.control {
      parts.append(
        Self.part(
          "pickerMenu", face.controlName(plan.frame), columns: columns, row: 0,
          props: ["open": .bool(face.menu?.kind == .head)]))
    }
    if let row = plan.frame.tabsRow {
      if let more = plan.tabs.cells.first(where: { $0.place == nil }) {
        parts.append(
          Self.part(
            "pickerMenu", controlLabel(.tabs), columns: more.columns, row: row,
            props: ["open": .bool(face.menu?.kind == .tabs)]))
      }
      for cell in plan.tabs.cells {
        guard let tab = cell.place.map({ face.tabs[$0] }) else {
          continue
        }
        parts.append(
          Self.part(
            "pickerTab", tab.label.labelText ?? tab.id, columns: cell.columns, row: row,
            props: ["id": .string(tab.id), "selected": .bool(tab.id == face.tab)]))
      }
    }
    if let row = plan.frame.stripRow, let strip = face.strip {
      for cell in plan.strip.cells {
        let item = strip.items[cell.place]
        parts.append(
          Self.part(
            "pickerChip", item.label.labelText ?? item.id, columns: cell.columns,
            row: row,
            props: ["id": .string(item.id), "on": .bool(item.isOn)]))
      }
      if let more = plan.strip.more {
        parts.append(
          Self.part(
            "pickerMenu", controlLabel(.strip), columns: more.columns, row: row,
            props: ["open": .bool(face.menu?.kind == .strip)]))
      }
    }
    return parts
  }

  private func scopeParts(_ plan: SearchPanelPlan) -> [DescribedPart] {
    guard let area = plan.frame.scopes else {
      return []
    }
    let sight = plan.scopesInSight
    return sight.compactMap { line in
      guard case .scope(let place) = plan.scopes[line] else {
        return nil
      }
      let scope = face.scopes[place]
      return Self.part(
        "pickerScope", scope.label.labelText ?? scope.id, columns: area.columns,
        row: area.rows.lowerBound + line - sight.lowerBound,
        props: [
          "id": .string(scope.id), "selected": .bool(scope.id == face.scope),
          "disabled": .bool(scope.disabled != nil),
        ], takesPress: scope.disabled == nil)
    }
  }
}

/// Gives the preview of a ``SearchPanelRing`` the room the frame has for one, a blank column at
/// both sides.
private struct SearchPanelPreviewLayout: Equatable, Layout {
  let face: SearchPanelFace
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let area = SearchPanelFrame(face, size: bounds.size).preview
    for subview in subviews {
      subview.place(
        at: TerminalPosition(
          column: bounds.origin.column + (area.map { $0.columns.lowerBound + 1 } ?? 0),
          row: bounds.origin.row + (area?.rows.lowerBound ?? 0)),
        proposal: ProposedSize(
          width: area.map { max($0.columns.count - 2, 0) } ?? 0,
          height: area?.rows.count ?? 0))
    }
  }
}
