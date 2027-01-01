import TesseraCore
import TesseraLayout

/// Several avatars side by side as one group, such as everyone reviewing a change.
///
/// ```swift
/// Avatars([Avatar("Ada Lovelace"), Avatar("Grace Hopper")], label: "on shift")
/// ```
///
/// The tiles touch, front first. With `max`, the stack shows that many and then says how
/// many are left; a single avatar left over shows itself, which takes no more room. A
/// stack draws no status marks, and draws every tile at the group's size, whatever size an
/// avatar was given.
///
/// The stack takes the width of its tiles and label. Where there is less, the label is cut
/// first, then the tiles at the edge.
public struct Avatars: KindView {
  package static var role: String { "avatars" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("max", \.max),
      KindProp("controlSize", \.controlSize),
      KindProp("label", \.label),
    ]
  }

  /// The avatars, front first.
  @_spi(Kinds) public var items: [AvatarsItem]
  /// How many avatars show before the count of the rest.
  @_spi(Kinds) public var max: Int?
  /// Every avatar's size, `nil` for the standard one.
  @_spi(Kinds) public var controlSize: ControlSize?
  /// The caption after the tiles, which also names the group.
  @_spi(Kinds) public var label: String?

  public var body: some View {
    EnvironmentReader { environment in
      HStack(spacing: .sm) { stack(in: environment) }
    }
  }

  /// A stack of `avatars`, front first.
  ///
  /// - Parameters:
  ///   - avatars: Who is in the group.
  ///   - max: How many avatars show before the stack counts the rest, all of them when
  ///     `nil`.
  ///   - label: A quiet caption after the tiles, which assistive technology uses as the
  ///     name of the group.
  public init(_ avatars: [Avatar], max: Int? = nil, label: String? = nil) {
    self.init(
      items: avatars.map { avatar in
        AvatarsItem(
          avatar.text, seed: avatar.seed, icon: avatar.icon, blob: avatar.blob,
          square: avatar.isSquare, status: avatar.status)
      }, max: max, label: label)
  }

  /// A stack of what a host is sent for each avatar, its tooltip included.
  @_spi(Kinds) public init(items: [AvatarsItem], max: Int? = nil, label: String? = nil) {
    self.items = items
    self.max = max
    self.label = label
  }

  /// This stack with every avatar at `size`, as
  /// ``Avatar/controlSize(_:)`` draws it.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size)
  }

  /// The tiles, touching, and the label after them.
  @ViewBuilder
  private func stack(in environment: EnvironmentValues) -> some View {
    // An `xs` tile has no caps, so one blank cell stands for the ring between tiles.
    let ring = controlSize == .xs && environment.charset != .ascii ? 1 : 0
    let tiles = shownTiles(in: environment)
    HStack(spacing: ring) {
      ForEach(tiles.indices, id: \.self) { index in
        tiles[index]
      }
    }
    if let label {
      // The label is cut, and goes, before a tile is.
      TextRows(label, style: environment.styleRoles[.secondary]).lineLimit(1)
        .layoutPriority(-1)
    }
  }

  /// The tiles of the stack: the first `max` avatars, and a chip counting the rest where
  /// more than one is left out.
  private func shownTiles(in environment: EnvironmentValues) -> [AvatarTile] {
    let size = controlSize ?? .md
    let hidden = Swift.max(items.count - Swift.max(max ?? items.count, 0), 0)
    var tiles = items.prefix(items.count - (hidden > 1 ? hidden : 0)).map { item in
      AvatarTile(
        face: .person(text: item.text, icon: item.icon),
        variant: item.isSquare ? .square : .circle,
        size: size)
    }
    if hidden > 1 {
      let more = environment.wording.avatars.more(hidden)
      tiles.append(AvatarTile(face: .overflow(more), variant: .square, size: size))
    }
    return tiles
  }
}
