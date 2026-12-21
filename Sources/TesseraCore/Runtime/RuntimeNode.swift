import TesseraTerminalCore

package final class RuntimeNode {
  /// How many proposals a node keeps its measurements at, 48 bytes each, so at most about
  /// 3 KiB a node. One pass proposes a stack or a text up to a few dozen sizes as its
  /// container distributes room and asks the same sizes again, so the bound is well above
  /// that; it keeps a clean node whose parent proposes a new size on each pass, beside a
  /// sibling that grows, from holding every size it was ever proposed.
  private static let keptMeasurements = 64

  package let identity: NodeIdentity
  package let slot: _ViewSlot?
  package weak var parent: RuntimeNode?
  package var view: any View
  package var viewType: ObjectIdentifier
  package var viewTypeName: String
  package var children: [RuntimeNode] = []
  package var environment: EnvironmentValues
  package var environmentOverrides: [EnvironmentOverride]
  package var leafStorage: (any _LeafStorage)?
  package var proposal: ProposedSize?
  package var measuredSize: TerminalSize?
  /// What the node measured at each proposal since it was last marked for layout, the
  /// latest last. Marking a node for layout marks every node above it and forgets what
  /// each of them measured, so a node that is not marked measures what it held: its view,
  /// its environment, its state, and everything below it are what they were.
  private var measurements: [(proposal: ProposedSize, size: TerminalSize)] = []
  package var frame = Rect(column: 0, row: 0, columns: 0, rows: 0)
  package var clip = Rect(column: 0, row: 0, columns: 0, rows: 0)
  /// The clip the layout that placed the node asked for, or `nil` when it asked for none
  /// or is a scroll port's, whose clip to its viewport the graph undoes as it does the
  /// port's own.
  package var requestedClip: Rect?
  package var needsLayout = true
  package var needsRender = true
  /// Whether the enclosing layout did not place this node, so it and everything under it has
  /// a zero-size frame and draws nothing.
  package var isHidden = false
  /// Whether focus moved to or from this node or a node below it since the last update, so
  /// the next update reconciles the node even when its view and environment are unchanged.
  package var needsFocusUpdate = false
  /// Whether an event changed the state of the node's ``StatefulView`` since the graph
  /// last brought the node up to date, so the graph reconciles it even when its view is
  /// unchanged.
  package var needsStateUpdate = false
  /// Whether the node's view is a ``StatefulView``, which the node's type keeps fixed, so a
  /// view without state is never cast to find out.
  package let holdsViewState: Bool
  /// Whether the node's view is a ``SizeAwareView``, which the graph tells its frame size
  /// after each layout.
  package let readsLaidOutSize: Bool
  /// Whether the node's view is a ``_ScrollPortView``, which the graph lends the node's
  /// offset and writes the port of each layout.
  package let holdsScrollPort: Bool
  /// Whether the node's view is a ``DescribedView``, which the node's type keeps fixed, so
  /// a view that is not one is never cast to find out.
  package let isDescribed: Bool
  /// The offset a scroll view keeps when the program gives it no binding: zero when the
  /// node is built, and kept for as long as the node lasts, whatever its view's body does.
  package var scrollOffset = TerminalPosition(column: 0, row: 0)
  /// Whether the user moved the node's scroll port last, rather than a program bringing a
  /// view into sight.
  package var isScrolledByUser = false
  /// The binding onto ``scrollOffset`` that the graph lends the node's scroll view, made
  /// once for the node. Moving the offset through it lays the node out again without
  /// evaluating any view's body.
  package private(set) lazy var scrollOffsetBinding = Binding<TerminalPosition>(
    get: { [weak self] in
      self?.scrollOffset ?? TerminalPosition(column: 0, row: 0)
    },
    set: { [weak self] offset in
      guard let self, offset != scrollOffset else {
        return
      }
      scrollOffset = offset
      markNeedsLayout()
    }
  )
  /// Reads the port the node's scroll view drew at its last layout, which the graph lends
  /// the view for what it draws below itself after layout.
  package private(set) lazy var scrollPortReader: () -> ScrollPort? = { [weak self] in
    (self?.view as? any _ScrollPortView)?.port
  }
  /// For a node that holds a ``DeclaredKeysReader``, what the reader read of the declared
  /// keys when its content was last built.
  package var keyReading: (any Equatable)?
  package var terminalRequirements = TerminalRequirements()
  /// Whether a press at a cell of the node's clip hits the node: it is visible and draws
  /// cells, takes focus, or asks for pointer input. A layout container or a blank leaf
  /// lets the press through to what is drawn beneath it.
  package var isHitTarget = false
  /// The smallest rectangle holding the clip of every hit target at or below the node, or
  /// `nil` when there is none, so the hit test skips a subtree a position misses.
  package var hitBounds: Rect?

  package init<Content: View>(
    identity: NodeIdentity,
    slot: _ViewSlot?,
    parent: RuntimeNode?,
    view: Content,
    environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride]
  ) {
    self.identity = identity
    self.slot = slot
    self.parent = parent
    self.view = view
    viewType = ObjectIdentifier(Content.self)
    viewTypeName = String(reflecting: Content.self)
    holdsViewState = Content.self is any StatefulView.Type
    readsLaidOutSize = Content.self is any SizeAwareView.Type
    holdsScrollPort = Content.self is any _ScrollPortView.Type
    isDescribed = Content.self is any DescribedView.Type
    self.environment = environment
    self.environmentOverrides = environmentOverrides
    leafStorage = _makeLeafStorageIfNeeded(view)
  }

  package func markNeedsLayout() {
    needsLayout = true
    needsRender = true
    forgetMeasurements()
    parent?.markNeedsLayout()
  }

  /// What the node measured at `proposal` since it was last marked for layout, if it was
  /// measured at it.
  package func measurement(at proposal: ProposedSize) -> TerminalSize? {
    measurements.first { $0.proposal == proposal }?.size
  }

  /// Keeps `size` as what the node measures at `proposal`, forgetting the oldest
  /// measurement when the node holds as many as it keeps.
  package func remember(_ size: TerminalSize, at proposal: ProposedSize) {
    if measurements.count == Self.keptMeasurements {
      measurements.removeFirst()
    }
    measurements.append((proposal, size))
  }

  package func forgetMeasurements() {
    measurements.removeAll(keepingCapacity: true)
  }

  package func markNeedsRender() {
    needsRender = true
    parent?.markNeedsRender()
  }

  package func clearDirtyFlagsRecursively() {
    needsLayout = false
    needsRender = false
    for child in children {
      child.clearDirtyFlagsRecursively()
    }
  }
}

