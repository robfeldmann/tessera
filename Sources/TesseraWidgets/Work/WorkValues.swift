import TesseraCore

/// The fields of a record, set only where the value has one.
private struct WorkFields {
  var storage: [String: DescriptionValue] = [:]

  var value: DescriptionValue { .record(storage) }

  mutating func set<Value: PropValue>(_ name: String, _ value: Value?) {
    storage[name] = value?.descriptionValue
  }
}

// MARK: - Checklist

/// How a checklist presents itself.
@_spi(Kinds) public enum ChecklistMode: NamedOption {
  /// The whole list, in phases.
  case full
  /// A pill with the open items in a popover.
  case hud
  /// A "still open" reminder with the open items under a disclosure.
  case reminder
}

/// The state of a checklist item.
@_spi(Kinds) public enum ChecklistItemStatus: NamedOption {
  /// Being worked on.
  case active
  /// Waiting on something, which the item's note may say.
  case blocked
  /// Finished.
  case done
  /// Given up on.
  case dropped
  /// Not started.
  case pending
}

/// One item of a checklist phase.
@_spi(Kinds) public struct ChecklistItem: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["id", "note", "status", "text"] }

  /// The item's id, which keys its completion animation.
  public var id: String
  /// The item's text.
  public var text: Spans
  /// The item's state.
  public var status: ChecklistItemStatus?
  /// A line under the item.
  public var note: Spans?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("id", id)
    fields.set("text", text)
    fields.set("status", status)
    fields.set("note", note)
    return fields.value
  }

  /// An item with id `id` reading `text`, in state `status`, with `note` as a line under
  /// it.
  public init(
    _ text: some SpansConvertible,
    id: String,
    status: ChecklistItemStatus? = nil,
    note: (any SpansConvertible)? = nil
  ) {
    self.id = id
    self.text = text.spans
    self.status = status
    self.note = note?.spans
  }
}

/// One phase of a checklist: a titled group of items that folds.
@_spi(Kinds) public struct ChecklistPhase: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["collapsed", "id", "items", "title"] }

  /// The phase's id, which keys its fold.
  public var id: String
  /// The phase's title.
  public var title: Spans?
  /// Whether it starts folded.
  public var collapsed: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The phase's items.
  public var items: [ChecklistItem]

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("id", id)
    fields.set("title", title)
    fields.set("collapsed", collapsed)
    fields.set("items", items)
    return fields.value
  }

  /// A phase with id `id` holding `items`, titled `title`.
  public init(
    _ id: String,
    title: (any SpansConvertible)? = nil,
    items: [ChecklistItem]
  ) {
    self.id = id
    self.title = title?.spans
    self.items = items
  }

  /// This phase starting folded when `collapsed` is true and open when it is false; a phase
  /// that never says folds once it is complete.
  public func collapsed(_ collapsed: Bool = true) -> Self {
    var copy = self
    copy.collapsed = collapsed
    return copy
  }
}

// MARK: - Suggestions

/// How suggestions look.
@_spi(Kinds) public enum SuggestionsVariant: NamedOption {
  /// Small cards, each with its text and a muted line under it.
  case cards
  /// Chips.
  case chips
  /// Numbered rows, with their keys at the right.
  case rows
}

/// One suggestion: a prompt to ask next.
@_spi(Kinds) public struct SuggestionsItem: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["detail", "icon", "id", "keys", "text"] }

  /// The suggestion's id, which an activation names; its text when `nil`.
  public var id: String?
  /// The prompt as shown.
  public var text: String
  /// A second line: muted after the text in rows, under it in cards, the tooltip in chips.
  public var detail: String?
  /// The leading icon.
  public var icon: IconName?
  /// The keycaps at the right of a row; none when empty, the row's number when `nil`.
  public var keys: [String]?  // swiftlint:disable:this discouraged_optional_collection

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("id", id)
    fields.set("text", text)
    fields.set("detail", detail)
    fields.set("icon", icon)
    fields.set("keys", keys)
    return fields.value
  }

  /// A suggestion reading `text`, named `id`, with `detail` as its second line and `icon`
  /// leading it.
  public init(
    _ text: String,
    id: String? = nil,
    detail: String? = nil,
    icon: IconName? = nil
  ) {
    self.id = id
    self.text = text
    self.detail = detail
    self.icon = icon
  }

  /// This suggestion showing `key` as a keycap at the right of a row.
  public func keyboardShortcut(_ key: String) -> Self {
    keyboardShortcut([key])
  }

  /// This suggestion showing `keys` as keycaps at the right of a row; `[]` shows none.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    var copy = self
    copy.keys = keys
    return copy
  }

  /// This suggestion showing the keys `first`, `second` and `more` as keycaps at the
  /// right of a row.
  public func keyboardShortcut(_ first: String, _ second: String, _ more: String...)
    -> Self
  {
    keyboardShortcut([first, second] + more)
  }
}

