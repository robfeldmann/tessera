import TesseraCore
import TesseraLayout
import TesseraTerminalCore

/// Application-owned sizing configuration for one pane in a ``SplitView``.
///
/// Every value is in whole cells along the split's axis.
public struct SplitViewPaneSizing: Hashable, Sendable {
  /// The extent a pane keeps along the split's axis when the panes do not fit.
  public enum Minimum: ExpressibleByIntegerLiteral, Hashable, Sendable {
    /// A fixed number of cells.
    case cells(Int)

    /// The extent the pane's content takes by itself along the axis, measured at every
    /// layout and capped at the pane's ``SplitViewPaneSizing/maximum``. In a horizontal
    /// split it is the widest line the content has; in a vertical split, its height at the
    /// pane's width. It is never stored, so ``SplitViewPaneSizing/ideal`` keeps its value
    /// when the content is larger.
    ///
    /// Content that is long along the axis floors at its whole length: prose at its
    /// longest line in a horizontal split, a scroll view at all its rows in a vertical
    /// one. Give such a pane a maximum.
    case content

    /// Creates a fixed minimum of `value` cells.
    public init(integerLiteral value: Int) {
      self = .cells(value)
    }
  }

  /// The pane's guaranteed extent.
  public let minimum: Minimum

  /// The extent the pane asks for, kept between the minimum's cells and ``maximum``.
  /// A pane whose content minimum is larger is laid out at the content's extent.
  public var ideal: Int {
    didSet {
      ideal = clamped(ideal)
    }
  }

  /// The pane's part of a reset, which shares the cells of the two panes beside a divider
  /// in the proportion of these values. Kept within the same bounds as ``ideal``. Only the
  /// application changes it.
  public var defaultIdeal: Int {
    didSet {
      defaultIdeal = clamped(defaultIdeal)
    }
  }

  /// The pane's optional largest extent.
  public let maximum: Int?

  /// Creates a valid sizing range, clamping all values to whole nonnegative cells.
  ///
  /// `defaultIdeal` is `ideal` when `nil`. A `maximum` below a fixed minimum is raised
  /// to it.
  public init(
    minimum: Minimum = .cells(0),
    ideal: Int,
    defaultIdeal: Int? = nil,
    maximum: Int? = nil
  ) {
    let cells: Int
    switch minimum {
    case .cells(let fixed):
      cells = Swift.max(fixed, 0)
      self.minimum = .cells(cells)
    case .content:
      cells = 0
      self.minimum = .content
    }
    let maximum = maximum.map { Swift.max($0, cells) }
    self.maximum = maximum
    self.ideal = Self.clamped(ideal, minimum: cells, maximum: maximum)
    self.defaultIdeal = Self.clamped(
      defaultIdeal ?? ideal, minimum: cells, maximum: maximum)
  }

  private static func clamped(_ value: Int, minimum: Int, maximum: Int?) -> Int {
    Swift.min(Swift.max(value, minimum), maximum ?? Int.max)
  }

  private func clamped(_ value: Int) -> Int {
    let cells =
      switch minimum {
      case .cells(let fixed): fixed
      case .content: 0
      }
    return Self.clamped(value, minimum: cells, maximum: maximum)
  }
}

/// Application-owned configuration for one pane in a ``SplitView``.
public struct SplitViewPane: Identifiable, Hashable {
  /// The stable identity of this pane.
  public let id: AnyHashable

  /// The pane's sizing configuration along the split axis.
  public var sizing: SplitViewPaneSizing

  /// Whether this pane is omitted from the visible pane sequence.
  public var isCollapsed: Bool

  /// Creates a pane configuration controlled by the application.
  public init<ID: Hashable>(
    id: ID,
    sizing: SplitViewPaneSizing,
    isCollapsed: Bool = false
  ) {
    self.id = AnyHashable(id)
    self.sizing = sizing
    self.isCollapsed = isCollapsed
  }
}

/// Places controlled panes in a horizontal or vertical sequence with dividers between visible panes.
///
/// A divider takes focus and moves the two panes beside it: the arrows along the split's axis
/// by a cell, with Shift by five, `=` and a double click back to the proportion of the two
/// panes' ``SplitViewPaneSizing/defaultIdeal``, and a drag from the divider, or side by side
/// from the column beside it, wherever the pointer goes. Each writes the panes'
/// ``SplitViewPaneSizing/ideal`` through the binding, so a split over a constant binding
/// has dividers that take no input. Whoever reads the screen another way finds a divider as a
/// separator named `Wording.SplitView.resizePanes`.
///
/// Where the divider of a split in one of the panes, however deep, ends at a divider of this
/// one, the two join.
///
/// When the pane that holds focus collapses, focus goes to the first view of the next open
/// pane, else of the one before, and to no divider on the way; else to none, or in a layer
/// to the layer's owner. When the pane opens again, the view that had focus takes it back,
/// unless another view has it or that view takes it no more.
///
/// A divider shows a grip under the pointer, and none while it has focus or is dragged.
/// Each divider is a node of its own with the role `separator`.
public struct SplitView<Content: View>: View, _LayoutView, _PaneStackView {
  public typealias Body = Never

