@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// Rows a person moves through and selects one of.
///
/// ```swift
/// List(selection: $settings.theme) {
///   Item("Light").id(Theme.light)
///   Item("Dark").id(Theme.dark)
/// }
/// ```
///
/// Any view can be a row, and an ``Item`` is the usual one. A row is one line high, and
/// what is taller is cut. The value of a row is what `id(_:)` on it says, or else what its
/// `ForEach` knows it by; no two rows should have the same one. A row whose value is of
/// another type than the selection, or that has none, is shown and passed over, as a heading
/// is. What a `ForEach` knows a section by, when it holds another `ForEach` for the rows,
/// names none of them.
///
/// The program owns the selection. The list draws it and asks for another: it writes the
/// binding, if it was given one, and then does the action of ``onSelect(_:)``. A list given a
/// plain value selects another row when the program answers that action with it. A list over
/// a constant binding, or made without a selection, selects nothing; its keys and the wheel
/// scroll it. A selection that no row has draws none selected.
///
/// The list takes the focus once, while it has a row to select, to activate or to scroll to,
/// and one that can select also while it is empty.
/// The up and down arrows select the row before and after, the
/// page keys a screenful away, Home and End the first and the last, and all pass by the rows
/// that cannot be selected. A click selects its row, and Enter or a double click activates
/// it: the list does the action of ``onActivate(_:)``. Focus that arrives at a list with
/// nothing selected selects its first row. When the program removes the selected row, the
/// list selects the one after it, or the one before it when it was the last.
///
/// A list with more rows than its room scrolls and draws a ``ScrollIndicator`` after them.
/// It keeps the selected row in sight as the selection moves; the wheel scrolls it and leaves
/// the selection alone. ``max(lines:)`` holds it to fewer rows than its room. In a
/// ``ScrollView`` or a pane of a ``SplitView`` the list shows every row and they scroll it.
/// A list of more than a few dozen rows builds only those in sight, so a row's own state
/// starts over when it comes back into sight.
///
/// `disabled(_:)` around the list stops its focus, keys and clicks.
public struct List<Value: Hashable, Content: View>: InteractiveKind,
  SizeAwareView, StyledView
{
  package static var role: String { "list" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("selection", \.selectionText),
      KindProp("filter", \.filter),
      KindProp("empty", \.empty),
      KindProp("max", \.max),
      KindProp("virtual", \.isVirtual),
    ]
  }

  /// The rows of the window a fraction of the window's height is of.
  package static var windowRows: Int { 24 }

  /// The query the rows are filtered by.
  @_spi(Kinds) public var filter: String?
  /// The text shown while no row is left.
  @_spi(Kinds) public var empty: Spans?
  /// The tallest the list grows before it scrolls.
  @_spi(Kinds) public var max: ListMax?
  /// Whether only the rows in view are drawn: a list capped by ``max`` builds and draws only
  /// the rows in view whether or not this is set, so a row's own state is rebuilt when it
  /// scrolls back into view.
  @_spi(Kinds) public var isVirtual = false

  /// What the list holds for its node: how far it is scrolled. The graph replaces this
  /// placeholder with the node's state before anything reads the list.
  package var viewState = ListState()
  /// Where the list was last laid out, which says how many rows are in view.
  package var laidOut: LaidOutGeometry?
  /// The words of the environment the view sits in.
  var wording = Wording()

  /// The value of the selected row.
  private let selection: Value?
  /// Writes the value of a row a person selects to the binding the list was given.
  private let write: ((Value) -> Void)?
  /// Whether the list was given a binding that never changes, which makes it inert.
  private let isConstant: Bool
  private var rows: ListRowTable<Value>
  private var selectAction: ((Value) -> Void)?
  private var activateAction: ((Value) -> Void)?

  /// The value of the selected row as a described surface reads it.
  private var selectionText: String? {
    selection.map { String(describing: $0) }
  }

  public var body: some View {
    EnvironmentReader { environment in
      ListBox(
        rows: rows, selection: selection, takesChoices: takesChoices, filter: filter,
        empty: empty, emptyLook: environment.kindLooks.listEmpty, cap: cap,
        offset: viewState.scroll.offset, inView: visibleRows,
        built: built(isDescribed: environment.surfaceKind == .described),
        fitsRoom: environment.surfaceKind != .described)
    }
    .layoutValue(key: SplitPaneFillKey.self, value: .flush)
  }

  /// A list of the rows `content` builds, with the row `selection` names selected.
  public init(selection: Value?, @ViewBuilder content: () -> Content) {
    self.init(selection: selection, write: nil, isConstant: false, content: content())
  }

  /// A list of the rows `content` builds, with the row `selection` names selected. The
  /// value of the row a person selects is written to it.
  public init(selection: Binding<Value>, @ViewBuilder content: () -> Content) {
    self.init(
      selection: selection.wrappedValue, write: { selection.wrappedValue = $0 },
      isConstant: selection.isConstant, content: content())
  }

  /// A list of the rows `content` builds, with the row `selection` names selected, and none
  /// while it is `nil`. The value of the row a person selects is written to it.
  public init(selection: Binding<Value?>, @ViewBuilder content: () -> Content) {
    self.init(
      selection: selection.wrappedValue, write: { selection.wrappedValue = $0 },
      isConstant: selection.isConstant, content: content())
  }

  private init(
    selection: Value?, write: ((Value) -> Void)?, isConstant: Bool, content: Content
  ) {
    self.selection = selection
    self.write = isConstant ? nil : write
    self.isConstant = isConstant
    rows = ListRowTable(content)
  }

  /// This list with the first match of `query` marked in each label. The program passes the
  /// rows already filtered.
  @_spi(Kinds) public func filter(_ query: String?) -> Self {
    setting(\.filter, query)
  }

  /// This list showing `text` while it has no rows.
  public func empty(_ text: some SpansConvertible) -> Self {
    setting(\.empty, text.spans)
  }

  /// This list at most `lines` rows high, and scrolling when it has more. A number below 1
  /// counts as 1.
  public func max(lines: Int) -> Self {
    max(.lines(lines))
  }

  /// This list growing at most to `height`, then scrolling. A fraction is of a window of 24
  /// rows.
  @_spi(Kinds) public func max(_ height: ListMax?) -> Self {
    setting(\.max, height)
  }

  /// This list naming that it draws only the rows in view, as a capped list does.
  @_spi(Kinds) public func virtual(_ virtual: Bool = true) -> Self {
    setting(\.isVirtual, virtual)
  }

  /// This list doing `action` with the value of the row that a key or a click selects, that
  /// focus arriving selects, or that takes the place of a removed one. The row already
  /// selected is not reported again.
  public func onSelect(_ action: @escaping (Value) -> Void) -> Self {
    var list = self
    list.selectAction = action
    return list
  }

  /// This list doing `action` with the value of the row that Enter or a double click
  /// activates, or a single click under ``RowActivation/firstPress``. A row that is not selected is
  /// selected first, so ``onSelect(_:)`` hears it before `action` does.
  public func onActivate(_ action: @escaping (Value) -> Void) -> Self {
    var list = self
    list.activateAction = action
    return list
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
    rows = rows.reading(environment)
  }
}

