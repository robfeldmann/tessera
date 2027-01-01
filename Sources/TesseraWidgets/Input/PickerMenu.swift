@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// The menu of a ``PickerControl``: its trigger, and the options it lists while it is open.
///
/// It knows its options by the texts a terminal that draws its own controls is sent, and
/// the picker gives each its value back. It has the menu's keys and presses, and keeps
/// whether it is open and its query.
///
/// A menu that loses focus, or is disabled while open, closes without calling `toggled`.
/// Closing drops the query: `edited` is called with the empty one as a person closes the
/// menu, or, when the menu closed without them, as they next open it, unless the program
/// has set another `query` since.
struct PickerMenu: Disablable {
  /// The current option; the trigger shows its placeholder without one that has a text.
  private(set) var chosen: PickerMenuValue?
  /// The options, in order, each with a text of its own.
  private(set) var options: [PickerMenuOption]
  /// The values behind the options, in their order, where a text alone does not tell one
  /// apart from another; empty where it does.
  private let identities: [PickerIdentity]
  /// The look a terminal that draws its own controls is asked for.
  let variant: PickerMenuVariant?
  let label: String?
  let placeholder: String?
  let controlSize: ControlSize?
  var disabled: Disabling?
  /// Whether the program shows the menu.
  let isOpen: Bool
  /// The option the program highlights.
  private(set) var active: PickerMenuValue?
  let isSearchable: Bool
  let query: String?
  /// The search caret, in UTF-16 units into the query.
  let cursor: Int?
  /// How many options exist in all, when only some of them are sent.
  let total: Int?
  /// The menu's text when it has no options.
  let emptyText: String?
  /// What takes the text of the option a person chooses, the current one too; `nil` when
  /// nothing can change the choice.
  let change: ((String) -> Void)?
  let toggled: ((Bool) -> Void)?
  let edited: ((String, Int) -> Void)?
  var viewState = PickerMenuState() {
    didSet {
      if !viewState.names.isEmpty, !identities.isEmpty {
        take(PickerNames(identities, keeping: viewState.names).texts)
      }
    }
  }
  var laidOut: LaidOutGeometry?
  /// The words of the environment the picker sits in.
  var wording = Wording()
  private let lists = PickerMenuList.Cache()

  /// The text of the current option.
  var selection: String? { chosen?.text }

  /// Whether the menu takes no input and stays shut.
  private var isInert: Bool {
    disabled != nil || change == nil
  }

  var body: some View {
    EnvironmentReader { environment in
      let drawn = disabled(in: environment)
      let isShowing = viewState.isOpen && !drawn.isInert
      let face = drawn.face(isShowing: isShowing, in: environment)
      let columns = laidOut?.size.columns ?? 0
      PickerMenuTrigger(face: face)
        .layer(
          isOpen: isShowing, policy: .exclusive,
          placement: .besideOwner(.below, alignment: .leading),
          closeEvent: { reason in
            reason == .escape ? MenuEvent.escape : MenuEvent.close
          },
          content: { drawn.ring(anchorColumns: columns, in: environment) }
        )
        .reasoned(drawn.disabled)
    }
  }

  init(
    chosen: PickerMenuValue?, options: [PickerMenuOption],
    identities: [PickerIdentity] = [],
    variant: PickerMenuVariant? = nil,
    label: String? = nil, placeholder: String? = nil, controlSize: ControlSize? = nil,
    disabled: Disabling? = nil, isOpen: Bool = false, active: PickerMenuValue? = nil,
    isSearchable: Bool = false, query: String? = nil, cursor: Int? = nil,
    total: Int? = nil, emptyText: String? = nil, change: ((String) -> Void)?,
    toggled: ((Bool) -> Void)? = nil, edited: ((String, Int) -> Void)? = nil
  ) {
    self.chosen = chosen
    self.options = options
    self.identities = identities
    self.variant = variant
    self.label = label
    self.placeholder = placeholder
    self.controlSize = controlSize
    self.disabled = disabled
    self.isOpen = isOpen
    self.active = active
    self.isSearchable = isSearchable
    self.query = query
    self.cursor = cursor
    self.total = total
    self.emptyText = emptyText
    self.change = change
    self.toggled = toggled
    self.edited = edited
  }
}