// MARK: - Block

/// Whether a block's command still runs.
@_spi(Kinds) public enum BlockState: NamedOption {
  /// The command finished.
  case done
  /// The command is still running.
  case running
}

// MARK: - Agent

/// The state of an agent, its own vocabulary: the states of a tool do not apply.
@_spi(Kinds) public enum AgentStatus: NamedOption {
  /// Stopped by the user or the program.
  case aborted
  /// Finished.
  case done
  /// Failed.
  case failed
  /// Standing by.
  case idle
  /// Paused.
  case parked
  /// Waiting to start.
  case pending
  /// Working.
  case running
}

/// What an agent reports about its work: each part shows only when given. The timer counts
/// on from `age` while the agent runs or waits, and shows `took` once it is settled.
/// Without stats the row has no timer.
@_spi(Kinds) public struct AgentStats: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    [
      "age", "context", "contextLabel", "cost", "done", "requests", "took", "tokens",
      "tools",
    ]
  }

  /// The tool calls made, shown when above 0.
  public var tools: Int?
  /// The requests made, shown when above 0.
  public var requests: Int?
  /// The share done, 0 to 1, drawn as a ring while the agent runs.
  public var done: Double?
  /// The context used: a fraction from 0 to 1, or a percent above 1.
  public var context: Double?
  /// The meter's tooltip and label.
  public var contextLabel: String?
  /// The tokens used, shown when `context` is absent.
  public var tokens: Int?
  /// The cost in dollars, shown when above 0.
  public var cost: Double?
  /// The milliseconds already elapsed.
  public var age: Int?
  /// The final duration in milliseconds.
  public var took: Int?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("tools", tools)
    fields.set("requests", requests)
    fields.set("done", done)
    fields.set("context", context)
    fields.set("contextLabel", contextLabel)
    fields.set("tokens", tokens)
    fields.set("cost", cost)
    fields.set("age", age)
    fields.set("took", took)
    return fields.value
  }

  /// Stats with the parts given.
  public init(
    tools: Int? = nil,
    requests: Int? = nil,
    done: Double? = nil,
    context: Double? = nil,
    contextLabel: String? = nil,
    tokens: Int? = nil,
    cost: Double? = nil,
    age: Int? = nil,
    took: Int? = nil
  ) {
    self.tools = tools
    self.requests = requests
    self.done = done
    self.context = context
    self.contextLabel = contextLabel
    self.tokens = tokens
    self.cost = cost
    self.age = age
    self.took = took
  }
}

/// The tool an agent runs now, shown on its second line while it runs.
@_spi(Kinds) public struct AgentTool: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["age", "intent", "name"] }

  /// The tool's name, which picks its icon.
  public var name: String
  /// What it is doing.
  public var intent: Spans?
  /// The milliseconds elapsed.
  public var age: Int?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("name", name)
    fields.set("intent", intent)
    fields.set("age", age)
    return fields.value
  }

  /// The tool `name` doing `intent`, `age` milliseconds in.
  public init(_ name: String, intent: (any SpansConvertible)? = nil, age: Int? = nil) {
    self.name = name
    self.intent = intent?.spans
    self.age = age
  }
}

/// An agent's retry countdown, which wins over its tool on the second line.
@_spi(Kinds) public struct AgentRetry: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["age", "attempt", "delay", "error", "max"] }

  /// The attempt.
  public var attempt: Int?
  /// The attempts allowed.
  public var max: Int?
  /// The wait before the next attempt, in milliseconds.
  public var delay: Int?
  /// The milliseconds of the wait already gone.
  public var age: Int?
  /// The error, shown as the line's tooltip.
  public var error: String?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("attempt", attempt)
    fields.set("max", max)
    fields.set("delay", delay)
    fields.set("age", age)
    fields.set("error", error)
    return fields.value
  }

  /// A countdown with the parts given.
  public init(
    attempt: Int? = nil,
    max: Int? = nil,
    delay: Int? = nil,
    age: Int? = nil,
    error: String? = nil
  ) {
    self.attempt = attempt
    self.max = max
    self.delay = delay
    self.age = age
    self.error = error
  }
}

// MARK: - Tool

/// How a tool draws its target.
@_spi(Kinds) public enum ToolTargetKind: NamedOption {
  /// One shell line split into runs: programs, flags, strings, variables and operators.
  case command
  /// A path: the directory dim, the file strong, a line suffix quiet.
  case path
  /// The text between two curly quotes.
  case pattern
  /// The text between two curly quotes.
  case query
  /// The text as given.
  case text
}

