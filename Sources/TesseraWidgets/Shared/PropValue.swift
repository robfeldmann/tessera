import TesseraCore

/// A value a kind's prop takes, convertible to the value its description holds.
package protocol PropValue {
  /// The value kinds ``descriptionValue`` can be.
  static var propKinds: PropKinds { get }

  /// This value as a description holds it.
  var descriptionValue: DescriptionValue { get }
}

/// A set of the value kinds of ``DescriptionValue``, one per case.
package struct PropKinds: CustomStringConvertible, OptionSet, Sendable {
  /// A flag.
  package static let bool = Self(rawValue: 1 << 0)
  /// A count of terminal cells.
  package static let cells = Self(rawValue: 1 << 1)
  /// A count or an index that is not a measure of cells.
  package static let integer = Self(rawValue: 1 << 2)
  /// Several values in order.
  package static let list = Self(rawValue: 1 << 3)
  /// One of the kind's named options.
  package static let name = Self(rawValue: 1 << 4)
  /// A fractional number.
  package static let number = Self(rawValue: 1 << 5)
  /// Named fields.
  package static let record = Self(rawValue: 1 << 6)
  /// Text as styled runs.
  package static let spans = Self(rawValue: 1 << 7)
  /// A plain string that is not text a person reads.
  package static let string = Self(rawValue: 1 << 8)

  /// A measure: a count of cells or a fraction of the parent.
  package static let extent: Self = [.cells, .number]

  private static let names: [(Self, String)] = [
    (.bool, "bool"), (.cells, "cells"), (.integer, "integer"), (.list, "list"),
    (.name, "name"), (.number, "number"), (.record, "record"), (.spans, "spans"),
    (.string, "string"),
  ]

  package let rawValue: UInt16

  /// The description, as the kinds' names joined by `|`, such as `cells|number`.
  package var description: String {
    Self.names.filter { contains($0.0) }.map(\.1).joined(separator: "|")
  }

  package init(rawValue: UInt16) {
    self.rawValue = rawValue
  }

  /// The kinds of `value`'s case.
  package init(of value: DescriptionValue) {
    switch value {
    case .bool: self = .bool
    case .cells: self = .cells
    case .integer: self = .integer
    case .list: self = .list
    case .name: self = .name
    case .number: self = .number
    case .record: self = .record
    case .spans: self = .spans
    case .string: self = .string
    }
  }
}

extension Bool: PropValue {
  package static var propKinds: PropKinds { .bool }
  package var descriptionValue: DescriptionValue { .bool(self) }
}

extension Double: PropValue {
  package static var propKinds: PropKinds { .number }
  package var descriptionValue: DescriptionValue { .number(self) }
}

extension Int: PropValue {
  package static var propKinds: PropKinds { .integer }
  package var descriptionValue: DescriptionValue { .integer(self) }
}

extension String: PropValue {
  package static var propKinds: PropKinds { .string }
  package var descriptionValue: DescriptionValue { .string(self) }
}

extension Array: PropValue where Element: PropValue {
  package static var propKinds: PropKinds { .list }
  package var descriptionValue: DescriptionValue { .list(map(\.descriptionValue)) }
}

/// A prop value that is one of a set of names, such as a tone or a variant.
///
/// The names the reference lists are static members; any other name is `init(rawValue:)`,
/// which a surface that does not know it treats as absent.
package protocol NamedOption: Hashable, PropValue, RawRepresentable, Sendable
where RawValue == String {
  init(rawValue: String)
}

extension NamedOption {
  package static var propKinds: PropKinds { .name }
  package var descriptionValue: DescriptionValue { .name(rawValue) }
}
