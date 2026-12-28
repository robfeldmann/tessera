import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// The layout `Row` and `Col` share: `content` along `axis` as the reference's flex row or
/// column lays it out, on one line or, when a row wraps, on as many as it takes.
///
/// - Each child takes the size it would take alone along the axis, or its `basis` when
///   that is a fraction of the stack's length, a row's child no less than its least width
///   and a column's no less than its content's height; a child whose `frame` bound is a
///   fraction takes it of the stack's length. A row's child's least width is what it
///   takes when offered none, and at least its least `frame` bound, as the reference
///   clamps a basis to the least size. When there is room to spare, a child with `grow`
///   takes its share of it, by its `grow` against its siblings'. When the children do not
///   fit, those whose `shrink` is not 0 and whose `basis` is not `content` give up room
///   in proportion to their `shrink` times their size, none below a row's child's least
///   width or a column's child's least height; the others keep theirs, and the cells
///   rounding leaves go to the largest fractions. A child cut below the size it takes
///   alone that draws less than the share it is given, as a group does that drops its last
///   children to fit, keeps what it draws and leaves no hole: the next child starts after
///   it and its gap, and the cells it frees go to the children that still give up room,
///   by the same rule. A row's child of more than one line, which may be a text that
///   wraps, keeps its share, as the reference's flex item keeps its box around the lines
///   it wraps. A column's children keep at least their content's height, as the
///   reference's column items are as tall as their content; only a child whose `basis`
///   makes it taller, or that scrolls its rows, gives rows back. One that scrolls them
///   goes down to what it takes when offered none, as the reference's scroll container
///   does. The stack takes at most the length it is offered,
///   and what still does not fit is cut at each child's edge.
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
/// - `wraps` flows a row's children onto more lines, as the reference's wrapping row does.
///   Each child starts from the width it would take alone, or from its `basis` when that
///   is a fraction of the row, and no narrower than its least width; a child that does
///   not fit what is left of a line starts the next one. A child wider than the row is
///   cut to it, alone on its line; one whose least width is wider keeps that width, and
///   the row cuts it at its edge. Within each line the growing children share the room it
///   leaves, and `justification` and `alignment` place the children as they place a row's
///   that does not wrap, `stretch` offering each child its line's height. The children's
///   `shrink` does not lay out, as a line holds what fits. Offered fewer rows than its
///   lines take, the row takes the rows it is offered and the lines that do not fit are
///   cut at its edge. Offered none, it answers with its lines when each is as short as its
///   children can be, so a column short of space squeezes it no sooner than it would a
///   stack of those lines. A column ignores `wraps`: the reference styles it on rows only.
/// - A column in a row given fewer rows than its children take marks the cut with `…`
///   (`~` in ASCII) after the text of its last row that has text, as `_CutMark` draws it.
///
/// - A column that is the pane of a split takes the pane's height as one given a height
///   does, and is taller where its children need more, which the pane scrolls.
///
/// A kind's `Slot` goes in `content`, so the children the node tree describes are the
/// kind's own.
package struct KindStack<Content: View>: _LayoutValueProvider, View {
  private let axis: Axis
  private let alignment: Alignment?
  private let justification: Justification?
  private let spacing: Spacing?
  private let wraps: Bool
  private let content: Content

  package var body: some View {
    EnvironmentReader { environment in
      let line = environment.stacksRows && axis == .horizontal ? stacked : self
      line.marked(line.stack(given: environment), given: environment)
        .environment(\.kindStackContext, line.context)
    }
  }

  /// This row as a column, its children against the right edge.
  private var stacked: Self {
    Self(
      .vertical, spacing: nil, alignment: .end, justification: nil, wraps: false,
      content: content)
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

  private func stack(given environment: EnvironmentValues) -> some View {
    _LineLayout(
      axis: axis,
      gap: gap(along: axis),
      lineGap: wraps && axis == .horizontal ? gap(along: crossAxis) : nil,
      alignment: crossAlignment,
      stretches: alignment == .stretch,
      justification: justification,
      fill: fill(given: environment)
    ) {
      content
    }
  }

  /// `stack`, with the mark of a cut at the end of its last row when it is a column in a
  /// row.
  @ViewBuilder
  private func marked(_ stack: some View, given environment: EnvironmentValues)
    -> some View
  {
    if axis == .vertical, case .row = environment.kindStackContext {
      _CutMarkLayout {
        stack
        _CutMark()
      }
    } else {
      stack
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
    case .pane:
      return .pane
    case .column, .row, nil:
      return props.minHeight.map(_LineLayout.Fill.least) ?? .content
    }
  }

  package func _layoutValue(for key: ObjectIdentifier) -> Any? {
    key == ObjectIdentifier(TakesRowsKey.self) && axis == .vertical ? true : nil
  }

  package func _hasSameLayoutValues(as other: any View) -> Bool {
    (other as? Self)?.axis == axis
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
  /// The view is a pane of a split, which offers one that ``TakesRowsKey`` marks its
  /// height, and scrolls what is taller.
  case pane
  /// The view is in a row, which offers it the row's height when it `stretches`.
  case row(stretches: Bool)
}

/// The layout value of a view that takes the height of the pane it is, and shares it out
/// among what it holds.
enum TakesRowsKey: LayoutValueKey {
  static let defaultValue = false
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

/// Lays children out along one axis as a flex row or column does, on one line or wrapped
/// onto as many as it takes; ``KindStack`` says how.
private struct _LineLayout: Equatable, Layout {
  /// The extent the stack takes along its axis.
  enum Fill: Equatable {
    /// Its children's, or the extent it is offered when it is justified or a child grows.
    case content
    /// The extent it is offered.
    case offered
    /// The extent it is offered, or its children's where they cannot shrink to it.
    case pane
    /// Its children's, and at least this.
    case least(Extent)
  }

  /// What the children are before the stack shares out its length.
  private struct Children {
    var flexes: [KindFlex]
    /// The length each child takes alone.
    var ideals: [Int]
    /// Whether each child shows anything; one that does not takes no room and no gap.
    var shown: [Bool]
    /// Each child's `frame` bounds along the axis that are fractions.
    var fractions: [KindFrameFractions.Axis]
  }

  /// One line of children.
  private struct Line {
    var indices: Range<Int>
    /// The extent of the line's children and the gaps between them along the axis.
    var used: Int
    /// The line's extent across the axis, its tallest child's; 0 on an unwrapped line,
    /// which takes the stack's.
    var cross = 0
  }

  /// The children's extents along the axis and the stack's.
  private struct Plan {
    var shown: [Bool]
    var allocations: [Int]
    /// What each child is offered along the axis: its allocation, or a length its fraction
    /// bound resolves against (see `offer(_:ideal:fraction:offered:)`).
    var proposals: [Int?]
    var lines: [Line]
    /// The stack's extent along the axis.
    var extent: Int
  }

  let axis: Axis
  let gap: Int
  /// The gap between wrapped lines; `nil` keeps the children on one line.
  let lineGap: Int?
  let alignment: FlexAlignment
  let stretches: Bool
  let justification: Justification?
  let fill: Fill

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let plan = plan(proposal, subviews: subviews)
    if let lineGap {
      return sized(
        main: plan.extent,
        cross: wrappedCross(plan, lineGap: lineGap, offered: crossOf(proposal), subviews)
      )
    }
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
    // A column that centers or ends its children is as wide as it is offered, as the
    // reference's column is a block as wide as its parent, so the children have room to
    // move across.
    if axis == .vertical, alignment != .start, let offeredCross {
      cross = offeredCross
    }
    return sized(main: plan.extent, cross: cross)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    let plan = plan(proposal, subviews: subviews)
    guard let lineGap else {
      for line in plan.lines {
        place(
          line,
          of: plan,
          in: bounds,
          crossProposal: stretches ? crossOf(bounds.size) : crossOf(proposal),
          subviews
        )
      }
      return
    }
    // Lines past the stack's edge are placed there and cut by it.
    var crossStart = 0
    for line in plan.lines {
      let lineBounds = Rect(
        origin: position(main: 0, cross: crossStart, in: bounds),
        size: sized(main: mainOf(bounds.size), cross: line.cross)
      )
      place(
        line,
        of: plan,
        in: lineBounds,
        crossProposal: stretches ? line.cross : nil,
        subviews
      )
      crossStart += line.cross + lineGap
    }
  }

  /// Places the children of `line` in `bounds`, spread along the axis by the
  /// justification and each offered `crossProposal` across it.
  private func place(
    _ line: Line,
    of plan: Plan,
    in bounds: Rect,
    crossProposal: Int?,
    _ subviews: Subviews
  ) {
    let count = line.indices.count { plan.shown[$0] }
    let spare = max(mainOf(bounds.size) - line.used, 0)
    let crossExtent = crossOf(bounds.size)
    var main = 0
    var placed = 0
    for index in line.indices {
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

  /// The extent of a wrapped stack's lines across the axis and the gaps between them, at
  /// most the cross extent it is offered, as a stack's extent is at most its length.
  /// Offered none, it answers with its lines when each child is offered none, as a stack
  /// answers with its children's least lengths.
  private func wrappedCross(
    _ plan: Plan,
    lineGap: Int,
    offered: Int?,
    _ subviews: Subviews
  ) -> Int {
    let gaps = lineGap * max(plan.lines.count - 1, 0)
    let natural = plan.lines.reduce(gaps) { $0 + $1.cross }
    guard let offered, natural > offered else {
      return natural
    }
    guard offered == 0 else {
      return offered
    }
    let least = plan.lines.reduce(gaps) { total, line in
      total + tallest(line.indices, of: plan, cross: 0, subviews)
    }
    return min(natural, least)
  }

  /// The greatest cross extent of the shown children among `indices`, each offered its
  /// proposal along the axis and `cross` across it.
  private func tallest(
    _ indices: Range<Int>,
    of plan: Plan,
    cross: Int?,
    _ subviews: Subviews
  ) -> Int {
    indices.reduce(0) { tallest, index in
      guard plan.shown[index] else {
        return tallest
      }
      let size = subviews[index].sizeThatFits(
        sized(main: plan.proposals[index], cross: cross))
      return max(tallest, crossOf(size))
    }
  }

  private func plan(_ proposal: ProposedSize, subviews: Subviews) -> Plan {
    let offered = mainOf(proposal)
    // A wrapped line's children take the line's cross extent, not the stack's.
    let cross = lineGap == nil ? crossOf(proposal) : nil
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
    let children = Children(
      flexes: flexes, ideals: ideals, shown: shown, fractions: fractions)
    let (allocations, lines, length) =
      lineGap == nil
      ? line(children, offered: offered, cross: cross, subviews)
      : wrappedLines(children, offered: offered, subviews)
    // Offered no length, the stack answers with its children's least lengths, so a stack
    // around it gives way before it does, as the reference's row does.
    var extent = length
    if let offered, offered > 0, fill != .pane {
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
    var plan = Plan(
      shown: shown,
      allocations: allocations,
      proposals: proposals,
      lines: lines,
      extent: extent
    )
    if lineGap != nil {
      for index in plan.lines.indices {
        plan.lines[index].cross = tallest(
          plan.lines[index].indices, of: plan, cross: nil, subviews)
      }
    }
    return plan
  }

  /// The children's allocations on one line `offered` long, the line, and the stack's
  /// extent: the children grow into the room the fill gives them, or shrink to the length
  /// offered.
  private func line(
    _ children: Children,
    offered: Int?,
    cross: Int?,
    _ subviews: Subviews
  ) -> (allocations: [Int], lines: [Line], extent: Int) {
    let shown = children.shown
    let shownCount = shown.count { $0 }
    let gaps = gap * max(shownCount - 1, 0)
    // A row grows its children into the width it is offered; a column, only into a
    // height it is given, as a flex column of content height has no free space.
    let room: Int? =
      switch fill {
      case .content: axis == .horizontal ? offered : nil
      case .offered, .pane: offered
      case .least(let least): least.cells(of: offered)
      }
    // A row's child is at least as wide as it is when offered none; a column's item is as
    // tall as its content at least, unless it scrolls its rows.
    var least: [Int] = []
    var hasLeast = false
    func minimums() -> [Int] {
      if !hasLeast {
        least =
          axis == .horizontal
          ? leastLengths(children, offered: offered, cross: cross, subviews)
          : subviews.indices.map { index in
            subviews[index][ScrollsRowsKey.self]
              ? leastLength(of: index, children, offered: offered, cross: cross, subviews)
              : children.ideals[index]
          }
        hasLeast = true
      }
      return least
    }
    // A child starts from its own size, or from its `basis` fraction of the length the
    // stack has to share, and no less than its least size.
    var allocations = subviews.indices.map { index -> Int in
      guard shown[index] else {
        return 0
      }
      if let length = axis == .horizontal ? offered : room,
        case .fraction(let fraction) = children.flexes[index].basis
      {
        let share = Int((min(max(fraction, 0), 1) * Double(length)).rounded(.down))
        return max(share, minimums()[index])
      }
      return children.ideals[index]
    }
    let used = allocations.reduce(0, +)
    if let room, used <= max(room - gaps, 0) {
      grow(&allocations, in: subviews.indices, by: room - gaps - used, children.flexes)
    } else if let offered, used > max(offered - gaps, 0) {
      // A child cut below its ideal may draw less than its share (a group that drops its
      // last children to fit). It then keeps what it draws, so it leaves no hole before its
      // sibling, and the others share the cells it frees as they share the missing room;
      // those that draw less in turn keep what they draw, until every child draws its
      // share. A child whose `basis` gives it more than it draws keeps its box, and so does
      // a row's child of more than one line, which may be a text that wraps, as the
      // reference's flex item keeps its box around the lines it wraps. The line count
      // cannot tell a cut child from a wrapped one, so a child of two lines that only
      // drops what does not fit keeps its share too, and leaves those cells empty.
      func keepsItsBox(at size: TerminalSize) -> Bool {
        axis == .horizontal && crossOf(size) > 1
      }
      var factors = subviews.indices.map {
        shown[$0] && children.flexes[$0].shrinks ? children.flexes[$0].shrink : 0
      }
      var starts = allocations
      let minimums = minimums()
      while true {
        allocations = starts
        shrink(
          &allocations,
          to: max(offered - gaps, 0),
          factors: factors,
          minimums: minimums
        )
        var settled = true
        for index in subviews.indices
        where factors[index] > 0 && allocations[index] < children.ideals[index] {
          let size = subviews[index].sizeThatFits(
            sized(
              main: offer(
                allocations[index],
                ideal: children.ideals[index],
                fraction: children.fractions[index],
                offered: offered
              ),
              cross: cross
            ))
          let drawn = mainOf(size)
          if drawn < allocations[index], !keepsItsBox(at: size) {
            starts[index] = drawn
            factors[index] = 0
            settled = false
          }
        }
        if settled {
          break
        }
      }
    }
    let total = allocations.reduce(0, +) + gaps
    let grows = subviews.indices.contains { shown[$0] && children.flexes[$0].grow > 0 }
    var extent = total
    switch fill {
    case .content where axis == .horizontal && (justification != nil || grows),
      .offered, .pane:
      extent = max(total, offered ?? total)
    case .least(let least):
      extent = max(total, least.cells(of: offered) ?? total)
    case .content:
      break
    }
    return (allocations, [Line(indices: subviews.indices, used: total)], extent)
  }

  /// The children's allocations wrapped onto lines `offered` long, the lines, and the
  /// stack's extent, as the reference's wrapping row lays them out.
  ///
  /// Each child starts from its ideal, or from its `basis` fraction of the length offered,
  /// at most the length offered and no less than its least length; a line takes children
  /// while they fit, and its growing children share the room it leaves. Offered no length,
  /// the lines are as long as the longest least length among the children, so a stack
  /// around it gives way before it does; offered none, the children stay on one line.
  private func wrappedLines(
    _ children: Children,
    offered: Int?,
    _ subviews: Subviews
  ) -> (allocations: [Int], lines: [Line], extent: Int) {
    let shown = children.shown
    let least =
      offered.map { leastLengths(children, offered: $0, cross: nil, subviews) } ?? []
    let capacity = offered == 0 ? least.max() ?? 0 : offered
    var fractionalBasis = false
    var allocations = subviews.indices.map { index -> Int in
      guard shown[index] else {
        return 0
      }
      guard let capacity else {
        return children.ideals[index]
      }
      if offered != 0, case .fraction(let fraction) = children.flexes[index].basis {
        fractionalBasis = true
        let share = Int((min(max(fraction, 0), 1) * Double(capacity)).rounded(.down))
        return max(share, least[index])
      }
      return max(min(children.ideals[index], capacity), least[index])
    }
    let present = subviews.indices.filter { shown[$0] }
    let broken = LineBreaking.ranges(
      widths: present.map { allocations[$0] }, spacing: gap, available: capacity)
    // A hidden child goes with the line before it, the first line from the first child.
    let starts = broken.indices.map { line in
      line == 0 ? subviews.startIndex : present[broken[line].lowerBound]
    }
    var lines: [Line] = []
    for (line, range) in broken.enumerated() {
      let end = line + 1 < starts.count ? starts[line + 1] : subviews.endIndex
      let indices = starts[line]..<end
      let widths = range.map { allocations[present[$0]] }
      var used = widths.reduce(0, +) + gap * max(widths.count - 1, 0)
      if let capacity, used < capacity {
        used += grow(&allocations, in: indices, by: capacity - used, children.flexes)
      }
      lines.append(Line(indices: indices, used: used))
    }
    if lines.isEmpty, !subviews.isEmpty {
      lines = [Line(indices: subviews.startIndex..<subviews.endIndex, used: 0)]
    }
    let grows = subviews.indices.contains { shown[$0] && children.flexes[$0].grow > 0 }
    let longest = lines.map(\.used).max() ?? 0
    // A fraction of the row is a length only once the row has its own.
    let fills = justification != nil || grows || fractionalBasis
    guard let offered, offered > 0, fills else {
      return (allocations, lines, longest)
    }
    return (allocations, lines, max(longest, offered))
  }

  /// The least length of each shown child along a row, 0 for a hidden one: what it takes
  /// when offered none, and at least its least `frame` bound when that is a fraction of the
  /// row's `offered` length.
  private func leastLengths(
    _ children: Children,
    offered: Int?,
    cross: Int?,
    _ subviews: Subviews
  ) -> [Int] {
    subviews.indices.map { index in
      leastLength(of: index, children, offered: offered, cross: cross, subviews)
    }
  }

  /// The least length of the child at `index`, as ``leastLengths(_:offered:cross:_:)`` gives
  /// it.
  private func leastLength(
    of index: Int,
    _ children: Children,
    offered: Int?,
    cross: Int?,
    _ subviews: Subviews
  ) -> Int {
    guard children.shown[index] else {
      return 0
    }
    let least = mainOf(subviews[index].sizeThatFits(sized(main: 0, cross: cross)))
    let fraction = children.fractions[index].least.map { Extent.fraction($0) }
    return max(least, fraction?.cells(of: offered) ?? 0)
  }

  /// Adds to the allocations of the growing children among `indices` their shares of
  /// `spare` cells, by their `grow`, every cell handed out once; returns the cells added,
  /// none when no child grows.
  @discardableResult
  private func grow(
    _ allocations: inout [Int],
    in indices: Range<Int>,
    by spare: Int,
    _ flexes: [KindFlex]
  ) -> Int {
    let grown = shares(of: spare, by: indices.map { max(flexes[$0].grow, 0) })
    for (index, share) in zip(indices, grown) {
      allocations[index] += share
    }
    return grown.reduce(0, +)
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

  /// Cuts the children of `allocations` whose entry in `factors` is not 0 to fit
  /// `available`, as the reference's flex shrink does: each gives up the missing room in
  /// proportion to its factor times its own size, and none below its entry in `minimums`.
  /// A child that would pass its minimum keeps it, and the others share what that leaves;
  /// when the sizes the others keep leave room to spare, they keep their own.
  /// The cells that rounding leaves go to the largest fractions, the first on a tie, so the
  /// allocations fit `available` where the minimums allow.
  private func shrink(
    _ allocations: inout [Int],
    to available: Int,
    factors: [Double],
    minimums: [Int]
  ) {
    let starts = allocations
    let floors = starts.indices.map { min(minimums[$0], starts[$0]) }
    var fixed = starts.indices.map { factors[$0] > 0 ? nil : Double(starts[$0]) }
    var targets = starts.map(Double.init)
    var roomToSpare = false
    while true {
      let loose = starts.indices.filter { fixed[$0] == nil }
      let kept = starts.indices.reduce(0.0) { $0 + (fixed[$1] ?? 0) }
      let weight = loose.reduce(0.0) { $0 + factors[$1] * Double(starts[$1]) }
      guard weight > 0 else {
        break
      }
      let free = Double(available) - kept - loose.reduce(0.0) { $0 + Double(starts[$1]) }
      // Room to spare: the children keep their own sizes, and no cell is handed out.
      guard free < 0 else {
        for index in loose {
          targets[index] = Double(starts[index])
        }
        roomToSpare = true
        break
      }
      for index in loose {
        targets[index] =
          Double(starts[index]) + free * factors[index] * Double(starts[index]) / weight
      }
      let below = loose.filter { targets[$0] < Double(floors[$0]) }
      if below.isEmpty {
        break
      }
      for index in below {
        fixed[index] = Double(floors[index])
      }
    }
    let sizes = starts.indices.map { fixed[$0] ?? targets[$0] }
    var whole = sizes.map { Int($0.rounded(.down)) }
    var left = roomToSpare ? 0 : max(available - whole.reduce(0, +), 0)
    let loose = starts.indices.filter { fixed[$0] == nil }
    let fractions = sizes.indices.map { sizes[$0] - Double(whole[$0]) }
    for index in loose.sorted(by: { (fractions[$0], $1) > (fractions[$1], $0) }) {
      guard left > 0 else {
        break
      }
      whole[index] += 1
      left -= 1
    }
    allocations = whole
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

/// A column and the mark of a cut: its second child, laid over the whole column when its
/// first child takes more rows than the column is given, and given no room otherwise.
///
/// The mark is a layer over the column's own bounds, so its frame overlaps the column's by
/// contract; the harness's `siblings-disjoint` check lists this layout as an overlay. An
/// uncut column gives the mark no cells and a zero-size clip, so it shows nothing and
/// raises no clip warning.
private struct _CutMarkLayout: Equatable, Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews[0].sizeThatFits(proposal)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews[0].place(at: bounds.origin, proposal: proposal)
    let natural = subviews[0].sizeThatFits(
      ProposedSize(width: bounds.size.columns, height: nil))
    if natural.rows > bounds.size.rows && !bounds.isEmpty {
      subviews[1].place(
        at: bounds.origin,
        proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows),
        clip: bounds
      )
    } else {
      subviews[1].place(
        at: bounds.origin,
        proposal: ProposedSize(width: 0, height: 0),
        clip: Rect(origin: bounds.origin, size: TerminalSize(columns: 0, rows: 0))
      )
    }
  }
}

/// The mark of a cut column, drawn over what the column drew: the ellipsis (`~` in the
/// ASCII charset) right after the text of the last row that has text, as `Text` marks a
/// cut. When that text fills the row, the mark replaces its last grapheme, and a wide
/// grapheme at the cut gives up both its cells to it. It takes the style of the cell it
/// follows and is never drawn alone in a gap row. It reads the cells of the column's bounds
/// as they stand, so glyphs drawn behind the column count as its text, and a cut column
/// inside another cut column draws a mark of its own beside the outer one's.
private struct _CutMark: Equatable, LeafView {
  private static func isText(_ cell: Cell) -> Bool {
    switch cell.content {
    case .grapheme(let grapheme):
      return grapheme.contains { !$0.isWhitespace }
    case .blank, .continuation, .raw:
      return false
    }
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 0, rows: proposal.height ?? 0)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    let size = region.bounds.size
    for row in stride(from: size.rows - 1, through: 0, by: -1) {
      guard
        let column = (0..<size.columns).last(where: {
          region.cell(at: TerminalPosition(column: $0, row: row)).map(Self.isText)
            ?? false
        })
      else {
        continue
      }
      let last = region.cell(at: TerminalPosition(column: column, row: row))
      let after = column + (last?.width ?? 1)
      var style = last?.style ?? Style()
      // The mark is text: it ends no fill.
      style.fillEnd = nil
      region.write(
        environment.charset == .ascii ? "~" : "…",
        at: TerminalPosition(column: after < size.columns ? after : column, row: row),
        style: style
      )
      return
    }
  }
}

private enum StacksRowsKey: EnvironmentKey {
  static let defaultValue = false
}

extension EnvironmentValues {
  /// Whether the rows of this subtree lay their children out as columns, as a footer too
  /// narrow for its buttons in a row asks.
  var stacksRows: Bool {
    get { self[StacksRowsKey.self] }
    set { self[StacksRowsKey.self] = newValue }
  }
}
