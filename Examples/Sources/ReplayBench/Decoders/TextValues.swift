import Tessera
@_spi(Kinds) import TesseraWidgets

extension CodeMark: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(line: try f.required("line"))
    try f.set(&v, "tone", \.tone)
    try f.set(&v, "wash", \.heat)
    if let heat: Double = try f.optional("heat") {
      v.heat = [heat]
    }
    if let pairs: [[Int]] = try f.optional("ranges") {
      v.ranges = try pairs.map { pair throws(WireFault) in
        guard pair.count == 2, pair[0] <= pair[1] else {
          throw WireFault("a range is `[from, to]`")
        }
        return pair[0]..<pair[1]
      }
    }
    try f.finish()
    self = v
  }
}

extension DocumentFormat: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch try String(wire: wire) {
    case "markdown": self = .markdown
    case "plainText": self = .plainText
    default: throw WireFault("a format is `markdown` or `plainText`")
    }
  }
}

extension DocumentHeadingJump: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(heading: try f.required("heading"), n: try f.required("n"))
    try f.finish()
  }
}

extension DocumentComment: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      id: try f.required("id"), quote: try f.required("quote"), at: try f.optional("at"),
      note: try f.required("note"))
    try f.finish()
  }
}

extension DiffHunk: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(lines: try f.required("lines"))
    try f.set(&v, "oldStart", \.oldStart)
    try f.set(&v, "newStart", \.newStart)
    try f.finish()
    self = v
  }
}

extension TextPreview: WireDecodable {
  /// `{lines: n, open?}`.
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(lines: try f.required("lines"))
    try f.set(&v, "open", \.open)
    try f.finish()
    self = v
  }
}

/// A fold's `hovercard` has no place in a `CodeFold`, and is noted as lost.
extension CodeFold: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    let (from, to): (Int, Int) = (try f.required("from"), try f.required("to"))
    guard from <= to else {
      throw WireFault("a fold's `from` is not after its `to`")
    }
    var v = Self(from...to, label: try f.optional("label"), tone: try f.optional("tone"))
    try f.set(&v, "note", \.note)
    try f.set(&v, "open", \.isOpen)
    if f.has("hovercard") { WireLoss.note("a fold's `hovercard`") }
    _ = try f.optional("hovercard", WireValue.self)
    try f.finish()
    self = v
  }
}
