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

  /// The name a person reads for these spans, `nil` when there is none: the runs' text
  /// without its `icon` and `mark` runs and the blanks around them.
  package var labelText: String? {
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

  /// The text a kind draws these spans with in `charset` where it takes one style for all
  /// of them, as a tab does.
  func drawnText(in charset: Charset, wording: Wording) -> String {
    runs.drawnInRow(in: charset, wording: wording).map(\.content).joined()
  }
}

extension String {
  /// This text without its private-use characters outside a Nerd Font, where they draw
  /// nothing.
  func withoutPrivateUse(in charset: Charset) -> String {
    guard charset != .nerdFont,
      unicodeScalars.contains(where: { (0xE000...0xF8FF).contains($0.value) })
    else {
      return self
    }
    var scalars = Self.UnicodeScalarView()
    scalars.append(
      contentsOf: unicodeScalars.filter { !(0xE000...0xF8FF).contains($0.value) })
    return String(scalars)
  }
}

extension TextSpan {
  /// Whether the span draws a sign, an icon or a mark, that is no part of a name.
  fileprivate var isLeftOutOfNames: Bool {
    switch form {
    case .icon, .mark: true
    case .keycap, .path, nil: false
    }
  }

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

/// The ids the key table names, which spell as their glyph or word in a keycap.
private let namedKeys = Set(KeyGlyph.ids)

/// A run of spans drawn as a ``Text`` draws them in the charset of the environment it sits
/// in, so that a kind places it where it holds spans and its width follows the drawn text.
/// A view around it copies the words without the icons and marks.
struct DrawnText: View {
  let spans: [TextSpan]

  var body: some View {
    EnvironmentReader { environment in
      TextRows(
        spans.drawnAsText(in: environment.charset, wording: environment.wording)
      )
      .copied(as: spans.labelText ?? "")
    }
  }

  init(_ spans: [TextSpan]) {
    self.spans = spans
  }
}

extension Array where Element == TextSpan {
  /// The name a person reads for these runs, `nil` when there is none. With no `icon` or
  /// `mark` run it is the runs' text as written. Otherwise those runs, which are signs and
  /// no part of a name, are left out; the blanks on both sides of a left-out run become
  /// one, or none when there were none, and the name is trimmed at both ends. A name that
  /// is empty is no name.
  package var labelText: String? {
    var name = ""
    if contains(where: \.isLeftOutOfNames) {
      var gap = false
      var blank = false
      for run in self {
        if run.isLeftOutOfNames {
          if !gap {
            blank = false
          }
          blank = blank || name.last == " "
          while name.last == " " { name.removeLast() }
          gap = true
          continue
        }
        var text = Substring(run.content)
        if gap {
          blank = blank || text.first == " "
          text = text.drop { $0 == " " }
          guard !text.isEmpty else {
            continue
          }
          if blank, !name.isEmpty { name += " " }
          gap = false
        }
        name += text
      }
      while name.last == " " { name.removeLast() }
      name = String(name.drop { $0 == " " })
    } else {
      name = map(\.content).joined()
    }
    return name.isEmpty ? nil : name
  }

  /// The keycap text of `content`: a `+`-joined chord with no spaces spelled key by key by
  /// the key table, any other text as written. In ASCII a chord with a named key keeps its
  /// `+`.
  private static func chord(
    _ content: String, in charset: Charset, wording: Wording
  ) -> String {
    guard !content.contains(" ") else {
      return content
    }
    let parts = content.split(separator: "+", omittingEmptySubsequences: false)
      .map(String.init)
    let isNamed = parts.contains { namedKeys.contains($0.lowercased()) }
    let separator = charset == .ascii && isNamed ? "+" : ""
    return parts.map { KeyGlyph.label($0, in: charset, wording: wording) }
      .joined(separator: separator)
  }

