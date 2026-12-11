import TesseraCore

/// A size bound, such as a minimum width or a height.
///
/// A bound describes as a record of one field, its case's name: `characters` and `lines`
/// hold a count of cells, `fraction` a number.
@_spi(Kinds) public enum Extent: Hashable, PropValue, Sendable {
  /// This many columns.
  case characters(Int)
  /// This fraction of the parent, between 0 and 1.
  case fraction(Double)
  /// This many lines of text.
  case lines(Int)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["characters", "fraction", "lines"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .characters(let count): .record(["characters": .cells(count)])
    case .fraction(let fraction): .record(["fraction": .number(fraction)])
    case .lines(let count): .record(["lines": .cells(count)])
    }
  }
}

/// The size a node starts from in its parent's main axis before space is shared out.
@_spi(Kinds) public enum Basis: Hashable, PropValue, Sendable {
  /// The node's own size, without shrinking.
  case content
  /// This fraction of the parent, between 0 and 1.
  case fraction(Double)

  package static var propKinds: PropKinds { [.name, .record] }

  package static var names: Set<String> { ["content"] }

  package static var fields: Set<String> { ["fraction"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .content: .name("content")
    case .fraction(let fraction): .record(["fraction": .number(fraction)])
    }
  }
}
