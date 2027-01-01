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
/// moving the two panes beside it. It is light at rest, in `accent` with a grip under the
/// pointer, heavy while it is focused or held, and dim where neither pane can give a cell to
/// the other. The grip stays on a focused or held divider.
///
/// It writes the two panes' ``SplitViewPaneSizing/ideal`` through the binding, and reads
/// their cells from the split's last layout, so a pane held at its content minimum, or one
/// that takes the room left over, moves from where it is drawn. A dim divider and one over a
/// constant binding take no input.
struct _SplitViewDivider: _LayoutValueProvider, StatefulView, StyledView {
  let axis: Axis
  let leading: AnyHashable
  let trailing: AnyHashable
  let panes: Binding<[SplitViewPane]>
  /// The look of the split the divider is in.
  var variant: SplitVariant
  /// Whether the program says it is moving the divider, which draws it as held.
  var isActive = false
  /// Told when the divider was let go, reset, or moved by a key, and stands elsewhere.
  var settled: ((_ cells: [Int]) -> Void)?

  var viewState = SplitDividerState()
  /// The words of the environment the view sits in.
  var wording = Wording()

  var body: some View {
    // A view reads that it has focus itself only through its content.
    EnvironmentReader { environment in
      _SplitViewRule(
        axis: axis,
        variant: variant,
        isLit: environment.isFocused || viewState.held != nil,
        isActive: isActive,
        isHovered: environment.hoveredPart != nil,
        isEnabled: environment.isEnabled,
        isFixed: panes.isConstant,
        geometry: viewState.geometry)
    }
  }

  var viewDescription: ViewDescription {
    var props: [String: DescriptionValue] = [
      "orientation": .name(axis == .horizontal ? "vertical" : "horizontal"),
      "minimum": .integer(0),
      "maximum": .integer(100),
    ]
    props["value"] = viewState.geometry.map { .integer($0.shares.leading) }
    return ViewDescription(
      role: "separator", label: wording.splitView.resizePanes, props: props)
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
    guard let other = other as? Self else {
      return false
    }
    return other.viewState.geometry == viewState.geometry
      && other.viewState.moves == viewState.moves
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }
}

// MARK: - Interaction

extension _SplitViewDivider {
  var tabStopName: String? {
    wording.splitView.divider
  }

  var declaredKeys: [KeyDeclaration] {
    guard isFocusable else {
      return []
    }
    let (back, forward): (KeyCode, KeyCode) =
      axis == .horizontal ? (.left, .right) : (.up, .down)
    func move(
      _ code: KeyCode, by cells: Int, modifiers: Modifiers = []
    ) -> KeyDeclaration {
      KeyDeclaration(
        KeyPattern(code, modifiers: modifiers), label: wording.legend.moveDivider,
        event: SplitDividerEvent.move(cells).described, priority: 540,
        isListed: modifiers.isEmpty)
    }
    func arrow(_ code: KeyCode, by cells: Int) -> [KeyDeclaration] {
      RowKeys.declarations(
        code, label: wording.legend.moveDivider,
        event: SplitDividerEvent.move(cells).described, priority: 540)
    }
    return arrow(back, by: -1) + arrow(forward, by: 1) + [
      move(back, by: -5, modifiers: .shift),
      move(forward, by: 5, modifiers: .shift),
      KeyDeclaration(
        KeyPattern(.character("=")), label: wording.legend.resetDivider,
        event: SplitDividerEvent.reset.described, priority: 530),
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
    isMovable ? [.hover, .presses] : []
  }

  private var isMovable: Bool {
    !panes.isConstant && viewState.geometry?.isAdjustable == true
  }

  func hoverPart(at pointer: PointerEvent) -> Int? {
    0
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
      move(pair, leadingTo: pair.leading + cells, in: &state)
      settle(from: pair.leading, in: geometry)
    case .reset:
      state.held = nil
      // Written even where the pair keeps its cells, so the ideals follow the defaults.
      write(pair, leading: pair.clamped(pair.defaultLeading), in: &state)
      settle(from: pair.leading, in: geometry)
    case .press(let cell):
      state.held = SplitDividerHold(cell: cell, leading: pair.leading)
    case .drag(let cell):
      if let held = state.held {
        state.held?.isDragged = true
        move(pair, leadingTo: geometry.leading + cell - held.cell, in: &state)
      }
    case .release(let cell):
      let held = state.held
      state.held = nil
      // With no drag, the pointer asked for no move, wherever the layout put the divider.
      if let held, held.isDragged {
        move(pair, leadingTo: geometry.leading + cell - held.cell, in: &state)
        settle(from: held.leading, in: geometry)
      }
    }
    return .handled
  }

