import TesseraCore
import TesseraLayout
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

extension RowLine {
  /// `text` between the squared caps, filled by `fill`; brackets in `role` in ASCII.
  static func capped(
    _ text: String, fill: RoleFill, role: StyleRole, in environment: EnvironmentValues
  ) -> RowLine {
    capped(
      text, fillStyle: fill.style(in: environment.styleRoles), role: role,
      in: environment)
  }

  /// `text` between the squared caps in `fillStyle`; brackets in `role` in ASCII.
  static func capped(
    _ text: String, fillStyle: Style, role: StyleRole, in environment: EnvironmentValues
  ) -> RowLine {
    let roles = environment.styleRoles
    let caps = CapShape.squared.caps(in: environment.charset)
    let labelStyle = caps.inFill ? fillStyle : roles[role]
    let capStyle = caps.inFill ? fillStyle.chipCaps : roles[role]
    var line = RowLine()
    line.append(capText(caps.leading, style: capStyle).content, capStyle ?? Style())
    line.append(text, labelStyle)
    line.append(capText(caps.trailing, style: capStyle).content, capStyle ?? Style())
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
