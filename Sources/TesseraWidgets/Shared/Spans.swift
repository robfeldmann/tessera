import TesseraCore
import TesseraTerminalBuffer

/// Text a person reads, as styled runs: the value of a prop such as a card's title.
@_spi(Kinds)
public struct Spans: Equatable, ExpressibleByStringInterpolation, PropValue, Sendable {
  package static var propKinds: PropKinds { .spans }

  /// The runs, in order.
  public var runs: [TextSpan]

  package var descriptionValue: DescriptionValue { .spans(runs) }

  /// The runs' text joined, without their styles.
  public var plainText: String {
    runs.count == 1 ? runs[0].content : runs.map(\.content).joined()
  }

  /// The name a person reads for these spans: the runs' text without its `icon` runs, whose
  /// codepoints are glyphs and no part of a name, and without the blanks that lead it once
  /// an icon led the text.
  package var labelText: String {
    runs.labelText
  }

  /// Text of `runs`, in order.
  public init(_ runs: [TextSpan]) {
    self.runs = runs
  }

  /// Text of one plain run of `value`.
  public init(stringLiteral value: String) {
    self.init([TextSpan(value)])
  }
}

extension TextSpan {
  /// What an `icon` span draws in `charset`, without the gap after it: the glyph of the
  /// icon its first codepoint names among the listed icons, and for a codepoint no listed
  /// icon names, the codepoint itself under a Nerd Font and nothing in any other charset.
  func drawnIcon(in charset: Charset) -> String {
    guard let scalar = content.unicodeScalars.first else {
      return ""
    }
    guard let name = IconName(nerdFont: scalar) else {
      return charset == .nerdFont ? content : ""
    }
    let glyph = name.glyph(in: charset)
    return glyph.endsInGap ? String(glyph.text.dropLast()) : glyph.text
  }
}

extension Array where Element == TextSpan {
  /// The runs' text as a name: see ``Spans/labelText``.
  package var labelText: String {
    guard contains(where: { $0.form == .icon }) else {
      return map(\.content).joined()
    }
    let text = filter { $0.form != .icon }.map(\.content).joined()
    return first?.form == .icon ? String(text.drop { $0 == " " }) : text
  }
}

/// A value a prop that takes text accepts: a string, a span, a list of spans, or ``Spans``.
@_spi(Kinds) public protocol SpansConvertible {
  /// This value as styled runs.
  var spans: Spans { get }
}

extension Spans: SpansConvertible {
  @_spi(Kinds) public var spans: Spans { self }
}

@_spi(Kinds) extension String: SpansConvertible {
  @_spi(Kinds) public var spans: Spans { Spans([TextSpan(self)]) }
}

@_spi(Kinds) extension Substring: SpansConvertible {
  @_spi(Kinds) public var spans: Spans { Spans([TextSpan(String(self))]) }
}

@_spi(Kinds) extension TextSpan: SpansConvertible {
  @_spi(Kinds) public var spans: Spans { Spans([self]) }
}

@_spi(Kinds) extension Array: SpansConvertible where Element == TextSpan {
  @_spi(Kinds) public var spans: Spans { Spans(self) }
}

extension TextSpan {
  /// A run of `content` drawn as the style tokens `tokens` say, by the Text page's token
  /// table: a hue token takes the role of its name, `muted` and `dim` recede as `secondary`
  /// and `disabled`, and `strong` is bold `primary`. Tokens combine, attributes add up, and
  /// when two tokens set the colour the tone wins over `muted`, `dim`, `accent` and `link`,
  /// which win over `strong`, `title` and `num`. A name a theme gives a program token is
  /// the token the table maps it to, and any other token is plain.
  @_spi(Kinds)
  public init(_ content: String, tokens: [SpanToken]) {
    var resolved = SpanTokenStyle()
    for token in tokens {
      resolved.apply(token.name, content: content)
    }
    self.init(
      resolved.hidden ? "" : content, look: resolved.look.isPlain ? nil : resolved.look,
      form: resolved.form,
      style: resolved.style)
  }
}

extension SpanToken {
  /// The role a run of this token alone draws in, none for a token that sets no colour.
  package var role: StyleRole? {
    var resolved = SpanTokenStyle()
    resolved.apply(name, content: "")
    return resolved.look.role
  }
}

/// What a run's tokens add up to, token by token.
private struct SpanTokenStyle {
  /// The ranks of a look: a tone beats the neutral and accent roles, which beat the rest.
  private enum Rank: Int {
    case none, base, quiet, tone
  }

  /// The tokens a program's own names map to.
  private static let programTokens: [String: String] = [
    "syntaxKeyword": "info",
    "mdLink": "link",
    "toolDiffAdded": "ins",
    "thinkingXhigh": "error",
    "statusLinePath": "path",
    "mdCodeBlock": "mono",
    "bashMode": "warning",
    "toolTitle": "strong",
  ]

  var look: SpanLook {
    SpanLook(role: role, fill: fill)
  }
  var form: SpanForm?
  private var role: StyleRole?
  private var fill: SpanLook.Fill?
  var style = Style()
  var hidden = false
  private var rank = Rank.none

  mutating func apply(_ name: String, content: String) {
    switch name {
    case "muted": set(.role(.secondary), .quiet)
    case "dim": set(.role(.disabled), .quiet)
    case "strong", "title":
      set(.role(.primary), .base)
      style.attributes.insert(.bold)
    case "em": style.attributes.insert(.italic)
    case "accent": set(.role(.accent), .quiet)
    case "link":
      set(.role(.accent), .quiet)
      style.underlineStyle = .single
    case "mark": fill = .faint(.accent)
    case "typo": style.underlineStyle = .single
    case "success", "ins": set(.role(.success), .tone)
    case "warning": set(.role(.warning), .tone)
    case "error": set(.role(.error), .tone)
    case "info": set(.role(.info), .tone)
    case "pending": set(.role(.pending), .tone)
    case "code":
      set(.role(.warning), .quiet)
      fill = .surface
    case "num": set(.role(.syntaxConstant), .base)
    case "del":
      set(.role(.error), .tone)
      style.attributes.insert(.strikethrough)
    case "path": form = .path
    case "key":
      set(.role(.primary), .quiet)
      fill = .surface
      form = .keycap
    case "icon": form = .icon
    case "hide": hidden = true
    default:
      if let token = Self.programTokens[name] {
        apply(token, content: content)
      }
    }
  }

  private mutating func set(_ new: SpanLook, _ newRank: Rank) {
    guard newRank.rawValue >= rank.rawValue else {
      return
    }
    role = new.role
    rank = newRank
  }
}

/// How a styled range of text moves.
@_spi(Kinds) public enum SpanEffect: NamedOption {
  /// No effect.
  case none
  /// The range fades in and out.
  case pulse
  /// A highlight sweeps across the characters.
  case shimmer
}
