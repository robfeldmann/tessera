import TesseraCore
import TesseraTerminalCore

/// How a stack spreads its children along itself when it is longer than they are.
package enum StackJustification: Equatable {
  /// The spare length between the children.
  case between
  /// The children at the end.
  case end
}

/// What an ``HStack`` or a ``VStack`` is made with: how it lays out, and the props it is
/// described with.
package struct StackOptions: Equatable {
  package var alignment: FlexAlignment
  package var stretches = false
  /// The cells between children.
  package var gap: Int
  /// The rows between wrapped lines; `nil` keeps the children on one line.
  package var lineGap: Int?
  package var justification: StackJustification?
  /// The options the stack was given, by name.
  package var props: [String: DescriptionValue]

  package init(
    alignment: FlexAlignment, gap: Int, props: [String: DescriptionValue]
  ) {
    self.alignment = alignment
    self.gap = gap
    self.props = props
  }

  func layout(along axis: Axis) -> StackLayout {
    StackLayout(
      axis: axis, gap: gap, lineGap: lineGap, alignment: alignment,
      stretches: stretches, justification: justification)
  }
}

/// Lays children out along one axis, on one line or wrapped onto as many as it takes.
package struct StackLayout: Equatable, Layout {
  /// The extent the stack takes along its axis.
  package enum Fill: Equatable {
    /// Its children's; a row that is justified or whose child grows takes the width it is
    /// offered.
    case content
    /// The extent it is given, which is the extent it is offered: a column that grows in a
    /// column, or that a row stretches.
    case given
    /// The extent it is offered, or its children's where they cannot shrink to it.
    case pane
    /// Its children's, and at least these cells.
    case least(Int)
    /// Its children's, and at least this fraction of the extent it is offered.
    case leastFraction(Double)

    func least(of offered: Int?) -> Int? {
      switch self {
      case .least(let cells): cells
      case .leastFraction(let fraction):
        offered.map { FractionLength.cells(fraction, of: $0) }
      case .content, .given, .pane: nil
      }
    }
  }

  /// What the children are before the stack shares out its length.
  private struct Children {
    var shares: [StackShare]
    /// The length each child takes alone.
    var ideals: [Int]
    /// Whether each child takes room and a gap.
    var shown: [Bool]
    /// Each child's frame bounds along the axis that are fractions.
    var fractions: [FrameFractions.Axis]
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
  let justification: StackJustification?
  let fill: Fill

  package init(
    axis: Axis, gap: Int, lineGap: Int? = nil, alignment: FlexAlignment,
    stretches: Bool = false, justification: StackJustification? = nil,
    fill: Fill = .content
  ) {
    self.axis = axis
    self.gap = gap
    self.lineGap = lineGap
    self.alignment = alignment
    self.stretches = stretches
    self.justification = justification
    self.fill = fill
  }

  /// Divides `spare` cells among `weights` in proportion, the cells left by rounding down
  /// one each to the first weighted entries.
  private static func division(of spare: Int, by weights: [Double]) -> [Int] {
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

  package func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize
  {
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
    return sized(main: plan.extent, cross: cross)
  }

  package func placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: Subviews
  ) {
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
    // A stack placed in more room than it takes, as the root of a screen is, spreads its
    // children over its own length.
    let spare = max(min(mainOf(bounds.size), plan.extent) - line.used, 0)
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
      let crossOffset =
        stretches ? 0 : offset(slack: max(crossExtent - crossOf(size), 0))
      let origin = position(main: main + extra, cross: crossOffset, in: bounds)
      // Only a child longer than its share is cut: one that draws past its own size, as the
      // content of a frame can, still does.
      if mainOf(size) > allocation || crossOf(size) > crossExtent {
        subviews[index].place(
          at: origin,
          proposal: childProposal,
          clip: Rect(
            origin: position(main: main + extra, cross: 0, in: bounds),
            size: sized(main: allocation, cross: crossExtent)
          )
        )
      } else {
        subviews[index].place(at: origin, proposal: childProposal)
      }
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
    let shares = subviews.map { $0[StackShare.self] }
    // A fraction bound is of the stack's length, so a child with one is measured at it.
    let fractions = subviews.map { subview in
      let bounds = subview[FrameFractions.self]
      return axis == .horizontal ? bounds.width : bounds.height
    }
    let ideals = subviews.indices.map { index in
      mainOf(
        subviews[index].sizeThatFits(
          sized(main: fractions[index].isFraction ? offered : nil, cross: cross)))
    }
    let empty = TerminalSize(columns: 0, rows: 0)
    let shown = subviews.indices.map { index in
      let isFraction = fractions[index].isFraction
      return shares[index].grow > 0 || subviews[index]._isSpacer
        || (ideals[index] > 0 && !isFraction)
        || subviews[index].sizeThatFits(
          sized(main: isFraction ? offered : nil, cross: nil)) != empty
    }
    let children = Children(
      shares: shares, ideals: ideals, shown: shown, fractions: fractions)
    let (allocations, lines, length) =
      lineGap == nil
      ? line(
        children, offered: offered,
        given: axis == .vertical ? proposal.givenHeight : nil, cross: cross, subviews)
      : wrappedLines(children, offered: offered, subviews)
    // Offered no length, the stack answers with its children's least lengths, so a stack
    // around it gives way before it does.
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
  ///
  /// A column whose children grow or are justified fills the height it is `given`, as a row
  /// fills the width it is offered. Any other column is as tall as its children, so a frame
  /// around it aligns it.
  private func line(
    _ children: Children,
    offered: Int?,
    given: Int?,
    cross: Int?,
    _ subviews: Subviews
  ) -> (allocations: [Int], lines: [Line], extent: Int) {
    let shown = children.shown
    let shownCount = shown.count { $0 }
    let gaps = gap * max(shownCount - 1, 0)
    let hasGrowth = subviews.indices.contains {
      shown[$0] && children.shares[$0].grow > 0
    }
    var fill = fill
    if fill == .content, let given, hasGrowth || justification != nil {
      // Offered fewer rows than it is given, a column keeps to those there are.
      fill = .least(offered.map { $0 > 0 ? min(given, $0) : given } ?? given)
    }
    let room: Int? =
      switch fill {
      case .content, .given, .pane: offered
      case .least, .leastFraction: fill.least(of: offered)
      }
    // A child starts from its own size, or from its `basis` fraction of the length the
    // stack has to share, and no less than its least size.
    var allocations = subviews.indices.map { index -> Int in
      guard shown[index] else {
        return 0
      }
      if let length = axis == .horizontal ? offered : room,
        case .fraction(let fraction) = children.shares[index].basis
      {
        return max(
          FractionLength.cells(fraction, of: length),
          leastLength(of: index, children, offered: offered, cross: cross, subviews))
      }
      return children.ideals[index]
    }
    let used = allocations.reduce(0, +)
    // A column's children grow into a height it is given, not one it is only offered.
    let isGiven = axis == .horizontal || fill != .content
    let grows = isGiven && hasGrowth
    let space = (offered ?? room).map { max($0 - gaps, 0) }
    if grows, let room, used <= max(room - gaps, 0) {
      grow(&allocations, in: subviews.indices, by: room - gaps - used, children.shares)
    } else if let space, !grows || used > space {
      allocations = offers(
        children, starts: allocations, to: space, length: offered, cross: cross, subviews)
    }
    let total = allocations.reduce(0, +) + gaps
    var extent = total
    switch fill {
    case .content
    where isGiven && (justification != nil || grows),
      .given, .pane:
      extent = max(total, offered ?? total)
    case .least, .leastFraction:
      extent = max(total, fill.least(of: offered) ?? total)
    case .content:
      break
    }
    return (allocations, [Line(indices: subviews.indices, used: total)], extent)
  }

  /// The children's allocations within `available` cells, shared by offers, tier by tier
  /// of `layoutPriority`.
  ///
  /// When the children's own lengths fit, no child goes below its own, and spacers and
  /// children that take more when they are offered more share the rest. When they overflow,
  /// each child's floor is its least length, and each tier squeezes its children by
  /// flexibility and offers none more than its own length. A child of a row that fills and
  /// holds no words, such as a bar or a scroll view, is offered what the rest of its tier
  /// leaves.
  private func offers(
    _ children: Children,
    starts: [Int],
    to available: Int,
    length: Int?,
    cross: Int?,
    _ subviews: Subviews
  ) -> [Int] {
    func measuredMain(of index: Int, offered offer: Int) -> Int {
      mainOf(
        subviews[index].sizeThatFits(
          sized(
            main: self.offer(
              offer, ideal: children.ideals[index], fraction: children.fractions[index],
              offered: length),
            cross: cross)))
    }

    func least(_ index: Int) -> Int {
      leastLength(of: index, children, offered: length, cross: cross, subviews)
    }

    // A spacer starts from its least length, and a child whose `frame` bound is a fraction
    // from no less than its own.
    let naturals = subviews.indices.map { index -> Int in
      if subviews[index]._isSpacer {
        return least(index)
      }
      return children.fractions[index].least == nil
        ? starts[index] : max(starts[index], least(index))
    }
    let surplus = available - naturals.reduce(0, +)
    let floors: [Int] =
      surplus >= 0
      ? naturals
      : self.floors(
        of: yieldingFractions(
          of: subviews.indices.map { index -> Int in
            children.shares[index].shrinks && !subviews[index]._isSpacer
              ? min(least(index), naturals[index]) : naturals[index]
          },
          naturals: naturals, children, within: available, cross: cross, subviews),
        children, within: available, length: length, cross: cross, subviews)
    let rigid = subviews.indices.map { index in
      guard children.shown[index] else {
        return true
      }
      guard surplus > 0 else {
        return surplus == 0 || naturals[index] == floors[index]
      }
      guard !subviews[index]._isSpacer else {
        return false
      }
      // A child that does not shrink keeps its own length, neither less nor more. So does a
      // child of a column that cannot get shorter: a row with a divider in it would
      // otherwise take every spare row.
      return children.fractions[index].isFraction || hasBasis(index)
        || !children.shares[index].shrinks
        || (axis == .vertical && least(index) >= naturals[index])
        || measuredMain(of: index, offered: available) <= naturals[index]
    }
    if surplus >= 0, rigid.allSatisfy(\.self) {
      return naturals
    }

    // A child that starts from a fraction of the stack keeps the length it is left, however
    // little of it the child draws in.
    func hasBasis(_ index: Int) -> Bool {
      if case .fraction = children.shares[index].basis {
        return true
      }
      return false
    }

    var allocations = Array(repeating: 0, count: subviews.count)

    /// What the child takes of `offer` cells. Short of length, no child is offered more than
    /// its own, so one that fills takes no more than the rest. A child of a row that is left
    /// nothing takes its floor, as one offered nothing answers with its least length.
    func allocation(of index: Int, offered offer: Int) -> Int {
      let offer = surplus < 0 ? min(offer, naturals[index]) : offer
      if hasBasis(index) {
        return max(floors[index], min(offer, naturals[index]))
      }
      guard axis == .vertical || offer > 0 else {
        return floors[index]
      }
      return max(floors[index], measuredMain(of: index, offered: offer), 0)
    }

    /// Whether the child of a row takes more than its own length when there is more, and
    /// needs none. It is asked at any height, as a text on one row needs no width either.
    func fillsWithoutWords(_ index: Int) -> Bool {
      axis == .horizontal && !subviews[index]._isSpacer && least(index) == 0
        && measuredMain(of: index, offered: available) > naturals[index]
        && mainOf(subviews[index].sizeThatFits(sized(main: 0, cross: nil))) == 0
    }

    /// Whether the child may take cells the others leave.
    func takesMore(_ index: Int) -> Bool {
      surplus >= 0 || allocations[index] < naturals[index]
    }

    var remaining = max(available, 0)
    var lowerTierFloor = floors.reduce(0, +)
    for priority in Set(subviews.map(\.priority)).sorted(by: >) {
      let tier = subviews.indices.filter { subviews[$0].priority == priority }
      lowerTierFloor -= tier.reduce(0) { $0 + floors[$1] }
      // The tier leaves the lower tiers their floors.
      var space = remaining - lowerTierFloor
      var flexible: [(index: Int, flexibility: Int)] = []
      for index in tier {
        if rigid[index] {
          allocations[index] = naturals[index]
          space -= allocations[index]
          remaining -= allocations[index]
        } else if subviews[index]._isSpacer {
          flexible.append((index, Int.max))
        } else {
          flexible.append(
            (index, naturals[index] - (surplus < 0 ? floors[index] : least(index))))
        }
      }

      let yields = flexible.map {
        surplus < 0 && flexible.count > 1 && fillsWithoutWords($0.index)
      }
      let order = flexible.indices.sorted {
        (yields[$0] ? 1 : 0, flexible[$0].flexibility, flexible[$0].index)
          < (yields[$1] ? 1 : 0, flexible[$1].flexibility, flexible[$1].index)
      }
      var unmeasuredFloor = flexible.reduce(0) { $0 + floors[$1.index] }
      let yielding = yields.count { $0 }
      // The children that share the space before those that yield do, then those.
      var left = yielding < flexible.count ? flexible.count - yielding : yielding
      var filled: [Int] = []
      for position in order {
        if left == 0 {
          left = yielding
        }
        let index = flexible[position].index
        unmeasuredFloor -= floors[index]
        // An offer leaves the tier's unmeasured children their floors.
        let share = (max(space, 0) + left - 1) / left
        let offer = max(min(share, space - unmeasuredFloor), 0)
        allocations[index] = allocation(of: index, offered: offer)
        if allocations[index] >= offer, takesMore(index) {
          filled.append(index)
        }
        space -= allocations[index]
        remaining -= allocations[index]
        left -= 1
      }

      // What a child left unused goes again to the children that took their whole offer.
      while space > 0, filled.isEmpty == false {
        var filledLeft = filled.count
        var stillFilled: [Int] = []
        for index in filled where space > 0 {
          let offer = allocations[index] + (max(space, 0) + filledLeft - 1) / filledLeft
          let grown = max(allocation(of: index, offered: offer), allocations[index])
          space -= grown - allocations[index]
          remaining -= grown - allocations[index]
          allocations[index] = grown
          if grown >= offer, takesMore(index) {
            stillFilled.append(index)
          }
          filledLeft -= 1
        }
        filled = stillFilled
      }
    }
    if surplus < 0 {
      // Wrapped text is narrower than its offer; the spacers keep what follows them at the edge.
      let spacers = subviews.map { $0._isSpacer ? 1.0 : 0 }
      for (index, share) in Self.division(of: remaining, by: spacers).enumerated() {
        allocations[index] += share
      }
    }
    return allocations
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
    // A word wider than the line breaks, as it would in a line of its own.
    let least: [Int] =
      offered.map { offered in
        subviews.indices.map { index -> Int in
          let least = leastLength(
            of: index, children, offered: offered, cross: nil, subviews)
          guard offered > 0, least > offered else {
            return least
          }
          return min(
            mainOf(subviews[index].sizeThatFits(sized(main: offered, cross: nil))), least)
        }
      } ?? []
    let capacity = offered == 0 ? least.max() ?? 0 : offered
    var fractionalBasis = false
    var allocations = subviews.indices.map { index -> Int in
      guard shown[index] else {
        return 0
      }
      guard let capacity else {
        return children.ideals[index]
      }
      if offered != 0, case .fraction(let fraction) = children.shares[index].basis {
        fractionalBasis = true
        return max(FractionLength.cells(fraction, of: capacity), least[index])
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
        used += grow(&allocations, in: indices, by: capacity - used, children.shares)
      }
      lines.append(Line(indices: indices, used: used))
    }
    if lines.isEmpty, !subviews.isEmpty {
      lines = [Line(indices: subviews.startIndex..<subviews.endIndex, used: 0)]
    }
    let grows = subviews.indices.contains { shown[$0] && children.shares[$0].grow > 0 }
    let longest = lines.map(\.used).max() ?? 0
    // A fraction of the row is a length only once the row has its own.
    let fills = justification != nil || grows || fractionalBasis
    guard let offered, offered > 0, fills else {
      return (allocations, lines, longest)
    }
    return (allocations, lines, max(longest, offered))
  }

  /// `leasts` with each least bound that is a fraction of the stack cut to what the other
  /// children leave of `available` cells: the whole length of those of a higher priority,
  /// the least length of the rest.
  ///
  /// A view asked to be at least as long as the stack fills what its siblings leave, where
  /// holding it to the stack's length would push them out of sight.
  private func yieldingFractions(
    of leasts: [Int],
    naturals: [Int],
    _ children: Children,
    within available: Int,
    cross: Int?,
    _ subviews: Subviews
  ) -> [Int] {
    subviews.indices.map { index in
      guard children.shown[index], children.fractions[index].least != nil,
        children.shares[index].shrinks
      else {
        return leasts[index]
      }
      let others = subviews.indices.reduce(0) { total, other in
        guard other != index else {
          return total
        }
        return total
          + (subviews[other].priority > subviews[index].priority
            ? naturals[other] : leasts[other])
      }
      let content = mainOf(subviews[index].sizeThatFits(sized(main: 0, cross: cross)))
      return min(leasts[index], max(content, available - others))
    }
  }

  /// The length no child goes below when `leasts`, their least lengths, are shared out of
  /// `available` cells: the same when they fit, else no more than each child takes when it
  /// is offered one cell.
  ///
  /// A text's least length is its longest word, so words stay whole while there is room for
  /// every child's longest, and break when there is not, where cutting the last children
  /// would hide them.
  private func floors(
    of leasts: [Int],
    _ children: Children,
    within available: Int,
    length: Int?,
    cross: Int?,
    _ subviews: Subviews
  ) -> [Int] {
    guard axis == .horizontal, length != 0, leasts.reduce(0, +) > available else {
      return leasts
    }
    return subviews.indices.map { index in
      guard leasts[index] > 1, children.shares[index].shrinks,
        !subviews[index]._isSpacer
      else {
        return leasts[index]
      }
      let cut = mainOf(subviews[index].sizeThatFits(sized(main: 1, cross: cross)))
      let bound = children.fractions[index].least.flatMap { fraction in
        length.map { FractionLength.cells(fraction, of: $0) }
      }
      return min(max(cut, bound ?? 0), leasts[index])
    }
  }

  /// The least length of the child at `index` along the stack, 0 for a hidden one: what it
  /// takes when offered none, and at least its least `frame` bound when that is a fraction
  /// of the stack's `offered` length.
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
    guard let fraction = children.fractions[index].least, let offered else {
      return least
    }
    return max(least, FractionLength.cells(fraction, of: offered))
  }

  /// Adds to the allocations of the growing children among `indices` their shares of
  /// `spare` cells, by their `grow`, every cell handed out once; returns the cells added,
  /// none when no child grows.
  @discardableResult
  private func grow(
    _ allocations: inout [Int],
    in indices: Range<Int>,
    by spare: Int,
    _ shares: [StackShare]
  ) -> Int {
    let grown = Self.division(of: spare, by: indices.map { max(shares[$0].grow, 0) })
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
    fraction: FrameFractions.Axis,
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
    return FractionLength.length(of: greatest, comingTo: allocation)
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
