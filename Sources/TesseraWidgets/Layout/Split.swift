import TesseraCore

/// Panes the user resizes (`split`): each child is a pane, with a handle between two panes.
package struct Split<Content: View>: KindView {
  package static var role: String { "split" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("dir", \.direction),
      KindProp("sizes", \.sizes),
      KindProp("min", \.minimum),
      KindProp("h", \.height),
      KindProp("active", \.activeHandle),
    ]
  }

  /// The split's look.
  package var variant: SplitVariant?
  /// Whether the panes sit side by side or stacked.
  package var direction: SplitDir?
  /// Each pane's share, in child order; empty for equal panes.
  package var sizes: [Double]
  /// The panes' least sizes along the split.
  package var minimum: SplitMinimum?
  /// The split's height.
  package var height: Extent?
  /// The handle the program is moving, `0` being the one after the first pane.
  package var activeHandle: Int?

  private let content: Content

  package var body: some View {
    FallbackBox(Self.role) {
      Slot(content)
    }
  }

  /// A split of the panes `content`, laid out by `direction`, starting with the shares
  /// `sizes`.
  package init(
    _ direction: SplitDir? = nil,
    sizes: [Double] = [],
    @ViewBuilder content: () -> Content
  ) {
    self.direction = direction
    self.sizes = sizes
    self.content = content()
  }

  /// This split's look.
  package func variant(_ variant: SplitVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This split's height.
  package func height(_ height: Extent) -> Self {
    setting(\.height, height)
  }

  /// This split with its handle `handle` held, or none when `nil`.
  package func active(_ handle: Int?) -> Self {
    setting(\.activeHandle, handle)
  }

  /// This split with every pane at least `minimum` along it.
  package func minimum(_ minimum: Extent) -> Self {
    setting(\.minimum, .every(minimum))
  }

  /// This split with each pane, in child order, at least its entry of `minimums`.
  package func minimums(_ minimums: [Extent?]) -> Self {
    setting(\.minimum, minimums.isEmpty ? nil : .each(minimums))
  }
}
