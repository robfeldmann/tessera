import TesseraCore
import TesseraLayout

/// A row of a list as the list sees it: its view, the value that names it, and whether it
/// can be selected.
struct ListRow<Value: Hashable> {
  /// The row's view under the slot it has in the list, in no environment of its own.
  let child: _ViewChild
  /// What the selection is when the row is selected; `nil` for a row no value names, such as
  /// a heading, which the list shows and passes over.
  let value: Value?
  /// Whether a key or a click can select the row.
  let isSelectable: Bool
}

/// The slot of a row found inside the views that hold rows: the slots of those views, and
/// the id the row gives itself, so that no two rows meet.
///
/// It is described by the text of the value that names the row, which is what a described
/// surface sends to select it.
struct ListRowSlot: Hashable, CustomStringConvertible {
  let path: [_ViewSlot]
  let id: AnyHashable?
  let name: AnyHashable?

  var description: String {
    name.map { String(describing: $0.base) }
      ?? path.map(\.description).joined(separator: "/")
  }
}

/// The rows of a list's content, found once for each value of the list.
///
/// The rows of a `ForEach` whose elements are one view each are counted and named from its
/// data, and each is built only when it is asked for. The other rows are built at once,
/// since only their views say how many there are.
///
/// A `ForEach`, a group and a branch hold rows, not a row: the rows they hold are listed,
/// also through the modifiers and the views around them, each modifier then being around
/// each row. The key of a `ForEach` names the first ``Item`` each of its elements holds, or
/// the first row of an element that holds none, when it is a `Value`. An `.id` on a row that
/// is one names it instead, as the nearer of the two. The key of an element that can hold
/// another `ForEach` names a section and none of its rows, however many rows the section has.
final class ListRowTable<Value: Hashable> {
  /// Rows that stand next to each other.
  private enum Run {
    case built([ListRow<Value>])
    /// The elements of a `ForEach`, one row each, inside the views around them.
    case keyed(any _KeyedViewList, in: Surroundings)

    var count: Int {
      switch self {
      case .built(let rows): rows.count
      case .keyed(let list, _): list._count
      }
    }

    var isEmpty: Bool {
      switch self {
      case .built(let rows): rows.isEmpty
      case .keyed(let list, _): list._isEmpty
      }
    }
  }

  /// How many rows there are.
  var count: Int { (runs.last?.start ?? 0) + (runs.last?.run.count ?? 0) }
  /// Whether there are none.
  var isEmpty: Bool { runs.isEmpty }
  /// Whether a key or a click can select any row.
  private(set) lazy var hasSelectableRow = (0..<count).contains { self[$0].isSelectable }
  private let content: any View
  /// The environment of the list, which the rows can depend on.
  private let environment: EnvironmentValues
  private lazy var runs = Self.runs(of: content, in: environment)
  /// The value last looked for, and where it was.
  private var found: (value: Value, index: Int?)?

  init(_ content: any View, in environment: EnvironmentValues = EnvironmentValues()) {
    self.content = content
    self.environment = environment
  }

  /// The table of the same content in `environment`, whose rows are found when they are
  /// first asked for.
  func reading(_ environment: EnvironmentValues) -> ListRowTable {
    ListRowTable(content, in: environment)
  }

  /// The index of the first row that `value` names, looked for from `hint` outwards; `nil`
  /// when none is.
  func index(of value: Value, near hint: Int?) -> Int? {
    if let found, found.value == value {
      return found.index
    }
    let hint = hint ?? 0
    var index: Int?
    for (start, run) in runs {
      switch run {
      case .built(let rows):
        index = rows.firstIndex { $0.value == value }
      case .keyed(let list, let surroundings):
        index = Self.offset(
          of: value, in: list, inside: surroundings, near: hint - start)
      }
      if let offset = index {
        index = start + offset
        break
      }
    }
    found = (value, index)
    return index
  }

