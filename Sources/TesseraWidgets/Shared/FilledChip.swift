import TesseraCore
import TesseraTerminalBuffer

extension Style {
  /// The style of the caps at the ends of a chip filled in this style: the fill's colour
  /// as a foreground, so a cap reads as the fill's own end. A fill painted by reverse video
  /// takes the colour it reverses, and a fill that paints nothing has no cap to draw: `nil`.
  var chipCaps: Style? {
    if attributes.contains(.reverse) {
      return Style(foreground: foreground)
    }
    if background != .default {
      return Style(foreground: background)
    }
    return nil
  }
}

/// The text of a cap: the glyph where the chip's fill gives it a colour, a blank cell where
/// the fill paints nothing for the cap to continue.
func capText(_ glyph: String, style: Style?) -> TextSpan {
  guard let style else {
    return TextSpan(" ")
  }
  return TextSpan(glyph, style: style)
}

/// The corners and the edge of the top and the bottom row of a tall filled tile, whose
/// quadrant glyphs round the fill: `▗▄▄▄▄▖` over `▝▀▀▀▀▘`.
enum TileEdges {
  /// The corners and the edge of the top row.
  static let top = (leading: "▗", edge: "▄", trailing: "▖")
  /// The corners and the edge of the bottom row.
  static let bottom = (leading: "▝", edge: "▀", trailing: "▘")
}
