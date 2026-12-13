import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer

/// A label between two caps in its tone's colour (`badge`).
///
/// A badge is one row high and as wide as its label plus its two caps, and its label never
/// wraps: where the badge is offered less than that, the label ends in the truncation mark
/// inside the caps. The `accent`, `info`, `success`, `warning` and `error` tones fill the
/// badge solid, the `pending`, `muted` and `user` tones tint it, and `neutral` and no tone
/// fill it solid in `primary`. Without colour the label is reversed, bold for a solid tone,
/// and under ASCII the caps are brackets round a label with no fill.
@_spi(Kinds) public struct Badge: KindView {
  package static var role: String { "badge" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text)
    ]
  }

  /// The pill's text, plain.
  public var text: String

  public var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      let caps = CapShape.squared.caps(in: environment.charset)
      let looks = environment.kindLooks
      let tone = environment.commonProps.tone
      let isNeutral = tone == nil || tone == .neutral
      let role =
        isNeutral && looks.badgeNeutral == .secondary
        ? .secondary : tone?.role ?? .primary
      let isTinted = looks.badgeFill == .tinted || (tone?.isTinted ?? false)
      let fill = isTinted ? RoleFill.faint(role) : RoleFill.solid(role)
      let fillStyle = fill.style(in: roles)
      let labelStyle = caps.inFill ? fillStyle : roles[role]
      let capStyle = caps.inFill ? fillStyle.chipCaps : roles[role]
      HStack(spacing: 0) {
        TesseraCore.Text(capText(caps.leading, style: capStyle)).lineLimit(1)
        TesseraCore.Text(text, style: labelStyle).lineLimit(1)
        TesseraCore.Text(capText(caps.trailing, style: capStyle)).lineLimit(1)
      }
    }
  }

  /// A badge reading `text`.
  public init(_ text: String) {
    self.text = text
  }
}

extension Tone {
  /// Whether a badge in this tone is a tinted chip rather than a solid one.
  fileprivate var isTinted: Bool {
    switch self {
    case .muted, .pending, .user: true
    case .accent, .error, .info, .neutral, .success, .warning: false
    }
  }
}