/// How a tool is framed.
@_spi(Kinds) public enum ToolFrame: NamedOption {
  /// One ring, warning-toned while it waits for approval and red on an error.
  case card
  /// No ring, tint or status bar: a head line and an indented body.
  case inline
}

/// How a tool clamps its body while folded.
@_spi(Kinds) public enum ToolPreview: Hashable, PropValue, Sendable {
  /// The whole body, its children clamping themselves.
  case children
  /// The body's first this many lines, under a fade.
  case lines(Int)
  /// The body's last this many lines, under a fade; this wins over `lines`.
  case tail(Int)

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["children"] }

  package static var fields: Set<String> { ["lines", "tail"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .children: .name("children")
    case .lines(let count): .record(["lines": .cells(count)])
    case .tail(let count): .record(["tail": .cells(count)])
    }
  }
}

/// A hover button of a tool. A click runs its id as an action on the tool.
@_spi(Kinds) public struct ToolButton: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["id", "keys", "label"] }

  /// The action's id.
  public var id: String
  /// The button's label; the id when `nil`.
  public var label: String?
  /// The keycaps it shows.
  public var keys: [String]?  // swiftlint:disable:this discouraged_optional_collection

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("id", id)
    fields.set("label", label)
    fields.set("keys", keys)
    return fields.value
  }

  /// A button running `id`, labeled `label`.
  public init(_ id: String, label: String? = nil) {
    self.id = id
    self.label = label
  }

  /// This button showing `key` as its keycap.
  public func keyboardShortcut(_ key: String) -> Self {
    keyboardShortcut([key])
  }

  /// This button showing `keys` as keycaps.
  public func keyboardShortcut(_ keys: [String]) -> Self {
    var copy = self
    copy.keys = keys
    return copy
  }

  /// This button showing the keys `first`, `second` and `more` as keycaps.
  public func keyboardShortcut(_ first: String, _ second: String, _ more: String...)
    -> Self
  {
    keyboardShortcut([first, second] + more)
  }
}

/// The look of a tool's approval while it waits.
@_spi(Kinds) public enum ToolConfirm: NamedOption {
  /// A warning-toned frame, a pulsing chip and Deny and Allow buttons in a foot.
  case card
  /// A radio list of scopes, how long the yes lasts, then the buttons.
  case scopes
  /// One compact warning strip under the head.
  case strip
}

/// One scope of a tool's approval: how long a yes lasts.
@_spi(Kinds) public struct ToolScope: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["id", "label"] }

  /// The scope's id, sent as the buttons' value.
  public var id: String
  /// Its label; the id when `nil`.
  public var label: String?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("id", id)
    fields.set("label", label)
    return fields.value
  }

  /// The scope `id`, labeled `label`.
  public init(_ id: String, label: String? = nil) {
    self.id = id
    self.label = label
  }
}

/// A tool's approval panel: its question and its buttons' labels, and for the scopes look
/// its scopes.
@_spi(Kinds) public struct ToolAsk: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["allow", "always", "deny", "scope", "scopes", "text"]
  }

  /// The question.
  public var text: String?
  /// The Allow button's label.
  public var allow: String?
  /// The Deny button's label.
  public var deny: String?
  /// The Always button's label.
  public var always: String?
  /// Whether the Always button is hidden.
  public var hidesAlways = false
  /// The radios of the scopes look.
  public var scopes: [ToolScope]
  /// The selected scope.
  public var scope: String?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("text", text)
    fields.set("allow", allow)
    fields.set("deny", deny)
    if hidesAlways {
      fields.storage["always"] = .bool(false)
    } else {
      fields.set("always", always)
    }
    fields.set("scopes", scopes.isEmpty ? nil : scopes)
    fields.set("scope", scope)
    return fields.value
  }

  /// An approval panel asking `text`, with the labels given. `scopes` are the radios of
  /// the scopes look, `scope` the selected one.
  public init(
    _ text: String? = nil,
    allow: String? = nil,
    deny: String? = nil,
    always: String? = nil,
    scopes: [ToolScope] = [],
    scope: String? = nil
  ) {
    self.text = text
    self.allow = allow
    self.deny = deny
    self.always = always
    self.scopes = scopes
    self.scope = scope
  }

  /// This panel without its Always button.
  public func withoutAlways() -> Self {
    var copy = self
    copy.always = nil
    copy.hidesAlways = true
    return copy
  }
}

/// How a person answered a tool's approval, shown as a chip in its head.
@_spi(Kinds) public enum ToolApproval: NamedOption {
  /// Allowed every time.
  case always
  /// Denied.
  case denied
  /// Allowed this once.
  case once
  /// Allowed for the session.
  case session
}

// MARK: - Message

