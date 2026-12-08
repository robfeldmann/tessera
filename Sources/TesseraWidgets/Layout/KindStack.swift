import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// The layout `Row` and `Col` share: `content` along `axis` as the reference's flex row or
/// column lays it out, or `Flex` when a row wraps.
///
/// - Each child takes the size it would take alone along the axis; a child whose `frame`
///   bound is a fraction takes it of the stack's length. When there is room to spare, a
///   child with `grow` takes its share of it, by its `grow` against its siblings'. When
///   the children do not fit, those whose `shrink` is not 0 and whose `basis` is not
///   `content` give up room, the largest first down to one common size, none below the
///   size it takes when offered none; the others keep theirs. The stack takes at most the
///   length it is offered, and what still does not fit is cut at each child's edge. A
///   fractional `basis` applies to a wrapping row alone.
/// - A child that shows nothing when offered nothing, or the stack's length when its
///   `frame` bound is a fraction, and does not grow, such as an empty `Row {}`,
///   justified or not, takes no room and no gap.
/// - The gap between children is `spacing`'s cells along the axis, none when `nil`. A
///   wrapped line's gap is `spacing`'s cells across it.
/// - `alignment` places a child across the axis. A row's `nil` is the center, a column's
///   the leading edge. `stretch` offers each child the stack's whole cross extent, at the
///   start. A row of cells has no baseline below the first line of text, so `baseline`
///   takes the start.
/// - `justification` `.end` packs the children against the stack's end, and `.between`
///   puts the free space between them, the first at the start and the last at the end.
///   `nil` packs them at the start. A row fills the width it is offered when it is
///   justified or a child grows, so there is free space to share. A column takes its
///   content's height unless it is given one, by its own least height, by its `grow`
///   inside a column given a height, or by a row that stretches it; then it takes that
///   height, its growing children share what its children leave, and the rest is spread
///   by its justification. A column given no height has no room to spare, so its
///   children do not grow.
/// - `wraps` flows a row's children onto more lines, each as long as the space allows. A
///   wrapping row packs each line at its start whatever its justification, as `Flex` has
///   no free space to share out, and its children's `grow`, `shrink` and `basis` do not
///   lay out. A column ignores `wraps`: the reference styles it on rows only.
///
/// A kind's `Slot` goes in `content`, so the children the node tree describes are the
/// kind's own, whichever of these lays them out.
package struct KindStack<Content: View>: View {
  private let axis: Axis
  private let alignment: Alignment?
  private let justification: Justification?
  private let spacing: Spacing?
  private let wraps: Bool
  private let content: Content

  package var body: some View {
    EnvironmentReader { environment in
      stack(given: environment)
        .environment(\.kindStackContext, context)
    }
  }

  /// What the stack tells the children it holds of how it lays them out.
  private var context: KindStackContext {
    switch axis {
    case .horizontal: .row(stretches: alignment == .stretch)
    case .vertical: .column
    }
  }

  /// Where a child sits across the axis.
  private var crossAlignment: FlexAlignment {
    switch alignment {
    case .center: .center
    case .end: .end
    case .baseline, .start, .stretch: .start
    case nil: axis == .horizontal ? .center : .start
    }
  }

  private var crossAxis: Axis {
    axis == .horizontal ? .vertical : .horizontal
  }

  /// A stack along `axis` of `content`, `alignment` across it.
  package init(
    _ axis: Axis,
    spacing: Spacing?,
    alignment: Alignment?,
    justification: Justification?,
    wraps: Bool,
    content: Content
  ) {
    self.axis = axis
    self.spacing = spacing
    self.alignment = alignment
    self.justification = justification
    self.wraps = wraps
    self.content = content
  }

  @ViewBuilder
  private func stack(given environment: EnvironmentValues) -> some View {
    if wraps && axis == .horizontal {
      _Contained {
        Flex(
          axis,
          spacing: gap(along: axis),
          alignment: crossAlignment,
          wrap: .wrap(lineSpacing: gap(along: crossAxis))
        ) {
          content
        }
      }
    } else {
      _LineLayout(
        axis: axis,
        gap: gap(along: axis),
        alignment: crossAlignment,
        stretches: alignment == .stretch,
        justification: justification,
        fill: fill(given: environment)
      ) {
        content
      }
    }
  }

  /// The extent the stack takes along its axis. A column given a height takes it: the
  /// height it is offered when it grows in a column or a row stretches it, and at least
  /// its own least height. A row fills the width it is offered by its own rule.
  private func fill(given environment: EnvironmentValues) -> _LineLayout.Fill {
    guard axis == .vertical else {
      return .content
    }
    let props = environment.commonProps
    switch environment.kindStackContext {
    case .column where (props.grow ?? 0) > 0, .row(stretches: true):
      return .offered
    case .column, .row, nil:
      return props.minHeight.map(_LineLayout.Fill.least) ?? .content
    }
  }

  private func gap(along axis: Axis) -> Int {
    (spacing ?? Spacing.none).cells(along: axis)
  }
}

