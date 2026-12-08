import Tessera
@_spi(Kinds) import TesseraWidgets

/// The kinds whose names the core also uses, spelled bare in a file that imports both
/// `Tessera` and the kinds: this file stops compiling when such a spelling stops building
/// the kind.
enum KindNames {
  /// A string, literal or not, builds the `text` kind, with or without a modifier.
  static func texts(_ string: String) -> [TesseraWidgets.Text] {
    [Text("text"), Text(string), Text("text").lineLimit(2)]
  }

  /// A string literal in a view builder builds the `text` kind.
  static func builtText() -> TupleView<TesseraWidgets.Text> {
    built { Text("text") }
  }

  /// `Spacer()` builds the `spacer` kind; the core's spacer takes a minimum length.
  static func spacers() -> (TesseraWidgets.Spacer, TesseraLayout.Spacer) {
    (Spacer(), Spacer(minLength: 1))
  }

  private static func built<Content: View>(
    @ViewBuilder _ content: () -> Content
  ) -> Content {
    content()
  }
}