  /// Tells the split that the divider stands elsewhere than after `leading` cells, if it
  /// does.
  private func settle(from leading: Int, in geometry: SplitDividerGeometry) {
    if let settled, let pair = pair(in: geometry), pair.leading != leading {
      settled(pair.cells)
    }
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
  private func move(
    _ pair: SplitDividerPair, leadingTo target: Int, in state: inout SplitDividerState
  ) {
    let cells = pair.clamped(target)
    if cells != pair.leading {
      write(pair, leading: cells, in: &state)
    }
  }

  /// Gives the leading pane of `pair` the cells `leading` and the trailing one the rest of
  /// the two, and writes their ideals, leaving every other pane the cells it has.
  private func write(
    _ pair: SplitDividerPair, leading: Int, in state: inout SplitDividerState
  ) {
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
      state.moves &+= 1
    }
  }
}

/// What a divider holds for itself: the split's last layout and a held press.
struct SplitDividerState: Equatable, Sendable {
  var geometry: SplitDividerGeometry?
  var held: SplitDividerHold?
  /// Whether the divider was focused at the last pass.
  var isFocused = false
  /// The moves the divider wrote. Each has the split lay out its panes again, also where
  /// what holds their sizes tells no one that it changed.
  var moves = 0
}

/// A held press.
struct SplitDividerHold: Equatable, Sendable {
  /// The cell it took hold by, along the split's axis from the divider's own. The divider
  /// follows the pointer at that distance, wherever the layout puts it.
  let cell: Int
  /// The cells the pane before the divider had at the press.
  let leading: Int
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