  /// The spans as ``Text`` draws them in `charset`, which is how a kind draws a run of
  /// spans that is not a row of a table or a list: a keycap spelled by its chord and padded, with the keys' names in
  /// `wording`.
  func drawnAsText(
    in charset: Charset, wording: Wording, keepsPrivateUse: Bool = false
  ) -> [TextSpan] {
    drawn(in: charset, keepsPrivateUse: keepsPrivateUse) {
      Keycap.padded(Self.chord($0, in: charset, wording: wording))
    }
  }

  /// The spans as a kind draws them in `charset`, one rule for every kind that writes
  /// spans:
  ///
  /// - an `icon` span is the glyph it names, followed by a gap of one blank cell, which is
  ///   the space the next span starts with when it starts with one, and none when the icon
  ///   ends the spans or the next text starts a new line; both keep the form `icon`, so a
  ///   kind can tell the cells an icon owns;
  /// - a `mark` span's text is its ASCII form in ASCII;
  /// - a `path` span is split at its last `/`, the directories in `secondary`; the
  ///   directories keep the form `path`;
  /// - a plain span loses its private-use characters outside a Nerd Font, unless
  ///   `keepsPrivateUse` is set;
  /// - a `key` span's text is what `keycap` makes of it, as the kind draws its keycaps.
  func drawn(
    in charset: Charset, keepsPrivateUse: Bool = false, keycap: (String) -> String
  ) -> [TextSpan] {
    var drawn: [TextSpan] = []
    var isGapDrawn = false
    for (index, span) in enumerated() {
      var span = span
      if isGapDrawn {
        isGapDrawn = false
        span.content.removeFirst()
        if span.content.isEmpty {
          continue
        }
      }
      switch span.form {
      case .keycap:
        var cap = span
        cap.content = keycap(span.content)
        drawn.append(cap)
      case .mark(let ascii):
        if charset == .ascii {
          span.content = ascii
        }
        drawn.append(span)
      case .icon:
        var icon = span
        icon.content = span.drawnIcon(in: charset)
        guard !icon.content.isEmpty else {
          break
        }
        drawn.append(icon)
        guard
          let following = indices.dropFirst(index + 1).first(where: {
            !self[$0].content.isEmpty
          }), self[following].content.first?.isNewline == false
        else {
          break
        }
        var gap = TextSpan(" ", style: span.style)
        if following == index + 1, self[following].content.hasPrefix(" ") {
          // The next span's leading space is the gap, in the look of that span.
          gap = self[following]
          gap.content = " "
          isGapDrawn = true
        }
        gap.form = .icon
        drawn.append(gap)
      case .path:
        let path = span.content.withoutPrivateUse(in: charset)
        guard let slash = path.lastIndex(of: "/") else {
          var name = span
          name.content = path
          name.form = nil
          drawn.append(name)
          break
        }
        let end = path.index(after: slash)
        var directories = span
        directories.content = String(path[..<end])
        directories.look = .role(.secondary)
        var name = span
        name.content = String(path[end...])
        name.form = nil
        drawn.append(directories)
        if !name.content.isEmpty {
          drawn.append(name)
        }
      case nil:
        var plain = span
        if !keepsPrivateUse {
          plain.content = span.content.withoutPrivateUse(in: charset)
        }
        drawn.append(plain)
      }
    }
    return drawn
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
  /// A mark such as a status dot: `content`, and `ascii` in its place in an ASCII
  /// terminal, which cannot show it, both drawn as `tokens` say. Give the two forms the
  /// same width, so that a row lines up alike in both. A kind that reads spans draws the
  /// ASCII form; `TextRows` draws `content` as written, and a described page, which an
  /// app's view is lowered to, keeps no ASCII form. A mark is no part of the name a row or
  /// a label gives readers and scripts, in any terminal: a row of `● api` is named `api`.
  @_spi(Kinds)
  public init(_ content: String, ascii: String, tokens: [SpanToken] = []) {
    self.init(content, tokens: tokens)
    // A hidden mark has no form to draw in either terminal.
    form = .mark(ascii: self.content.isEmpty ? "" : ascii)
  }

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
