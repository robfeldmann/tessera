import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer

/// A little tile that identifies someone or something (`avatar`), be it a human, a bot, a
/// company, a repo or whoever serves a model. It shows an icon or the initials.
///
/// The tile is the avatar's initials or icon on a `faint(secondary)` fill between half-block
/// caps, one row high at `xs`, `sm` and `md` and three at `lg`, where quadrant corners round
/// the fill. A picture and a logo that has no glyph show the initials of the name or the id.
/// The status mark follows the tile, on its middle row, or its bottom row at `lg`: the
/// tone's icon, or a dot for a tone that has none. Under the ASCII charset a tile is `[AD]`
/// at every size.
@_spi(Kinds) public struct Avatar: KindView {
  package static var role: String { "avatar" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("text", \.text),
      KindProp("seed", \.seed),
      KindProp("icon", \.icon),
      KindProp("blob", \.blob),
      KindProp("size", \.size),
      KindProp("status", \.status),
    ]
  }

  /// Whether the avatar stands for a bot, an organization or a repository, rather than a
  /// person or a model vendor.
  public var isSquare = false
  /// Who or what this is. The initials are its first two characters that are not spaces.
  public var text: String?
  /// The stable id the avatar stands for; it draws nothing, since every tile has the same fill.
  public var seed: String?
  /// A symbol or a provider's mark that replaces the initials.
  public var icon: IconName?
  /// The blob id of its picture.
  public var blob: String?
  /// The avatar's size.
  public var size: AvatarSize?
  /// The tone of the status mark in the cell after the tile.
  public var status: Tone?

  /// The look the avatar is sent as, `nil` for a circle.
  package var variant: AvatarVariant? {
    isSquare ? .square : nil
  }

  public var body: some View {
    AvatarTile(
      face: .person(text: text, icon: icon), variant: variant ?? .circle,
      size: size ?? .md, status: status)
  }

  /// An avatar for `text`. `seed` is a stable id that has no visible effect. An `icon`
  /// replaces the initials. `blob` names a picture, which cells do not draw: the tile keeps
  /// its icon or initials.
  public init(
    _ text: String? = nil,
    seed: String? = nil,
    icon: IconName? = nil,
    blob: String? = nil
  ) {
    self.text = text
    self.seed = seed
    self.icon = icon
    self.blob = blob
  }

  /// This avatar standing for a bot, an organization or a repository when `square` is
  /// true, its initials as written; a person or a model vendor otherwise, their initials
  /// in capitals and bold.
  public func square(_ square: Bool = true) -> Self {
    setting(\.isSquare, square)
  }

  /// This avatar's size.
  public func size(_ size: AvatarSize) -> Self {
    setting(\.size, size)
  }

  /// This avatar with a mark in the cell after the tile in `status`'s tone.
  public func status(_ status: Tone?) -> Self {
    setting(\.status, status)
  }
}

/// What a tile shows on its fill.
package enum AvatarFace: Equatable, Sendable {
  /// The `+N` of the avatars a stack leaves out.
  case overflow(Int)
  /// The icon, else the initials of `text`, else the initials of the icon's name, else the
  /// `user` icon.
  case person(text: String?, icon: IconName?)

  /// The first two characters of `name` that are not spaces, nil when it has none.
  private static func initials(of name: String) -> String? {
    let initials = String(name.filter { !$0.isWhitespace }.prefix(2))
    return initials.isEmpty ? nil : initials
  }

  /// The face's text in `charset` and whether it is initials, which a circle upper-cases.
  func content(in charset: Charset) -> (text: String, isInitials: Bool) {
    switch self {
    case .overflow(let count):
      return ("+\(count)", false)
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
  /// provider or a Material icon, else the name of the icon.
  fileprivate var nameForInitials: String {
    switch self {
    case .provider(let id), .material(let id): id
    case .app(let program): String(describing: program)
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
  package var size: AvatarSize
  /// The tone of the status mark after the tile, `nil` for none.
  package var status: Tone?

  package var body: some View {
    EnvironmentReader { environment in
      let rows = rows(in: environment)
      let width = rows.map(\.width).max() ?? 0
      VStack(alignment: .leading, spacing: 0) {
        ForEach(rows.indices, id: \.self) { index in
          TesseraCore.Text(rows[index].spans)
            .lineLimit(1)
            .truncationMode(.clip)
        }
      }
      .frame(minWidth: width)
    }
  }

  package init(
    face: AvatarFace, variant: AvatarVariant, size: AvatarSize, status: Tone? = nil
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

  /// The dot that stands for a tone with no icon: filled for `accent` and `user`, hollow for
  /// `neutral` and `muted`; nil for the tones that have an icon.
  private static func dot(of tone: Tone) -> GlyphMark? {
    switch tone {
    case .accent, .user: .selectionMember
    case .neutral, .muted: .dotHollow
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

private enum AvatarSizeKey: EnvironmentKey {
  static let defaultValue: AvatarSize? = nil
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
  package var avatarSize: AvatarSize? {
    get { self[AvatarSizeKey.self] }
    set { self[AvatarSizeKey.self] = newValue }
  }
}