  private func run(at index: Int) -> (start: Int, run: Run) {
    var low = 0
    var high = runs.count - 1
    while low < high {
      let middle = (low + high + 1) / 2
      if runs[middle].start <= index {
        low = middle
      } else {
        high = middle - 1
      }
    }
    return runs[low]
  }

  /// The row at `index`, built now if it is not built.
  subscript(index: Int) -> ListRow<Value> {
    let (start, run) = self.run(at: index)
    switch run {
    case .built(let rows):
      return rows[index - start]
    case .keyed(let list, let surroundings):
      return Self.element(of: list, at: index - start, inside: surroundings).row
    }
  }
}

// MARK: - Finding rows

extension ListRowTable {
  /// What a row's own views say of it.
  private struct Parts {
    /// The item the row is, bare or inside wrappers, if it is one.
    var item: Item?
    /// The outermost `.id` on the row.
    var id: AnyHashable?
    /// Whether neither the item nor a view around it is disabled or inert.
    var isEnabled = true
    /// Whether another value of the row's type can have other views in it, and so an `.id`
    /// where this one has none.
    var dependsOnValue = false
  }

  /// What stands around rows inside the views that hold them.
  private struct Surroundings {
    /// The slots of the views around the rows.
    var path: [_ViewSlot] = []
    /// What the views around the rows add to each, from the outermost in.
    var modifiers: [any _SpreadableView] = []
    var environment: EnvironmentValues
    /// Whether no view around the rows makes them inert.
    var isEnabled = true
  }

  /// A row found inside the views that hold rows, and the key its `ForEach` names it by.
  private struct Found {
    let child: _ViewChild
    let surroundings: Surroundings
    let parts: Parts
    var key: AnyHashable?

    var row: ListRow<Value> {
      let value = parts.id?.base as? Value ?? key?.base as? Value
      var view = child.view
      var slot = child.slot
      if !surroundings.path.isEmpty {
        // The slot holds the id of the row, so the `.id` around the row is left out.
        slot = .explicit(
          ListRowSlot(
            path: surroundings.path + [slot], id: parts.id,
            name: value.map { AnyHashable($0) }))
        view = (view as? any IdentifiedRow)?.held ?? view
      }
      view = ListRowTable.listed(view)
      if parts.item == nil, !(view is any LeafView) {
        // What the row holds can become empty while the list stands, as a timeline's
        // content does, and the row then stays in its place.
        view = Self.kept(view)
      }
      for modifier in surroundings.modifiers.reversed() {
        view = modifier._spread(over: view)
      }
      return ListRow(
        child: _ViewChild(
          slot: slot, view: view, environment: child.environment,
          environmentOverrides: child.environmentOverrides),
        value: value,
        isSelectable: value != nil && parts.isEnabled && surroundings.isEnabled)
    }

    /// `view` as one view of the list, also while it holds none.
    private static func kept(_ view: some View) -> any View {
      _StackedLayout { view }
    }
  }

  private static func runs(
    of content: any View, in environment: EnvironmentValues
  ) -> [(start: Int, run: Run)] {
    var runs: [(start: Int, run: Run)] = []
    var count = 0
    var found: [Found] = []
    func close(_ run: Run) {
      if !run.isEmpty {
        runs.append((count, run))
        count += run.count
      }
    }
    func add(_ child: _ViewChild, inside surroundings: Surroundings) {
      if let list = child.view as? any _KeyedViewList,
        type(of: list)._elementCount != .unknown
      {
        close(.built(found.map(\.row)))
        found = []
        var inside = surroundings
        inside.path.append(child.slot)
        close(.keyed(list, in: inside))
      } else if let list = child.view as? any _ViewList, !(list is any _KeyedViewList),
        child.slot.namingID == nil
      {
        var inside = surroundings
        inside.path.append(child.slot)
        list._visitChildren(in: surroundings.environment, environmentOverrides: []) {
          add($0, inside: inside)
        }
      } else if let (held, inside) = opened(child, inside: surroundings) {
        add(held, inside: inside)
      } else {
        collect(child, inside: surroundings, into: &found)
      }
    }
    _visitLayoutChildren(content, in: environment, environmentOverrides: []) {
      add($0, inside: Surroundings(environment: $0.environment))
    }
    close(.built(found.map(\.row)))
    return runs
  }

