import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// Chooses one of several options from a drop-down menu (`select`); a search field can be
/// added to filter them.
///
/// The trigger is one row that takes focus. Enter, Space, the down arrow or a click opens
/// its menu under it, or above it where there is no room below, and the menu takes every
/// key: the arrows and the page keys move the cursor, Enter or a press chooses, and Escape
/// or a press outside closes it. ``search(_:)`` makes what a person types a query that
/// narrows the options.
///
/// The value is the program's: a choice shows when the program answers
/// ``onChange(_:)`` with it. ``open(_:)`` wins over what the person did when its value
/// changes. A select that loses focus, or is disabled while open, closes without calling
/// ``onToggle(_:)``.
///
/// Closing drops the query. ``onEdit(_:)`` is called with the empty one as a person closes
/// the menu, or, when the menu closed without them, as they next open it, unless the
/// program has set another ``query(_:)`` since.
@_spi(Kinds) public struct Select: Disablable, InteractiveKind, SizeAwareView {
  package static var role: String { "select" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("selection", \.selection),
      KindProp("options", \.options),
      KindProp("variant", \.variant),
      KindProp("label", \.label),
      KindProp("placeholder", \.placeholder),
      KindProp("controlSize", \.controlSize),
      KindProp("disabled", \.disabled),
      KindProp("open", \.isOpen),
      KindProp("active", \.active),
      KindProp("search", \.isSearchable),
      KindProp("query", \.query),
      KindProp("cursor", \.cursor),
      KindProp("total", \.total),
      KindProp("emptyText", \.emptyText),
    ]
  }

  /// The value of the current option; the trigger shows its placeholder without one.
  public var selection: String?
  /// The options, in order, each with a value of its own.
  public var options: [SelectOption] {
    didSet { lists = SelectList.Cache() }
  }
  /// The select's look.
  public var variant: SelectVariant?
  /// A quiet caption shown on the closed select, ahead of the chosen option.
  public var label: String?
  /// Stand-in text: on the closed select while nothing is chosen, and in the search line
  /// while it is empty.
  public var placeholder: String?
  /// The select's size.
  public var controlSize: ControlSize?
  /// Whether the select is dimmed and inert, and why.
  public var disabled: Disabling?
  /// Whether the menu shows.
  public var isOpen = false
  /// The value of the highlighted option.
  public var active: String?
  /// Whether the select is a combobox with a search line.
  public var isSearchable = false
  /// The text drawn in the search line.
  public var query: String?
  /// The search caret, in UTF-16 units into the query.
  public var cursor: Int?
  /// How many options exist in all, when only some of them are sent.
  public var total: Int?
  /// The menu's text when it has no options.
  public var emptyText: String?
  package var viewState = SelectState()
  package var laidOut: LaidOutGeometry?
  private var changed: ((String) -> Void)?
  private var toggled: ((Bool) -> Void)?
  private var edited: ((String, Int) -> Void)?
  private var lists = SelectList.Cache()

  public var body: some View {
    EnvironmentReader { environment in
      let drawn = disabled(in: environment)
      let isShowing = viewState.isOpen && drawn.disabled == nil
      let face = drawn.face(isShowing: isShowing, in: environment)
      let columns = laidOut?.size.columns ?? 0
      SelectTrigger(face: face)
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

  /// A select of `options`, in order, whose current value is `selection`.
  public init(_ options: [SelectOption], selection: String? = nil) {
    self.options = options
    self.selection = selection
  }

  /// This select with `label` muted before its value on the trigger.
  public func label(_ label: String) -> Self {
    setting(\.label, label)
  }

  /// This select showing `placeholder` on its trigger without a value, and on its search
  /// line without a query. A searchable select's placeholder is worded for both.
  public func placeholder(_ placeholder: String) -> Self {
    setting(\.placeholder, placeholder)
  }

  /// This select's look.
  public func variant(_ variant: SelectVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This select's size.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size)
  }

  /// This select dimmed and inert when `disabled` is true.
  public func disabled(_ disabled: Bool = true) -> Self {
    setting(\.disabled, disabled ? .yes : nil)
  }

  /// This select dimmed and inert, with `reason` under its trigger.
  public func disabled(reason: String) -> Self {
    setting(\.disabled, .reason(reason))
  }

  /// This select with its menu showing when `on` is true.
  public func open(_ on: Bool = true) -> Self {
    setting(\.isOpen, on)
  }

  /// This select with the option whose value is `value` highlighted.
  public func active(_ value: String?) -> Self {
    setting(\.active, value)
  }

  /// This select a combobox with a search line when `search` is true.
  public func search(_ search: Bool = true) -> Self {
    setting(\.isSearchable, search)
  }

  /// This select with `query` drawn in its search line.
  public func query(_ query: String) -> Self {
    setting(\.query, query)
  }

  /// This select with the search caret at `cursor` UTF-16 units into the query.
  public func cursor(_ cursor: Int) -> Self {
    setting(\.cursor, cursor)
  }

  /// This select counting `total` options in the whole set.
  public func total(_ total: Int) -> Self {
    setting(\.total, total)
  }

  /// This select showing `text` in its menu when it has no options.
  public func emptyText(_ text: String) -> Self {
    setting(\.emptyText, text)
  }

  /// This select calling `perform` with the value a person chooses, when it is another
  /// than the current one.
  public func onChange(_ perform: @escaping (String) -> Void) -> Self {
    var copy = self
    copy.changed = perform
    return copy
  }

  /// This select calling `perform` with whether its menu is now open, when a person opens
  /// or closes it.
  public func onToggle(_ perform: @escaping (Bool) -> Void) -> Self {
    var copy = self
    copy.toggled = perform
    return copy
  }

  /// This select calling `perform` with the query and the place of its caret, counted in
  /// characters, for each change a person makes to it.
  public func onEdit(_ perform: @escaping (String, Int) -> Void) -> Self {
    var copy = self
    copy.edited = perform
    return copy
  }
}

// MARK: - The options and the query

extension Select {
  /// Whether the query is typed at the head of the menu and not in the field.
  private var headsMenu: Bool {
    // A trigger as narrow as its value has no room to type in, and a wider one while it is
    // open would move what stands beside it.
    isSearchable && (variant == .quiet || controlSize == .sm)
  }

  private func queryText(_ state: SelectState) -> String {
    query ?? state.query
  }

  /// The query as the text a person edits.
  private func queryEntry(_ state: SelectState) -> TextEntry {
    var entry = TextEntry(queryText(state))
    entry.cursor = cursor
    return entry
  }

  /// The options the menu lists. A program that gives ``total`` matches them itself.
  private func list(_ state: SelectState) -> SelectList {
    lists.list(
      options,
      filter: isSearchable && total == nil ? queryText(state) : "")
  }

  /// The value of the option the cursor is on; `nil` when none can be chosen.
  private func cursorValue(in list: SelectList, _ state: SelectState) -> String? {
    list.cursor(at: state.highlighted).map { list.options[$0].value }
  }

  private func queryField(_ list: SelectList, _ charset: Charset) -> SelectQueryField {
    let count = list.options.count
    let hint = charset == .ascii ? "Type to search..." : "Type to search…"
    return SelectQueryField(
      entry: queryEntry(viewState), state: viewState.entry,
      placeholder: placeholder ?? hint,
      count: total.map { "\(count) of \($0)" } ?? "\(count)")
  }

  /// What the trigger shows while its menu shows or not.
  private func face(
    isShowing: Bool, in environment: EnvironmentValues
  ) -> SelectFace {
    let option = selection.flatMap { value in
      options.first { $0.value == value }
    }
    let ascii = environment.charset == .ascii
    return SelectFace(
      label: label, icon: option?.icon,
      value: option?.title ?? selection ?? placeholder
        ?? (ascii ? "Select..." : "Select…"),
      isPlaceholder: selection == nil, isQuiet: variant == .quiet,
      isSmall: controlSize == .sm, isOpen: isShowing, disabled: disabled,
      query: isShowing && isSearchable && !headsMenu
        ? queryField(list(viewState), environment.charset) : nil)
  }

  private func ring(
    anchorColumns: Int, in environment: EnvironmentValues
  ) -> SelectRing {
    let list = list(viewState)
    let marked = isSearchable ? queryText(viewState) : ""
    return SelectRing(
      label: label ?? environment.commonProps.help ?? Self.role, options: options,
      list: list, selection: selection, cursor: cursorValue(in: list, viewState),
      keyMoves: viewState.keyMoves, query: marked,
      isSearchable: isSearchable,
      head: headsMenu ? queryField(list, environment.charset) : nil,
      emptyText: emptyText ?? (marked.isEmpty ? "No options" : "Nothing found"),
      anchorColumns: anchorColumns)
  }
}

// MARK: - Keys and events

extension Select {
  private static let open = "open"
  private static let press = "press"
  private static let seek = "seek"

  /// The keys a searchable select's open menu takes from its query.
  private static let menuKeys: [KeyCode] = [
    .up, .down, .enter, .escape, .pageUp, .pageDown,
  ]

  package var takesFocus: Bool {
    true
  }

  package var pointerEvents: PointerInterest {
    [.presses]
  }

  /// A press does the same wherever it lands, so one on the label of the select's field
  /// opens the menu.
  package var actsOnLabelPress: Bool {
    true
  }

  package var bodyReadsLaidOutSize: Bool {
    viewState.isOpen
  }

  package var stateDescription: [String: DescriptionValue] {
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

  package var keyBindings: [KeyDeclaration] {
    func declare(
      _ key: KeyPattern, _ label: String, _ event: DescribedEvent,
      priority: Double = 0, isListed: Bool = true
    ) -> KeyDeclaration {
      KeyDeclaration(
        key, label: label, event: event, priority: priority, isListed: isListed)
    }
    let space = KeyPattern(.character(" "))
    guard viewState.isOpen else {
      let event = DescribedEvent(name: Self.open)
      return [
        declare(KeyPattern(.enter), "open", event, priority: 5),
        declare(space, "open", event, isListed: false),
        declare(KeyPattern(.down), "open", event, isListed: false),
      ]
    }
    // The keys that move and choose are the ring's, which declares them while an option
    // shows.
    return [
      declare(KeyPattern(.escape), "close", MenuEvent.escape, priority: 3)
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

  /// A letter or a digit opens a closed searchable select with it as the query, and moves
  /// the cursor of an open one without a search; an open query takes what edits it.
  package func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard disabled == nil else {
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

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard disabled == nil else {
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
  /// icon as well. Any other press on the trigger of an open select is the layer's, which
  /// closes.
  private func place(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .press(.left) = pointer.kind, pointer.isInside, isSearchable, !headsMenu
    else {
      return nil
    }
    let charset = pointer.environment.charset
    return queryField(list(viewState), charset).place(
      at: pointer.position.column - 1,
      room: SelectTrigger.queryRoom(in: pointer.size.columns), label: label,
      icon: SelectQueryField.icon(charset))
  }

  package func reconcile(_ state: inout SelectState, isFocused: Bool) {
    // The last layout holds the environment the node has now, so content disabled around
    // an open menu closes it, as its own `disabled` does.
    let isDisabled =
      disabled != nil
      ? true : laidOut.map { disabled(in: $0.environment).disabled != nil }
    if state.openProp != isOpen {
      state.openProp = isOpen
      // A menu already as the program says keeps its query and its cursor.
      if state.isOpen != isOpen {
        if isOpen {
          state.setOpen(true, cursorOn: active ?? selection)
          state.activeProp = active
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
    if state.activeProp != active {
      state.activeProp = active
      state.highlighted = active
      // One that has not arrived yet is waited for, wherever the cursor was before.
      state.placedCursor = nil
    }
    queryEntry(state).reconcile(&state.entry, isFocused: true)
    keepPlace(&state)
    state.shownQuery = queryText(state)
  }

  /// Closes a menu where nothing can be reported, and keeps the query it dropped to report.
  private func drop(_ state: inout SelectState) {
    // The text the menu showed, which the program may have replaced in this same update.
    if isSearchable, !state.shownQuery.isEmpty {
      state.droppedQuery = state.shownQuery
    }
    state.setOpen(false, cursorOn: nil)
  }

  /// Keeps the cursor's place when its option can no longer be chosen. An option the cursor
  /// was never on, as an `active` that has not arrived, is waited for.
  private func keepPlace(_ state: inout SelectState) {
    guard let value = state.highlighted else {
      return
    }
    let list = list(state)
    if let place = list.place(of: value) {
      state.placedCursor = value
      state.cursorPlace = place
    } else if state.placedCursor == value {
      state.highlighted = list.value(at: state.cursorPlace) ?? value
    }
  }

  package func receive(
    _ event: DescribedEvent, state: inout SelectState
  ) -> EventDisposition {
    guard disabled == nil else {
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
          state.highlighted = nil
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
      // A surface that draws the select itself reports the value chosen on it.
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
    _ event: DescribedEvent, state: inout SelectState
  ) -> EventDisposition {
    switch (event.name, event.value) {
    case (Self.seek, .string(let typed)?):
      let list = list(state)
      if let value = list.seek(typed, from: cursorValue(in: list, state)) {
        state.highlighted = value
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
      state.highlighted = value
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

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }

  private func report(_ query: String, _ caret: Int, _ state: inout SelectState) {
    state.droppedQuery = nil
    state.shownQuery = query
    edited?(query, caret)
  }

  private func open(_ state: inout SelectState) {
    // A program that has set another query since the menu closed keeps it.
    if let dropped = state.droppedQuery, query == nil || query == dropped {
      report("", 0, &state)
    }
    state.droppedQuery = nil
    state.setOpen(true, cursorOn: active ?? selection)
    state.activeProp = active
    state.keyMoves &+= 1
    toggled?(true)
  }

  private func close(_ state: inout SelectState) {
    let dropsQuery = isSearchable && !queryText(state).isEmpty
    state.setOpen(false, cursorOn: nil)
    if dropsQuery {
      report("", 0, &state)
    }
    toggled?(false)
  }

  private func choose(_ value: String, _ state: inout SelectState) {
    guard options.contains(where: { $0.value == value && !$0.isDisabled }) else {
      return
    }
    if value != selection {
      changed?(value)
    }
    if state.isOpen {
      close(&state)
    }
  }

  private func move(_ move: RowMove, _ state: inout SelectState) {
    let list = list(state)
    if let value = list.target(move, from: cursorValue(in: list, state)) {
      state.highlighted = value
    }
    state.keyMoves &+= 1
  }

  /// Edits the query; a new text puts the cursor on its first match.
  private func edit(
    by event: DescribedEvent, _ state: inout SelectState
  ) -> EventDisposition {
    guard isSearchable else {
      return .ignored
    }
    switch queryEntry(state).receive(event, state: &state.entry) {
    case .changed(let text):
      state.query = text
      state.highlighted = nil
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
