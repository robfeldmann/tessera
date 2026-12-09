import Tessera
@_spi(Kinds) import TesseraWidgets

extension KVItem: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(try f.required("k") as Spans, try f.required("v") as Spans)
    try f.finish()
  }
}

extension StatsItem: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(
      try f.required("label") as Spans, value: try f.required("value") as Spans)
    try f.set(&v, "sub", \.sub)
    try f.set(&v, "tone", \.tone)
    try f.set(&v, "title", \.help)
    try f.finish()
    self = v
  }
}

extension TableColumn: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(try f.required("id"))
    try f.set(&v, "head", \.head)
    try f.set(&v, "align", \.alignment)
    try f.set(&v, "truncate", \.truncation)
    try f.set(&v, "priority", \.priority)
    try f.set(&v, "grow", \.grow)
    try f.set(&v, "mono", \.monospaced)
    try f.set(&v, "sortable", \.sortable)
    try f.finish()
    self = v
  }
}

extension TableSort: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(try f.required("col"), try f.optional("dir") ?? .ascending)
    try f.finish()
  }
}

extension TableButton: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self()
    try f.set(&v, "text", \.text)
    try f.set(&v, "act", \.act)
    try f.set(&v, "icon", \.icon)
    try f.set(&v, "keys", \.keys)
    try f.set(&v, "variant", \.variant)
    try f.set(&v, "disabled", \.disabled)
    try f.set(&v, "title", \.help)
    try f.finish()
    self = v
  }
}

extension TableCell: WireDecodable {
  /// Spans, `{text, dot, icon, tone, title}`, or one of `{badge}`, `{button}`, `{spark}`
  /// and `{meter}` holding the cell's record.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string, .array:
      self.init(try Spans(wire: wire))
      return
    default:
      break
    }
    var f = try Fields(wire)
    if f.has("badge") {
      var b = try Fields(try f.required("badge"))
      self = .badge(
        try b.required("text"), tone: try b.optional("tone"),
        help: try b.optional("title"))
      try b.finish()
    } else if f.has("button") {
      self = .button(try f.required("button"))
    } else if f.has("spark") {
      var s = try Fields(try f.required("spark"))
      self = .spark(
        try s.required("values"), tone: try s.optional("tone"),
        min: try s.optional("min"),
        max: try s.optional("max"), help: try s.optional("title"))
      try s.finish()
    } else if f.has("meter") {
      var m = try Fields(try f.required("meter"))
      self = .meter(
        try m.optional("value"), parts: try m.optional("parts") ?? [],
        tone: try m.optional("tone"), thresholds: try m.optional("thresholds"),
        help: try m.optional("title"))
      try m.finish()
    } else {
      self = .text(
        try f.required("text") as Spans, dot: try f.optional("dot"),
        icon: try f.optional("icon"), tone: try f.optional("tone"),
        help: try f.optional("title"))
    }
    try f.finish()
  }
}

extension TableRow: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    let id: String = try f.required("id")
    let cells: [String: TableCell] = try f.optional("cells") ?? [:]
    var v = Self(
      id, cells: .pairs(cells), help: try f.optional("title"),
      menu: try f.optional("menu") ?? [])
    if let disabled: Disabling = try f.optional("disabled") {
      switch disabled {
      case .yes: v = v.disabled()
      case .reason(let reason): v = v.disabled(reason: reason)
      }
    }
    try f.finish()
    self = v
  }
}

extension TreeNode: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    let label: Spans = try f.required("label")
    let id: String = try f.required("id")
    let icon: IconName? = try f.optional("icon")
    let children: [TreeNode] = try f.optional("children") ?? []
    var v =
      children.isEmpty
      ? Self(label, id: id, icon: icon)
      : Self(label, id: id, icon: icon, children: children)
    if let open: Bool = try f.optional("open") {
      v = v.open(open)
    }
    try f.finish()
    self = v
  }
}

extension AvatarsItem: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self()
    try f.set(&v, "text", \.text)
    try f.set(&v, "seed", \.seed)
    try f.set(&v, "icon", \.icon)
    try f.set(&v, "blob", \.blob)
    try f.set(&v, "variant", \.variant)
    try f.set(&v, "status", \.status)
    try f.set(&v, "title", \.help)
    try f.finish()
    self = v
  }
}

extension CarouselHeight: WireDecodable {
  /// `"<n>ch"`, `"<n>lines"`, or a number of pixels.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .integer(let pixels):
      self = .pixels(pixels)
    case .string(let text) where text.hasSuffix("ch"):
      guard let count = Int(text.dropLast(2)) else {
        throw .expected("`<n>ch`", got: wire)
      }
      self = .characters(count)
    case .string(let text) where text.hasSuffix("lines"):
      guard let count = Int(text.dropLast(5)) else {
        throw .expected("`<n>lines`", got: wire)
      }
      self = .lines(count)
    default:
      throw .expected("`<n>ch`, `<n>lines` or pixels", got: wire)
    }
  }
}

extension KeyValuePairs {
  /// The pairs of `dictionary`, in key order.
  ///
  /// A `KeyValuePairs` can only be written as a literal, whose length is fixed when it is
  /// compiled, and a recording's rows have as many cells as their table has columns. The
  /// type is one array of pairs, so the same pairs are reinterpreted as one.
  static func pairs(_ dictionary: [Key: Value]) -> Self where Key: Comparable {
    precondition(MemoryLayout<Self>.size == MemoryLayout<[(Key, Value)]>.size)
    let pairs = dictionary.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
    return unsafeBitCast(pairs, to: Self.self)
  }
}
