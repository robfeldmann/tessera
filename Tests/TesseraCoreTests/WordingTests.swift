import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraCore

/// A view that draws one word of the wording it is given.
private struct Running: View {
  var body: some View {
    EnvironmentReader { environment in
      TextRows(environment.wording.card.running)
    }
  }
}

struct WordingTests {
  @Test
  func `a wording with one word replaced keeps the others in English`() {
    var words = Wording()
    words.card.running = "Läuft"

    #expect(words.card.running == "Läuft")
    #expect(words.card.done == "Done")
    #expect(words.lines.more(12) == "12 more lines")
    #expect(Wording().card.running == "Running")
  }

  @Test
  func `a sentence gets its count, so its plural and word order are the program's`() {
    var words = Wording()
    words.lines.more = { $0 == 1 ? "noch eine Zeile" : "Zeilen, die noch folgen: \($0)" }

    #expect(words.lines.more(1) == "noch eine Zeile")
    #expect(words.lines.more(1_234) == "Zeilen, die noch folgen: 1234")
  }

  @Test
  func `wordings are equal while their words are, and a new function is a change`() {
    let english = Wording()
    var words = english
    words.card.running = "Läuft"
    #expect(words != english)
    words.card.running = "Running"
    #expect(words == english)

    var sentences = english
    sentences.lines.more = { "\($0)" }
    #expect(sentences != english)
    let copy = sentences
    #expect(copy == sentences)
  }

  @MainActor
  @Test
  func `the innermost wording is the one a view draws`() {
    var outer = Wording()
    outer.card.running = "outer"
    var inner = Wording()
    inner.card.running = "inner"
    let size = TerminalSize(columns: 5, rows: 1)
    let graph = ViewGraph(root: { Running().wording(inner).wording(outer) }, size: size)
    let buffer = withTestFrame(size: size) { graph.render(into: $0) }.buffer
    let drawn = (0..<size.columns).map { column in
      guard case .grapheme(let grapheme) = buffer[0, column].content else {
        return ""
      }
      return String(grapheme)
    }
    #expect(drawn.joined() == "inner")
  }
}
