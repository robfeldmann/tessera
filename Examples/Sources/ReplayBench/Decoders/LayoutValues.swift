import Tessera
import TesseraWidgets

extension CardPreview: WireDecodable {
  /// `"auto"`, or `{lines: n}`.
  init(wire: WireValue) throws(WireFault) {
    if case .string("auto") = wire {
      self = .auto
      return
    }
    var f = try Fields(wire)
    self = .lines(try f.required("lines"))
    try f.finish()
  }
}

/// The look of a `card`, a style of the view that draws it.
enum CardVariant: WireCases {
  case bare
}

/// What an empty state's `variant` may say: a style, or `drop`, which is a drop zone.
enum EmptyVariant: WireCases {
  case center
  case drop
  case inline
}

/// The look of a `scroll`, a style of the view that draws it.
enum ScrollVariant: WireCases {
  case bar
  case fade
}

/// When a `scroll`'s bar shows, as `scrollIndicators(_:)` asks for it.
enum ScrollBarName: WireCases {
  case always
  case auto
}

/// The end a `scroll` may be kept at.
enum ScrollStick: WireCases {
  case end
}

/// The look of a `split`, a style of the view that draws it.
enum SplitVariant: WireCases {
  case gutter
  case hairline
  case tiles
}

/// What a `scroll` calls its children where it counts them.
enum ScrollNounName: WireDecodable {
  case irregular(singular: String, plural: String)
  case regular(String)

  /// The singular, or `[singular, plural]`.
  init(wire: WireValue) throws(WireFault) {
    if case .string(let singular) = wire {
      self = .regular(singular)
      return
    }
    let words = try [String](wire: wire)
    guard words.count == 2 else {
      throw .expected("a noun or `[singular, plural]`", got: wire)
    }
    self = .irregular(singular: words[0], plural: words[1])
  }
}

/// The least sizes of a `split`'s panes.
enum SplitMinimumName: WireDecodable {
  case each([Extent?])
  case every(Extent)

  /// One extent for every pane, or a list with one for each pane, `null` for none.
  init(wire: WireValue) throws(WireFault) {
    if case .array = wire {
      self = .each(try [Extent?](wire: wire))
    } else {
      self = .every(try Extent(wire: wire))
    }
  }
}
