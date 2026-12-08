import TesseraCore

/// One tool call as a card or an inline row (`tool`): its icon, a title, its target, a
/// status and a timer, and its output as children. While its status is the one that
/// waits, it draws an approval panel.
@_spi(Kinds) public struct Tool<Content: View>: KindView {
  package static var role: String { "tool" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("name", \.name),
      KindProp("title", \.title),
      KindProp("target", \.target),
      KindProp("targetKind", \.targetKind),
      KindProp("href", \.href),
      KindProp("meta", \.meta),
      KindProp("badges", \.badges),
      KindProp("note", \.note),
      KindProp("exit", \.exit),
      KindProp("status", \.status),
      KindProp("age", \.age),
      KindProp("took", \.took),
      KindProp("intent", \.intent),
      KindProp("framed", \.frame),
      KindProp("collapsible", \.isCollapsible),
      KindProp("collapsed", \.isCollapsed),
      KindProp("preview", \.preview),
      KindProp("command", \.command),
      KindProp("tools", \.tools),
      KindProp("confirm", \.confirm),
      KindProp("ask", \.ask),
      KindProp("approved", \.approved),
    ]
  }

  /// The tool's name, which picks its icon.
  public var name: String
  /// The tool's verb.
  public var title: Spans?
  /// The primary argument, in mono.
  public var target: Spans?
  /// How the target is drawn.
  public var targetKind: ToolTargetKind?
  /// The link the target opens.
  public var href: String?
  /// Short facts after the target.
  public var meta: [Spans] = []
  /// Chips in the head.
  public var badges: [Chip] = []
  /// A short state note before the timer.
  public var note: Spans?
  /// The exit status, shown when it is not zero.
  public var exit: Int?
  /// The tool's state.
  public var status: WorkStatus?
  /// The milliseconds elapsed.
  public var age: Int?
  /// The milliseconds the tool took, once settled.
  public var took: Int?
  /// The head's tooltip.
  public var intent: String?
  /// Whether the tool is a ring or inline.
  public var frame: ToolFrame?
  /// Whether the head folds the body.
  public var isCollapsible = false
  /// Whether the body starts folded.
  public var isCollapsed = false
  /// How the folded body is clamped.
  public var preview: ToolPreview?
  /// The raw command line the head's copy button copies.
  public var command: String?
  /// The hover buttons.
  public var tools: [ToolButton] = []
  /// The look of the approval panel.
  public var confirm: ToolConfirm?
  /// The approval panel's question and labels.
  public var ask: ToolAsk?
  /// How a person answered the approval.
  public var approved: ToolApproval?

  private let content: Content

  package var descriptionLabel: String? { title?.plainText }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot(content)
    }
  }

  /// A tool `name`, titled `title`, in state `status`, acting on `target` drawn per
  /// `targetKind`, with its output `content`.
  public init(
    _ name: String,
    title: (any SpansConvertible)? = nil,
    status: WorkStatus? = nil,
    target: (any SpansConvertible)? = nil,
    targetKind: ToolTargetKind? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.name = name
    self.title = title?.spans
    self.status = status
    self.target = target?.spans
    self.targetKind = targetKind
    self.content = content()
  }

  /// This tool whose target opens `href` on a command-click.
  public func href(_ href: String) -> Self {
    setting(\.href, href)
  }

  /// This tool with short facts after its target.
  public func meta(_ meta: [any SpansConvertible]) -> Self {
    setting(\.meta, meta.map(\.spans))
  }

  /// This tool with chips in its head.
  public func badges(_ badges: [Chip]) -> Self {
    setting(\.badges, badges)
  }

  /// This tool with a short state note before its timer.
  public func note(_ note: some SpansConvertible) -> Self {
    setting(\.note, note.spans)
  }

  /// This tool with an exit status, which shows when it is not zero.
  public func exit(_ exit: Int) -> Self {
    setting(\.exit, exit)
  }

  /// This tool's milliseconds elapsed, the live timer while it runs.
  public func age(_ age: Int) -> Self {
    setting(\.age, age)
  }

  /// This tool's milliseconds once settled.
  public func took(_ took: Int) -> Self {
    setting(\.took, took)
  }

  /// This tool with a tooltip on its head.
  public func intent(_ intent: String) -> Self {
    setting(\.intent, intent)
  }

  /// This tool drawn in `frame`.
  public func framed(_ frame: ToolFrame) -> Self {
    setting(\.frame, frame)
  }

  /// This tool with a head that folds its body.
  public func collapsible(_ collapsible: Bool = true) -> Self {
    setting(\.isCollapsible, collapsible)
  }

  /// This tool starting folded, when it is collapsible.
  public func collapsed(_ collapsed: Bool = true) -> Self {
    setting(\.isCollapsed, collapsed)
  }

  /// This tool's folded body clamped as `preview`.
  public func preview(_ preview: ToolPreview) -> Self {
    setting(\.preview, preview)
  }

  /// This tool whose copy button copies `command`.
  public func command(_ command: String) -> Self {
    setting(\.command, command)
  }

  /// This tool with hover buttons.
  public func tools(_ tools: [ToolButton]) -> Self {
    setting(\.tools, tools)
  }

  /// This tool's approval panel drawn as `confirm`.
  public func confirm(_ confirm: ToolConfirm) -> Self {
    setting(\.confirm, confirm)
  }

  /// This tool's approval panel asking and labeled as `ask`.
  public func ask(_ ask: ToolAsk) -> Self {
    setting(\.ask, ask)
  }

  /// This tool with the person's answer to its approval, shown as a chip.
  public func approved(_ approved: ToolApproval) -> Self {
    setting(\.approved, approved)
  }
}

extension Tool where Content == EmptyView {
  /// A tool `name`, titled `title`, in state `status`, acting on `target` drawn per
  /// `targetKind`, with no output.
  public init(
    _ name: String,
    title: (any SpansConvertible)? = nil,
    status: WorkStatus? = nil,
    target: (any SpansConvertible)? = nil,
    targetKind: ToolTargetKind? = nil
  ) {
    self.init(name, title: title, status: status, target: target, targetKind: targetKind)
    {}
  }
}