/// How a message looks.
@_spi(Kinds) public enum MessageVariant: NamedOption {
  /// The agent chat look: an accent bubble for the end side, plain prose under a small
  /// avatar and the name for the start side.
  case auto
  /// Bubbles on both sides, the start side soft gray beside an avatar.
  case bubble
  /// Rows from the left with an avatar, a name and a time, the body under them.
  case flat
}

/// Which side a message is on.
@_spi(Kinds) public enum MessageSide: NamedOption {
  /// The local user: the right side, and the accent bubble in the auto and bubble looks.
  case end
  /// Someone else.
  case start
}

/// When a message's actions show.
@_spi(Kinds) public enum MessageReveal: NamedOption {
  /// Kept up, for the latest answer.
  case always
  /// On the pointer.
  case hover
}

/// A reaction chip under a message.
@_spi(Kinds) public struct MessageReaction: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["count", "on", "text"] }

  /// The emoji or glyph, which is the reaction's identity.
  public var text: String
  /// How many reacted, hidden at 0.
  public var count: Int?
  /// Whether the local user reacted.
  public var on: Bool?  // swiftlint:disable:this discouraged_optional_boolean

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("text", text)
    fields.set("count", count)
    fields.set("on", on)
    return fields.value
  }

  /// A chip of `text` that `count` have reacted with.
  public init(_ text: String, count: Int? = nil) {
    self.text = text
    self.count = count
  }

  /// This reaction drawn as the local user's own when `on` is true.
  public func on(_ on: Bool = true) -> Self {
    var copy = self
    copy.on = on
    return copy
  }
}

// MARK: - Stacktrace

/// How a stack trace looks.
@_spi(Kinds) public enum StacktraceVariant: NamedOption {
  /// An error card with app frames and folded library runs.
  case frames
  /// A mono well of `at fn (file:line:col)` lines with Copy at the foot.
  case mono
  /// The frame list beside the selected frame's highlighted code.
  case split
}

/// The error a stack trace heads with.
@_spi(Kinds) public struct StackError: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["message", "type"] }

  /// The error's type.
  public var type: String?
  /// The error's message.
  public var message: String?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("type", type)
    fields.set("message", message)
    return fields.value
  }

  /// An error of `type` with `message`; either may be left out.
  public init(type: String? = nil, message: String? = nil) {
    self.type = type
    self.message = message
  }
}

/// A source excerpt for a stack trace frame, shown by the split look.
@_spi(Kinds) public struct StackCode: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["line", "lines", "start"] }

  /// The number of the excerpt's first line.
  public var start: Int?
  /// The lines of source.
  public var lines: [String]
  /// The line to mark; the frame's own line when `nil`.
  public var line: Int?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("start", start)
    fields.set("lines", lines)
    fields.set("line", line)
    return fields.value
  }

  /// The `lines` of source whose first is line `start`, with `line` marked.
  public init(start: Int? = nil, lines: [String], line: Int? = nil) {
    self.start = start
    self.lines = lines
    self.line = line
  }
}

/// One frame of a stack trace, innermost first.
@_spi(Kinds) public struct StackFrame: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["app", "code", "col", "file", "fn", "line"] }

  /// The function.
  public var fn: String?
  /// The file path, as the program knows it.
  public var file: String?
  /// The 1-based line.
  public var line: Int?
  /// The 1-based column.
  public var col: Int?
  /// Whether the frame is the program's own code; a library's is folded or dim.
  public var app: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The source excerpt.
  public var code: StackCode?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("fn", fn)
    fields.set("file", file)
    fields.set("line", line)
    fields.set("col", col)
    fields.set("app", app)
    fields.set("code", code)
    return fields.value
  }

  /// A frame in function `fn` at `file`, 1-based `line` and `col`.
  public init(fn: String? = nil, file: String? = nil, line: Int? = nil, col: Int? = nil) {
    self.fn = fn
    self.file = file
    self.line = line
    self.col = col
  }

  /// This frame as the program's own code when `app` is true, a library's when it is
  /// false.
  public func app(_ app: Bool) -> Self {
    var copy = self
    copy.app = app
    return copy
  }

  /// This frame with the source excerpt `code`.
  public func code(_ code: StackCode) -> Self {
    var copy = self
    copy.code = code
    return copy
  }
}

// MARK: - Trace

/// How a trace looks.
@_spi(Kinds) public enum TraceVariant: NamedOption {
  /// A bare card: a head, a prose body on a hairline and a row of source chips.
  case card
  /// Lines on a vertical hairline rail, one glyph per step.
  case rail
  /// One line that unfolds into a compact list.
  case summary
}