extension List where Value == Never {
  /// A list of the rows `content` builds, which are read and not selected.
  public init(@ViewBuilder content: () -> Content) {
    self.init(selection: nil, write: nil, isConstant: false, content: content())
  }
}

// MARK: - Scrolling

extension List {
  /// The most rows an uncapped list builds whether or not they are in view, which keeps
  /// their state and the width they ask for as they scroll.
  private static var keptRows: Int { 64 }

  /// The most rows in view, or `nil` for as many as there are.
  fileprivate var cap: Int? {
    switch max {
    case .lines(let lines): Swift.max(lines, 1)
    case .fraction(let fraction): Swift.max(Int(Double(Self.windowRows) * fraction), 1)
    case nil: nil
    }
  }

  /// The chosen row, the width of the list, while it is in view, or the first row in view
  /// while no row is chosen; the whole list while the wheel moved the chosen one out of view.
  package var revealRect: Rect? {
    let line = selectedIndex.map { $0 - viewState.scroll.offset } ?? 0
    guard (0..<visibleRows).contains(line) else {
      return nil
    }
    return Rect(column: 0, row: line, columns: Int.max, rows: 1)
  }

  /// How many rows are in view: as many as the last layout gave the list, and before it as
  /// many as the list asks for.
  private var visibleRows: Int {
    let asked = Swift.min(rows.count, cap ?? rows.count)
    return laidOut.map { Swift.min(asked, Swift.max($0.size.rows, 1)) } ?? asked
  }

