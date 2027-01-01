import CustomDump
import Synchronization
import TesseraCore
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct JSONTextTests {
  private let reply = #"{"b": 1.50, "a": 2e3, "b": -0}"#

  @Test
  func `a text keeps its order, both of a repeated key and the spelling of its numbers`()
    throws
  {
    let tree = try JSON(text: reply).content.get()

    expectNoDifference(
      tree.nodes.dropFirst().map(\.key), [.name("b"), .name("a"), .name("b")])
    expectNoDifference(
      tree.nodes.dropFirst().map(\.value),
      [.number("1.50"), .number("2e3"), .number("-0")])
  }

  @Test
  func `a text is described by the value it holds, with a repeated key's last value`() {
    let json = JSON(text: #"{"b": 1, "a": [true, null, "x", 2.5], "b": 3}"#).expanded(
      depth: 1)

    expectNoDifference(
      json.value,
      .object([
        "a": .array([.bool(true), .null, .string("x"), .number(2.5)]),
        "b": .integer(3),
      ]))
    expectNoDifference(
      json.viewDescription,
      JSON(json.value).expanded(depth: 1).viewDescription)
  }

  @Test
  func `a number too large for any value of Swift's is described as null`() {
    expectNoDifference(JSON(text: "[1e999]").value, .array([.null]))
  }

  @Test
  func `a text that is not JSON has no tree and is described as a string`() {
    let json = JSON(text: "{\"a\": ")

    #expect(throws: JSONTree.Failure.self) { try json.content.get() }
    expectNoDifference(json.value, .string("{\"a\": "))
  }

  @Test
  func `a byte order mark at the start of a text is skipped`() throws {
    let json = JSON(text: "\u{FEFF}[1]")

    expectNoDifference(try json.content.get().nodes.map(\.value), [.array, .number("1")])
    expectNoDifference(json.value, .array([.integer(1)]))
    #expect {
      try JSON(text: "\u{FEFF}x").content.get()
    } throws: { error in
      let failure = error as? JSONTree.Failure
      return failure?.offset == 3 && failure?.column == 1
    }
  }

  @Test
  func `a value set on a tree of a text takes its place`() throws {
    var json = JSON(text: reply)
    json.value = .array([.integer(1)])

    expectNoDifference(try json.content.get().nodes.map(\.value), [.array, .number("1")])
  }

  @Test
  func `a body that runs again parses only a text of other bytes`() {
    let parses = Parses()
    let count: @Sendable () -> Void = { parses.add() }
    JSON.$onParse.withValue(count) {
      var text = "[\"\u{E9}\"]"
      let graph = ViewGraph(
        root: { JSON(text: text) }, size: TerminalSize(columns: 20, rows: 4))
      func described() -> DescriptionValue? {
        graph.layoutIfNeeded()
        return graph.diagnostics.nodes.compactMap(\.viewDescription)
          .first { $0.role == "json" }?.props["value"]
      }

      expectNoDifference(described(), .list([.string("\u{E9}")]))
      graph.update()
      expectNoDifference(described(), .list([.string("\u{E9}")]))
      expectNoDifference(parses.count, 1)

      // Equal as a `String`, written in other bytes.
      text = "[\"e\u{301}\"]"
      graph.update()
      guard case .list(let items)? = described(), case .string(let item)? = items.first
      else {
        Issue.record("no list of a string")
        return
      }
      expectNoDifference(Array(item.utf8), Array("e\u{301}".utf8))
      expectNoDifference(parses.count, 2)
    }
  }
}

private final class Parses: Sendable {
  private let total = Mutex(0)

  var count: Int { total.withLock { $0 } }

  func add() {
    total.withLock { $0 += 1 }
  }
}
