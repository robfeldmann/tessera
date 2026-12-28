import TesseraCore
import TesseraTerminalCore

/// Markdown in omp's dialect (`md`), drawn as text to read: headings, lists, tasks, quotes,
/// callouts, tables and code.
///
/// The source is a string the program may grow. Prose wraps at the readable width, see
/// ``TesseraCore/View/readableWidth(_:)``; code and tables may take the whole width given.
/// A block of code whose lines do not fit, and a table whose columns cannot shorten to fit,
/// scroll sideways and take the focus while they can; nothing else here does.
@_spi(Kinds) public struct Md: KindView, StatefulView {
  package static var role: String { "md" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("stream", \.isStreaming),
      KindProp("marks", \.marks),
    ]
  }

  /// Told of each wrap of a stretch of prose or of a table's cells, for a test that counts
  /// them.
  @TaskLocal package static var onLayout: (@Sendable () -> Void)?

  /// The Markdown source.
  public var text: String
  /// Whether the source is still arriving.
  public var isStreaming = false
  /// Styled text that replaces each appearance of its plain characters in running prose.
  public var marks: Spans?
  /// The source read and ready to draw.
  package var viewState: MdPage?

  public var body: some View {
    let page = viewState ?? MdPage(text, marks: marks)
    MdColumn(
      isProse: page.pieces.map { piece in
        if case .prose = piece { true } else { false }
      }
    ) {
      ForEach(page.pieces.indices, id: \.self) { index in
        MdPieceView(page: page, index: index)
      }
    }
  }

  /// Markdown of the source `text`.
  public init(_ text: String) {
    self.text = text
  }

  /// This Markdown marked as still being written, or as complete. Both are drawn alike:
  /// text is shown as far as it has arrived, and nothing marks its end.
  public func stream(_ streaming: Bool = true) -> Self {
    setting(\.isStreaming, streaming)
  }

  /// This Markdown where every occurrence in prose of the plain text of a mark is drawn as
  /// the mark. Scanning forward, the match that starts first is taken, and of those starting
  /// at one place the longest.
  public func marks(_ marks: some SpansConvertible) -> Self {
    setting(\.marks, marks.spans)
  }
}

extension Md {
  package func reconcile(_ state: inout MdPage?, isFocused: Bool) {
    // Bytes, not `String`'s equality, which holds two spellings of a letter the same.
    if let page = state, page.source.utf8.elementsEqual(text.utf8), page.marks == marks {
      return
    }
    state = MdPage(text, marks: marks)
  }

  package func receive(_ event: DescribedEvent, state: inout MdPage?) -> EventDisposition
  {
    .ignored
  }
}

/// One piece of a page.
private struct MdPieceView: View {
  let page: MdPage
  let index: Int

  var body: some View {
    switch page.pieces[index] {
    case .prose:
      MdProseRows(page: page, index: index)
    case .code(let code, let prefix, _):
      MdIndent {
        MdPrefixColumn(prefix: prefix)
        if let language = code.language {
          Code(code.text).language(language)
        } else {
          Code(code.text)
        }
      }
    case .table(let grid, let prefix, _):
      MdIndent {
        MdPrefixColumn(prefix: prefix)
        MdTable(page: page, grid: grid)
      }
    }
  }
}

private enum ReadableWidthKey: EnvironmentKey {
  static var defaultValue: Int { 72 }
}

extension EnvironmentValues {
  /// The most cells a row of prose takes.
  package var readableWidth: Int {
    get { self[ReadableWidthKey.self] }
    set { self[ReadableWidthKey.self] = max(newValue, 1) }
  }
}

extension View {
  /// Sets the most cells a row of prose takes in this view, as Markdown wraps it; 72 is the
  /// default. Code and tables are not held by it.
  @_spi(Kinds) public func readableWidth(_ cells: Int) -> some View {
    environment(\.readableWidth, cells)
  }
}