  /// The axis and panes the bindings held when this view was built. Reconciliation compares
  /// them and layout reads them, so a view lays out exactly what it was compared on.
  private let axis: Axis
  private let panes: [SplitViewPane]
  /// What the dividers write the panes' sizes through.
  private let paneBinding: Binding<[SplitViewPane]>
  private let content: Content

  /// Creates a controlled split view.
  public init(
    axis: Binding<Axis> = .constant(.horizontal),
    panes: Binding<[SplitViewPane]>,
    @ViewBuilder content: () -> Content
  ) {
    self.axis = axis.wrappedValue
    self.panes = panes.wrappedValue
    paneBinding = panes
    self.content = content()
  }

  package func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return axis == other.axis && panes == other.panes
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    var contentChildren: [_ViewChild] = []
    _visitLayoutChildren(
      content,
      in: environment,
      environmentOverrides: environmentOverrides
    ) {
      contentChildren.append($0)
    }

    let configuration = validatedConfiguration(contentCount: contentChildren.count)
    guard configuration.count == contentChildren.count else {
      return
    }

    let splitAxis = axis
    var childEnvironment: EnvironmentValues

    for (index, child) in contentChildren.enumerated() {
      childEnvironment = child.environment
      childEnvironment._stackAxis = splitAxis
      visit(
        _ViewChild(
          slot: .id(configuration[index].id),
          view: framedPane(child.view, isCollapsed: configuration[index].isCollapsed),
          environment: childEnvironment,
          environmentOverrides: child.environmentOverrides + [.named("stackAxis")]
        )
      )

      guard configuration[index].isCollapsed == false else {
        continue
      }

      var followingVisiblePane: Int?
      for following in configuration.indices
      where following > index && !configuration[following].isCollapsed {
        followingVisiblePane = following
        break
      }
      guard let followingVisiblePane else {
        continue
      }

      visit(
        _ViewChild(
          slot: .explicit(
            AnyHashable(
              _SplitViewDividerID(
                axis: splitAxis,
                leading: configuration[index].id,
                trailing: configuration[followingVisiblePane].id
              )
            )
          ),
          view: _SplitViewDivider(
            axis: splitAxis,
            leading: configuration[index].id,
            trailing: configuration[followingVisiblePane].id,
            panes: paneBinding
          ),
          environment: childEnvironment,
          environmentOverrides: child.environmentOverrides + [.named("stackAxis")]
        )
      )
    }
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    guard let layout = layout(for: subviews.count) else {
      return TerminalSize(columns: 0, rows: 0)
    }
    return layout.sizeThatFits(proposal, subviews: Subviews(subviews))
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    guard let layout = layout(for: subviews.count) else {
      return
    }
    layout.placeSubviews(in: bounds, proposal: proposal, subviews: Subviews(subviews))
  }

  private func validatedConfiguration(contentCount: Int) -> [SplitViewPane] {
    let configuration = panes
    guard configuration.count == contentCount else {
      return []
    }

    var ids = Set<AnyHashable>()
    guard configuration.allSatisfy({ ids.insert($0.id).inserted }) else {
      return []
    }
    return configuration
  }

  private func framedPane(_ content: any View, isCollapsed: Bool) -> any View {
    func open<PaneContent: View>(_ content: PaneContent) -> any View {
      _SplitPane(content: content, isCollapsed: isCollapsed)
    }
    return open(content)
  }

  private func layout(for subviewCount: Int) -> _SplitViewLayout? {
    let configuration = panes
    var ids = Set<AnyHashable>()
    guard configuration.allSatisfy({ ids.insert($0.id).inserted }) else {
      return nil
    }
    let expectedSubviewCount =
      configuration.count
      + max(configuration.filter { !$0.isCollapsed }.count - 1, 0)
    guard expectedSubviewCount == subviewCount else {
      return nil
    }
    return _SplitViewLayout(axis: axis, panes: configuration)
  }
}

/// One pane of a ``SplitView``: its content, laid out in the pane by `_StackedLayout`. It
/// takes every extent it is proposed, and its content's own along an axis proposed none.
private struct _SplitPane<Content: View>: View, _LayoutView, _PaneView {
  typealias Body = Never

