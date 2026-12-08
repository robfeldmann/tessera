import TesseraCore

/// One worker as a row (`agent`): a status glyph, its name, badges, a one-line task and
/// stats, and a second line of what it runs now or its retry countdown. Its children are
/// its expanded content.
@_spi(Kinds) public struct Agent<Content: View>: KindView {
  package static var role: String { "agent" }

  package static var cells: KindCells { .fallback }

  package static var props: [KindProp<Self>] {
    [
      KindProp("name", \.name),
      KindProp("agent", \.agent),
      KindProp("badges", \.badges),
      KindProp("task", \.task),
      KindProp("status", \.status),
      KindProp("model", \.model),
      KindProp("thinking", \.thinking),
      KindProp("stats", \.stats),
      KindProp("tool", \.tool),
      KindProp("retry", \.retry),
      KindProp("depth", \.depth),
      KindProp("collapsible", \.isCollapsible),
      KindProp("collapsed", \.isCollapsed),
    ]
  }

  /// The worker's name.
  public var name: String
  /// The worker's type, the first badge.
  public var agent: String?
  /// More chips after its type.
  public var badges: [Chip] = []
  /// The one-line task.
  public var task: Spans?
  /// The worker's state.
  public var status: AgentStatus?
  /// The model chip.
  public var model: String?
  /// The span token whose color is the dot on the model chip.
  public var thinking: SpanToken?
  /// What the worker reports about its work.
  public var stats: AgentStats?
  /// The tool running now.
  public var tool: AgentTool?
  /// The retry countdown.
  public var retry: AgentRetry?
  /// The nesting depth, capped at 6.
  public var depth: Int?
  /// Whether the row folds its children.
  public var isCollapsible = false
  /// Whether the row starts folded.
  public var isCollapsed = false

  private let content: Content

  package var descriptionLabel: String? { name }

  public var body: some View {
    FallbackBox(Self.role, title: descriptionLabel) {
      Slot(content)
    }
  }

  /// A worker `name` of type `agent` doing `task`, in state `status`, with `content` as
  /// its expanded content.
  public init(
    _ name: String,
    agent: String? = nil,
    task: (any SpansConvertible)? = nil,
    status: AgentStatus? = nil,
    @ViewBuilder content: () -> Content
  ) {
    self.name = name
    self.agent = agent
    self.task = task?.spans
    self.status = status
    self.content = content()
  }

  /// This agent with more chips after its type.
  public func badges(_ badges: [Chip]) -> Self {
    setting(\.badges, badges)
  }

  /// This agent with a model chip, and a dot in the color of the span token `thinking`.
  public func model(_ model: String, thinking: SpanToken? = nil) -> Self {
    var copy = self
    copy.model = model
    copy.thinking = thinking
    return copy
  }

  /// This agent with `stats` of its work.
  public func stats(_ stats: AgentStats) -> Self {
    setting(\.stats, stats)
  }

  /// This agent with the tool it runs now.
  public func tool(_ tool: AgentTool) -> Self {
    setting(\.tool, tool)
  }

  /// This agent with a retry countdown, which wins over its tool.
  public func retry(_ retry: AgentRetry) -> Self {
    setting(\.retry, retry)
  }

  /// This agent nested `depth` levels deep, capped at 6.
  public func depth(_ depth: Int) -> Self {
    setting(\.depth, depth)
  }

  /// This agent with a row that folds its children.
  public func collapsible(_ collapsible: Bool = true) -> Self {
    setting(\.isCollapsible, collapsible)
  }

  /// This agent starting folded, when it is collapsible.
  public func collapsed(_ collapsed: Bool = true) -> Self {
    setting(\.isCollapsed, collapsed)
  }
}

extension Agent where Content == EmptyView {
  /// A worker `name` of type `agent` doing `task`, in state `status`, with no content.
  public init(
    _ name: String,
    agent: String? = nil,
    task: (any SpansConvertible)? = nil,
    status: AgentStatus? = nil
  ) {
    self.init(name, agent: agent, task: task, status: status) {}
  }
}
