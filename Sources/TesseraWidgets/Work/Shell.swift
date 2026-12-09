import TesseraCore

/// A shell command drawn from the semantic analysis its producer made of it (`shell`):
/// rows of styled segments with the state of each step, the effects it may have and the
/// values its variables took, in a raw or a pseudo view, with a replay in the inspector.
///
/// The kind is the wire's own, outside the reference's pages. The presentation is the
/// producer's, a JSON object the kind does not read, with its source ranges in UTF-16
/// units; the producer changes its preferences and sends it again when a control asks.
@_spi(Kinds) public struct Shell: KindView {
  package static var role: String { "shell" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("presentation", \.presentation),
      KindProp("inspector", \.isInspector),
      KindProp("replayEpoch", \.replayEpoch),
      KindProp("liveOrigin", \.isLiveOrigin),
      KindProp("stream", \.isStreaming),
      KindProp("cwd", \.cwd),
      KindProp("lang", \.language),
      KindProp("preview", \.preview),
      KindProp("steps", \.steps),
      KindProp("focus", \.focus),
    ]
  }

  /// The producer's analysis of the command.
  public var presentation: JSONValue
  /// Whether the replay controls and the explicit selection of rows show.
  public var isInspector = false
  /// The replay's epoch, raised for an explicit seek, reset or live, and never for
  /// playback ticks.
  public var replayEpoch: Int?
  /// Whether the producer saw the command really execute.
  public var isLiveOrigin = false
  /// Whether the command text is still streaming in.
  public var isStreaming = false
  /// The directory the command ran in.
  public var cwd: String?
  /// The shell language of the command: `bash`, the default, or `zsh`.
  public var language: String?
  /// How many lines the command is clamped to while its disclosure is folded.
  public var preview: TextPreview?
  /// Whether the shell is in step mode: every segment with an execution node is a click
  /// target that sends `select:<executionNode>`, and hovering one highlights every segment
  /// of its step. The shell has no details panel and no gutter Inspect button then.
  public var steps = false
  /// The execution nodes of the steps whose output the program shows now.
  public var focus: [String] = []

  public var body: some View {
    FallbackBox(Self.role) {}
  }

  /// A shell command drawn from `presentation`.
  public init(_ presentation: JSONValue) {
    self.presentation = presentation
  }

  /// This shell, or not, showing its replay controls and the explicit selection of rows
  /// in the gutter, in the focused inspector alone.
  public func inspector(_ on: Bool = true) -> Self {
    setting(\.isInspector, on)
  }

  /// This shell with the replay's epoch `epoch`.
  public func replayEpoch(_ epoch: Int) -> Self {
    setting(\.replayEpoch, epoch)
  }

  /// This shell, or not, having seen the command really execute.
  public func liveOrigin(_ on: Bool = true) -> Self {
    setting(\.isLiveOrigin, on)
  }

  /// This shell, or not, with its command text still streaming in.
  public func stream(_ streaming: Bool = true) -> Self {
    setting(\.isStreaming, streaming)
  }

  /// This shell with the directory the command ran in, `path`.
  public func cwd(_ path: String) -> Self {
    setting(\.cwd, path)
  }

  /// This shell with its command in the shell language `language`.
  public func language(_ language: String) -> Self {
    setting(\.language, language)
  }

  /// This shell clamped to its first `lines` drawn lines under a button while its
  /// disclosure is folded; never in the inspector.
  public func preview(lines: Int) -> Self {
    setting(\.preview, TextPreview(lines: lines))
  }

  /// This shell, or not, in step mode: each segment with an execution node is a click
  /// target (pointer, Enter or Space) that sends the `shell-viz` action
  /// `select:<executionNode>`, and hovering a segment highlights every segment of that
  /// step. A chip with `expanded` still sends `expand:<node>` alone, and the shell has no
  /// details panel and no gutter Inspect button.
  public func steps(_ steps: Bool = true) -> Self {
    setting(\.steps, steps)
  }

  /// This shell with the steps `focus` names, by execution node, marked as the ones whose
  /// output the program shows now.
  public func focus(_ focus: [String]) -> Self {
    setting(\.focus, focus)
  }
}
