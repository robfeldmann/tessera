import TesseraCore

/// Rows a program already rendered for a terminal, at a fixed width (`rows`): the
/// migration fallback, never rewrapped. Prefer ``Ansi``, which reflows.
@_spi(Kinds) public struct Rows: KindView {
  package static var role: String { "rows" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("lines", \.lines),
      KindProp("cols", \.cols),
    ]
  }

  /// The rows, each a string with its escape sequences.
  public var lines: [String]
  /// The exact width of the rows, in columns.
  public var cols: Int?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// Rows of `lines`, each a string with its escape sequences as it arrives.
  public init(_ lines: [String]) {
    self.lines = lines
  }

  /// These rows at exactly `columns` columns wide: 80 by default.
  public func cols(_ columns: Int) -> Self {
    setting(\.cols, columns)
  }
}
