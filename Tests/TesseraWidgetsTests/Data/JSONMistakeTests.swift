import CustomDump
import Foundation
@_spi(Kinds) import TesseraCore
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A text with a comma missing after its third line.
private let tide = """
  {
    "name": "Skerry Point",
    "tide": 1.8
    "lamp": null
  }
  """

/// Where `text` stops being JSON, and why.
private func mistake(_ text: String) -> String {
  do {
    _ = try JSONTree(text: text)
    return "valid"
  } catch {
    return "\(error.line):\(error.column) \(error.reason)"
  }
}

/// What the view gives its code to draw of a text that is not JSON.
private func excerpt(of text: String) -> (text: String, column: Int) {
  do {
    _ = try JSONTree(text: text)
    return (text, 0)
  } catch {
    return error.excerpt(of: text, mark: "…")
  }
}

/// A `json` view of a text that can be replaced.
@MainActor
private final class MistakeApp: @MainActor Application {
  var text: String

  var body: some View { JSON(text: text) }

  init(_ text: String) {
    self.text = text
  }

  func apply(_ event: InputEvent) {}
}

/// The rows a graph draws, without the empty ones at its end.
@MainActor
private func rows(of graph: ViewGraph, columns: Int = 40, rows: Int = 8) -> String {
  var lines = drawnText(of: graph, columns: columns, rows: rows)
    .split(separator: "\n", omittingEmptySubsequences: false)
  while lines.last?.isEmpty == true {
    lines.removeLast()
  }
  return lines.joined(separator: "\n")
}

