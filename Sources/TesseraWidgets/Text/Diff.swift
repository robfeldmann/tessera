import TesseraCore

/// The changes between two versions of a text (`diff`), shown in one column or with old and
/// new next to each other. Code is syntax colored, and within a changed line the words that
/// differ stand out.
///
/// The file is not named anywhere: wrap the diff in a ``Card`` titled with it.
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

  /// A diff read from `text` in unified format. Each `@@` line range starts a hunk; file
  /// header lines are accepted and supply the name. A text with no `@@` line is taken as a
  /// single hunk, its lines marked `+`, `-` or space.
  public init(_ text: String) {
    self.text = text
  }

  /// A diff of `hunks`, given directly.
  public init(hunks: [DiffHunk]) {
    self.hunks = hunks
  }

  /// This diff as changes to the file `path`. Without a language, that name decides the
  /// syntax coloring; the path itself is not shown.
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
