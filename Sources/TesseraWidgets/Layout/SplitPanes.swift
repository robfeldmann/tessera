import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The panes of a ``SplitView``, the dividers between them, and the lines around them.
///
/// Its children are the panes, with a divider after each one that has another in sight
/// after it, and then the edges. The dividers and edges are drawn over the panes. The views
/// the content holds are a pane each, as are the elements of a list among them. Of a split over shares a hidden view is
/// none; of a split over controlled panes a hidden or collapsed one is a pane that is out of
/// sight, which keeps its state.
struct SplitPanes<Content: View>: View, _LayoutView, _LayoutValueProvider,
  _FractionView, _PaneStackView
{
  typealias Body = Never

  let variant: SplitVariant
  let axis: Axis
  let minimum: SplitMinimum?
  let height: Extent?
  let activeHandle: Int?
  /// Whether the panes' content is flush with their edges.
  let isInset: Bool
  let props: CommonProps
  /// Whether what holds the split gives it a height to fill.
  let givesHeight: Bool
  /// Whether the split stands in a column.
  let isInColumn: Bool
  let splitState: SplitState
  /// The split state's count of moves as the view was built.
  let moves: Int
  let sizes: () -> [Double]
  /// Tells the program the shares as a divider moves; `nil` keeps them in ``splitState``.
  let writes: (([Double]) -> Void)?
  /// Tells the program the shares once a divider stands elsewhere.
  let changed: (([Double]) -> Void)?
  /// The panes the application controls, `nil` in a split over shares.
  let controlled: SplitControlledPanes?
  let content: Content

  private var layout: SplitLayout {
    SplitLayout(
      hasRing: variant == .hairline, axis: axis, minimum: minimum, height: height,
      fillsHeight: fillsHeight, panes: controlled?.panes)
  }

  /// Whether the split takes the height it is offered: over controlled panes with no
  /// height of its own, and over shares as a pane, where it grows in a column, and where a
  /// row stretches it.
  private var fillsHeight: Bool {
    if controlled != nil {
      return height == nil
    }
    return givesHeight || isInColumn && (props.grow ?? 0) > 0
  }

  /// A height that is a fraction, which a column offers its own height for.
  private var fractions: FrameFractions {
    var fractions = FrameFractions()
    fractions.height = FrameFractions.Axis(greatest: height?.fraction)
    return fractions
  }

  var _hasFraction: Bool {
    height?.fraction != nil
  }

  func _hasSameLayout(as other: any View) -> Bool {
    // The shares are not compared: what they were last laid out from is the split state's own, and
    // a divider that moved them since counts a move.
    guard let other = other as? Self else {
      return false
    }
    return layout == other.layout && moves == other.moves
      && (controlled != nil || splitState.follows(other.sizes()))
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    switch key {
    case ObjectIdentifier(SplitPaneFillKey.self):
      SplitPaneFill.split(splitState, joins: variant == .hairline)
    case ObjectIdentifier(_StandsUnboxedKey.self): true
    case ObjectIdentifier(_FrameFractionsKey.self): fractions
    case ObjectIdentifier(ScrollsRowsKey.self): height == nil ? true : nil
    default: nil
    }
  }

  func _hasSameLayoutValues(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return variant == other.variant && (height == nil) == (other.height == nil)
      && fractions == other.fractions
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var panes: [(index: Int, isShown: Bool, child: _ViewChild)] = []
    var count = 0
    visitEachChild(
      of: content, in: environment, environmentOverrides: environmentOverrides
    ) { child in
      let isHidden = child.view.modifierProps.hidden == true
      if controlled != nil || !isHidden {
        panes.append((count, !isHidden, child))
      }
      count += 1
    }
    var childless: [Int] = []
    if let configuration = controlled?.panes {
      var ids = Set<AnyHashable>()
      guard configuration.allSatisfy({ ids.insert($0.id).inserted }) else {
        return
      }
      // Children and panes are matched in order. A child past the last pane is not drawn,
      // and a pane past the last child is out of sight, as a collapsed one is.
      panes.removeLast(max(panes.count - configuration.count, 0))
      childless = Array(panes.count..<configuration.count)
      count = panes.count
      for position in panes.indices where configuration[position].isCollapsed {
        panes[position].isShown = false
      }
    }
    let places = panes.filter(\.isShown).map {
      SplitPanePlace(index: $0.index, count: count, isShown: true)
    }
    var environment = environment
    environment._stackAxis = axis
    let overrides: [EnvironmentOverride] = [
      .named("stackAxis")
    ]
    let hidden = panes.filter { !$0.isShown }.map(\.index) + childless
    var shown = 0
    for (index, isShown, pane) in panes {
      var inPane = pane.environment
      inPane._stackAxis = axis
      let framed = framed(
        pane.view, at: isShown ? shown : places.count, of: places.count,
        place: SplitPanePlace(index: index, count: count, isShown: isShown))
      visit(
        _ViewChild(
          slot: controlled.map { .id($0.panes[index].id) } ?? pane.slot, view: framed,
          environment: inPane,
          environmentOverrides: pane.environmentOverrides + overrides))
      guard isShown else {
        continue
      }
      shown += 1
      // A divider follows the pane before it, so Tab reaches it between the two panes.
      guard shown < places.count else {
        continue
      }
      let leading = places[shown - 1]
      let trailing = places[shown]
      let pair = (leading: id(of: leading), trailing: id(of: trailing))
      visit(
        _ViewChild(
          slot: .explicit(
            AnyHashable(
              _SplitViewDividerID(
                axis: axis, leading: pair.leading, trailing: pair.trailing))),
          view: divider(
            between: pair, after: leading.index, in: places, hiding: hidden),
          environment: environment,
          environmentOverrides: environmentOverrides + [.named("stackAxis")]))
    }
    visit(
      _ViewChild(
        slot: .explicit(AnyHashable(SplitEdgesID())),
        view: SplitEdges(hasRing: variant == .hairline, splitState: splitState),
        environment: environment,
        environmentOverrides: environmentOverrides + [.named("stackAxis")]))
  }

  /// The identity a divider knows the pane at `place` by.
  private func id(of place: SplitPanePlace) -> AnyHashable {
    controlled?.panes[place.index].id ?? AnyHashable(place.index)
  }

  /// The pane in sight number `index` of `shown`, or one out of sight.
  private func framed(
    _ content: any View, at index: Int, of shown: Int, place: SplitPanePlace
  ) -> any View {
    func open<Pane: View>(_ content: Pane) -> any View {
      SplitPane(
        isCard: variant != .hairline, isInset: isInset, index: index,
        isLast: index == shown - 1, place: place, minimum: minimum,
        splitState: splitState,
        content: content)
    }
    return open(content)
  }

  /// The divider after the child at `index`, between the panes `pair`.
  private func divider(
    between pair: (leading: AnyHashable, trailing: AnyHashable), after index: Int,
    in places: [SplitPanePlace], hiding hidden: [Int]
  ) -> _SplitViewDivider {
    let (splitState, sizes, writes, changed) = (splitState, sizes, writes, changed)
    let panes: Binding<[SplitViewPane]>
    if let controlled {
      panes = controlled.binding(hiding: hidden)
    } else if writes == nil && changed == nil {
      panes = .constant(splitState.panes)
    } else {
      panes = Binding(
        get: { splitState.panes },
        set: { splitState.move(to: $0.map(\.sizing.ideal), writes: writes) })
    }
    var divider = _SplitViewDivider(
      axis: axis, leading: pair.leading, trailing: pair.trailing, panes: panes,
      variant: variant)
    divider.isActive = activeHandle == index
    if let changed {
      if controlled == nil {
        divider.settled = { _ in
          splitState.adopt(sizes(), places: places)
          changed(splitState.change)
        }
      } else {
        divider.settled = { cells in
          let shown = places.map(\.index)
          let total = Double(cells.reduce(0, +))
          var shares = Array(repeating: 0.0, count: places.first?.count ?? 0)
          for (index, cells) in zip(shown, cells) where total > 0 {
            shares[index] = Double(cells) / total
          }
          changed(SplitState.told(shares, shown: shown))
        }
      }
    }
    return divider
  }

  func _sizeThatFits(
    _ proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    let subviews = Subviews(subviews)
    adoptSizes(for: subviews)
    return layout.sizeThatFits(proposal, subviews: subviews, splitState: splitState)
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    let subviews = Subviews(subviews)
    adoptSizes(for: subviews)
    layout.place(
      in: bounds, proposal: proposal, subviews: subviews, splitState: splitState)
  }

  private func adoptSizes(for subviews: Subviews) {
    if controlled == nil {
      splitState.adopt(sizes(), places: subviews.shownPanes.map(\.place))
    }
  }
}