/// A source chip of a trace or one of its lines: a click opens its link.
@_spi(Kinds) public struct TraceSource: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["href", "site", "title"] }

  /// The chip's tooltip.
  public var title: String?
  /// The page the chip opens.
  public var href: String?
  /// The site shown after a colored dot; the host of the link when `nil`.
  public var site: String?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("title", title)
    fields.set("href", href)
    fields.set("site", site)
    return fields.value
  }

  /// A chip for the page at `href` called `title`, showing `site`.
  public init(title: String? = nil, href: String? = nil, site: String? = nil) {
    self.title = title
    self.href = href
    self.site = site
  }
}

/// One step of a trace.
@_spi(Kinds) public struct TraceLine: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    [
      "age", "detail", "icon", "id", "open", "sources", "status", "target", "title",
      "took",
    ]
  }

  /// The step's id, which keys its content and its open state; its index when `nil`.
  public var id: String?
  /// The step's glyph, tinted by its status.
  public var icon: IconName?
  /// The step in words.
  public var title: Spans?
  /// What the step acted on, in mono.
  public var target: Spans?
  /// A dim line under the step's row.
  public var detail: Spans?
  /// The step's state.
  public var status: WorkStatus?
  /// The milliseconds elapsed.
  public var age: Int?
  /// The milliseconds the step took, once settled.
  public var took: Int?
  /// Whether the step's content shows.
  public var open: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  // swiftlint:disable discouraged_optional_collection
  /// The chips under the step.
  public var sources: [TraceSource]?
  // swiftlint:enable discouraged_optional_collection

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("id", id)
    fields.set("icon", icon)
    fields.set("title", title)
    fields.set("target", target)
    fields.set("detail", detail)
    fields.set("status", status)
    fields.set("age", age)
    fields.set("took", took)
    fields.set("open", open)
    fields.set("sources", sources)
    return fields.value
  }

  /// A step identified by `id`, described in words by `title`, acting on `target`.
  public init(
    id: String? = nil,
    title: (any SpansConvertible)? = nil,
    target: (any SpansConvertible)? = nil
  ) {
    self.id = id
    self.title = title?.spans
    self.target = target?.spans
  }

  /// This step with the glyph `icon`.
  public func icon(_ icon: IconName) -> Self {
    var copy = self
    copy.icon = icon
    return copy
  }

  /// This step with a dim line `detail` under its row.
  public func detail(_ detail: some SpansConvertible) -> Self {
    var copy = self
    copy.detail = detail.spans
    return copy
  }

  /// This step in state `status`.
  public func status(_ status: WorkStatus) -> Self {
    var copy = self
    copy.status = status
    return copy
  }

  /// This step's milliseconds elapsed, the live timer while it runs.
  public func age(_ age: Int) -> Self {
    var copy = self
    copy.age = age
    return copy
  }

  /// This step's milliseconds once settled.
  public func took(_ took: Int) -> Self {
    var copy = self
    copy.took = took
    return copy
  }

  /// This step with its content shown or hidden.
  public func open(_ open: Bool = true) -> Self {
    var copy = self
    copy.open = open
    return copy
  }

  /// This step with chips `sources` under it.
  public func sources(_ sources: [TraceSource]) -> Self {
    var copy = self
    copy.sources = sources
    return copy
  }
}

// MARK: - Questions

/// How a questionnaire looks.
@_spi(Kinds) public enum QuestionsVariant: NamedOption {
  /// A prompt, keyed chips and a hint in the flow: one quick question mid-transcript.
  case inline
  /// Every question in order; answered ones fold to one line.
  case list
  /// One card per question with progress and Back, Skip and Next.
  case steps
}

/// A choice of a question: a bare string as value and label, or a value with its own
/// label and a second line.
@_spi(Kinds)
public struct QuestionChoice: Hashable, PropValue, ExpressibleByStringLiteral, Sendable {
  package static var propKinds: PropKinds { [.record, .string] }

  package static var fields: Set<String> { ["detail", "label", "value"] }

  /// The choice's answer.
  public var value: String
  /// What the choice reads as; the value when `nil`.
  public var label: String?
  /// A second line on a card.
  public var detail: String?
  /// Whether the choice is a bare string.
  public var isBare: Bool

  package var descriptionValue: DescriptionValue {
    if isBare {
      return .string(value)
    }
    var fields = WorkFields()
    fields.set("value", value)
    fields.set("label", label)
    fields.set("detail", detail)
    return fields.value
  }

  /// A choice that is the bare string `value`, which is also its label.
  public init(_ value: String) {
    self.value = value
    isBare = true
  }

  /// A choice that is the bare string `value`, which is also its label.
  public init(stringLiteral value: String) {
    self.init(value)
  }

  /// A choice whose answer is `value`, drawn as `label` with a second line `detail`.
  public init(value: String, label: String? = nil, detail: String? = nil) {
    self.value = value
    self.label = label
    self.detail = detail
    isBare = false
  }
}

