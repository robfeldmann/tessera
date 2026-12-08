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
  /// The spans drawn in place of their literal text wherever it occurs in prose.
  public var marks: Spans?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// Markdown of the source `text`.
  public init(_ text: String) {
    self.text = text
  }

  /// This Markdown with its source still arriving, or not: the last block is provisional,
  /// drawn dimmed with a pulsing caret, and a diagram fence left open shows as code until
  /// it closes.
  public func stream(_ streaming: Bool = true) -> Self {
    setting(\.isStreaming, streaming)
  }

  /// This Markdown with `marks` drawn in place of their literal text wherever it occurs in
  /// prose. At each point the earliest match wins, the longest on a tie.
  public func marks(_ marks: some SpansConvertible) -> Self {
    setting(\.marks, marks.spans)
  }
}
