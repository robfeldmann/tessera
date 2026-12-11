import TesseraCore

/// A key combination as keycaps, one per key (`kbd`).
///
/// Display only: the keys reach the program's own key handler whether or not a `Kbd`
/// shows them.
@_spi(Kinds) public struct Kbd: KindView {
  package static var role: String { "kbd" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("keys", \.keys)
    ]
  }

  /// The keys, in order.
  public var keys: [String]

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// Keycaps for `keys`, in order.
  public init(_ keys: [String]) {
    self.keys = keys
  }

  /// Keycaps for the keys `first` and `more`, in order.
  public init(_ first: String, _ more: String...) {
    self.init([first] + more)
  }
}
