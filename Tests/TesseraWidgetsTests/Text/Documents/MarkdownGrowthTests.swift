import TesseraWidgets
import Testing

/// Source with every block and form of span, which grows one scalar at a time.
private let sample = #"""
  # Trip *plan*

  Leave **early**, see [the map](map.html "Map") and `pack.txt`,
  or ask <https://trains.example>. Paid $x_1$ so far.\
  ~~Old route~~ ![photo](p.png) &copy; [notes]

  Second title
  ---

  - Bring
    1. boots
    2. a ~~coat~~

  - [ ] Book *rooms*
  - [x] Tickets

  > [!WARNING]
  > Snow > 1 m
  > > quoted

  ```sh
  ls -l | wc
  ```

      indented

      code

  Fares
  2. Day | Cost
  |:-------|-----:|
  | Mon | 3 |

  $$
  a^2
  $$

  <div>
  html
  </div>

  ***

  [notes]: notes.md
  ![end](e.png)
  """#

@Suite struct `Markdown that grows` {
  @Test(arguments: ["\n", "\r\n"])
  func `a reader that goes on agrees with one that starts over`(_ lineBreak: String) {
    var reader = MarkdownReader()
    for source in prefixes(of: sample.replacing("\n", with: lineBreak)) {
      reader.read(source, isGrowing: true)
      guard reader.document == MarkdownDocument(source, isGrowing: true) else {
        Issue.record("differs after \(source.suffix(20).debugDescription)")
        return
      }
    }
    reader.read(sample)
    #expect(reader.document == MarkdownDocument(sample))
  }

  @Test func `a finished block never changes`() {
    let source = sample.replacing("[notes]: notes.md\n", with: "")
    var reader = MarkdownReader()
    var finished: ArraySlice<MarkdownBlock> = []
    for source in prefixes(of: source) {
      reader.read(source, isGrowing: true)
      let blocks = reader.document.blocks[..<reader.document.finishedCount]
      guard blocks.starts(with: finished) else {
        Issue.record("changes after \(source.suffix(20).debugDescription)")
        return
      }
      finished = blocks
    }
    #expect(finished.count > 10)
  }

  @Test func `a source that changes before its end is read again`() {
    var reader = MarkdownReader()
    reader.read("# One\n\nText\n\nMore", isGrowing: true)
    reader.read("# Two\n\nText", isGrowing: true)
    #expect(reader.document == MarkdownDocument("# Two\n\nText", isGrowing: true))
    reader.read("", isGrowing: true)
    #expect(reader.document == MarkdownDocument())
  }

  @Test(arguments: [
    ("Intro\n- one\n", "Intro\nand more"),
    ("Intro\n- one\n", "Intro\n---\n\nBody"),
    ("[a]: /x\nHead\n|-|\n", "[a]\n\n[a]: /y\n\n"),
  ])
  func `a source that changes after its finished blocks is read again`(
    _ first: String, _ second: String
  ) {
    var reader = MarkdownReader()
    reader.read(first, isGrowing: true)
    reader.read(second, isGrowing: true)
    #expect(reader.document == MarkdownDocument(second, isGrowing: true))
  }

  @Test(arguments: [
    ("a\n$$\nx\n", "\n"),
    ("$$\n# T\n\\[\nb $$ c\n", "\\]\n\n"),
  ])
  func `a formula without an end reads the same when more follows`(
    _ first: String, _ rest: String
  ) {
    var reader = MarkdownReader()
    reader.read(first, isGrowing: true)
    reader.read(first + rest, isGrowing: true)
    #expect(reader.document == MarkdownDocument(first + rest, isGrowing: true))
  }

  @Test func `emphasis left open inside a link ends with the link`() {
    assertOutline("See [the *map](m.md) for more, ok", isGrowing: true) {
      """
      -- provisional
      0..<1 paragraph
        "See "
        link 0 <m.md> "the *map"
        " for more, ok"
      """
    }
  }

  @Test func `an escaped mark at the end does not wait`() {
    assertOutline(#"2 \*"#, isGrowing: true) {
      """
      -- provisional
      0..<1 paragraph: "2 *"
      """
    }
  }

  @Test func `a definition reaches the finished blocks that name it`() {
    var reader = MarkdownReader()
    reader.read("See [notes]\n\nText\n", isGrowing: true)
    reader.read("See [notes]\n\nText\n\n[notes]: n.md\n\n", isGrowing: true)
    #expect(
      reader.document.outline == """
        0..<1 paragraph
          "See "
          link 0 <n.md> "notes"
        2..<3 paragraph: "Text"
        """)
  }

  @Test func `the last block is provisional until a line ends it`() {
    #expect(MarkdownDocument("One\n\nTwo\n", isGrowing: true).finishedCount == 1)
    #expect(MarkdownDocument("One\n\nTwo\n\n", isGrowing: true).finishedCount == 2)
    #expect(MarkdownDocument("One\n\nTwo\n").finishedCount == 2)
  }

  @Test func `emphasis and code without an end reach to the end`() {
    assertOutline("Now **very *much", isGrowing: true) {
      """
      -- provisional
      0..<1 paragraph
        "Now "
        strong "very "
        em strong "much"
      """
    }
    assertOutline("Run `ls -", isGrowing: true) {
      """
      -- provisional
      0..<1 paragraph
        "Run "
        code "ls -"
      """
    }
    assertOutline("Now ~~gone", isGrowing: true) {
      """
      -- provisional
      0..<1 paragraph
        "Now "
        struck "gone"
      """
    }
  }

  @Test func `marks at the very end wait for what follows`() {
    assertOutline("Now **very*", isGrowing: true) {
      """
      -- provisional
      0..<1 paragraph
        "Now "
        strong "very"
      """
    }
    assertOutline("Now **", isGrowing: true) {
      """
      -- provisional
      0..<1 paragraph: "Now"
      """
    }
    assertOutline("Title\n--", isGrowing: true) {
      """
      -- provisional
      0..<1 paragraph: "Title"
      """
    }
    assertOutline("```\nls\n``", isGrowing: true) {
      """
      -- provisional
      0..<2 code ``` unclosed info "" "ls"
      """
    }
  }

  @Test func `a link whose address is on its way has none yet`() {
    assertOutline("See [the *map*](http://maps.exa", isGrowing: true) {
      """
      -- provisional
      0..<1 paragraph
        "See "
        link 0 <?> "the "
        em link 0 <?> "map"
      """
    }
    assertOutline("See ![the map](ma", isGrowing: true) {
      """
      -- provisional
      0..<1 paragraph
        "See "
        image "the map" <?>
      """
    }
    assertOutline("See [the ma", isGrowing: true) {
      """
      -- provisional
      0..<1 paragraph: "See [the ma"
      """
    }
  }

  @Test func `a paragraph waits for the table that takes its last line`() {
    assertOutline("Fares\n2. a\n|-|\n|1|\n", isGrowing: true) {
      """
      -- provisional
      0..<1 paragraph: "Fares"
      1..<4 table none
        "2. a"
        "1"
      """
    }
    assertOutline("Fares\n2. a\n|-|\n|1|\n\n", isGrowing: true) {
      """
      0..<1 paragraph: "Fares"
      1..<4 table none
        "2. a"
        "1"
      """
    }
  }

  @Test func `an unclosed fence is open while its block is the last`() {
    #expect(MarkdownDocument("```\nls\n", isGrowing: true).isFenceOpen)
    #expect(MarkdownDocument("> ```\n> ls", isGrowing: true).isFenceOpen)
    #expect(!MarkdownDocument("> ```\n> ls\n\ntext", isGrowing: true).isFenceOpen)
  }
}

/// Every beginning of `source`, a scalar longer each time.
private func prefixes(of source: String) -> some Sequence<String> {
  source.unicodeScalars.indices.lazy.map { String(source.unicodeScalars[...$0]) }
}