  package var bodyReadsLaidOutSize: Bool {
    visibleRows != viewState.visible
  }

  package var bodyReadsLaidOutSight: Bool {
    rows.count > Self.keptRows
  }

  /// The row the selection names, looked for from where it was last.
  private var selectedIndex: Int? {
    selection.flatMap { rows.index(of: $0, near: viewState.place) }
  }

  /// The rows whose views are built: those in view of a long or a capped list, and in a
  /// scroll view those of them on screen.
  ///
  /// A described surface has no rows in view of its own, so it is sent every row.
  private func built(isDescribed: Bool) -> Range<Int> {
    if cap == nil, isDescribed || rows.count <= Self.keptRows {
      return 0..<rows.count
    }
    let visible = visibleRows
    let first = viewState.scroll.clamped(count: rows.count, visible: visible).offset
    guard !isDescribed, rows.count > Self.keptRows else {
      return first..<(first + visible)
    }
    guard let sight = visibleRect else {
      return first..<(first + Swift.min(visible, Self.keptRows))
    }
    // One row stays built out of sight, which keeps the width the list asks for.
    let start = Swift.min(sight.origin.row, visible - 1)
    let end = Swift.min(Swift.max(sight.origin.row + sight.size.rows, start + 1), visible)
    return (first + start)..<(first + end)
  }
}

// MARK: - Keys and pointer

extension List {
  /// A list has no `disabled` prop: its rows are disabled one by one.
  package var isDisabled: Bool {
    false
  }

  /// Whether a key does something here: selects a row, activates the selected one, or
  /// scrolls rows that do not all show. How many show is what the last layout found, which
  /// the list keeps in its state, so a change of room moves the focus on or lets it in. A
  /// list that selects keeps the focus while it is empty, so rows that go and come back, as
  /// in a reload, don't send what a person types to another view.
  package var takesFocus: Bool {
    isRead && (rows.isEmpty || rows.hasSelectableRow) || activatableIndex != nil
      || rows.count > viewState.visible ?? rows.count
  }

  /// The selected row, while Enter activates it.
  private var activatableIndex: Int? {
    guard activateAction != nil, !isConstant, let current = selectedIndex,
      rows[current].isSelectable
    else {
      return nil
    }
    return current
  }

  package var pointerEvents: PointerInterest {
    [.presses, .wheel]
  }

  package var stateDescription: [String: DescriptionValue] {
    var description: [String: DescriptionValue] = [
      "scroll": .integer(viewState.scroll.offset),
      "content": .integer(rows.count),
      "viewport": .integer(visibleRows),
      "viewportLine": .integer(0),
      "wheeled": .bool(viewState.wheeled),
    ]
    if let selected = selectedIndex {
      description["selectedRow"] = .integer(selected)
    }
    return description
  }

  /// Whether the program hears of a row a person selects.
  private var isRead: Bool {
    write != nil || selectAction != nil && !isConstant
  }

  /// Whether the program hears of a row a press or a key acts on.
  private var takesChoices: Bool {
    isRead || activateAction != nil && !isConstant
  }

  /// The keys that move the selection while the program reads it, or the rows of a list
  /// that does not fit while no row can be selected, and Enter while it reads
  /// an activation with ``onActivate(_:)``: a key whose event no handler reads does
  /// nothing, so the list does not declare it.
  package var keyBindings: [KeyDeclaration] {
    let current = selectedIndex
    let page = Swift.max(visibleRows, 1)
    func key(
      _ code: KeyCode, _ label: String, _ move: RowMove, priority: KeyLegendPriority,
      isListed: Bool = true
    ) -> [KeyDeclaration] {
      let event = target(move, from: current).map { self.event("select", row: $0) }
      return RowKeys.declarations(
        code, label: label, event: event ?? RowCursor.stay, priority: priority,
        isListed: isListed)
    }
    var keys: [KeyDeclaration] = []
    if !isRead || current == nil && target(.first, from: nil) == nil {
      keys = rowKeys
    } else {
      keys =
        key(.up, wording.legend.move, .previous, priority: 550)
        + key(.down, wording.legend.move, .next, priority: 550)
        + key(.home, "first", .first, priority: 510, isListed: false)
        + key(.end, "last", .last, priority: 510, isListed: false)
      if rows.count > page {
        keys +=
          key(.pageUp, wording.legend.page, .pageUp(page), priority: 530)
          + key(.pageDown, wording.legend.page, .pageDown(page), priority: 530)
      }
    }
    if let current = activatableIndex {
      keys.append(
        KeyDeclaration(
          KeyPattern(.enter), label: wording.legend.open,
          event: event("activate", row: current), priority: 535,
          actsOnce: true))
    }
    return keys
  }

