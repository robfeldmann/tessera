import Tessera
@_spi(Kinds) import TesseraWidgets

extension KeyValueItem: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      try f.required("k") as Spans, try f.required("v") as Spans,
      icon: f.icon(), tone: try f.optional("tone"))
    try f.finish()
  }
}

extension StatsItem: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      try f.required("label") as Spans, value: try f.required("value") as Spans,
      sub: try f.optional("sub") as Spans?, tone: try f.optional("tone"))
    // A tooltip, which cells never draw and a tile does not have.
    _ = try f.optional("title") as String?
    try f.finish()
  }
}

extension TableControlColumn: WireDecodable {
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

extension TableControlSort: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(try f.required("col"), try f.optional("dir") ?? .ascending)
    try f.finish()
  }
}

extension TableControlButton: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    let variant: ButtonVariant? = try f.optional("variant")
    var v = Self(role: variant?.role, style: variant?.style)
    try f.set(&v, "text", \.text)
    try f.set(&v, "act", \.action)
    v.icon = f.icon()
    try f.set(&v, "keys", \.keys)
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
        icon: f.icon(), tone: try f.optional("tone"),
        help: try f.optional("title"))
    }
    try f.finish()
  }
}

extension TableControlRow: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    let id: String = try f.required("id")
    let cells: [String: TableCell] = try f.optional("cells") ?? [:]
    var v = Self(
      id, cellPairs: cells.map { ($0.key, $0.value) },
      help: try f.optional("title"),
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
    let icon = f.icon()
    let tone: Tone? = try f.optional("tone")
    let children: [TreeNode] = try f.optional("children") ?? []
    var v =
      children.isEmpty
      ? Self(label, id: id, icon: icon, tone: tone)
      : Self(label, id: id, icon: icon, tone: tone, children: children)
    if let open: Bool = try f.optional("open") {
      v = v.open(open)
    }
    try f.finish()
    self = v
  }
}

/// The looks of an avatar, which the view takes as the argument `square(_:)`.
enum AvatarVariant: WireCases {
  case circle
  case square
}

/// How an `attachment`'s upload stands, by the names it is sent with.
enum AttachmentPhaseName: WireCases {
  case done
  case error
  case idle
  case processing
  case uploading

  func state(share: Double?, reason: String?) -> AttachmentState {
    switch self {
    case .done: .done
    case .error: .failed(reason)
    case .idle: .idle
    case .processing: .processing(share)
    case .uploading: .uploading(share)
    }
  }
}

/// The looks of an `attachment`, each a style of the view that draws it.
enum AttachmentVariant: WireCases {
  case chip
  case pill
  case tile

  var style: AttachmentStyle {
    switch self {
    case .chip: .chip
    case .pill: .pill
    case .tile: .tile
    }
  }
}

/// The looks of a `carousel`, each a style of the view that draws it.
enum CarouselVariant: WireCases {
  case arrows
  case peek
  case strip

  var style: CarouselStyle {
    switch self {
    case .arrows: .arrows
    case .peek: .peek
    case .strip: .strip
    }
  }
}

/// The layouts of a `kv`, each a style of the view that draws it.
enum KeyValueViewVariant: WireCases {
  case grid
  case inline

  var style: KeyValueViewStyle {
    switch self {
    case .grid: .grid
    case .inline: .inline
    }
  }
}

/// The looks of a `table`, each a style of the view that draws it.
enum TableVariant: WireCases {
  case bar
  case check

  var style: TableStyle {
    switch self {
    case .bar: .bar
    case .check: .check
    }
  }
}

extension AvatarsItem: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self()
    try f.set(&v, "text", \.text)
    try f.set(&v, "seed", \.seed)
    v.icon = f.icon()
    try f.set(&v, "blob", \.blob)
    v.isSquare = try f.optional("variant", AvatarVariant.self) == .square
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
