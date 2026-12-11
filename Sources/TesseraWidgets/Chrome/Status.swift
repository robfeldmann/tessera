import TesseraCore

/// A strip of segments along an edge, usually in the dock (`status`).
///
/// Children keep their order within a group: each goes in the left group, except a `Seg`
/// whose side is `SegSide.right`. While the segments' widths exceed the row, the `Seg` with
/// the lowest priority is dropped.
@_spi(Kinds) public struct Status<Content: View>: KindView {
  package static var role: String { "status" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [KindProp("transparent", \.isTransparent)]
  }

  /// Whether the strip has no fill, so it shows what is behind it.
  public var isTransparent = false

  private let content: Content

  public var body: some View {
    FallbackBox(Self.role) {
      Slot(content)
    }
  }

  /// A strip of `content`.
  public init(@ViewBuilder content: () -> Content) {
    self.content = content()
  }

  /// This strip with no fill, so it shows what is behind it.
  public func transparent(_ transparent: Bool = true) -> Self {
    setting(\.isTransparent, transparent)
  }
}
