import TesseraCore

/// The shape of content that has not arrived yet (`skeleton`): soft placeholder blocks
/// where text, an avatar, table rows or stat tiles will be.
@_spi(Kinds) public struct Skeleton: KindView {
  package static var role: String { "skeleton" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("shape", \.shape),
      KindProp("lines", \.lines),
      KindProp("rows", \.rows),
      KindProp("tiles", \.tiles),
    ]
  }

  /// The skeleton's look.
  public var variant: SkeletonVariant?
  /// What the skeleton stands for.
  public var shape: SkeletonShape?
  /// How many lines of text, from 1 to 24.
  public var lines: Int?
  /// How many rows, from 1 to 50.
  public var rows: Int?
  /// How many stat tiles, from 1 to 8.
  public var tiles: Int?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A skeleton standing for `shape`, drawn as `variant`.
  public init(_ shape: SkeletonShape? = nil, variant: SkeletonVariant? = nil) {
    self.shape = shape
    self.variant = variant
  }

  /// This skeleton with `count` lines, for a text shape.
  public func lines(_ count: Int) -> Self {
    setting(\.lines, count)
  }

  /// This skeleton with `count` rows, for a rows shape.
  public func rows(_ count: Int) -> Self {
    setting(\.rows, count)
  }

  /// This skeleton with `count` stat tiles, for a card shape.
  public func tiles(_ count: Int) -> Self {
    setting(\.tiles, count)
  }
}
