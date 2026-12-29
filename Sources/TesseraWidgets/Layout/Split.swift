import TesseraCore

/// Areas whose borders the user can drag (`split`). Every child gets a pane, and neighbors
/// are separated by a divider.
///
/// A `hairline` split draws one ring around its panes and a line between two; `gutter` and
/// `tiles` draw each pane as a card. ``TesseraCore/View/splitStyle(_:)`` sets which.
/// Moving a divider takes room from one neighbor and gives it to the other, by the pointer, and by the keys while it has focus, and a double-click or
/// `=` shares that room out by `sizes` again. A divider moves in a split over a binding of
/// `sizes`, or with ``onChange(_:)``: it is then a stop of Tab, and a press focuses it.
/// Without a binding the split keeps the shares the person gave the panes until the program
/// sets other `sizes`. With neither, its dividers do not move.
@_spi(Kinds) public struct Split<Content: View>: KindView, StatefulView, StyledView {
  package static var role: String { "split" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("direction", \.direction),
      KindProp("sizes", \.sizes),
      KindProp("minimum", \.minimum),
      KindProp("height", \.height),
      KindProp("active", \.activeHandle),
    ]
  }

  /// Whether the panes sit side by side or stacked.
  public var direction: SplitDir?
  /// Each child's share, in order, a hidden one's among them; empty for equal panes.
  public var sizes: [Double]
  /// The panes' least sizes along the split.
  public var minimum: SplitMinimum?
  /// The split's height.
  public var height: Extent?
  /// The handle the program is moving, `0` being the one after the first child. Hidden
  /// children count.
  public var activeHandle: Int?

  private var changeAction: (([Double]) -> Void)?
  private var isInset = false
  private let content: Content
  private var style = SplitStyle.automatic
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
  package var viewState: SplitNotes?

  public var body: some View {
    EnvironmentReader { environment in
      SplitPanes(
        variant: variant ?? .hairline, axis: direction == .col ? .vertical : .horizontal,
        minimum: minimum, height: height, activeHandle: activeHandle,
        isInset: isInset, props: environment.commonProps,
        context: environment.kindStackContext,
        notes: viewState ?? SplitNotes(),
        sizes: sizesBinding.map { binding in { binding.wrappedValue } }
          ?? { [sizes] in sizes },
        writes: sizesBinding.flatMap { binding in
          binding.isConstant ? nil : { binding.wrappedValue = $0 }
        },
        changed: changeAction, content: content)
    }
  }

  /// A split of the panes `content`, laid out by `direction`, starting with the shares
  /// `sizes`.
  public init(
    _ direction: SplitDir? = nil,
    sizes: [Double] = [],
    @ViewBuilder content: () -> Content
  ) {
    self.direction = direction
    self.sizes = sizes
    self.content = content()
  }

  /// A split of the panes `content`, laid out by `direction`, whose dividers write the
  /// shares of the panes to `sizes` as they move.
  public init(
    _ direction: SplitDir? = nil,
    sizes: Binding<[Double]>,
    @ViewBuilder content: () -> Content
  ) {
    self.init(direction, sizes: sizes.wrappedValue, content: content)
    sizesBinding = sizes
  }

  package func makeViewState() -> SplitNotes? {
    SplitNotes()
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    style = environment.splitStyle
  }

  /// This split's height.
  public func height(_ height: Extent) -> Self {
    setting(\.height, height)
  }

  /// This split showing handle number `handle` as grabbed, or no handle for `nil`. Handles
  /// count from 0, which lies between the first and second child; a hidden child still
  /// counts.
  public func active(_ handle: Int?) -> Self {
    setting(\.activeHandle, handle)
  }

  /// This split with no blank columns between its panes' edges and their content, for a pane
  /// that holds rows drawn from edge to edge among others. A pane that is a list has none.
  ///
  /// Beside a divider, a pane whose content is taller than it, or is one ``ScrollView``, keeps
  /// its last column for the thumb. The thumb of a view that scrolls among others in the
  /// pane is drawn over the last cell of that view's rows.
  public func inset(_ inset: Bool = true) -> Self {
    setting(\.isInset, inset)
  }

  /// This split with every pane at least `minimum` along it.
  public func minimum(_ minimum: Extent) -> Self {
    setting(\.minimum, .every(minimum))
  }

  /// This split with each pane at least its entry of `minimums`, which has one for each
  /// child, in order, a hidden one's among them.
  public func minimums(_ minimums: [Extent?]) -> Self {
    setting(\.minimum, minimums.isEmpty ? nil : .each(minimums))
  }

  /// This split doing `action` with the share of each child, which add up to one, once the
  /// person let a divider go somewhere new, moved it by a key, or put its two panes back.
  /// Its dividers move, with or without a binding of `sizes`. A hidden child has the share
  /// it had.
  public func onChange(_ action: @escaping ([Double]) -> Void) -> Self {
    setting(\.changeAction, action)
  }
}
