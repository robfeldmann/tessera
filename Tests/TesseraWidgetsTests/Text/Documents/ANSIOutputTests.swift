import InlineSnapshotTesting
import TesseraCore
import TesseraTerminalANSI
import TesseraTerminalBuffer
import Testing

@testable import TesseraWidgets

/// The lines of `text`, each span followed by what its style sets.
private func drawn(_ text: String) -> String {
  ANSIOutput(text).lines.map { line in
    line.map { "[\($0.content)]\(marks(of: $0.style))" }.joined(separator: " ")
  }
  .joined(separator: "\n")
}

private func marks(of style: Style) -> String {
  let attributes: [(TextAttributes, String)] = [
    (.bold, "bold"), (.dim, "dim"), (.italic, "italic"), (.reverse, "reverse"),
    (.strikethrough, "struck"),
  ]
  var marks: [String] = []
  if style.foreground != .default {
    marks.append("\(style.foreground)")
  }
  if style.background != .default {
    marks.append("on \(style.background)")
  }
  marks += attributes.filter { style.attributes.contains($0.0) }.map(\.1)
  if style.underlineStyle != .none {
    marks.append("underline \(style.underlineStyle)")
  }
  if style.underlineColor != .default {
    marks.append("underlined in \(style.underlineColor)")
  }
  if let link = style.hyperlink {
    marks.append("-> \(link.uri)" + (link.id.map { " #\($0)" } ?? ""))
  }
  let names = marks.joined(separator: ", ")
    .replacing("TesseraTerminalANSI.ANSIColor", with: "")
  return marks.isEmpty ? "" : "{\(names)}"
}

private func plain(_ text: String) -> [String] {
  ANSIOutput(text).lines.map { $0.map(\.content).joined() }
}

/// Output with a sequence of every sort the reader knows, and some it drops.
private let ferry =
  "\u{1B}]0;ferry\u{07}\u{1B}[1;32mBoarding\u{1B}[0m pier\t7\r\n"
  + "\u{1B}[38;5;208mwind\u{1B}[39m 船 e\u{301} 👩🏽‍🚀 \u{1B}[4:3;58:2::200:40:0mgust\u{1B}[m\n"
  + "loading 10%\r\u{1B}[Kloading 100%\u{1B}[?25l\n"
  + "\u{1B}]8;id=t;https://example.org/tide\u{1B}\\tide\u{1B}]8;;\u{1B}\\ table\u{08}\u{08}X"

@Suite
struct `ANSIText output` {
  @Test
  func `colours and attributes become styles that last until they are turned off`() {
    assertInlineSnapshot(
      of: drawn(
        """
        \u{1B}[1;31mstop\u{1B}[22m slow\u{1B}[0m go
        \u{1B}[92;44mbright\u{1B}[39;49m plain
        \u{1B}[2;3;7;9mall\u{1B}[23;27m two
        next\u{1B}[m none
        """), as: .lines
    ) {
      """
      [stop]{ansi(.red), bold} [ slow]{ansi(.red)} [ go]
      [bright]{ansi(.brightGreen), on ansi(.blue)} [ plain]
      [all]{dim, italic, reverse, struck} [ two]{dim, struck}
      [next]{dim, struck} [ none]
      """
    }
  }

  @Test
  func `a colour is read from an index or its parts, after semicolons or colons`() {
    assertInlineSnapshot(
      of: drawn(
        """
        \u{1B}[38;5;208mindex\u{1B}[0m
        \u{1B}[38:5:208mindex\u{1B}[0m
        \u{1B}[48;2;10;20;30;1mparts\u{1B}[0m
        \u{1B}[48:2:10:20:30;1mparts\u{1B}[0m
        \u{1B}[48:2::10:20:30;1mparts\u{1B}[0m
        \u{1B}[38;5;999;1mno such colour\u{1B}[0m
        \u{1B}[1;38;5mcut short\u{1B}[0m
        """), as: .lines
    ) {
      """
      [index]{indexed(208)}
      [index]{indexed(208)}
      [parts]{on rgb(10, 20, 30), bold}
      [parts]{on rgb(10, 20, 30), bold}
      [parts]{on rgb(10, 20, 30), bold}
      [no such colour]{bold}
      [cut short]{bold}
      """
    }
  }

  @Test
  func `an underline keeps its shape and colour`() {
    assertInlineSnapshot(
      of: drawn(
        """
        \u{1B}[4mone\u{1B}[24m \u{1B}[21mtwo\u{1B}[4:0m \u{1B}[4:3;58;5;9mwave\u{1B}[59m on
        """), as: .lines
    ) {
      """
      [one]{underline single} [ ] [two]{underline double} [ ] [wave]{underline curly, underlined in indexed(9)} [ on]{underline curly}
      """
    }
  }