/// A question's free-text answer, taken from an input view of the questionnaire.
@_spi(Kinds) public struct QuestionOther: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { [.bool, .record] }

  package static var fields: Set<String> { ["placeholder"] }

  /// A free-text answer with no placeholder.
  public static let enabled = Self(placeholder: nil)

  /// The field's placeholder.
  public var placeholder: String?

  package var descriptionValue: DescriptionValue {
    guard let placeholder else {
      return .bool(true)
    }
    return .record(["placeholder": .string(placeholder)])
  }

  /// A free-text answer whose field says `placeholder`.
  public static func placeholder(_ placeholder: String) -> Self {
    Self(placeholder: placeholder)
  }
}

/// A question's answer: a choice value or text, or the values of a multiple choice.
@_spi(Kinds)
public enum QuestionAnswer: Hashable, PropValue, ExpressibleByArrayLiteral,
  ExpressibleByStringLiteral, Sendable
{
  /// The values of a multiple choice's picks.
  case many([String])
  /// A choice's value, or the text of a free-text answer.
  case one(String)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["many", "one"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .many(let values): .record(["many": values.descriptionValue])
    case .one(let value): .record(["one": value.descriptionValue])
    }
  }

  /// The picks `values` of a multiple choice.
  public init(arrayLiteral values: String...) {
    self = .many(values)
  }

  /// The answer `value`.
  public init(stringLiteral value: String) {
    self = .one(value)
  }
}

/// The answer to one question of a questionnaire, by the question's id.
@_spi(Kinds) public struct QuestionResponse: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["answer", "question"] }

  /// The id of the question.
  public var question: String
  /// Its answer.
  public var answer: QuestionAnswer

  package var descriptionValue: DescriptionValue {
    .record(["question": .string(question), "answer": answer.descriptionValue])
  }

  /// The answer `answer` to the question `question`.
  public init(question: String, answer: QuestionAnswer) {
    self.question = question
    self.answer = answer
  }
}

/// One question of a questionnaire.
@_spi(Kinds) public struct Question: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["choices", "description", "id", "multi", "other", "prompt", "required"]
  }

  /// The question's id: the item of its events and its key among the answers.
  public var id: String
  /// The question.
  public var prompt: String?
  /// A line under the prompt.
  public var description: String?
  /// The choices.
  public var choices: [QuestionChoice]
  /// Whether several choices may be picked.
  public var multi: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The free-text answer.
  public var other: QuestionOther?
  /// Whether the question has no Skip.
  public var required: Bool?  // swiftlint:disable:this discouraged_optional_boolean

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("id", id)
    fields.set("prompt", prompt)
    fields.set("description", description)
    fields.set("choices", choices.isEmpty ? nil : choices)
    fields.set("multi", multi)
    fields.set("other", other)
    fields.set("required", required)
    return fields.value
  }

  /// A question identified by `id`, asking `prompt`, with `choices`.
  public init(id: String, prompt: String? = nil, choices: [QuestionChoice] = []) {
    self.id = id
    self.prompt = prompt
    self.choices = choices
  }

  /// This question with a line `description` under the prompt.
  public func description(_ description: String) -> Self {
    var copy = self
    copy.description = description
    return copy
  }

  /// This question taking several picks: its answer is a list of values.
  public func multi(_ multi: Bool = true) -> Self {
    var copy = self
    copy.multi = multi
    return copy
  }

  /// This question taking a free-text answer.
  public func other(_ other: QuestionOther) -> Self {
    var copy = self
    copy.other = other
    return copy
  }

  /// This question with no Skip: Next waits for its answer, Submit for every required one.
  public func required(_ required: Bool = true) -> Self {
    var copy = self
    copy.required = required
    return copy
  }
}

// MARK: - Prefs

/// A page of a settings page's navigation.
@_spi(Kinds) public struct PrefsPage: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["changed", "disabled", "group", "icon", "id", "label"]
  }

  /// The page's id.
  public var id: String
  /// The page's name; the id when `nil`.
  public var label: String?
  /// The navigation group: consecutive pages of one group share its heading.
  public var group: String?
  /// The page's icon.
  public var icon: IconName?
  /// Why the page can't be opened.
  public var disabled: String?
  /// How many of its settings changed from their default.
  public var changed: Int?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("id", id)
    fields.set("label", label)
    fields.set("group", group)
    fields.set("icon", icon)
    fields.set("disabled", disabled)
    fields.set("changed", changed)
    return fields.value
  }

  /// A page `id` named `label` in the navigation group `group` with `icon`.
  public init(
    _ id: String,
    label: String? = nil,
    group: String? = nil,
    icon: IconName? = nil
  ) {
    self.id = id
    self.label = label
    self.group = group
    self.icon = icon
  }

  /// This page dimmed, with `reason` as its tooltip: it can't be opened.
  public func disabled(_ reason: String) -> Self {
    var copy = self
    copy.disabled = reason
    return copy
  }

  /// This page showing `count` settings changed from their default.
  public func changed(_ count: Int) -> Self {
    var copy = self
    copy.changed = count
    return copy
  }
}

