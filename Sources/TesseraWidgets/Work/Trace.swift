import TesseraCore

/// An agent's steps (`trace`): a chain of thought, a reasoning block with its sources, or
/// a list of tool steps. Its children are the body, except a child keyed as the id of one
/// of its lines, which opens under that line.
@_spi(Kinds) public struct Trace<Content: View>: KindView {
  package static var role: String { "trace" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("variant", \.variant),
      KindProp("lines", \.lines),
      KindProp("status", \.status),
      KindProp("title", \.title),
      KindProp("summary", \.summary),
      KindProp("icon", \.icon),
      KindProp("age", \.age),
      KindProp("took", \.took),
      KindProp("open", \.isOpen),
      KindProp("sources", \.sources),
    ]
  }

  /// The trace's look.
  public var variant: TraceVariant?
  /// The steps, in order.
  public var lines: [TraceLine] = []
  /// The whole trace's state.
  public var status: WorkStatus?
  /// The head text, or a caption.
  public var title: Spans?
  /// The summary head's text.
  public var summary: Spans?
  /// The head's glyph when the trace is not running or failed.
  public var icon: IconName?
  /// The milliseconds elapsed.
  public var age: Int?
  /// The total milliseconds once settled.
  public var took: Int?
  /// Whether the head's fold is open.
  public var isOpen: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The chips at the foot.
  public var sources: [TraceSource] = []

  private let content: Content

  package var descriptionLabel: String? { title?.plainText }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot(content)
    }
  }

  /// A trace in `variant`, in state `status`, captioned `title`, with `lines` as its steps
  /// and `content` as its body.
  public init(
    variant: TraceVariant? = nil,
    title: (any SpansConvertible)? = nil,
    status: WorkStatus? = nil,
    lines: [TraceLine] = [],
    @ViewBuilder content: () -> Content
  ) {
    self.variant = variant
    self.title = title?.spans
    self.status = status
    self.lines = lines
    self.content = content()
  }

  /// This trace's summary head text, which is derived from its state when unset.
  public func summary(_ summary: some SpansConvertible) -> Self {
    setting(\.summary, summary.spans)
  }

  /// This trace's head glyph when it is not running or failed.
  public func icon(_ icon: IconName) -> Self {
    setting(\.icon, icon)
  }

  /// This trace's milliseconds elapsed, the live timer while it runs.
  public func age(_ age: Int) -> Self {
    setting(\.age, age)
  }

  /// This trace's total milliseconds once settled.
  public func took(_ took: Int) -> Self {
    setting(\.took, took)
  }

  /// This trace's fold shown open or closed, which wins over the user's choice.
  public func open(_ open: Bool = true) -> Self {
    setting(\.isOpen, open)
  }

  /// This trace with chips `sources` at its foot.
  public func sources(_ sources: [TraceSource]) -> Self {
    setting(\.sources, sources)
  }
}

extension Trace where Content == EmptyView {
  /// A trace in `variant`, in state `status`, captioned `title`, with `lines` as its steps
  /// and no body.
  public init(
    variant: TraceVariant? = nil,
    title: (any SpansConvertible)? = nil,
    status: WorkStatus? = nil,
    lines: [TraceLine] = []
  ) {
    self.init(variant: variant, title: title, status: status, lines: lines) {}
  }
}
