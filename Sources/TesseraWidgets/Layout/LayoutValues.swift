import TesseraCore

/// The lines a collapsed card shows.
package enum CardPreview: Hashable, PropValue, Sendable {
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
package struct CardVariant: NamedOption {
  /// Without a ring, a fill, or rounding: a plain head over an indented body.
  package static let bare = Self(rawValue: "bare")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// How an empty state draws.
package struct EmptyVariant: NamedOption {
  /// Centered in the space it is given.
  package static let center = Self(rawValue: "center")
  /// A drop zone.
  package static let drop = Self(rawValue: "drop")
  /// One row in the flow of its parent.
  package static let inline = Self(rawValue: "inline")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// How a row or a column spreads its children along its main axis.
package struct Justification: NamedOption {
  /// The free space between the children.
  package static let between = Self(rawValue: "between")
  /// The children at the end.
  package static let end = Self(rawValue: "end")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// How a rule draws.
package struct RuleVariant: NamedOption {
  /// A hairline across.
  package static let line = Self(rawValue: "line")
  /// A note row.
  package static let note = Self(rawValue: "note")
  /// A pinned marker in a transcript.
  package static let pin = Self(rawValue: "pin")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// When a scroll box's bar shows.
package struct ScrollBar: NamedOption {
  /// Always, while there is something to scroll.
  package static let always = Self(rawValue: "always")
  /// While scrolling and while the pointer is in.
  package static let auto = Self(rawValue: "auto")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// What a scroll box's counts are called, as in "4 more lines".
package enum ScrollNoun: Hashable, PropValue, Sendable {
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
package struct ScrollStick: NamedOption {
  /// The end.
  package static let end = Self(rawValue: "end")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// How a scroll box draws.
package struct ScrollVariant: NamedOption {
  /// A thin overlay bar.
  package static let bar = Self(rawValue: "bar")
  /// The bar, with the edges fading where content continues.
  package static let fade = Self(rawValue: "fade")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// The space between a row's, a column's, or a scroll box's children, or a spacer's size.
package struct Spacing: NamedOption {
  /// Large.
  package static let lg = Self(rawValue: "lg")
  /// Medium.
  package static let md = Self(rawValue: "md")
  /// None.
  package static let none = Self(rawValue: "none")
  /// Small.
  package static let sm = Self(rawValue: "sm")
  /// Extra small.
  package static let xs = Self(rawValue: "xs")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// The direction a split lays its panes out in.
package struct SplitDir: NamedOption {
  /// Stacked, with handles moving up and down.
  package static let col = Self(rawValue: "col")
  /// Side by side, with handles moving left and right.
  package static let row = Self(rawValue: "row")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}

/// The least size of a split's panes along the split.
package enum SplitMinimum: Hashable, PropValue, Sendable {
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
package struct SplitVariant: NamedOption {
  /// Every pane its own card, with a dotted grip in the gap.
  package static let gutter = Self(rawValue: "gutter")
  /// One framed box with hairline dividers.
  package static let hairline = Self(rawValue: "hairline")
  /// Every pane its own card, with the gap as the handle.
  package static let tiles = Self(rawValue: "tiles")

  package let rawValue: String

  package init(rawValue: String) {
    self.rawValue = rawValue
  }
}
