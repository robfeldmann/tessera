import TesseraCore

/// A row of tiles, each a label, a large value and a line under it (`stats`).
@_spi(Kinds) public struct Stats: KindView {
  package static var role: String { "stats" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items)
    ]
  }

  /// The tiles, in order.
  public var items: [StatsItem]

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// The tiles `items` in order.
  public init(_ items: [StatsItem]) {
    self.items = items
  }
}