/// A leaf view that draws no cells, such as a spacer, so a press on its cells passes
/// through to what is drawn beneath it.
package protocol _BlankLeafView: LeafView {}

package protocol _LeafStorage: AnyObject {
  /// Whether the leaf draws no cells.
  var isBlank: Bool { get }
  func update(from view: any View)
  func sizeThatFits(_ proposal: ProposedSize, environment: EnvironmentValues)
    -> TerminalSize
  func render(in region: inout RenderRegion, environment: EnvironmentValues)
}

private final class ConcreteLeafStorage<Leaf: LeafView>: _LeafStorage {
  private var leaf: Leaf
  private var state: Leaf.NodeState

  /// Fixed by the leaf's type, so the walk after each layout reads it without a cast.
  let isBlank = Leaf.self is any _BlankLeafView.Type

  init(_ leaf: Leaf) {
    self.leaf = leaf
    state = leaf.makeState()
  }

  func update(from view: any View) {
    guard let leaf = view as? Leaf else {
      preconditionFailure("A leaf storage can only receive its original leaf type.")
    }
    self.leaf = leaf
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    environment: EnvironmentValues
  ) -> TerminalSize {
    leaf.sizeThatFits(proposal, state: &state, environment: environment)
  }

  func render(in region: inout RenderRegion, environment: EnvironmentValues) {
    leaf.render(in: &region, state: &state, environment: environment)
  }
}

private func _makeLeafStorageIfNeeded<Content: View>(
  _ view: Content
) -> (any _LeafStorage)? {
  guard let leaf = view as? any LeafView else {
    return nil
  }
  return _openLeafStorage(leaf)
}

private func _openLeafStorage<Leaf: LeafView>(_ leaf: Leaf) -> any _LeafStorage {
  ConcreteLeafStorage(leaf)
}