/// How a choice control draws its options.
@_spi(Kinds) public enum PrefsChoiceStyle: NamedOption {
  /// Segments for 2 to 4 short options, else a popup button.
  case auto
  /// A popup button showing the current label.
  case menu
  /// Segments that select at once.
  case segmented
}

/// An option of a choice or multiple-choice control.
@_spi(Kinds) public struct PrefsOption: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["detail", "label", "value"] }

  /// The option's value.
  public var value: String
  /// What the option reads as; the value when `nil`.
  public var label: String?
  /// A segment's tooltip or a menu option's second line.
  public var detail: String?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("value", value)
    fields.set("label", label)
    fields.set("detail", detail)
    return fields.value
  }

  /// An option whose value is `value`, drawn as `label`, with `detail`.
  public init(_ value: String, label: String? = nil, detail: String? = nil) {
    self.value = value
    self.label = label
    self.detail = detail
  }
}

/// The control of a settings row: one of seven kinds, each made by its own factory.
@_spi(Kinds) public struct PrefsControl: Hashable, PropValue, Sendable {
  private enum Form: Hashable, Sendable {
    case action(act: String?, label: String?)
    case choice(value: String, options: [PrefsOption], style: PrefsChoiceStyle?)
    case keys([[String]])
    case multi(values: [String], options: [PrefsOption])
    case number(
      value: Double, min: Double?, max: Double?, step: Double?, unit: String?,
      labels: [Double: String]
    )
    case `switch`(on: Bool)
    case text(value: String, placeholder: String?)
  }

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    [
      "action", "choice", "keys", "mono", "multi", "number", "ordered", "secret",
      "switch",
      "text",
    ]
  }

  private var form: Form
  private var isMono: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  private var isSecret: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  private var isOrdered: Bool?  // swiftlint:disable:this discouraged_optional_boolean

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    switch form {
    case .action(let act, let label):
      var action = WorkFields()
      action.set("act", act)
      action.set("label", label)
      fields.storage["action"] = action.value
    case .choice(let value, let options, let style):
      var choice = WorkFields()
      choice.set("value", value)
      choice.set("options", options)
      choice.set("style", style)
      fields.storage["choice"] = choice.value
    case .keys(let chords):
      fields.storage["keys"] = .list(chords.map(\.descriptionValue))
    case .multi(let values, let options):
      var multi = WorkFields()
      multi.set("values", values)
      multi.set("options", options)
      fields.storage["multi"] = multi.value
    case .number(let value, let min, let max, let step, let unit, let labels):
      var number = WorkFields()
      number.set("value", value)
      number.set("min", min)
      number.set("max", max)
      number.set("step", step)
      number.set("unit", unit)
      if !labels.isEmpty {
        number.storage["labels"] = .list(
          labels.sorted { $0.key < $1.key }
            .map { .record(["value": .number($0.key), "label": .string($0.value)]) }
        )
      }
      fields.storage["number"] = number.value
    case .switch(let on):
      fields.storage["switch"] = .record(["on": .bool(on)])
    case .text(let value, let placeholder):
      var text = WorkFields()
      text.set("value", value)
      text.set("placeholder", placeholder)
      fields.storage["text"] = text.value
    }
    fields.set("mono", isMono)
    fields.set("secret", isSecret)
    fields.set("ordered", isOrdered)
    return fields.value
  }

  private init(_ form: Form) {
    self.form = form
  }

  /// A toggle, on or off.
  public static func `switch`(on: Bool) -> Self {
    Self(.switch(on: on))
  }

  /// A choice of `options` with `value` picked, as segments or a popup per `style`.
  public static func choice(
    value: String,
    options: [PrefsOption],
    style: PrefsChoiceStyle? = nil
  ) -> Self {
    Self(.choice(value: value, options: options, style: style))
  }

  /// A stepper at `value`, kept within `min` and `max` and moved by `step`, showing `unit`
  /// after the number. `labels` name values by number and then replace the step.
  public static func number(
    value: Double,
    min: Double? = nil,
    max: Double? = nil,
    step: Double? = nil,
    unit: String? = nil,
    labels: [Double: String] = [:]
  ) -> Self {
    Self(
      .number(value: value, min: min, max: max, step: step, unit: unit, labels: labels))
  }

  /// A text field look, not an input: it shows `value` and, when that is empty,
  /// `placeholder`.
  public static func text(value: String, placeholder: String? = nil) -> Self {
    Self(.text(value: value, placeholder: placeholder))
  }

  /// Keycap groups, one per chord, each a list of key names.
  public static func keys(_ chords: [[String]]) -> Self {
    Self(.keys(chords))
  }

  /// Toggle chips of `options`, those named in `values` on.
  public static func multi(values: [String], options: [PrefsOption]) -> Self {
    Self(.multi(values: values, options: options))
  }

  /// A small button that runs `act`, labeled `label`.
  public static func action(act: String? = nil, label: String? = nil) -> Self {
    Self(.action(act: act, label: label))
  }

  /// This control drawn in mono, as a choice's or a text's.
  public func mono(_ mono: Bool = true) -> Self {
    var copy = self
    copy.isMono = mono
    return copy
  }

  /// This text control showing dots in place of its value.
  public func secret(_ secret: Bool = true) -> Self {
    var copy = self
    copy.isSecret = secret
    return copy
  }

  /// This multiple-choice control as a reorderable list, enabled ones first.
  public func ordered(_ ordered: Bool = true) -> Self {
    var copy = self
    copy.isOrdered = ordered
    return copy
  }
}

