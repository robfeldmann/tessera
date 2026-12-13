import TesseraCore
import TesseraLayout

/// A fixed block of vertical space (`spacer`).
///
/// Unlike TesseraLayout's `Spacer`, which grows to fill what a stack leaves, this takes
/// the height its `size` names and no more.
@_spi(Kinds) public struct SpacerView: KindView {
  package static var role: String { "spacerView" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [KindProp("size", \.size)]
  }

  /// The spacer's height; `nil` leaves it to the surface.
  public var size: Spacing?

  /// As many blank rows as the size gives down a column, `md` when it is not set.
  public var body: some View {
    EnvironmentReader { environment in
      EmptyView().frame(
        width: 0, height: (size ?? .md).spacerRows(given: environment.kindLooks))
    }
  }

  /// A spacer the surface's own height.
  public init() {}

  /// A spacer `size` tall.
  public init(_ size: Spacing) {
    self.size = size
  }
}
