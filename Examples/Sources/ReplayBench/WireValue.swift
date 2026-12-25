import TernWire
import Tessera
@_spi(Kinds) import TesseraWidgets

/// A prop's value as it arrived on the wire: JSON, uninterpreted.
///
/// The widgets module has a value of the same name for the data a JSON kind shows, so the
/// bench says which one it means.
typealias WireValue = TernWire.JSONValue

/// Why a wire value is not a kind's value: what the kind expected, and what came.
struct WireFault: Error, Equatable {
  /// What is wrong, in a sentence a person can act on.
  var detail: String

  init(_ detail: String) {
    self.detail = detail
  }

  /// A fault of a value that is not the `expected` shape.
  static func expected(_ expected: String, got value: WireValue) -> Self {
    Self("expected \(expected), got \(value.shortDescription)")
  }

  /// A fault of a name the type has no case for, with the names it has.
  static func unknownName(_ name: String, among names: [String]) -> Self {
    Self(
      "`\(name)` is none of \(names.sorted().map { "`\($0)`" }.joined(separator: ", "))")
  }
}

extension WireValue {
  /// A short phrase for what this value is, for a fault's text.
  var shortDescription: String {
    switch self {
    case .array(let elements): "a list of \(elements.count)"
    case .bool(let flag): "`\(flag)`"
    case .integer(let number): "`\(number)`"
    case .null: "`null`"
    case .number(let number): "`\(number)`"
    case .object(let fields):
      "a record of \(fields.keys.sorted().map { "`\($0)`" }.joined(separator: ", "))"
    case .string(let text): "\"\(text.prefix(24))\""
    }
  }
}

/// A Swift value a kind's prop holds, read from the wire value the prop arrived as.
///
/// A conformance is the one place the reference's spelling of the value meets the Swift
/// type, so a kind's decoder names a prop and a key path and nothing else.
@MainActor
protocol WireDecodable {
  /// The value `wire` spells, or a fault saying why it spells none.
  init(wire: WireValue) throws(WireFault)
}

extension String: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    guard case .string(let text) = wire else {
      throw .expected("a string", got: wire)
    }
    self = text
  }
}

extension Bool: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    guard case .bool(let flag) = wire else {
      throw .expected("`true` or `false`", got: wire)
    }
    self = flag
  }
}

extension Int: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    guard case .integer(let number) = wire else {
      throw .expected("an integer", got: wire)
    }
    self = number
  }
}

extension Double: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    switch wire {
    case .integer(let number): self = Double(number)
    case .number(let number): self = number
    default: throw .expected("a number", got: wire)
    }
  }
}

extension Array: WireDecodable where Element: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    guard case .array(let elements) = wire else {
      throw .expected("a list", got: wire)
    }
    var decoded: [Element] = []
    decoded.reserveCapacity(elements.count)
    for (index, element) in elements.enumerated() {
      do {
        decoded.append(try Element(wire: element))
      } catch {
        throw WireFault("item \(index): \(error.detail)")
      }
    }
    self = decoded
  }
}

extension Optional: WireDecodable where Wrapped: WireDecodable {
  init(wire: WireValue) throws(WireFault) {
    if case .null = wire {
      self = nil
    } else {
      self = .some(try Wrapped(wire: wire))
    }
  }
}

/// A kind's option the wire spells with the name of its Swift case, as every named option
/// of the kind layer does.
///
/// A conformance is one line, `extension Tone: WireCases {}`: the cases, and their names,
/// come from the type.
protocol WireCases: WireDecodable, CaseIterable {}

extension WireCases {
  init(wire: WireValue) throws(WireFault) {
    guard case .string(let name) = wire else {
      throw .expected("a name", got: wire)
    }
    guard let found = Self.allCases.first(where: { String(describing: $0) == name })
    else {
      throw .unknownName(name, among: Self.allCases.map { String(describing: $0) })
    }
    self = found
  }
}

/// The fields of a record a prop's value spells, read one by one.
///
/// A conformance reads the fields it takes and ends with ``finish()``, which is where a
/// field the record does not take is reported by name.
@MainActor
struct Fields {
  private let object: [String: WireValue]
  private var taken: Set<String> = []

  /// The names of the fields the record holds.
  var names: [String] {
    object.keys.sorted()
  }

  /// The record `wire` is, or a fault when it is not one.
  init(_ wire: WireValue) throws(WireFault) {
    guard case .object(let object) = wire else {
      throw .expected("a record", got: wire)
    }
    self.object = object
  }

  /// The field `name` read as a `T`, or `nil` when the record has no such field.
  mutating func optional<T: WireDecodable>(
    _ name: String, _ type: T.Type = T.self
  ) throws(WireFault) -> T? {
    guard let wire = object[name] else {
      return nil
    }
    taken.insert(name)
    if case .null = wire {
      return nil
    }
    do {
      return try T(wire: wire)
    } catch {
      throw WireFault("field `\(name)`: \(error.detail)")
    }
  }

  /// The icon in the field `icon`, `nil` when the record has none. A name the kind layer
  /// lists no icon for is noted as lost and gives `nil` too, so it costs the icon and not
  /// the value that holds it.
  mutating func icon() -> IconName? {
    do {
      return try optional("icon")
    } catch {
      WireLoss.note("an icon inside it that cannot be drawn (\(error.detail))")
      return nil
    }
  }

  /// The field `name` read as a `T`; a fault when the record has no such field.
  mutating func required<T: WireDecodable>(
    _ name: String, _ type: T.Type = T.self
  ) throws(WireFault) -> T {
    guard let value: T = try optional(name) else {
      throw WireFault("no field `\(name)`")
    }
    return value
  }

  /// Reads the field `name`, when the record holds it, into the property `path` of `value`.
  mutating func set<V, T: WireDecodable>(
    _ value: inout V, _ name: String, _ path: WritableKeyPath<V, T>
  ) throws(WireFault) {
    guard let wire = object[name] else {
      return
    }
    taken.insert(name)
    do {
      value[keyPath: path] = try T(wire: wire)
    } catch {
      throw WireFault("field `\(name)`: \(error.detail)")
    }
  }

  /// Whether the record holds the field `name`.
  func has(_ name: String) -> Bool {
    object[name] != nil
  }

  /// Ends the read: a fault naming the fields no one took.
  func finish() throws(WireFault) {
    let left = object.keys.filter { !taken.contains($0) }.sorted()
    guard left.isEmpty else {
      throw WireFault(
        "no field \(left.map { "`\($0)`" }.joined(separator: ", ")) is taken")
    }
  }
}
