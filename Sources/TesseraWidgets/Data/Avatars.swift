import TesseraCore
import TesseraLayout

/// An overlapping stack of avatars: the people on a review, the agents in a run (`avatars`).
@_spi(Kinds) public struct Avatars: KindView {
  package static var role: String { "avatars" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("items", \.items),
      KindProp("max", \.max),
      KindProp("size", \.size),
      KindProp("label", \.label),
    ]
  }

  /// The avatars, front first.
  public var items: [AvatarsItem]
  /// How many avatars show before the overflow chip.
  public var max: Int?
  /// Every avatar's size.
  public var size: AvatarSize?
  /// The muted text after the stack, which is also the group's accessible name.
  public var label: String?

  public var body: some View {
    EnvironmentReader { environment in
      KindStack(
        .horizontal, spacing: .sm, alignment: nil, justification: nil, wraps: false,
        content: stack(in: environment))
    }
  }

  /// A stack of `items`, front first, showing the first `max` and a chip counting the
  /// rest (by default all show), each `size`, followed by the muted text `label`.
  public init(
    _ items: [AvatarsItem],
    max: Int? = nil,
    size: AvatarSize? = nil,
    label: String? = nil
  ) {
    self.items = items
    self.max = max
    self.size = size
    self.label = label
  }

  /// The tiles, touching, and the label after them.
  @ViewBuilder
  private func stack(in environment: EnvironmentValues) -> some View {
    // An `xs` tile has no caps, so one blank cell stands for the ring between tiles.
    let ring =
      environment.kindLooks.avatarsGap == .spaced
        || (size == .xs && environment.charset != .ascii) ? 1 : 0
    let tiles = shownTiles()
    HStack(spacing: ring) {
      ForEach(tiles.indices, id: \.self) { index in
        tiles[index]
      }
    }
    if let label {
      TesseraCore.Text(label, style: environment.styleRoles[.secondary]).lineLimit(1)
    }
  }

  /// The tiles of the stack: the first `max` avatars, and a `+N` chip for the rest where
  /// more than one is left out.
  private func shownTiles() -> [AvatarTile] {
    let size = size ?? .md
    let hidden = Swift.max(items.count - Swift.max(max ?? items.count, 0), 0)
    var tiles = items.prefix(items.count - (hidden > 1 ? hidden : 0)).map { item in
      AvatarTile(
        face: .person(text: item.text, icon: item.icon), variant: item.variant ?? .circle,
        size: size)
    }
    if hidden > 1 {
      tiles.append(AvatarTile(face: .overflow(hidden), variant: .square, size: size))
    }
    return tiles
  }
}
