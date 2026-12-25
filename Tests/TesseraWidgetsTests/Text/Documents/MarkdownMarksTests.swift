import TesseraCore
import TesseraWidgets
import Testing

@Suite struct `Markdown marks` {
  @Test func `the earliest match wins, and the longest where two start together`() {
    assertOutline(
      "abc cab ab",
      marks: MarkdownMarks([TextSpan("ab"), TextSpan("bc"), TextSpan("abc")])
    ) {
      """
      0..<1 paragraph
        mark(abc) "abc"
        " c"
        mark(ab) "ab"
        " "
        mark(ab) "ab"
      """
    }
  }

  @Test func `marks stand in all prose and keep its emphasis and links`() {
    assertOutline(
      """
      # On ada
      - *ask ada* or [ada's page](/ada)
      > ada

      |ada|
      |---|
      |to ada|
      """, marks: MarkdownMarks([TextSpan("ada")])
    ) {
      #"""
      0..<1 heading 1
        "On "
        mark(ada) "ada"
      1..<2 list bulleted
        1..<2 item
          1..<2 paragraph
            em "ask "
            em mark(ada) "ada"
            " or "
            link 0 </ada> mark(ada) "ada"
            link 0 </ada> "\'s page"
      2..<3 quote
        2..<3 paragraph: mark(ada) "ada"
      4..<7 table none
        mark(ada) "ada"
        "to " mark(ada) "ada"
      """#
    }
  }

  @Test func `code, formulas, HTML and descriptions keep their text`() {
    assertOutline(
      "`ada` $ada$ <ada> ![ada](ada)\n\n```\nada\n```",
      marks: MarkdownMarks([TextSpan("ada")])
    ) {
      """
      0..<1 paragraph
        code "ada"
        " "
        math "$ada$"
        " "
        html "<ada>"
        " "
        image "ada" <ada>
      2..<5 code ``` info "" "ada"
      """
    }
  }

  @Test func `a mark does not split a character`() {
    assertOutline("e e\u{301} 👩 👩‍👧", marks: MarkdownMarks([TextSpan("e"), TextSpan("👩")]))
    {
      """
      0..<1 paragraph
        mark(e) "e"
        " é "
        mark(👩) "👩"
        " 👩‍👧"
      """
    }
  }

  @Test func `marks without text change nothing`() {
    let document = MarkdownDocument("Some text")
    #expect(MarkdownMarks([TextSpan("")]).applied(to: document) == document)
  }
}