/// A row of a settings section.
@_spi(Kinds) public struct PrefsRow: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    [
      "changed", "control", "defaultLabel", "disabled", "hint", "id", "label", "warning",
    ]
  }

  /// The row's id, which is also the item of its events.
  public var id: String
  /// The label; the id when `nil`.
  public var label: String?
  /// A line under the label.
  public var hint: String?
  /// A warning shown with a warning icon before the label.
  public var warning: String?
  /// Why the row is dimmed and its controls do nothing.
  public var disabled: String?
  /// Whether the row's value differs from its default.
  public var changed: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The default, named in the changed dot's tooltip.
  public var defaultLabel: String?
  /// The row's control.
  public var control: PrefsControl

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("id", id)
    fields.set("label", label)
    fields.set("hint", hint)
    fields.set("warning", warning)
    fields.set("disabled", disabled)
    fields.set("changed", changed)
    fields.set("defaultLabel", defaultLabel)
    fields.set("control", control)
    return fields.value
  }

  /// A row `id` labeled `label`, with `control`.
  public init(_ id: String, label: String? = nil, control: PrefsControl) {
    self.id = id
    self.label = label
    self.control = control
  }

  /// This row with a line `hint` under its label.
  public func hint(_ hint: String) -> Self {
    var copy = self
    copy.hint = hint
    return copy
  }

  /// This row with a warning icon before its label and `warning` under it.
  public func warning(_ warning: String) -> Self {
    var copy = self
    copy.warning = warning
    return copy
  }

  /// This row dimmed, its controls doing nothing, with `reason` under its label.
  public func disabled(_ reason: String) -> Self {
    var copy = self
    copy.disabled = reason
    return copy
  }

  /// This row marked changed from its default.
  public func changed(_ changed: Bool = true) -> Self {
    var copy = self
    copy.changed = changed
    return copy
  }

  /// This row naming `defaultLabel` as the default in its changed dot's tooltip.
  public func defaultLabel(_ defaultLabel: String) -> Self {
    var copy = self
    copy.defaultLabel = defaultLabel
    return copy
  }
}

/// A section of a settings document.
@_spi(Kinds) public struct PrefsSection: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["id", "page", "rows", "title"] }

  /// The section's id.
  public var id: String?
  /// The section's title.
  public var title: String?
  /// The page the section belongs to, which groups search results.
  public var page: String?
  /// The section's rows.
  public var rows: [PrefsRow]

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("id", id)
    fields.set("title", title)
    fields.set("page", page)
    fields.set("rows", rows)
    return fields.value
  }

  /// A section `id` titled `title` of `page`, holding `rows`.
  public init(
    id: String? = nil,
    title: String? = nil,
    page: String? = nil,
    rows: [PrefsRow]
  ) {
    self.id = id
    self.title = title
    self.page = page
    self.rows = rows
  }
}

/// The row a settings page is being edited at with the keyboard.
@_spi(Kinds) public struct PrefsEditing: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["cursor", "draft", "option", "row"] }

  /// The id of the row.
  public var row: String
  /// The option highlighted in a menu.
  public var option: String?
  /// The draft a text row shows.
  public var draft: String?
  /// The caret's UTF-16 offset in the draft.
  public var cursor: Int?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("row", row)
    fields.set("option", option)
    fields.set("draft", draft)
    fields.set("cursor", cursor)
    return fields.value
  }

  /// Editing `row`, with `option` highlighted, or `draft` shown with a caret at `cursor`.
  public init(
    row: String,
    option: String? = nil,
    draft: String? = nil,
    cursor: Int? = nil
  ) {
    self.row = row
    self.option = option
    self.draft = draft
    self.cursor = cursor
  }
}
