import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// The identity of the divider between two panes in sight along one axis. A change of
/// either pane, or of the axis, is another divider, with no focus and no drag.
struct _SplitViewDividerID: Hashable {
  let axis: Axis
  let leading: AnyHashable
  let trailing: AnyHashable
}

/// The handle between two panes of a ``SplitView``: a rule that takes focus and is dragged,
/// moving the two panes beside it. It is light at rest, heavy while it is focused or held,
/// and dim where neither pane can give a cell to the other.
///
/// It writes the two panes' ``SplitViewPaneSizing/ideal`` through the binding, and reads
/// their cells from the split's last layout, so a pane held at its content minimum, or one
/// that takes the room left over, moves from where it is drawn. A dim divider and one over a
/// constant binding take no input.
struct _SplitViewDivider: _LayoutValueProvider, StatefulView {
  let axis: Axis
  let leading: AnyHashable
  let trailing: AnyHashable
  let panes: Binding<[SplitViewPane]>

  var viewState = SplitDividerState()

  var body: some View {
    // A view reads that it has focus itself only through its content.
    EnvironmentReader { environment in
      _SplitViewRule(
        axis: axis,
        isLit: environment.isFocused || viewState.held != nil,
        isEnabled: environment.isEnabled,
        isFixed: panes.isConstant,
        geometry: viewState.geometry)
    }
  }

  var viewDescription: ViewDescription {
    ViewDescription(role: "rule")
  }

  var stateDescription: [String: DescriptionValue] {
    viewState.held == nil ? [:] : ["held": .bool(true)]
  }

  func makeViewState() -> SplitDividerState {
    SplitDividerState(geometry: SplitDividerGeometry())
  }

  func reconcile(_ state: inout SplitDividerState, isFocused: Bool) {
    // A divider that loses focus, as one behind a layer does, is told nothing of the
    // release.
    if state.isFocused, !isFocused {
      state.held = nil
    }
    state.isFocused = isFocused
  }

  func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(_SplitDividerGeometryKey.self) ? viewState.geometry : nil
  }

  func _hasSameLayoutValues(as other: any View) -> Bool {
    (other as? Self)?.viewState.geometry == viewState.geometry
  }
}

// MARK: - Interaction

extension _SplitViewDivider {
  var tabStopName: String? {
    "divider"
  }

  var declaredKeys: [KeyDeclaration] {
    guard isMovable else {
      return []
    }
    let (back, forward): (KeyCode, KeyCode) =
      axis == .horizontal ? (.left, .right) : (.up, .down)
    func move(
      _ code: KeyCode, by cells: Int, modifiers: Modifiers = []
    ) -> KeyDeclaration {
      KeyDeclaration(
        KeyPattern(code, modifiers: modifiers), label: "move",
        event: SplitDividerEvent.move(cells).described, priority: 4,
        isListed: modifiers.isEmpty)
    }
    return [
      move(back, by: -1),
      move(forward, by: 1),
      move(back, by: -5, modifiers: .shift),
      move(forward, by: 5, modifiers: .shift),
      KeyDeclaration(
        KeyPattern(.character("=")), label: "reset",
        event: SplitDividerEvent.reset.described, priority: 3),
    ]
  }

