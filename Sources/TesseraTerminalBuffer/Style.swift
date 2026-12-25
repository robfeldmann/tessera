import TesseraTerminalANSI

/// Display attributes for a terminal cell.
///
/// Style is limited to SGR attributes already represented by
/// `TesseraTerminalANSI.ControlSequence`, allowing the damage renderer to replay a complete
/// style at the start of any changed run.
public struct Style: Equatable, Sendable {
  /// The text foreground color.
  public var foreground: Color
  /// The text background color.
  public var background: Color
  /// The non-underline ECMA-48 text attributes.
  public var attributes: TextAttributes

  /// The semantic underline style, independent of `attributes`.
  public var underlineStyle: UnderlineStyle
  /// The underline color; `.default` resets it to the terminal default.
  public var underlineColor: Color

  /// Set on a cell that must draw otherwise where its fill is taken away, such as a half
  /// block beside a chip, and `nil` on a program's own content, whatever its glyph. A
  /// terminal shows nothing of it.
  package var fillEnd: FillEnd?

  /// The optional OSC 8 hyperlink associated with the cell text.
  public var hyperlink: Hyperlink?

  /// Creates a cell style with independently configurable text and underline styling.
  public init(
    foreground: Color = .default,
    background: Color = .default,
    attributes: TextAttributes = [],
    underlineStyle: UnderlineStyle = .none,
    underlineColor: Color = .default,
    hyperlink: Hyperlink? = nil
  ) {
    self.foreground = foreground
    self.background = background
    self.attributes = attributes
    self.underlineStyle = underlineStyle
    self.underlineColor = underlineColor
    self.hyperlink = hyperlink
  }
}

/// What a cell of a fill draws where the fill is taken away, as behind a modal layer.
package enum FillEnd: Sendable {
  /// Nothing: the cell is left blank.
  case blank
  /// Its own glyph, in bold: the inside of a pressed toggle, which only its fill would
  /// otherwise tell from a button that is off.
  case bold
  /// `]`, which closes a shape that `[` opens.
  case closingBracket
  /// Its own glyph in its own colour, on no fill: a cell of a picture that is clear in part.
  case ink
  /// `[`, for a shape that the fill alone would leave unseen.
  case openingBracket
  /// Itself: both of its colours are those of a picture.
  case picture
}

/// ECMA-48 SGR text attributes Tessera can currently encode.
public struct TextAttributes: Equatable, OptionSet, Sendable {
  public static let bold = Self(rawValue: 1 << 0)
  public static let dim = Self(rawValue: 1 << 1)
  public static let italic = Self(rawValue: 1 << 2)
  public static let reverse = Self(rawValue: 1 << 3)
  public static let strikethrough = Self(rawValue: 1 << 4)

  public let rawValue: UInt8

  public init(rawValue: UInt8) {
    self.rawValue = rawValue
  }
}
