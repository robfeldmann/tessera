import TesseraWidgets
import Testing

@Suite struct `Hostile Markdown` {
  /// The reader is linear, so these take milliseconds; quadratic work would take minutes.
  @Test(
    .timeLimit(.minutes(1)),
    arguments: [
      "[", "]", "*", "*a ", "*a_ ", "a**b", "~~a ", ">", "> a\n", "- ", "- a\n", "1. ",
      "`", "` `` ",
      "[a](", "[a](<b", "[a](b \"", "![", "![[]()", "[a][b] ", "[a]: b\n", "<", "a <!--",
      "a <?",
      "<a b=\"", "$", "$$a ", "\\(", "\\[a ", "$$\na\n\n", "&", "&a;", "|", "|a\n",
      "a\n=\n", "```\n",
      "a@", "a._", "www.", "http://a ", "\t", "\n", "\\", "\u{301}", "\r", "\u{0}",
    ])
  func `a mark repeated without end is read in time`(_ mark: String) {
    let source = String(repeating: mark, count: 100_000 / mark.utf8.count)
    for isGrowing in [false, true] {
      let document = MarkdownDocument(source, isGrowing: isGrowing)
      #expect(document.finishedCount <= document.blocks.count)
    }
  }

  @Test(.timeLimit(.minutes(1)), arguments: ["[", "![", "*a "])
  func `marks nested without end are read in time`(_ opener: String) {
    let closers = ["[": "](b)", "![": "](b)", "*a ": " a*"]
    let count = 20_000
    let source =
      String(repeating: opener, count: count) + "x"
      + String(repeating: closers[opener] ?? "", count: count)
    #expect(MarkdownDocument(source).blocks.count == 1)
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
