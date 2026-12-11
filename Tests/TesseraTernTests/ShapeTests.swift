import TernWire
import TesseraCore
import TesseraTern
import Testing

@Suite(.timeLimit(.minutes(1)))
struct ShapeTests {
  @Test
  func `a field's rule renames it only where the path ends as the rule does`() {
    let shape = Shape(fields: ["sort.by": "column"])
    let value = DescriptionValue.record([
      "sort": .record(["by": .integer(1)]), "by": .integer(2),
    ])

    #expect(
      shape.json(value)
        == .object(["sort": .object(["column": .integer(1)]), "by": .integer(2)]))
  }

  @Test
  func `a list does not count as a step of a rule's path, and a star is any one field`() {
    let shape = Shape(fields: ["items.id": "key", "facts.*.text": "<text>"])
    let value = DescriptionValue.record([
      "items": .list([.record(["id": .integer(1)]), .record(["id": .integer(2)])]),
      "facts": .record(["os": .record(["text": .string("mac")])]),
    ])

    #expect(
      shape.json(value)
        == .object([
          "items": .array([.object(["key": .integer(1)]), .object(["key": .integer(2)])]),
          "facts": .object(["os": .string("mac")]),
        ]))
  }

  @Test
  func `an array template has null for a field the record lacks`() {
    let shape = Shape(fields: ["from": "[<from>, <to>]"])

    #expect(
      shape.json(.record(["from": .integer(1), "to": .integer(4)]))
        == .array([.integer(1), .integer(4)]))
    #expect(shape.json(.record(["from": .integer(1)])) == .array([.integer(1), .null]))
  }

  @Test
  func `an object template has no entry for a field the record lacks`() {
    let shape = Shape(fields: ["switch": "{k: switch, ...<switch>, mono: <mono>}"])
    let on = DescriptionValue.record(["on": .bool(true)])

    #expect(
      shape.json(.record(["switch": on]))
        == .object(["k": .string("switch"), "on": .bool(true)]))
    #expect(
      shape.json(.record(["switch": on, "mono": .bool(true)]))
        == .object(["k": .string("switch"), "on": .bool(true), "mono": .bool(true)]))
  }

  @Test
  func `a template of one name reads a record's one field whatever its name`() {
    let shape = Shape(fields: ["single": "<n>"])

    #expect(shape.json(.record(["single": .integer(3)])) == .integer(3))
  }

  @Test
  func `a list of one-entry records is one object of the entries`() {
    let shape = Shape(fields: [
      "label": "{<value>: <label>}", "value": "{<value>: <label>}",
    ])
    let labels = DescriptionValue.list([
      .record(["value": .integer(1), "label": .string("low")]),
      .record(["value": .integer(2), "label": .string("high")]),
    ])

    #expect(shape.json(labels) == .object(["1": .string("low"), "2": .string("high")]))
  }

  @Test
  func `a joined list of strings is one text a space apart`() {
    let shape = Shape(fields: ["style": "<style|join>"])
    let value = DescriptionValue.record([
      "style": .list([.string("bold"), .string("red")])
    ])

    #expect(shape.json(value) == .string("bold red"))
  }

  @Test
  func `a set flag is written as the literal of its rule`() {
    let shape = Shape(fields: ["hidesAlways": "always=false"])

    #expect(
      shape.json(.record(["hidesAlways": .bool(true), "text": .string("Go?")]))
        == .object(["always": .bool(false), "text": .string("Go?")]))
  }

  @Test
  func `a name is spelled as its map says, and true, false and null are those values`() {
    let shape = Shape(names: ["yes": "true", "none": "null", "wide": "w"])

    #expect(
      shape.json(.list([.name("yes"), .name("none"), .name("wide"), .name("other")]))
        == .array([.bool(true), .null, .string("w"), .string("other")]))
  }

  @Test
  func `a record of only its one templated field is that field's value`() {
    let shape = Shape(fields: ["value": "<value>"])

    #expect(
      shape.json(.list([.record(["value": .string("us-east-1")])]))
        == .array([.string("us-east-1")]))
    #expect(
      shape.json(.record(["value": .string("us-east-1"), "label": .string("East")]))
        == .object(["value": .string("us-east-1"), "label": .string("East")]))
  }

  @Test
  func `a whole number is an integer only where its rule says whole`() {
    let shape = Shape(fields: ["step": "step|whole", "max": "max"])
    let value = DescriptionValue.record(["step": .number(2), "max": .number(10)])

    #expect(shape.json(value) == .object(["step": .integer(2), "max": .number(10)]))
    #expect(
      shape.json(.record(["step": .number(0.5)])) == .object(["step": .number(0.5)]))
  }

  @Test
  func `a template's whole name writes a whole number as an integer`() {
    let shape = Shape(fields: ["ctx": "<ctx|whole>"])

    #expect(shape.json(.record(["ctx": .number(200_000)])) == .integer(200_000))
    #expect(shape.json(.record(["ctx": .number(0.5)])) == .number(0.5))
  }

  @Test
  func `of two rules of one length the key that sorts first wins`() {
    let value = DescriptionValue.record(["a": .record(["x": .integer(1)])])

    for _ in 0..<20 {
      let shape = Shape(fields: ["a.x": "named", "*.x": "starred"])
      #expect(shape.json(value) == .object(["a": .object(["starred": .integer(1)])]))
    }
  }

  @Test
  func `a set flag wins over a field of the same wire name`() {
    let shape = Shape(fields: ["hidesAlways": "always=false", "always": "always"])

    #expect(
      shape.json(.record(["hidesAlways": .bool(true), "always": .string("Forever")]))
        == .object(["always": .bool(false)]))
  }
}
