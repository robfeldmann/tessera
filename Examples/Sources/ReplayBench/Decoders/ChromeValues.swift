import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

extension OverlayAnchor: WireDecodable {
  /// `"top"`, `"center"`, `"bottom"`, `{caret: id}`, or `{node: id, side}`.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string("top"): self = .top
    case .string("center"): self = .center
    case .string("bottom"): self = .bottom
    case .object:
      var f = try Fields(wire)
      if f.has("caret") {
        self = .caret(try f.required("caret"))
      } else {
        self = .node(try f.required("node"), side: try f.optional("side"))
      }
      try f.finish()
    default:
      throw .expected("an anchor", got: wire)
    }
  }
}

extension OverlaySide: WireDecodable {
  /// `"left"`, `"right"`, or `"bottom"`.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string("left"): self = .leading
    case .string("right"): self = .trailing
    case .string("bottom"): self = .bottom
    default: throw .expected("a side", got: wire)
    }
  }
}

/// The looks of an `overlay`, each a style of the view that draws it.
enum OverlayVariant: WireCases {
  case edge
  case inset

  var style: OverlayStyle {
    switch self {
    case .edge: .edge
    case .inset: .inset
    }
  }
}

extension OverlaySize: WireDecodable {
  /// `"sm"`, `"md"`, `"lg"`, `"full"`, or a fraction.
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .string("sm"): self = .sm
    case .string("md"): self = .md
    case .string("lg"): self = .lg
    case .string("full"): self = .full
    case .integer, .number: self = .fraction(try Double(wire: wire))
    default: throw .expected("a size", got: wire)
    }
  }
}
