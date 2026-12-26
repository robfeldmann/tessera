import TesseraWidgets
import Testing

@Suite struct `Markdown blocks` {
  @Test func `headings open with marks or stand above an underline`() {
    assertOutline(
      """
      # Release notes
      ###### Smallest ##
      ####### Seven marks are text

      Upgrade
      steps
      ---
      Title
      ===
      """
    ) {
      """
      0..<1 heading 1: "Release notes"
      1..<2 heading 6: "Smallest"
      2..<3 paragraph: "####### Seven marks are text"
      4..<7 heading 2
        "Upgrade"
        /soft/
        "steps"
      7..<9 heading 1: "Title"
      """
    }
  }

  @Test func `paragraphs join lines and end at a blank one`() {
    assertOutline("First line\n  second line\n\n\nAnother") {
      """
      0..<2 paragraph
        "First line"
        /soft/
        "second line"
      4..<5 paragraph: "Another"
      """
    }
  }

  @Test func `lists keep their number, their nesting and their gaps`() {
    assertOutline(
      """
      3. Pack
      4. Ship
         - by air
         - by sea

           Two weeks.
      - Return

      - Refund
      + Other bullet
      """
    ) {
      """
      0..<6 list numbered from 3
        0..<1 item
          0..<1 paragraph: "Pack"
        1..<6 item
          1..<2 paragraph: "Ship"
          2..<6 list bulleted, loose
            2..<3 item
              2..<3 paragraph: "by air"
            3..<6 item
              3..<4 paragraph: "by sea"
              5..<6 paragraph: "Two weeks."
      6..<9 list bulleted, loose
        6..<7 item
          6..<7 paragraph: "Return"
        8..<9 item
          8..<9 paragraph: "Refund"
      9..<10 list bulleted
        9..<10 item
          9..<10 paragraph: "Other bullet"
      """
    }
  }

  @Test func `task items say whether their box is ticked`() {
    assertOutline(
      "- [x] Pay rent\n- [ ] Water *plants*\n- [y] no box\n1. [X] numbered\n- [ ]"
    ) {
      """
      0..<3 list bulleted
        0..<1 item done
          0..<1 paragraph: "Pay rent"
        1..<2 item open
          1..<2 paragraph
            "Water "
            em "plants"
        2..<3 item
          2..<3 paragraph: "[y] no box"
      3..<4 list numbered from 1
        3..<4 item done
          3..<4 paragraph: "numbered"
      4..<5 list bulleted
        4..<5 item
          4..<5 paragraph: "[ ]"
      """
    }
  }

  @Test func `the text of a task starts after its box, on that line or the next`() {
    assertOutline("- [ ]  one\n- [x] \n  two") {
      """
      0..<3 list bulleted
        0..<1 item open
          0..<1 paragraph: "one"
        1..<3 item done
          2..<3 paragraph: "two"
      """
    }
  }

  @Test func `quotes nest and go on without their marks`() {
    assertOutline("> Outer\nstill outer\n> > Inner\n>\n> - point\n\nAfter") {
      """
      0..<5 quote
        0..<2 paragraph
          "Outer"
          /soft/
          "still outer"
        2..<3 quote
          2..<3 paragraph: "Inner"
        4..<5 list bulleted
          4..<5 item
            4..<5 paragraph: "point"
      6..<7 paragraph: "After"
      """
    }
  }

