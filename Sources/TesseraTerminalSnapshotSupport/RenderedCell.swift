import TesseraTerminalANSI

/// A visible terminal cell reconstructed by the virtual terminal.
public struct RenderedCell: Equatable, Sendable {
  public static let blank = Self(
    character: " ",
    foreground: .default,
    background: .default,
    bold: false,
    dim: false,
    italic: false,
    reverse: false,
    strikethrough: false,
    underlineStyle: .none,
    underlineColor: .default,
    hyperlinkURI: nil
  )

  /// All the text the terminal holds in the cell. It is one character unless the terminal
  /// keeps together what Swift counts as several, such as `a` and a zero width space.
  package let text: String

  /// The first character of the cell's text.
  public var character: Character {
    text.first ?? " "
  }

  public let foreground: RenderedColor
  public let background: RenderedColor
  public let bold: Bool
  public let dim: Bool
  public let italic: Bool
  public let reverse: Bool
  public let strikethrough: Bool
  public let underlineStyle: UnderlineStyle
  public let underlineColor: RenderedColor
  public let hyperlinkURI: String?

  public init(
    character: Character,
    foreground: RenderedColor,
    background: RenderedColor,
    bold: Bool,
    dim: Bool,
    italic: Bool,
    reverse: Bool,
    strikethrough: Bool,
    underlineStyle: UnderlineStyle = .none,
    underlineColor: RenderedColor = .default,
    hyperlinkURI: String? = nil
  ) {
    self.init(
      text: String(character),
      foreground: foreground,
      background: background,
      bold: bold,
      dim: dim,
      italic: italic,
      reverse: reverse,
      strikethrough: strikethrough,
      underlineStyle: underlineStyle,
      underlineColor: underlineColor,
      hyperlinkURI: hyperlinkURI)
  }

  package init(
    text: String,
    foreground: RenderedColor,
    background: RenderedColor,
    bold: Bool,
    dim: Bool,
    italic: Bool,
    reverse: Bool,
    strikethrough: Bool,
    underlineStyle: UnderlineStyle,
    underlineColor: RenderedColor,
    hyperlinkURI: String?
  ) {
    self.text = text
    self.foreground = foreground
    self.background = background
    self.bold = bold
    self.dim = dim
    self.italic = italic
    self.reverse = reverse
    self.strikethrough = strikethrough
    self.underlineStyle = underlineStyle
    self.underlineColor = underlineColor
    self.hyperlinkURI = hyperlinkURI
  }
}