  /// Between panes side by side, one column each side of the handle is its own too. A row
  /// is about as tall as two columns are wide, so between stacked panes the handle is held
  /// by its own row, and the lower pane's first row takes its presses.
  var hitOutsets: EdgeInsets {
    switch axis {
    case .horizontal: EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1)
    case .vertical: .zero
    }
  }

  var isFocusable: Bool {
    isMovable
  }

  var pointerInterest: PointerInterest {
    isMovable ? .presses : []
  }

  private var isMovable: Bool {
    !panes.isConstant && viewState.geometry?.isAdjustable == true
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    let cell =
      switch axis {
      case .horizontal: pointer.position.column
      case .vertical: pointer.position.row
      }
    let event: SplitDividerEvent
    switch pointer.kind {
    case .press(.left):
      event = pointer.clickCount > 1 ? .reset : .press(cell)
    case .drag(.left) where viewState.held != nil:
      event = .drag(cell)
    case .release(.left) where viewState.held != nil,
      .release(nil) where viewState.held != nil:
      event = .release(cell)
    default:
      return nil
    }
    return event.described
  }

  func receive(_ event: DescribedEvent, state: inout SplitDividerState)
    -> EventDisposition
  {
    guard !panes.isConstant, let event = SplitDividerEvent(event),
      let geometry = state.geometry
    else {
      return .ignored
    }
    guard let pair = pair(in: geometry) else {
      state.held = nil
      return .ignored
    }
    switch event {
    case .move(let cells):
      move(pair, leadingTo: pair.leading + cells)
    case .reset:
      state.held = nil
      // Written even where the pair keeps its cells, so the ideals follow the defaults.
      write(pair, leading: pair.clamped(pair.defaultShare))
    case .press(let cell):
      state.held = SplitDividerHold(cell: cell)
    case .drag(let cell):
      if let held = state.held {
        state.held?.isDragged = true
        move(pair, leadingTo: geometry.leading + cell - held.cell)
      }
    case .release(let cell):
      // With no drag, the pointer asked for no move, wherever the layout put the divider.
      if let held = state.held, held.isDragged {
        move(pair, leadingTo: geometry.leading + cell - held.cell)
      }
      state.held = nil
    }
    return .handled
  }

  /// The two panes beside the divider as the binding has them now, resolved as the split
  /// last laid them out; `nil` when the panes in sight are no longer those.
  private func pair(in geometry: SplitDividerGeometry) -> SplitDividerPair? {
    let panes = panes.wrappedValue
    let shown = panes.indices.filter { !panes[$0].isCollapsed }
    guard shown.count == geometry.paneCount,
      let index = shown.indices.dropLast().first(where: {
        panes[shown[$0]].id == leading && panes[shown[$0 + 1]].id == trailing
      })
    else {
      return nil
    }
    return SplitDividerPair(
      geometry: geometry, panes: panes, shown: shown,
      cells: geometry.cells(ideals: shown.map { panes[$0].sizing.ideal }), index: index)
  }

  /// Moves the divider so the leading pane takes as near `target` cells as the two panes'
  /// limits allow; writes nothing when that is what it has.
  private func move(_ pair: SplitDividerPair, leadingTo target: Int) {
    let cells = pair.clamped(target)
    if cells != pair.leading {
      write(pair, leading: cells)
    }
  }

  /// Gives the leading pane of `pair` the cells `leading` and the trailing one the rest of
  /// the two, and writes their ideals, leaving every other pane the cells it has.
  private func write(_ pair: SplitDividerPair, leading: Int) {
    let shown = pair.shown
    var cells = pair.cells
    cells[pair.index] = leading
    cells[pair.index + 1] = pair.total - leading
    var configuration = pair.panes
    for position in pair.index...(pair.index + 1) {
      configuration[shown[position]].sizing.ideal = cells[position]
    }
    // A third pane drawn off its ideal would take a share of the move: every pane in sight
    // then asks for the cells it is to have.
    if pair.geometry.cells(ideals: shown.map { configuration[$0].sizing.ideal }) != cells
    {
      for (position, index) in shown.enumerated() {
        configuration[index].sizing.ideal = cells[position]
      }
    }
    if configuration != pair.panes {
      panes.wrappedValue = configuration
    }
  }
}

/// What a divider holds for itself: the split's last layout and a held press.
struct SplitDividerState: Equatable, Sendable {
  var geometry: SplitDividerGeometry?
  var held: SplitDividerHold?
  /// Whether the divider was focused at the last pass.
  var isFocused = false
}

/// A held press.
struct SplitDividerHold: Equatable, Sendable {
  /// The cell it took hold by, along the split's axis from the divider's own. The divider
  /// follows the pointer at that distance, wherever the layout puts it.
  let cell: Int
  /// Whether the pointer was dragged since.
  var isDragged = false
}

/// The two panes beside a divider, among all the split's panes.
private struct SplitDividerPair {
  let geometry: SplitDividerGeometry
  /// Every pane, as the binding has it.
  let panes: [SplitViewPane]
  /// The indices in ``panes`` of those in sight.
  let shown: [Int]
  /// The cells of each pane in sight.
  let cells: [Int]
  /// Which of the panes in sight stands before the divider.
  let index: Int

  var leading: Int { cells[index] }

  var total: Int { cells[index] + cells[index + 1] }

  /// The leading pane's share of the two panes' cells in the proportion of their default
  /// ideals, or half where both are zero.
  var defaultShare: Int {
    let leading = panes[shown[index]].sizing.defaultIdeal
    let trailing = panes[shown[index + 1]].sizing.defaultIdeal
    guard leading > 0 || trailing > 0 else {
      return (total + 1) / 2
    }
    let share = Double(leading) / (Double(leading) + Double(trailing))
    return Int((Double(total) * share).rounded())
  }