  /// The keys that scroll rows nobody can select, none while they all show.
  private var rowKeys: [KeyDeclaration] {
    let visible = visibleRows
    guard rows.count > visible else {
      return []
    }
    let isAtEnd = viewState.scroll.offset >= rows.count - visible
    let page = Swift.max(visible - 1, 1)
    func key(_ code: KeyCode, by rows: Int, isListed: Bool = false) -> [KeyDeclaration] {
      RowKeys.declarations(
        code, label: wording.legend.scroll,
        event: DescribedEvent(name: "scroll", value: .integer(rows)), priority: 530,
        isListed: isListed)
    }
    return key(.up, by: -1) + key(.down, by: 1)
      + key(.home, by: -rows.count) + key(.end, by: rows.count)
      + key(.pageUp, by: -page, isListed: isAtEnd)
      + key(.pageDown, by: page, isListed: !isAtEnd)
  }

  /// The choice of the first row that can be chosen, sent as focus arrives while the
  /// program reads the selection and no row is chosen, so the focused list shows where it
  /// stands; the first Down sends the same.
  package var focusEvent: DescribedEvent? {
    guard isRead, selectedIndex == nil, let first = target(.next, from: nil) else {
      return nil
    }
    return event("select", row: first)
  }

  /// The choice of the row that takes the place of the selected one when the program
  /// removes that one, sent once: the row that was after it, or the one that was before it,
  /// or the row now where it was. A selection the list has not shown is the program's to
  /// keep, as is every one while the list has no rows.
  package var owedEvent: DescribedEvent? {
    guard isRead, viewState.shown != nil, !rows.isEmpty, selectedIndex == nil else {
      return nil
    }
    let place = Swift.min(viewState.place ?? 0, rows.count - 1)
    let heir =
      index(of: viewState.next) ?? index(of: viewState.previous)
      ?? (rows[place].isSelectable
        ? place : target(.next, from: place) ?? target(.previous, from: place))
    return heir.map { event("select", row: $0) }
  }

  /// The row `move` goes to from `current`: never one whose value is selected already, which
  /// it goes past, since selecting it would change nothing.
  private func target(_ move: RowMove, from current: Int?) -> Int? {
    let target = RowCursor.target(move, from: current, count: rows.count) {
      rows[$0].isSelectable
    }
    guard let target, let selection, rows[target].value == selection else {
      return target
    }
    let onward: RowMove
    switch move {
    case .first, .last: return nil
    case .next, .pageDown: onward = .next
    case .pageUp, .previous: onward = .previous
    }
    return RowCursor.target(onward, from: target, count: rows.count) {
      rows[$0].isSelectable && rows[$0].value != selection
    }
  }

  /// The event `name` for the row at `index`: a value that is a `String` alone, and the
  /// text of any other with the place of its row, which tells apart two values of one text.
  private func event(_ name: String, row index: Int) -> DescribedEvent {
    let value = rows[index].value
    if let text = value as? String {
      return DescribedEvent(name: name, value: .string(text))
    }
    return DescribedEvent(
      name: name,
      value: .record([
        "id": .string(value.map { String(describing: $0) } ?? ""),
        "row": .integer(index),
      ]))
  }

