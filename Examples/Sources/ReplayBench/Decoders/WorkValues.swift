import Tessera
@_spi(Kinds) import TesseraWidgets

extension AgentStats: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self()
    try f.set(&v, "tools", \.tools)
    try f.set(&v, "requests", \.requests)
    try f.set(&v, "done", \.done)
    try f.set(&v, "context", \.context)
    try f.set(&v, "contextLabel", \.contextLabel)
    try f.set(&v, "tokens", \.tokens)
    try f.set(&v, "cost", \.cost)
    try f.set(&v, "age", \.age)
    try f.set(&v, "took", \.took)
    try f.finish()
    self = v
  }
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

extension PrefsPage: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("id"))
    try f.set(&v, "label", \.label)
    try f.set(&v, "group", \.group)
    try f.set(&v, "icon", \.icon)
    try f.set(&v, "disabled", \.disabled)
    try f.set(&v, "changed", \.changed)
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

extension SuggestionsItem: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("text"))
    try f.set(&v, "id", \.id)
    try f.set(&v, "detail", \.detail)
    try f.set(&v, "icon", \.icon)
    try f.set(&v, "keys", \.keys)
    try f.finish()
    self = v
  }
}

extension ToolPreview: WireDecodable {
  /// `"children"`, `{lines: n}` or `{tail: n}`.
  init(wire: WireValue) throws(WireFault) {
    if case .string("children") = wire {
      self = .children
      return
    }
    var f = try Fields(wire)
    if let count: Int = try f.optional("tail") {
      self = .tail(count)
    } else {
      self = .lines(try f.required("lines"))
    }
    try f.finish()
  }
}

extension TraceSource: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self()
    try f.set(&v, "title", \.title)
    try f.set(&v, "href", \.href)
    try f.set(&v, "site", \.site)
    try f.finish()
    self = v
  }
}

extension TraceLine: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self()
    try f.set(&v, "id", \.id)
    try f.set(&v, "icon", \.icon)
    try f.set(&v, "title", \.title)
    try f.set(&v, "target", \.target)
    try f.set(&v, "detail", \.detail)
    try f.set(&v, "status", \.status)
    try f.set(&v, "age", \.age)
    try f.set(&v, "took", \.took)
    try f.set(&v, "open", \.open)
    try f.set(&v, "sources", \.sources)
    try f.finish()
    self = v
  }
}

extension AgentTool: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("name"))
    try f.set(&v, "intent", \.intent)
    try f.set(&v, "age", \.age)
    try f.finish()
    self = v
  }
}

extension ToolButton: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("id"))
    try f.set(&v, "label", \.label)
    try f.set(&v, "keys", \.keys)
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

extension PrefsOption: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      try f.required("value"), label: try f.optional("label"),
      detail: try f.optional("detail"))
    try f.finish()
  }
}

extension PrefsControl: WireDecodable {
  /// `{k, …}`: `k` names the control (`switch`, `choice`, `number`, `text`, `keys`,
  /// `multi`, `action`), and the rest are its fields, with `mono`, `secret` and `ordered`
  /// for any of them.
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    let kind: String = try f.required("k")
    var control: Self
    switch kind {
    case "switch":
      control = .switch(on: try f.required("on"))
    case "choice":
      control = .choice(
        value: try f.required("value"), options: try f.required("options"),
        style: try f.optional("style"))
    case "number":
      var labels: [Double: String] = [:]
      if let named: [String: String] = try f.optional("labels") {
        for (key, label) in named {
          guard let value = Double(key) else {
            throw WireFault("field `labels`: `\(key)` is no number")
          }
          labels[value] = label
        }
      }
      control = .number(
        value: try f.required("value"), min: try f.optional("min"),
        max: try f.optional("max"), step: try f.optional("step"),
        unit: try f.optional("unit"), labels: labels)
    case "text":
      control = .text(
        value: try f.required("value"), placeholder: try f.optional("placeholder"))
    case "keys":
      control = .keys(try f.required("keys"))
    case "multi":
      control = .multi(
        values: try f.required("values"), options: try f.required("options"))
    case "action":
      control = .action(act: try f.optional("act"), label: try f.optional("label"))
    default:
      throw .unknownName(
        kind, among: ["action", "choice", "keys", "multi", "number", "switch", "text"])
    }
    if let mono: Bool = try f.optional("mono") { control = control.mono(mono) }
    if let secret: Bool = try f.optional("secret") { control = control.secret(secret) }
    if let ordered: Bool = try f.optional("ordered") {
      control = control.ordered(ordered)
    }
    try f.finish()
    self = control
  }
}

extension PrefsRow: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(
      try f.required("id"), label: try f.optional("label"),
      control: try f.required("control"))
    try f.set(&v, "hint", \.hint)
    try f.set(&v, "warning", \.warning)
    try f.set(&v, "disabled", \.disabled)
    try f.set(&v, "changed", \.changed)
    try f.set(&v, "defaultLabel", \.defaultLabel)
    try f.finish()
    self = v
  }
}

extension PrefsSection: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      id: try f.optional("id"), title: try f.optional("title"),
      page: try f.optional("page"),
      rows: try f.required("rows"))
    try f.finish()
  }
}

extension AgentRetry: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self()
    try f.set(&v, "attempt", \.attempt)
    try f.set(&v, "max", \.max)
    try f.set(&v, "delay", \.delay)
    try f.set(&v, "age", \.age)
    try f.set(&v, "error", \.error)
    try f.finish()
    self = v
  }
}

extension PrefsEditing: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(row: try f.required("row"))
    try f.set(&v, "option", \.option)
    try f.set(&v, "draft", \.draft)
    try f.set(&v, "cursor", \.cursor)
    try f.finish()
    self = v
  }
}

extension ToolScope: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(try f.required("id"), label: try f.optional("label"))
    try f.finish()
  }
}

extension ToolAsk: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self()
    try f.set(&v, "text", \.text)
    try f.set(&v, "allow", \.allow)
    try f.set(&v, "deny", \.deny)
    if let always: WireValue = try f.optional("always") {
      if case .bool(false) = always {
        v.hidesAlways = true
      } else {
        v.always = try String(wire: always)
      }
    }
    try f.set(&v, "scopes", \.scopes)
    try f.set(&v, "scope", \.scope)
    try f.finish()
    self = v
  }
}