private struct SplitEdgesID: Hashable {}

/// The panes the application controls in a ``SplitView``: as they were when the view was
/// built, which is what layout reads, and the binding the dividers write through.
struct SplitControlledPanes {
  let panes: [SplitViewPane]
  let binding: Binding<[SplitViewPane]>

  /// The binding as a divider sees it, with the panes of the hidden children `hidden`
  /// collapsed.
  func binding(hiding hidden: [Int]) -> Binding<[SplitViewPane]> {
    let hidden = hidden.filter { !panes[$0].isCollapsed }
    guard !hidden.isEmpty else {
      return binding
    }
    @Sendable func collapsing(_ panes: [SplitViewPane]) -> [SplitViewPane] {
      var panes = panes
      for index in hidden where index < panes.count {
        panes[index].isCollapsed = true
      }
      return panes
    }
    guard !binding.isConstant else {
      return .constant(collapsing(binding.wrappedValue))
    }
    return Binding(
      get: { collapsing(binding.wrappedValue) },
      set: { panes in
        var panes = panes
        for index in hidden where index < panes.count {
          panes[index].isCollapsed = false
        }
        binding.wrappedValue = panes
      })
  }
}

/// Where a pane of a split stands among the split's children, the hidden ones counted.
struct SplitPanePlace: Equatable {
  let index: Int
  /// How many children the split has.
  let count: Int
  /// Whether the pane is in sight: not collapsed, nor hidden.
  let isShown: Bool
}

