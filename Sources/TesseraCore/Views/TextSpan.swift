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

  /// The role the span draws in, resolved from the environment under `style`.
  package var look: SpanLook?

  /// How a kind that reads spans draws this one; `Text` draws the content as it is.
  package var form: SpanForm?

  /// Creates a span of `content` drawn in `style`.
  public init(_ content: String, style: Style = Style()) {
    self.content = content
    self.style = style
  }

  /// Creates a span of `content` drawn in `look`'s role, then `style` over it.
  package init(
    _ content: String, look: SpanLook?, form: SpanForm? = nil, style: Style = Style()
  ) {
    self.init(content, style: style)
    self.look = look
    self.form = form
  }

  /// Creates an unstyled span from a string literal.
  public init(stringLiteral value: String) {
    self.init(value)
  }
}

extension TextSpan {
  /// The style the span draws in: its look's style from `roles`, then its own style over it.
  package func resolvedStyle(in roles: StyleRoles) -> Style {
    guard let look else {
      return style
    }
    return look.style(in: roles).merging(style)
  }
}

/// A role a span draws in, resolved from the environment's roles.
package enum SpanLook: Equatable, Sendable {
  /// The tinted fill of the role, with no foreground.
  case faint(StyleRole)
  /// The foreground and attributes of the first role on the background of the second.
  case on(StyleRole, fill: StyleRole)
  /// The role's whole style.
  case role(StyleRole)

  /// This look's style in `roles`.
  package func style(in roles: StyleRoles) -> Style {
    switch self {
    case .role(let role):
      return roles[role]
    case .faint(let role):
      var style = roles.faint(role)
      style.foreground = .default
      return style
    case .on(let role, let fill):
      var style = roles[role]
      style.background = roles[fill].background
      return style
    }
  }
}

/// How a span's content is drawn by a kind that reads spans; core `Text` draws the content
/// as written.
package enum SpanForm: Equatable, Sendable {
  /// A Nerd Font glyph and the blank cell after it.
  case icon
  /// A keycap: the content between a padding cell on each side.
  case keycap
  /// A path: the directories through the last `/` in `secondary`, the name as the span is.
  case path
}
