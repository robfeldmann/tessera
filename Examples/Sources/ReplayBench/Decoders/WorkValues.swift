import Tessera
@_spi(Kinds) import TesseraWidgets

/// The look of a `stacktrace`, a style of the view that draws it.
enum StacktraceVariant: WireCases {
  case frames
  case mono
  case split
}

extension ChecklistControlPhase: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("id"), items: try f.required("items"))
    try f.set(&v, "title", \.title)
    try f.set(&v, "collapsed", \.collapsed)
    try f.finish()
    self = v
  }
}

extension ChecklistControlStep: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("text") as Spans, id: try f.required("id"))
    v.status = try f.optional("status", ChecklistStepName.self)?.status
    try f.set(&v, "note", \.note)
    try f.finish()
    self = v
  }
}

/// The statuses of a checklist step, as the wire spells them.
enum ChecklistStepName: WireCases {
  case active
  case blocked
  case done
  case dropped
  case pending

  var status: WorkStatus {
    switch self {
    case .active: .running
    case .blocked: .ask
    case .done: .done
    case .dropped: .cancelled
    case .pending: .pending
    }
  }
}

/// The looks of a `message`, each a style of the view that draws it.
enum MessageVariant: WireCases {
  case auto
  case bubble
  case flat

  var style: MessageStyle {
    switch self {
    case .auto: .automatic
    case .bubble: .bubble
    case .flat: .flat
    }
  }
}

/// The wire calls the sides `start` and `end`.
extension MessageSide: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    guard case .string(let name) = wire else {
      throw .expected("a name", got: wire)
    }
    switch name {
    case "start": self = .leading
    case "end": self = .trailing
    default: throw .unknownName(name, among: ["start", "end"])
    }
  }
}

extension MessageReaction: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("text"))
    try f.set(&v, "count", \.count)
    try f.set(&v, "on", \.on)
    try f.finish()
    self = v
  }
}

extension QuestionsControlChoice: WireDecodable {
  /// A bare string, or `{value, label, detail}`.
  init(wire: WireValue) throws(WireFault) {
    if case .string(let value) = wire {
      self.init(value)
      return
    }
    var f = try Fields(wire)
    self.init(
      value: try f.required("value"), label: try f.optional("label"),
      detail: try f.optional("detail"))
    try f.finish()
  }
}

extension QuestionsControlOther: WireDecodable {
  /// `true`, or `{placeholder}`.
  init(wire: WireValue) throws(WireFault) {
    if case .bool(true) = wire {
      self = .enabled
      return
    }
    var f = try Fields(wire)
    self = .enabled
    try f.set(&self, "placeholder", \.placeholder)
    try f.finish()
  }
}

extension QuestionsControlItem: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(id: try f.required("id"))
    try f.set(&v, "prompt", \.prompt)
    try f.set(&v, "description", \.description)
    try f.set(&v, "choices", \.choices)
    try f.set(&v, "multi", \.multi)
    try f.set(&v, "other", \.other)
    try f.set(&v, "required", \.required)
    try f.finish()
    self = v
  }
}

extension StackError: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self()
    try f.set(&v, "type", \.type)
    try f.set(&v, "message", \.message)
    try f.finish()
    self = v
  }
}

extension StackSource: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      try f.required("lines"), firstLine: try f.optional("start"),
      failedLine: try f.optional("line"))
    try f.finish()
  }
}

extension StackFrame: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self()
    try f.set(&v, "fn", \.function)
    try f.set(&v, "file", \.file)
    try f.set(&v, "line", \.line)
    try f.set(&v, "col", \.column)
    try f.set(&v, "app", \.app)
    try f.set(&v, "code", \.source)
    try f.finish()
    self = v
  }
}

extension QuestionsControlAnswer: WireDecodable {
  /// One value, or a list of them.
  init(wire: WireValue) throws(WireFault) {
    if case .string(let value) = wire {
      self = .one(value)
    } else {
      self = .many(try [String](wire: wire))
    }
  }
}

extension QuestionsControlResponse: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(question: try f.required("question"), answer: try f.required("answer"))
    try f.finish()
  }
}

/// The looks of a `questions`, each a style of the view that draws it.
enum QuestionsVariant: WireCases {
  case inline
  case list
  case steps

  var style: QuestionsStyle {
    switch self {
    case .inline: .inline
    case .list: .list
    case .steps: .steps
    }
  }
}