// MARK: - The names of the options

extension PickerMenu {
  /// Calls each option by the text of the same place in `texts`.
  private mutating func take(_ texts: [String]) {
    guard !identities.isEmpty else {
      return
    }
    for (index, text) in texts.enumerated() where text != options[index].value {
      options[index] = options[index].called(text)
    }
    chosen = chosen.map(named)
    active = active.map(named)
  }

  private func named(_ value: PickerMenuValue) -> PickerMenuValue {
    guard let index = identities.firstIndex(where: { $0.value.value == value.value })
    else {
      return value
    }
    return PickerMenuValue(value: value.value, text: options[index].value)
  }

  /// The text the program's picker knows the option called `text` by.
  private func given(_ text: String) -> String {
    guard !identities.isEmpty, let index = options.firstIndex(where: { $0.value == text })
    else {
      return text
    }
    return identities[index].text
  }
}

// MARK: - The options and the query

extension PickerMenu {
  /// Whether the query is typed at the head of the menu and not in the field.
  private var headsMenu: Bool {
    // A trigger as narrow as its value has no room to type in, and a wider one while it is
    // open would move what stands beside it.
    isSearchable && (variant == .quiet || controlSize == .sm)
  }

  private func queryText(_ state: PickerMenuState) -> String {
    query ?? state.query
  }

  /// The query as the text a person edits.
  private func queryEntry(_ state: PickerMenuState) -> TextEntry {
    var entry = TextEntry(queryText(state))
    entry.cursor = cursor
    return entry
  }

  /// The options the menu lists. A program that gives ``total`` matches them itself.
  private func list(_ state: PickerMenuState) -> PickerMenuList {
    lists.list(
      options,
      filter: isSearchable && total == nil ? queryText(state) : "")
  }

  /// The value of the option the cursor is on; `nil` when none can be chosen.
  private func cursorValue(in list: PickerMenuList, _ state: PickerMenuState) -> String? {
    list.cursor(at: state.highlighted).map { list.options[$0].value }
  }

  private func queryField(_ list: PickerMenuList, _ charset: Charset) -> QueryLine {
    let count = list.options.count
    return QueryLine(
      entry: queryEntry(viewState), state: viewState.entry,
      placeholder: placeholder ?? charset.spelled(wording.picker.search),
      count: total.map { wording.picker.matches(count, $0) } ?? "\(count)")
  }

  /// What the trigger shows while its menu shows or not.
  private func face(
    isShowing: Bool, in environment: EnvironmentValues
  ) -> PickerMenuFace {
    let option = selection.flatMap { value in
      options.first { $0.value == value }
    }
    return PickerMenuFace(
      label: label, icon: option?.icon,
      value: option?.title ?? selection ?? placeholder
        ?? environment.charset.spelled(wording.picker.select),
      isPlaceholder: selection == nil, isFocusable: takesFocus,
      isQuiet: variant == .quiet, isSmall: controlSize == .sm, isOpen: isShowing,
      disabled: disabled,
      query: isShowing && isSearchable && !headsMenu
        ? queryField(list(viewState), environment.charset) : nil)
  }

  private func ring(
    anchorColumns: Int, in environment: EnvironmentValues
  ) -> PickerMenuRing {
    let list = list(viewState)
    let marked = isSearchable ? queryText(viewState) : ""
    return PickerMenuRing(
      label: label ?? environment.commonProps.help ?? PickerControl.role,
      options: options,
      list: list, selection: selection, cursor: cursorValue(in: list, viewState),
      keyMoves: viewState.keyMoves, query: marked,
      isSearchable: isSearchable,
      head: headsMenu ? queryField(list, environment.charset) : nil,
      emptyText: emptyText
        ?? (marked.isEmpty ? wording.picker.noOptions : wording.picker.nothingFound),
      anchorColumns: anchorColumns)
  }
}

