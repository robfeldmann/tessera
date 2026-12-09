import Synchronization
import TernWire
import TesseraCore

/// How a described value is written as the wire's JSON: its names spelled as `names` maps
/// them, and its records written as `fields` says.
///
/// The keys of `fields` are the paths of record fields: `facts.*.text` is the field `text`
/// of any field of the field `facts`, where a list is no step of the path, and a key of one
/// name, `reason`, is that field wherever it lies. Of the keys that match a field, the
/// longest wins. What a key holds is one of
///
/// - a wire name, which is what the field is called on the wire, or `wire=false` or
///   `wire=true`, which writes a flag that is set as that literal in the field `wire`;
/// - a template, when it holds a `<`, which is the wire form of the *record* the field is
///   in, taken when the template names every one of the record's fields, or whatever the
///   record's fields, when it has one field.
///
/// A template is a text, an array `[<from>, <to>]`, or an object
/// `{k: choice, <id>: <hits>, ...<choice>}`. Its `<name>` is the value of the record's field
/// of that name, written by the same rules, and `<name|join>` is a list of strings as one
/// text of them, a space apart. A bare word is itself; the text `<n>ch` is `ch` after the
/// value of its one field `n`; a `<name>` of a record of one field is that field whatever
/// the name. An array has `null` for a field the record lacks, and an object has no entry
/// for it. An object of a single entry whose key is a `<name>` is an entry of the one
/// object a list of such records is written as.
///
/// A whole number is written as an integer where its rule is `wire|whole` or its template's
/// name is `<name|whole>`, as the SDK writes the numbers of a stepper and of a picker's
/// facts; elsewhere a number is a fraction. A flag written as `wire=false` wins over a field
/// of the same wire name.
package struct Shape: Sendable {
  var names: [String: String]
  var fields: [String: String]
  var owner: String?
  var usage: ShapeUsage?

  /// A shape of `names` and `fields`. When `usage` is given, each rule this shape uses is
  /// noted there under `owner`.
  package init(
    names: [String: String] = [:], fields: [String: String] = [:], owner: String? = nil,
    usage: ShapeUsage? = nil
  ) {
    self.names = names
    self.fields = fields
    self.owner = owner
    self.usage = usage
  }

  package func json(_ value: DescriptionValue) -> JSONValue {
    json(value, at: [])
  }
}

extension Shape {
  private static let wholeSuffix = "|whole"

  /// The wire field and literal of a rule `always=false`, which writes a flag that is set
  /// as that literal in that field.
  private static func flag(_ rule: String) -> (String, JSONValue)? {
    guard let split = rule.firstIndex(of: "=") else {
      return nil
    }
    let wire = String(rule[..<split])
    switch rule[rule.index(after: split)...] {
    case "true": return (wire, .bool(true))
    case "false": return (wire, .bool(false))
    default: return nil
    }
  }

  fileprivate func json(_ value: DescriptionValue, at path: [String]) -> JSONValue {
    switch value {
    case .bool(let flag):
      return .bool(flag)
    case .cells(let count), .integer(let count):
      return .integer(count)
    case .list(let items):
      return list(items, at: path)
    case .name(let name):
      let spelled = names[name]
      if let spelled {
        note(.names, key: name, value: spelled)
      }
      switch spelled ?? name {
      case "true": return .bool(true)
      case "false": return .bool(false)
      case "null": return .null
      case let spelled: return .string(spelled)
      }
    case .number(let number):
      return .number(number)
    case .record(let record):
      return self.record(record, at: path)
    case .spans(let spans):
      if spans.count == 1, Lowering.isPlain(spans[0]) {
        return .string(spans[0].content)
      }
      return .array(spans.map(Lowering.json))
    case .string(let text):
      return .string(text)
    }
  }

