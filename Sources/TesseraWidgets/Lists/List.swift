@_spi(Kinds) import TesseraCore
import TesseraTerminalCore
import TesseraTerminalInput

/// A list of `item` rows, one of them selected (`list`). Selecting a row names its id;
/// activating it names it again.
///
/// A list is one focus stop: rows are not focusable, and Tab moves past the whole list.
/// The program owns the selection: a key or a click reports `select` with the row's id to
/// the action of ``onSelect(_:)``, and the bar moves when the program sets `selection`. A
/// `selection` that is not among the rows draws no bar, and the list never writes it back.
/// The list marks the first match of `filter` in each label and hides nothing; the program
/// passes the rows already filtered. With no rows it draws its `empty` line.
///
/// A list capped by `max` shows that many rows, scrolls to keep the selected row in view,
/// and draws a scroll indicator in the column after its rows. A fraction is of a window of
/// 24 rows. The wheel scrolls a capped list three rows a notch, clamped, and leaves the
/// selection where it is. The list scrolls to show the selection when the program moves
/// it, and again when its cap shrinks or its rows change, unless the wheel scrolled the
/// selection out of view and nothing has moved it since.
@_spi(Kinds) public struct List<Content: View>: InteractiveKind, StatefulView, StyledView
{
  package static var role: String { "list" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("selection", \.selection),
      KindProp("filter", \.filter),
      KindProp("empty", \.empty),
      KindProp("max", \.max),
      KindProp("virtual", \.isVirtual),
    ]
  }

  /// The rows of the window a fraction of the window's height is of.
  package static var windowRows: Int { 24 }

  /// The id of the selected row.
  public var selection: String?
  /// The query the rows are filtered by.
  public var filter: String?
  /// The text shown while no row is left.
  public var empty: Spans?
  /// The tallest the list grows before it scrolls.
  public var max: ListMax?
  /// Whether only the rows in view are drawn: a list capped by ``max`` builds and draws only
  /// the rows in view whether or not this is set, so a row's own state is rebuilt when it
  /// scrolls back into view.
  public var isVirtual = false

  /// What the list holds for its node: how far it is scrolled. The graph replaces this
  /// placeholder with the node's state before anything reads the list.
  package var viewState = ListState()
  /// The words of the environment the view sits in.
  var wording = Wording()

  private let content: Content
  private var selectAction: ((String) -> Void)?
  private var activateAction: ((String) -> Void)?

  public var body: some View {
    EnvironmentReader { environment in
      ListBox(
        content: content, rows: viewState.rows, selection: selection, filter: filter,
        empty: empty, emptyLook: environment.kindLooks.listEmpty, cap: cap,
        offset: viewState.scroll.offset)
    }
    .layoutValue(key: SplitPaneFillKey.self, value: .flush)
  }

  /// A list of `content`, the row whose id is `selection` selected.
  public init(selection: String? = nil, @ViewBuilder content: () -> Content) {
    self.selection = selection
    self.content = content()
  }

  /// This list showing only the rows that match `query`.
  public func filter(_ query: String?) -> Self {
    setting(\.filter, query)
  }

  /// This list showing `text` while no row is left.
  public func empty(_ text: some SpansConvertible) -> Self {
    setting(\.empty, text.spans)
  }

  /// This list growing at most to `height`, then scrolling.
  public func max(_ height: ListMax?) -> Self {
    setting(\.max, height)
  }

  /// This list naming that it draws only the rows in view, as a capped list does.
  public func virtual(_ virtual: Bool = true) -> Self {
    setting(\.isVirtual, virtual)
  }

  /// This list doing `action` with the id of the row a key or a click selects, when it is
  /// not the row already selected.
  public func onSelect(_ action: @escaping (String) -> Void) -> Self {
    var list = self
    list.selectAction = action
    return list
  }

  /// This list doing `action` with the id of the row that Enter or the pointer activates:
  /// the second press of a double press, or the release of a single press under
  /// ``RowActivation/firstPress`` (`rowActivates(on:)`). A row that is not selected is
  /// selected first, so ``onSelect(_:)`` hears it before `action` does.
  public func onActivate(_ action: @escaping (String) -> Void) -> Self {
    var list = self
    list.activateAction = action
    return list
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }
}

// MARK: - Scrolling