  /// `cells` held within what both panes' limits allow the leading one.
  func clamped(_ cells: Int) -> Int {
    let range = geometry.range(pair: index, leading: leading, trailing: total - leading)
    return min(max(cells, range.lowerBound), range.upperBound)
  }
}

/// What a divider reads of its split's last layout: written as the split places its views,
/// read as the divider takes input and draws. A graph's passes run one at a time, so no
/// write runs beside a read.
final class SplitDividerGeometry: Equatable, @unchecked Sendable {
  /// The cells along the axis the split was offered, `nil` for as many as its panes ask.
  private var available: Int?
  /// The panes in sight as the layout resolved them, a fixed item for each divider between.
  private var items: [_FlexResolverItem] = []
  /// Whether either pane beside the divider can give the other a cell.
  private(set) var isAdjustable = false
  /// The cells the pane before the divider was laid out with.
  private(set) var leading = 0

  var paneCount: Int { (items.count + 1) / 2 }

  static func == (lhs: SplitDividerGeometry, rhs: SplitDividerGeometry) -> Bool {
    lhs === rhs
  }

  /// Takes one layout: the divider stands after the pane in sight at `pair`, which has
  /// `leading` cells, and before one that has `trailing`.
  func adopt(
    available: Int?, items: [_FlexResolverItem], pair: Int, leading: Int, trailing: Int
  ) {
    self.available = available
    self.items = items
    self.leading = leading
    isAdjustable = range(pair: pair, leading: leading, trailing: trailing).count > 1
  }

  /// The cells each pane in sight gets when they ask for `ideals`, as the layout resolves
  /// them.
  func cells(ideals: [Int]) -> [Int] {
    var asked = items
    for (position, ideal) in ideals.enumerated() {
      let item = items[2 * position]
      asked[2 * position] = .range(
        minimum: item.floor, ideal: max(ideal, item.floor), maximum: item.growthCap,
        priority: item.priority)
    }
    let allocations = _FlexResolver.resolve(
      available: available, spacing: 0, items: asked
    )
    .allocations
    return ideals.indices.map { allocations[2 * $0] }
  }

  /// The cells the leading pane of `pair` can have while the two keep their total.
  func range(pair: Int, leading: Int, trailing: Int) -> ClosedRange<Int> {
    let first = items[2 * pair]
    let second = items[2 * pair + 2]
    let total = leading + trailing
    let lower = max(first.floor, total - (second.growthCap ?? total))
    let upper = min(first.growthCap ?? total, total - second.floor)
    // Panes that do not fit stand at their floors and move nowhere.
    return min(lower, leading)...max(upper, leading)
  }
}

enum _SplitDividerGeometryKey: LayoutValueKey {
  static let defaultValue: SplitDividerGeometry? = nil
}

/// The described events a divider takes. A cell is one of the split's axis, from the
/// divider's own.
enum SplitDividerEvent: Equatable {
  /// The pointer moved with the divider held.
  case drag(Int)
  /// Moves the divider by cells: positive towards the trailing pane.
  case move(Int)
  /// A press that takes hold of the divider.
  case press(Int)
  /// The held divider was let go.
  case release(Int)
  /// Shares the pair's cells by their default ideals.
  case reset

  /// The most cells an event carries either way, far past any screen.
  private static let reach = 1 << 30

  var described: DescribedEvent {
    switch self {
    case .drag(let cell): DescribedEvent(name: "drag", value: .integer(cell))
    case .move(let cells): DescribedEvent(name: "move", value: .integer(cells))
    case .press(let cell): DescribedEvent(name: "press", value: .integer(cell))
    case .release(let cell): DescribedEvent(name: "release", value: .integer(cell))
    case .reset: DescribedEvent(name: "reset")
    }
  }

  init?(_ event: DescribedEvent) {
    switch (event.name, event.value) {
    case ("reset", nil):
      self = .reset
    case ("drag", .integer(let cells)?), ("move", .integer(let cells)?),
      ("press", .integer(let cells)?), ("release", .integer(let cells)?):
      let cells = min(max(cells, -Self.reach), Self.reach)
      switch event.name {
      case "drag": self = .drag(cells)
      case "move": self = .move(cells)
      case "press": self = .press(cells)
      default: self = .release(cells)
      }
    default:
      return nil
    }
  }
}

// MARK: - Drawing

/// The divider's one line of cells. It reads the layout as it draws, which follows the pass
/// that writes it.
///
/// Where the divider of a split in one of the panes ends beside it, the line is drawn with
/// an arm towards that divider. The joint is heavy when either of the lines it joins is.
private struct _SplitViewRule: Equatable, _LineLeaf {
  typealias Body = Never

