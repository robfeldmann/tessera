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
package enum ChecklistMode: NamedOption {
  /// The whole list, in phases.
  case full
  /// A pill with the open items in a popover.
  case hud
  /// A "still open" reminder with the open items under a disclosure.
  case reminder
}

/// One item of a checklist phase.
package struct ChecklistControlStep: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["id", "note", "status", "text"] }

  /// The item's id, which keys its completion animation.
  package var id: String
  /// The item's text.
  package var text: Spans
  /// The item's state.
  package var status: WorkStatus?
  /// A remark shown below the entry.
  package var note: Spans?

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
  package init(
    _ text: some SpansConvertible,
    id: String,
    status: WorkStatus? = nil,
    note: (any SpansConvertible)? = nil
  ) {
    self.id = id
    self.text = text.spans
    self.status = status
    self.note = note?.spans
  }
}

/// One phase of a checklist: a titled group of items that folds.
package struct ChecklistControlPhase: Equatable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["collapsed", "id", "items", "title"] }

  /// The phase's id, which keys its fold.
  package var id: String
  /// The program's own id, where ``id`` is only the text of it.
  var key: ValueKey?
  /// What tells the phase apart from the others.
  var foldKey: ValueKey { key ?? ValueKey(value: id) }
  /// The phase's title.
  package var title: Spans?
  /// Whether it starts folded.
  package var collapsed: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The phase's items.
  package var items: [ChecklistControlStep]

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("id", id)
    fields.set("title", title)
    fields.set("collapsed", collapsed)
    fields.set("items", items)
    return fields.value
  }

  /// A phase with id `id` holding `items`, titled `title`.
  package init(
    _ id: String,
    title: (any SpansConvertible)? = nil,
    items: [ChecklistControlStep]
  ) {
    self.id = id
    self.title = title?.spans
    self.items = items
  }

  /// This phase starting folded when `collapsed` is true and open when it is false; a phase
  /// that never says folds once it is complete.
  package func collapsed(_ collapsed: Bool = true) -> Self {
    var copy = self
    copy.collapsed = collapsed
    return copy
  }
}

// MARK: - Message

/// The look a message is drawn and sent as.
package enum MessageVariant: NamedOption {
  /// A raised block for your own words; the others' stand plain under their avatar and
  /// name.
  case auto
  /// A raised block on both sides.
  case bubble
  /// No blocks: every message from the start side, under its avatar and name.
  case flat
}

/// Which side of the conversation a ``Message`` stands on.
public enum MessageSide: CaseIterable, Equatable, Hashable, Sendable {
  /// Someone else's.
  case leading
  /// The person at the program, whose messages stand at the right on a raised block,
  /// unless the look is ``MessageStyle/flat``.
  case trailing
}

/// A host knows the sides as `start` and `end`.
extension MessageSide: NamedOption {
  package static var names: Set<String> { ["start", "end"] }
  package var descriptionValue: DescriptionValue {
    .name(self == .leading ? "start" : "end")
  }
}

/// When the buttons of a ``Message`` are in sight, given to
/// ``Message/actions(visibility:_:)``.
public struct MessageActionsVisibility: Equatable, Hashable, Sendable {
  /// While the pointer is over the message, after a click on it until a press elsewhere,
  /// and while it is focused.
  public static let automatic = Self(isKeptUp: false)
  /// Always, as under the newest answer.
  public static let visible = Self(isKeptUp: true)

  private let isKeptUp: Bool
}

/// When a message's actions show.
package enum MessageReveal: NamedOption {
  /// Kept up, for the latest answer.
  case always
  /// On the pointer.
  case hover
}

