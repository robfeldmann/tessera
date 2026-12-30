import Tessera
@_spi(Kinds) import TesseraWidgets

/// The kinds whose names the core also uses, spelled bare in a file that imports both
/// `Tessera` and the kinds: this file stops compiling when such a spelling stops building
/// the kind.
enum KindNames {
  /// A string, literal or not, builds the `text` kind, with or without a modifier.
  static func texts(_ string: String) -> [Text] {
    [Text("text"), Text(string), Text("text").lineLimit(2)]
  }

  /// A string literal in a view builder builds the `text` kind.
  static func builtText() -> TupleView<Text> {
    built { Text("text") }
  }

  /// The `spacer` kind is the layout's `Spacer`, flexible or of a set size.
  static func spacers() -> (Spacer, Spacer) {
    (Spacer(minLength: 1), Spacer(.md))
  }

  private static func built<Content: View>(
    @ViewBuilder _ content: () -> Content
  ) -> Content {
    content()
  }
}