  @Test
  func `a link lasts over a style reset, until it is closed`() {
    assertInlineSnapshot(
      of: drawn(
        "\u{1B}]8;id=t;https://example.org/a;b\u{07}see \u{1B}[1mthis\u{1B}[0m now"
          + "\u{1B}]8;;\u{07} end\n"
          + "\u{1B}]8;;bad\u{7F}address\u{1B}\\no link"), as: .lines
    ) {
      """
      [see ]{-> https://example.org/a;b #t} [this]{bold, -> https://example.org/a;b #t} [ now]{-> https://example.org/a;b #t} [ end]
      [no link]
      """
    }
  }

  @Test
  func `a carriage return has the line written over from its start`() {
    #expect(plain("loading 10%\rloading 90%\rdone") == ["doneing 90%"])
    #expect(plain("loading 10%\r\u{1B}[Kdone\r\n") == ["done"])
  }

  @Test
  func `a backspace goes back one cell and no further than the start`() {
    #expect(plain("tide\u{08}\u{08}\u{08}\u{08}\u{08}\u{08}s") == ["side"])
    #expect(plain("ab\u{08}\u{08}\u{08}\u{1B}[K").isEmpty)
  }

  @Test
  func `a tab goes to the next multiple of eight cells`() {
    #expect(
      plain("a\tb\n12345678\tc\n船\td") == ["a       b", "12345678        c", "船      d"])
    #expect(plain("abcdefghi\r\tX") == ["abcdefghX"])
  }

  @Test
  func `an erased part of a line is blank, and gone at the end`() {
    #expect(plain("harbour\u{08}\u{08}\u{08}\u{1B}[K") == ["harb"])
    #expect(plain("harbour\u{08}\u{08}\u{08}\u{1B}[1K") == ["     ur"])
    #expect(plain("harbour\u{08}\u{08}\u{08}\u{1B}[2K!") == ["    !"])
    #expect(plain("harbour\u{1B}[2K").isEmpty)
    #expect(plain("harbour\u{1B}[2K\nmole") == ["", "mole"])
  }

  @Test
  func `the cursor moves along its line`() {
    #expect(plain("work\u{1B}[1G\u{1B}[2Kdone") == ["done"])
    #expect(plain("harbour\u{1B}[GH\u{1B}[0G\u{1B}[3`R") == ["HaRbour"])
    #expect(plain("harbour\u{1B}[3DX\u{1B}[DY\u{1B}[99D!") == ["!arbYur"])
    #expect(plain("lamp\u{1B}[4C[ OK ]\r\u{1B}[2CM") == ["laMp    [ OK ]"])
    #expect(plain("lamp\u{1B}[12G[ OK ]") == ["lamp       [ OK ]"])
    #expect(plain("lamp\u{1B}[12G").first == "lamp")
  }

  @Test
  func `a move to the right ends at a bound, and never goes back`() {
    #expect(plain("\u{1B}[999999Gx").first?.count == 500)
    #expect(plain("a\u{1B}[999999Cx").first?.count == 500)
    let long = String(repeating: "x", count: 600)
    #expect(plain(long + "\u{1B}[5Cy") == [long + "y"])
  }

  @Test
  func `blanking leaves the cursor and what is after the blanks`() {
    #expect(plain("harbour\r\u{1B}[3X") == ["   bour"])
    #expect(plain("harbour\r\u{1B}[X!") == ["!arbour"])
    #expect(plain("harbour\u{1B}[2D\u{1B}[9X") == ["harbo"])
    #expect(plain("船船x\u{1B}[2G\u{1B}[2X") == ["    x"])
    #expect(plain("harbour\u{1B}[4D\u{1B}[J") == ["har"])
    #expect(plain("harbour\u{1B}[4D\u{1B}[2J\u{1B}[1J") == ["harbour"])
  }

  @Test
  func `concealed text is as many blanks as it has cells`() {
    #expect(plain("pin \u{1B}[8m1船e\u{301}\u{1B}[28m.") == ["pin     ."])
    #expect(plain("\u{1B}[8mpin\u{1B}[0m.") == ["   ."])
    assertInlineSnapshot(
      of: drawn("\u{1B}[8;41;4mpin\u{1B}[28m ok"), as: .lines
    ) {
      """
      [    ok]{on ansi(.red), underline single}
      """
    }
  }

  @Test
  func `writing over half of a wide character blanks the other half`() {
    #expect(plain("船船\rx") == ["x 船"])
    #expect(plain("船船\u{08}\u{08}\u{08}x") == [" x船"])
    #expect(plain("a船\r船") == ["船"])
    #expect(plain("船船\u{08}\u{1B}[K") == ["船"])
    #expect(plain("船船\r\u{1B}[1K") == ["  船"])
  }

  @Test
  func `a character of several scalars stays one, also when they come apart`() {
    let text = "e\u{301}👩🏽‍🚀🇳🇴x"
    var output = ANSIOutput()
    var part = ""
    for scalar in text.unicodeScalars {
      part.unicodeScalars.append(scalar)
      output.update(to: part)
    }
    #expect(output == ANSIOutput(text))
    #expect(plain(text) == [text])
    #expect(plain(text + "\r12345") == ["12345x"])
  }

  @Test
  func `lines end at a line feed, and the last needs none`() {
    #expect(plain("").isEmpty)
    #expect(plain("one\ntwo") == ["one", "two"])
    #expect(plain("one\r\ntwo\n") == ["one", "two"])
    #expect(plain("one\n\n\ntwo\n\n") == ["one", "", "", "two", ""])
  }

  @Test
  func `any other sequence is dropped and leaves no character`() {
    let dropped = [
      "\u{1B}[2J", "\u{1B}[10;4H", "\u{1B}[3A", "\u{1B}[?1049h", "\u{1B}[>4;2m",
      "\u{1B}[0 q", "\u{1B}(B", "\u{1B}7", "\u{1B}=", "\u{1B}]0;title\u{07}",
      "\u{1B}]52;c;aGk=\u{1B}\\", "\u{1B}P1$r0m\u{1B}\\", "\u{1B}Pq#0\n#1\u{1B}\\",
      "\u{1B}_Gf=100;AAAA\u{1B}\\", "\u{1B}^note\u{1B}\\", "\u{9B}5A", "\u{9D}2;t\u{9C}",
      "\u{07}", "\0", "\u{7F}", "\u{8E}",
    ]
    for sequence in dropped {
      #expect(plain("a\(sequence)b") == ["ab"], "\(sequence.debugDescription)")
    }
  }

  @Test
  func `a sequence cut short takes nothing of the next line`() {
    #expect(plain("a\u{1B}[31\nb") == ["a", "b"])
    #expect(plain("a\u{1B}]0;title\nb") == ["a", "b"])
    #expect(plain("a\u{1B}[3船") == ["a船"])
  }

  @Test
  func `text that goes on reads the same as all of it at once`() {
    var output = ANSIOutput()
    var part = ""
    for scalar in ferry.unicodeScalars {
      part.unicodeScalars.append(scalar)
      output.update(to: part)
      #expect(output == ANSIOutput(part))
      let shown = output.lines.flatMap(\.self).map(\.content).joined()
      #expect(shown.contains { storedCellWidth(of: String($0)) == nil } == false)
    }
    assertInlineSnapshot(of: drawn(ferry), as: .lines) {
      """
      [Boarding]{ansi(.green), bold} [ pier   7]
      [wind]{indexed(208)} [ 船 é 👩🏽‍🚀 ] [gust]{underline curly, underlined in rgb(200, 40, 0)}
      [loading 100%]
      [tide]{-> https://example.org/tide #t} [ tabXe]
      """
    }
  }

  @Test
  func `text that does not go on is read from the top`() {
    var output = ANSIOutput("\u{1B}[31mfirst\nrun")
    output.update(to: "second")
    #expect(output == ANSIOutput("second"))

    output = ANSIOutput("red\nrun")
    output.update(to: "new\nrun on")
    #expect(output == ANSIOutput("new\nrun on"))

    // Each length ends in another part of the last eight bytes that are compared at once.
    for length in 1...20 {
      let start = String(repeating: "x", count: length - 1)
      output = ANSIOutput(start + "a")
      output.update(to: start + "bc")
      #expect(output == ANSIOutput(start + "bc"))
    }
  }

  @Test
  func `text that grows is read once`() {
    let line = "\u{1B}[32mferry\u{1B}[0m leaves the pier at nine and is back at noon\n"
    var text = ""
    var output = ANSIOutput()
    let time = ContinuousClock().measure {
      for _ in 0..<2_000 {
        text += line
        output.update(to: text)
      }
    }
    #expect(output.lines.count == 2_000)
    #expect(time < .seconds(10))
  }

  @Test
  func `the styles of a line go with its end`() {
    let lines = (0..<200).map { "\u{1B}[38;5;\($0)mlamp" }.joined(separator: "\n")
    #expect(ANSIOutput(lines).pens.count <= 3)
  }

  @Test
  func `lines written over again and again take time in step with the text`() {
    let long = String(repeating: "x", count: 100_000)
    let inputs = [
      long + String(repeating: "\u{1B}[2Kx", count: 50_000),
      long + String(repeating: "\u{08}\u{1B}[1Kx", count: 50_000),
      String(repeating: "\t\u{1B}[1K", count: 50_000),
      "e" + String(repeating: "\u{301}", count: 200_000),
      "\u{1B}[" + String(repeating: "1;", count: 200_000) + "m",
      String(repeating: "\u{1B}[31m\u{1B}[0m", count: 50_000) + "x",
      String(repeating: "\u{1B}[999999G\r", count: 50_000) + "x",
      String(repeating: "\u{1B}[999999Gx\u{1B}[1G\u{1B}[999999X", count: 20_000),
    ]
    let clock = ContinuousClock()
    for input in inputs {
      let time = clock.measure { _ = ANSIOutput(input) }
      #expect(time < .seconds(5))
    }
  }
}
