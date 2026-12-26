import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer

extension Style {
  /// The style of the caps at the ends of a chip filled in this style: the fill's colour
  /// as a foreground, so a cap reads as the fill's own end, and goes where the fill goes.
  /// A fill painted by reverse video takes the colour it reverses, and a fill that paints
  /// nothing has no cap to draw: `nil`.
  var chipCaps: Style? {
    let isReversed = attributes.contains(.reverse)
    guard isReversed || background != .default else {
      return nil
    }
    var caps = Style(foreground: isReversed ? foreground : background)
    caps.fillEnd = .blank
    return caps
  }

  /// This cap style drawing `end` where the fill is taken away. The one chosen of several
  /// ends in brackets there, which still tell the choice the fill told.
  func ending(_ end: FillEnd) -> Style {
    var style = self
    style.fillEnd = end
    return style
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

extension RowLine {
  /// `text` between the squared caps, filled by `fill`; brackets in `role` in ASCII. A chip
  /// that `isChosen` among others keeps brackets where the fill is taken away.
  static func capped(
    _ text: String, fill: RoleFill, role: StyleRole, isChosen: Bool = false,
    in environment: EnvironmentValues
  ) -> RowLine {
    capped(
      text, fillStyle: fill.style(in: environment.styleRoles), role: role,
      isChosen: isChosen, in: environment)
  }

  /// `text` between the squared caps in `fillStyle`, a blank for each line end; brackets in
  /// `role` in ASCII.
  static func capped(
    _ text: String, fillStyle: Style, role: StyleRole, isChosen: Bool = false,
    in environment: EnvironmentValues
  ) -> RowLine {
    let roles = environment.styleRoles
    let caps = CapShape.squared.caps(in: environment.charset)
    let labelStyle = caps.inFill ? fillStyle : roles[role]
    let capStyle = caps.inFill ? fillStyle.chipCaps : roles[role]
    // A fill that paints nothing leaves a blank cell, which is a bracket just the same
    // where the chip is chosen.
    let leading = isChosen ? (capStyle ?? Style()).ending(.openingBracket) : capStyle
    let trailing = isChosen ? (capStyle ?? Style()).ending(.closingBracket) : capStyle
    var line = RowLine()
    line.append(capText(caps.leading, style: capStyle).content, leading ?? Style())
    line.append(text.onOneRow, labelStyle)
    line.append(capText(caps.trailing, style: capStyle).content, trailing ?? Style())
    return line
  }
}

extension Tone? {
  /// The fill of a badge in this tone: a tint for the quiet tones, else solid.
  var badgeFill: RoleFill {
    switch self {
    case .muted?, .pending?, .user?: .faint(self?.role ?? .primary)
    case .accent?, .error?, .info?, .neutral?, .success?, .warning?, nil:
      .solid(self?.role ?? .primary)
    }
  }
}
