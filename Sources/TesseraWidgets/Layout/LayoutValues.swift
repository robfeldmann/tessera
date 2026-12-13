import TesseraCore
import TesseraLayout

/// The lines a collapsed card shows.
@_spi(Kinds) public enum CardPreview: Hashable, PropValue, Sendable {
  /// The surface's own count.
  case auto
  /// The first this many lines.
  case lines(Int)

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["auto"] }

  package static var fields: Set<String> { ["lines"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .auto: .name("auto")
    case .lines(let count): .record(["lines": .cells(count)])
    }
  }
}

/// How a card draws.
@_spi(Kinds) public enum CardVariant: NamedOption {
  /// Without a ring, a fill, or rounding: a plain head over an indented body.
  case bare
}

/// How an empty state draws.
@_spi(Kinds) public enum EmptyVariant: NamedOption {
  /// Centered in the space it is given.
  case center
  /// A drop zone.
  case drop
  /// One row in the flow of its parent.
  case inline
}

/// How a row or a column spreads its children along its main axis.
@_spi(Kinds) public enum Justification: NamedOption {
  /// The free space between the children.
  case between
  /// The children at the end.
  case end
}

/// How a rule draws.
@_spi(Kinds) public enum RuleVariant: NamedOption {
  /// A hairline across.
  case line
  /// A note row.
  case note
  /// A pinned marker in a transcript.
  case pin
}

/// When a scroll box's bar shows.
@_spi(Kinds) public enum ScrollBar: NamedOption {
  /// Always, while there is something to scroll.
  case always
  /// While scrolling and while the pointer is in.
  case auto
}

/// What a scroll box's counts are called, as in "4 more lines".
@_spi(Kinds) public enum ScrollNoun: Hashable, PropValue, Sendable {
  /// A noun with its own plural.
  case irregular(singular: String, plural: String)
  /// A noun made plural with an `s`.
  case regular(String)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["irregular", "regular"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .irregular(let singular, let plural):
      .record([
        "irregular": .record(["singular": .string(singular), "plural": .string(plural)])
      ])
    case .regular(let singular):
      .record(["regular": .string(singular)])
    }
  }
}

/// Which end a scroll box keeps in view while its content grows.
@_spi(Kinds) public enum ScrollStick: NamedOption {
  /// The end.
  case end
}

/// How a scroll box draws.
@_spi(Kinds) public enum ScrollVariant: NamedOption {
  /// A thin overlay bar.
  case bar
  /// The bar, with the edges fading where content continues.
  case fade
}

/// The space between a row's, a column's, or a scroll box's children, or a spacer's size.
@_spi(Kinds) public enum Spacing: NamedOption {
  /// Large.
  case lg
  /// Medium.
  case md
  /// None.
  case none
  /// Small.
  case sm
  /// Extra small.
  case xs
}

extension Spacing {
  /// The cells this named space is along `axis`, the gap `Row` and `Col` put between
  /// their children.
  ///
  /// A row of cells is about twice as tall as a column is wide, and a blank row is a heavy
  /// separator, so a space takes fewer rows than columns:
  ///
  /// |Name|Columns|Rows|
  /// |---|---|---|
  /// |`none`|0|0|
  /// |`xs`|1|0|
  /// |`sm`|2|1|
  /// |`md`|3|1|
  /// |`lg`|4|2|
  ///
  /// Along a row the five sizes are five distinct gaps, which a conversion from the
  /// reference's pixels (0, 2, 6, 10 and 16 over a cell 8 wide) would not give: it would
  /// round `xs` to nothing. Along a column `none` and `xs` leave no blank row, so lines
  /// that belong together stay together; `sm` and `md` leave one; and `lg` leaves two.
  package func cells(along axis: Axis) -> Int {
    let columns =
      switch self {
      case .none: 0
      case .xs: 1
      case .sm: 2
      case .md: 3
      case .lg: 4
      }
    switch axis {
    case .horizontal: return columns
    case .vertical: return columns / 2
    }
  }

  /// The rows this named space leaves between a column's children under `looks`: the
  /// table above, with `xs` one row when the look rounds it up.
  func columnGapRows(given looks: KindLooks) -> Int {
    guard self == .xs, looks.colXs == .oneRow else {
      return cells(along: .vertical)
    }
    return 1
  }

  /// The rows a spacer of this size takes under `looks`: the table above, or one row for
  /// `sm`, two for `md` and three for `lg` when the look tells the sizes apart.
  func spacerRows(given looks: KindLooks) -> Int {
    guard looks.spacerSizes == .stepped else {
      return cells(along: .vertical)
    }
    switch self {
    case .none, .xs: return 0
    case .sm: return 1
    case .md: return 2
    case .lg: return 3
    }
  }
}

/// The direction a split lays its panes out in.
@_spi(Kinds) public enum SplitDir: NamedOption {
  /// Stacked, with handles moving up and down.
  case col
  /// Side by side, with handles moving left and right.
  case row
}

/// The least size of a split's panes along the split.
@_spi(Kinds) public enum SplitMinimum: Hashable, PropValue, Sendable {
  /// Each pane's least size in child order, `nil` for none.
  case each([Extent?])
  /// One least size for every pane.
  case every(Extent)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["each", "every"] }

  /// The list of `each` holds the name `none`, `Optional`'s case, for a pane with no least
  /// size.
  package var descriptionValue: DescriptionValue {
    switch self {
    case .each(let extents):
      .record(["each": .list(extents.map { $0?.descriptionValue ?? .name("none") })])
    case .every(let extent):
      .record(["every": extent.descriptionValue])
    }
  }
}

/// How a split draws.
@_spi(Kinds) public enum SplitVariant: NamedOption {
  /// Every pane its own card, with a dotted grip in the gap.
  case gutter
  /// One framed box with hairline dividers.
  case hairline
  /// Every pane its own card, with the gap as the handle.
  case tiles
}
