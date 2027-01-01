import TesseraCore

/// A least or a greatest size for a view's `frame`: a count of cells, or a share of its parent.
public enum Extent: Hashable, PropValue, Sendable {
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

/// The length a view starts from along its row or column, before space is shared out.
public enum Basis: Hashable, PropValue, Sendable {
  /// The view's own length, which it keeps when the row or column lacks space.
  case content
  /// This fraction of the row's or column's length, between 0 and 1.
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
