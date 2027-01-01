import TesseraCore
import TesseraLayout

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

  /// The extent a reset has the pane ask for: the two panes beside a divider share their
  /// cells as if these values were their ideals. Kept within the same bounds as ``ideal``.
  /// Only the application changes it.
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

/// Panes side by side or stacked, with a divider between neighbors that the user can move.
///
/// Every child of the content gets a pane, and the application owns a ``SplitViewPane`` for
/// each: its stable identity, the cells it asks for along the axis, and whether it is
/// collapsed. The split draws one ring around its panes and a line between two. It takes the
/// extent it is offered.
///
/// A pane whose content is taller than it scrolls. Content that holds a view that scrolls rows
/// of its own, such as a vertical ``ScrollView``, another ``SplitView``, `Code` or `Table`, is
/// laid out in the pane's rows instead. In a `VStack`, that view then scrolls its rows, and a
/// ``Text`` too long for the rows left is cut with `…` and cannot be scrolled to, however few
/// rows the view under it has. Such a text goes inside the ``ScrollView`` or in a pane of its
/// own.
///
/// A divider takes focus and moves the two panes beside it: the arrows along the split's axis
/// by a cell, with Shift by five, `=` and a double click back to where the two panes'
/// ``SplitViewPaneSizing/defaultIdeal`` put it, and a drag from the divider, or side by side
/// from the column beside it, wherever the pointer goes. Each writes the panes'
/// ``SplitViewPaneSizing/ideal`` through the binding, so a split over a constant binding
/// has dividers that take no input. Whoever reads the screen another way finds a divider as a
/// separator named `Wording.SplitView.resizePanes`.
///
/// In the styles that make each pane a card, a pane whose whole content is another split has
/// no card of its own: the panes of that split are the cards.
///
/// Where the divider of a split in one of the panes, however deep, ends at a divider of this
/// one, the two join.
///
/// When the pane that holds focus collapses, focus goes to the first view of the next open
/// pane, else of the one before, and to no divider on the way; else to none, or in a layer to
/// the layer's owner. When the pane opens again, the view that had focus takes it back,
/// unless another view has it or that view takes it no more.
///
/// A divider shows a grip under the pointer, and while it has focus or is dragged, with the
/// share each of its two panes has. Each divider is a node of its own with the role
/// `separator`.
public struct SplitView<Content: View>: KindView, StatefulView, StyledView {
  package static var role: String { "split" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("axis", \.axis),
      KindProp("sizes", \.sizes),
      KindProp("minimum", \.minimum),
      KindProp("height", \.height),
      KindProp("active", \.activeHandle),
    ]
  }

  /// Whether the panes sit side by side or stacked.
  package var axis: Axis?
  /// Each child's share, in order, a hidden one's among them; empty for equal panes.
  package var sizes: [Double]
  /// The panes' least sizes along the split.
  package var minimum: SplitMinimum?
  /// The split's height.
  package var height: Extent?
  /// The handle the program is moving, `0` being the one after the first child. Hidden
  /// children count.
  package var activeHandle: Int?

  private var changeAction: (([Double]) -> Void)?
  private var isInset = false
  private let content: Content
  private var controlled: SplitControlledPanes?
  private var style = SplitViewStyle.automatic
  private var sizesBinding: Binding<[Double]>?

  /// The look the split is sent as, `nil` under no style.
  package var variant: SplitVariant? {
    switch style.look {
    case .automatic: nil
    case .gutter: .gutter
    case .hairline: .hairline
    case .tiles: .tiles
    }
  }

  /// What the split keeps for its node, `nil` before it has one.
  package var viewState: SplitState?

  public var body: some View {
    EnvironmentReader { environment in
      let splitState = viewState ?? SplitState()
      return SplitPanes(
        variant: variant ?? .hairline, axis: axis ?? .horizontal,
        minimum: minimum, height: height, activeHandle: activeHandle,
        isInset: isInset, props: environment.commonProps,
        givesHeight: environment._stackGivesHeight,
        isInColumn: environment._stackAxis == .vertical,
        splitState: splitState, moves: splitState.moves,
        sizes: sizesBinding.map { binding in { binding.wrappedValue } }
          ?? { [sizes] in sizes },
        writes: sizesBinding.flatMap { binding in
          binding.isConstant ? nil : { binding.wrappedValue = $0 }
        },
        changed: changeAction, controlled: controlled, content: content)
    }
  }

  /// A split of the panes `content`, laid out along `axis`, side by side for `nil`,
  /// starting with the shares `sizes`.
  ///
  /// `sizes` has one share for each child, in order, a hidden one's among them, and none for
  /// equal panes. The dividers move only in a split with an ``onChange(_:)``, which then keeps
  /// the new shares itself, and takes `sizes` again when the value changes.
  public init(
    _ axis: Axis? = nil,
    sizes: [Double] = [],
    @ViewBuilder content: () -> Content
  ) {
    self.axis = axis
    self.sizes = sizes
    self.content = content()
  }

  /// A split of the panes `content`, laid out along `axis`, side by side for `nil`, whose
  /// dividers write the shares of the panes to `sizes` as they move. The shares add up to one.
  public init(
    _ axis: Axis? = nil,
    sizes: Binding<[Double]>,
    @ViewBuilder content: () -> Content
  ) {
    self.init(axis, sizes: sizes.wrappedValue, content: content)
    sizesBinding = sizes
  }

  /// Creates a split over the panes the application controls, one for each child of
  /// `content`, laid out along `axis`.
  ///
  /// Children and panes are matched in order, so give each child one pane, and take a pane
  /// out of sight with ``SplitViewPane/isCollapsed`` where an `if` would drop its child. A
  /// child past the last pane is not drawn. A pane past the last child takes no cells and
  /// has no divider, and its configuration is kept. With two panes of one identity the
  /// split is empty.
  public init(
    axis: Binding<Axis> = .constant(.horizontal),
    panes: Binding<[SplitViewPane]>,
    @ViewBuilder content: () -> Content
  ) {
    let configuration = panes.wrappedValue
    self.axis = axis.wrappedValue
    // The shares the described split has: what each pane in sight asks for.
    let asked = configuration.map { $0.isCollapsed ? 0 : $0.sizing.ideal }
    let total = asked.reduce(0, +)
    sizes = total > 0 ? asked.map { Double($0) / Double(total) } : []
    self.content = content()
    controlled = SplitControlledPanes(panes: configuration, binding: panes)
  }

  package func makeViewState() -> SplitState? {
    SplitState()
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.splitViewStyle
  }

  /// This split `height` tall, a number of lines or a fraction of the height it is offered.
  ///
  /// Without one, a split side by side over `sizes` is as tall as its tallest pane, and a
  /// stacked one is 12 rows, and a `frame(height:)` around it holds it to that height at most.
  /// A split over the panes the application controls takes the height it is offered, so there
  /// a `frame(height:)` does the same.
  public func height(_ height: Extent) -> Self {
    setting(\.height, height)
  }

  /// This split showing handle number `handle` as grabbed, or no handle for `nil`. Handles
  /// count from 0, which lies between the first and second child; a hidden child still
  /// counts.
  package func active(_ handle: Int?) -> Self {
    setting(\.activeHandle, handle)
  }

  /// This split with no blank column between its panes' edges and their content, for rows that
  /// are drawn from edge to edge. A pane that is a list has none either way.
  ///
  /// Beside a divider, a pane whose content is taller than it, or is one ``ScrollView``, keeps
  /// its last column for the thumb. The thumb of a view that scrolls among others in the
  /// pane is drawn over the last cell of that view's rows.
  public func inset(_ inset: Bool = true) -> Self {
    setting(\.isInset, inset)
  }

  /// This split with every pane at least `minimum` along it: a number of characters or lines,
  /// or a fraction of the split. No divider makes a pane smaller.
  ///
  /// A pane the application controls is also never less than its own
  /// ``SplitViewPaneSizing/minimum``.
  public func minimum(_ minimum: Extent) -> Self {
    setting(\.minimum, .every(minimum))
  }

  /// This split with each pane at least its entry of `minimums`, which has one for each
  /// child, in order, a hidden one's among them; `nil` asks for none. See ``minimum(_:)``.
  public func minimums(_ minimums: [Extent?]) -> Self {
    setting(\.minimum, minimums.isEmpty ? nil : .each(minimums))
  }

  /// This split doing `action` with the share of each child, which add up to one, once the
  /// person let a divider go somewhere new, moved it by a key, or put its two panes back.
  /// Its dividers move, with or without a binding of `sizes`. A hidden child has the share
  /// it had. Over controlled panes, a child that is collapsed or hidden has none, and a
  /// constant binding of the panes still moves no divider.
  public func onChange(_ action: @escaping ([Double]) -> Void) -> Self {
    setting(\.changeAction, action)
  }
}
