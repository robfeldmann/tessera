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

/// The look a card is sent as.
package enum CardVariant: NamedOption {
  /// No frame, background or rounded corners; only the heading, and the body set in from it.
  case bare
}

/// The look an empty state is sent as.
package enum EmptyVariant: NamedOption {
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

/// What a rule's row is.
@_spi(Kinds) public enum RuleKind: NamedOption {
  /// A hairline across.
  case line
  /// A note row.
  case note
  /// A pinned marker in a transcript.
  case pin
}

/// When a scroll box's bar shows.
package enum ScrollBar: NamedOption {
  /// Stays in place as long as the content is larger than the view.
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

  /// What `count` of the things are called, `nil` for a noun of no letters.
  func name(of count: Int) -> String? {
    let name =
      switch self {
      case .irregular(let singular, let plural): count == 1 ? singular : plural
      case .regular(let singular):
        count == 1 || singular.isEmpty ? singular : singular + "s"
      }
    return name.isEmpty ? nil : name
  }
}

/// Which end a scroll box keeps in view while its content grows.
@_spi(Kinds) public enum ScrollStick: NamedOption {
  /// The end.
  case end
}

/// The look a scroll box is sent as.
package enum ScrollVariant: NamedOption {
  /// A thin overlay bar.
  case bar
  /// A bar, and a fade along any side past which there is more.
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
  /// The cells this named space is along `axis`, the gap `HStack` and `VStack` put
  /// between their children.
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
}

/// A split's `axis` prop is the name of its case.
extension Axis: PropValue {
  package static var propKinds: PropKinds { .name }

  package static var names: Swift.Set<String> { ["horizontal", "vertical"] }

  package var descriptionValue: DescriptionValue { .name(String(describing: self)) }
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

/// The look a split is sent as.
package enum SplitVariant: NamedOption {
  /// The panes are framed one by one, and a handle of dots sits in the space between them.
  case gutter
  /// One framed box with hairline dividers.
  case hairline
  /// Each pane is framed by itself, and one drags the space between them.
  case tiles
}

extension Justification {
  /// The justification as the stacks' layout takes it.
  var shared: StackJustification {
    switch self {
    case .between: .between
    case .end: .end
    }
  }
}

extension Basis {
  /// The basis as the stacks' layout takes it.
  var shared: StackShare.Basis {
    switch self {
    case .content: .content
    case .fraction(let fraction): .fraction(fraction)
    }
  }
}