  /// The cells the leading pane has of the two panes' by their defaults.
  ///
  /// Controlled panes have what the layout gives two that ask for their default ideals.
  /// Panes that share the cells have those the layout first gave them, where they have as
  /// many between them, and otherwise share theirs in the proportion of the defaults. A
  /// divider that stands where its defaults put it thus stays there, whatever was rounded.
  var defaultLeading: Int {
    let ideals = (
      leading: panes[shown[index]].sizing.defaultIdeal,
      trailing: panes[shown[index + 1]].sizing.defaultIdeal
    )
    guard let defaults = geometry.defaults else {
      return geometry.leading(ofPair: index, total: total, ideals: ideals)
    }
    if defaults.leading + defaults.trailing == total {
      return defaults.leading
    }
    guard ideals.leading > 0 || ideals.trailing > 0 else {
      return (total + 1) / 2
    }
    let share = Double(ideals.leading) / Double(ideals.leading + ideals.trailing)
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
  private var items: [SpaceItem] = []
  /// The cells the shares a reset goes by give the panes beside the divider in this layout,
  /// or `nil` for panes that each get what they ask for and a part of what is left.
  private(set) var defaults: (leading: Int, trailing: Int)?
  /// Whether either pane beside the divider can give the other a cell.
  private(set) var isAdjustable = false
  /// The cells the pane before the divider was laid out with.
  private(set) var leading = 0
  /// The cells the pane after the divider was laid out with.
  private(set) var trailing = 0
  /// The cells all the panes in sight were laid out with.
  private var total = 0

  /// The parts the two panes beside the divider have of all the panes' cells, in percent.
  /// The two add up to the rounded part they have together.
  var shares: (leading: Int, trailing: Int) {
    func percent(_ cells: Int) -> Int {
      total > 0 ? Int((Double(cells) * 100 / Double(total)).rounded()) : 0
    }
    let leading = percent(self.leading)
    return (leading, percent(self.leading + trailing) - leading)
  }

  var paneCount: Int { (items.count + 1) / 2 }

  static func == (lhs: SplitDividerGeometry, rhs: SplitDividerGeometry) -> Bool {
    lhs === rhs
  }

  /// Takes one layout: the divider stands after the pane in sight at `pair`, which has
  /// `leading` cells of the `total` the panes have, and before one that has `trailing`.
  /// Panes that share the cells have `defaults` by the shares a reset goes by; there are
  /// none for others.
  func adopt(
    available: Int?, items: [SpaceItem], defaults: [Int], pair: Int, leading: Int,
    trailing: Int, total: Int
  ) {
    self.available = available
    self.items = items
    self.defaults =
      defaults.isEmpty ? nil : (leading: defaults[pair], trailing: defaults[pair + 1])
    self.leading = leading
    self.trailing = trailing
    self.total = total
    isAdjustable = range(pair: pair, leading: leading, trailing: trailing).count > 1
  }

  /// The cells each pane in sight gets when they ask for `ideals`, as the layout resolves
  /// them.
  func cells(ideals: [Int]) -> [Int] {
    var asked = items
    for (position, ideal) in ideals.enumerated() {
      asked[2 * position] = item(of: position, asking: ideal)
    }
    let allocations = SpaceResolver.resolve(available: available, items: asked)
    return ideals.indices.map { allocations[2 * $0] }
  }

  /// The cells the leading pane of `pair` gets when the two alone share `total` and ask for
  /// `ideals`, as the layout resolves them.
  func leading(
    ofPair pair: Int, total: Int, ideals: (leading: Int, trailing: Int)
  ) -> Int {
    SpaceResolver.resolve(
      available: total,
      items: [
        item(of: pair, asking: ideals.leading),
        item(of: pair + 1, asking: ideals.trailing),
      ])[0]
  }

  /// The pane in sight at `position` as the layout resolves it when it asks for `ideal`.
  private func item(of position: Int, asking ideal: Int) -> SpaceItem {
    let item = items[2 * position]
    return .range(
      minimum: item.floor, ideal: max(ideal, item.floor), maximum: item.growthCap,
      priority: item.priority)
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
/// Where a divider of a split in one of the panes ends beside it, the two join, as
/// ``SplitLinePen`` says. The divider between two cards joins nothing, and at rest draws no
/// line.
private struct _SplitViewRule: Equatable, _LineLeaf {
  typealias Body = Never

  /// The least columns of a pane beside a divider that its share fits over.
  private static let leastTipPane = 6

  let axis: Axis
  let variant: SplitVariant
  /// Whether the divider is held or has focus.
  let isLit: Bool
  /// Whether the program says it is moving the divider.
  let isActive: Bool
  let isHovered: Bool
  let isEnabled: Bool
  /// Whether the split's panes are not to be changed, which draws as at rest: nothing says
  /// the divider could move.
  let isFixed: Bool
  let geometry: SplitDividerGeometry?

  private var isUpright: Bool {
    axis == .horizontal
  }

  /// Whether the divider stands between two cards.
  private var isBetweenCards: Bool {
    variant == .gutter || variant == .tiles
  }

  /// Whether the divider takes no input for want of cells to move, or is disabled.
  private var isStuck: Bool {
    !isEnabled || (!isFixed && geometry?.isAdjustable != true)
  }

  private var ink: _LineInk {
    if isActive {
      return .held
    }
    if isStuck {
      return .stuck
    }
    guard !isFixed else {
      return .rest
    }
    return isLit ? .held : isHovered ? .hovered : .rest
  }

  /// Whether the divider draws a line, which one between two cards does only while it is
  /// held, has focus or is under the pointer.
  private var hasLine: Bool {
    !isBetweenCards || ink >= .hovered
  }

  /// The shares of the two panes, unless the divider is not held, or a share does not fit
  /// over its own pane.
  private var shares: (leading: Int, trailing: Int)? {
    guard ink == .held, let geometry else {
      return nil
    }
    let ring = isBetweenCards ? 2 : 0
    let least = min(geometry.leading, geometry.trailing) - ring
    return isUpright && least < Self.leastTipPane ? nil : geometry.shares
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

  func line(
    cells: Rect, at origin: TerminalPosition, environment: EnvironmentValues
  ) -> _DrawnLine? {
    guard hasLine else {
      return nil
    }
    let tip = isUpright ? shares : nil
    return _DrawnLine(
      cells: cells, isUpright: isUpright, ink: ink, joins: !isBetweenCards,
      tip: tip.map {
        _DrawnLine.Tip(before: " \($0.leading)% ", after: " \($0.trailing)% ")
      })
  }

  func render(
    in region: inout RenderRegion,
    environment: EnvironmentValues,
    at origin: TerminalPosition,
    around: _LinesAround
  ) {
    let pen = SplitLinePen(environment: environment, origin: origin, around: around)
    let size = region.bounds.size
    let length = isUpright ? size.rows : size.columns
    if hasLine {
      pen.draw(
        in: &region, from: TerminalPosition(column: 0, row: 0), length: length,
        isUpright: isUpright, ink: ink)
    }
    // A flat divider's tip stands on the line, across its middle, and the grip between its
    // two shares.
    var taken: Range<Int>?
    var middle = length / 2
    if !isUpright, let shares,
      let tip = drawTip(
        shares, in: &region, columns: length, pen: pen, environment: environment)
    {
      (taken, middle) = (tip.columns, tip.gap)
    }
    // A joint keeps its cell: the grip takes the nearest other one. Under a tip there is no
    // other, so there the joint stands between the shares.
    let cells = taken == nil ? 0..<length : middle..<(middle + 1)
    if let grip = gripStyle(pen, in: environment),
      let cell = pen.cellWithoutJoint(in: cells, nearest: middle, isUpright: isUpright)
    {
      region.write(
        environment.charset == .ascii ? ":" : "⠿",
        at: TerminalPosition(
          column: isUpright ? 0 : cell, row: isUpright ? cell : 0),
        style: grip)
      taken = taken ?? cell..<(cell + 1)
    }
    if !isUpright, !isBetweenCards {
      // The line is the top edge of the panes of a split below it that joins it.
      pen.drawTips(
        in: &region, row: 0, columns: 0..<length, gap: 0,
        of: { $0.joins && $0.cells.origin.row == origin.row + 1 },
        over: { taken?.overlaps($0) != true && !pen.hasJoint(in: $0, row: 0) })
    }
  }

  /// The style of the grip, or `nil` where the divider shows none. At rest only a `gutter`
  /// has one.
  private func gripStyle(
    _ pen: SplitLinePen, in environment: EnvironmentValues
  ) -> Style? {
    switch ink {
    case .held:
      pen.style(.held)
    case .hovered:
      pen.style(.hovered)
    case .stuck:
      variant == .gutter ? pen.style(.stuck) : nil
    case .rest, .focusedPane:
      variant == .gutter
        ? environment.defaultStyle.merging(environment.styleRoles[.secondary]) : nil
    }
  }

  /// Draws the shares on the line itself, in its middle, where no edge of the panes is free
  /// of content, and returns the columns they take and the cell of the line left between
  /// them, or `nil` where they do not fit.
  private func drawTip(
    _ shares: (leading: Int, trailing: Int), in region: inout RenderRegion, columns: Int,
    pen: SplitLinePen, environment: EnvironmentValues
  ) -> (columns: Range<Int>, gap: Int)? {
    let isASCII = environment.charset == .ascii
    let above = " \(isASCII ? "^" : "↑") \(shares.leading)% "
    let below = " \(isASCII ? "v" : "↓") \(shares.trailing)% "
    let length = above.count + 1 + below.count
    let margin = isBetweenCards ? 1 : 0
    guard columns >= length + 2 * margin else {
      return nil
    }
    // The shares stand on both sides of the middle cell, where the grip stands without
    // them, unless one would then not fit.
    let start = max(margin, min(columns / 2 - above.count, columns - margin - length))
    let style = pen.style(.held)
    region.write(above, at: TerminalPosition(column: start, row: 0), style: style)
    let gap = start + above.count
    region.write(below, at: TerminalPosition(column: gap + 1, row: 0), style: style)
    return (start..<(start + length), gap)
  }
}
