import InlineSnapshotTesting
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private let voyage = """
  {
    "ship": "Petrel",
    "crew": 14,
    "berth": {"pier": "B", "at": -1.50e+3, "lit": true},
    "stops": ["Fennick", ["Gull Quay", null], {}],
    "log \\u00e9ntry": "calm\\n\\ud83c\\udf0a \\"swell\\"",
    "crew": false
  }
  """

/// Each value on a row: its path, how many values it holds, and what it is.
private func rows(_ text: String) throws -> String {
  try rows(JSONTree(text: text))
}

private func rows(_ tree: JSONTree) -> String {
  tree.nodes.indices.map { index in
    let node = tree.nodes[index]
    let value =
      switch node.value {
      case .array:
        "array of \(node.childCount)"
      case .bool(let bool):
        "\(bool)"
      case .null:
        "null"
      case .number(let number):
        "number \(number)"
      case .object:
        "object of \(node.childCount)"
      case .string(let string):
        "string \(string.debugDescription)"
      }
    return "\(tree.path(of: index))  \(value)"
  }
  .joined(separator: "\n")
}

private func failure(_ text: String) -> JSONTree.Failure? {
  do {
    _ = try JSONTree(text: text)
    return nil
  } catch {
    return error
  }
}

@Suite
struct `JSON tree` {
  @Test
  func `keys keep their order, twice the same too, and numbers their spelling`() throws {
    assertInlineSnapshot(of: try rows(voyage), as: .lines) {
      #"""
      .  object of 6
      .ship  string "Petrel"
      .crew  number 14
      .berth  object of 3
      .berth.pier  string "B"
      .berth.at  number -1.50e+3
      .berth.lit  true
      .stops  array of 3
      .stops[0]  string "Fennick"
      .stops[1]  array of 2
      .stops[1][0]  string "Gull Quay"
      .stops[1][1]  null
      .stops[2]  object of 0
      .["log éntry"]  string "calm\n🌊 \"swell\""
      .crew  false
      """#
    }
  }

  @Test
  func `the values one holds are found without going through those inside them`() throws {
    let tree = try JSONTree(text: voyage)
    #expect(Array(tree.children(of: 0)) == [1, 2, 3, 7, 13, 14])
    #expect(Array(tree.children(of: 7)) == [8, 9, 12])
    #expect(Array(tree.children(of: 12)).isEmpty)
    #expect(Array(tree.children(of: 1)).isEmpty)
  }

  @Test
  func `a path quotes the names that are no plain word`() {
    #expect(JSONTree.Path([]).description == ".")
    #expect(JSONTree.Path([.index(2), .name("name")]).description == ".[2].name")
    #expect(
      JSONTree.Path([.name("two words"), .name(""), .name("9a"), .name("a-b")])
        .description
        == #".["two words"][""]["9a"]["a-b"]"#
    )
  }

  @Test
  func `a value can stand alone, with blanks round it`() throws {
    #expect(
      try JSONTree(text: " \t\r\n-0.5E-7 \n").nodes.map(\.value) == [.number("-0.5E-7")])
    #expect(try JSONTree(text: "\"\"").nodes.map(\.value) == [.string("")])
    #expect(
      try JSONTree(text: "123456789012345678901234567890").nodes.map(\.value)
        == [.number("123456789012345678901234567890")]
    )
  }

  @Test
  func `half of a surrogate pair becomes a replacement character`() throws {
    let text = #"["\ud83c", "\udf0a", "\ud83c\n", "\ud83cx", "\ud83c\ud83c\udf0a"]"#
    #expect(
      try JSONTree(text: text).nodes.dropFirst().map(\.value) == [
        .string("\u{FFFD}"), .string("\u{FFFD}"), .string("\u{FFFD}\n"),
        .string("\u{FFFD}x"), .string("\u{FFFD}🌊"),
      ]
    )
  }

  @Test
  func `a value's keys are in alphabetical order, as nothing says how they were written`()
    throws
  {
    let value: JSONValue = [
      "ship": "Petrel", "crew": 14, "berth": ["pier": "B", "at": -1.5, "lit": true],
      "stops": ["Fennick", ["Gull Quay", .null], [:]], "Zone": .number(.infinity),
    ]
    assertInlineSnapshot(of: rows(JSONTree(value)), as: .lines) {
      """
      .  object of 5
      .Zone  null
      .berth  object of 3
      .berth.at  number -1.5
      .berth.lit  true
      .berth.pier  string "B"
      .crew  number 14
      .ship  string "Petrel"
      .stops  array of 3
      .stops[0]  string "Fennick"
      .stops[1]  array of 2
      .stops[1][0]  string "Gull Quay"
      .stops[1][1]  null
      .stops[2]  object of 0
      """
    }
    let text = #"""
      {"Zone": null, "berth": {"at": -1.5, "lit": true, "pier": "B"}, "crew": 14,
        "ship": "Petrel", "stops": ["Fennick", ["Gull Quay", null], {}]}
      """#
    #expect(try JSONTree(value) == JSONTree(text: text))
    #expect(JSONTree(3).nodes.map(\.value) == [.number("3")])
  }

  @Test
  func `a text that is no JSON says where it stops being that`() {
    let texts = [
      "{\"a\": 1,}", "[1 2]", "[01]", "[1.]", "{a: 1}", "{\"a\" 1}", "[\"a\nb\"]",
      "\"\\x\"", "\"\\u12g4\"", "nulx", "[1]]", "+1", "[1,\n é]", "'a'", "NaN", "]",
    ]
    assertInlineSnapshot(
      of: texts.map { text in
        let failure = failure(text)
        let place = failure.map {
          "\($0.reason) at \($0.offset), \($0.line):\($0.column)"
        }
        return "\(text.debugDescription)  \(place ?? "read")"
      }
      .joined(separator: "\n"), as: .lines
    ) {
      #"""
      "{\"a\": 1,}"  commaExtra at 7, 1:8
      "[1 2]"  commaMissing at 2, 1:3
      "[01]"  notAValue at 1, 1:2
      "[1.]"  notAValue at 1, 1:2
      "{a: 1}"  quoteMissing at 1, 1:2
      "{\"a\" 1}"  colonMissing at 4, 1:5
      "[\"a\nb\"]"  quoteMissing at 3, 1:4
      "\"\\x\""  unexpected at 2, 1:3
      "\"\\u12g4\""  unexpected at 5, 1:6
      "nulx"  notAValue at 0, 1:1
      "[1]]"  textAfterEnd at 3, 1:4
      "+1"  notAValue at 0, 1:1
      "[1,\n é]"  notAValue at 5, 2:2
      "\'a\'"  quoteMissing at 0, 1:1
      "NaN"  notAValue at 0, 1:1
      "]"  notAValue at 0, 1:1
      """#
    }
  }

  @Test
  func `every start of a text stops being JSON at the end of what is written`() {
    var part = ""
    for scalar in voyage.unicodeScalars {
      let end = part.utf8.count
      let written = part.utf8.reversed().drop { $0 == 0x20 || $0 == 0x0A }.count
      let found = failure(part)
      // A string keeps the blanks it ends in, and a scalar that is the whole text is
      // wrong where it starts.
      #expect(found != nil && (found?.offset == end || found?.offset == written))
      part.unicodeScalars.append(scalar)
    }
    #expect(failure(voyage) == nil)
  }

  @Test
  func `values stand inside each other up to a bound`() {
    let deepest = JSONTree.deepest
    let opening = String(repeating: "[", count: deepest)
    let closing = String(repeating: "]", count: deepest)
    #expect(failure(opening + closing) == nil)
    #expect(failure("[\(opening)\(closing)]")?.reason == .tooDeep)
    #expect(failure("[\(opening)\(closing)]")?.offset == deepest)
    #expect(failure(String(repeating: "{\"a\":", count: 200_000))?.reason == .tooDeep)
  }

  @Test
  func `a quoted string has no control character and reads as the same string`() throws {
    let text = "a\"\\\n\r\t\u{08}\u{0C}\0\u{1B}[31m\u{7F}\u{9B}é🌊/"
    let quoted = JSONTree.quoted(text)
    #expect(quoted == #""a\"\\\n\r\t\b\f\u0000\u001b[31m\u007f\u009bé🌊/""#)
    #expect(try JSONTree(text: quoted).nodes.map(\.value) == [.string(text)])
  }

  @Test
  func `a bidirectional control and a line separator are written as four digit escapes`()
    throws
  {
    let text = "\u{61C}x\u{200F}\u{202E}\u{2066}\u{2028}\u{2029}"
    let quoted = JSONTree.quoted(text)
    #expect(quoted == #""\u061cx\u200f\u202e\u2066\u2028\u2029""#)
    #expect(try JSONTree(text: quoted).nodes.map(\.value) == [.string(text)])
    #expect(JSONTree.written(name: "k\u{200F}y") == #""k\u200fy""#)
  }
}
