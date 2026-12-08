import TesseraCore

/// The thinking-effort glyph of omp's composer chip (`effort`): a ring that fills clockwise
/// one sixth per level, in that level's color.
///
/// At the top level the ring closes and catches fire. A level the glyph does not know, or
/// none, is unresolved and draws a dashed empty ring.
@_spi(Kinds) public struct Effort: KindView {
  package static var role: String { "effort" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [KindProp("level", \.level)]
  }

  /// The rung the ring shows.
  public var level: EffortLevel?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A glyph showing `level`.
  public init(_ level: EffortLevel? = nil) {
    self.level = level
  }
}