  let content: Content
  let isCollapsed: Bool

  func _hasSameLayout(as other: any View) -> Bool {
    other is Self
  }

  package func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    visit(
      _ViewChild(
        slot: .index(0),
        view: content,
        environment: environment,
        environmentOverrides: environmentOverrides
      )
    )
  }

  package func _sizeThatFits(
    _ proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    let content = _StackedLayout().sizeThatFits(proposal, subviews: Subviews(subviews))
    return TerminalSize(
      columns: proposal.width ?? content.columns,
      rows: proposal.height ?? content.rows
    )
  }

  package func _placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: _LayoutSubviewsProxy
  ) {
    _StackedLayout().placeSubviews(
      in: bounds, proposal: proposal, subviews: Subviews(subviews))
  }
}

/// An immutable pane frame resolved for one SplitView layout pass.
package struct _SplitViewResolvedPaneFrame {
  package let id: AnyHashable
  package let frame: Rect
}

package struct _SplitViewLayout: Layout {
  let axis: Axis
  let panes: [SplitViewPane]

  package func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize
  {
    let allocations = allocations(
      proposal: proposal, floorCross: cross(of: proposal), subviews: subviews)
    return size(main: allocations.totalMain, cross: allocations.cross)
  }

  package func placeSubviews(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: Subviews
  ) {
    let placementCross = Swift.max(cross(of: bounds.size), 0)
    let allocations = allocations(
      proposal: proposal, floorCross: placementCross, subviews: subviews)
    let crossOrigin = cross(of: bounds.origin)
    var mainOrigin = main(of: bounds.origin)
    var subviewIndex = 0
    var shownBefore = 0

    for index in panes.indices {
      let pane = panes[index]
      guard pane.isCollapsed == false else {
        subviewIndex += 1
        continue
      }

      let paneFrame = frame(
        main: mainOrigin,
        cross: crossOrigin,
        mainSize: allocations.paneMain[index],
        crossSize: placementCross
      )
      subviews[subviewIndex].place(
        at: paneFrame.origin,
        proposal: proposedSize(main: allocations.paneMain[index], cross: placementCross),
        clip: paneFrame
      )
      subviewIndex += 1
      mainOrigin = _saturatingOffset(mainOrigin, allocations.paneMain[index])

      guard let following = visiblePane(after: index) else {
        continue
      }
      let dividerFrame = frame(
        main: mainOrigin,
        cross: crossOrigin,
        mainSize: allocations.dividerMain[index],
        crossSize: placementCross
      )
      subviews[subviewIndex][_SplitDividerGeometryKey.self]?.adopt(
        available: main(of: proposal),
        items: allocations.items,
        pair: shownBefore,
        leading: allocations.paneMain[index],
        trailing: allocations.paneMain[following],
        total: allocations.paneMain.reduce(0, +)
      )
      shownBefore += 1
      subviews[subviewIndex].place(
        at: dividerFrame.origin,
        proposal: proposedSize(
          main: allocations.dividerMain[index], cross: placementCross),
        clip: dividerFrame
      )
      subviewIndex += 1
      mainOrigin = _saturatingOffset(mainOrigin, allocations.dividerMain[index])
    }
  }

  /// Resolves pane frames for the current layout pass without retaining layout state.
  package func resolvedPaneFrames(
    in bounds: Rect,
    proposal: ProposedSize,
    subviews: Subviews
  ) -> [_SplitViewResolvedPaneFrame] {
    let placementCross = Swift.max(cross(of: bounds.size), 0)
    let allocations = allocations(
      proposal: proposal, floorCross: placementCross, subviews: subviews)
    let crossOrigin = cross(of: bounds.origin)
    var mainOrigin = main(of: bounds.origin)
    var frames: [_SplitViewResolvedPaneFrame] = []

    for index in panes.indices {
      guard panes[index].isCollapsed == false else {
        continue
      }
      let paneFrame = frame(
        main: mainOrigin,
        cross: crossOrigin,
        mainSize: allocations.paneMain[index],
        crossSize: placementCross
      )
      frames.append(_SplitViewResolvedPaneFrame(id: panes[index].id, frame: paneFrame))
      mainOrigin = _saturatingOffset(mainOrigin, allocations.paneMain[index])
      if visiblePane(after: index) != nil {
        mainOrigin = _saturatingOffset(mainOrigin, allocations.dividerMain[index])
      }
    }

    return frames
  }

  /// Shares the main axis out among the visible panes and their dividers. `floorCross` is
  /// the cross extent the panes have, at which a content minimum is measured.
  private func allocations(
    proposal: ProposedSize,
    floorCross: Int?,
    subviews: Subviews
  ) -> _SplitViewAllocations {
    let crossProposal = cross(of: proposal)
    var items: [_FlexResolverItem] = []
    var entries: [_SplitViewAllocationEntry] = []
    var subviewIndex = 0

    for index in panes.indices {
      let pane = panes[index]
      guard pane.isCollapsed == false else {
        subviewIndex += 1
        continue
      }

      items.append(
        item(for: pane.sizing, cross: floorCross, subview: subviews[subviewIndex]))
      entries.append(.pane(index: index, subviewIndex: subviewIndex))
      subviewIndex += 1

      guard visiblePane(after: index) != nil else {
        continue
      }
      items.append(.fixed(1))
      entries.append(.divider(after: index, subviewIndex: subviewIndex))
      subviewIndex += 1
    }

    let resolution = _FlexResolver.resolve(
      available: main(of: proposal),
      spacing: 0,
      items: items
    )
    var paneMain = Array(repeating: 0, count: panes.count)
    var dividerMain = Array(repeating: 0, count: panes.count)
    var largestCross = 0

    for (index, entry) in entries.enumerated() {
      let allocation = resolution.allocations[index]
      switch entry {
      case .pane(let paneIndex, let subviewIndex):
        paneMain[paneIndex] = allocation
        let measured = subviews[subviewIndex].sizeThatFits(
          proposedSize(main: allocation, cross: crossProposal)
        )
        largestCross = Swift.max(largestCross, cross(of: measured), 0)
      case .divider(let paneIndex, let subviewIndex):
        dividerMain[paneIndex] = allocation
        let measured = subviews[subviewIndex].sizeThatFits(
          proposedSize(main: allocation, cross: crossProposal)
        )
        largestCross = Swift.max(largestCross, cross(of: measured), 0)
      }
    }

    return _SplitViewAllocations(
      items: items,
      paneMain: paneMain,
      dividerMain: dividerMain,
      totalMain: resolution.total,
      cross: largestCross
    )
  }

  /// The resolver item of one visible pane: its floor, its ideal raised to that floor, and
  /// its maximum.
  private func item(
    for sizing: SplitViewPaneSizing,
    cross: Int?,
    subview: Subviews.Subview
  ) -> _FlexResolverItem {
    let floor: Int
    switch sizing.minimum {
    case .cells(let cells):
      floor = cells
    case .content:
      let natural = main(
        of: subview.sizeThatFits(proposedSize(main: nil, cross: cross)))
      floor = Swift.min(natural, sizing.maximum ?? Int.max)
    }
    return .range(
      minimum: floor,
      ideal: Swift.max(sizing.ideal, floor),
      maximum: sizing.maximum,
      priority: subview.priority
    )
  }

  private func visiblePane(after index: Int) -> Int? {
    panes.indices.first { $0 > index && !panes[$0].isCollapsed }
  }

  private func main(of size: TerminalSize) -> Int {
    switch axis {
    case .horizontal:
      size.columns
    case .vertical:
      size.rows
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

  private func main(of proposal: ProposedSize) -> Int? {
    switch axis {
    case .horizontal:
      proposal.width
    case .vertical:
      proposal.height
    }
  }

  private func cross(of proposal: ProposedSize) -> Int? {
    switch axis {
    case .horizontal:
      proposal.height
    case .vertical:
      proposal.width
    }
  }

  private func frame(main: Int, cross: Int, mainSize: Int, crossSize: Int) -> Rect {
    Rect(
      origin: position(main: main, cross: cross),
      size: size(main: mainSize, cross: crossSize)
    )
  }

  private func position(main: Int, cross: Int) -> TerminalPosition {
    switch axis {
    case .horizontal:
      TerminalPosition(column: main, row: cross)
    case .vertical:
      TerminalPosition(column: cross, row: main)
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

  private func size(main: Int, cross: Int) -> TerminalSize {
    switch axis {
    case .horizontal:
      TerminalSize(columns: Swift.max(main, 0), rows: Swift.max(cross, 0))
    case .vertical:
      TerminalSize(columns: Swift.max(cross, 0), rows: Swift.max(main, 0))
    }
  }
}

private enum _SplitViewAllocationEntry {
  case divider(after: Int, subviewIndex: Int)
  case pane(index: Int, subviewIndex: Int)
}

private struct _SplitViewAllocations {
  let items: [_FlexResolverItem]
  let paneMain: [Int]
  let dividerMain: [Int]
  let totalMain: Int
  let cross: Int
}
