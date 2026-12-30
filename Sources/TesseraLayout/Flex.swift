import TesseraCore
import TesseraTerminalCore

/// A main-axis sizing rule consumed by ``Flex`` and custom layouts.
public enum FlexConstraint: Equatable, LayoutValueKey, Sendable {
  /// The child's own size, plus a share of the leftover cells in proportion to this weight.
  /// When space runs out, these children shrink first, to nothing if they must.
  case fill(Int)
  /// Exactly this many cells.
  case length(Int)
  /// The child's own size, up to this many cells.
  case max(Int)
  /// The child's own size, but at least this many cells, plus a share of the leftover.
  case min(Int)
  /// This percentage, from 0 to 100, of the cells left after the spacing, rounded down.
  case percentage(Int)
  /// This fraction, a numerator over a denominator, of the cells left after the spacing,
  /// rounded down.
  case ratio(Int, Int)

  public static let defaultValue: Self? = nil

  package func validate() {
    switch self {
    case .fill(let weight):
      precondition(weight >= 0, "Flex fill weight must be nonnegative.")
    case .length(let extent), .max(let extent), .min(let extent):
      precondition(extent >= 0, "Flex extent must be nonnegative.")
    case .percentage(let percentage):
      precondition(
        (0...100).contains(percentage),
        "Flex percentage must be between zero and one hundred."
      )
    case .ratio(let numerator, let denominator):
      precondition(numerator >= 0, "Flex ratio numerator must be nonnegative.")
      precondition(denominator > 0, "Flex ratio denominator must be positive.")
    }
  }

  /// The cells a `percentage` or `ratio` takes of `available`; nil for the other
  /// constraints, whose extent does not depend on the proposal.
  fileprivate func relativeExtent(of available: Int) -> Int? {
    switch self {
    case .percentage(let percentage):
      _saturatingMultiplyDivide(available, percentage, 100)
    case .ratio(let numerator, let denominator):
      _saturatingMultiplyDivide(available, numerator, denominator)
    case .fill, .length, .max, .min:
      nil
    }
  }
}

extension FlexConstraint {
  /// The constraint as the described tree carries it.
  var describedConstraint: DescribedLayout.Constraint {
    switch self {
    case .fill(let weight):
      .fill(weight)
    case .length(let extent):
      .length(extent)
    case .max(let extent):
      .max(extent)
    case .min(let extent):
      .min(extent)
    case .percentage(let percentage):
      .percentage(percentage)
    case .ratio(let numerator, let denominator):
      .ratio(numerator, denominator)
    }
  }
}

extension View {
  /// Supplies an explicit main-axis constraint to the nearest enclosing layout.
  public func flex(_ constraint: FlexConstraint) -> some View {
    constraint.validate()
    return layoutValue(key: FlexConstraint.self, value: constraint)
  }
}

/// Where a ``Flex`` places a child smaller than its line's cross extent, relative to the
/// axis.
///
/// For a horizontal `Flex` the cross axis is vertical, so `.start` is the top edge; for a
/// vertical `Flex` it is the leading edge.
public enum FlexAlignment: Equatable, Sendable {
  /// Half the slack before the child, rounded down.
  case center
  /// The cross axis's trailing or bottom edge.
  case end
  /// The cross axis's leading or top edge.
  case start

  fileprivate func offset(slack: Int) -> Int {
    switch self {
    case .start:
      0
    case .center:
      slack / 2
    case .end:
      slack
    }
  }
}

/// Whether a ``Flex`` keeps its children on one line or continues them on more lines.
public enum FlexWrap: Equatable, Sendable {
  /// One line: children that do not fit are compressed, and what still does not fit is
  /// clipped.
  case noWrap
  /// A child that would pass the end of the main axis starts a new line, and each line is
  /// resolved on its own; `lineSpacing` cells separate adjacent lines on the cross axis.
  /// A child without a ``FlexConstraint`` keeps its ideal extent rather than taking
  /// surplus.
  case wrap(lineSpacing: Int)

  /// Wraps with no cells between lines.
  public static let wrap = Self.wrap(lineSpacing: 0)

  fileprivate var lineSpacing: Int {
    switch self {
    case .noWrap:
      0
    case .wrap(let lineSpacing):
      lineSpacing
    }
  }
}

package enum _FlexCompression {
  case fill
  case fixed
  case minimum
}

