import TesseraWidgets
import Testing

@Suite struct `Hostile Markdown` {
  @Test(
    .timeLimit(.minutes(1)),
    arguments: [
      "[", "]", "*", "*a ", "*a_ ", "a**b", "~~a ", ">", "> a\n", "- ", "- a\n", "1. ",
      "`", "` `` ",
      "[a](", "[a](<b", "[a](b \"", "![", "![[]()", "[a][b] ", "[a]: b\n", "<", "a <!--",
      "a <?",
      "<a b=\"", "$", "$$a ", "\\(", "\\[a ", "$$\na\n\n", "&", "&a;", "|", "|a\n",
      "a\n=\n", "```\n",
      "a@", "a._", "www.", "www.:", "$$ a\n\n", "http://a ", "\t", "\n", "\\", "\u{301}",
      "\r", "\u{0}",
    ])
  func `a mark repeated without end is read in time`(_ mark: String) {
    expectLinearTime { size in
      String(repeating: mark, count: size / mark.utf8.count)
    }
  }

  @Test(.timeLimit(.minutes(1)), arguments: ["[", "![", "*a "])
  func `marks nested without end are read in time`(_ opener: String) {
    let closers = ["[": "](b)", "![": "](b)", "*a ": " a*"]
    let closer = closers[opener] ?? ""
    expectLinearTime { size in
      let count = size / (opener.utf8.count + closer.utf8.count)
      return String(repeating: opener, count: count) + "x"
        + String(repeating: closer, count: count)
    }
  }

  @Test(arguments: ["> ", "- ", "1. "])
  func `containers nest only so deep, and the marks further in are text`(_ mark: String) {
    let document = MarkdownDocument(String(repeating: mark, count: 1_000) + "end")
    var depth = 0
    var blocks = document.blocks
    while let block = blocks.first {
      switch block.content {
      case .list(let list): blocks = list.items[0].blocks
      case .quote(let inner): blocks = inner
      default: blocks = []
      }
      depth += 1
    }
    #expect(depth == 33)
  }

  @Test func `a wide table grows with its source and not with its columns`() {
    let source =
      String(repeating: "|a", count: 5_000) + "\n" + String(repeating: "|-", count: 5_000)
      + "\n"
      + String(repeating: "a\n", count: 5_000)
    guard case .table(let table) = MarkdownDocument(source).blocks.first?.content else {
      Issue.record("expected a table")
      return
    }
    #expect(table.header.count == 5_000)
    #expect(table.rows.allSatisfy { $0.count == 1 })
  }
}

/// Asserts that a source eight times as long takes about eight times as long to read.
/// Quadratic work takes 64 times as long, so the limit is well above what a busy machine
/// adds, and one attempt within it is enough.
private func expectLinearTime(
  _ source: (_ size: Int) -> String,
  sourceLocation: SourceLocation = #_sourceLocation
) {
  let short = source(12_500)
  let long = source(100_000)
  for isGrowing in [false, true] {
    func time(_ source: String) -> Duration {
      ContinuousClock().measure {
        _ = MarkdownDocument(source, isGrowing: isGrowing)
      }
    }
    let isLinear = (0..<3).contains { _ in
      time(long) < time(short) * 24 + .milliseconds(20)
    }
    #expect(isLinear, "growing: \(isGrowing)", sourceLocation: sourceLocation)
  }
}
