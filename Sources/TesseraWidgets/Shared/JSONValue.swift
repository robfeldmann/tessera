import TesseraCore

/// A JSON value, as a program hands it over: a viewer's data or an element's attribute.
///
/// It is data, so it describes as itself rather than as its cases: an array as a list, an
/// object as a record keyed by its own keys, `null` as the name `null`, and a scalar as the
/// scalar.
@_spi(Kinds)
public indirect enum JSONValue: Hashable, PropValue, Sendable {
  /// A JSON array.
  case array([Self])
  /// `true` or `false`.
  case bool(Bool)
  /// A number without a fraction.
  case integer(Int)
  /// `null`.
  case null
  /// A number with a fraction.
  case number(Double)
  /// A JSON object.
  case object([String: Self])
  /// A JSON string.
  case string(String)

  package static var propKinds: PropKinds {
    [.bool, .integer, .list, .name, .number, .record, .string]
  }

  package static var names: Set<String> { ["null"] }

  package static var isKeyed: Bool { true }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .array(let elements): .list(elements.map(\.descriptionValue))
    case .bool(let bool): .bool(bool)
    case .integer(let integer): .integer(integer)
    case .null: .name("null")
    case .number(let number): .number(number)
    case .object(let fields): .record(fields.mapValues(\.descriptionValue))
    case .string(let string): .string(string)
    }
  }
}

extension JSONValue: ExpressibleByArrayLiteral {
  public init(arrayLiteral elements: Self...) {
    self = .array(elements)
  }
}

extension JSONValue: ExpressibleByBooleanLiteral {
  public init(booleanLiteral value: Bool) {
    self = .bool(value)
  }
}

extension JSONValue: ExpressibleByDictionaryLiteral {
  public init(dictionaryLiteral elements: (String, Self)...) {
    self = .object(Dictionary(elements) { _, last in last })
  }
}

extension JSONValue: ExpressibleByFloatLiteral {
  public init(floatLiteral value: Double) {
    self = .number(value)
  }
}

extension JSONValue: ExpressibleByIntegerLiteral {
  public init(integerLiteral value: Int) {
    self = .integer(value)
  }
}

extension JSONValue: ExpressibleByStringLiteral {
  public init(stringLiteral value: String) {
    self = .string(value)
  }
}