extension List {
  /// The most rows in view, or `nil` for as many as there are.
  fileprivate var cap: Int? {
    switch max {
    case .lines(let lines): Swift.max(lines, 1)
    case .fraction(let fraction): Swift.max(Int(Double(Self.windowRows) * fraction), 1)
    case nil: nil
    }
  }

  /// The chosen row, the width of the list, while it is in view; the whole list while no
  /// row is chosen or the wheel moved the chosen one out of view.
  package var revealRect: Rect? {
    let rows = viewState.rows
    guard let index = selectedIndex(in: rows) else {
      return nil
    }
    let line = index - viewState.scroll.offset
    guard (0..<visibleRows(of: rows.count)).contains(line) else {
      return nil
    }
    return Rect(column: 0, row: line, columns: Int.max, rows: 1)
  }

  private func visibleRows(of count: Int) -> Int {
    cap.map { Swift.min(count, $0) } ?? count
  }

  private func selectedIndex(in rows: [ListRowInfo]) -> Int? {
    selection.flatMap { id in rows.firstIndex { $0.id == id } }
  }
}

// MARK: - Keys and pointer

extension List {
  /// A list has no `disabled` prop: its rows are disabled one by one.
  package var isDisabled: Bool {
    false
  }

  package var takesFocus: Bool {
    true
  }

  package var pointerEvents: PointerInterest {
    [.presses, .wheel]
  }

  package var stateDescription: [String: DescriptionValue] {
    let rows = viewState.rows
    var description: [String: DescriptionValue] = [
      "scroll": .integer(viewState.scroll.offset),
      "content": .integer(rows.count),
      "viewport": .integer(visibleRows(of: rows.count)),
      "viewportLine": .integer(0),
      "wheeled": .bool(viewState.wheeled),
    ]
    if let selected = selectedIndex(in: rows) {
      description["selectedRow"] = .integer(selected)
    }
    return description
  }

  /// The keys that move the selection while the program reads it with ``onSelect(_:)``,
  /// and Enter while it reads an activation with ``onActivate(_:)``: a key whose event no
  /// handler reads does nothing, so the list does not declare it.
  package var keyBindings: [KeyDeclaration] {
    let rows = viewState.rows
    let current = selectedIndex(in: rows)
    let enabled = rows.map(\.isEnabled)
    let page = Swift.max(visibleRows(of: rows.count), 1)
    func select(_ move: RowMove) -> DescribedEvent {
      guard let target = RowCursor.target(move, from: current, enabled: enabled) else {
        return RowCursor.stay
      }
      return DescribedEvent(name: "select", value: .string(rows[target].id))
    }
    func key(
      _ code: KeyCode, _ label: String, _ move: RowMove, priority: Double,
      isListed: Bool = true
    ) -> [KeyDeclaration] {
      RowKeys.declarations(
        code, label: label, event: select(move), priority: priority, isListed: isListed)
    }
    var keys: [KeyDeclaration] = []
    if selectAction != nil {
      keys =
        key(.up, wording.legend.move, .previous, priority: 5)
        + key(.down, wording.legend.move, .next, priority: 5)
        + key(.home, "first", .first, priority: 1, isListed: false)
        + key(.end, "last", .last, priority: 1, isListed: false)
      if rows.count > page {
        keys +=
          key(.pageUp, wording.legend.page, .pageUp(page), priority: 3)
          + key(.pageDown, wording.legend.page, .pageDown(page), priority: 3)
      }
    }
    if activateAction != nil, let current {
      keys.append(
        KeyDeclaration(
          KeyPattern(.enter), label: wording.legend.open,
          event: DescribedEvent(name: "activate", value: .string(rows[current].id)),
          priority: 2))
    }
    return keys
  }

