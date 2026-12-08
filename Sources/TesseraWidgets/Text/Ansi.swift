import TesseraCore

/// A program's output as a terminal would show it (`ansi`): colors and styles,
/// hyperlinks, carriage returns and backspaces, in a mini terminal that reflows at the
/// block's width.
///
/// The text goes out as it arrives, escape sequences included.
@_spi(Kinds) public struct Ansi: KindView {
  package static var role: String { "ansi" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("cols", \.cols),
      KindProp("preview", \.preview),
      KindProp("follow", \.follows),
    ]
  }

  /// The output, with its escape sequences.
  public var text: String
  /// The most columns a line takes before it wraps.
  public var cols: Int?
  /// The lines shown before the rest is folded behind a button.
  public var preview: TextPreview?
  /// Whether the output keeps its tail in view.
  public var follows = false

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// Output of `text`, with its escape sequences.
  public init(_ text: String) {
    self.text = text
  }

  /// This output wrapped at `columns` at the most, when the block is wider.
  public func cols(_ columns: Int) -> Self {
    setting(\.cols, columns)
  }

  /// This output clamped to its first `lines` lines under a fade, with a button that
  /// expands it; with ``follow(_:)``, the last `lines` lines.
  public func preview(lines: Int) -> Self {
    setting(\.preview, TextPreview(lines: lines))
  }

  /// This output keeping its tail in view, or not: a block with a greatest height stays
  /// scrolled to the bottom until the person scrolls away.
  public func follow(_ follow: Bool = true) -> Self {
    setting(\.follows, follow)
  }
}
