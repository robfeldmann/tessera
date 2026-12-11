private struct CharsetKey: EnvironmentKey {
  static let defaultValue = Charset.unicode
}

/// The family of glyphs views draw their marks, rules, and rings in.
///
/// Every glyph family reads one value, so a subtree switches its borders, rules, and marks
/// together. Each family has a form in every charset, and `ascii` draws only bytes up to
/// `0x7E`.
///
/// The environment value carries `unicode`, the default, or `ascii`; whatever hosts the view
/// tree sets it for the whole tree.
package enum Charset: Equatable, Hashable, Sendable {
  /// Glyphs from the printable ASCII range only.
  case ascii
  /// Box-drawing and symbol glyphs.
  case unicode
}

extension EnvironmentValues {
  /// The charset glyph families draw in. The default is ``Charset/unicode``.
  package var charset: Charset {
    get { self[CharsetKey.self] }
    set { self[CharsetKey.self] = newValue }
  }
}
