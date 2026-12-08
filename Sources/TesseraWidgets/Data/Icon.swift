import TesseraCore

/// One icon from the surface's set (`icon`).
@_spi(Kinds) public struct Icon: KindView {
  package static var role: String { "icon" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("name", \.name)
    ]
  }

  /// The icon.
  public var name: IconName

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// The icon `name`.
  public init(_ name: IconName) {
    self.name = name
  }
}
