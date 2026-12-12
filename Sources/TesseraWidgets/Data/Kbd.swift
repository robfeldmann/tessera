import TesseraCore
import TesseraLayout

/// A key combination as keycaps, one per key (`kbd`).
///
/// Each key is a keycap, its glyph between two padding cells in the keycap style, and
/// keycaps sit one cell apart, breaking between keycaps when they do not fit on one row.
///
/// Display only: the keys reach the program's own key handler whether or not a `Kbd`
/// shows them.
@_spi(Kinds) public struct Kbd: KindView {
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
    KindStack(
      .horizontal, spacing: .xs, alignment: nil, justification: nil, wraps: true,
      content: ForEach(Array(keys.enumerated()), id: \.offset) { _, key in
        Keycap(key: key)
      }
    )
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

/// One key of a ``Kbd``: its glyph with one padding cell each side, in the keycap style.
private struct Keycap: View {
  let key: String

  var body: some View {
    EnvironmentReader { environment in
      TesseraCore.Text(
        " \(KeyGlyph.label(key, in: environment.charset)) ",
        style: environment.styleRoles.keycap
      )
      .lineLimit(1)
    }
  }
}