package struct _FlexResolverItem {
  package var allocation: Int
  package let compression: _FlexCompression
  package let floor: Int
  package let growthCap: Int?
  package let growthWeight: Int
  package let priority: Int

  package static func constraint(
    _ constraint: FlexConstraint?,
    available: Int?,
    measuredIdeal: Int,
    measuredMinimum: Int,
    priority: Int
  ) -> Self {
    let ideal = Swift.max(measuredIdeal, 0)
    let minimum = Swift.max(measuredMinimum, 0)

    guard let constraint else {
      return Self(
        allocation: Swift.max(ideal, minimum),
        compression: .minimum,
        floor: minimum,
        growthCap: nil,
        growthWeight: 1,
        priority: priority
      )
    }

    constraint.validate()
    switch constraint {
    case .length(let extent):
      return fixed(extent, priority: priority)
    case .percentage, .ratio:
      let resolved = available.flatMap { constraint.relativeExtent(of: $0) } ?? ideal
      return fixed(resolved, priority: priority)
    case .max(let extent):
      return fixed(Swift.min(ideal, extent), priority: priority)
    case .min(let extent):
      let floor = Swift.max(minimum, extent)
      return Self(
        allocation: Swift.max(ideal, floor),
        compression: .minimum,
        floor: floor,
        growthCap: nil,
        growthWeight: 1,
        priority: priority
      )
    case .fill(let weight):
      return Self(
        allocation: weight == 0 ? 0 : ideal,
        compression: .fill,
        floor: 0,
        growthCap: nil,
        growthWeight: weight,
        priority: priority
      )
    }
  }

  package static func fixed(_ extent: Int, priority: Int = 0) -> Self {
    let extent = Swift.max(extent, 0)
    return Self(
      allocation: extent,
      compression: .fixed,
      floor: extent,
      growthCap: extent,
      growthWeight: 0,
      priority: priority
    )
  }

  package static func range(
    minimum: Int,
    ideal: Int,
    maximum: Int?,
    priority: Int
  ) -> Self {
    precondition(minimum >= 0, "Flex range minimum must be nonnegative.")
    precondition(ideal >= minimum, "Flex range ideal must not be below its minimum.")
    if let maximum {
      precondition(maximum >= ideal, "Flex range maximum must not be below its ideal.")
    }
    return Self(
      allocation: ideal,
      compression: .minimum,
      floor: minimum,
      growthCap: maximum,
      growthWeight: 1,
      priority: priority
    )
  }

  /// The same item with no extent past `extent`, so a child alone on a wrapped line is
  /// proposed at most the line's width.
  fileprivate func clamped(to extent: Int) -> Self {
    Self(
      allocation: Swift.min(allocation, extent),
      compression: compression,
      floor: Swift.min(floor, extent),
      growthCap: growthCap.map { Swift.min($0, extent) },
      growthWeight: growthWeight,
      priority: priority
    )
  }
}

package struct _FlexResolution {
  package let allocations: [Int]
  package let total: Int
}

