import TesseraCore

/// One TeX formula (`math`): inline by default, or as a display block.
@_spi(Kinds) public struct Math: KindView {
  package static var role: String { "math" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("tex", \.tex),
      KindProp("display", \.isDisplay),
    ]
  }

  /// The formula, without delimiters.
  public var tex: String
  /// Whether the formula is a centered display block rather than inline.
  public var isDisplay = false

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// The formula `tex`, without delimiters. One that does not typeset shows its source as
  /// an error.
  public init(_ tex: String) {
    self.tex = tex
  }

  /// This formula in display style, centered in the node's width, or inline. Display math
  /// drops blank lines, which would end the block.
  public func display(_ display: Bool = true) -> Self {
    setting(\.isDisplay, display)
  }
}
