import TesseraCore

/// A fixed block of vertical space (`spacer`).
///
/// For space that grows, a stack's flexible spacer is the view to use.
package struct Spacer: KindView {
  package static var role: String { "spacer" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [KindProp("size", \.size)]
  }

  /// The spacer's height; `nil` leaves it to the surface.
  package var size: Spacing?

  package var body: some View {
    FallbackBox(Self.role) {
      EmptyView()
    }
  }

  /// A spacer the surface's own height.
  package init() {}

  /// A spacer `size` tall.
  package init(_ size: Spacing) {
    self.size = size
  }
}
