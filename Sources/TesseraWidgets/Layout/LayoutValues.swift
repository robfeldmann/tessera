import TesseraCore
import TesseraLayout

// The layout package declares the spacing scale, since its `Spacer` takes one; a program that
// imports the kinds gets it with them.
@_exported import enum TesseraLayout.Spacing

/// The lines of its body that a folded ``Card`` shows.
public enum CardPreview: Hashable, PropValue, Sendable {
  /// The first ten.
  case auto
  /// The first this many, none when it is negative.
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

/// Where a stack longer than its children puts the length they leave.
public enum Justification: NamedOption {
  /// Between the children, the first at the start and the last at the end.
  case between
  /// Before the children, which stand at the end.
  case end
}

/// How a ``Rule`` marks its place.
public enum RuleKind: NamedOption {
  /// A line across the width, with the label in its middle.
  case line
  /// A quiet row without a line, its time at the trailing edge. With a view at its end it is
  /// framed.
  case note
  /// A tag at the leading edge, joined to it by a short line.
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
package enum ScrollNoun: Hashable, PropValue, Sendable {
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

/// The space between a scroll box's children, which stand in a column.
package enum ScrollSpacing: Hashable, PropValue, Sendable {
  /// A named space.
  case named(Spacing)
  /// A number of rows.
  case rows(Int)

  package static var propKinds: PropKinds { [.cells, .name] }

  package static var names: Set<String> { Spacing.names }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .named(let space): space.descriptionValue
    case .rows(let rows): .cells(rows)
    }
  }

  /// The rows between two children.
  var cells: Int {
    switch self {
    case .named(let space): space.cells(along: .vertical)
    case .rows(let rows): rows
    }
  }
}

/// Which end a scroll box keeps in view while its content grows.
package enum ScrollEdge: NamedOption {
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

extension Spacing: NamedOption {}

/// A split's `axis` prop is the name of its case.
extension Axis: PropValue {
  package static var propKinds: PropKinds { .name }

  package static var names: Swift.Set<String> { ["horizontal", "vertical"] }

  package var descriptionValue: DescriptionValue { .name(String(describing: self)) }
}

/// The least size of a split's panes along the split.
package enum SplitMinimum: Hashable, PropValue, Sendable {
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