/// How the row or the column nearest above a view lays it out.
///
/// A stack sets it for the views it holds, and a fallback box sets it back to none for its
/// content, so it reaches a kind's own children. A plain Tessera view directly in a stack,
/// such as a `ZStack` or Tessera's `frame`, passes it on to the views it holds.
enum KindStackContext: Hashable {
  /// The view is in a column.
  case column
  /// The view is in a row, which offers it the row's height when it `stretches`.
  case row(stretches: Bool)
}

private enum KindStackContextKey: EnvironmentKey {
  static let defaultValue: KindStackContext? = nil
}

extension EnvironmentValues {
  /// How the row or the column nearest above the view lays it out, `nil` outside one.
  var kindStackContext: KindStackContext? {
    get { self[KindStackContextKey.self] }
    set { self[KindStackContextKey.self] = newValue }
  }
}

/// How a child of a row or a column shares its space, as its `grow`, `shrink` and `basis`
/// props set it.
struct KindFlex: Equatable, LayoutValueKey {
  static let defaultValue = Self()

  /// The shares of the free space the child takes.
  var grow: Double = 0
  /// The shares of the missing space the child gives up: none when this is 0.
  var shrink: Double = 1
  /// The size the child starts from; `content` keeps it from shrinking.
  var basis: Basis?

  /// Whether the child gives up room when the children do not fit: not when its shrink is
  /// 0 or its basis is its content.
  var shrinks: Bool {
    shrink > 0 && basis != .content
  }
}

/// Divides `spare` cells among `weights` in proportion, the cells left by rounding down
/// one each to the first weighted entries.
private func shares(of spare: Int, by weights: [Double]) -> [Int] {
  let total = weights.reduce(0, +)
  guard spare > 0, total > 0 else {
    return weights.map { _ in 0 }
  }
  var shares = weights.map { Int((Double(spare) * $0 / total).rounded(.down)) }
  var left = spare - shares.reduce(0, +)
  for index in shares.indices where left > 0 && weights[index] > 0 {
    shares[index] += 1
    left -= 1
  }
  return shares
}

/// Lays children out along one axis as a flex row or column does; ``KindStack`` says how.
private struct _LineLayout: Equatable, Layout {
  /// The extent the stack takes along its axis.
  enum Fill: Equatable {
    /// Its children's, or the extent it is offered when it is justified or a child grows.
    case content
    /// The extent it is offered.
    case offered
    /// Its children's, and at least this.
    case least(Extent)
  }

  /// The children's extents along the axis and the stack's.
  private struct Plan {
    /// Whether each child shows anything; one that does not takes no room and no gap.
    var shown: [Bool]
    var allocations: [Int]
    /// What each child is offered along the axis: its allocation, or a length its fraction
    /// bound resolves against (see `offer(_:ideal:fraction:offered:)`).
    var proposals: [Int?]
    /// The children's extents and the gaps between them.
    var used: Int
    /// The stack's extent along the axis.
    var extent: Int
  }