// MARK: - Keys and events

extension PickerMenu {
  private static let open = "open"
  private static let press = "press"
  private static let seek = "seek"

  /// The keys a searchable picker's open menu takes from its query.
  private static let menuKeys: [KeyCode] = [
    .up, .down, .enter, .escape, .pageUp, .pageDown,
  ]

  var takesFocus: Bool {
    change != nil
  }

  var pointerEvents: PointerInterest {
    change == nil ? [] : .presses
  }

  var stateDescription: [String: DescriptionValue] {
    var described: [String: DescriptionValue] = ["open": .bool(viewState.isOpen)]
    guard viewState.isOpen else {
      return described
    }
    if isSearchable {
      described.merge(queryEntry(viewState).stateDescription(viewState.entry)) { $1 }
      described["query"] = .string(queryText(viewState))
    }
    if let value = cursorValue(in: list(viewState), viewState) {
      described["active"] = .string(value)
    }
    return described
  }

  var keyBindings: [KeyDeclaration] {
    func declare(
      _ key: KeyPattern, _ label: String, _ event: DescribedEvent,
      priority: KeyLegendPriority = .standard, isListed: Bool = true,
      actsOnce: Bool = false
    ) -> KeyDeclaration {
      KeyDeclaration(
        key, label: label, event: event, priority: priority, isListed: isListed,
        actsOnce: actsOnce)
    }
    let space = KeyPattern(.character(" "))
    guard change != nil else {
      return []
    }
    guard viewState.isOpen else {
      let event = DescribedEvent(name: Self.open)
      return [
        declare(
          KeyPattern(.enter),
          isSearchable ? wording.legend.openOrSearch : wording.legend.open, event,
          priority: 550, actsOnce: true),
        declare(space, wording.legend.open, event, isListed: false, actsOnce: true),
        declare(KeyPattern(.down), wording.legend.open, event, isListed: false),
      ]
    }
    // The keys that move and choose are the ring's, which declares them while an option
    // shows.
    return [
      declare(KeyPattern(.escape), wording.legend.close, MenuEvent.escape, priority: 530)
    ]
  }

  /// The letter or digit `input` types.
  private static func typed(_ input: InputEvent) -> String? {
    guard case .key(let key) = input,
      case .insert(let text)? = TextEditKeys.command(for: key, rules: TextEditRules()),
      let first = text.first, first.isLetter || first.isNumber
    else {
      return nil
    }
    return text
  }