/// The layout value that says which of its split's children a pane is.
private enum SplitPanePlaceKey: LayoutValueKey {
  static var defaultValue: SplitPanePlace? { nil }
}

extension Subviews {
  /// The panes of a split that are in sight.
  fileprivate var shownPanes: [(subview: Element, place: SplitPanePlace)] {
    var shown: [(subview: Element, place: SplitPanePlace)] = []
    for subview in self {
      if let place = subview[SplitPanePlaceKey.self], place.isShown {
        shown.append((subview, place))
      }
    }
    return shown
  }

  /// The dividers of a split: its subviews that are no pane, without the edges, the last.
  fileprivate var dividers: [Element] {
    dropLast().filter { $0[SplitPanePlaceKey.self] == nil }
  }
}

/// How a ``SplitView`` shares its cells among its panes, given its subviews: the panes, the
/// dividers between those in sight, and the edges.
///
/// Controlled panes get the cells their sizing asks for, and shares of the cells are those
/// of ``SplitState``.
private struct SplitLayout: Equatable {
  /// The panes in sight as the resolver sizes them, with a cell for each divider
  /// between two.
  private struct Solution {
    var items: [SpaceItem] = []
    /// The cells along the axis inside the ring, `nil` for as many as the panes ask.
    var available: Int?
    var cells: [Int] = []
    /// The cells of the panes and dividers.
    var total = 0
  }

  /// The most cells a minimum asks for: past any screen, and few enough to add up and to
  /// lay a pane out in.
  private static let widestFloor = Int(UInt16.max)

  /// The rows of a stacked split over shares that is given no height.
  private static let stackedRows = 12

  /// Whether one ring stands around all the panes, rather than one around each.
  let hasRing: Bool
  let axis: Axis
  let minimum: SplitMinimum?
  let height: Extent?
  let fillsHeight: Bool
  /// The controlled panes, `nil` in a split over shares.
  let panes: [SplitViewPane]?  // swiftlint:disable:this discouraged_optional_collection

  /// The cells of the ring along either axis.
  private var ring: Int { hasRing ? 2 : 0 }

  private func solve(
    _ configuration: [SplitViewPane], main: Int?, cross: Int?,
    shown: [(subview: Subviews.Element, place: SplitPanePlace)]
  ) -> Solution {
    var solution = Solution()
    solution.available = main.map { max($0 - ring, 0) }
    let cross = cross.map { max($0 - ring, 0) }
    let room = max((solution.available ?? 0) - (shown.count - 1), 0)
    for (position, pane) in shown.enumerated() {
      if position > 0 {
        solution.items.append(.fixed(1))
      }
      let sizing = configuration[pane.place.index].sizing
      var floor =
        switch sizing.minimum {
        case .cells(let cells): cells
        case .content:
          length(of: pane.subview.sizeThatFits(proposedSize(main: nil, cross: cross)))
        }
      floor = max(floor, min(asked(at: pane.place.index, in: room), Self.widestFloor))
      floor = min(floor, sizing.maximum ?? floor)
      solution.items.append(
        .range(
          minimum: floor, ideal: max(sizing.ideal, floor), maximum: sizing.maximum,
          priority: pane.subview.priority))
    }
    let allocations = SpaceResolver.resolve(
      available: solution.available, items: solution.items)
    solution.cells = shown.indices.map { allocations[2 * $0] }
    solution.total = _saturatingSum(allocations)
    return solution
  }

