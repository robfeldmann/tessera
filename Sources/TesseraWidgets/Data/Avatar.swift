import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer

/// A little tile that stands for someone or something: a person, a bot, a team, a company
/// or a project. It shows initials or an icon, and can carry a mark that says how that one
/// is doing.
///
/// ```swift
/// Avatar("Ada Lovelace").status(.success)
/// ```
///
/// The initials of a name of several words are the first characters of its first and last
/// words; those of one word are its first two characters. Punctuation is skipped, and so
/// are ASCII symbols such as `<` and `~`, except as the second character of a name of one
/// word, so `C++` reads `C+`. A tile with no initials shows the `user` icon.
///
/// A tile is one row high, and three at ``ControlSize/lg``. It takes the
/// width of what it shows and does not shrink: a view too narrow for it cuts it at the
/// edge. Under the ASCII charset a tile is `[AL]` at every size.
public struct Avatar: KindView {
  package static var role: String { "avatar" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("text", \.text),
      KindProp("seed", \.seed),
      KindProp("icon", \.icon),
      KindProp("blob", \.blob),
      KindProp("controlSize", \.controlSize),
      KindProp("status", \.status),
    ]
  }

  /// Whether the avatar stands for a bot, an organization or a repository, rather than a
  /// person or a model vendor.
  @_spi(Kinds) public var isSquare = false
  /// Who or what this is.
  @_spi(Kinds) public var text: String?
  /// The stable id the avatar stands for; it draws nothing, since every tile has the same
  /// fill.
  @_spi(Kinds) public var seed: String?
  /// A symbol or a provider's mark that replaces the initials.
  @_spi(Kinds) public var icon: IconName?
  /// The id a host knows its picture by.
  @_spi(Kinds) public var blob: String?
  /// The avatar's size, `nil` for the standard one.
  @_spi(Kinds) public var controlSize: ControlSize?
  /// The tone of the status mark in the cell after the tile.
  @_spi(Kinds) public var status: Tone?

  /// The look the avatar is sent as, `nil` for a circle.
  package var variant: AvatarVariant? {
    isSquare ? .square : nil
  }

  public var body: some View {
    AvatarTile(
      face: .person(text: text, icon: icon), variant: variant ?? .circle,
      size: controlSize ?? .md, status: status)
  }

  /// An avatar for someone or something.
  ///
  /// - Parameters:
  ///   - name: Who it stands for, which the tile shows the initials of.
  ///   - icon: A symbol drawn in place of the initials. Where the charset has no form of it
  ///     that fits the tile, as for most symbols under ASCII, the tile shows the name's
  ///     initials, or with no name those of the symbol's own name: `.check` reads `[CH]`.
  public init(_ name: String? = nil, icon: IconName? = nil) {
    self.text = name
    self.icon = icon
  }

  /// An avatar with what a host takes besides: `seed`, a stable id with no visible effect,
  /// and `blob`, which names a picture that cells do not draw.
  @_spi(Kinds) public init(
    _ name: String? = nil, seed: String?, icon: IconName? = nil, blob: String? = nil
  ) {
    self.init(name, icon: icon)
    self.seed = seed
    self.blob = blob
  }

  /// This avatar standing for a bot, a team or a project when `square` is true, its
  /// initials as written. Without it an avatar stands for a person or the maker of a model,
  /// and its initials are in capitals and bold.
  public func square(_ square: Bool = true) -> Self {
    setting(\.isSquare, square)
  }

  /// This avatar at `size`: `.xs` is the initials on their fill with no ends, `.sm` adds
  /// the ends, `.md`, the standard size, adds a blank on each side of the initials, and
  /// `.lg` is three rows high. Under the ASCII charset every size is `[AL]`.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size)
  }

  /// This avatar with a mark after its tile that says how that one is doing, `nil` for no
  /// mark.
  ///
  /// Each tone has a mark of its own, so a status reads without color: `.success`,
  /// `.warning`, `.error`, `.info` and `.pending` draw their icons; `.accent` draws `●`,
  /// `.user` `◆`, `.neutral` `○` and `.muted` `◌`.
  public func status(_ status: Tone?) -> Self {
    setting(\.status, status)
  }
}

