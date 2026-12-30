import TesseraCore
@_spi(Kinds) import TesseraLayout

/// Shows a keyboard shortcut, drawing every key of it as a cap of its own (`kbd`).
///
/// A cap is the key's glyph with one cell of padding on each side, in the keycap style.
/// Neighbouring caps are one cell apart, and a row too narrow for all of them continues on
/// the next, never splitting a cap.
///
/// It binds nothing: the program handles those keys itself, and they work the same with no
/// `KeyCaps` on screen.
@_spi(Kinds) public struct KeyCaps: KindView {
  package static var role: String { "kbd" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("keys", \.keys)
    ]
  }

  /// The keys, in order.
  public var keys: [String]

  public var body: some View {
    HStack(spacing: .xs) {
      ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
        Keycap(key: key)
      }
    }.wrap()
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
