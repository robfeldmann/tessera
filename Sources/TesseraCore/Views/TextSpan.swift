import TesseraTerminalBuffer

/// A styled run of text inside one `Text`.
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

  /// How a kind that reads spans draws this one; ``TextRows`` draws the content as it is.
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

/// A role a span draws in, resolved from the environment's roles: a role's style, a fill,
/// or both, the fill kept whatever role the foreground takes.
package struct SpanLook: Equatable, Sendable {
  /// A fill behind a span's content.
  package enum Fill: Equatable, Sendable {
    /// The `surface` role's fill, where the tier has one.
    case surface
    /// The tinted fill of the role: a background where the tier paints one, and reverse
    /// video where it paints none.
    case faint(StyleRole)
  }

  /// The role whose foreground and attributes the span takes.
  package var role: StyleRole?

  /// The fill behind the span, kept beside any role.
  package var fill: Fill?

  /// Whether the look sets nothing.
  package var isPlain: Bool {
    role == nil && fill == nil
  }

  package init(role: StyleRole? = nil, fill: Fill? = nil) {
    self.role = role
    self.fill = fill
  }

  /// The role's whole style.
  package static func role(_ role: StyleRole) -> Self {
    Self(role: role)
  }

  /// This look's style in `roles`.
  package func style(in roles: StyleRoles) -> Style {
    var style = role.map { roles[$0] } ?? Style()
    switch fill {
    case nil:
      break
    case .surface:
      style = style.merging(roles[.surface])
    case .faint(let tint):
      let faint = roles.faint(tint)
      var fill = Style(background: faint.background, attributes: faint.attributes)
      if faint.background == .default, !faint.attributes.contains(.reverse) {
        fill.attributes.insert(.reverse)
      }
      style = style.merging(fill)
    }
    return style
  }
}

/// How a span's content is drawn by a kind that reads spans; ``TextRows`` draws the
/// content as written.
package enum SpanForm: Equatable, Sendable {
  /// A Nerd Font glyph and the blank cell after it.
  case icon
  /// A keycap: the content between a padding cell on each side.
  case keycap
  /// A mark: the content, or `ascii` in its place in an ASCII terminal.
  case mark(ascii: String)
  /// A path: the directories through the last `/` in `secondary`, the name as the span is.
  case path
}
