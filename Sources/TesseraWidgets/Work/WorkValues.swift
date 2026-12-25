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
  /// A remark shown below the entry.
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

// MARK: - Message

/// How a message looks.
@_spi(Kinds) public enum MessageVariant: NamedOption {
  /// The agent chat look: an accent bubble for the end side, plain prose under a small
  /// avatar and the name for the start side.
  case auto
  /// Every message sits in a rounded box; those of others are pale gray and stand next to
  /// their picture.
  case bubble
  /// No boxes and all on one side: picture, author and hour head each message, with the text
  /// below.
  case flat
}

/// Which side a message is on.
@_spi(Kinds) public enum MessageSide: NamedOption {
  /// The person at this program, whose messages go on the right; in the `auto` and `bubble`
  /// looks their bubble is filled with the accent.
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
  /// The frames as plain mono text, each written `at fn (file:line:col)`, with a Copy
  /// button below.
  case mono
  /// Frames listed on one side, the source of the selected one, highlighted, on the other.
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
  /// The path of the source file, written the way the program names it.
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
@_spi(Kinds)
public struct QuestionChoice: Hashable, PropValue, ExpressibleByStringLiteral, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["detail", "label", "value"] }

  /// The choice's answer.
  public var value: String
  /// What the choice reads as; the value when `nil`.
  public var label: String?
  /// Further explanation of the choice, below its name on a card.
  public var detail: String?

  package var descriptionValue: DescriptionValue {
    var fields = WorkFields()
    fields.set("value", value)
    fields.set("label", label)
    fields.set("detail", detail)
    return fields.value
  }

  /// A choice whose answer is `value`, which is also its label.
  public init(_ value: String) {
    self.value = value
  }

  /// A choice whose answer is `value`, which is also its label.
  public init(stringLiteral value: String) {
    self.init(value)
  }

  /// A choice whose answer is `value`, drawn as `label` with a second line `detail`.
  public init(value: String, label: String? = nil, detail: String? = nil) {
    self.value = value
    self.label = label
    self.detail = detail
  }
}

/// A question's free-text answer, taken from an input view of the questionnaire.
@_spi(Kinds) public struct QuestionOther: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["placeholder"] }

  /// A free-text answer with no placeholder.
  public static let enabled = Self(placeholder: nil)

  /// The field's placeholder.
  public var placeholder: String?

  /// A record holding the placeholder, empty when there is none.
  package var descriptionValue: DescriptionValue {
    .record(placeholder.map { ["placeholder": .string($0)] } ?? [:])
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

  /// Identifies the question: events name it, and the answers are keyed by it.
  public var id: String
  /// The question.
  public var prompt: String?
  /// Extra explanation that follows the question.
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

  /// This question made mandatory or optional. A required one offers no Skip, holds Next
  /// until it is answered, and holds Submit until every required question is.
  public func required(_ required: Bool = true) -> Self {
    var copy = self
    copy.required = required
    return copy
  }
}
