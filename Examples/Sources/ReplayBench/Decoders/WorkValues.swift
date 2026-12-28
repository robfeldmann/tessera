import Tessera
@_spi(Kinds) import TesseraWidgets

/// The look of a `stacktrace`, a style of the view that draws it.
enum StacktraceVariant: WireCases {
  case frames
  case mono
  case split
}

extension ChecklistPhase: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("id"), items: try f.required("items"))
    try f.set(&v, "title", \.title)
    try f.set(&v, "collapsed", \.collapsed)
    try f.finish()
    self = v
  }
}

extension ChecklistItem: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("text") as Spans, id: try f.required("id"))
    try f.set(&v, "status", \.status)
    try f.set(&v, "note", \.note)
    try f.finish()
    self = v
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

extension QuestionChoice: WireDecodable {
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

extension QuestionOther: WireDecodable {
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

extension Question: WireDecodable {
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

extension StackCode: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      start: try f.optional("start"), lines: try f.required("lines"),
      line: try f.optional("line"))
    try f.finish()
  }
}

extension StackFrame: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self()
    try f.set(&v, "fn", \.fn)
    try f.set(&v, "file", \.file)
    try f.set(&v, "line", \.line)
    try f.set(&v, "col", \.col)
    try f.set(&v, "app", \.app)
    try f.set(&v, "code", \.code)
    try f.finish()
    self = v
  }
}

extension QuestionAnswer: WireDecodable {
  /// One value, or a list of them.
  init(wire: WireValue) throws(WireFault) {
    if case .string(let value) = wire {
      self = .one(value)
    } else {
      self = .many(try [String](wire: wire))
    }
  }
}

extension QuestionResponse: WireDecodable {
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
