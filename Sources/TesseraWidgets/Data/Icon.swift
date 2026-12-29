import TesseraCore
import TesseraTerminalBuffer

/// One icon from the surface's set (`icon`).
///
/// The icon draws its glyph in the charset in use: a Nerd Font glyph and its blank cell, or
/// a Unicode or ASCII glyph at its own width. It draws in the colour of its `tone` when it
/// has one, which wins over the text style around it, and in the current text colour when it
/// has none. An icon with no glyph in the charset draws nothing and takes no cell. Its least
/// width is its glyph's, so a row that is short of room never shrinks it.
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
        let tone = environment.commonProps.tone
        let style = tone.map { environment.styleRoles[$0.role] } ?? Style()
        TextRows(glyph.text, style: style).lineLimit(1)
          .frame(minWidth: .characters(glyph.cells))
      }
    }
  }

  /// The icon `name`.
  public init(_ name: IconName) {
    self.name = name
  }
}