  /// The choice of the first row that can be chosen, sent as focus arrives while the
  /// program reads the selection and no row is chosen, so the focused list shows where it
  /// stands; the first Down sends the same.
  package var focusEvent: DescribedEvent? {
    let rows = viewState.rows
    guard selectAction != nil, selectedIndex(in: rows) == nil,
      let first = RowCursor.target(.next, from: nil, enabled: rows.map(\.isEnabled))
    else {
      return nil
    }
    return DescribedEvent(name: "select", value: .string(rows[first].id))
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let rows = viewState.rows
    let overflows = rows.count > visibleRows(of: rows.count)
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
    guard let row = enabledRow(at: pointer) else {
      return nil
    }
    let id = DescriptionValue.string(rows[row].id)
    if case .release = pointer.kind {
      // Under `firstPress` the release of a single press on the row it chose activates
      // it: the row under the release is the one the press named, whatever moved since.
      guard pointer.environment.rowActivation == .firstPress, pointer.clickCount == 1,
        pointer.pressEvent == DescribedEvent(name: "select", value: id)
      else {
        return nil
      }
      return DescribedEvent(name: "activate", value: id)
    }
    // Only the second press of a double press activates under `secondPress`; any later
    // press of a click only chooses the row it chose.
    let activates =
      pointer.clickCount == 2 && pointer.environment.rowActivation == .secondPress
    return DescribedEvent(name: activates ? "activate" : "select", value: id)
  }

  /// The enabled row drawn where `pointer` is, outside the scroll mark's column.
  private func enabledRow(at pointer: PointerEvent) -> Int? {
    let rows = viewState.rows
    let position = pointer.position
    let row = viewState.scroll.offset + position.row
    let markWidth = rows.count > visibleRows(of: rows.count) ? 1 : 0
    guard rows.indices.contains(row), rows[row].isEnabled, position.row >= 0,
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
    let rows = ListScan.rows(of: content)
    let visible = visibleRows(of: rows.count)
    if let index = selectedIndex(in: rows) {
      if state.shown != selection {
        state.shown = selection
        state.wheeled = false
      }
      if !state.wheeled {
        state.scroll = state.scroll.revealing(index, count: rows.count, visible: visible)
      }
    } else {
      state.shown = nil
      state.wheeled = false
    }
    state.rows = rows
    state.scroll = state.scroll.clamped(count: rows.count, visible: visible)
  }

  package func receive(_ event: DescribedEvent, state: inout ListState)
    -> EventDisposition
  {
    if event == RowCursor.stay {
      // A key that moves nothing shows a selection the wheel scrolled out of view, and
      // otherwise goes on to the views around the list.
      let count = state.rows.count
      let visible = visibleRows(of: count)
      guard state.wheeled, let index = selectedIndex(in: state.rows) else {
        return .ignored
      }
      let first = state.scroll.offset
      guard index < first || index >= first + visible else {
        return .ignored
      }
      state.scroll = state.scroll.revealing(index, count: count, visible: visible)
      state.wheeled = false
      return .handled
    }
    guard event.name == "scroll" else {
      return receive(event)
    }
    guard case .integer(let rows)? = event.value else {
      return .ignored
    }
    let count = state.rows.count
    let visible = visibleRows(of: count)
    let scroll = state.scroll.scrolled(by: rows, count: count, visible: visible)
    // A turn that moves no row is left to the scroll view that holds the list.
    guard scroll != state.scroll else {
      return .ignored
    }
    state.scroll = scroll
    // Only a turn that leaves the selection out of view keeps a change of height or of
    // rows from showing it again.
    if let index = selectedIndex(in: state.rows) {
      let first = state.scroll.offset
      state.wheeled = index < first || index >= first + visible
    } else {
      state.wheeled = false
    }
    return .handled
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard case .string(let id)? = event.value else {
      return .ignored
    }
    guard viewState.rows.contains(where: { $0.id == id && $0.isEnabled }) else {
      return .ignored
    }
    switch event.name {
    case "select":
      if id != selection {
        selectAction?(id)
      }
      return .handled
    case "activate":
      // A row that is not chosen is chosen first.
      if id != selection {
        selectAction?(id)
      }
      activateAction?(id)
      return .handled
    default:
      return .ignored
    }
  }
}

/// What a ``List`` holds for its node: how far it is scrolled, the selection that scroll
/// last brought into view, whether the wheel moved it last, and the rows its content holds.
package struct ListState: Equatable, Sendable {
  /// How far the list is scrolled.
  package var scroll = ListScroll()
  /// Whether a turn of the wheel scrolled the selection out of view and nothing has moved
  /// it since, so that a change of height or of rows leaves the rows where they are.
  package var wheeled = false
  /// The selection that the list last brought into view. Comparing against it, an update
  /// scrolls only when the program has changed the selection.
  package var shown: String?
  /// The rows of the list's content, read once at each update so that the body, the keys
  /// and the events all see the same rows.
  package var rows: [ListRowInfo] = []

  /// The state of a list not yet shown.
  package init() {}
}
