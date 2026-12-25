import TesseraCore

/// Where an error happened (`stacktrace`): what was thrown, then the chain of calls, the
/// deepest one at the top. The looks are a framed report, a list next to the source of the
/// chosen call, and bare fixed-width text. It has no children.
@_spi(Kinds) public struct Stacktrace: KindView {
  package static var role: String { "stacktrace" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("error", \.error),
      KindProp("frames", \.frames),
      KindProp("selected", \.selected),
      KindProp("language", \.language),
      KindProp("variant", \.variant),
    ]
  }

  /// The error the head shows.
  public var error: StackError?
  /// The stack, innermost first.
  public var frames: [StackFrame] = []
  /// The index of the selected frame.
  public var selected: Int?
  /// The language the excerpts are highlighted as.
  public var language: String?
  /// The trace's look.
  public var variant: StacktraceVariant?

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A stack trace in `variant` of `error` and `frames`, with the frame `selected` lit and
  /// excerpts highlighted as `language`.
  public init(
    variant: StacktraceVariant? = nil,
    error: StackError? = nil,
    frames: [StackFrame] = [],
    selected: Int? = nil,
    language: String? = nil
  ) {
    self.variant = variant
    self.error = error
    self.frames = frames
    self.selected = selected
    self.language = language
  }
}