package enum _FlexResolver {
  package static func resolve(
    available: Int?,
    spacing: Int,
    items sourceItems: [_FlexResolverItem]
  ) -> _FlexResolution {
    precondition(spacing >= 0, "Flex spacing must be nonnegative.")
    guard sourceItems.isEmpty == false else {
      return _FlexResolution(allocations: [], total: 0)
    }

    var items = sourceItems
    var allocations = items.map { Swift.max($0.allocation, 0) }
    let spacingTotal = _saturatingMultiply(spacing, items.count - 1)

    if let available {
      let childAvailable = Swift.max(available, 0)
      let initial = _saturatingSum(allocations)
      if initial < childAvailable {
        var remainder = childAvailable - initial
        let priorities = Set(items.map(\.priority)).sorted(by: >)
        for priority in priorities where remainder > 0 {
          grow(
            indices: items.indices.filter { items[$0].priority == priority },
            items: &items,
            allocations: &allocations,
            remainder: &remainder
          )
        }
      } else if initial > childAvailable {
        var deficit = initial - childAvailable
        compress(
          phase: .fill,
          items: items,
          allocations: &allocations,
          deficit: &deficit
        )
        compress(
          phase: .minimum,
          items: items,
          allocations: &allocations,
          deficit: &deficit
        )
      }
    }

    return _FlexResolution(
      allocations: allocations,
      total: _saturatingAdd(_saturatingSum(allocations), spacingTotal)
    )
  }

  private static func grow(
    indices: [Int],
    items: inout [_FlexResolverItem],
    allocations: inout [Int],
    remainder: inout Int
  ) {
    while remainder > 0 {
      let eligible = indices.filter { index in
        guard items[index].growthWeight > 0 else {
          return false
        }
        return items[index].growthCap.map { allocations[index] < $0 } ?? true
      }
      guard eligible.isEmpty == false else {
        return
      }

      let totalWeight = _saturatingSum(eligible.map { items[$0].growthWeight })
      guard totalWeight > 0 else {
        return
      }
      let passRemainder = remainder
      var changed = false

      for index in eligible where remainder > 0 {
        let room = items[index].growthCap.map { $0 - allocations[index] } ?? Int.max
        let share = _saturatingMultiplyDivide(
          passRemainder,
          items[index].growthWeight,
          totalWeight
        )
        let increase = Swift.min(share, room, remainder)
        guard increase > 0 else { continue }
        allocations[index] = _saturatingAdd(allocations[index], increase)
        remainder -= increase
        changed = true
      }

      for index in eligible where remainder > 0 {
        let room = items[index].growthCap.map { $0 - allocations[index] } ?? Int.max
        guard room > 0 else {
          continue
        }
        allocations[index] += 1
        remainder -= 1
        changed = true
      }

      guard changed else {
        return
      }
    }
  }

  private static func compress(
    phase: _FlexCompression,
    items: [_FlexResolverItem],
    allocations: inout [Int],
    deficit: inout Int
  ) {
    let priorities = Set(items.map(\.priority)).sorted()
    for priority in priorities where deficit > 0 {
      let tier = items.indices.filter {
        items[$0].compression == phase
          && items[$0].priority == priority
          && allocations[$0] > items[$0].floor
      }
      switch phase {
      case .fill:
        shareByWeight(
          indices: tier,
          items: items,
          allocations: &allocations,
          deficit: &deficit
        )
      case .fixed, .minimum:
        shrink(
          indices: tier,
          items: items,
          allocations: &allocations,
          deficit: &deficit
        )
      }
    }
  }

  /// Shrinks one tier of `fill` items by handing the cells they keep back out by weight,
  /// so a heavier fill never ends with fewer cells than a lighter one unless its own
  /// ideal caps it. An item whose share would reach its current allocation keeps that
  /// allocation and leaves the rest to the others; leftover single cells go to the
  /// earliest items. A fill item's floor is zero, so shares count from zero.
  private static func shareByWeight(
    indices: [Int],
    items: [_FlexResolverItem],
    allocations: inout [Int],
    deficit: inout Int
  ) {
    let held = _saturatingSum(indices.map { allocations[$0] })
    let decrease = Swift.min(deficit, held)
    guard decrease > 0 else {
      return
    }
    deficit -= decrease
    var budget = held - decrease
    var open = indices
    while true {
      let totalWeight = _saturatingSum(open.map { items[$0].growthWeight })
      let capped = open.filter { index in
        _saturatingMultiplyDivide(budget, items[index].growthWeight, totalWeight)
          >= allocations[index]
      }
      guard capped.isEmpty == false else {
        break
      }
      budget -= _saturatingSum(capped.map { allocations[$0] })
      open.removeAll { capped.contains($0) }
    }

    let totalWeight = _saturatingSum(open.map { items[$0].growthWeight })
    let shares = open.map { index in
      _saturatingMultiplyDivide(budget, items[index].growthWeight, totalWeight)
    }
    var leftover = budget - _saturatingSum(shares)
    for (index, share) in zip(open, shares) {
      allocations[index] = share + (leftover > 0 ? 1 : 0)
      leftover -= 1
    }
  }

  private static func shrink(
    indices: [Int],
    items: [_FlexResolverItem],
    allocations: inout [Int],
    deficit: inout Int
  ) {
    while deficit > 0 {
      let eligible = indices.filter { allocations[$0] > items[$0].floor }
      guard eligible.isEmpty == false else {
        return
      }

      let totalWeight = _saturatingSum(
        eligible.map { Swift.max(items[$0].growthWeight, 1) })
      let passDeficit = deficit
      var changed = false

      for index in eligible.reversed() where deficit > 0 {
        let removable = allocations[index] - items[index].floor
        let share = _saturatingMultiplyDivide(
          passDeficit,
          Swift.max(items[index].growthWeight, 1),
          totalWeight
        )
        let decrease = Swift.min(share, removable, deficit)
        guard decrease > 0 else { continue }
        allocations[index] -= decrease
        deficit -= decrease
        changed = true
      }

      for index in eligible.reversed() where deficit > 0 {
        guard allocations[index] > items[index].floor else {
          continue
        }
        allocations[index] -= 1
        deficit -= 1
        changed = true
      }

      guard changed else {
        return
      }
    }
  }
}

