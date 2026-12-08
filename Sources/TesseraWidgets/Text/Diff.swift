import TesseraCore

/// A unified or side-by-side diff with word-level emphasis and syntax highlighting
/// (`diff`).
///
/// It draws no header of its own: put it in a card whose head names the file.
@_spi(Kinds) public struct Diff: KindView {
  package static var role: String { "diff" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("hunks", \.hunks),
      KindProp("path", \.path),
      KindProp("language", \.language),
      KindProp("mode", \.mode),
    ]
  }

  /// The unified diff.
  public var text: String?
  /// The hunks, given directly; they win over the text.
  public var hunks: [DiffHunk] = []
  /// The file the diff is of, whose name picks the grammar. It is not drawn.
  public var path: String?
  /// The grammar that highlights the diff, which wins over the path's.
  public var language: String?
  /// How the diff is laid out.
  public var mode: DiffMode?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A diff of the unified diff `text`: hunks headed by their line ranges, with file
  /// headers tolerated and naming the file. Text with no hunk header at all reads as one
  /// hunk of lines starting with a plus, a minus or a space.
  public init(_ text: String) {
    self.text = text
  }

  /// A diff of `hunks`, given directly.
  public init(hunks: [DiffHunk]) {
    self.hunks = hunks
  }

  /// This diff of the file `path`, whose name picks the grammar when there is no
  /// language. It is not drawn.
  public func path(_ path: String) -> Self {
    setting(\.path, path)
  }

  /// This diff highlighted with the grammar named `language`, which wins over the path's.
  public func language(_ language: String) -> Self {
    setting(\.language, language)
  }

  /// This diff laid out by `mode`.
  public func mode(_ mode: DiffMode) -> Self {
    setting(\.mode, mode)
  }
}
