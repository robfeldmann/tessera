import TesseraCore
import TesseraTerminalCore

private enum _LinearAxis {
  case horizontal
  case vertical
}

private struct _LinearMeasurement {
  let main: Int
  let cross: Int
}

private struct _LinearDistribution {
  let allocations: [Int]
  let crossSizes: [Int]
  let size: TerminalSize
}

private struct _LinearStackLayout: Equatable, Layout {
  let axis: _LinearAxis
  let horizontalAlignment: HorizontalAlignment
  let verticalAlignment: VerticalAlignment
  let spacing: Int

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    distribution(proposal, subviews: subviews).size
  }

  func placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: Subviews
  ) {
    let result = distribution(proposal, subviews: subviews)
    var mainOrigin = main(of: bounds.origin)
    let crossOrigin = cross(of: bounds.origin)
    let availableCross = cross(of: bounds.size)

    for index in subviews.indices {
      let childCross = result.crossSizes[index]
      let crossSlack = max(availableCross - childCross, 0)
      let childCrossOrigin = crossOrigin + alignmentOffset(for: crossSlack)
      let origin = position(main: mainOrigin, cross: childCrossOrigin)
      subviews[index].place(
        at: origin,
        proposal: proposedSize(
          main: result.allocations[index],
          cross: proposalCross(proposal)
        )
      )
      mainOrigin += result.allocations[index]
      if index != subviews.index(before: subviews.endIndex) {
        mainOrigin += spacing
      }
    }
  }

  private func distribution(
    _ proposal: ProposedSize,
    subviews: Subviews
  ) -> _LinearDistribution {
    guard subviews.isEmpty == false else {
      return _LinearDistribution(
        allocations: [],
        crossSizes: [],
        size: TerminalSize(columns: 0, rows: 0)
      )
    }

    let crossProposal = proposalCross(proposal)
    let idealProposal = proposedSize(main: nil, cross: crossProposal)
    let minimumProposal = proposedSize(main: 0, cross: crossProposal)
    let ideals = subviews.map { measurement($0.sizeThatFits(idealProposal)) }
    let minimums = subviews.map { measurement($0.sizeThatFits(minimumProposal)) }
    let spacingTotal = spacing * max(subviews.count - 1, 0)

    guard let proposedMain = proposalMain(proposal) else {
      let allocations = ideals.map(\.main)
      let crossSizes = ideals.map(\.cross)
      return result(
        allocations: allocations,
        crossSizes: crossSizes,
        spacingTotal: spacingTotal
      )
    }

    var allocations = Array(repeating: 0, count: subviews.count)
    let priorities = Set(subviews.map(\.priority)).sorted(by: >)

    func measuredMain(of index: Int, offered offer: Int) -> Int {
      measurement(
        subviews[index].sizeThatFits(proposedSize(main: offer, cross: crossProposal))
      ).main
    }

    // When the children's natural lengths (a spacer's is its minimum) fit, no child goes
    // below its own: each child's floor is its ideal, and a child that takes no more than
    // that when offered the whole surplus is rigid, so only spacers and children that fill
    // share the surplus. When they overflow, each child's floor is its minimum, and the
    // tiers squeeze the children by flexibility, offering spacers and children that fill
    // what they are offered last, so labels keep every cell there is first.
    let naturals = subviews.indices.map { index in
      subviews[index]._isSpacer
        ? minimums[index].main : max(ideals[index].main, minimums[index].main)
    }
    let surplus = proposedMain - spacingTotal - naturals.reduce(0, +)
    let floors = surplus >= 0 ? naturals : minimums.map(\.main)
    let rigid = subviews.indices.map { index in
      guard !subviews[index]._isSpacer else {
        return false
      }
      guard surplus > 0, ideals[index].main != minimums[index].main else {
        return surplus >= 0 || ideals[index].main == minimums[index].main
      }
      return measuredMain(of: index, offered: naturals[index] + surplus)
        <= naturals[index]
    }

    func allocation(of index: Int, offered offer: Int) -> Int {
      max(floors[index], measuredMain(of: index, offered: offer), 0)
    }

    var remaining = max(proposedMain - spacingTotal, 0)
    var lowerTierFloor = floors.reduce(0, +)

    for priority in priorities {
      let tier = subviews.indices.filter { subviews[$0].priority == priority }
      lowerTierFloor -= tier.reduce(0) { $0 + floors[$1] }
      // The tier leaves the lower tiers their floors.
      var space = remaining - lowerTierFloor
      var flexible: [(index: Int, flexibility: Int)] = []

      for index in tier {
        if subviews[index]._isSpacer {
          flexible.append((index, Int.max))
        } else if rigid[index] {
          allocations[index] = naturals[index]
          space -= allocations[index]
          remaining -= allocations[index]
        } else {
          flexible.append((index, ideals[index].main - minimums[index].main))
        }
      }

      // On overflow, spacers and children that take more than their ideal when offered
      // the whole room come last; otherwise least flexible first; ties in child order.
      let room = max(proposedMain - spacingTotal, 0)
      let last = flexible.map { child in
        guard surplus < 0, flexible.count > 1 else {
          return false
        }
        return subviews[child.index]._isSpacer
          || measuredMain(of: child.index, offered: room) > ideals[child.index].main
      }
      let order = flexible.indices.sorted {
        (last[$0] ? 1 : 0, flexible[$0].flexibility, flexible[$0].index)
          < (last[$1] ? 1 : 0, flexible[$1].flexibility, flexible[$1].index)
      }
      var unmeasuredFloor = flexible.reduce(0) { $0 + floors[$1.index] }
      var firstLeft = last.count { $0 == false }
      var lastLeft = flexible.count - firstLeft
      var filled: [Int] = []
      for position in order {
        let index = flexible[position].index
        unmeasuredFloor -= floors[index]
        // An offer leaves the tier's unmeasured children their floors.
        let left = firstLeft > 0 ? firstLeft : lastLeft
        let share = (max(space, 0) + left - 1) / left
        let offer = max(min(share, space - unmeasuredFloor), 0)
        allocations[index] = allocation(of: index, offered: offer)
        if allocations[index] >= offer {
          filled.append(index)
        }
        space -= allocations[index]
        remaining -= allocations[index]
        if firstLeft > 0 {
          firstLeft -= 1
        } else {
          lastLeft -= 1
        }
      }

      // What a child left unused goes again to the children that took their whole offer.
      while space > 0, filled.isEmpty == false {
        var filledLeft = filled.count
        var stillFilled: [Int] = []
        for index in filled where space > 0 {
          let offer = allocations[index] + (max(space, 0) + filledLeft - 1) / filledLeft
          let grown = max(allocation(of: index, offered: offer), allocations[index])
          if grown >= offer {
            stillFilled.append(index)
          }
          space -= grown - allocations[index]
          remaining -= grown - allocations[index]
          allocations[index] = grown
          filledLeft -= 1
        }
        filled = stillFilled
      }
    }

    let crossSizes = subviews.indices.map { index in
      measurement(
        subviews[index].sizeThatFits(
          proposedSize(main: allocations[index], cross: crossProposal)
        )
      ).cross
    }
    return result(
      allocations: allocations,
      crossSizes: crossSizes,
      spacingTotal: spacingTotal
    )
  }

  private func result(
    allocations: [Int],
    crossSizes: [Int],
    spacingTotal: Int
  ) -> _LinearDistribution {
    let main = allocations.reduce(0, +) + spacingTotal
    let cross = crossSizes.max() ?? 0
    let size: TerminalSize
    switch axis {
    case .horizontal:
      size = TerminalSize(columns: main, rows: cross)
    case .vertical:
      size = TerminalSize(columns: cross, rows: main)
    }
    return _LinearDistribution(
      allocations: allocations,
      crossSizes: crossSizes,
      size: size
    )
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

  private func measurement(_ size: TerminalSize) -> _LinearMeasurement {
    switch axis {
    case .horizontal:
      _LinearMeasurement(main: size.columns, cross: size.rows)
    case .vertical:
      _LinearMeasurement(main: size.rows, cross: size.columns)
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

  private func alignmentOffset(for slack: Int) -> Int {
    switch axis {
    case .horizontal:
      _alignmentOffset(slack: slack, alignment: verticalAlignment)
    case .vertical:
      _alignmentOffset(slack: slack, alignment: horizontalAlignment)
    }
  }
}

/// Arranges children from leading to trailing in source order.
public struct HStack<Content: View>: View, _LayoutView {
  public typealias Body = Never

  private let alignment: VerticalAlignment
  private let content: Content
  private let spacing: Int

  private var layout: _LinearStackLayout {
    _LinearStackLayout(
      axis: .horizontal,
      horizontalAlignment: .leading,
      verticalAlignment: alignment,
      spacing: spacing
    )
  }

  /// Creates a row of views.
  ///
  /// - Parameters:
  ///   - alignment: Where a child shorter than the row sits in it.
  ///   - spacing: The columns between neighboring children, which must not be negative.
  ///   - content: The children, from leading to trailing.
  public init(
    alignment: VerticalAlignment = .top,
    spacing: Int = 0,
    @ViewBuilder content: () -> Content
  ) {
    precondition(spacing >= 0, "HStack spacing must be nonnegative.")
    self.alignment = alignment
    self.content = content()
    self.spacing = spacing
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var environment = environment
    environment._stackAxis = .horizontal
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

/// Arranges children from top to bottom in source order.
public struct VStack<Content: View>: View, _LayoutView {
  public typealias Body = Never

  private let alignment: HorizontalAlignment
  private let content: Content
  private let spacing: Int

  private var layout: _LinearStackLayout {
    _LinearStackLayout(
      axis: .vertical,
      horizontalAlignment: alignment,
      verticalAlignment: .top,
      spacing: spacing
    )
  }

  /// Creates a column of views.
  ///
  /// - Parameters:
  ///   - alignment: Where a child narrower than the column sits in it.
  ///   - spacing: The rows between neighboring children, which must not be negative.
  ///   - content: The children, from top to bottom.
  public init(
    alignment: HorizontalAlignment = .leading,
    spacing: Int = 0,
    @ViewBuilder content: () -> Content
  ) {
    precondition(spacing >= 0, "VStack spacing must be nonnegative.")
    self.alignment = alignment
    self.content = content()
    self.spacing = spacing
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var environment = environment
    environment._stackAxis = .vertical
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

/// How a border, a layer, a pane of a split view, a slot of a box, or a scroll view lays
/// out the views it holds: one view in the whole region it is given, as if nothing stood
/// between them, and several stacked top to bottom, flush leading, without spacing.
///
/// It leaves the stack axis its content sees as it was, so a `Divider` under a `border` in
/// an `HStack` draws vertical, whether it is the one view or one of several. A scroll view
/// stacks downwards whichever way it scrolls, so it says itself that the axis is vertical.
package struct _StackedLayout: Equatable, Layout {
  private var stack: _LinearStackLayout {
    _LinearStackLayout(
      axis: .vertical,
      horizontalAlignment: .leading,
      verticalAlignment: .top,
      spacing: 0
    )
  }

  package init() {}

  package func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize
  {
    switch subviews.count {
    case 0:
      TerminalSize(columns: 0, rows: 0)
    case 1:
      subviews[0].sizeThatFits(proposal)
    default:
      stack.sizeThatFits(proposal, subviews: subviews)
    }
  }

  package func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews)
  {
    if subviews.count == 1 {
      subviews[0].place(at: bounds.origin, proposal: proposal)
    } else {
      stack.placeSubviews(in: bounds, proposal: proposal, subviews: subviews)
    }
  }
}

/// A view that lays out what it holds by ``_StackedLayout``, as one subview of the layout
/// around it whether it holds none, one, or several, as a slot of a box does.
package struct _Stacked<Content: View>: View, _LayoutView {
  package typealias Body = Never

  private let content: Content

  package init(@ViewBuilder content: () -> Content) {
    self.content = content()
  }

  /// Holds `content` as it was built, so its views stand directly under this one.
  package init(holding content: Content) {
    self.content = content
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: environmentOverrides, visit)
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    _StackedLayout().sizeThatFits(proposal, subviews: Subviews(subviews))
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    _StackedLayout().placeSubviews(
      in: bounds, proposal: proposal, subviews: Subviews(subviews))
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    other is Self
  }
}

/// Overlays children in source order inside common bounds.
public struct ZStack<Content: View>: View, _LayoutView {
  public typealias Body = Never

  private let alignment: Alignment
  private let content: Content

  /// Creates a pile of views.
  ///
  /// - Parameters:
  ///   - alignment: Where a child smaller than the stack sits in it.
  ///   - content: The children, from back to front.
  public init(
    alignment: Alignment = .topLeading,
    @ViewBuilder content: () -> Content
  ) {
    self.alignment = alignment
    self.content = content()
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      content,
      in: environment,
      environmentOverrides: environmentOverrides,
      visit
    )
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    var columns = 0
    var rows = 0
    for subview in Subviews(subviews) {
      let size = subview.sizeThatFits(proposal)
      columns = max(columns, size.columns)
      rows = max(rows, size.rows)
    }
    return TerminalSize(columns: columns, rows: rows)
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    let childProposal = ProposedSize(
      width: bounds.size.columns,
      height: bounds.size.rows
    )
    for subview in Subviews(subviews) {
      let size = subview.sizeThatFits(childProposal)
      let horizontal = _alignmentOffset(
        slack: max(bounds.size.columns - size.columns, 0),
        alignment: alignment.horizontal
      )
      let vertical = _alignmentOffset(
        slack: max(bounds.size.rows - size.rows, 0),
        alignment: alignment.vertical
      )
      subview.place(
        at: TerminalPosition(
          column: bounds.origin.column + horizontal,
          row: bounds.origin.row + vertical
        ),
        proposal: childProposal
      )
    }
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return alignment == other.alignment
  }
}

/// Flexible empty space in the main axis of a linear stack.
public struct Spacer: Equatable, LeafView, _LayoutValueProvider {
  public typealias Body = Never

  private let minLength: Int

  /// Creates flexible space.
  ///
  /// - Parameter minLength: The fewest cells the space takes along the stack, which must
  ///   not be negative.
  public init(minLength: Int = 0) {
    precondition(minLength >= 0, "Spacer minLength must be nonnegative.")
    self.minLength = minLength
  }

  public func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    switch environment._stackAxis {
    case .horizontal:
      TerminalSize(columns: max(proposal.width ?? minLength, minLength), rows: 0)
    case .vertical:
      TerminalSize(columns: 0, rows: max(proposal.height ?? minLength, minLength))
    case nil:
      TerminalSize(columns: 0, rows: 0)
    }
  }

  public func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {}

  package func _layoutValue(for key: ObjectIdentifier) -> Any? {
    guard key == ObjectIdentifier(_SpacerLayoutValueKey.self) else {
      return nil
    }
    return true
  }
}

extension Spacer: _BlankLeafView {}

extension HStack: DescribedView {
  /// A `row` with its `alignment` and its `spacing` in cells.
  package var viewDescription: ViewDescription {
    ViewDescription(
      role: "row",
      props: [
        "alignment": .name(String(describing: alignment)),
        "spacing": .cells(spacing),
      ]
    )
  }
}

extension VStack: DescribedView {
  /// A `col` with its `alignment` and its `spacing` in cells.
  package var viewDescription: ViewDescription {
    ViewDescription(
      role: "col",
      props: [
        "alignment": .name(String(describing: alignment)),
        "spacing": .cells(spacing),
      ]
    )
  }
}

extension Spacer: DescribedView {
  /// A `spacer` with its `minLength` in cells.
  package var viewDescription: ViewDescription {
    ViewDescription(role: "spacer", props: ["minLength": .cells(minLength)])
  }
}

/// A view cut to the size it is offered, on each axis.
///
/// The clamp is never larger than its proposal, so a part a layout gives no room (placed in
/// no cells) measures none, where a line of text offered no rows still measures one. By
/// default what it holds is measured and placed at its own height, so a body taller than
/// the box around it is cut at the box's edge; a clamp made to forward the height offers
/// what it holds the height it was offered, as ``_Stacked`` does, unless it was offered
/// none. What it holds lays out by ``_Stacked``.
package struct _Clamped<Content: View>: View {
  let forwardsHeight: Bool
  let content: Content

  package var body: some View {
    _ClampedLayout(forwardsHeight: forwardsHeight) { _Stacked { content } }
  }

  package init(forwardsHeight: Bool = false, @ViewBuilder content: () -> Content) {
    self.forwardsHeight = forwardsHeight
    self.content = content()
  }
}

private struct _ClampedLayout: Equatable, Layout {
  let forwardsHeight: Bool

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    // A view offered no columns is not measured: many measure a least width whatever they
    // are offered, and this one draws nothing.
    guard proposal.width != 0 else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let content =
      subviews.first?.sizeThatFits(
        ProposedSize(
          width: proposal.width,
          height: forwardsHeight ? proposal.height.flatMap { $0 > 0 ? $0 : nil } : nil))
      ?? TerminalSize(columns: 0, rows: 0)
    return TerminalSize(
      columns: proposal.width.map { min(content.columns, $0) } ?? content.columns,
      rows: proposal.height.map { min(content.rows, $0) } ?? content.rows
    )
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    // Left unplaced, a view in no columns takes no size, and nothing below it keeps one.
    guard bounds.size.columns > 0 else {
      return
    }
    subviews.first?.place(
      at: bounds.origin,
      proposal: ProposedSize(
        width: bounds.size.columns,
        height: forwardsHeight && bounds.size.rows > 0 ? bounds.size.rows : nil)
    )
  }
}