/// One line of a ``Flex``: the children on it, the cells each was given, and the line's
/// cross extent, which is its deepest child's.
private struct _FlexLine {
  let allocations: [Int]
  let cross: Int
  let indices: Range<Int>
}

private struct _FlexDistribution {
  let crossSizes: [Int]
  let lines: [_FlexLine]
  let size: TerminalSize
}

private struct _FlexLayout: Equatable, Layout {
  let alignment: FlexAlignment
  let axis: Axis
  let spacing: Int
  let wrap: FlexWrap

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    distribution(proposal, subviews: subviews).size
  }

  func placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: Subviews
  ) {
    let result = distribution(proposal, subviews: subviews)
    var lineOrigin = cross(of: bounds.origin)

    for line in result.lines {
      // One unwrapped line spans the bounds; a wrapped line is as deep as its deepest
      // child.
      let lineCross = wrap == .noWrap ? cross(of: bounds.size) : line.cross
      var mainOrigin = main(of: bounds.origin)
      for (index, allocation) in zip(line.indices, line.allocations) {
        let slack = Swift.max(lineCross - result.crossSizes[index], 0)
        let origin = position(
          main: mainOrigin,
          cross: _saturatingOffset(lineOrigin, alignment.offset(slack: slack))
        )
        let childProposal = proposedSize(main: allocation, cross: proposalCross(proposal))
        let segment = Rect(
          origin: position(main: mainOrigin, cross: lineOrigin),
          size: size(main: allocation, cross: lineCross)
        )
        subviews[index].place(at: origin, proposal: childProposal, clip: segment)
        mainOrigin = _saturatingOffset(mainOrigin, allocation)
        mainOrigin = _saturatingOffset(mainOrigin, spacing)
      }
      lineOrigin = _saturatingOffset(lineOrigin, line.cross)
      lineOrigin = _saturatingOffset(lineOrigin, wrap.lineSpacing)
    }
  }

  private func distribution(
    _ proposal: ProposedSize,
    subviews: Subviews
  ) -> _FlexDistribution {
    guard subviews.isEmpty == false else {
      return _FlexDistribution(
        crossSizes: [],
        lines: [],
        size: TerminalSize(columns: 0, rows: 0)
      )
    }

    let crossProposal = proposalCross(proposal)
    let idealProposal = proposedSize(main: nil, cross: crossProposal)
    let minimumProposal = proposedSize(main: 0, cross: crossProposal)
    let ideals = subviews.map { measurement($0.sizeThatFits(idealProposal)).main }
    let minimums = subviews.map { measurement($0.sizeThatFits(minimumProposal)).main }
    let width = proposalMain(proposal)

    func item(_ index: Int, _ constraint: FlexConstraint?, available: Int?)
      -> _FlexResolverItem
    {
      // A wrapped line takes surplus only for children that ask for it: an unannotated
      // child keeps its ideal, as a word in running text does.
      if constraint == nil, wrap != .noWrap {
        return .fixed(Swift.max(ideals[index], minimums[index]))
      }
      return .constraint(
        constraint,
        available: available,
        measuredIdeal: ideals[index],
        measuredMinimum: minimums[index],
        priority: subviews[index].priority
      )
    }

    var crossSizes: [Int] = []
    crossSizes.reserveCapacity(subviews.count)
    var lines: [_FlexLine] = []
    var mainExtent = 0

    func solve(_ indices: Range<Int>, items: [_FlexResolverItem], available: Int?) {
      let resolution = _FlexResolver.resolve(
        available: available,
        spacing: spacing,
        items: items
      )
      var lineCross = 0
      for (index, allocation) in zip(indices, resolution.allocations) {
        let cross = measurement(
          subviews[index].sizeThatFits(
            proposedSize(main: allocation, cross: crossProposal)
          )
        ).cross
        crossSizes.append(cross)
        lineCross = Swift.max(lineCross, cross)
      }
      lines.append(
        _FlexLine(allocations: resolution.allocations, cross: lineCross, indices: indices)
      )
      mainExtent = Swift.max(mainExtent, resolution.total)
    }

    if wrap != .noWrap, let width {
      let limit = Swift.max(width, 0)
      let constraints = (0..<subviews.count).map { subviews[$0][FlexConstraint.self] }
      let items = constraints.indices.map { index in
        item(index, constraints[index], available: limit)
      }
      for indices in lineRanges(limit: limit, constraints: constraints, items: items) {
        let available = lineExtent(of: limit, count: indices.count)
        let lineItems = indices.map { index in
          let lineItem =
            constraints[index]?.relativeExtent(of: available) == nil
            ? items[index] : item(index, constraints[index], available: available)
          return lineItem.clamped(to: available)
        }
        solve(indices, items: lineItems, available: available)
      }
    } else {
      let available = width.map { lineExtent(of: $0, count: subviews.count) }
      let items = (0..<subviews.count).map { index in
        item(index, subviews[index][FlexConstraint.self], available: available)
      }
      solve(0..<subviews.count, items: items, available: available)
    }

    let crossExtent = _saturatingAdd(
      _saturatingSum(lines.map(\.cross)),
      _saturatingMultiply(wrap.lineSpacing, lines.count - 1)
    )
    return _FlexDistribution(
      crossSizes: crossSizes,
      lines: lines,
      size: size(main: mainExtent, cross: crossExtent)
    )
  }

  /// The cells a line of `count` children has for them once the spacing between them is
  /// taken out of `extent`.
  private func lineExtent(of extent: Int, count: Int) -> Int {
    Swift.max(extent - Swift.min(extent, _saturatingMultiply(spacing, count - 1)), 0)
  }

  /// The children of each wrapped line under a finite width. A child joins the current
  /// line when the line's initial allocations, its own included, fit the width less the
  /// line's spacing; otherwise it opens a new line, and a line always takes its first
  /// child. A `percentage` or `ratio` child is resolved against the extent the line would
  /// have with it, which is the extent the line is then solved against.
  private func lineRanges(
    limit: Int,
    constraints: [FlexConstraint?],
    items: [_FlexResolverItem]
  ) -> [Range<Int>] {
    struct Line {
      var count = 0
      var fixedTotal = 0
      var relatives: [Int] = []
    }
    return LineBreaking.ranges(
      count: items.count,
      empty: Line(),
      joins: { index, line in
        let count = line.count + 1
        let available = lineExtent(of: limit, count: count)
        var total = _saturatingAdd(
          line.fixedTotal,
          constraints[index]?.relativeExtent(of: available) ?? items[index].allocation
        )
        for relative in line.relatives {
          let extent = constraints[relative]?.relativeExtent(of: available)
          total = _saturatingAdd(total, extent ?? 0)
        }
        return _saturatingMultiply(spacing, count - 1) <= limit && total <= available
      },
      add: { index, line in
        line.count += 1
        if constraints[index]?.relativeExtent(of: 0) == nil {
          line.fixedTotal = _saturatingAdd(line.fixedTotal, items[index].allocation)
        } else {
          line.relatives.append(index)
        }
      })
  }

  private func proposalMain(_ proposal: ProposedSize) -> Int? {
    switch axis {
    case .horizontal:
      proposal.width
    case .vertical:
      proposal.height
    }
  }

  private func proposalCross(_ proposal: ProposedSize) -> Int? {
    switch axis {
    case .horizontal:
      proposal.height
    case .vertical:
      proposal.width
    }
  }

  private func proposedSize(main: Int?, cross: Int?) -> ProposedSize {
    switch axis {
    case .horizontal:
      ProposedSize(width: main, height: cross)
    case .vertical:
      ProposedSize(width: cross, height: main)
    }
  }

  private func measurement(_ size: TerminalSize) -> (main: Int, cross: Int) {
    switch axis {
    case .horizontal:
      (size.columns, size.rows)
    case .vertical:
      (size.rows, size.columns)
    }
  }

  private func main(of position: TerminalPosition) -> Int {
    switch axis {
    case .horizontal:
      position.column
    case .vertical:
      position.row
    }
  }

  private func cross(of position: TerminalPosition) -> Int {
    switch axis {
    case .horizontal:
      position.row
    case .vertical:
      position.column
    }
  }

  private func cross(of size: TerminalSize) -> Int {
    switch axis {
    case .horizontal:
      size.rows
    case .vertical:
      size.columns
    }
  }

  private func position(main: Int, cross: Int) -> TerminalPosition {
    switch axis {
    case .horizontal:
      TerminalPosition(column: main, row: cross)
    case .vertical:
      TerminalPosition(column: cross, row: main)
    }
  }

  private func size(main: Int, cross: Int) -> TerminalSize {
    switch axis {
    case .horizontal:
      TerminalSize(columns: main, rows: cross)
    case .vertical:
      TerminalSize(columns: cross, rows: main)
    }
  }
}