  /// The rows a split over controlled panes has of those offered: its height, or all.
  private func controlledRows(of proposal: ProposedSize) -> Int? {
    let offered = proposal.height.map { max($0, 0) }
    guard let rows = height?.cells(of: proposal.fractionBase.height) else {
      return offered
    }
    return min(rows, offered ?? rows)
  }

  private func length(of size: TerminalSize) -> Int {
    axis == .horizontal ? size.columns : size.rows
  }

  private func proposedSize(main: Int?, cross: Int?) -> ProposedSize {
    axis == .horizontal
      ? ProposedSize(width: main, height: cross)
      : ProposedSize(width: cross, height: main)
  }

  /// The size of a split over controlled panes: the cells they and their dividers take
  /// along the axis, and across it those offered.
  private func size(
    of configuration: [SplitViewPane], _ proposal: ProposedSize,
    shown: [(subview: Subviews.Element, place: SplitPanePlace)]
  ) -> TerminalSize {
    let isUpright = axis == .horizontal
    let columns = proposal.width.map { max($0, 0) }
    let rows = controlledRows(of: proposal)
    let cross = isUpright ? rows : columns
    let solution = solve(
      configuration, main: isUpright ? columns : rows, cross: cross, shown: shown)
    let along = solution.total + ring
    let across =
      cross
      ?? zip(shown, solution.cells).map { pane, cells in
        let size = pane.subview.sizeThatFits(proposedSize(main: cells, cross: nil))
        return isUpright ? size.rows : size.columns
      }.reduce(0, max) + ring
    return isUpright
      ? TerminalSize(columns: along, rows: across)
      : TerminalSize(columns: across, rows: along)
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews, splitState: SplitState)
    -> TerminalSize
  {
    let shown = subviews.shownPanes
    guard !shown.isEmpty else {
      return TerminalSize(columns: 0, rows: 0)
    }
    if let panes {
      return size(of: panes, proposal, shown: shown)
    }
    let columns =
      proposal.width.map { max($0, 0) } ?? ring
      + shown.map { $0.subview.sizeThatFits(.unspecified).columns }
      .reduce(axis == .horizontal ? shown.count - 1 : 0) {
        axis == .horizontal ? $0 + $1 : max($0, $1)
      }
    let rows = rows(
      offered: proposal.height, asked: height?.cells(of: proposal.fractionBase.height),
      columns: columns, shown: shown, splitState: splitState)
    return TerminalSize(columns: columns, rows: rows)
  }

  private func rows(
    offered: Int?, asked: Int?, columns: Int,
    shown: [(subview: Subviews.Element, place: SplitPanePlace)], splitState: SplitState
  ) -> Int {
    let offered = offered.map { max($0, 0) }
    if fillsHeight, let offered {
      return offered
    }
    let rows: Int
    if let asked {
      rows = asked
    } else if axis == .vertical {
      rows = Self.stackedRows
    } else {
      let cells = splitState.cells(
        of: room(in: columns, count: shown.count),
        floors: floors(of: shown.map(\.place), in: columns))
      rows =
        zip(shown, cells).map { pane, cells in
          pane.subview.sizeThatFits(ProposedSize(width: cells, height: nil)).rows
        }.reduce(0, max) + ring
    }
    return min(rows, offered ?? rows)
  }