/// What a tile shows on its fill.
package enum AvatarFace: Equatable, Sendable {
  /// What a stack says of the avatars it leaves out, such as `+3`.
  case overflow(String)
  /// The icon, else the initials of `text`, else the initials of the icon's name, else the
  /// `user` icon.
  case person(text: String?, icon: IconName?)

  /// The initials of `name`: the first character of its first word and of its last, or
  /// the first two of its only word. Punctuation, characters that take no cell, and ASCII
  /// symbols that would lead a word's initials are skipped. Nil when nothing is left.
  private static func initials(of name: String) -> String? {
    let words = name.split(whereSeparator: \.isWhitespace).compactMap { word in
      let shown = word.lazy
        .filter { !$0.isPunctuation && cellWidth(of: String($0)) > 0 }
        .drop { $0.isASCII && $0.isSymbol }
        .prefix(2)
      return shown.isEmpty ? nil : String(shown)
    }
    guard let first = words.first else {
      return nil
    }
    guard words.count > 1, let last = words.last else {
      return first
    }
    return String(first.prefix(1) + last.prefix(1))
  }

  /// The face's text in `charset` and whether it is initials, which a circle upper-cases.
  func content(in charset: Charset) -> (text: String, isInitials: Bool) {
    switch self {
    case .overflow(let text):
      return (text, false)
    case .person(let text, let icon):
      if let icon {
        let glyph = icon.glyph(in: charset)
        if charset == .ascii {
          // A tile is `[xx]` under ASCII: a glyph of one cell takes a blank after it, one of
          // two cells fills the tile, and a wider one gives way to initials.
          if (1...2).contains(glyph.cells) {
            return (glyph.cells == 1 ? glyph.text + " " : glyph.text, false)
          }
        } else if !glyph.isNone {
          return (glyph.beforeLabel, false)
        }
      }
      if let initials = text.flatMap(Self.initials(of:)) {
        return (initials, true)
      }
      if let initials = icon.flatMap({ Self.initials(of: $0.nameForInitials) }) {
        return (initials, true)
      }
      return (IconName.user.glyph(in: charset).beforeLabel, false)
    }
  }
}

extension IconName {
  /// The name a tile with no glyph for this icon takes its initials from: the id of a
  /// program, a provider or a Material icon, else the name of the icon.
  fileprivate var nameForInitials: String {
    switch self {
    case .app(let id), .material(let id), .provider(let id): id
    default: String(describing: self)
    }
  }
}

