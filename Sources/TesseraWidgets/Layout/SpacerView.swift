import TesseraCore

/// A fixed block of vertical space (`spacer`).
///
/// Unlike TesseraLayout's `Spacer`, which grows to fill what a stack leaves, this takes
/// the height its `size` names and no more.
@_spi(Kinds) public struct SpacerView: KindView {
  package static var role: String { "spacerView" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [KindProp("size", \.size)]
  }

  /// The spacer's height; `nil` leaves it to the surface.
  public var size: Spacing?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A spacer the surface's own height.
  public init() {}

  /// A spacer `size` tall.
  public init(_ size: Spacing) {
    self.size = size
  }
}
