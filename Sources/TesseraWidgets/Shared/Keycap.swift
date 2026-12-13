import TesseraCore

/// A key drawn as a keycap: its label with one padding cell each side. `kbd` draws each key
/// of a combination as a ``Keycap``, and a text's `key` span draws its content through
/// ``Keycap/padded(_:)``, so both pad a cap the same way.
package struct Keycap: View {
  /// The key's id, spelled by the key table in the environment's charset.
  package let key: String

  package var body: some View {
    EnvironmentReader { environment in
      TesseraCore.Text(
        Self.padded(
          KeyGlyph.label(
            key, in: environment.charset, asciiWords: environment.kindLooks.kbdAsciiWords)
        ),
        style: environment.styleRoles.keycap
      )
      .lineLimit(1)
    }
  }

  package init(key: String) {
    self.key = key
  }

  /// `label` with one padding cell each side.
  package static func padded(_ label: String) -> String {
    " \(label) "
  }
}