/// Arranges children on one axis using explicit integer-cell constraints.
public struct Flex<Content: View>: View, _LayoutView {
  public typealias Body = Never

  private let alignment: FlexAlignment
  private let axis: Axis
  private let content: Content
  private let spacing: Int
  private let wrap: FlexWrap

  private var layout: _FlexLayout {
    _FlexLayout(alignment: alignment, axis: axis, spacing: spacing, wrap: wrap)
  }

  /// Creates a layout whose children take explicit integer-cell constraints on `axis`.
  ///
  /// - Parameters:
  ///   - axis: The main axis the children are laid out on.
  ///   - spacing: Cells between adjacent children on one line.
  ///   - alignment: Where a child smaller than its line's cross extent sits on the cross
  ///     axis.
  ///   - wrap: Whether children that do not fit the main axis continue on a next line.
  ///   - content: The children, in source order.
  public init(
    _ axis: Axis,
    spacing: Int = 0,
    alignment: FlexAlignment = .start,
    wrap: FlexWrap = .noWrap,
    @ViewBuilder content: () -> Content
  ) {
    precondition(spacing >= 0, "Flex spacing must be nonnegative.")
    precondition(wrap.lineSpacing >= 0, "Flex line spacing must be nonnegative.")
    self.alignment = alignment
    self.axis = axis
    self.content = content()
    self.spacing = spacing
    self.wrap = wrap
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var environment = environment
    environment._stackAxis = axis
    _visitLayoutChildren(
      content,
      in: environment,
      environmentOverrides: environmentOverrides + [.named("stackAxis")],
      visit
    )
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    layout.sizeThatFits(proposal, subviews: Subviews(subviews))
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    layout.placeSubviews(in: bounds, proposal: proposal, subviews: Subviews(subviews))
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return layout == other.layout
  }
}

