import TesseraCore

/// A fixed block of vertical space (`spacer`).
///
/// For space that grows, a stack's flexible spacer is the view to use.
@_spi(Kinds) public struct Spacer: KindView {
  package static var role: String { "spacer" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [KindProp("size", \.size)]
  }

  /// The spacer's height; `nil` leaves it to the surface.
  public var size: Spacing?

  public var body: some View {
    FallbackBox(Self.role) {
      EmptyView()
    }
  }

  /// A spacer the surface's own height.
  public init() {}

  /// A spacer `size` tall.
  public init(_ size: Spacing) {
    self.size = size
  }
}