  /// The row that the element of `list` at `offset` is, built now.
  private static func element(
    of list: any _KeyedViewList, at offset: Int, inside surroundings: Surroundings
  ) -> Found {
    let key = list._key(at: offset)
    let child = _ViewChild(
      slot: .id(key), view: list._element(at: offset),
      environment: surroundings.environment, environmentOverrides: [])
    var rows: [Found] = []
    collect(child, inside: surroundings, into: &rows)
    return rows[0]
  }

  /// The offset of the element of `list` that `value` names, looked for from `hint`
  /// outwards.
  ///
  /// The keys answer without building an element. An `.id` on the elements names them
  /// before their keys do, and only building them says what it is, so where they can have
  /// one, a value that is no key is looked for in the elements.
  private static func offset(
    of value: Value, in list: any _KeyedViewList, inside surroundings: Surroundings,
    near hint: Int
  ) -> Int? {
    func names(_ offset: Int) -> Bool {
      element(of: list, at: offset, inside: surroundings).row.value == value
    }
    if type(of: list)._keyType == Value.self {
      let offset = list._offset(ofKey: AnyHashable(value), near: hint)
      if let offset, names(offset) {
        return offset
      }
      let parts = element(of: list, at: 0, inside: surroundings).parts
      guard
        parts.id?.base is Value || parts.dependsOnValue
          || type(of: list)._elementCount == .oneOfSeveral
      else {
        return nil
      }
    }
    let count = list._count
    let middle = Swift.min(Swift.max(hint, 0), count - 1)
    for distance in 0..<count {
      if middle + distance < count, names(middle + distance) {
        return middle + distance
      }
      if distance > 0, middle - distance >= 0, names(middle - distance) {
        return middle - distance
      }
    }
    return nil
  }

  /// The rows `child` is or holds, added to `rows`.
  ///
  /// - Returns: Whether `child` holds views made from data, which its type does not say when
  ///   an `AnyView` hides them.
  @discardableResult
  private static func collect(
    _ child: _ViewChild, inside surroundings: Surroundings, into rows: inout [Found]
  ) -> Bool {
    let start = rows.count
    var holdsData = child.view is any _KeyedViewList
    if let list = child.view as? any _ViewList {
      var inside = surroundings
      inside.path.append(child.slot)
      list._visitChildren(in: surroundings.environment, environmentOverrides: []) {
        if collect($0, inside: inside, into: &rows) {
          holdsData = true
        }
      }
    } else if let (held, inside) = opened(child, inside: surroundings) {
      holdsData = collect(held, inside: inside, into: &rows)
    } else {
      rows.append(
        Found(child: child, surroundings: surroundings, parts: parts(of: child)))
    }
    if let key = child.slot.namingID, start < rows.count, !holdsData,
      !holdsKeyedViews(type(of: child.view))
    {
      let first = rows[start...].firstIndex { $0.parts.item != nil } ?? start
      if !(rows[first].key?.base is Value) {
        rows[first].key = key
      }
    }
    return holdsData
  }

  private static func holdsKeyedViews(_ type: any View.Type) -> Bool {
    var passed: Set<ObjectIdentifier> = []
    return _holdsKeyedViews(type, passing: &passed)
  }

