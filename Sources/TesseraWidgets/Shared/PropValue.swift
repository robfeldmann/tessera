import TesseraCore

/// A value a kind's prop takes, convertible to the value its description holds.
///
/// A value describes in its own Swift terms, never in the shape the reference writes it in:
///
/// - A named value is the name of its Swift case.
/// - A struct is a record whose fields are its stored properties' names. A property that is
///   `nil` is left out, and so are an empty list and a `false` flag that cannot be `nil`;
///   a value with none set is an empty record.
/// - An enum case without a payload is its name. A case with one payload is a record of
///   one field, the case's name, holding the payload. A case with several is a record of
///   one field, the case's name, holding a record of the payloads under their labels; an
///   unlabeled payload takes the name of the property it stands for, such as `id`.
/// - A `nil` entry of a list is the name `none`, `Optional`'s case, so the entries keep
///   their places.
/// - A prop the reference writes as either a flag or text, such as a button's label or
///   `false` to hide the button, is two Swift properties, the text and a flag, each
///   described as itself; no value describes as a flag in one case and text in another.
/// - Data a program hands over as it is, such as a JSON value or an element's attributes,
///   describes as itself rather than as its Swift cases: its records are keyed by the
///   data's own keys (``isKeyed``).
package protocol PropValue {
  /// The value kinds ``descriptionValue`` can be.
  static var propKinds: PropKinds { get }

  /// The names ``descriptionValue`` can be, when it can be a name: the Swift cases of the
  /// value's named options.
  static var names: Set<String> { get }

  /// The fields ``descriptionValue`` can hold, when it can be a record.
  static var fields: Set<String> { get }

  /// Whether the records ``descriptionValue`` holds are keyed by the data's own keys
  /// rather than by ``fields``.
  static var isKeyed: Bool { get }

  /// This value as a description holds it.
  var descriptionValue: DescriptionValue { get }
}

extension PropValue {
  /// No names.
  package static var names: Set<String> { [] }

  /// No fields.
  package static var fields: Set<String> { [] }

  /// Records keyed by ``fields``.
  package static var isKeyed: Bool { false }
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