/// A reaction chip under a message.
public struct MessageReaction: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["count", "on", "text"] }

  /// The emoji or words, which tell one reaction from another.
  public var text: String
  /// How many reacted, hidden at 0 and when `nil`.
  public var count: Int?
  /// Whether the local user reacted, as a host sends it: `nil` when it does not say.
  package var on: Bool?  // swiftlint:disable:this discouraged_optional_boolean

  /// Whether the person at the program reacted.
  public var isOn: Bool {
    get { on == true }
    set { on = newValue ? true : nil }
  }

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("text", text)
    fields.set("count", count)
    fields.set("on", on)
    return fields.value
  }

  /// A reaction of `text` that `count` people gave, among them the person at the program
  /// when `isOn` is true.
  public init(_ text: String, count: Int? = nil, isOn: Bool = false) {
    self.text = text
    self.count = count
    self.on = isOn ? true : nil
  }
}

// MARK: - Stacktrace

/// The look a stack trace is sent as.
package enum StacktraceVariant: NamedOption {
  /// An error card with app frames and folded library runs.
  case frames
  /// The frames as plain mono text, each written `at fn (file:line:col)`, with a Copy
  /// button below.
  case mono
  /// Frames listed on one side, the source of the selected one, highlighted, on the other.
  case split
}

/// The error a ``Stacktrace`` heads with.
public struct StackError: Hashable, PropValue, Sendable {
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

/// The lines of source around a call, which a ``Stacktrace`` shows for the chosen one in
/// every style but ``StacktraceStyle/mono``.
public struct StackSource: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["line", "lines", "start"] }

  /// The number of the first of the lines; 1 when `nil`.
  public var firstLine: Int?
  /// The lines of source.
  public var lines: [String]
  /// The number of the line to mark; the call's own line when `nil`.
  public var failedLine: Int?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("start", firstLine)
    fields.set("lines", lines)
    fields.set("line", failedLine)
    return fields.value
  }

  /// The `lines` of source whose first is line `firstLine`, with line `failedLine` marked.
  public init(_ lines: [String], firstLine: Int? = nil, failedLine: Int? = nil) {
    self.lines = lines
    self.firstLine = firstLine
    self.failedLine = failedLine
  }
}

/// One call of a stack trace.
public struct StackFrame: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["app", "code", "col", "file", "fn", "line"] }

  /// The function.
  public var function: String?
  /// The path of the source file, written the way the program names it.
  public var file: String?
  /// The 1-based line.
  public var line: Int?
  /// The 1-based column.
  public var column: Int?
  /// The lines of source around the call.
  public var source: StackSource?
  /// Whether the call is in the program's own code; `nil` when it has not said, which
  /// counts as its own.
  package var app: Bool?  // swiftlint:disable:this discouraged_optional_boolean

  /// Whether the call is a library's, set with ``library(_:)``.
  public var isLibrary: Bool { app == false }

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("fn", function)
    fields.set("file", file)
    fields.set("line", line)
    fields.set("col", column)
    fields.set("app", app)
    fields.set("code", source)
    return fields.value
  }

  /// A call of `function` at `file`, 1-based `line` and `column`.
  public init(
    function: String? = nil, file: String? = nil, line: Int? = nil, column: Int? = nil
  ) {
    self.function = function
    self.file = file
    self.line = line
    self.column = column
  }

  /// This call as a library's when `isLibrary` is true: a run of those folds into one row.
  public func library(_ isLibrary: Bool = true) -> Self {
    var copy = self
    copy.app = isLibrary ? false : nil
    return copy
  }

  /// This call with the lines of source around it.
  public func source(_ source: StackSource) -> Self {
    var copy = self
    copy.source = source
    return copy
  }
}

// MARK: - Questions

/// The name a description sends a questionnaire's look under.
package enum QuestionsVariant: NamedOption {
  /// For a single short question in the middle of a transcript: its text, a chip for each
  /// choice with the key that picks it, and a hint, all in line with what surrounds them.
  case inline
  /// All questions at once, one after another; each shrinks to a single row once answered.
  case list
  /// A question at a time, showing how far along the user is, with buttons to go back, pass
  /// over or go on.
  case steps
}

