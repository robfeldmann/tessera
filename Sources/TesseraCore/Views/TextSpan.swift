import TesseraTerminalBuffer

/// A styled run of text inside one ``Text``.
///
/// A `Text` built from several spans measures, truncates, and draws them as one line: the
/// spans join in order, graphemes are found over the joined string, and each grapheme draws
/// in the style of the span that holds its first scalar. A string literal is a span with no
/// style, so `Text(TextSpan("prod", style: bold), " is live")` holds two spans.
public struct TextSpan: Equatable, ExpressibleByStringInterpolation, Sendable {
  /// The span's text.
  public var content: String

  /// The style of every grapheme that starts in this span.
  public var style: Style

  /// Creates a span of `content` drawn in `style`.
  public init(_ content: String, style: Style = Style()) {
    self.content = content
    self.style = style
  }

  /// Creates an unstyled span from a string literal.
  public init(stringLiteral value: String) {
    self.init(value)
  }
}