/// A tile of an avatar or an avatar stack: a face on a `faint(secondary)` fill between
/// half-block caps, with the status mark after it.
package struct AvatarTile: View {
  /// What the tile shows.
  package var face: AvatarFace
  /// Whether the initials are a circle's, upper-cased and bold.
  package var variant: AvatarVariant
  /// The tile's size.
  package var size: ControlSize
  /// The tone of the status mark after the tile, `nil` for none.
  package var status: Tone?

  package var body: some View {
    EnvironmentReader { environment in
      let rows = rows(in: environment)
      let width = rows.map(\.width).max() ?? 0
      VStack(alignment: .leading, spacing: 0) {
        ForEach(rows.indices, id: \.self) { index in
          TextRows(rows[index].spans)
            .lineLimit(1)
            .truncationMode(.clip)
        }
      }
      .frame(minWidth: width)
    }
  }

  package init(
    face: AvatarFace, variant: AvatarVariant, size: ControlSize, status: Tone? = nil
  ) {
    self.face = face
    self.variant = variant
    self.size = size
    self.status = status
  }

  /// `text` with each character upper-cased, a character whose upper case is longer than
  /// one (`ß` gives `SS`) kept as written, so the initials stay two characters.
  private static func uppercased(_ text: String) -> String {
    String(
      text.map { character in
        let upper = character.uppercased()
        return upper.count == 1 ? Character(upper) : character
      })
  }

  /// The dot that stands for a tone with no icon, a shape for each, so that no two read
  /// alike without color; nil for the tones that have an icon.
  private static func dot(of tone: Tone) -> GlyphMark? {
    switch tone {
    case .accent: .selectionMember
    case .user: .dotDiamond
    case .neutral: .dotHollow
    case .muted: .dotDotted
    case .error, .info, .pending, .success, .warning: nil
    }
  }

  /// The rows of the tile and its mark, in the spans they draw.
  private func rows(in environment: EnvironmentValues) -> [(
    spans: [TextSpan], width: Int
  )] {
    let size = environment.avatarSize ?? self.size
    let roles = environment.styleRoles
    let charset = environment.charset
    let caps = CapShape.squared.caps(in: charset)
    let content = face.content(in: charset)
    let isOverflow = if case .overflow = face { true } else { false }
    let faceRole: StyleRole = isOverflow ? .secondary : .primary
    let isBold = variant == .circle && content.isInitials
    let text = isBold ? Self.uppercased(content.text) : content.text
    let cells = cellWidth(of: text)

    var rows: [[TextSpan]]
    if caps.inFill {
      let fill = roles.faint(.secondary)
      let capStyle = fill.chipCaps
      var faceStyle = Style(
        foreground: roles[faceRole].foreground, background: fill.background,
        attributes: fill.attributes.intersection(.reverse))
      if isBold {
        faceStyle.attributes.insert(.bold)
      }
      let cap = { (glyph: String) in capText(glyph, style: capStyle) }
      switch size {
      case .xs:
        rows = [[TextSpan(text, style: faceStyle)]]
      case .sm:
        rows = [
          [cap(caps.leading), TextSpan(text, style: faceStyle), cap(caps.trailing)]
        ]
      case .md, .lg:
        let middle = [
          cap(caps.leading), TextSpan(" \(text) ", style: faceStyle), cap(caps.trailing),
        ]
        if size == .lg, let edges = TileEdges.edges(in: charset) {
          let bar = { (row: TileEdges.Row) in
            [
              cap(
                row.leading + String(repeating: row.edge, count: cells + 2) + row.trailing
              )
            ]
          }
          rows = [bar(edges.top), middle, bar(edges.bottom)]
        } else {
          rows = [middle]
        }
      }
    } else {
      var faceStyle = roles[faceRole]
      if isBold {
        faceStyle.attributes.insert(.bold)
      }
      let bracket = roles[faceRole]
      rows = [
        [
          TextSpan(caps.leading, style: bracket), TextSpan(text, style: faceStyle),
          TextSpan(caps.trailing, style: bracket),
        ]
      ]
    }

    if let status,
      case let mark = Self.dot(of: status)?.glyph(in: charset)
        ?? status.mark(in: charset),
      cellWidth(of: mark.text) <= environment.avatarMarkColumns ?? .max
    {
      rows[rows.count == 3 ? 2 : 0].append(TextSpan(mark.text, style: roles[status.role]))
    }
    return rows.map { spans in
      (
        spans,
        spans.reduce(0) { $0 + cellWidth(of: $1.content) }
      )
    }
  }
}

private enum AvatarMarkColumnsKey: EnvironmentKey {
  static let defaultValue: Int? = nil
}

private enum ControlSizeKey: EnvironmentKey {
  static let defaultValue: ControlSize? = nil
}

extension EnvironmentValues {
  /// The cells a status mark may take after an avatar's tile, for a view that keeps a fixed
  /// room for one, as a message without a header row does: a wider mark is left out, not
  /// cut. `nil` for any.
  package var avatarMarkColumns: Int? {
    get { self[AvatarMarkColumnsKey.self] }
    set { self[AvatarMarkColumnsKey.self] = newValue }
  }

  /// The size every avatar here is drawn at, over its own, for a view that keeps a fixed
  /// room for one, as a message does; `nil` leaves each avatar its own.
  package var avatarSize: ControlSize? {
    get { self[ControlSizeKey.self] }
    set { self[ControlSizeKey.self] = newValue }
  }
}