  /// A letter or a digit opens a closed searchable picker with it as the query, and moves
  /// the cursor of an open one without a search; an open query takes what edits it.
  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard !isInert else {
      return nil
    }
    if viewState.isOpen, isSearchable {
      if case .key(let key) = input, Self.menuKeys.contains(key.code) {
        return nil
      }
      return queryEntry(viewState).event(for: input, state: viewState.entry)
    }
    guard viewState.isOpen || isSearchable, let text = Self.typed(input) else {
      return nil
    }
    return DescribedEvent(
      name: viewState.isOpen ? Self.seek : Self.open, value: .string(text))
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard !isInert else {
      return nil
    }
    if viewState.isOpen {
      return place(for: pointer)
    }
    switch pointer.kind {
    case .press(.left):
      return DescribedEvent(name: Self.press)
    case .release(.left), .release(nil):
      let isClick =
        pointer.isOnPressedView
        && pointer.pressEvent == DescribedEvent(name: Self.press)
      return isClick ? DescribedEvent(name: Self.open) : nil
    default:
      return nil
    }
  }

  /// The place of the query's caret for a press on the field that holds it, on its label or
  /// icon as well. Any other press on the trigger of an open picker is the layer's, which
  /// closes.
  private func place(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .press(.left) = pointer.kind, pointer.isInside, isSearchable, !headsMenu
    else {
      return nil
    }
    let charset = pointer.environment.charset
    return queryField(list(viewState), charset).place(
      at: pointer.position.column - 1,
      room: PickerMenuTrigger.queryRoom(in: pointer.size.columns), label: label,
      icon: QueryLine.icon(charset))
  }

  func reconcile(_ state: inout PickerMenuState, isFocused: Bool) {
    guard !identities.isEmpty else {
      return settle(&state, isFocused: isFocused)
    }
    // The cursor stays on its option whatever the option is now called.
    let names = PickerNames(identities, keeping: state.names)
    state.names = names.memory
    state.highlighted = state.highlighted.map { names.renames[$0] ?? $0 }
    state.placedCursor = state.placedCursor.map { names.renames[$0] ?? $0 }
    var menu = self
    menu.take(names.texts)
    menu.settle(&state, isFocused: isFocused)
  }

  private func settle(_ state: inout PickerMenuState, isFocused: Bool) {
    // The last layout holds the environment the node has now, so content disabled around
    // an open menu closes it, as its own `disabled` does.
    let isDisabled =
      isInert
      ? true : laidOut.map { disabled(in: $0.environment).disabled != nil }
    if state.openProp != isOpen {
      state.openProp = isOpen
      // A menu already as the program says keeps its query and its cursor.
      if state.isOpen != isOpen {
        if isOpen {
          state.open(on: active, or: chosen)
        } else {
          drop(&state)
        }
      }
    }
    if state.wasFocused, !isFocused, state.isOpen {
      drop(&state)
    }
    state.wasFocused = isFocused
    guard state.isOpen else {
      return
    }
    guard isDisabled != true else {
      // One that never showed waits to be enabled.
      if state.isShown {
        drop(&state)
      }
      return
    }
    state.isShown = isDisabled == false
    if state.namesAnother(active: active) {
      state.follow(active)
    } else if let awaited = state.awaited,
      let named = [active, chosen].compactMap(\.self).first(where: {
        $0.value == awaited.value
      }),
      let text = named.text, text != awaited.text
    {
      state.follow(named)
    }
    queryEntry(state).reconcile(&state.entry, isFocused: true)
    keepPlace(&state)
    if isSearchable {
      state.shownQuery = queryText(state)
    }
  }

  /// Closes a menu where nothing can be reported, and keeps the query it dropped to report.
  func drop(_ state: inout PickerMenuState) {
    // The text the menu showed, which the program may have replaced in this same update, as
    // it may have taken the search away.
    if !state.shownQuery.isEmpty {
      state.droppedQuery = state.shownQuery
    }
    state.close()
  }

  /// Keeps the cursor's place when its option can no longer be chosen. An option the cursor
  /// was never on, as an `active` that has not arrived, is waited for.
  private func keepPlace(_ state: inout PickerMenuState) {
    guard let value = state.highlighted else {
      return
    }
    let list = list(state)
    if let place = list.place(of: value) {
      state.placedCursor = value
      state.cursorPlace = place
    } else if state.placedCursor == value {
      state.highlight(list.value(at: state.cursorPlace) ?? value)
    }
  }

  func receive(
    _ event: DescribedEvent, state: inout PickerMenuState
  ) -> EventDisposition {
    guard !isInert else {
      return .ignored
    }
    switch (event.name, event.value) {
    case (Self.press, nil):
      return .handled
    case (Self.open, let value):
      if !state.isOpen {
        open(&state)
        if case .string(let text)? = value {
          state.query = text
          // The cursor goes to the first match, as after any query.
          state.highlight(nil)
          // The letter is an edit of an empty query, so it can be taken back.
          let empty = TextEntry("")
          state.entry = TextEntryState(empty)
          _ = empty.receive(
            TextEntryEvent.edit(.insert(text)).described(isSecret: false),
            state: &state.entry)
          report(text, text.count, &state)
        }
      }
      return .handled
    case ("change", .string(let value)?):
      // A surface that draws the picker itself reports the value chosen on it.
      choose(value, &state)
      return .handled
    default:
      break
    }
    guard state.isOpen else {
      return .ignored
    }
    return receiveOpen(event, state: &state)
  }

  /// Takes an event of the open menu or of its query.
  private func receiveOpen(
    _ event: DescribedEvent, state: inout PickerMenuState
  ) -> EventDisposition {
    switch (event.name, event.value) {
    case (Self.seek, .string(let typed)?):
      let list = list(state)
      if let value = list.seek(typed, from: cursorValue(in: list, state)) {
        state.highlight(value)
        state.keyMoves &+= 1
      }
      return .handled
    case ("page", .integer(let rows)?):
      move(rows > 0 ? .pageDown(rows) : .pageUp(-rows), &state)
      return .handled
    case (MenuEvent.close.name, nil), (MenuEvent.escape.name, nil),
      (MenuEvent.lost.name, nil):
      close(&state)
      return .handled
    default:
      break
    }
    switch OwnedMenuEvent(event) {
    case .consume?:
      return .handled
    case .point(let value)?:
      state.highlight(value)
      return .handled
    case .select(let value)?:
      choose(value, &state)
      return .handled
    case .move(let step)?:
      move(RowMove(step), &state)
      return .handled
    case .toggle?, .more?:
      return .ignored
    case nil:
      return edit(by: event, &state)
    }
  }

  private func report(_ query: String, _ caret: Int, _ state: inout PickerMenuState) {
    state.droppedQuery = nil
    state.shownQuery = query
    edited?(query, caret)
  }

  private func open(_ state: inout PickerMenuState) {
    reportDropped(&state)
    state.open(on: active, or: chosen)
    state.keyMoves &+= 1
    toggled?(true)
  }

  private func close(_ state: inout PickerMenuState) {
    let shown = isSearchable ? queryText(state) : state.shownQuery
    state.close()
    if !shown.isEmpty {
      state.droppedQuery = shown
      reportDropped(&state)
    }
    toggled?(false)
  }

  /// Reports the query a menu closed on as gone. A menu that reports no query, as the one
  /// segments become, leaves that to the next one that does.
  private func reportDropped(_ state: inout PickerMenuState) {
    guard edited != nil, let dropped = state.droppedQuery else {
      return
    }
    // A program that has set another query since the menu closed keeps it.
    if query == nil || query == dropped {
      report("", 0, &state)
    }
    state.droppedQuery = nil
  }

  private func choose(_ value: String, _ state: inout PickerMenuState) {
    guard options.contains(where: { $0.value == value && !$0.isDisabled }) else {
      return
    }
    change?(given(value))
    if state.isOpen {
      close(&state)
    }
  }

  private func move(_ move: RowMove, _ state: inout PickerMenuState) {
    let list = list(state)
    if let value = list.target(move, from: cursorValue(in: list, state)) {
      state.highlight(value)
    }
    state.keyMoves &+= 1
  }

  /// Edits the query; a new text puts the cursor on its first match.
  private func edit(
    by event: DescribedEvent, _ state: inout PickerMenuState
  ) -> EventDisposition {
    guard isSearchable else {
      return .ignored
    }
    switch queryEntry(state).receive(event, state: &state.entry) {
    case .changed(let text):
      state.query = text
      state.highlight(nil)
      state.keyMoves &+= 1
      report(
        text, TextEditState.characters(before: state.entry.edit.cursor, in: text), &state)
      return .handled
    case .handled, .submitted:
      return .handled
    case .ignored:
      return .ignored
    }
  }
}

extension RowMove {
  fileprivate init(_ step: MenuCursor.Step) {
    self =
      switch step {
      case .first: .first
      case .last: .last
      case .next: .next
      case .previous: .previous
      }
  }
}
