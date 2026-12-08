import TesseraCore

/// The lines a collapsed card shows.
@_spi(Kinds) public enum CardPreview: Hashable, PropValue, Sendable {
  /// The surface's own count.
  case auto
  /// The first this many lines.
  case lines(Int)

  package static var propKinds: PropKinds { [.name, .record] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .auto: .name("auto")
    case .lines(let count): .record(["lines": .cells(count)])
    }
  }
}

/// How a card draws.
@_spi(Kinds) public struct CardVariant: NamedOption {
  /// Without a ring, a fill, or rounding: a plain head over an indented body.
  public static let bare = Self(rawValue: "bare")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// How an empty state draws.
@_spi(Kinds) public struct EmptyVariant: NamedOption {
  /// Centered in the space it is given.
  public static let center = Self(rawValue: "center")
  /// A drop zone.
  public static let drop = Self(rawValue: "drop")
  /// One row in the flow of its parent.
  public static let inline = Self(rawValue: "inline")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// How a row or a column spreads its children along its main axis.
@_spi(Kinds) public struct Justification: NamedOption {
  /// The free space between the children.
  public static let between = Self(rawValue: "between")
  /// The children at the end.
  public static let end = Self(rawValue: "end")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// How a rule draws.
@_spi(Kinds) public struct RuleVariant: NamedOption {
  /// A hairline across.
  public static let line = Self(rawValue: "line")
  /// A note row.
  public static let note = Self(rawValue: "note")
  /// A pinned marker in a transcript.
  public static let pin = Self(rawValue: "pin")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// When a scroll box's bar shows.
@_spi(Kinds) public struct ScrollBar: NamedOption {
  /// Always, while there is something to scroll.
  public static let always = Self(rawValue: "always")
  /// While scrolling and while the pointer is in.
  public static let auto = Self(rawValue: "auto")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// What a scroll box's counts are called, as in "4 more lines".
@_spi(Kinds) public enum ScrollNoun: Hashable, PropValue, Sendable {
  /// A noun with its own plural.
  case irregular(singular: String, plural: String)
  /// A noun made plural with an `s`.
  case regular(String)

  package static var propKinds: PropKinds { [.record, .string] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .regular(let singular):
      .string(singular)
    case .irregular(let singular, let plural):
      .record(["singular": .string(singular), "plural": .string(plural)])
    }
  }
}

/// Which end a scroll box keeps in view while its content grows.
@_spi(Kinds) public struct ScrollStick: NamedOption {
  /// The end.
  public static let end = Self(rawValue: "end")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// How a scroll box draws.
@_spi(Kinds) public struct ScrollVariant: NamedOption {
  /// A thin overlay bar.
  public static let bar = Self(rawValue: "bar")
  /// The bar, with the edges fading where content continues.
  public static let fade = Self(rawValue: "fade")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// The space between a row's, a column's, or a scroll box's children, or a spacer's size.
@_spi(Kinds) public struct Spacing: NamedOption {
  /// Large.
  public static let lg = Self(rawValue: "lg")
  /// Medium.
  public static let md = Self(rawValue: "md")
  /// None.
  public static let none = Self(rawValue: "none")
  /// Small.
  public static let sm = Self(rawValue: "sm")
  /// Extra small.
  public static let xs = Self(rawValue: "xs")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// The direction a split lays its panes out in.
@_spi(Kinds) public struct SplitDir: NamedOption {
  /// Stacked, with handles moving up and down.
  public static let col = Self(rawValue: "col")
  /// Side by side, with handles moving left and right.
  public static let row = Self(rawValue: "row")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// The least size of a split's panes along the split.
@_spi(Kinds) public enum SplitMinimum: Hashable, PropValue, Sendable {
  /// Each pane's least size in child order, `nil` for none.
  case each([Extent?])
  /// One least size for every pane.
  case every(Extent)

  package static var propKinds: PropKinds { Extent.propKinds.union(.list) }

  /// The list holds `none` for a pane with no least size.
  package var descriptionValue: DescriptionValue {
    switch self {
    case .every(let extent):
      extent.descriptionValue
    case .each(let extents):
      .list(extents.map { $0?.descriptionValue ?? .name("none") })
    }
  }
}

/// How a split draws.
@_spi(Kinds) public struct SplitVariant: NamedOption {
  /// Every pane its own card, with a dotted grip in the gap.
  public static let gutter = Self(rawValue: "gutter")
  /// One framed box with hairline dividers.
  public static let hairline = Self(rawValue: "hairline")
  /// Every pane its own card, with the gap as the handle.
  public static let tiles = Self(rawValue: "tiles")

  public let rawValue: String

  public init(rawValue: String) {
    self.rawValue = rawValue
  }
}
