import Tessera
@_spi(Kinds) import TesseraWidgets

extension ChartLast: WireDecodable {
  /// `true` or `false` to show the value or not, or the text beside the last point.
  init(wire: WireValue) throws(WireFault) {
    if case .bool(let show) = wire {
      self = .show(show)
    } else {
      self = .text(try Spans(wire: wire))
    }
  }
}

extension MeterMark: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self(at: try f.required("at"))
    try f.set(&v, "tone", \.tone)
    try f.set(&v, "title", \.title)
    try f.set(&v, "icon", \.icon)
    try f.finish()
    self = v
  }
}

extension ShimmerPalette: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    var v = Self()
    try f.set(&v, "low", \.low)
    try f.set(&v, "mid", \.mid)
    try f.set(&v, "high", \.high)
    try f.finish()
    self = v
  }
}

extension ChartMark: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      try f.required("value"), tone: try f.optional("tone"),
      title: try f.optional("title"))
    try f.finish()
  }
}

extension ChartTips: WireDecodable {
  /// One list of lines for each point, a `null` line left out.
  init(wire: WireValue) throws(WireFault) {
    self.init(try [[String?]](wire: wire))
  }
}

extension ChartCol: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(at: try f.required("at"), label: try f.required("label"))
    try f.finish()
  }
}

extension ChartBar: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      try f.required("value"), label: try f.optional("label"),
      title: try f.optional("title"),
      tone: try f.optional("tone"))
    try f.finish()
  }
}

extension ChartValue: WireDecodable {
  /// A number, `null` for a gap, or `{value, label, title}`.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .null, .integer, .number:
      self.init(try Double?(wire: wire))
    default:
      var f = try Fields(wire)
      self.init(
        try f.optional("value"), label: try f.optional("label"),
        title: try f.optional("title"))
      try f.finish()
    }
  }
}

extension ChartSeries: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      try f.optional("label"), token: try f.optional("token"),
      values: try f.required("values"))
    try f.finish()
  }
}

extension ChartSegment: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    var f = try Fields(wire)
    self.init(
      try f.required("value"), label: try f.optional("label"),
      token: try f.optional("token"),
      title: try f.optional("title"))
    try f.finish()
  }
}

/// The look of a `skeleton`, a style of the view that draws it.
enum SkeletonVariant: WireCases {
  case pulse
  case shimmer
  case wire
}

/// The look of a `meter`, a style of the view that draws it.
enum MeterVariant: WireCases {
  case bar
  case blocks
  case ring
}

/// The look of a `spinner`, a style of the view that draws it.
enum SpinnerVariant: WireCases {
  case braille
  case dots
  case orbit
  case starburst
}

/// The look of a `shimmer`, a style of the view that draws it.
enum ShimmerVariant: WireCases {
  case classic
  case kitt
}
