import Tessera
@_spi(Kinds) import TesseraWidgets

// The library's package compiles the catalogue's sources as a module of another name.
#if canImport(KindCatalogueStates)
  import KindCatalogueStates
#else
  import KindCatalogue
#endif

/// Parts of a wire value the kind layer's type has no place for, noted while a value is read.
///
/// A value's reader that meets a part its type cannot hold, a span's effect for one, notes
/// it here instead of dropping it; the reader of the prop that held the value reports every
/// note as a finding.
@MainActor
enum WireLoss {
  /// The notes of the value being read, in the order they were made.
  private(set) static var notes: [String] = []

  /// Records that the value being read has `part`, which its type has no place for.
  static func note(_ part: String) {
    notes.append(part)
  }

  /// The notes made since the last drain, and an empty list after.
  static func drain() -> [String] {
    defer { notes = [] }
    return notes
  }
}

extension WireValue {
  /// This value as the widgets module's JSON value.
  var widgetsJSON: TesseraWidgets.JSONValue {
    switch self {
    case .array(let elements): .array(elements.map(\.widgetsJSON))
    case .bool(let flag): .bool(flag)
    case .integer(let number): .integer(number)
    case .null: .null
    case .number(let number): .number(number)
    case .object(let fields): .object(fields.mapValues(\.widgetsJSON))
    case .string(let text): .string(text)
    }
  }
}

extension TesseraWidgets.JSONValue: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    self = wire.widgetsJSON
  }
}

extension Spans: WireDecodable {
  /// A plain string, or a list of runs, each a string or `{t, s, fx, href, cite}`.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string(let text):
      self.init([TextSpan(text)])
    case .array(let runs):
      var spans: [TextSpan] = []
      for (index, run) in runs.enumerated() {
        do {
          spans.append(try Self.run(wire: run))
        } catch {
          throw WireFault("run \(index): \(error.detail)")
        }
      }
      self.init(spans)
    default:
      throw .expected("a string or a list of runs", got: wire)
    }
  }

  /// One run, in the nearest terminal style of its tokens: `strong` bold, `em` italic,
  /// `muted` and `dim` dim, and any other token plain, with its `href` as the run's
  /// hyperlink. An effect and a citation have no place in a terminal run, and nor has a
  /// link no terminal can be sent; each is noted as lost.
  @MainActor
  private static func run(wire: WireValue) throws(WireFault) -> TextSpan {
    if case .string(let text) = wire {
      return TextSpan(text)
    }
    var fields = try Fields(wire)
    let text: String = try fields.required("t")
    let tokens: String? = try fields.optional("s")
    let link: String? = try fields.optional("href")
    if fields.has("fx") { WireLoss.note("a span effect `fx`") }
    if fields.has("cite") { WireLoss.note("a span citation `cite`") }
    _ = try fields.optional("fx", WireValue.self)
    _ = try fields.optional("cite", WireValue.self)
    try fields.finish()
    var attributes: TextAttributes = []
    for token in (tokens ?? "").split(separator: " ") {
      switch token {
      case "strong": attributes.insert(.bold)
      case "em": attributes.insert(.italic)
      case "muted", "dim": attributes.insert(.dim)
      default: break
      }
    }
    var style = Style(attributes: attributes)
    if let link {
      style.hyperlink = try? Hyperlink(uri: link)
      if style.hyperlink == nil { WireLoss.note("a span link no terminal can open") }
    }
    return TextSpan(text, style: style)
  }
}

extension WireValue: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    self = wire
  }
}

extension SpanToken: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    self.init(wireName: try String(wire: wire))
  }

  /// The token whose wire name is `wireName`, a name of a host's theme among them.
  init(wireName: String) {
    self =
      switch wireName {
      case "del": .deleted
      case "em": .emphasis
      case "ins": .inserted
      case "mono": .monospaced
      case "num": .number
      default: .host(wireName)
      }
  }
}

extension ActionName: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    self.init(try String(wire: wire))
  }
}

extension Extent: WireDecodable {
  /// `"<n>ch"`, `"<n>lines"`, or a fraction as a number.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .integer(let number):
      self = .fraction(Double(number))
    case .number(let number):
      self = .fraction(number)
    case .string(let text):
      if text.hasSuffix("ch"), let count = Int(text.dropLast(2)) {
        self = .characters(count)
      } else if text.hasSuffix("lines"), let count = Int(text.dropLast(5)) {
        self = .lines(count)
      } else {
        throw WireFault("expected `<n>ch` or `<n>lines`, got \"\(text)\"")
      }
    default:
      throw .expected("an extent", got: wire)
    }
  }
}

extension Basis: WireDecodable {
  /// `"content"`, or a fraction as a number.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string("content"): self = .content
    case .integer(let number): self = .fraction(Double(number))
    case .number(let number): self = .fraction(number)
    default: throw .expected("`content` or a fraction", got: wire)
    }
  }
}

extension Chip: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var fields = try Fields(wire)
    self.init(
      try fields.required("text"), tone: try fields.optional("tone"),
      help: try fields.optional("title"))
    try fields.finish()
  }
}

extension IconAct: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var fields = try Fields(wire)
    self.init(
      try fields.required("act"), icon: fields.icon(),
      help: try fields.optional("title"))
    try fields.finish()
  }
}

extension GaugePart: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var fields = try Fields(wire)
    self.init(
      try fields.required("value"), token: try fields.optional("token"),
      label: try fields.optional("label"),
      hatch: try fields.optional("hatch") ?? false)
    try fields.finish()
  }
}

extension Thresholds: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var fields = try Fields(wire)
    self.init(warn: try fields.optional("warn"), bad: try fields.optional("bad"))
    try fields.finish()
  }
}

extension Disabling: WireDecodable {
  /// `true`, or the reason as a string.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .bool(true): self = .yes
    case .string(let reason): self = .reason(reason)
    default: throw .expected("`true` or a reason", got: wire)
    }
  }
}

extension Dictionary: WireDecodable where Key == String, Value: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    guard case .object(let fields) = wire else { throw .expected("a record", got: wire) }
    var decoded: [String: Value] = [:]
    for (name, field) in fields {
      do {
        decoded[name] = try Value(wire: field)
      } catch {
        throw WireFault("field `\(name)`: \(error.detail)")
      }
    }
    self = decoded
  }
}
