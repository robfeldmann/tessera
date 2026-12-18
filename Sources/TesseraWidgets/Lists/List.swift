import TesseraCore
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
/// 24 rows.
@_spi(Kinds) public struct List<Content: View>: InteractiveKind {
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
  /// Whether only the rows in view are drawn.
  public var isVirtual = false

  private let content: Content
  private var selectAction: ((String) -> Void)?
  private var activateAction: ((String) -> Void)?

  public var body: some View {
    EnvironmentReader { environment in
      let rows = ListScan.rows(of: content)
      ListBox(
        content: content, rows: rows, selection: selection, filter: filter, empty: empty,
        emptyLook: environment.kindLooks.listEmpty, cap: cap,
        offset: scroll(over: rows).offset)
    }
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

  /// This list drawing only the rows in view, when `virtual` is true.
  public func virtual(_ virtual: Bool = true) -> Self {
    setting(\.isVirtual, virtual)
  }

  /// This list doing `action` with the id of the row a key or a click selects.
  public func onSelect(_ action: @escaping (String) -> Void) -> Self {
    var list = self
    list.selectAction = action
    return list
  }

  /// This list doing `action` with the id of the row that Enter or a double click
  /// activates.
  public func onActivate(_ action: @escaping (String) -> Void) -> Self {
    var list = self
    list.activateAction = action
    return list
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

  private func visibleRows(of count: Int) -> Int {
    cap.map { Swift.min(count, $0) } ?? count
  }

  private func selectedIndex(in rows: [ListRowInfo]) -> Int? {
    selection.flatMap { id in rows.firstIndex { $0.id == id } }
  }

  /// How far the list is scrolled over `rows`.
  ///
  /// This is the one place the list's own scroll state enters: until the list holds it as
  /// state of its node, the list is scrolled the least distance from its first row that
  /// shows the selected row.
  fileprivate func scroll(over rows: [ListRowInfo]) -> ListScroll {
    let visible = visibleRows(of: rows.count)
    guard let index = selectedIndex(in: rows) else {
      return ListScroll()
    }
    return ListScroll().revealing(index, count: rows.count, visible: visible)
  }
}

// MARK: - Keys and pointer

extension List {
  package var takesFocus: Bool {
    true
  }

  package var pointerEvents: PointerInterest {
    .presses
  }

  package var keys: [KeyDeclaration] {
    let rows = ListScan.rows(of: content)
    let current = selectedIndex(in: rows)
    let enabled = rows.map(\.isEnabled)
    let page = Swift.max(visibleRows(of: rows.count), 1)
    func select(_ move: RowMove) -> DescribedEvent {
      let target = RowCursor.target(move, from: current, enabled: enabled)
      let id = target.map { rows[$0].id } ?? selection
      return DescribedEvent(name: "select", value: id.map { .string($0) })
    }
    func key(_ code: KeyCode, _ label: String, _ move: RowMove) -> KeyDeclaration {
      KeyDeclaration(KeyPattern(code), label: label, event: select(move), priority: 2)
    }
    var keys = [
      key(.down, "move", .next), key(.character("j"), "move", .next),
      key(.up, "move", .previous), key(.character("k"), "move", .previous),
      key(.home, "first", .first), key(.end, "last", .last),
      key(.pageDown, "page", .pageDown(page)), key(.pageUp, "page", .pageUp(page)),
    ]
    if let current {
      keys.append(
        KeyDeclaration(
          KeyPattern(.enter), label: "open",
          event: DescribedEvent(name: "activate", value: .string(rows[current].id)),
          priority: 3))
    }
    return keys
  }

  package func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard pointer.kind == .press(.left) else {
      return nil
    }
    let rows = ListScan.rows(of: content)
    let scroll = scroll(over: rows)
    let overflows = rows.count > visibleRows(of: rows.count)
    let row = scroll.offset + pointer.position.row
    guard rows.indices.contains(row), rows[row].isEnabled, pointer.position.row >= 0,
      pointer.position.column >= 0,
      pointer.position.column < pointer.size.columns - (overflows ? 1 : 0)
    else {
      return nil
    }
    return DescribedEvent(
      name: pointer.clickCount >= 2 ? "activate" : "select",
      value: .string(rows[row].id))
  }

  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard case .string(let id)? = event.value else {
      return .ignored
    }
    let rows = ListScan.rows(of: content)
    guard rows.contains(where: { $0.id == id && $0.isEnabled }) else {
      return .ignored
    }
    switch event.name {
    case "select":
      if id != selection {
        selectAction?(id)
      }
      return .handled
    case "activate":
      activateAction?(id)
      return .handled
    default:
      return .ignored
    }
  }
}