  /// The items as an array, or as the one object their entries make when each is a record
  /// written as an entry.
  private func list(_ items: [DescriptionValue], at path: [String]) -> JSONValue {
    var entries: [String: JSONValue] = [:]
    for item in items {
      guard case .record(let record) = item,
        let (template, source) = template(for: record, at: path),
        template.isEntry,
        case .object(let entry)? = apply(template, to: record, at: path)
      else {
        return .array(items.map { json($0, at: path) })
      }
      noteTemplate(source, of: record, at: path)
      entries.merge(entry) { _, new in new }
    }
    return items.isEmpty ? .array([]) : .object(entries)
  }

  private func record(_ record: [String: DescriptionValue], at path: [String])
    -> JSONValue
  {
    if let (template, source) = template(for: record, at: path),
      let shaped = apply(template, to: record, at: path)
    {
      noteTemplate(source, of: record, at: path)
      return shaped
    }
    var object: [String: JSONValue] = [:]
    var flags: [String: JSONValue] = [:]
    for (field, value) in record {
      let step = path + [field]
      var name = field
      var whole = false
      if let (key, rule) = rule(at: step), !rule.contains("<") {
        note(.fields, key: key, value: rule)
        name = rule
        if name.hasSuffix(Self.wholeSuffix) {
          name.removeLast(Self.wholeSuffix.count)
          whole = true
        }
      }
      if case .bool(true) = value, let (wire, literal) = Self.flag(name) {
        flags[wire] = literal
        continue
      }
      let shaped = json(value, at: step)
      object[name] = whole ? shaped.whole : shaped
    }
    // A set flag wins over a field it is written as.
    return .object(object.merging(flags) { _, flag in flag })
  }

  /// The longest rule of `fields` that names the field at `path`, with its key. Of rules
  /// as long, the one of the key that sorts first.
  private func rule(at path: [String]) -> (key: String, rule: String)? {
    var best: (length: Int, key: String, rule: String)?
    for (key, rule) in fields {
      let steps = key.split(separator: ".", omittingEmptySubsequences: false)
      if let best,
        steps.count < best.length || (steps.count == best.length && key > best.key)
      {
        continue
      }
      guard steps.count <= path.count else {
        continue
      }
      let tail = path.suffix(steps.count)
      if zip(steps, tail).allSatisfy({ $0 == "*" || $0 == $1 }) {
        best = (steps.count, key, rule)
      }
    }
    return best.map { ($0.key, $0.rule) }
  }

  /// The template of the first field of `record`, in name order, that has one the record
  /// can fill, with the text of its rule.
  private func template(for record: [String: DescriptionValue], at path: [String])
    -> (Template, String)?
  {
    for field in record.keys.sorted() {
      guard let (_, rule) = rule(at: path + [field]), rule.contains("<") else {
        continue
      }
      let template = Template(rule)
      if record.count == 1 || record.keys.allSatisfy(template.fields.contains) {
        return (template, rule)
      }
    }
    return nil
  }

  private func note(_ side: ShapeUsage.Side, key: String, value: String) {
    if let usage, let owner {
      usage.note(ShapeUsage.Rule(owner: owner, side: side, key: key, value: value))
    }
  }

  /// Notes every rule of `fields` that is the template `source` for a field of `record`.
  private func noteTemplate(
    _ source: String, of record: [String: DescriptionValue], at path: [String]
  ) {
    guard usage != nil else {
      return
    }
    for field in record.keys {
      if let (key, rule) = rule(at: path + [field]), rule == source {
        note(.fields, key: key, value: rule)
      }
    }
  }

  /// The wire form of `record` as `template` says, or nil when the template has no value.
  /// A template of one name reads the one field of a record of one field, whatever the name.
  private func apply(
    _ template: Template, to record: [String: DescriptionValue], at path: [String]
  ) -> JSONValue? {
    shape(template, to: record, at: path, sole: Set(template.fields).count == 1)
  }

