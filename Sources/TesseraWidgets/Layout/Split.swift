import TesseraCore

/// Panes the user resizes (`split`): each child is a pane, with a handle between two panes.
@_spi(Kinds) public struct Split<Content: View>: KindView {
  package static var role: String { "split" }

  package static var cells: KindCells { .fallback }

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

  /// The split's look.
  public var variant: SplitVariant?
  /// Whether the panes sit side by side or stacked.
  public var direction: SplitDir?
  /// Each pane's share, in child order; empty for equal panes.
  public var sizes: [Double]
  /// The panes' least sizes along the split.
  public var minimum: SplitMinimum?
  /// The split's height.
  public var height: Extent?
  /// The handle the program is moving, `0` being the one after the first pane.
  public var activeHandle: Int?

  private let content: Content

  public var body: some View {
    FallbackBox(Self.role) {
      Slot(content)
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

  /// This split's look.
  public func variant(_ variant: SplitVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This split's height.
  public func height(_ height: Extent) -> Self {
    setting(\.height, height)
  }

  /// This split with its handle `handle` held, or none when `nil`.
  public func active(_ handle: Int?) -> Self {
    setting(\.activeHandle, handle)
  }

  /// This split with every pane at least `minimum` along it.
  public func minimum(_ minimum: Extent) -> Self {
    setting(\.minimum, .every(minimum))
  }

  /// This split with each pane, in child order, at least its entry of `minimums`.
  public func minimums(_ minimums: [Extent?]) -> Self {
    setting(\.minimum, minimums.isEmpty ? nil : .each(minimums))
  }
}
