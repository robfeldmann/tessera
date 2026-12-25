import TesseraCore

/// Markdown in omp's dialect (`md`): callouts, tables, tasks, math and mermaid.
///
/// The source is a string the program may grow.
@_spi(Kinds) public struct Md: KindView {
  package static var role: String { "md" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("text", \.text),
      KindProp("stream", \.isStreaming),
      KindProp("marks", \.marks),
    ]
  }

  /// The Markdown source.
  public var text: String
  /// Whether the source is still arriving.
  public var isStreaming = false
  /// Styled text that replaces each appearance of its plain characters in running prose.
  public var marks: Spans?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// Markdown of the source `text`.
  public init(_ text: String) {
    self.text = text
  }

  /// This Markdown marked as still being written, or as complete. While it streams, the
  /// final block may yet change: it is faded, and ends in a pulsing cursor if it is a
  /// paragraph, a heading or a list. A diagram whose closing fence has not arrived stays a
  /// code block.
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