@MainActor
private func graph(
  _ app: MistakeApp, columns: Int = 40, rows: Int = 8, charset: Charset = .unicode
) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body.environment(\.charset, charset) },
    size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func press(_ code: KeyCode, _ app: MistakeApp, _ graph: ViewGraph) {
  Step.run(app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct JSONMistakeTests {
  @Test(arguments: [
    (tide, "3:14 commaMissing"),
    ("[1 2]", "1:3 commaMissing"),
    ("{\"a\": \"b\" \"c\": 1}", "1:10 commaMissing"),
    ("[1,]", "1:3 commaExtra"),
    ("{\"a\": 1,\n}", "1:8 commaExtra"),
    ("[1,,2]", "1:4 commaExtra"),
    ("[,1]", "1:2 commaExtra"),
    ("{,}", "1:2 commaExtra"),
    ("{\"a\": \"b}", "1:10 quoteMissing"),
    ("{\"a\": \"b,\n\"c\": 1}", "1:10 quoteMissing"),
    ("[\"a\r\n]", "1:4 quoteMissing"),
    ("{a\": 1}", "1:2 quoteMissing"),
    ("{'a': 1}", "1:2 quoteMissing"),
    ("['a']", "1:2 quoteMissing"),
    ("{\"a\": }", "1:6 valueMissing"),
    ("{\"a\": , \"b\": 1}", "1:6 valueMissing"),
    ("{\"a\" 1}", "1:5 colonMissing"),
    ("{\"a\": [1, 2", "1:12 unclosed"),
    ("[1,\n\n", "1:4 unclosed"),
    ("{\"a\":", "1:6 unclosed"),
    ("[1, 2}", "1:6 bracketMismatch"),
    ("[{\"a\": 1]", "1:9 bracketMismatch"),
    ("{\"a\": [1]], \"b\": 2}", "1:10 bracketMismatch"),
    ("[1, {\"a\": 2}}, 3]", "1:13 bracketMismatch"),
    ("[}", "1:2 bracketMismatch"),
    ("{\"a\": 1\n n: 2}", "1:8 commaMissing"),
    ("{\"a\": 1\n b: 2}", "1:8 commaMissing"),
    ("{\"a\": 1\n 'b': 2}", "1:8 commaMissing"),
    ("{\"a\"\n\n  1}", "1:5 colonMissing"),
    ("{\"a\":\n}", "1:6 valueMissing"),
    ("[\n  1,\n  2\n}", "4:1 bracketMismatch"),
    ("{} {}", "1:4 textAfterEnd"),
    ("\"a\": 1", "1:4 textAfterEnd"),
    ("[hello]", "1:2 notAValue"),
    ("{\"a\": 01}", "1:7 notAValue"),
    ("[1.]", "1:2 notAValue"),
    ("[nulls]", "1:2 notAValue"),
    ("tru", "1:1 notAValue"),  // codespell:ignore tru
    ("}", "1:1 notAValue"),
    ("[1 // no]", "1:4 unexpected"),
    ("[\"a\u{01}\"]", "1:4 unexpected"),
    ("[\"\\q\"]", "1:4 unexpected"),
    ("\n \t\r\n", "1:1 blank"),
    ("\u{FEFF}[1 2]", "1:3 commaMissing"),
    ("[\n\t\"é漢\" 1]", "2:6 commaMissing"),
  ])
  func `the first mistake has a reason, a line and a column`(
    text: String, expected: String
  ) {
    expectNoDifference(mistake(text), expected)
  }

  @Test
  func `the reader finds a mistake in exactly the texts that are not JSON`() throws {
    let pieces = [
      "{", "}", "[", "]", ",", ":", "\"", "a", "1", "0", "-", ".", "e", "+", " ", "\n",
      "true", "null", "\\", "\"k\":", "\"v\"",
    ]
    let string = try Regex(#""(\\.|[^"\\])*""#)
    var generator = SeededGenerator(seed: 2_026)
    var valid = 0
    for _ in 0..<60_000 {
      let count = Int.random(in: 1...9, using: &generator)
      let text = (0..<count)
        .map { _ in pieces.randomElement(using: &generator) ?? "" }.joined()
      // Foundation forgives a comma before a closing bracket, which JSON does not have.
      // Inside a string the two characters are only text.
      let bare = text.replacing(string, with: "0").filter { !$0.isWhitespace }
      let isForgiven = bare.contains(",]") || bare.contains(",}")
      let isJSON =
        !isForgiven
        && (try? JSONSerialization.jsonObject(
          with: Data(text.utf8), options: .fragmentsAllowed)) != nil
      let found = mistake(text)
      #expect((found == "valid") == isJSON, "\(text.debugDescription): \(found)")
      valid += isJSON ? 1 : 0
    }
    // Enough of both, or the check says nothing.
    #expect(valid > 300)
  }

  @Test
  func `the message stands over the text with the wrong line marked`() {
    expectNoDifference(
      rows(of: graph(MistakeApp(tide))),
      """
      ✘ Line 3, column 14: a comma is missing

      1 │ {
      2 │   "name": "Skerry Point",
      3 ▌   "tide": 1.8
      4 │   "lamp": null
      5 │ }
      """)
  }

  @Test
  func `in ASCII the mark and the line still say where`() {
    expectNoDifference(
      rows(of: graph(MistakeApp(tide), charset: .ascii)),
      """
      [!!] Line 3, column 14: a comma is
           missing

      1 | {
      2 |   "name": "Skerry Point",
      3 >   "tide": 1.8
      4 |   "lamp": null
      5 | }
      """)
  }

  @Test
  func `a long text starts with the wrong line in view and scrolls`() {
    let app = MistakeApp(
      "[\n" + (1...40).map { "  \($0)," }.joined(separator: "\n") + "\n  nope\n]")
    let graph = graph(app)
    #expect(rows(of: graph).contains("42 ▌   nope"))

    press(.tab, app, graph)
    press(.home, app, graph)
    #expect(rows(of: graph).contains(" 1 │ ["))
    #expect(!rows(of: graph).contains("nope"))
  }

  @Test
  func `a mistake far along a long line is brought into view sideways`() {
    let app = MistakeApp("[" + String(repeating: "10, ", count: 60) + "oops]")
    #expect(rows(of: graph(app)).contains("oops"))
  }

  @Test
  func `a mistake past the bytes a line shows is cut out of its line`() {
    let text = "[" + String(repeating: "10, ", count: 2_000) + "oops]"
    let drawn = rows(of: graph(MistakeApp(text)))
    #expect(drawn.hasPrefix("✘ Line 1, column 8,002: not a value"))
    #expect(drawn.contains("10, oops]"))
    #expect(JSON(text: text).copyableText == text)
  }

  @Test
  func `a mistake at the end of a long line is in view with the cut before it marked`() {
    let text = "[" + String(repeating: "10, ", count: 2_000) + "20"
    let app = MistakeApp(text)
    #expect(rows(of: graph(app)).contains("10, 20"))

    let excerpt = excerpt(of: text)
    #expect(excerpt.text.hasPrefix("…"))
    #expect(excerpt.text.hasSuffix("10, 20"))
  }

  @Test(arguments: ["漢", "e\u{301}", "👩‍👩‍👧"])
  func `a long line is cut between whole characters`(character: String) {
    for shift in ["", "a", "ab", "abc"] {
      let filler = String(repeating: character, count: 3_000)
      let text = "[\"" + shift + filler + "\" oops \"" + filler + "\"]"
      let excerpt = excerpt(of: text)

      #expect(excerpt.text.hasPrefix("…"))
      #expect(excerpt.text.hasSuffix("…"))
      #expect(excerpt.text.utf8.count <= CodeState.lineByteLimit)
      #expect(Set(excerpt.text).subtracting(Set(text)) == ["…"])
      #expect(Array(excerpt.text).dropFirst(excerpt.column - 2).first == "\"")
    }
  }

  @Test
  func `the letter keys move the text as the arrows do`() {
    let app = MistakeApp(
      "[\n" + (1...40).map { "  \($0)," }.joined(separator: "\n") + "\n  nope\n]")
    let graph = graph(app)
    press(.tab, app, graph)

    press(.character("g"), app, graph)
    #expect(rows(of: graph).contains(" 1 │ ["))
    press(.character("j"), app, graph)
    #expect(!rows(of: graph).contains(" 1 │ ["))
    press(.character("k"), app, graph)
    #expect(rows(of: graph).contains(" 1 │ ["))
    press(.character("G"), app, graph)
    #expect(rows(of: graph).contains("43 │ ]"))
  }

  @Test
  func `the wrong line stays in view as rows are taken away until a person scrolls`() {
    let app = MistakeApp(
      "[\n" + (1...40).map { "  \($0)," }.joined(separator: "\n") + "\n  nope\n]")
    let graph = graph(app, rows: 60)
    #expect(rows(of: graph, rows: 60).contains("42 ▌   nope"))

    graph.resize(to: TerminalSize(columns: 40, rows: 8))
    graph.layoutIfNeeded()
    #expect(rows(of: graph).contains("42 ▌   nope"))

    press(.tab, app, graph)
    press(.home, app, graph)
    graph.resize(to: TerminalSize(columns: 40, rows: 6))
    graph.layoutIfNeeded()
    #expect(rows(of: graph, rows: 6).contains(" 1 │ ["))
  }

  @Test
  func `a text turns valid and back while it is shown`() {
    let app = MistakeApp(tide)
    let graph = graph(app)

    app.text = #"{"tide": 1.8}"#
    press(.down, app, graph)
    #expect(rows(of: graph) == "▌   tide  1.8")

    app.text = tide
    press(.down, app, graph)
    #expect(rows(of: graph).hasPrefix("✘ Line 3"))
    #expect(rows(of: graph).contains("3 ▌"))
  }

  @Test
  func `a text of blanks draws nothing and takes no key`() {
    let app = MistakeApp(" \n")
    let graph = graph(app)
    press(.tab, app, graph)

    expectNoDifference(rows(of: graph), "")
    #expect(graph.keyDeclarations().isEmpty)
    #expect(JSON(text: " \n").copyableText.isEmpty)
  }
}

/// Numbers that are the same on every run.
private struct SeededGenerator: RandomNumberGenerator {
  var state: UInt64

  init(seed: UInt64) {
    state = seed
  }

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var mixed = state
    mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
    mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
    return mixed ^ (mixed >> 31)
  }
}