package func _saturatingAdd(_ lhs: Int, _ rhs: Int) -> Int {
  let (result, overflow) = lhs.addingReportingOverflow(rhs)
  return overflow ? Int.max : Swift.max(result, 0)
}

package func _saturatingOffset(_ origin: Int, _ delta: Int) -> Int {
  let (result, overflow) = origin.addingReportingOverflow(delta)
  return overflow ? Int.max : result
}

package func _saturatingMultiply(_ lhs: Int, _ rhs: Int) -> Int {
  guard lhs > 0, rhs > 0 else {
    return 0
  }
  let (result, overflow) = lhs.multipliedReportingOverflow(by: rhs)
  return overflow ? Int.max : result
}

package func _saturatingMultiplyDivide(
  _ lhs: Int,
  _ rhs: Int,
  _ denominator: Int
) -> Int {
  precondition(lhs >= 0 && rhs >= 0 && denominator > 0)
  guard lhs > 0, rhs > 0 else {
    return 0
  }
  let product = UInt(lhs).multipliedFullWidth(by: UInt(rhs))
  let divisor = UInt(denominator)
  guard product.high < divisor else {
    return Int.max
  }
  let quotient = divisor.dividingFullWidth(product).quotient
  return quotient > UInt(Int.max) ? Int.max : Int(quotient)
}

package func _saturatingSum<S: Sequence>(_ values: S) -> Int where S.Element == Int {
  values.reduce(0, _saturatingAdd)
}

extension Flex: DescribedView, _ArrangingView {
  /// A `row` when horizontal and a `col` when vertical, with its `spacing` in cells, its
  /// cross-axis `alignment` (`start`, `center`, or `end`), and whether it `wrap`s; a wrapping
  /// one adds its `lineSpacing` in cells. Each child's ``FlexConstraint`` is on the child's
  /// described node.
  package var viewDescription: ViewDescription {
    var props: [String: DescriptionValue] = [
      "alignment": .name(alignment.name),
      "spacing": .cells(spacing),
      "wrap": .bool(wrap != .noWrap),
    ]
    if case .wrap(let lineSpacing) = wrap {
      props["lineSpacing"] = .cells(lineSpacing)
    }
    return ViewDescription(role: axis == .horizontal ? "row" : "col", props: props)
  }
}

extension FlexAlignment {
  /// The alignment's case name.
  fileprivate var name: String {
    switch self {
    case .center:
      "center"
    case .end:
      "end"
    case .start:
      "start"
    }
  }
}
