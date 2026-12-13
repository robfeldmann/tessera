import TesseraCore

/// One icon from the surface's set (`icon`).
///
/// The icon draws its glyph in the charset in use and the current text colour: a Nerd Font
/// glyph and its blank cell, or a Unicode or ASCII glyph at its own width. An icon with no
/// glyph in the charset draws nothing and takes no cell. Its least width is its glyph's, so
/// a row that is short of room never shrinks it.
@_spi(Kinds) public struct Icon: KindView {
  package static var role: String { "icon" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("name", \.name)
    ]
  }

  /// The icon.
  public var name: IconName

  public var body: some View {
    EnvironmentReader { environment in
      let glyph = name.glyph(in: environment.charset)
      if !glyph.isNone {
        TesseraCore.Text(glyph.text).lineLimit(1)
          .frame(minWidth: .characters(glyph.cells))
      }
    }
  }

  /// The icon `name`.
  public init(_ name: IconName) {
    self.name = name
  }
}