  /// What a view around several rows holds, and what stands around it there; `nil` when
  /// `child` is one row, whatever is around that row.
  ///
  /// The nearest `.id` around the rows names what it is written on, as a key does.
  private static func opened(
    _ child: _ViewChild, inside surroundings: Surroundings
  ) -> (held: _ViewChild, inside: Surroundings)? {
    guard !(child.view is any _ViewList), _heldCount(of: type(of: child.view)) != .one
    else {
      return nil
    }
    var inside = surroundings
    var child = child
    var id: AnyHashable?
    while !(child.view is any _ViewList) {
      guard
        let (held, environment, around) = _lookedThrough(
          child.view, in: inside.environment)
      else {
        return nil
      }
      inside.path.append(child.slot)
      inside.environment = environment
      if let around {
        inside.modifiers.append(around)
        if (around as? any _InertView)?.isInert == true {
          inside.isEnabled = false
        }
      }
      id = (child.view as? any IdentifiedRow)?.rowID ?? id
      child = _ViewChild(
        slot: id.map { .explicit($0) } ?? .index(0), view: held, environment: environment,
        environmentOverrides: [])
    }
    return (child, inside)
  }

  /// What the views around a row's content say of the row `child`, from the outermost in.
  ///
  /// A view that holds several is looked into for its first, whose item is the row's, but
  /// what is disabled in it is a part of the row and not the row.
  private static func parts(of child: _ViewChild) -> Parts {
    var parts = Parts()
    var isWhole = true
    var current = child
    while true {
      if let item = current.view as? Item {
        parts.item = item
        parts.isEnabled = parts.isEnabled && !item.isDisabled
        return parts
      }
      if current.view is AnyView || current.view is any _ViewList {
        parts.dependsOnValue = true
      }
      if isWhole, (current.view as? any _InertView)?.isInert == true {
        parts.isEnabled = false
      }
      if let decorated = (current.view as? any _DecoratedView)?._decorated {
        current = _ViewChild(
          slot: .index(0), view: decorated, environment: current.environment,
          environmentOverrides: current.environmentOverrides)
        continue
      }
      guard let structural = current.view as? any _StructuralView else {
        return parts
      }
      var first: _ViewChild?
      structural._visitChildren(
        in: current.environment, environmentOverrides: current.environmentOverrides
      ) { child in
        if first == nil {
          first = child
        } else {
          isWhole = false
        }
      }
      guard let first else {
        return parts
      }
      if parts.id == nil, case .explicit(let explicit) = first.slot {
        parts.id = explicit
      }
      current = first
    }
  }

  /// `view` as a list holds it: an item, bare or given an `.id`, without its own action,
  /// so that a click on the row reaches the list and not the item.
  private static func listed(_ view: any View) -> any View {
    (view as? Item)?.listed() ?? (view as? any IdentifiedRow)?.listed() ?? view
  }
}

extension _ViewSlot {
  /// What the `ForEach` or the `.id` around a view knows it by, if either is.
  fileprivate var namingID: AnyHashable? {
    guard case .explicit(let id) = self else {
      return keyedID
    }
    return id
  }
}

/// A row given an `.id`.
private protocol IdentifiedRow: View {
  /// The row inside the `.id`.
  var held: any View { get }
  /// The id.
  var rowID: AnyHashable { get }

  /// This row, with the item it holds as a list holds it.
  func listed() -> any View
}

extension _IDView: IdentifiedRow {
  fileprivate var held: any View { content }
  fileprivate var rowID: AnyHashable { AnyHashable(id) }

  fileprivate func listed() -> any View {
    guard let item = content as? Item else {
      return self
    }
    return ListedItemID(item: item.listed(), id: AnyHashable(id))
  }
}

/// An item given an `.id`, held as a list holds it: the same one child under the same slot
/// as the `.id` makes, around the item without its own action.
private struct ListedItemID: View, _StructuralView {
  typealias Body = Never

  let item: Item
  let id: AnyHashable

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visit(
      _ViewChild(
        slot: .explicit(id), view: item, environment: environment,
        environmentOverrides: environmentOverrides))
  }
}