  func place(
    in bounds: Rect, proposal: ProposedSize, subviews: Subviews, splitState: SplitState
  ) {
    let shown = subviews.shownPanes
    guard !shown.isEmpty else {
      return
    }
    let count = shown.count
    let isUpright = axis == .horizontal
    let inset = ring / 2
    let inside = Rect(
      column: bounds.origin.column + inset, row: bounds.origin.row + inset,
      columns: max(bounds.size.columns - ring, 0), rows: max(bounds.size.rows - ring, 0))
    let main = length(of: bounds.size)
    let insideMain = length(of: inside.size)
    let solution: Solution
    var defaults: [Int] = []
    if let panes {
      solution = solve(
        panes,
        main: isUpright ? proposal.width : controlledRows(of: proposal),
        cross: isUpright ? bounds.size.rows : bounds.size.columns, shown: shown)
    } else {
      let floors = floors(of: shown.map(\.place), in: main)
      let room = room(in: main, count: count)
      let cells = splitState.cells(of: room, floors: floors)
      defaults = splitState.defaultCells(of: room, floors: floors)
      let items = zip(cells, floors).flatMap { cells, floor -> [SpaceItem] in
        [.range(minimum: floor, ideal: cells, maximum: nil, priority: 0), .fixed(1)]
      }.dropLast()
      let total = cells.reduce(0, +) + count - 1
      solution = Solution(
        items: Array(items), available: total, cells: cells, total: total)
    }
    let cells = solution.cells

    /// The cells of `inside` from `start`, `length` of them or as many as are left.
    func part(from start: Int, length: Int) -> Rect {
      let start = min(start, insideMain)
      let length = min(length, insideMain - start)
      return isUpright
        ? Rect(
          column: inside.origin.column + start, row: inside.origin.row, columns: length,
          rows: inside.size.rows)
        : Rect(
          column: inside.origin.column, row: inside.origin.row + start,
          columns: inside.size.columns, rows: length)
    }

    var starts: [Int] = []
    var start = 0
    for cells in cells {
      starts.append(start)
      start += cells + 1
    }
    let parts = zip(starts, cells).map { part(from: $0, length: $1) }
    splitState.place(
      cells: cells,
      cuts: zip(cells, parts).map {
        $0 - (isUpright ? $1.size.columns : $1.size.rows)
      },
      isUpright: isUpright)

    for index in 0..<count {
      let part = parts[index]
      // A card is cut as it stands; the ring stands around what is in sight.
      let offered =
        hasRing
        ? part.size
        : TerminalSize(
          columns: isUpright ? cells[index] : part.size.columns,
          rows: isUpright ? part.size.rows : cells[index])
      shown[index].subview.place(
        at: part.origin,
        proposal: ProposedSize(width: offered.columns, height: offered.rows), clip: part)
    }

    let total = cells.reduce(0, +)
    for (index, divider) in subviews.dividers.enumerated() {
      divider[_SplitDividerGeometryKey.self]?.adopt(
        available: solution.available, items: solution.items, defaults: defaults,
        pair: index,
        leading: cells[index], trailing: cells[index + 1], total: total)
      let line = part(from: starts[index + 1] - 1, length: 1)
      divider.place(
        at: line.origin,
        proposal: ProposedSize(width: line.size.columns, height: line.size.rows),
        clip: line)
    }
    subviews[subviews.count - 1].place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows),
      clip: bounds)
  }

  /// The cells `count` panes share of `length` cells along the split.
  private func room(in length: Int, count: Int) -> Int {
    max(length - ring - (count - 1), 0)
  }

  /// The least cells of the pane at each of `places`: its minimum, and never less than a
  /// cell, or a card's ring and a cell inside it.
  private func floors(of places: [SplitPanePlace], in length: Int) -> [Int] {
    let room = room(in: length, count: places.count)
    return places.map { place in
      min(max(asked(at: place.index, in: room), hasRing ? 1 : 3), Self.widestFloor)
    }
  }

  /// The cells of `room` the split's minimum asks for the pane of the child at `index`.
  private func asked(at index: Int, in room: Int) -> Int {
    let least: Extent? =
      switch minimum {
      case .each(let minimums): index < minimums.count ? minimums[index] : nil
      case .every(let minimum): minimum
      case nil: nil
      }
    return least?.cells(of: room) ?? 0
  }
}

// MARK: - A pane

/// How the content of a split's pane stands in it.
enum SplitPaneFill: Equatable {
  /// Beside the pane's edges, as rows whose selection runs from edge to edge do.
  case flush
  /// A blank column from the edges at either side.
  case padded
  /// As the panes of a split, which stand in the pane's own cells. One that `joins` draws
  /// its lines into those around a pane that is no card, and has no ring of its own there.
  case split(SplitState, joins: Bool)

  /// Whether the content is a column in from the edges of a pane that is no card.
  var isPadded: Bool {
    switch self {
    case .flush, .split(_, joins: true): false
    case .padded, .split(_, joins: false): true
    }
  }
}

/// The layout value that says how a view stands in the pane it is.
enum SplitPaneFillKey: LayoutValueKey {
  static var defaultValue: SplitPaneFill { .padded }
}

