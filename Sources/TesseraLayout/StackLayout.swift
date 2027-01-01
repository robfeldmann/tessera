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
  package var alignment: CrossAlignment
  package var stretches = false
  /// The cells between children.
  package var gap: Int
  /// The rows between wrapped lines; `nil` keeps the children on one line.
  package var lineGap: Int?
  package var justification: StackJustification?
  /// The options the stack was given, by name.
  package var props: [String: DescriptionValue]

  package init(
    alignment: CrossAlignment, gap: Int, props: [String: DescriptionValue]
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

/// Lays children out along one axis, on one line or wrapped onto as many as it takes, as the
/// reference's flex row or column does.
///
/// - Each child takes the size it would take alone along the axis, or its `basis` when
///   that is a fraction of the stack's length, no less than its least length; a child
///   whose `frame` bound is a fraction takes it of the stack's length. A child's least
///   length is what it takes when offered none, and at least its least `frame` bound, as
///   the reference clamps a basis to the least size. A least bound that is a fraction
///   gives way to what the siblings need. When there is room to spare, a child with `grow`
///   takes its share of it, by its `grow` against its siblings'; when none has `grow`,
///   spacers and children that fill what they are offered share it. When the children do
///   not fit, those whose `shrink` is not 0 and whose `basis` is not `content` are offered
///   the room there is: the higher `layoutPriority` first, and
///   within one the child with the least to give up first, so what it leaves goes to the
///   others. A row's child is offered no less than its longest word while the longest
///   words of all of them fit, and no less than one cell after that. In a row too short
///   for a cell each, children leave so that those that cannot be cut, such as a button,
///   stand whole, also in a row of their own. A column's child gives rows back as far as what it takes
///   when offered none, so a text of several lines shows fewer and marks the cut. The
///   stack takes at most the length it is offered,
///   and what still does not fit is cut at each child's edge.
/// - A child that shows nothing when offered nothing, or the stack's length when its
///   `frame` bound is a fraction, and does not grow, such as an empty
///   `HStack {}`, justified or not, takes no room and no gap.
/// - `gap` parts the children along the axis, and `lineGap` the lines across it.
/// - `alignment` places a child across the axis. A stack that `stretches` offers each child
///   its whole cross extent, at the start. A stack that is offered no cross extent offers
///   its own to each child that has less, and a child that fills its room, such as a
///   divider or a frame with an infinite maximum, takes it.
/// - `justification` `.end` packs the children against the stack's end, and `.between`
///   puts the free space between them, the first at the start and the last at the end.
///   `nil` packs them at the start. A row fills the width it is offered when it is
///   justified or a child grows, so there is free space to share. A column takes its
///   content's height unless it is given one, by a frame's height, by its own least height,
///   by its `grow` inside a column given a height, or by a row that stretches it; then
///   its growing children share what its children leave, and the rest is spread by its
///   justification. A column given no height has no room to spare, so its
///   children do not grow.
/// - `lineGap` flows a row's children onto more lines, as the reference's wrapping row does.
///   Each child starts from the width it would take alone, or from its `basis` when that
///   is a fraction of the row, and no narrower than its least width; a child that does
///   not fit what is left of a line starts the next one. A child wider than the row is
///   cut to it, alone on its line; one whose least width is wider keeps that width, and
///   the row cuts it at its edge. Within each line the growing children share the room it
///   leaves, and `justification` and `alignment` place the children as they place a row's
///   that does not wrap, a stretching row offering each child its line's height. The children's
///   `shrink` does not lay out, as a line holds what fits. Offered fewer rows than its
///   lines take, the row takes the rows it is offered and the lines that do not fit are
///   cut at its edge. Offered none, it answers with its lines when each is as short as its
///   children can be, so a column short of space squeezes it no sooner than it would a
///   stack of those lines.
/// - A column that is the pane of a split takes the pane's height as one given a height
///   does, and is taller where its children need more, which the pane scrolls.
package struct StackLayout: Equatable, _FillingLayout {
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

  /// The length offered along one axis, and the one a fraction along it is of.
  private struct Offer: ExpressibleByNilLiteral {
    var length: Int?
    var base: Int?

    init(_ length: Int?, base: Int?) {
      self.length = length
      self.base = base
    }

    /// An offer of `length`, which a fraction is of too.
    init(_ length: Int?) {
      self.init(length, base: length)
    }

    init(nilLiteral: ()) {
      self.init(nil)
    }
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
    /// What each child is offered along the axis: its allocation, and as the base of a
    /// fraction in it the length its allocation comes from (see `bases` in `line`).
    var proposals: [Offer]
    var lines: [Line]
    /// The stack's extent along the axis.
    var extent: Int
  }

  let axis: Axis
  let gap: Int
  /// The gap between wrapped lines; `nil` keeps the children on one line.
  let lineGap: Int?
  let alignment: CrossAlignment
  let stretches: Bool
  let justification: StackJustification?

  package init(
    axis: Axis, gap: Int, lineGap: Int? = nil, alignment: CrossAlignment,
    stretches: Bool = false, justification: StackJustification? = nil
  ) {
    self.axis = axis
    self.gap = gap
    self.lineGap = lineGap
    self.alignment = alignment
    self.stretches = stretches
    self.justification = justification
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

  /// A line of a wrapping row, and a row that stretches its children, is as tall as they are;
  /// the first also keeps their widths.
  func _filledAxes(holding content: _FilledAxes) -> _FilledAxes {
    guard lineGap == nil else {
      return []
    }
    return stretches && axis == .horizontal ? content.subtracting(.height) : content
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
    return sized(main: plan.extent, cross: cross(of: plan, proposal, subviews))
  }

  /// The extent across the axis of a stack on one line, laid out by `plan`.
  private func cross(of plan: Plan, _ proposal: ProposedSize, _ subviews: Subviews)
    -> Int
  {
    // A stretching row is as tall as its children are offered no height, so a child that
    // fills what it is offered takes the row's height, not the space around. A column is
    // always offered a width and measures its children at it.
    let offer = crossOffer(of: proposal)
    let offeredCross = offer.length
    if axis == .vertical, offeredCross == 0 {
      return leastWidth(plan, height: proposal.height, subviews)
    }
    let measuredCross = stretches && axis == .horizontal ? nil : offer
    var cross = 0
    var start = 0
    for index in subviews.indices where plan.shown[index] {
      // What starts past a row's edge shows nothing, so it makes the row no taller. A
      // strut with no width shows nothing anywhere, and gives its height wherever it is.
      if axis == .horizontal, start > 0, start >= plan.extent, plan.allocations[index] > 0
      {
        break
      }
      start += plan.allocations[index] + gap
      let size = subviews[index].sizeThatFits(
        proposed(
          main: plan.proposals[index], cross: measuredCross, to: subviews[index]))
      cross = max(cross, crossOf(size))
    }
    if stretches, let offeredCross {
      cross = min(cross, offeredCross)
    }
    return cross
  }

  /// Whether a column laid out in `bounds` leaves out something to read: a child ends past
  /// its last row, or one that gives way without a mark of its own, as a box does, has no
  /// row or too few to show what it holds. Gaps, spacers and empty texts say nothing, so a
  /// column that leaves out only those is not cut.
  package func isCut(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) -> Bool
  {
    guard axis == .vertical, !bounds.isEmpty else {
      return false
    }
    let width = bounds.size.columns
    let plan = plan(proposal, subviews: subviews)
    var start = 0
    for index in subviews.indices where plan.shown[index] {
      let rows = plan.allocations[index]
      let end = start + rows
      defer {
        start = end + gap
      }
      guard !subviews[index]._isSpacer, rows < _ringRows || end > bounds.size.rows else {
        continue
      }
      let natural = subviews[index].sizeThatFits(
        ProposedSize(width: width, height: nil, base: proposal.fractionBase))
      guard natural.columns > 0, natural.rows > 0,
        end > bounds.size.rows || rows < natural.rows
      else {
        continue
      }
      // A text and a scrolled view mark what they leave out, once they have a row.
      if end > bounds.size.rows || rows == 0
        || !subviews[index][_TakesRowsKey.self]
          && subviews[index].sizeThatFits(ProposedSize(width: width, height: 0)).rows == 0
      {
        return true
      }
    }
    return false
  }

  /// The least width of a column offered `height`, the greatest of its shown children's.
  ///
  /// Each is asked with no height, so a text answers with its longest word, while the column
  /// has a row to spare for a text to wrap into. In one that has none, a child is asked at
  /// the rows it takes unwrapped: a text on one row is cut there, not wrapped, and needs no
  /// width of its own.
  private func leastWidth(_ plan: Plan, height: Int?, _ subviews: Subviews) -> Int {
    let shown = subviews.indices.filter { plan.shown[$0] }
    let rows = shown.map { subviews[$0].sizeThatFits(.unspecified).rows }
    let isFull =
      height.map { rows.reduce(gap * max(shown.count - 1, 0), +) >= $0 } ?? false
    return zip(shown, rows).reduce(0) { widest, child in
      let offer = ProposedSize(width: 0, height: isFull ? child.1 : nil)
      return max(widest, subviews[child.0].sizeThatFits(offer).columns)
    }
  }

  package func placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: Subviews
  ) {
    let plan = plan(proposal, subviews: subviews)
    guard let lineGap else {
      // A stack placed in more room than it takes, as the root of a screen is, lines its
      // children up in its own extent. At the start that is where they stand anyway.
      var bounds = bounds
      if stretches || alignment != .start || crossOf(proposal) == nil {
        let own = min(cross(of: plan, proposal, subviews), crossOf(bounds.size))
        bounds = Rect(
          origin: bounds.origin, size: sized(main: mainOf(bounds.size), cross: own))
      }
      for line in plan.lines {
        place(
          line,
          of: plan,
          in: bounds,
          crossProposal: crossOffer(in: bounds, of: proposal),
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
        crossProposal: stretches ? Offer(line.cross) : nil,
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
    crossProposal: Offer,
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
      // A child the row leaves out shows nothing, so the row's height is no bound for it.
      let isLeftOut = axis == .horizontal && !plan.shown[index]
      var childProposal = proposed(
        main: plan.proposals[index], cross: isLeftOut ? nil : crossProposal,
        to: subviews[index])
      if stretches, axis == .horizontal, !isLeftOut {
        childProposal.givenHeight = crossProposal.length.map {
          GivenHeight(rows: $0, by: .stack)
        }
      }
      var size = subviews[index].sizeThatFits(childProposal)
      // The stack offers the extent it settled on where it was offered none itself, so a
      // child that fills what it is offered is as tall as the tallest. Any other child
      // answers the same and keeps its offer.
      if crossProposal.length == nil, !isLeftOut, crossOf(size) < crossExtent {
        let offer = proposed(
          main: plan.proposals[index],
          cross: Offer(crossExtent, base: crossProposal.base),
          to: subviews[index])
        let filled = subviews[index].sizeThatFits(offer)
        if crossOf(filled) > crossOf(size) {
          childProposal = offer
          size = filled
        }
      }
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
      total + tallest(line.indices, of: plan, cross: Offer(0), subviews)
    }
    return min(natural, least)
  }

  /// The greatest cross extent of the shown children among `indices`, each offered its
  /// proposal along the axis and `cross` across it.
  private func tallest(
    _ indices: Range<Int>,
    of plan: Plan,
    cross: Offer,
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
    let cross = lineGap == nil ? crossOffer(of: proposal) : nil
    let base = mainOffer(of: proposal).base
    var shares = subviews.map { $0[StackShare.self] }
    // A fraction is of the stack's length, so a child whose own bound is one is measured at
    // it, and any other at its own length with the stack's as the base.
    let fractions = subviews.map { subview in
      let bounds = subview[_FrameFractionsKey.self]
      return axis == .horizontal ? bounds.width : bounds.height
    }
    let ideals = subviews.indices.map { index in
      mainOf(
        subviews[index].sizeThatFits(
          proposed(
            main: Offer(fractions[index].isFraction ? offered : nil, base: base),
            cross: cross, to: subviews[index], shares: proposal.givenHeight != nil)))
    }
    let empty = TerminalSize(columns: 0, rows: 0)
    var shown = subviews.indices.map { index in
      let isFraction = fractions[index].isFraction
      return shares[index].grow > 0 || subviews[index]._isSpacer
        || (ideals[index] > 0 && !isFraction)
        || subviews[index].sizeThatFits(
          sized(main: Offer(isFraction ? offered : nil, base: base), cross: nil)) != empty
    }
    if let offered, axis == .horizontal, lineGap == nil {
      leaveOut(
        of: &shown, shares, ideals: ideals, fractions, offered: offered, cross: cross,
        subviews)
      for index in subviews.indices where !shown[index] {
        shares[index].grow = 0
      }
    }
    let children = Children(
      shares: shares, ideals: ideals, shown: shown, fractions: fractions)
    let (allocations, bases, lines, length) =
      lineGap == nil
      ? line(
        children, offered: offered, base: base,
        given: axis == .vertical ? proposal.givenHeight : nil, cross: cross, subviews)
      : wrappedLines(children, offered: offered, base: base, subviews)
    // Offered no length, the stack answers with its children's least lengths, so a stack
    // around it gives way before it does.
    var extent = length
    if let offered, offered > 0,
      axis == .horizontal || proposal.givenHeight?.giver != .pane
    {
      // Offered one column, a row whose children cannot give way that far answers with what
      // they need, as a button does, so a row around it keeps them whole.
      let isRigid =
        axis == .horizontal && lineGap == nil && offered == 1
        && subviews.indices.contains {
          shown[$0] && allocations[$0] > 1 && !subviews[$0]._isSpace
        }
      extent = isRigid ? extent : min(extent, offered)
    }
    let proposals = subviews.indices.map { index in
      offer(
        allocations[index], ideal: ideals[index], fraction: fractions[index],
        base: bases[index], stackBase: base)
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

  /// Takes out of `shown` the children a row `offered` too few columns has no cell for, so
  /// those that cannot be cut, such as a button, stand whole.
  ///
  /// A child that takes more than the one column it is offered, or does not shrink, keeps
  /// its length, or the row's when the row is shorter. The first of these that fit the row
  /// together stay whole, and the others, which could give way to one cell each, leave with
  /// their gaps until the rest fits: spacers and children that hold no words first, then
  /// those of the lowest `layoutPriority`, each from the last to the first. When not all
  /// that keep their length fit, only the children up to the last that does are counted, and
  /// the row's edge cuts what follows.
  ///
  /// `offered` one column, a row is asked for its least length, so only those that keep
  /// their length stay, if there are any.
  private func leaveOut(
    of shown: inout [Bool],
    _ shares: [StackShare],
    ideals: [Int],
    _ fractions: [FrameFractions.Axis],
    offered: Int,
    cross: Offer,
    _ subviews: Subviews
  ) {
    let present = subviews.indices.filter { shown[$0] }
    let natural = present.reduce(gap * max(present.count - 1, 0)) { $0 + ideals[$1] }
    guard offered > 0, present.count > 1, natural > offered else {
      return
    }
    /// The columns the child takes when it gives way as far as it can.
    func least(_ index: Int) -> Int {
      guard shares[index].shrinks, !subviews[index]._isSpace else {
        return ideals[index]
      }
      return mainOf(subviews[index].sizeThatFits(sized(main: 1, cross: cross)))
    }
    let leasts = present.map(least)
    if offered == 1,
      zip(present, leasts).contains(where: { $1 > 1 && !subviews[$0]._isSpace })
    {
      for (index, length) in zip(present, leasts)
      where length <= 1 || subviews[index]._isSpace {
        shown[index] = false
      }
      return
    }
    var whole = 0
    var end = present.count
    var last = 0
    for (position, length) in leasts.enumerated()
    where length > 1 && !subviews[present[position]]._isSpace {
      whole += length + (whole > 0 ? gap : 0)
      guard whole <= offered else {
        end = last
        break
      }
      last = position + 1
    }
    var taken = leasts[..<end].reduce(gap * max(end - 1, 0), +)
    guard taken > offered else {
      return
    }
    /// Whether the child holds no words, so it says nothing in one cell.
    func isWordless(_ index: Int) -> Bool {
      subviews[index]._isSpace
        || mainOf(subviews[index].sizeThatFits(sized(main: 0, cross: nil))) == 0
          && mainOf(subviews[index].sizeThatFits(sized(main: offered, cross: cross)))
            > ideals[index]
    }
    let yielding = (0..<end).filter {
      (leasts[$0] <= 1 || subviews[present[$0]]._isSpace)
        && !fractions[present[$0]].isFraction
    }.sorted {
      let (first, second) = (present[$0], present[$1])
      return (isWordless(first) ? 0 : 1, subviews[first].priority, -first)
        < (isWordless(second) ? 0 : 1, subviews[second].priority, -second)
    }
    for position in yielding where taken > offered {
      shown[present[position]] = false
      taken -= leasts[position] + gap
    }
  }

  /// The children's allocations on one line `offered` long, the line, and the stack's
  /// extent: the children grow into the room there is, or shrink to the length
  /// offered.
  ///
  /// A column whose children grow or are justified fills the height it is `given`, as a row
  /// fills the width it is offered. Any other column fills one a stack or a pane gives it,
  /// and is as tall as its children in a frame, which aligns it.
  private func line(
    _ children: Children,
    offered: Int?,
    base: Int?,
    given: GivenHeight?,
    cross: Offer,
    _ subviews: Subviews
  ) -> (allocations: [Int], bases: [Int?], lines: [Line], extent: Int) {
    let shown = children.shown
    let shownCount = shown.count { $0 }
    let gaps = gap * max(shownCount - 1, 0)
    let hasGrowth = subviews.indices.contains {
      shown[$0] && children.shares[$0].grow > 0
    }
    // Offered fewer rows than it is given, a column keeps to those there are.
    let filled: Int? = given.flatMap { given in
      guard given.giver != .frame || hasGrowth || justification != nil else {
        return nil
      }
      return offered.map { $0 > 0 ? min(given.rows, $0) : given.rows } ?? given.rows
    }
    let room = filled ?? offered
    // A child starts from its own size, or from its `basis` fraction of the length the
    // stack has to share, and no less than its least size.
    var allocations = subviews.indices.map { index -> Int in
      guard shown[index] else {
        return 0
      }
      if let length = room,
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
    let isGiven = axis == .horizontal || filled != nil
    let grows = isGiven && hasGrowth
    let space = (offered ?? room).map { max($0 - gaps, 0) }
    // What a fraction in each child is of: the stack's length in a child at its own length,
    // and the length a child is given or offered in one that takes a share.
    var bases = Array(repeating: base, count: subviews.count)
    if grows, let room, used <= max(room - gaps, 0) {
      grow(&allocations, in: subviews.indices, by: room - gaps - used, children.shares)
    } else if let space, !grows || used > space {
      (allocations, bases) = offers(
        children, starts: allocations, to: space, length: offered, base: base,
        cross: cross, grows: grows, subviews)
    }
    for index in subviews.indices {
      let grows = grows && allocations[index] != children.ideals[index]
      if takesShare(children.shares[index], grows: grows) {
        bases[index] = allocations[index]
      }
    }
    let total = allocations.reduce(0, +) + gaps
    let fills = filled != nil || axis == .horizontal && (justification != nil || grows)
    let extent = fills ? max(total, room ?? total) : total
    return (allocations, bases, [Line(indices: subviews.indices, used: total)], extent)
  }

  /// Whether a child is given a length the stack decides: its `basis` fraction, or its part
  /// of the room when it `grows` to another length than its own.
  private func takesShare(_ share: StackShare, grows: Bool) -> Bool {
    if case .fraction = share.basis {
      return true
    }
    return grows && share.grow > 0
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
    base: Int?,
    cross: Offer,
    grows: Bool,
    _ subviews: Subviews
  ) -> (allocations: [Int], bases: [Int?]) {
    /// What the child takes of `cells`, a fraction in it being of `length` unless its own
    /// bound is one.
    func measuredMain(of index: Int, offered cells: Int, base length: Int?) -> Int {
      mainOf(
        subviews[index].sizeThatFits(
          proposed(
            main: offer(
              cells, ideal: children.ideals[index], fraction: children.fractions[index],
              base: length, stackBase: base),
            cross: cross, to: subviews[index], shares: grows)))
    }

    func least(_ index: Int) -> Int {
      leastLength(of: index, children, offered: length, cross: cross, subviews)
    }

    // A spacer starts from its least length, and a child whose `frame` bound is a fraction
    // from no less than its own.
    var naturals = subviews.indices.map { index -> Int in
      if subviews[index]._isSpacer {
        return least(index)
      }
      return children.fractions[index].least == nil
        ? starts[index] : max(starts[index], least(index))
    }
    let fills = subviews.indices.map { index in
      !grows && children.shown[index] && children.shares[index].shrinks
        && !hasBasis(index) && !children.fractions[index].isFraction
        && subviews[index][_FilledAxesKey.self]
          .contains(axis == .horizontal ? .width : .height)
    }
    // One child that fills takes what the others leave; only several have to share.
    let sharesEqually = fills.count(where: \.self) > 1
    if axis == .horizontal, sharesEqually {
      naturals = fillingStarts(
        naturals, fills, within: available, cross: cross, subviews)
    }
    let surplus = available - naturals.reduce(0, +)
    let floors: [Int] =
      surplus >= 0
      ? naturals
      : self.floors(
        of: keepingLabels(
          of: yieldingFractions(
            of: subviews.indices.map { index -> Int in
              children.shares[index].shrinks && !subviews[index]._isSpacer
                ? min(least(index), naturals[index]) : naturals[index]
            },
            naturals: naturals, children, within: available, cross: cross, subviews),
          naturals: naturals, children, within: available, cross: cross, subviews),
        children, within: available, length: length, cross: cross, subviews)
    let rigid = subviews.indices.map { index in
      guard children.shown[index] else {
        return true
      }
      guard surplus > 0 else {
        return surplus == 0 || naturals[index] == floors[index]
      }
      // A child that holds a view that fills takes room, even one that cannot get shorter.
      guard !subviews[index]._isSpacer, !fills[index] else {
        return false
      }
      // A child that does not shrink keeps its own length, neither less nor more. So does a
      // child of a column that cannot get shorter: a row with a divider in it would
      // otherwise take every spare row.
      return children.fractions[index].isFraction || hasBasis(index)
        || !children.shares[index].shrinks
        || (axis == .vertical && least(index) >= naturals[index])
        || measuredMain(of: index, offered: available, base: available) <= naturals[index]
    }
    var bases = Array(repeating: base, count: subviews.count)
    if surplus >= 0, rigid.allSatisfy(\.self) {
      return (naturals, bases)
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
      bases[index] = offer
      var measured = measuredMain(of: index, offered: offer, base: offer)
      // Offered its own length, a child keeps it, though a fraction of that length comes to
      // less than one of the stack.
      if measured < children.ideals[index], offer >= children.ideals[index] {
        bases[index] = base
        measured = measuredMain(of: index, offered: offer, base: base)
      }
      return max(floors[index], measured, 0)
    }

    /// Whether the child of a row takes more than its own length when there is more, and
    /// needs none. It is asked at any height, as a text on one row needs no width either.
    func fillsWithoutWords(_ index: Int) -> Bool {
      axis == .horizontal && !subviews[index]._isSpacer && least(index) == 0
        && measuredMain(of: index, offered: available, base: available) > naturals[index]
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
        } else if surplus >= 0, sharesEqually, fills[index] {
          // The longest first, so those that need more than an equal share take it before
          // the others share what is left.
          flexible.append((index, Int.max / 2 - naturals[index]))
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
      // Wrapped text is narrower than its offer; the children that grow take what it leaves,
      // or else the spacers, so what follows them stays at the edge.
      let takers = subviews.indices.map { index -> Double in
        guard children.shown[index] else {
          return 0.0
        }
        return grows
          ? max(children.shares[index].grow, 0) : subviews[index]._isSpacer ? 1 : 0
      }
      for (index, share) in Self.division(of: remaining, by: takers).enumerated() {
        allocations[index] += share
      }
    }
    return (allocations, bases)
  }

  /// `naturals` of a row with each child that is `filling` starting from its longest word, so
  /// they share the columns the others leave equally, however long their texts are.
  ///
  /// Where the others leave them no room for their words, the row is squeezed, and they give
  /// way as children that are all as long as the longest of them.
  private func fillingStarts(
    _ naturals: [Int],
    _ filling: [Bool],
    within available: Int,
    cross: Offer,
    _ subviews: Subviews
  ) -> [Int] {
    var starts = naturals
    var longest = 0
    // Asked at any height in a row of one line, where a text answers with no width.
    let height = cross.length == 1 ? nil : cross
    for index in subviews.indices where filling[index] {
      let least = mainOf(subviews[index].sizeThatFits(sized(main: 0, cross: height)))
      starts[index] = min(least, naturals[index])
      longest = max(longest, naturals[index])
    }
    guard starts.reduce(0, +) > available else {
      return starts
    }
    return subviews.indices.map { filling[$0] ? longest : naturals[$0] }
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
    base: Int?,
    _ subviews: Subviews
  ) -> (allocations: [Int], bases: [Int?], lines: [Line], extent: Int) {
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
    let bases = subviews.indices.map { index in
      let grows = allocations[index] != children.ideals[index]
      return offered != nil && takesShare(children.shares[index], grows: grows)
        ? allocations[index] : base
    }
    // A fraction of the row is a length only once the row has its own.
    let fills = justification != nil || grows || fractionalBasis
    guard let offered, offered > 0, fills else {
      return (allocations, bases, lines, longest)
    }
    return (allocations, bases, lines, max(longest, offered))
  }

  /// `leasts` with each least bound that is a fraction of the stack cut to what the other
  /// children leave of `available` cells: the whole length of those of a higher priority,
  /// and of those of its own that have no such bound; the least length of the rest.
  ///
  /// A view asked to be at least as long as the stack fills what its siblings leave, where
  /// holding it to the stack's length would push them out of sight.
  private func yieldingFractions(
    of leasts: [Int],
    naturals: [Int],
    _ children: Children,
    within available: Int,
    cross: Offer,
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
        let keepsLength =
          subviews[other].priority == subviews[index].priority
          ? children.fractions[other].least == nil
          : subviews[other].priority > subviews[index].priority
        return total + (keepsLength ? naturals[other] : leasts[other])
      }
      let content = mainOf(subviews[index].sizeThatFits(sized(main: 0, cross: cross)))
      return min(leasts[index], max(content, available - others))
    }
  }

  /// `leasts` with the whole length of each child of a row that is cut where a text would
  /// break, such as a badge, when a sibling of a lower `layoutPriority` can make the room:
  /// its words break before the badge's label is cut.
  ///
  /// The child keeps as much of its length as fits beside the whole length of those of a
  /// higher priority, the least length of those of its own, and what those of a lower one
  /// take of one cell.
  private func keepingLabels(
    of leasts: [Int],
    naturals: [Int],
    _ children: Children,
    within available: Int,
    cross: Offer,
    _ subviews: Subviews
  ) -> [Int] {
    guard axis == .horizontal else {
      return leasts
    }
    return subviews.indices.map { index in
      let priority = subviews[index].priority
      guard children.shown[index], children.shares[index].shrinks,
        !subviews[index]._isSpacer, leasts[index] < naturals[index],
        subviews.contains(where: { $0.priority < priority && !$0._isSpacer }),
        subviews[index].sizeThatFits(sized(main: 1, cross: nil))
          == TerminalSize(columns: 1, rows: 1)
      else {
        return leasts[index]
      }
      let others = subviews.indices.reduce(0) { total, other in
        guard other != index else {
          return total
        }
        if subviews[other].priority > priority {
          return total + naturals[other]
        }
        guard subviews[other].priority < priority, leasts[other] > 1,
          children.shares[other].shrinks, !subviews[other]._isSpacer
        else {
          return total + leasts[other]
        }
        let cut = mainOf(subviews[other].sizeThatFits(sized(main: 1, cross: cross)))
        return total + min(cut, leasts[other])
      }
      let room = available - others
      guard room > leasts[index], room < naturals[index] else {
        return max(leasts[index], min(naturals[index], room))
      }
      // A text cut after a word leaves the rest of the room to its siblings.
      return max(
        leasts[index],
        min(mainOf(subviews[index].sizeThatFits(sized(main: room, cross: cross))), room))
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
    cross: Offer,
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
  ///
  /// A child of a row that answers with none and does not fill, such as a text of one line,
  /// holds something that can be cut but not left out, so its least is what it takes of one
  /// cell. A child that fills, such as a bar, may go, and so may one of a lower
  /// `layoutPriority` than another.
  ///
  /// A child of a lower `layoutPriority` than another that stays one row tall when it is
  /// cut, such as a badge, keeps no more than it takes of one cell, and may go as a text
  /// of one line may.
  private func leastLength(
    of index: Int,
    _ children: Children,
    offered: Int?,
    cross: Offer,
    _ subviews: Subviews
  ) -> Int {
    guard children.shown[index] else {
      return 0
    }
    var least = mainOf(subviews[index].sizeThatFits(sized(main: 0, cross: cross)))
    let ideal = children.ideals[index]
    if axis == .horizontal, least == 0, ideal > 0, offered == 0 || subviews.count > 1,
      !subviews[index]._isSpacer, !children.fractions[index].isFraction,
      subviews.allSatisfy({ $0.priority <= subviews[index].priority }),
      mainOf(subviews[index].sizeThatFits(sized(main: ideal + 1, cross: cross))) <= ideal
    {
      least = mainOf(subviews[index].sizeThatFits(sized(main: 1, cross: cross)))
    }
    if axis == .horizontal, least > 0, ideal > 1, children.shares[index].shrinks,
      subviews.contains(where: { $0.priority > subviews[index].priority })
    {
      let cut = subviews[index].sizeThatFits(sized(main: 1, cross: cross))
      if cut.rows == 1 {
        least = cut.columns > 1 ? min(least, cut.columns) : 0
      }
    }
    guard let fraction = children.fractions[index].least, let offered else {
      return least
    }
    // Its own length has the least bound in it, less where its greatest is below that.
    return max(least, min(FractionLength.cells(fraction, of: offered), ideal))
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

  /// What a child is offered along the axis when it is given `cells`, a fraction in it being
  /// of `base` unless its own bound is one.
  ///
  /// Its own bound is a fraction of the stack. When the stack cuts the child, what is in it
  /// has the cells it is cut to and no more, so the base is the length its greatest fraction
  /// comes to those cells in. A child longer than its bound fills the length it was given.
  private func offer(
    _ cells: Int, ideal: Int, fraction: FrameFractions.Axis, base: Int?, stackBase: Int?
  ) -> Offer {
    guard fraction.isFraction, cells <= ideal else {
      return Offer(cells, base: base)
    }
    guard cells < ideal else {
      return Offer(cells, base: stackBase)
    }
    return Offer(
      cells,
      base: fraction.greatest.map { FractionLength.length(of: $0, comingTo: cells) }
        ?? cells)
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

  private func mainOffer(of proposal: ProposedSize) -> Offer {
    let base = proposal.fractionBase
    return Offer(mainOf(proposal), base: axis == .horizontal ? base.width : base.height)
  }

  private func crossOffer(of proposal: ProposedSize) -> Offer {
    let base = proposal.fractionBase
    return Offer(crossOf(proposal), base: axis == .horizontal ? base.height : base.width)
  }

  /// What a stack on one line, placed in `bounds`, offers each child across the axis: what
  /// it was offered, or its own extent when it stretches them. A stretching row measures its
  /// children at no height, so its own is also what a fraction in them is of.
  private func crossOffer(in bounds: Rect, of proposal: ProposedSize) -> Offer {
    guard stretches else {
      return crossOffer(of: proposal)
    }
    let own = crossOf(bounds.size)
    return axis == .horizontal
      ? Offer(own) : Offer(own, base: crossOffer(of: proposal).base)
  }

  private func mainOf(_ size: TerminalSize) -> Int {
    axis == .horizontal ? size.columns : size.rows
  }

  private func crossOf(_ size: TerminalSize) -> Int {
    axis == .horizontal ? size.rows : size.columns
  }

  /// What `child` is offered: `main` along the stack and `cross` across it. A child that
  /// grows is given its height by a column that `shares` one, as a column only offered a
  /// height does not. Once the column has settled the child's height, it gives it that.
  private func proposed(
    main: Offer, cross: Offer, to child: Subviews.Element, shares: Bool = true
  ) -> ProposedSize {
    var proposal = sized(main: main, cross: cross)
    if shares, axis == .vertical, let main = main.length,
      child[StackShare.self].grow > 0
    {
      proposal.givenHeight = GivenHeight(rows: main, by: .stack)
    }
    return proposal
  }

  private func sized(main: Offer, cross: Offer) -> ProposedSize {
    axis == .horizontal
      ? ProposedSize(
        width: main.length, height: cross.length,
        base: FractionBase(width: main.base, height: cross.base))
      : ProposedSize(
        width: cross.length, height: main.length,
        base: FractionBase(width: cross.base, height: main.base))
  }

  private func sized(main: Int, cross: Offer) -> ProposedSize {
    sized(main: Offer(main), cross: cross)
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
