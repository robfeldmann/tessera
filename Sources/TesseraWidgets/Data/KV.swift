import TesseraCore

/// A list of key and value pairs: a two-column grid, or one wrapping line (`kv`).
@_spi(Kinds) public struct KV: KindView {
  package static var role: String { "kv" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("layout", \.layout),
    ]
  }

  /// The pairs, in order.
  public var items: [KVItem]
  /// How the pairs are laid out.
  public var layout: KVLayout?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// The pairs `items` in order, in `layout`.
  public init(_ items: [KVItem], layout: KVLayout? = nil) {
    self.items = items
    self.layout = layout
  }
}
