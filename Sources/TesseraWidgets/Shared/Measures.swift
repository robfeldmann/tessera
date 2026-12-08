import TesseraCore

/// A size bound, such as a minimum width or a height.
@_spi(Kinds) public enum Extent: Hashable, PropValue, Sendable {
  /// This many columns.
  case characters(Int)
  /// This fraction of the parent, between 0 and 1.
  case fraction(Double)
  /// This many rows.
  case lines(Int)

  package static var propKinds: PropKinds { .extent }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .characters(let count), .lines(let count): .cells(count)
    case .fraction(let fraction): .number(fraction)
    }
  }
}

/// The size a node starts from in its parent's main axis before space is shared out.
@_spi(Kinds) public enum Basis: Hashable, PropValue, Sendable {
  /// The node's own size, without shrinking.
  case content
  /// This fraction of the parent, between 0 and 1.
  case fraction(Double)

  package static var propKinds: PropKinds { [.name, .number] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .content: .name("content")
    case .fraction(let fraction): .number(fraction)
    }
  }
}