  /// The value of the row that `event` names, when a person can select it now. A described
  /// surface names a row by its text alone.
  private func value(of event: DescribedEvent) -> Value? {
    let index: Int?
    switch event.value {
    case .record(let fields):
      guard case .string(let text)? = fields["id"],
        case .integer(let row)? = fields["row"],
        row >= 0, row < rows.count, let value = rows[row].value,
        String(describing: value) == text
      else {
        return nil
      }
      index = row
    case .string(let text):
      if let value = text as? Value {
        index = rows.index(of: value, near: viewState.place)
      } else {
        index = (0..<rows.count).first { index in
          rows[index].value.map { String(describing: $0) == text } ?? false
        }
      }
    default:
      index = nil
    }
    guard let index else {
      return nil
    }
    let row = rows[index]
    return row.isSelectable ? row.value : nil
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let overflows = rows.count > visibleRows
    switch pointer.kind {
    case .scroll(.down) where overflows:
      return DescribedEvent(name: "scroll", value: .integer(ListScroll.wheelRows))
    case .scroll(.up) where overflows:
      return DescribedEvent(name: "scroll", value: .integer(-ListScroll.wheelRows))
    case .press(.left), .release(.left), .release(nil):
      break
    default:
      return nil
    }
    guard takesChoices else {
      return nil
    }
    // The rest of a click whose row has left acts on nothing, whatever row is under it now.
    if viewState.pressed?.hasLeft(
      pointer, keyAt: { $0 < rows.count ? key(ofRow: $0) : nil }) == true
    {
      return RowCursor.rest
    }
    guard let row = selectableRow(at: pointer) else {
      return nil
    }
    if case .release = pointer.kind {
      // Under `firstPress` the release of a single press on the row it chose activates
      // it: the row under the release is the one the press named, whatever moved since.
      guard pointer.environment.rowActivation == .firstPress, pointer.clickCount == 1,
        pointer.pressEvent == event("select", row: row)
      else {
        return nil
      }
      return event("activate", row: row)
    }
    // Only the second press of a double press activates under `secondPress`; any later
    // press of a click only chooses the row it chose.
    let activates =
      pointer.clickCount == 2 && pointer.environment.rowActivation == .secondPress
    return event(activates ? "activate" : "select", row: row)
  }

  /// The row a person can select drawn where `pointer` is, outside the scroll mark's column.
  private func selectableRow(at pointer: PointerEvent) -> Int? {
    let position = pointer.position
    let row = viewState.scroll.offset + position.row
    let markWidth = rows.count > visibleRows ? 1 : 0
    guard row < rows.count, position.row >= 0, rows[row].isSelectable,
      position.column >= 0, position.column < pointer.size.columns - markWidth
    else {
      return nil
    }
    return row
  }

  /// Activating a row acts for the app; choosing one does not.
  package func activates(by event: DescribedEvent) -> Bool {
    event.name == "activate"
  }

  package func reconcile(_ state: inout ListState, isFocused: Bool) {
    let visible = visibleRows
    // A layout that changes how many rows are in view brings the selection into view from
    // where the rows were, not from where the rows of the last layout put them.
    if let last = state.visible, last != visible {
      state.scroll = state.start
    }
    state.start = state.scroll
    state.visible = visible
    if let index = selectedIndex {
      state.place = index
      let shown = selection.map { ValueKey(value: AnyHashable($0)) }
      if state.shown != shown {
        state.shown = shown
        state.wheeled = false
        state.scroll = revealing(index, from: state.scroll)
      }
      if !state.wheeled {
        state.scroll = state.scroll.revealing(index, count: rows.count, visible: visible)
      }
      state.next = key(ofRow: target(.next, from: index))
      state.previous = key(ofRow: target(.previous, from: index))
    } else {
      if state.shown?.value != selection.map({ AnyHashable($0) }) {
        state.shown = nil
      }
      state.wheeled = false
    }
    state.scroll = state.scroll.clamped(count: rows.count, visible: visible)
  }

  /// The value of the row at `index`, as the list remembers it.
  private func key(ofRow index: Int?) -> ValueKey? {
    index.flatMap { rows[$0].value }.map { ValueKey(value: AnyHashable($0)) }
  }

  /// Where the row that `key` remembers is, while a person can select it.
  private func index(of key: ValueKey?) -> Int? {
    (key?.value.base as? Value).flatMap { rows.index(of: $0, near: viewState.place) }
      .flatMap { rows[$0].isSelectable ? $0 : nil }
  }