  private func shape(
    _ template: Template, to record: [String: DescriptionValue], at path: [String],
    sole: Bool
  ) -> JSONValue? {
    switch template {
    case .literal(let text):
      return .string(text)
    case .reference(let name, let modifier):
      guard let (field, value) = binding(name, in: record, sole: sole) else {
        return nil
      }
      let shaped = json(value, at: path + [field])
      switch (modifier, shaped) {
      case (.join, .array(let items)):
        return .string(items.compactMap(\.stringValue).joined(separator: " "))
      case (.whole, _):
        return shaped.whole
      default:
        return shaped
      }
    case .text(let pieces):
      var text = ""
      for piece in pieces {
        switch piece {
        case .literal(let literal):
          text += literal
        case .reference(let name, _):
          guard let (field, value) = binding(name, in: record, sole: sole),
            let inner = json(value, at: path + [field]).text
          else {
            return nil
          }
          text += inner
        }
      }
      return .string(text)
    case .array(let items):
      return .array(items.map { shape($0, to: record, at: path, sole: sole) ?? .null })
    case .object(let entries):
      var object: [String: JSONValue] = [:]
      for entry in entries {
        guard let value = shape(entry.value, to: record, at: path, sole: sole) else {
          continue
        }
        switch entry.key {
        case .spread:
          if case .object(let fields) = value {
            object.merge(fields) { _, new in new }
          }
        case .literal(let key):
          object[key] = value
        case .reference(let name):
          guard let (field, key) = binding(name, in: record, sole: sole),
            let text = json(key, at: path + [field]).text
          else {
            return nil
          }
          object[text] = value
        }
      }
      return .object(object)
    }
  }

  /// The field `name` of `record`, or its one field when `sole` and it has just the one.
  private func binding(_ name: String, in record: [String: DescriptionValue], sole: Bool)
    -> (String, DescriptionValue)?
  {
    if let value = record[name] {
      return (name, value)
    }
    return sole && record.count == 1 ? record.first.map { ($0.key, $0.value) } : nil
  }
}

/// A template of the wire form of a record, parsed from the text of a rule of ``Shape``.
private indirect enum Template {
  case array([Self])
  case literal(String)
  case object([(key: Key, value: Self)])
  case reference(String, modifier: Modifier?)
  case text([Piece])

  /// What is done to the value a reference reads.
  enum Modifier: Substring {
    /// A list of strings is one text of them, a space apart.
    case join
    /// A whole number is an integer.
    case whole
  }

  enum Piece {
    case literal(String)
    case reference(String, modifier: Modifier?)
  }

  enum Key {
    case literal(String)
    case reference(String)
    case spread
  }

  /// Whether this is an object of one entry whose key is a field's value.
  var isEntry: Bool {
    guard case .object(let entries) = self, entries.count == 1,
      case .reference = entries[0].key
    else {
      return false
    }
    return true
  }

  /// The names of the fields this template reads.
  var fields: [String] {
    switch self {
    case .array(let items):
      items.flatMap(\.fields)
    case .literal:
      []
    case .object(let entries):
      entries.flatMap { entry in
        var names = entry.value.fields
        if case .reference(let name) = entry.key {
          names.append(name)
        }
        return names
      }
    case .reference(let name, _):
      [name]
    case .text(let pieces):
      pieces.compactMap {
        if case .reference(let name, _) = $0 { name } else { nil }
      }
    }
  }

  init(_ text: String) {
    self.init(Substring(text))
  }

  private init(_ source: Substring) {
    let source = source.trimmed
    if source.hasPrefix("["), source.hasSuffix("]") {
      self = .array(Self.split(source.dropFirst().dropLast()).map(Self.init))
    } else if source.hasPrefix("{"), source.hasSuffix("}") {
      self = .object(
        Self.split(source.dropFirst().dropLast()).map { entry in
          let entry = entry.trimmed
          if entry.hasPrefix("...") {
            return (.spread, Self(entry.dropFirst(3)))
          }
          let colon = Self.colon(in: entry)
          let key = entry[..<colon].trimmed
          let value = Self(entry[entry.index(after: colon)...])
          if key.hasPrefix("<"), key.hasSuffix(">") {
            return (.reference(String(key.dropFirst().dropLast())), value)
          }
          return (.literal(String(key)), value)
        })
    } else {
      let pieces = Self.pieces(source)
      switch pieces.count {
      case 1:
        switch pieces[0] {
        case .literal(let literal): self = .literal(literal)
        case .reference(let name, let modifier):
          self = .reference(name, modifier: modifier)
        }
      default:
        self = .text(pieces)
      }
    }
  }

  /// The parts of `text` between its commas that are not within brackets.
  private static func split(_ text: Substring) -> [Substring] {
    var parts: [Substring] = []
    var depth = 0
    var start = text.startIndex
    for index in text.indices {
      switch text[index] {
      case "[", "{", "<": depth += 1
      case "]", "}", ">": depth -= 1
      case "," where depth == 0:
        parts.append(text[start..<index])
        start = text.index(after: index)
      default: break
      }
    }
    parts.append(text[start...])
    return parts
  }

  /// The colon that ends the key of `entry`, which may itself be a `<name>`.
  private static func colon(in entry: Substring) -> Substring.Index {
    var depth = 0
    for index in entry.indices {
      switch entry[index] {
      case "<": depth += 1
      case ">": depth -= 1
      case ":" where depth == 0: return index
      default: break
      }
    }
    return entry.endIndex
  }

  private static func pieces(_ text: Substring) -> [Piece] {
    var pieces: [Piece] = []
    var rest = text
    while let open = rest.firstIndex(of: "<"),
      let close = rest[open...].firstIndex(of: ">")
    {
      if open > rest.startIndex {
        pieces.append(.literal(String(rest[..<open])))
      }
      let inner = rest[rest.index(after: open)..<close]
      if let bar = inner.lastIndex(of: "|"),
        let modifier = Modifier(rawValue: inner[inner.index(after: bar)...])
      {
        pieces.append(.reference(String(inner[..<bar]), modifier: modifier))
      } else {
        pieces.append(.reference(String(inner), modifier: nil))
      }
      rest = rest[rest.index(after: close)...]
    }
    if !rest.isEmpty {
      pieces.append(.literal(String(rest)))
    }
    return pieces
  }
}

