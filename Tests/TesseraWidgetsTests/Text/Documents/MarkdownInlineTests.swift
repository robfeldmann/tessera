import TesseraWidgets
import Testing

@Suite struct `Markdown spans` {
  @Test func `emphasis nests, adds up and stops at words`() {
    assertOutline(
      """
      *one* **two** ***three*** **four *five* six** snake_case_name _word_ 2 * 3 * 4
      """
    ) {
      """
      0..<1 paragraph
        em "one"
        " "
        strong "two"
        " "
        em strong "three"
        " "
        strong "four "
        em strong "five"
        strong " six"
        " snake_case_name "
        em "word"
        " 2 * 3 * 4"
      """
    }
  }

  @Test func `marks left without a partner are text`() {
    assertOutline("*one two** ~~three _four") {
      """
      0..<1 paragraph
        em "one two"
        "* ~~three _four"
      """
    }
  }

  @Test func `emphasis stands next to wide and combined characters`() {
    assertOutline("**日本**語 *é*! «*ça*» *👩‍👩‍👧*") {
      """
      0..<1 paragraph
        strong "日本"
        "語 "
        em "é"
        "! «"
        em "ça"
        "» "
        em "👩‍👩‍👧"
      """
    }
  }

  @Test func `two tildes strike text through and one does not`() {
    assertOutline("~~old *price*~~ ~5 minutes~ ~~~") {
      """
      0..<1 paragraph
        struck "old "
        em struck "price"
        " ~5 minutes~ ~~~"
      """
    }
  }

  @Test func `code keeps marks and loses one blank on each side`() {
    assertOutline("`a *b*` `` c ` d `` ` e` `   ` `f\ng` `h") {
      """
      0..<2 paragraph
        code "a *b*"
        " "
        code "c ` d"
        " "
        code " e"
        " "
        code "   "
        " "
        code "f g"
        " `h"
      """
    }
  }

  @Test func `links carry their address, their title and their number`() {
    assertOutline(
      """
      [Read *this*](guide.md "The guide") [a](x)[b](x) [](empty) [paren](a(b)c) [<](<a b>)
      """
    ) {
      """
      0..<1 paragraph
        link 0 <guide.md "The guide"> "Read "
        em link 0 <guide.md "The guide"> "this"
        " "
        link 1 <x> "a"
        link 2 <x> "b"
        " "
        address 3 <empty> "empty"
        " "
        link 4 <a(b)c> "paren"
        " "
        link 5 <a b> "<"
      """
    }
  }

  @Test func `a link holds no other link`() {
    assertOutline("[outer [inner](a) text](b)") {
      """
      0..<1 paragraph
        "[outer "
        link 0 <a> "inner"
        " text](b)"
      """
    }
  }

  @Test func `references find their definition in any case`() {
    assertOutline("[Full][Home] [HOME][] [home] [none] [x][none]\n\n[home]: /h 'Start'") {
      """
      0..<1 paragraph
        link 0 </h "Start"> "Full"
        " "
        link 1 </h "Start"> "HOME"
        " "
        link 2 </h "Start"> "home"
        " [none] [x][none]"
      """
    }
  }

  @Test func `addresses are links that show themselves`() {
    assertOutline(
      """
      <https://a.example/x?y> <me@a.example> See https://b.example/p_q_r, or www.c.example.
      Write to you@d.example! (http://e.example/f(g)) `http://no.example` <no address>
      """
    ) {
      """
      0..<2 paragraph
        address 0 <https://a.example/x?y> "https://a.example/x?y"
        " "
        address 1 <mailto:me@a.example> "me@a.example"
        " See "
        address 2 <https://b.example/p_q_r> "https://b.example/p_q_r"
        ", or "
        address 3 <http://www.c.example> "www.c.example"
        "."
        /soft/
        "Write to "
        address 4 <mailto:you@d.example> "you@d.example"
        "! ("
        address 5 <http://e.example/f(g)> "http://e.example/f(g)"
        ") "
        code "http://no.example"
        " "
        html "<no address>"
      """
    }
  }

  @Test func `images inside a line keep their description`() {
    assertOutline("Look: ![a **bold** cat](cat.png 'Cat') and [![logo](l.png)](home)") {
      """
      0..<1 paragraph
        "Look: "
        image "a bold cat" <cat.png "Cat">
        " and "
        link 0 <home> image "logo" <l.png>
      """
    }
  }

  @Test func `line breaks are soft unless the source asks for hard ones`() {
    assertOutline("one\ntwo  \nthree\\\nfour  ") {
      """
      0..<4 paragraph
        "one"
        /soft/
        "two"
        /hard/
        "three"
        /hard/
        "four"
      """
    }
  }

  @Test func `a backslash makes a mark text`() {
    assertOutline(##"\*no\* \[no\] \\ \a \`no` \# \&amp;"##) {
      #"""
      0..<1 paragraph
        "*no* "
        math "\\[no\\]"
        " \\ \\a `no` # &amp;"
      """#
    }
  }

  @Test func `entities are the characters they name`() {
    assertOutline("&amp; &lt;b&gt; &copy; &eacute; &#65; &#x1F600; &nope; &#0; & &amp") {
      """
      0..<1 paragraph: "& <b> © é A 😀 &nope; � & &amp"
      """
    }
  }

  @Test func `formulas in a line keep their delimiters`() {
    assertOutline(#"Let $x_1 + y_1$ and \(z\) or $$w$$. It costs $5 and $6, or \$7."#) {
      #"""
      0..<1 paragraph
        "Let "
        math "$x_1 + y_1$"
        " and "
        math "\\(z\\)"
        " or "
        math "$$w$$"
        ". It costs $5 and $6, or $7."
      """#
    }
  }

  @Test func `tags in a line are kept as written`() {
    assertOutline("a <b>bold</b><br/> <!-- note --> 1 < 2 <3") {
      """
      0..<1 paragraph
        "a "
        html "<b>"
        "bold"
        html "</b>"
        html "<br/>"
        " "
        html "<!-- note -->"
        " 1 < 2 <3"
      """
    }
  }

  @Test func `runs whose lengths add up to three do not pair where both could open`() {
    assertOutline("*foo**bar*") {
      """
      0..<1 paragraph: em "foo**bar"
      """
    }
  }

  @Test func `labels compare without regard to case in any script`() {
    assertOutline("[\u{1E9E}] [ΑΓΏ]\n\n[SS]: /s\n[αγώ]: /g") {
      """
      0..<1 paragraph
        link 0 </s> "ẞ"
        " "
        link 1 </g> "ΑΓΏ"
      """
    }
  }

  @Test func `an address follows any script and any mark, but no word`() {
    assertOutline(
      "詳細はhttps://example.com/a と。www.example.com ftp://example.com xhttp://a.b"
    ) {
      """
      0..<1 paragraph
        "詳細は"
        address 0 <https://example.com/a> "https://example.com/a"
        " と。"
        address 1 <http://www.example.com> "www.example.com"
        " "
        address 2 <ftp://example.com> "ftp://example.com"
        " xhttp://a.b"
      """
    }
  }

  @Test func `dollar signs of prices and variables are text`() {
    assertOutline("$HOME/bin:$PATH costs $5 or $$5 and $$6, and $a$, $$b$$.") {
      """
      0..<1 paragraph
        "$HOME/bin:$PATH costs $5 or $$5 and $$6, and "
        math "$a$"
        ", "
        math "$$b$$"
        "."
      """
    }
  }
}
