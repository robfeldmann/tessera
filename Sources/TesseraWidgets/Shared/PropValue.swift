import TesseraCore

/// A value a kind's prop takes, convertible to the value its description holds.
///
/// A value describes in its own Swift terms. A named value is the name of its Swift case. A
/// value with several shapes, such as an enum whose cases carry payloads, describes a case
/// without a payload as its name and a case with one as a record of one field, the case's
/// name, holding the payload. A record's fields are its Swift property names.
package protocol PropValue {
  /// The value kinds ``descriptionValue`` can be.
  static var propKinds: PropKinds { get }

  /// The names ``descriptionValue`` can be, when it can be a name: the Swift cases of the
  /// value's named options.
  static var names: Set<String> { get }

  /// The fields ``descriptionValue`` can hold, when it can be a record.
  static var fields: Set<String> { get }

  /// This value as a description holds it.
  var descriptionValue: DescriptionValue { get }
}

extension PropValue {
  /// No names.
  package static var names: Set<String> { [] }

  /// No fields.
  package static var fields: Set<String> { [] }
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
  /// One of the value's named options.
  package static let name = Self(rawValue: 1 << 4)
  /// A fractional number.
  package static let number = Self(rawValue: 1 << 5)
  /// Named fields.
  package static let record = Self(rawValue: 1 << 6)
  /// Text as styled runs.
  package static let spans = Self(rawValue: 1 << 7)
  /// A plain string that is not text a person reads.
  package static let string = Self(rawValue: 1 << 8)

  private static let kindNames: [(Self, String)] = [
    (.bool, "bool"), (.cells, "cells"), (.integer, "integer"), (.list, "list"),
    (.name, "name"), (.number, "number"), (.record, "record"), (.spans, "spans"),
    (.string, "string"),
  ]

  package let rawValue: UInt16

  /// The description, as the kinds' names joined by `|`, such as `name|record`.
  package var description: String {
    Self.kindNames.filter { contains($0.0) }.map(\.1).joined(separator: "|")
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
  package static var names: Set<String> { Element.names }
  package static var fields: Set<String> { Element.fields }
  package var descriptionValue: DescriptionValue { .list(map(\.descriptionValue)) }
}

/// A prop value that is one of a closed set of names, such as a tone or a variant: an enum
/// whose cases carry no payload.
///
/// A named option describes as the name of its Swift case, so its type gives it no raw
/// value and no custom description.
package protocol NamedOption: CaseIterable, Hashable, PropValue, Sendable {}

extension NamedOption {
  package static var propKinds: PropKinds { .name }
  package static var names: Set<String> { Set(allCases.map { String(describing: $0) }) }
  package var descriptionValue: DescriptionValue { .name(String(describing: self)) }
}