extension Substring {
  /// This text without the spaces at its ends.
  fileprivate var trimmed: Substring {
    let start = firstIndex { $0 != " " } ?? endIndex
    let end = lastIndex { $0 != " " }.map(index(after:)) ?? start
    return self[start..<end]
  }
}

extension JSONValue {
  /// The least number that is not an integer JSON carries exactly.
  private static let integerLimit = 9_007_199_254_740_992.0

  /// This value, as an integer when it is a whole number the SDK writes as one.
  fileprivate var whole: JSONValue {
    guard case .number(let number) = self, number.rounded() == number,
      abs(number) < Self.integerLimit
    else {
      return self
    }
    return .integer(Int(number))
  }

  fileprivate var stringValue: String? {
    guard case .string(let text) = self else {
      return nil
    }
    return text
  }

  /// This value as the text of a key or of a template's text: a string, or a number as
  /// JSON writes a whole number.
  fileprivate var text: String? {
    switch self {
    case .string(let text): text
    case .integer(let count): String(count)
    case .number(let number):
      if number.rounded() == number, abs(number) < Self.integerLimit {
        String(Int(number))
      } else {
        String(number)
      }
    default: nil
    }
  }
}

/// The rules of the shapes that were used: what a test asks of a lowering to find a rule that
/// nothing reaches. A rule is noted once however often it is used.
package final class ShapeUsage: Sendable {
  /// Which table of a shape a rule is in.
  package enum Side: Hashable, Sendable {
    case fields
    case names
  }

  /// A rule of the table `side` of the shape of `owner`, the kind and prop it shapes.
  package struct Rule: Hashable, Sendable {
    package var owner: String
    package var side: Side
    package var key: String
    package var value: String

    package init(owner: String, side: Side, key: String, value: String) {
      self.owner = owner
      self.side = side
      self.key = key
      self.value = value
    }
  }

  private let rules = Mutex<Set<Rule>>([])

  /// Every rule used so far.
  package var used: Set<Rule> {
    rules.withLock { $0 }
  }

  package init() {}

  fileprivate func note(_ rule: Rule) {
    rules.withLock { _ = $0.insert(rule) }
  }
}
