import TesseraCore

/// An overlapping stack of avatars: the people on a review, the agents in a run (`avatars`).
@_spi(Kinds) public struct Avatars: KindView {
  package static var role: String { "avatars" }

  package static var cells: KindCells { .fallback }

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

  package var descriptionLabel: String? { label }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {}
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
}
