import TesseraCore

/// Raw console output, escape codes and all, rendered the way a terminal renders it
/// (`ansi`). Color, text attributes and links apply, `\r` and backspace rewrite what came
/// before, and lines wrap again when the block changes width.
///
/// The string is handed to the surface unchanged.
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

  /// This output cut down to `lines` lines, faded where it stops and with a button to see
  /// all of it. The lines kept are the first ones, or the newest when ``follow(_:)`` is on.
  public func preview(lines: Int) -> Self {
    setting(\.preview, TextPreview(lines: lines))
  }

  /// This output following what is newest, or not. When its height is limited, it stays at
  /// the end as text arrives, unless the user scrolls elsewhere.
  public func follow(_ follow: Bool = true) -> Self {
    setting(\.follows, follow)
  }
}