/// One pane of a ``SplitView``: a card, or the cells between the lines around it. It scrolls
/// content taller than itself.
///
/// The thumb of a scroll view in a card is on the card's ring. In a pane without one it is
/// on the ring around the split where that is the pane's right edge, and in the blank
/// column before the divider in any other, which content that is flush with the pane's
/// edges leaves free while it overflows.
private struct SplitPane<Content: View>: View, _FocusRingHost, _LayoutView, _PaneView,
  _ScrollEdgeHost, _LayoutValueProvider, _LayoutValueRelay
{
  typealias Body = Never

  let isCard: Bool
  let isInset: Bool
  /// Which of the panes in sight it is.
  let index: Int
  /// Whether it is the last of them, which ends where the split does.
  let isLast: Bool
  let place: SplitPanePlace
  let minimum: SplitMinimum?
  let splitState: SplitState
  let content: Content
  var edgeRide: (() -> _ScrollEdgeRide?)?

  var isCollapsed: Bool { !place.isShown }

  var takesFocusWithinTint: Bool { true }

  func edgeInset(columns: Int, surfaceColumns: Int) -> Int {
    1
  }

  // The ring around the split stands past the pane's last column, not on it.
  func ringColumn(columns: Int) -> Int? {
    splitState.meetsRing(isLast: isLast) ? columns : nil
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(SplitPanePlaceKey.self) ? place : nil
  }

  func _hasSameLayoutValues(as other: any View) -> Bool {
    (other as? Self)?.place == place
  }

  // A split reads the priority of the view in the pane to share its cells.
  func _relaysLayoutValue(for key: ObjectIdentifier) -> Bool {
    key == ObjectIdentifier(_LayoutPriorityKey.self)
  }

  func _hasSameLayout(as other: any View) -> Bool {
    other is Self
  }

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    func add(_ index: Int, _ view: any View) {
      visit(
        _ViewChild(
          slot: .index(index), view: view, environment: environment,
          environmentOverrides: environmentOverrides))
    }
    // The pane holds its content in the same views in every look, so the content keeps its
    // state and its focus as the look changes. A split in the pane has cards of its own.
    add(
      0,
      Box { SplitPaneRows(content: rows(in: environment)) }
        .unpadded().frameless(!isCard).yieldingEdge())
    if !isCard {
      add(1, SplitPaneMark(isLast: isLast, splitState: splitState, ride: edgeRide))
    }
  }

  private func rows(in environment: EnvironmentValues) -> some View {
    ScrollViewport(
      pane: ScrollPane(
        fades: false, follows: false, noun: nil, mostRows: nil, fillsOffer: true)
    ) {
      SplitPaneColumn(
        isCard: isCard, isInset: isInset, index: index, isLast: isLast, minimum: minimum,
        splitState: splitState
      ) {
        Slot(SplitPaneContent(content: content))
          .environment(\._stackGivesHeight, true)
      }
      .environment(
        \.askedScrollIndicatorPlacement, environment.askedScrollIndicatorPlacement)
    }
    .environment(\.askedScrollIndicatorPlacement, .border)
  }

  func _sizeThatFits(
    _ proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    let content = Subviews(subviews)[0].sizeThatFits(proposal)
    return TerminalSize(
      columns: proposal.width ?? content.columns, rows: proposal.height ?? content.rows)
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    for subview in Subviews(subviews) {
      subview.place(
        at: bounds.origin,
        proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows),
        clip: bounds)
    }
  }
}

/// What the box of a pane holds, which says for the pane's content whether it stands
/// without that box.
private struct SplitPaneRows<Content: View>: View, _LayoutValueRelay {
  let content: Content

  var body: some View { content }

  func _relaysLayoutValue(for key: ObjectIdentifier) -> Bool {
    key == ObjectIdentifier(_StandsUnboxedKey.self)
  }
}

/// The content of a pane, stacked as one view, which its pane reads layout values from.
private struct SplitPaneContent<Content: View>: View, _LayoutValueSource {
  let content: Content

  var body: some View {
    _Stacked(holding: content)
  }
}

/// The content of a pane as its scroll view holds it: a blank column in from either side,
/// and offered the pane's rows, which the column is given and may exceed. Content that has
/// more rows than that, and in which nothing takes the rows it is offered by scrolling or
/// growing, is offered none and scrolls.
private struct SplitPaneColumn: Equatable, Layout {
  let isCard: Bool
  let isInset: Bool
  let index: Int
  let isLast: Bool
  /// What decides, with the room, whether the pane is cut at the split's edge.
  let minimum: SplitMinimum?
  let splitState: SplitState

