import TesseraCore

/// Source code with syntax colors (`code`). Line numbers can be turned on and particular
/// lines pointed out.
///
/// Given a ``path(_:)``, it carries a heading naming the file.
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
  /// Stretches of lines that start out collapsed into a single row.
  public var folds: [CodeFold] = []
  /// Whether the overview strip shows above the lines.
  public var showsOverview = false

  private var onFold: ((CodeFold, Bool) -> Void)?
  private var onPreview: ((Bool) -> Void)?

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

  /// This code as the contents of the file `path`. Absent a language, the file's name
  /// decides the highlighting, and a heading appears: an icon for files, the folder in faint
  /// text, then the name.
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

  /// This code numbered by `nums`, which holds a number for each line, every one larger than
  /// the last: useful for an excerpt. Where the numbers jump, a gap row separates the two
  /// lines. A list of the wrong length or out of order is not used.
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

  /// This code showing only `lines` rows of what it would draw, fading out, with a button
  /// for the remainder. Zero or less turns this off. With `open` true the rest shows; a
  /// change of it is followed at any time.
  public func preview(
    lines: Int,
    open: Bool? = nil  // swiftlint:disable:this discouraged_optional_boolean
  ) -> Self {
    setting(\.preview, TextPreview(lines: lines, open: open))
  }

  /// This code with `folds` collapsed: each is a range of lines that takes a single row
  /// until a reader opens it. Give them in order, without overlap.
  public func folds(_ folds: [CodeFold]) -> Self {
    setting(\.folds, folds)
  }

  /// This code with the overview strip shown above its lines, or not.
  public func overview(_ overview: Bool = true) -> Self {
    setting(\.showsOverview, overview)
  }

  /// This code calling `action` when a reader presses one of its folds, with that fold as
  /// the program gave it and whether it is open now.
  public func onFold(
    _ action: @escaping (_ fold: CodeFold, _ isOpen: Bool) -> Void
  ) -> Self {
    setting(\.onFold, action)
  }

  /// This code calling `action` with whether the lines past its preview show, when a reader
  /// presses the row that shows or folds them.
  public func onPreview(_ action: @escaping (_ isOpen: Bool) -> Void) -> Self {
    setting(\.onPreview, action)
  }

  /// A `fold` event names its fold by its first line, `from`.
  package func receive(_ event: DescribedEvent) -> EventDisposition {
    guard case .record(let fields)? = event.value,
      case .bool(let isOpen)? = fields["open"]
    else {
      return .ignored
    }
    switch event.name {
    case "fold":
      guard let onFold, case .integer(let from)? = fields["from"],
        let fold = folds.first(where: { $0.from == from })
      else {
        return .ignored
      }
      onFold(fold, isOpen)
    case "preview":
      guard preview.map({ $0.lines > 0 }) == true, let onPreview else {
        return .ignored
      }
      onPreview(isOpen)
    default:
      return .ignored
    }
    return .handled
  }
}