  @Test(arguments: MarkdownCalloutCase.all)
  func `a quote with a callout mark is a callout`(_ example: MarkdownCalloutCase) {
    #expect(
      MarkdownDocument("> [!\(example.word)]\n> Body").outline
        == "0..<2 callout \(example.callout)\n  1..<2 paragraph: \"Body\"")
  }

  @Test func `a callout mark needs a word it knows and a line of its own`() {
    assertOutline(
      "> [!NOPE]\n> Body\n\n> [!TIP] Body\n\n> [!TIP]\n\n> [!TIP]\n>\n> - Point"
    ) {
      """
      0..<2 quote
        0..<2 paragraph
          "[!NOPE]"
          /soft/
          "Body"
      3..<4 quote
        3..<4 paragraph: "[!TIP] Body"
      5..<6 callout tip
      7..<10 callout tip
        9..<10 list bulleted
          9..<10 item
            9..<10 paragraph: "Point"
      """
    }
  }

  @Test func `fenced code keeps its text, its language and its marks`() {
    assertOutline(
      """
      ```swift title="Demo"
      let a = *1*

        <b>
      ```
      ~~~~
      ~~~
      ~~~~
        ```
        stripped
          kept
        ```
      """
    ) {
      #"""
      0..<5 code ``` info "swift title=\"Demo\"" "let a = *1*\n\n  <b>"
      5..<8 code ~~~~ info "" "~~~"
      8..<12 code ``` info "" "stripped\n  kept"
      """#
    }
    #expect(MarkdownCode("a", fence: .init(info: "swift title")).language == "swift")
    #expect(MarkdownCode("a", fence: .init()).language == nil)
  }

  @Test func `a fence that nothing closes ends with the block around it`() {
    assertOutline("> ```\n> code\n\ntext\n\n```\nto the end\n") {
      """
      0..<2 quote
        0..<2 code ``` unclosed info "" "code"
      3..<4 paragraph: "text"
      5..<7 code ``` unclosed info "" "to the end"
      """
    }
    #expect(MarkdownDocument("```\nto the end\n").isFenceOpen)
    #expect(!MarkdownDocument("```\ncode\n```").isFenceOpen)
  }

  @Test func `indented code keeps blank lines between its lines`() {
    assertOutline("    one\n\n      two\n\n\ntext\n    still text") {
      #"""
      0..<3 code indented "one\n\n  two"
      5..<7 paragraph
        "text"
        /soft/
        "still text"
      """#
    }
  }

  @Test func `tables align their columns and keep the cells a row has`() {
    assertOutline(
      """
      Prices
      | Item | Left | Centre | Right |
      |------|:-----|:------:|------:|
      | *Tea* | `a\\|b` | c \\| d | 4 | extra |
      | short |
      no pipes

      After
      """
    ) {
      """
      0..<1 paragraph: "Prices"
      1..<6 table none, leading, center, trailing
        "Item" | "Left" | "Centre" | "Right"
        em "Tea" | code "a|b" | "c | d" | "4"
        "short"
        "no pipes"
      7..<8 paragraph: "After"
      """
    }
  }

  @Test func `a line of dashes with another number of cells is no table`() {
    assertOutline("a | b\n--- | --- | ---\n\na | b\n---") {
      """
      0..<2 paragraph
        "a | b"
        /soft/
        "--- | --- | ---"
      3..<5 heading 2: "a | b"
      """
    }
  }

  @Test func `a list item is no line below a header`() {
    assertOutline("a | b\n- | -") {
      """
      0..<1 paragraph: "a | b"
      1..<2 list bulleted
        1..<2 item
          1..<2 paragraph: "| -"
      """
    }
  }

  @Test func `a table cell that names a severity says which`() {
    let table = MarkdownDocument("|a|b|c|\n|-|-|-|\n|High|low risk|**medium**|").blocks[0]
    guard case .table(let table) = table.content else {
      Issue.record("expected a table")
      return
    }
    #expect(table.rows[0].map(\.severity) == [.high, nil, .medium])
  }

  @Test func `rules are three marks or more with nothing else`() {
    assertOutline("***\n- - -\n___\n--\n_ _ _ x") {
      """
      0..<1 rule
      1..<2 rule
      2..<3 rule
      3..<5 paragraph
        "--"
        /soft/
        "_ _ _ x"
      """
    }
  }

  @Test func `an image alone in a paragraph is a block`() {
    assertOutline(
      "![A *red* door](door.png \"Front\")\n\nSee ![it](a.png)\n\n[![x](a.png)](b)"
    ) {
      """
      0..<1 image "A red door" <door.png "Front">
      2..<3 paragraph
        "See "
        image "it" <a.png>
      4..<5 paragraph: link 0 <b> image "x" <a.png>
      """
    }
  }

  @Test func `raw HTML keeps its source`() {
    assertOutline(
      "<div class=\"a\">\n*not read*\n</div>\n\n<!-- one\n\ntwo -->\ntext <b>bold</b>"
    ) {
      #"""
      0..<3 html "<div class=\"a\">\n*not read*\n</div>"
      4..<7 html "<!-- one\n\ntwo -->"
      7..<8 paragraph
        "text "
        html "<b>"
        "bold"
        html "</b>"
      """#
    }
  }

  @Test func `formulas keep their source and their delimiters`() {
    assertOutline(
      #"""
      $$
      a_1 * b_2
      $$
      \[ x^2 \]

      \begin{align}
      a &= b
      \end{align}

      Costs
      $$ x + y $$
      """#
    ) {
      #"""
      0..<3 math "$$\na_1 * b_2\n$$"
      3..<4 math "\\[ x^2 \\]"
      5..<8 math "\\begin{align}\na &= b\n\\end{align}"
      9..<10 paragraph: "Costs"
      10..<11 math "$$ x + y $$"
      """#
    }
  }

  @Test func `a formula that a blank line cuts off is a paragraph`() {
    assertOutline("$$\na\n\nb\n$$") {
      """
      0..<2 paragraph
        "$$"
        /soft/
        "a"
      3..<5 paragraph
        "b"
        /soft/
        "$$"
      """
    }
  }

  @Test func `blocks after a formula without an end are read as usual`() {
    assertOutline("$$ is the sum\n# Title\n- item\n```sh\nls\n\npwd\n```\n\n# Next\n") {
      #"""
      0..<1 paragraph: "$$ is the sum"
      1..<2 heading 1: "Title"
      2..<3 list bulleted
        2..<3 item
          2..<3 paragraph: "item"
      3..<8 code ``` info "sh" "ls\n\npwd"
      9..<10 heading 1: "Next"
      """#
    }
    assertOutline("$$\n# Title\n\nText") {
      """
      0..<1 paragraph: "$$"
      1..<2 heading 1: "Title"
      3..<4 paragraph: "Text"
      """
    }
    assertOutline("$$\na $$ b\n- item") {
      """
      0..<2 paragraph
        math "$$ a $$"
        " b"
      2..<3 list bulleted
        2..<3 item
          2..<3 paragraph: "item"
      """
    }
  }

  @Test func `the line that cuts a formula off may start another`() {
    assertOutline("> $$\n$$\nx\n$$") {
      #"""
      0..<1 quote
        0..<1 paragraph: "$$"
      1..<4 math "$$\nx\n$$"
      """#
    }
  }

  @Test func `what is above a formula without an end goes on`() {
    assertOutline("Costs\n$$\nmore\n\nText") {
      """
      0..<3 paragraph
        "Costs"
        /soft/
        "$$"
        /soft/
        "more"
      4..<5 paragraph: "Text"
      """
    }
    assertOutline("> - Costs\n$$\nmore\n\nText") {
      """
      0..<3 quote
        0..<3 list bulleted
          0..<3 item
            0..<3 paragraph
              "Costs"
              /soft/
              "$$"
              /soft/
              "more"
      4..<5 paragraph: "Text"
      """
    }
    assertOutline("a | b\n--|--\n$$\n\nText") {
      """
      0..<3 table none, none
        "a" | "b"
        "$$"
      4..<5 paragraph: "Text"
      """
    }
  }

  @Test func `a tab reaches to the next multiple of four columns`() {
    assertOutline("- a\n\n\tb\n\n-\t\tcode\n\n1.\ta\n\n\t  b") {
      """
      0..<5 list bulleted, loose
        0..<3 item
          0..<1 paragraph: "a"
          2..<3 paragraph: "b"
        4..<5 item
          4..<5 code indented "  code"
      6..<9 list numbered from 1, loose
        6..<9 item
          6..<7 paragraph: "a"
          8..<9 paragraph: "b"
      """
    }
  }

  @Test func `an empty item and an unknown tag do not end a paragraph`() {
    assertOutline("a\n*\n1.\nb\n<b>\n") {
      """
      0..<5 paragraph
        "a"
        /soft/
        "*"
        /soft/
        "1."
        /soft/
        "b"
        /soft/
        html "<b>"
      """
    }
  }

  @Test func `an item that starts with a blank line holds nothing after it`() {
    assertOutline("-\n\n  text\n\n-\n  text") {
      """
      0..<1 list bulleted
        0..<1 item
      2..<3 paragraph: "text"
      4..<6 list bulleted
        4..<6 item
          5..<6 paragraph: "text"
      """
    }
  }

  @Test func `a byte order mark is no text`() {
    assertOutline("\u{FEFF}# Title") {
      """
      0..<1 heading 1: "Title"
      """
    }
  }

  @Test func `a diagram is code in its language`() {
    #expect(
      MarkdownDocument("```mermaid\ngraph TD\n```").outline
        == #"0..<3 code ``` info "mermaid" "graph TD""#)
  }

  @Test func `definitions draw nothing and count anywhere`() {
    assertOutline(
      "[Guide] and [the api][API]\n\n[guide]: /g 'Read me'\n[api]: <a b>\n\n> [api]: /no"
    ) {
      """
      0..<1 paragraph
        link 0 </g "Read me"> "Guide"
        " and "
        link 1 <a b> "the api"
      5..<6 quote
      """
    }
  }

  @Test func `headings are listed from quotes and items too`() {
    let document = MarkdownDocument("# One\n> ## Two\n\n- ### Three\n\nText")
    #expect(document.headings.map(\.lines) == [0..<1, 1..<2, 3..<4])
  }

  @Test func `every kind of line break counts as one line`() {
    #expect(
      MarkdownDocument("# a\r\n\r\nb\r\rc\n").blocks.map(\.lines) == [
        0..<1, 2..<3, 4..<5,
      ])
  }

  @Test(arguments: ["", " ", "\n\n", "\t\r\n"])
  func `source without text has no blocks`(_ source: String) {
    #expect(MarkdownDocument(source) == MarkdownDocument())
  }

  @Test func `controls never come out of code, prose, addresses or HTML`() {
    assertOutline(
      """
      a\u{1B}[31mb\tc

      ```\u{7}
      \u{1B}x\ty
      ```

      [a](b\u{9B}c)

      <div>\u{0}

      &#27; &#x9b;
      """
    ) {
      #"""
      0..<1 paragraph: "a�[31mb c"
      2..<5 code ``` info "�" "�x\ty"
      6..<7 paragraph: link 0 <b�c> "a"
      8..<9 html "<div>�"
      10..<11 paragraph: "� �"
      """#
    }
  }
}

struct MarkdownCalloutCase: CustomTestStringConvertible, Sendable {
  static let all = [
    Self(word: "CAUTION", callout: .caution),
    Self(word: "Important", callout: .important),
    Self(word: "note", callout: .note),
    Self(word: "TIP", callout: .tip),
    Self(word: "WARNING", callout: .warning),
  ]

  var word: String
  var callout: MarkdownCallout

  var testDescription: String { word }
}