  /// `scroll` moved the least distance that shows the row at `index`, and with it the rows
  /// around it that nothing can select, which no key would show: those between it and the
  /// row before it, such as a heading, and those after it at the end of the list.
  private func revealing(_ index: Int, from scroll: ListScroll) -> ListScroll {
    let visible = visibleRows
    guard visible < rows.count else {
      return ListScroll()
    }
    let last = Swift.min(index + visible, rows.count) - 1
    let end = (index...last).dropFirst().first { rows[$0].isSelectable }.map { $0 - 1 }
    let first = Swift.max(index - visible + 1, 0)
    let start = (first..<index).last { rows[$0].isSelectable }.map { $0 + 1 } ?? first
    var scroll = scroll
    if end ?? last == rows.count - 1 {
      scroll = scroll.revealing(rows.count - 1, count: rows.count, visible: visible)
    }
    return scroll.revealing(start, count: rows.count, visible: visible)
      .revealing(index, count: rows.count, visible: visible)
  }

  package func receive(_ event: DescribedEvent, state: inout ListState)
    -> EventDisposition
  {
    if event == RowCursor.stay {
      // A key that moves nothing shows a selection the wheel scrolled out of view, and
      // otherwise goes on to the views around the list.
      guard let index = selectedIndex else {
        return .ignored
      }
      let scroll = revealing(index, from: state.scroll)
      guard scroll != state.scroll else {
        return .ignored
      }
      state.scroll = scroll
      state.wheeled = false
      return .handled
    }
    if event == RowCursor.rest {
      return .handled
    }
    guard event.name == "scroll" else {
      // Which row a click acts on; a row the list chooses itself is not one.
      if event != owedEvent, let value = value(of: event),
        let place = rows.index(of: value, near: selectedIndex)
      {
        state.pressed = RowCursor.PressedRow(
          place: place, key: ValueKey(value: AnyHashable(value)))
      }
      if selectedIndex == nil {
        state.shown = nil
      }
      return receive(event)
    }
    guard case .integer(let distance)? = event.value else {
      return .ignored
    }
    let visible = visibleRows
    let scroll = state.scroll.scrolled(by: distance, count: rows.count, visible: visible)
    // A turn that moves no row is left to the scroll view that holds the list.
    guard scroll != state.scroll else {
      return .ignored
    }
    state.scroll = scroll
    // Only a turn that leaves the selection out of view keeps a change of height or of
    // rows from showing it again.
    if let index = selectedIndex {
      let first = state.scroll.offset
      state.wheeled = index < first || index >= first + visible
    } else {
      state.wheeled = false
    }
    return .handled
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard takesChoices, let value = value(of: event) else {
      return .ignored
    }
    switch event.name {
    case "select":
      select(value)
      return .handled
    case "activate":
      // A row that is not chosen is chosen first.
      select(value)
      activateAction?(value)
      return .handled
    default:
      return .ignored
    }
  }

  private func select(_ value: Value) {
    if value != selection {
      write?(value)
      selectAction?(value)
    }
  }
}

/// What a ``List`` holds for its node: how far it is scrolled, the selection that scroll
/// last brought into view and where it was, and whether the wheel moved it last.
package struct ListState: Equatable, Sendable {
  /// How far the list is scrolled.
  package var scroll = ListScroll()
  /// Whether a turn of the wheel scrolled the selection out of view and nothing has moved
  /// it since, so that a change of height or of rows leaves the rows where they are.
  package var wheeled = false
  /// The selection that the list last brought into view. Comparing against it, an update
  /// scrolls only when the program has changed the selection, and a list without its row
  /// knows that the row was there.
  var shown: ValueKey?
  /// The row a person can select after the selected one when it was last there.
  var next: ValueKey?
  /// The row a person can select before the selected one when it was last there.
  var previous: ValueKey?
  /// Where the selected row last was, which is where the next look for it starts.
  var place: Int?
  /// How many rows were in view when the rows were last built.
  var visible: Int?
  /// The scroll that the selection was last brought into view from.
  var start = ListScroll()
  /// The row last chosen or activated.
  var pressed: RowCursor.PressedRow?

  /// The state of a list not yet shown.
  package init() {}
}