  /// The columns between the pane's edge and its content.
  private func inset(of content: Subviews.Element) -> Int {
    switch content[SplitPaneFillKey.self] {
    case .flush: 0
    case .split where isCard: 0
    case .split(_, joins: true): -1
    case .padded, .split: isInset ? 0 : 1
    }
  }

  /// The proposal for `content` in a pane as wide as `proposal` offers and as tall as it
  /// gives, or as its content takes where it does neither.
  private func offer(_ proposal: ProposedSize, to content: Subviews.Element)
    -> ProposedSize
  {
    let inset = inset(of: content)
    // A pane gives its height. It is offered where a layout asks what a fraction is of.
    let paneRows = proposal.height ?? proposal.givenHeight?.rows
    if case .split(let inner, let joins) = content[SplitPaneFillKey.self] {
      inner.place =
        joins && !isCard ? SplitState.Place(split: splitState, isLast: isLast) : nil
    }
    let cut =
      splitState.isUpright && index < splitState.cuts.count ? splitState.cuts[index] : 0
    var offer = ProposedSize(
      width: proposal.width.map { max($0 + cut - 2 * inset, 0) },
      height: paneRows.map { $0 - 2 * min(inset, 0) })
    offer.givenHeight = offer.height.map { GivenHeight(rows: $0, by: .pane) }
    // Content with more rows than the pane, none of which takes what it is offered, would
    // be cut to the pane, so it is offered none and scrolls. A fraction in it is of the pane
    // all the same.
    let natural = ProposedSize(width: offer.width, height: nil, base: offer.fractionBase)
    if let rows = offer.height, !content[_TakesRowsKey.self],
      content.sizeThatFits(natural).rows > rows
    {
      offer = natural
    }
    if let width = offer.width, width > 1,
      needsColumn(for: content, offered: offer, in: paneRows)
    {
      offer = ProposedSize(
        width: width - 1, height: offer.height, givenHeight: offer.givenHeight,
        base: FractionBase(width: width - 1, height: offer.fractionBase.height))
    }
    // Content that takes the rows it is offered can hold more than they come to, as lines
    // over a list do. It is then offered as many as it needs, which it lays out the same in.
    if let rows = offer.height {
      let needed = content.sizeThatFits(offer).rows
      if needed > rows {
        offer = ProposedSize(
          width: offer.width, height: needed, givenHeight: offer.givenHeight,
          base: offer.fractionBase)
      }
    }
    return offer
  }

  /// Whether the thumb of the pane has no cell but the last column of `content`, which has
  /// more rows than the pane's `rows` or scrolls them itself.
  private func needsColumn(
    for content: Subviews.Element, offered offer: ProposedSize, in rows: Int?
  ) -> Bool {
    guard isInset, !isCard, content[SplitPaneFillKey.self].isPadded,
      !splitState.meetsRing(isLast: isLast)
    else {
      return false
    }
    return content[ScrollsRowsKey.self]
      || rows.map { content.sizeThatFits(offer).rows > $0 } ?? false
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard let content = subviews.first else {
      return TerminalSize(columns: proposal.width ?? 0, rows: 0)
    }
    let inset = inset(of: content)
    let size = content.sizeThatFits(offer(proposal, to: content))
    return TerminalSize(
      columns: proposal.width ?? size.columns + 2 * inset,
      rows: size.rows + 2 * min(inset, 0))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    guard let content = subviews.first else {
      return
    }
    let inset = inset(of: content)
    let origin = TerminalPosition(
      column: bounds.origin.column + inset, row: bounds.origin.row + min(inset, 0))
    content.place(
      at: origin, proposal: offer(proposal, to: content),
      clip: Rect(
        column: origin.column, row: origin.row,
        columns: max(bounds.size.columns - 2 * inset, 0),
        rows: bounds.size.rows - 2 * min(inset, 0)))
  }
}

// MARK: - Lines

/// The thumb of the scroll view in a pane without a ring, drawn in the pane's last column,
/// or handed to the ring where that is the pane's right edge.
private struct SplitPaneMark: _BlankLeafView, _LineLeaf, Equatable {
  typealias Body = Never

  let isLast: Bool
  let splitState: SplitState
  let ride: (() -> _ScrollEdgeRide?)?