  let axis: Axis
  let isLit: Bool
  let isEnabled: Bool
  /// Whether the split's panes are not to be changed, which draws as at rest: nothing says
  /// the divider could move.
  let isFixed: Bool
  let geometry: SplitDividerGeometry?

  var isUpright: Bool {
    axis == .horizontal
  }

  /// Whether the divider takes no input for want of cells to move, or is disabled.
  private var isStuck: Bool {
    !isEnabled || (!isFixed && geometry?.isAdjustable != true)
  }

  private var isHeavy: Bool {
    isLit && !isStuck && !isFixed
  }

  func isHeavy(in environment: EnvironmentValues) -> Bool {
    isHeavy
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    switch axis {
    case .horizontal: TerminalSize(columns: 1, rows: proposal.height ?? 1)
    case .vertical: TerminalSize(columns: proposal.width ?? 1, rows: 1)
    }
  }

  func render(
    in region: inout RenderRegion,
    environment: EnvironmentValues,
    at origin: TerminalPosition,
    meeting lines: ArraySlice<_DrawnLine>
  ) {
    let roles = environment.styleRoles
    let isASCII = environment.charset == .ascii
    func ink(isHeavy: Bool) -> Style {
      environment.defaultStyle.merging(
        isHeavy
          ? roles[.focus].merging(Style(attributes: .bold))
          : roles[isStuck ? .disabled : .border])
    }

    let style = ink(isHeavy: isHeavy)
    let glyph =
      if isUpright {
        isASCII ? "|" : isHeavy ? "┃" : "│"
      } else {
        isASCII ? "-" : isHeavy ? "━" : "─"
      }
    let size = region.bounds.size
    for cell in 0..<(isUpright ? size.rows : size.columns) {
      region.write(glyph, at: position(of: cell), style: style)
    }

    // Most lines in the panes end elsewhere, and are left out before the joint of a cell
    // reads them all.
    let before = isUpright ? origin.column - 1 : origin.row - 1
    for line in lines
    where line.isUpright != isUpright
      && (line.reaches(before) || line.reaches(before + 2))
    {
      let cell =
        isUpright
        ? line.cells.origin.row - origin.row : line.cells.origin.column - origin.column
      let joint = SplitViewJoint(
        of: lines, isUpright: isUpright,
        at: TerminalPosition(
          column: isUpright ? origin.column : line.cells.origin.column,
          row: isUpright ? line.cells.origin.row : origin.row))
      if let joint {
        let isHeavyJoint = isHeavy || joint.isHeavy
        region.write(
          isASCII ? "+" : joint.glyph(isUpright: isUpright, isHeavy: isHeavyJoint),
          at: position(of: cell),
          style: isHeavyJoint == isHeavy ? style : ink(isHeavy: true))
      }
    }
  }

  private func position(of cell: Int) -> TerminalPosition {
    isUpright
      ? TerminalPosition(column: 0, row: cell) : TerminalPosition(column: cell, row: 0)
  }
}

/// What ends beside one cell of a divider: the dividers of splits in the panes before and
/// after it.
private struct SplitViewJoint {
  private var meetsBefore = false
  private var meetsAfter = false
  /// Whether one of the lines that end there is heavy.
  private(set) var isHeavy = false

  /// The joint at `cell`, a cell of a line that is upright or not, or `nil` when none of
  /// `lines` ends beside it.
  init?(of lines: ArraySlice<_DrawnLine>, isUpright: Bool, at cell: TerminalPosition) {
    let columns = isUpright ? 1 : 0
    let rows = 1 - columns
    for line in lines where line.isUpright != isUpright {
      let isBefore = line.cells.contains(
        column: cell.column - columns, row: cell.row - rows)
      let isAfter = line.cells.contains(
        column: cell.column + columns, row: cell.row + rows)
      meetsBefore = meetsBefore || isBefore
      meetsAfter = meetsAfter || isAfter
      isHeavy = isHeavy || (line.isHeavy && (isBefore || isAfter))
    }
    if !meetsBefore, !meetsAfter {
      return nil
    }
  }

  func glyph(isUpright: Bool, isHeavy: Bool) -> String {
    switch (meetsBefore, meetsAfter) {
    case (true, true): isHeavy ? "╋" : "┼"
    case (true, false):
      isUpright ? (isHeavy ? "┫" : "┤") : (isHeavy ? "┻" : "┴")
    default:
      isUpright ? (isHeavy ? "┣" : "├") : (isHeavy ? "┳" : "┬")
    }
  }
}
