import TesseraCore

/// A code block with a highlighter, optional line numbers and marked lines (`code`).
///
/// It is titled by the file it holds, when it has one.
@_spi(Kinds) public struct Code: KindView {
  package static var role: String { "code" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("language", \.language),
      KindProp("path", \.path),
      KindProp("numbers", \.showsNumbers),
      KindProp("start", \.start),
      KindProp("nums", \.nums),
      KindProp("marks", \.marks),
      KindProp("wrap", \.wraps),
      KindProp("preview", \.preview),
      KindProp("folds", \.folds),
      KindProp("overview", \.showsOverview),
    ]
  }

  /// The code.
  public var text: String
  /// The grammar that highlights the code, by language name or extension.
  public var language: String?
  /// The file the code is of.
  public var path: String?
  /// Whether the line number gutter shows.
  public var showsNumbers = false
  /// The number of the first line.
  public var start: Int?
  /// The number of each line, in place of counting from the first.
  public var nums: [Int] = []
  /// The marked lines.
  public var marks: [CodeMark] = []
  /// Whether long lines wrap instead of scrolling sideways.
  public var wraps = false
  /// The lines shown before the rest is folded behind a button.
  public var preview: TextPreview?
  /// The runs of lines drawn as one row until opened.
  public var folds: [CodeFold] = []
  /// Whether the overview strip shows above the lines.
  public var showsOverview = false

  package var descriptionLabel: String? { path }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {}
  }

  /// Code of `text`.
  public init(_ text: String) {
    self.text = text
  }

  /// This code highlighted with the grammar named `language`, a language name or an
  /// extension; it wins over the grammar its path picks.
  public func language(_ language: String) -> Self {
    setting(\.language, language)
  }

  /// This code of the file `path`: it picks the grammar by file name when there is no
  /// language, and shows a header with a file icon, the dim directory and the file name.
  public func path(_ path: String) -> Self {
    setting(\.path, path)
  }

  /// This code with its line number gutter shown, or not.
  public func numbers(_ numbers: Bool = true) -> Self {
    setting(\.showsNumbers, numbers)
  }

  /// This code with its first line numbered `start`: one by default.
  public func start(_ start: Int) -> Self {
    setting(\.start, start)
  }

  /// This code with each line's number given: one strictly ascending integer per line, for
  /// lines picked out of a longer file. A line whose number does not follow the one before
  /// gets a gap row above it. A list of another length, or not ascending, is ignored.
  public func nums(_ nums: [Int]) -> Self {
    setting(\.nums, nums)
  }

  /// This code with `marks` on its lines, numbered as the gutter does.
  public func marks(_ marks: [CodeMark]) -> Self {
    setting(\.marks, marks)
  }

  /// This code soft-wrapping its long lines, or scrolling sideways.
  public func wrap(_ wrap: Bool = true) -> Self {
    setting(\.wraps, wrap)
  }

  /// This code clamped to its first `lines` drawn lines under a fade, with a button that
  /// shows the rest. A count below one is no preview.
  public func preview(lines: Int) -> Self {
    setting(\.preview, TextPreview(lines: lines))
  }

  /// This code with `folds`, runs of lines drawn as one row until opened, sorted and not
  /// overlapping.
  public func folds(_ folds: [CodeFold]) -> Self {
    setting(\.folds, folds)
  }

  /// This code with the overview strip shown above its lines, or not.
  public func overview(_ overview: Bool = true) -> Self {
    setting(\.showsOverview, overview)
  }
}
