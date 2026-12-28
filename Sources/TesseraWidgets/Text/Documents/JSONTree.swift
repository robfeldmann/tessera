import TesseraTerminalBuffer

/// A JSON value as a tree, read from a text or taken from a ``JSONValue``.
///
/// A text has its keys in the order they were written and its numbers as they were spelled.
/// A ``JSONValue`` has neither, so its keys are in alphabetical order and its numbers as
/// Swift writes them.
///
/// The values stand in one list, each before the values inside it, so that a row of a
/// folded tree is an index and nothing has to go down into the tree to find it.
package struct JSONTree: Equatable, Sendable {
  /// What a value is called in the one that holds it.
  package enum Key: Hashable, Sendable {
    case index(Int)
    case name(String)
  }

  package enum Value: Equatable, Sendable {
    case array
    case bool(Bool)
    case null
    /// A number as it is written in JSON.
    case number(String)
    case object
    /// A string with its escapes read, which can hold control characters; see
    /// ``JSONTree/quoted(_:)``.
    case string(String)
  }

  package struct Node: Equatable, Sendable {
    /// Nil for the outermost value.
    package let key: Key?
    package let value: Value
    /// The index of the value that holds this one.
    package let parent: Int?
    /// How many values it holds, not counting those inside them.
    package fileprivate(set) var childCount = 0
    /// The index after the last value inside this one.
    package fileprivate(set) var end: Int
    /// The cells the widest name among its entries takes as ``written(name:)`` spells it,
    /// at most ``widestName``; 0 where it has no named entry.
    package fileprivate(set) var nameColumn = 0
  }

  /// The way from the outermost value to one inside it.
  package struct Path: CustomStringConvertible, Hashable, Sendable {
    package let keys: [Key]

    /// The path as `jq` takes it, such as `.boats[2].name`.
    package var description: String {
      var text = ""
      for key in keys {
        switch key {
        case .index(let index):
          text += text.isEmpty ? ".[\(index)]" : "[\(index)]"
        case .name(let name) where Self.isBare(name):
          text += ".\(name)"
        case .name(let name):
          text += (text.isEmpty ? "." : "") + "[\(JSONTree.quoted(name))]"
        }
      }
      return text.isEmpty ? "." : text
    }

    package init(_ keys: [Key]) {
      self.keys = keys
    }

    private static func isBare(_ name: String) -> Bool {
      guard let first = name.utf8.first, isDigit(first) == false else {
        return false
      }
      return name.utf8.allSatisfy { byte in
        isDigit(byte) || byte == UInt8(ascii: "_")
          || (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(byte | 0x20)
      }
    }
  }

  /// Where a text stopped being JSON, and why.
  package struct Failure: Equatable, Error, Sendable {
    package enum Reason: Equatable, Sendable {
      /// Nothing but blanks.
      case blank
      /// A closing bracket that does not match the object or list it would close: it is
      /// the other one, or there is one too many.
      case bracketMismatch
      /// A key of an object without a colon after it.
      case colonMissing
      /// A comma with no value after it, or two of them.
      case commaExtra
      /// A value or a key straight after a value.
      case commaMissing
      /// A scalar that is no string, number, `true`, `false` or `null`.
      case notAValue
      /// A string that its line or the text ends in, or a key or a string without quotes
      /// that would hold it.
      case quoteMissing
      /// Something after the value the text holds.
      case textAfterEnd
      /// More than ``JSONTree/deepest`` values inside each other.
      case tooDeep
      /// An object or a list that the text ends in.
      case unclosed
      /// Anything else that cannot stand where it does.
      case unexpected
      /// A colon with no value after it.
      case valueMissing
    }

    package let reason: Reason
    /// The UTF-8 offset of the mistake: of a comma too many, the comma; of a scalar that
    /// is not a value, its start; and of what is missing, and where the text ends too
    /// early, the end of what is written before it, which can be lines above where reading
    /// stopped.
    package let offset: Int
    /// The line of `offset`, from 1.
    package let line: Int
    /// The character of the line at `offset`, from 1.
    package let column: Int
  }

  /// How many arrays and objects of a text can stand inside each other.
  package static let deepest = 512

  /// The most cells a tree's column of names takes.
  package static let widestName = 20

  /// Every value, the outermost first.
  package private(set) var nodes: [Node]

  /// The tree written as JSON, a value to a line, indented two spaces for each level.
  package var text: String {
    var text = ""
    write(0, indent: "", to: &text)
    return text
  }

  /// The tree of `value`. A number that JSON has no way to write, such as an infinite one,
  /// is null.
  package init(_ value: JSONValue) {
    var nodes: [Node] = []
    /// The values still to come, the next one last.
    var waiting: [(key: Key?, value: JSONValue, parent: Int?)] = [(nil, value, nil)]
    while let next = waiting.popLast() {
      let index = nodes.count
      nodes.append(
        Node(key: next.key, value: Value(next.value), parent: next.parent, end: index + 1)
      )
      if let parent = next.parent {
        nodes[parent].childCount += 1
      }
      switch next.value {
      case .array(let elements):
        for (offset, element) in elements.enumerated().reversed() {
          waiting.append((.index(offset), element, index))
        }
      case .object(let fields):
        for (name, field) in fields.sorted(by: { $0.key > $1.key }) {
          waiting.append((.name(name), field, index))
        }
      case .bool, .integer, .null, .number, .string:
        break
      }
    }
    for index in nodes.indices.reversed() {
      if let parent = nodes[index].parent {
        nodes[parent].end = max(nodes[parent].end, nodes[index].end)
      }
    }
    self.nodes = nodes
    measureNames()
  }

  /// Reads `text`, which holds one value, after a byte order mark if it starts with one.
  package init(text: String) throws(Failure) {
    var text = text
    let result = text.withUTF8 { bytes in
      var reader = JSONReader(bytes: bytes)
      return Result { () throws(Failure) in try reader.read() }
    }
    nodes = try result.get()
    measureNames()
  }

  /// `name` as a row shows it: as it is, or in quotes where it would read as something
  /// else, such as an empty name, one with a blank, or one with a character that would not
  /// draw.
  package static func written(name: String) -> String {
    let needsQuotes =
      name.isEmpty
      || name.unicodeScalars.contains { scalar in
        scalar.properties.isWhitespace || scalar.steersTerminal
          || "\"\\:,{}[]".unicodeScalars.contains(scalar)
      }
    return needsQuotes ? quoted(name) : name
  }

  /// The escape JSON writes `scalar`, a character that steers a terminal, as.
  package static func escape(control scalar: Unicode.Scalar) -> String {
    switch scalar {
    case "\u{08}": return "\\b"
    case "\u{0C}": return "\\f"
    case "\n": return "\\n"
    case "\r": return "\\r"
    case "\t": return "\\t"
    default:
      let digits = String(scalar.value, radix: 16)
      return "\\u" + String(repeating: "0", count: 4 - digits.count) + digits
    }
  }

  /// `text` in quotes, with an escape for each character that JSON has one for and for every
  /// other character that steers a terminal, so that it draws on one line with none hidden.
  package static func quoted(_ text: String) -> String {
    var quoted = "\""
    for scalar in text.unicodeScalars {
      switch scalar {
      case "\"":
        quoted += "\\\""
      case "\\":
        quoted += "\\\\"
      case _ where scalar.steersTerminal:
        quoted += escape(control: scalar)
      default:
        quoted.unicodeScalars.append(scalar)
      }
    }
    return quoted + "\""
  }

  private mutating func measureNames() {
    for index in nodes.indices {
      guard case .name(let name)? = nodes[index].key, let parent = nodes[index].parent,
        nodes[parent].nameColumn < Self.widestName
      else {
        continue
      }
      let cells = cellWidth(of: Self.written(name: name))
      nodes[parent].nameColumn = max(
        nodes[parent].nameColumn, min(cells, Self.widestName))
    }
  }

  /// The indices of the values that the one at `index` holds, in order, each found as it is
  /// asked for.
  package func children(of index: Int) -> some Sequence<Int> {
    let end = nodes[index].end
    return sequence(state: index + 1) { next -> Int? in
      guard next < end else {
        return nil
      }
      defer { next = nodes[next].end }
      return next
    }
  }

  /// The levels above the value at `index`; an entry of the outermost value has none.
  package func level(of index: Int) -> Int {
    var level = 0
    var parent = nodes[index].parent
    while let holder = parent, holder > 0 {
      level += 1
      parent = nodes[holder].parent
    }
    return level
  }

  /// The path of the value at `index`, by which the same value is found in another tree. A
  /// key that an object has twice gives the same path twice, so within one tree a value is
  /// known by its index.
  package func path(of index: Int) -> Path {
    var keys: [Key] = []
    var node = nodes[index]
    while let key = node.key, let parent = node.parent {
      keys.append(key)
      node = nodes[parent]
    }
    return Path(keys.reversed())
  }

  private func write(_ index: Int, indent: String, to text: inout String) {
    let node = nodes[index]
    switch node.value {
    case .array, .object:
      let isArray = node.value == .array
      text += isArray ? "[" : "{"
      let inner = indent + "  "
      var separator = "\n"
      for child in children(of: index) {
        text += separator + inner
        separator = ",\n"
        if case .name(let name)? = nodes[child].key {
          text += Self.quoted(name) + ": "
        }
        write(child, indent: inner, to: &text)
      }
      if node.childCount > 0 {
        text += "\n" + indent
      }
      text += isArray ? "]" : "}"
    case .bool(let bool):
      text += String(bool)
    case .null:
      text += "null"
    case .number(let spelling):
      text += spelling
    case .string(let string):
      text += Self.quoted(string)
    }
  }
}

extension JSONTree.Value {
  fileprivate init(_ value: JSONValue) {
    switch value {
    case .array:
      self = .array
    case .bool(let bool):
      self = .bool(bool)
    case .integer(let integer):
      self = .number("\(integer)")
    case .null:
      self = .null
    case .number(let number):
      self = number.isFinite ? .number("\(number)") : .null
    case .object:
      self = .object
    case .string(let string):
      self = .string(string)
    }
  }

}

private func isDigit(_ byte: UInt8) -> Bool {
  (UInt8(ascii: "0")...UInt8(ascii: "9")).contains(byte)
}

private struct JSONReader {
  typealias Failure = JSONTree.Failure

  let bytes: UnsafeBufferPointer<UInt8>
  /// Where the JSON starts: after a byte order mark, which is no part of its first line.
  let start: Int
  var offset: Int
  var nodes: [JSONTree.Node] = []

  private var next: UInt8? {
    offset < bytes.count ? bytes[offset] : nil
  }

  init(bytes: UnsafeBufferPointer<UInt8>) {
    self.bytes = bytes
    start = bytes.starts(with: [0xEF, 0xBB, 0xBF]) ? 3 : 0
    offset = start
  }

  mutating func read() throws(Failure) -> [JSONTree.Node] {
    skipBlanks()
    if next == nil {
      throw failure(.blank)
    }
    var parent: Int?
    var depth = 0
    try readValue(key: nil, parent: nil)
    // Each turn goes on after a value, or after the start of an array or object.
    var isOpen = opens(nodes[0].value)
    while isOpen || parent != nil {
      if isOpen {
        parent = nodes.count - 1
        depth += 1
        guard depth <= JSONTree.deepest else {
          offset -= 1
          throw failure(.tooDeep)
        }
      }
      guard let container = parent else {
        break
      }
      let isArray = nodes[container].value == .array
      skipBlanks()
      if take(isArray ? "]" : "}") {
        nodes[container].end = nodes.count
        parent = nodes[container].parent
        depth -= 1
        isOpen = false
        continue
      }
      var comma: Int?
      if isOpen == false {
        comma = offset
        try readComma()
        skipBlanks()
      }
      let key: JSONTree.Key
      if isArray {
        key = .index(nodes[container].childCount)
      } else {
        guard take("\"") else {
          throw keyFailure(after: comma)
        }
        key = .name(try readString())
        skipBlanks()
        guard take(":") else {
          throw failure(next == nil ? .unclosed : .colonMissing)
        }
      }
      nodes[container].childCount += 1
      try readValue(key: key, parent: container, comma: isArray ? comma : nil)
      isOpen = opens(nodes[nodes.count - 1].value)
    }
    skipBlanks()
    guard next == nil else {
      throw failure(.textAfterEnd)
    }
    return nodes
  }

  private func opens(_ value: JSONTree.Value) -> Bool {
    value == .array || value == .object
  }

  /// Takes the comma that stands between two values.
  private mutating func readComma() throws(Failure) {
    if take(",") {
      return
    }
    switch next {
    case nil:
      throw failure(.unclosed)
    case UInt8(ascii: "]"), UInt8(ascii: "}"):
      throw failure(.bracketMismatch)
    case UInt8(ascii: "\""), UInt8(ascii: "'"), UInt8(ascii: "["), UInt8(ascii: "{"):
      throw failure(.commaMissing)
    case let byte?:
      throw failure(isWord(byte) ? .commaMissing : .unexpected)
    }
  }

  /// Why no key stands here, after the comma at `comma` if there was one.
  private func keyFailure(after comma: Int?) -> Failure {
    switch next {
    case nil:
      failure(.unclosed)
    case UInt8(ascii: "]"):
      failure(.bracketMismatch)
    case UInt8(ascii: "}"):
      // An object closes here only after a comma: `{}` is read before.
      failure(.commaExtra, at: comma ?? offset)
    case UInt8(ascii: ","):
      failure(.commaExtra)
    case UInt8(ascii: "'"):
      failure(.quoteMissing)
    case let byte?:
      failure(isWord(byte) ? .quoteMissing : .unexpected)
    }
  }

  /// Reads a value, or the start of an array or object. `comma` is where the comma before
  /// an element of an array stands.
  private mutating func readValue(
    key: JSONTree.Key?, parent: Int?, comma: Int? = nil
  ) throws(Failure) {
    skipBlanks()
    let start = offset
    let value: JSONTree.Value
    switch next {
    case UInt8(ascii: "["):
      offset += 1
      value = .array
    case UInt8(ascii: "{"):
      offset += 1
      value = .object
    case UInt8(ascii: "\""):
      offset += 1
      value = .string(try readString())
    case nil:
      throw failure(.unclosed)
    case UInt8(ascii: ","), UInt8(ascii: "]"), UInt8(ascii: "}"):
      throw valueFailure(parent: parent, comma: comma)
    case UInt8(ascii: "'"):
      throw failure(.quoteMissing)
    default:
      do {
        switch next {
        case UInt8(ascii: "t"):
          try readWord("true")
          value = .bool(true)
        case UInt8(ascii: "f"):
          try readWord("false")
          value = .bool(false)
        case UInt8(ascii: "n"):
          try readWord("null")
          value = .null
        default:
          value = .number(try readNumber())
        }
        // Such as `01` or `nulls`, which are one thing and not two.
        if let byte = next, isWord(byte) {
          throw failure(.notAValue)
        }
      } catch {
        throw next == nil && parent != nil
          ? failure(.unclosed) : failure(.notAValue, at: start)
      }
    }
    nodes.append(.init(key: key, value: value, parent: parent, end: nodes.count + 1))
  }

  /// Why a comma or a closing bracket stands where a value should.
  private func valueFailure(parent: Int?, comma: Int?) -> Failure {
    guard let parent else {
      return failure(.notAValue)
    }
    if next == UInt8(ascii: ",") {
      return failure(nodes[parent].value == .array ? .commaExtra : .valueMissing)
    }
    if nodes[parent].value == .object {
      return failure(.valueMissing)
    }
    if let comma, next == UInt8(ascii: "]") {
      return failure(.commaExtra, at: comma)
    }
    return failure(.bracketMismatch)
  }

  /// Whether `byte` can be part of a word or a number written without quotes.
  private func isWord(_ byte: UInt8) -> Bool {
    isDigit(byte) || (UInt8(ascii: "a")...UInt8(ascii: "z")).contains(byte | 0x20)
      || byte == UInt8(ascii: "_") || byte == UInt8(ascii: ".")
      || byte == UInt8(ascii: "+") || byte == UInt8(ascii: "-")
  }

  private mutating func readWord(_ word: StaticString) throws(Failure) {
    for index in 0..<word.utf8CodeUnitCount {
      guard next == word.utf8Start[index] else {
        throw failure(.notAValue)
      }
      offset += 1
    }
  }

  private mutating func readNumber() throws(Failure) -> String {
    let start = offset
    _ = take("-")
    if take("0") == false {
      try readDigits()
    }
    if take(".") {
      try readDigits()
    }
    if take("e") || take("E") {
      if take("+") == false {
        _ = take("-")
      }
      try readDigits()
    }
    return string(from: start)
  }

  private mutating func readDigits() throws(Failure) {
    guard let first = next, isDigit(first) else {
      throw failure(.notAValue)
    }
    while let byte = next, isDigit(byte) {
      offset += 1
    }
  }

  /// Reads the rest of a string, after its first quote.
  private mutating func readString() throws(Failure) -> String {
    var text = ""
    var start = offset
    while let byte = next {
      switch byte {
      case UInt8(ascii: "\""):
        text += string(from: start)
        offset += 1
        return text
      case UInt8(ascii: "\\"):
        text += string(from: start)
        offset += 1
        text.unicodeScalars.append(try readEscape())
        start = offset
      case 0x0A, 0x0D:
        throw failure(.quoteMissing)
      case 0..<0x20:
        throw failure(.unexpected)
      default:
        offset += 1
      }
    }
    throw failure(.quoteMissing)
  }

  /// Reads an escape after its backslash. Half of a surrogate pair is no character, and
  /// becomes a replacement character.
  private mutating func readEscape() throws(Failure) -> Unicode.Scalar {
    let scalar: Unicode.Scalar
    switch next {
    case UInt8(ascii: "\""):
      scalar = "\""
    case UInt8(ascii: "/"):
      scalar = "/"
    case UInt8(ascii: "\\"):
      scalar = "\\"
    case UInt8(ascii: "b"):
      scalar = "\u{08}"
    case UInt8(ascii: "f"):
      scalar = "\u{0C}"
    case UInt8(ascii: "n"):
      scalar = "\n"
    case UInt8(ascii: "r"):
      scalar = "\r"
    case UInt8(ascii: "t"):
      scalar = "\t"
    case UInt8(ascii: "u"):
      offset += 1
      return try readCodeUnits()
    default:
      throw failure(next == nil ? .quoteMissing : .unexpected)
    }
    offset += 1
    return scalar
  }

  private mutating func readCodeUnits() throws(Failure) -> Unicode.Scalar {
    let unit = try readCodeUnit()
    guard UTF16.isLeadSurrogate(unit) else {
      return Unicode.Scalar(unit) ?? "\u{FFFD}"
    }
    let end = offset
    guard take("\\"), take("u") else {
      offset = end
      return "\u{FFFD}"
    }
    let trail = try readCodeUnit()
    guard UTF16.isTrailSurrogate(trail) else {
      offset = end
      return "\u{FFFD}"
    }
    return UTF16.decode(UTF16.EncodedScalar([unit, trail]))
  }

  private mutating func readCodeUnit() throws(Failure) -> UInt16 {
    var unit: UInt16 = 0
    for _ in 0..<4 {
      guard let byte = next, let digit = Character(Unicode.Scalar(byte)).hexDigitValue
      else {
        throw failure(next == nil ? .quoteMissing : .unexpected)
      }
      unit = unit << 4 | UInt16(digit)
      offset += 1
    }
    return unit
  }

  private func isBlank(_ byte: UInt8) -> Bool {
    byte == 0x20 || byte == 0x0A || byte == 0x0D || byte == 0x09
  }

  private mutating func skipBlanks() {
    while let byte = next, isBlank(byte) {
      offset += 1
    }
  }

  private mutating func take(_ character: Unicode.Scalar) -> Bool {
    guard next == UInt8(ascii: character) else {
      return false
    }
    offset += 1
    return true
  }

  private func string(from start: Int) -> String {
    // swiftlint:disable:next optional_data_string_conversion
    String(decoding: bytes[start..<offset], as: UTF8.self)
  }

  /// A failure at `position`, which is where the reader stands unless said otherwise.
  private func failure(
    _ reason: Failure.Reason, at position: Int? = nil
  ) -> Failure {
    var position = position ?? offset
    // What is missing is typed after what is written before it, which can be lines above
    // where reading stopped. At the end of the text there is nothing to point at either.
    let isMissing = [.colonMissing, .commaMissing, .unclosed, .valueMissing]
      .contains(reason)
    if isMissing || position == bytes.count && reason != .quoteMissing {
      while position > start, isBlank(bytes[position - 1]) {
        position -= 1
      }
    }
    let before = bytes[..<position]
    let lineStart = before.lastIndex(of: 0x0A).map { $0 + 1 } ?? start
    return Failure(
      reason: reason,
      offset: position,
      line: before.count { $0 == 0x0A } + 1,
      // swiftlint:disable:next optional_data_string_conversion
      column: String(decoding: bytes[lineStart..<position], as: UTF8.self).count + 1
    )
  }
}