  /// The ride is read as the mark is drawn, so which closure reads it does not matter.
  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.isLast == rhs.isLast && lhs.splitState === rhs.splitState
      && (lhs.ride == nil) == (rhs.ride == nil)
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func line(
    cells: Rect, at origin: TerminalPosition, environment: EnvironmentValues
  ) -> _DrawnLine? {
    guard splitState.meetsRing(isLast: isLast), let ride = ride?() else {
      return nil
    }
    return _DrawnLine(
      cells: cells, isUpright: true, ink: .rest, joins: false,
      thumb: _DrawnLine.Thumb(ride: ride, top: origin.row))
  }

  func render(
    in region: inout RenderRegion, environment: EnvironmentValues,
    at origin: TerminalPosition, around: _LinesAround
  ) {
    guard !splitState.meetsRing(isLast: isLast), let ride = ride?() else {
      return
    }
    let size = region.bounds.size
    ride.rider.drawEdge(
      in: &region, column: size.columns - 1, track: ride.rows.clamped(to: 0..<size.rows),
      environment: environment, riderEnvironment: ride.environment)
  }
}

/// The lines around the panes of a split, drawn after the dividers: the ring with its
/// joints, the thumb of the scroll view that ends at it, and the tips of the dividers, which
/// stand on the ring or on the cards' top edges.
private struct SplitEdges: _BlankLeafView, _LineLeaf, Equatable {
  typealias Body = Never

  let hasRing: Bool
  let splitState: SplitState

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func line(
    cells: Rect, at origin: TerminalPosition, environment: EnvironmentValues
  ) -> _DrawnLine? {
    nil
  }

  func render(
    in region: inout RenderRegion, environment: EnvironmentValues,
    at origin: TerminalPosition, around: _LinesAround
  ) {
    let size = region.bounds.size
    let pen = SplitLinePen(environment: environment, origin: origin, around: around)
    guard hasRing else {
      pen.drawTips(in: &region, row: 0, columns: 0..<size.columns, gap: 1) {
        !$0.joins && $0.cells.origin.row == origin.row
      }
      return
    }
    // A split in the pane of another draws its lines into that one's ring.
    guard splitState.place == nil, size.columns >= 2, size.rows >= 2 else {
      return
    }
    drawRing(in: &region, size: size, with: pen, environment: environment)
    pen.drawTips(in: &region, row: 0, columns: 1..<(size.columns - 1), gap: 0) {
      $0.joins && $0.cells.origin.row == origin.row + 1
    }
    let right = origin.column + size.columns - 1
    for line in around.lines {
      guard let thumb = line.thumb,
        line.cells.origin.column + line.cells.size.columns == right
      else {
        continue
      }
      let top = thumb.top - origin.row
      let rows = (thumb.ride.rows.lowerBound + top)..<(thumb.ride.rows.upperBound + top)
      thumb.ride.rider.drawEdge(
        in: &region, column: size.columns - 1,
        track: rows.clamped(to: 1..<(size.rows - 1)), environment: environment,
        riderEnvironment: thumb.ride.environment)
    }
  }

  private func drawRing(
    in region: inout RenderRegion, size: TerminalSize, with pen: SplitLinePen,
    environment: EnvironmentValues
  ) {
    let (right, bottom) = (size.columns - 1, size.rows - 1)
    for row in [0, bottom] {
      pen.draw(
        in: &region, from: TerminalPosition(column: 1, row: row), length: right - 1,
        isUpright: false, ink: .rest)
    }
    for column in [0, right] {
      pen.draw(
        in: &region, from: TerminalPosition(column: column, row: 1), length: bottom - 1,
        isUpright: true, ink: .rest)
    }
    let corners = [(0, 0, "╭"), (right, 0, "╮"), (0, bottom, "╰"), (right, bottom, "╯")]
    for (column, row, glyph) in corners {
      let cell = TerminalPosition(column: column, row: row)
      region.write(
        environment.charset == .ascii ? "+" : glyph, at: cell,
        style: pen.style(pen.ink(.rest, at: cell)))
    }
  }
}

extension SplitPanes: _RowTakingView {
  func _takesRows(in environment: EnvironmentValues) -> Bool {
    fillsHeight
  }
}

// The kinds that scroll rows of their own.
extension ANSIText: _RowTakingView {}
extension Code: _RowTakingView {}
extension Diff: _RowTakingView {}
extension DocumentView: _RowTakingView {}
extension Editor: _RowTakingView {}
extension JSON: _RowTakingView {}
extension Stacktrace: _RowTakingView {}
extension TableControl: _RowTakingView {}
extension TreeControl: _RowTakingView {}