/// A choice of a question: a value that is also its label, or a value with its own label
/// and a second line.
package struct QuestionsControlChoice: Hashable, PropValue, ExpressibleByStringLiteral,
  Sendable
{
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["detail", "label", "value"] }

  /// The choice's answer.
  package var value: String
  /// What the choice reads as; the value when `nil`.
  package var label: String?
  /// Further explanation of the choice, below its name on a card.
  package var detail: String?
  /// The tag of a choice a ``Questions`` built, which tells it apart wherever it moves.
  var key: ValueKey?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("value", value)
    fields.set("label", label)
    fields.set("detail", detail)
    return fields.value
  }

  /// A choice whose answer is `value`, which is also its label.
  package init(_ value: String) {
    self.value = value
  }

  /// A choice whose answer is `value`, which is also its label.
  package init(stringLiteral value: String) {
    self.init(value)
  }

  /// A choice whose answer is `value`, drawn as `label` with a second line `detail`.
  package init(value: String, label: String? = nil, detail: String? = nil) {
    self.value = value
    self.label = label
    self.detail = detail
  }
}

/// A question's free-text answer, taken from an input view of the questionnaire.
package struct QuestionsControlOther: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["placeholder"] }

  /// A free-text answer with no placeholder.
  package static let enabled = Self(placeholder: nil)

  /// The field's placeholder.
  package var placeholder: String?

  /// A record holding the placeholder, empty when there is none.
  package var descriptionValue: DescriptionValue {
    .record(placeholder.map { ["placeholder": .string($0)] } ?? [:])
  }

  /// A free-text answer whose field says `placeholder`.
  package static func placeholder(_ placeholder: String) -> Self {
    Self(placeholder: placeholder)
  }
}

/// A question's answer: a choice value or text, or the values of a multiple choice.
package enum QuestionsControlAnswer: Hashable, PropValue, ExpressibleByArrayLiteral,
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
  package init(arrayLiteral values: String...) {
    self = .many(values)
  }

  /// The answer `value`.
  package init(stringLiteral value: String) {
    self = .one(value)
  }
}

/// The answer to one question of a questionnaire, by the question's id.
package struct QuestionsControlResponse: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["answer", "question"] }

  /// The id of the question.
  package var question: String
  /// Its answer.
  package var answer: QuestionsControlAnswer

  package var descriptionValue: DescriptionValue {
    .record(["question": .string(question), "answer": answer.descriptionValue])
  }

  /// The answer `answer` to the question `question`.
  package init(question: String, answer: QuestionsControlAnswer) {
    self.question = question
    self.answer = answer
  }
}

/// One question of a questionnaire.
package struct QuestionsControlItem: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["choices", "description", "id", "multi", "other", "prompt", "required"]
  }

  /// Identifies the question: events name it, and the answers are keyed by it.
  package var id: String
  /// The question.
  package var prompt: String?
  /// Extra explanation that follows the question.
  package var description: String?
  /// The choices.
  package var choices: [QuestionsControlChoice]
  /// Whether several choices may be picked.
  package var multi: Bool?  // swiftlint:disable:this discouraged_optional_boolean
  /// The free-text answer.
  package var other: QuestionsControlOther?
  /// Whether the question has no Skip.
  package var required: Bool?  // swiftlint:disable:this discouraged_optional_boolean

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
  package init(id: String, prompt: String? = nil, choices: [QuestionsControlChoice] = [])
  {
    self.id = id
    self.prompt = prompt
    self.choices = choices
  }

  /// This question with a line `description` under the prompt.
  package func description(_ description: String) -> Self {
    var copy = self
    copy.description = description
    return copy
  }

  /// This question taking several picks: its answer is a list of values.
  package func multi(_ multi: Bool = true) -> Self {
    var copy = self
    copy.multi = multi
    return copy
  }

  /// This question taking a free-text answer.
  package func other(_ other: QuestionsControlOther) -> Self {
    var copy = self
    copy.other = other
    return copy
  }

  /// This question made mandatory or optional. A required one offers no Skip, holds Next
  /// until it is answered, and holds Submit until every required question is.
  package func required(_ required: Bool = true) -> Self {
    var copy = self
    copy.required = required
    return copy
  }
}