  let axis: Axis
  let gap: Int
  let alignment: FlexAlignment
  let stretches: Bool
  let justification: Justification?
  let fill: Fill

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let plan = plan(proposal, subviews: subviews)
    // A stretching row is as tall as its children are offered no height, so a child that
    // fills what it is offered takes the row's height, not the space around. A column is
    // always offered a width and measures its children at it.
    let offeredCross = crossOf(proposal)
    let measuredCross = stretches && axis == .horizontal ? nil : offeredCross
    var cross = 0
    for index in subviews.indices where plan.shown[index] {
      let size = subviews[index].sizeThatFits(
        sized(main: plan.proposals[index], cross: measuredCross))
      cross = max(cross, crossOf(size))
    }
    if stretches, let offeredCross {
      cross = min(cross, offeredCross)
    }
    return sized(main: plan.extent, cross: cross)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let plan = plan(proposal, subviews: subviews)
    let count = plan.shown.count { $0 }
    let spare = max(mainOf(bounds.size) - plan.used, 0)
    let crossExtent = crossOf(bounds.size)
    let crossProposal = stretches ? crossExtent : crossOf(proposal)
    var main = 0
    var placed = 0
    for index in subviews.indices {
      let allocation = plan.allocations[index]
      let extra =
        switch justification {
        case .between: count > 1 ? spare * placed / (count - 1) : 0
        case .end: spare
        case nil: 0
        }
      let childProposal = sized(main: plan.proposals[index], cross: crossProposal)
      let size = subviews[index].sizeThatFits(childProposal)
      let crossOffset = stretches ? 0 : offset(slack: max(crossExtent - crossOf(size), 0))
      let origin = position(main: main + extra, cross: crossOffset, in: bounds)
      subviews[index].place(
        at: origin,
        proposal: childProposal,
        clip: Rect(
          origin: position(main: main + extra, cross: 0, in: bounds),
          size: sized(main: allocation, cross: crossExtent)
        )
      )
      if plan.shown[index] {
        main += allocation + gap
        placed += 1
      }
    }
  }

  private func plan(_ proposal: ProposedSize, subviews: Subviews) -> Plan {
    let offered = mainOf(proposal)
    let cross = crossOf(proposal)
    let flexes = subviews.map { $0[KindFlex.self] }
    // A fraction bound is of the stack's length, so a child with one is measured at it.
    let fractions = subviews.map { subview in
      let bounds = subview[KindFrameFractions.self]
      return axis == .horizontal ? bounds.width : bounds.height
    }
    let fractional = fractions.map(\.isFraction)
    let ideals = subviews.indices.map { index in
      mainOf(
        subviews[index].sizeThatFits(
          sized(main: fractional[index] ? offered : nil, cross: cross)))
    }
    let empty = TerminalSize(columns: 0, rows: 0)
    let shown = subviews.indices.map { index in
      flexes[index].grow > 0
        || subviews[index].sizeThatFits(
          sized(main: fractional[index] ? offered : nil, cross: nil)) != empty
    }
    let shownIndices = subviews.indices.filter { shown[$0] }
    let gaps = gap * max(shownIndices.count - 1, 0)
    var allocations = subviews.indices.map { shown[$0] ? ideals[$0] : 0 }
    // A row grows its children into the width it is offered; a column, only into a
    // height it is given, as a flex column of content height has no free space.
    let room: Int? =
      switch fill {
      case .content: axis == .horizontal ? offered : nil
      case .offered: offered
      case .least(let least): least.cells(of: offered)
      }
    let used = allocations.reduce(0, +)
    if let room, used <= max(room - gaps, 0) {
      let grown = shares(of: room - gaps - used, by: flexes.map { max($0.grow, 0) })
      for index in shownIndices {
        allocations[index] += grown[index]
      }
    } else if let offered, used > max(offered - gaps, 0) {
      let minimums = subviews.map {
        mainOf($0.sizeThatFits(sized(main: 0, cross: cross)))
      }
      shrink(
        &allocations,
        to: max(offered - gaps, 0),
        shrinking: subviews.indices.map { shown[$0] && flexes[$0].shrinks },
        minimums: minimums
      )
    }
    let total = allocations.reduce(0, +) + gaps
    let grows = shownIndices.contains { flexes[$0].grow > 0 }
    var extent = total
    switch fill {
    case .content where axis == .horizontal && (justification != nil || grows),
      .offered:
      extent = max(total, offered ?? total)
    case .least(let least):
      extent = max(total, least.cells(of: offered) ?? total)
    case .content:
      break
    }
    // Offered no length, the stack answers with its children's least lengths, so a stack
    // around it gives way before it does, as the reference's row does.
    if let offered, offered > 0 {
      extent = min(extent, offered)
    }
    let proposals = subviews.indices.map { index -> Int? in
      offer(
        allocations[index],
        ideal: ideals[index],
        fraction: fractions[index],
        offered: offered
      )
    }
    return Plan(
      shown: shown,
      allocations: allocations,
      proposals: proposals,
      used: total,
      extent: extent
    )
  }

  /// What a child is offered along the axis for its `allocation`, `nil` for none.
  ///
  /// A child whose `frame` bound is a fraction resolves it against what it is offered, so
  /// one that takes its `ideal` is offered the stack's length, `offered`. One cut below its
  /// ideal is offered the length whose greatest fraction comes to its allocation: the
  /// frame then offers the view its allocation, which cuts it with an ellipsis, and fills
  /// it, as its ideal is at most the fraction of the stack, so the cap cannot bind. An
  /// offer is the only length a layout passes down, and a measurement is kept by its
  /// offer, so the stack's length cannot reach the frame beside it.
  private func offer(
    _ allocation: Int,
    ideal: Int,
    fraction: KindFrameFractions.Axis,
    offered: Int?
  ) -> Int? {
    guard fraction.isFraction else {
      return allocation
    }
    if allocation == ideal {
      return offered
    }
    guard allocation < ideal, let greatest = fraction.greatest else {
      return allocation
    }
    return Extent.fraction(greatest).length(comingTo: allocation)
  }

  /// Cuts the children of `allocations` that are `shrinking` to one common extent, each
  /// kept at least at its entry in `minimums` and at most at its own, so the allocations
  /// fit `available` where the minimums allow.
  private func shrink(
    _ allocations: inout [Int],
    to available: Int,
    shrinking: [Bool],
    minimums: [Int]
  ) {
    let indices = allocations.indices.filter { shrinking[$0] }
    let kept = allocations.indices.reduce(0) { shrinking[$1] ? $0 : $0 + allocations[$1] }
    let target = available - kept
    let starts = allocations
    let floors = allocations.indices.map { min(minimums[$0], starts[$0]) }
    func total(_ cap: Int) -> Int {
      indices.reduce(0) { $0 + min(starts[$1], max(floors[$1], cap)) }
    }
    var low = 0
    var high = indices.map { starts[$0] }.max() ?? 0
    while low < high {
      let middle = (low + high + 1) / 2
      if total(middle) <= target {
        low = middle
      } else {
        high = middle - 1
      }
    }
    var left = max(target - total(low), 0)
    for index in indices {
      allocations[index] = min(starts[index], max(floors[index], low))
      if left > 0, allocations[index] == low, starts[index] > low {
        allocations[index] += 1
        left -= 1
      }
    }
  }

  private func offset(slack: Int) -> Int {
    switch alignment {
    case .center: slack / 2
    case .end: slack
    case .start: 0
    }
  }

  private func mainOf(_ proposal: ProposedSize) -> Int? {
    axis == .horizontal ? proposal.width : proposal.height
  }

  private func crossOf(_ proposal: ProposedSize) -> Int? {
    axis == .horizontal ? proposal.height : proposal.width
  }

  private func mainOf(_ size: TerminalSize) -> Int {
    axis == .horizontal ? size.columns : size.rows
  }

  private func crossOf(_ size: TerminalSize) -> Int {
    axis == .horizontal ? size.rows : size.columns
  }

  private func sized(main: Int?, cross: Int?) -> ProposedSize {
    axis == .horizontal
      ? ProposedSize(width: main, height: cross)
      : ProposedSize(width: cross, height: main)
  }

  private func sized(main: Int, cross: Int) -> TerminalSize {
    axis == .horizontal
      ? TerminalSize(columns: main, rows: cross)
      : TerminalSize(columns: cross, rows: main)
  }

  private func position(main: Int, cross: Int, in bounds: Rect) -> TerminalPosition {
    axis == .horizontal
      ? TerminalPosition(
        column: bounds.origin.column + main, row: bounds.origin.row + cross)
      : TerminalPosition(
        column: bounds.origin.column + cross, row: bounds.origin.row + main)
  }
}

/// Lays out a wrapping `Flex` at the width it is offered and the height of all its lines,
/// and reports at most the height it is offered, so the lines that do not fit are cut at
/// its edge. It stands in for a defect in `Flex`'s wrap measurement: a wrapping `Flex`
/// reports every line whatever height it is offered, more than it was offered, where a
/// stack compresses its children to the height. Its least height is its lines' when
/// offered zero rows, each line as short as its children can be, so a column short of
/// space squeezes it no sooner than it would a stack of those lines.
private struct _Contained: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard let subview = subviews.first else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let width = proposal.width
    let size = subview.sizeThatFits(ProposedSize(width: width, height: nil))
    guard let height = proposal.height, size.rows > height else {
      return size
    }
    let least = subview.sizeThatFits(ProposedSize(width: width, height: 0)).rows
    return TerminalSize(columns: size.columns, rows: max(height, least))
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(
      at: bounds.origin,
      proposal: ProposedSize(width: proposal.width, height: nil)
    )
  }
}
