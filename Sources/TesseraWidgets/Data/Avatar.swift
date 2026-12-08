import TesseraCore

/// A small mark for a person, a bot, an organization, a repository or a model provider:
/// initials, an icon, or a picture (`avatar`).
@_spi(Kinds) public struct Avatar: KindView {
  package static var role: String { "avatar" }

  package static var cells: KindCells { .fallback }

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

  /// The avatar's look.
  public var variant: AvatarVariant?
  /// The name the mark stands for; its first two non-space characters are the initials.
  public var text: String?
  /// What picks the colors.
  public var seed: String?
  /// The icon or provider drawn instead of the initials.
  public var icon: IconName?
  /// The blob id of its picture.
  public var blob: String?
  /// The avatar's size.
  public var size: AvatarSize?
  /// The tone of the status dot at its bottom right.
  public var status: Tone?

  package var descriptionLabel: String? { text }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {}
  }

  /// An avatar standing for `text`, whose colors `seed` picks (by default `text`: pass a
  /// stable id so renames keep them), drawn as `icon` instead of the initials, and over
  /// the face as the picture the blob id `blob` names.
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

  /// This avatar's look.
  public func variant(_ variant: AvatarVariant) -> Self {
    setting(\.variant, variant)
  }

  /// This avatar's size.
  public func size(_ size: AvatarSize) -> Self {
    setting(\.size, size)
  }

  /// This avatar with a small dot at its bottom right in `status`'s color.
  public func status(_ status: Tone?) -> Self {
    setting(\.status, status)
  }
}
