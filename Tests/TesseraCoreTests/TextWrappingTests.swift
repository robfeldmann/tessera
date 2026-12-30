import InlineSnapshotTesting
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTestSupport
import Testing

@testable import TesseraCore

/// `Text` at a finite width: how it wraps, and how a row budget truncates the wrapped rows,
/// at every width from 1 to one past the natural width.
///
/// Each table row is the proposed width, the measured size, the cells drawn inside the
/// proposed width (`·` is a blank cell, a wide grapheme shows once over its two cells), and
/// each cell's style (`.` unstyled, `B` bold, `I` italic).
struct TextWrappingTests {
  private func environment(
    lineLimit: Int? = nil,
    mode: TruncationMode = .tail
  ) -> EnvironmentValues {
    var environment = EnvironmentValues()
    environment.lineLimit = lineLimit
    environment.truncationMode = mode
    return environment
  }

  /// Requirement: text word-wraps at any finite width by default.
  @Test
  func `text wraps at spaces and moves a word that fits to the next row`() {
    assertInlineSnapshot(
      of: textTable(TextRows("Ship one thing"), widths: 1...15), as: .lines
    ) {
      """
       1 1x12  |S|  |.|
              |h|  |.|
              |i|  |.|
              |p|  |.|
              |o|  |.|
              |n|  |.|
              |e|  |.|
              |t|  |.|
              |h|  |.|
              |i|  |.|
              |n|  |.|
              |g|  |.|
       2 2x7  |Sh|  |..|
              |ip|  |..|
              |on|  |..|
              |e·|  |..|
              |th|  |..|
              |in|  |..|
              |g·|  |..|
       3 3x5  |Shi|  |...|
              |p··|  |...|
              |one|  |...|
              |thi|  |...|
              |ng·|  |...|
       4 4x4  |Ship|  |....|
              |one·|  |....|
              |thin|  |....|
              |g···|  |....|
       5 5x3  |Ship·|  |.....|
              |one··|  |.....|
              |thing|  |.....|
       6 5x3  |Ship··|  |......|
              |one···|  |......|
              |thing·|  |......|
       7 5x3  |Ship···|  |.......|
              |one····|  |.......|
              |thing··|  |.......|
       8 8x2  |Ship one|  |........|
              |thing···|  |........|
       9 8x2  |Ship one·|  |.........|
              |thing····|  |.........|
      10 8x2  |Ship one··|  |..........|
              |thing·····|  |..........|
      11 8x2  |Ship one···|  |...........|
              |thing······|  |...........|
      12 8x2  |Ship one····|  |............|
              |thing·······|  |............|
      13 8x2  |Ship one·····|  |.............|
              |thing········|  |.............|
      14 14x1  |Ship one thing|  |..............|
      15 14x1  |Ship one thing·|  |...............|
      """
    }
  }

  /// Requirement: a word wider than the width breaks between grapheme clusters.
  @Test
  func `a word wider than the row starts a row and breaks between graphemes`() {
    assertInlineSnapshot(
      of: textTable(TextRows("go deploying now"), widths: 1...17), as: .lines
    ) {
      """
       1 1x14  |g|  |.|
              |o|  |.|
              |d|  |.|
              |e|  |.|
              |p|  |.|
              |l|  |.|
              |o|  |.|
              |y|  |.|
              |i|  |.|
              |n|  |.|
              |g|  |.|
              |n|  |.|
              |o|  |.|
              |w|  |.|
       2 2x8  |go|  |..|
              |de|  |..|
              |pl|  |..|
              |oy|  |..|
              |in|  |..|
              |g·|  |..|
              |no|  |..|
              |w·|  |..|
       3 3x5  |go·|  |...|
              |dep|  |...|
              |loy|  |...|
              |ing|  |...|
              |now|  |...|
       4 4x5  |go··|  |....|
              |depl|  |....|
              |oyin|  |....|
              |g···|  |....|
              |now·|  |....|
       5 5x4  |go···|  |.....|
              |deplo|  |.....|
              |ying·|  |.....|
              |now··|  |.....|
       6 6x4  |go····|  |......|
              |deploy|  |......|
              |ing···|  |......|
              |now···|  |......|
       7 7x3  |go·····|  |.......|
              |deployi|  |.......|
              |ng now·|  |.......|
       8 8x3  |go······|  |........|
              |deployin|  |........|
              |g now···|  |........|
       9 9x3  |go·······|  |.........|
              |deploying|  |.........|
              |now······|  |.........|
      10 9x3  |go········|  |..........|
              |deploying·|  |..........|
              |now·······|  |..........|
      11 9x3  |go·········|  |...........|
              |deploying··|  |...........|
              |now········|  |...........|
      12 12x2  |go deploying|  |............|
              |now·········|  |............|
      13 12x2  |go deploying·|  |.............|
              |now··········|  |.............|
      14 12x2  |go deploying··|  |..............|
              |now···········|  |..............|
      15 12x2  |go deploying···|  |...............|
              |now············|  |...............|
      16 16x1  |go deploying now|  |................|
      17 16x1  |go deploying now·|  |.................|
      """
    }
  }

  @Test
  func `spaces at a break are dropped and leading spaces stay while the word fits`() {
    assertInlineSnapshot(
      of: textTable(TextRows("  ab   cd  "), widths: 1...12), as: .lines
    ) {
      """
       1 1x4  |a|  |.|
              |b|  |.|
              |c|  |.|
              |d|  |.|
       2 2x2  |ab|  |..|
              |cd|  |..|
       3 2x2  |ab·|  |...|
              |cd·|  |...|
       4 4x2  |  ab|  |....|
              |cd  |  |....|
       5 4x2  |  ab·|  |.....|
              |cd  ·|  |.....|
       6 4x2  |  ab··|  |......|
              |cd  ··|  |......|
       7 4x2  |  ab···|  |.......|
              |cd  ···|  |.......|
       8 4x2  |  ab····|  |........|
              |cd  ····|  |........|
       9 9x1  |  ab   cd|  |.........|
      10 9x1  |  ab   cd·|  |..........|
      11 11x1  |  ab   cd  |  |...........|
      12 11x1  |  ab   cd  ·|  |............|
      """
    }
  }

  /// Requirement: a grapheme wider than the whole width is drawn as the mark.
  @Test
  func `wide graphemes never split and one wider than the row draws as the mark`() {
    assertInlineSnapshot(
      of: textTable(TextRows("東京 👩🏽‍💻 大"), widths: 1...11), as: .lines
    ) {
      """
       1 1x4  |…|  |.|
              |…|  |.|
              |…|  |.|
              |…|  |.|
       2 2x4  |東|  |..|
              |京|  |..|
              |👩🏽‍💻|  |..|
              |大|  |..|
       3 2x4  |東·|  |...|
              |京·|  |...|
              |👩🏽‍💻·|  |...|
              |大·|  |...|
       4 4x3  |東京|  |....|
              |👩🏽‍💻··|  |....|
              |大··|  |....|
       5 5x2  |東京·|  |.....|
              |👩🏽‍💻 大|  |.....|
       6 5x2  |東京··|  |......|
              |👩🏽‍💻 大·|  |......|
       7 7x2  |東京 👩🏽‍💻|  |.......|
              |大·····|  |.......|
       8 7x2  |東京 👩🏽‍💻·|  |........|
              |大······|  |........|
       9 7x2  |東京 👩🏽‍💻··|  |.........|
              |大·······|  |.........|
      10 10x1  |東京 👩🏽‍💻 大|  |..........|
      11 10x1  |東京 👩🏽‍💻 大·|  |...........|
      """
    }
  }

  /// Requirement: a space the buffer cannot store draws nothing but still breaks the row.
  @Test
  func `a tab breaks the row where it draws nothing`() {
    assertInlineSnapshot(
      of: textTable(TextRows("ab\tcd"), widths: 1...5), as: .lines
    ) {
      """
       1 1x4  |a|  |.|
              |b|  |.|
              |c|  |.|
              |d|  |.|
       2 2x2  |ab|  |..|
              |cd|  |..|
       3 2x2  |ab·|  |...|
              |cd·|  |...|
       4 4x1  |abcd|  |....|
       5 4x1  |abcd·|  |.....|
      """
    }
  }

  /// Requirement: a line or paragraph separator ends a line as a line feed does, in
  /// measurement, wrapping, the row limit, and drawing.
  @Test(arguments: [TruncationMode.tail, .middle, .head, .clip])
  func `a line or paragraph separator ends a line as a line feed does`(
    mode: TruncationMode
  ) {
    let separated = TextRows("ab cd\u{2028}efgh ij\u{2029}k")
    let fed = TextRows("ab cd\nefgh ij\nk")
    for limit in [nil, 1, 2] {
      var environment = EnvironmentValues()
      environment.truncationMode = mode
      environment.lineLimit = limit
      for width in 1...16 {
        #expect(
          textTable(separated, widths: width...width, environment: environment)
            == textTable(fed, widths: width...width, environment: environment))
      }
    }
  }

  @Test
  func `a combining mark stays with its base across every break`() {
    assertInlineSnapshot(
      of: textTable(TextRows("re\u{301}sume\u{301} cafe\u{301}"), widths: 1...12),
      as: .lines
    ) {
      """
       1 1x10  |r|  |.|
              |é|  |.|
              |s|  |.|
              |u|  |.|
              |m|  |.|
              |é|  |.|
              |c|  |.|
              |a|  |.|
              |f|  |.|
              |é|  |.|
       2 2x5  |ré|  |..|
              |su|  |..|
              |mé|  |..|
              |ca|  |..|
              |fé|  |..|
       3 3x4  |rés|  |...|
              |umé|  |...|
              |caf|  |...|
              |é··|  |...|
       4 4x3  |résu|  |....|
              |mé··|  |....|
              |café|  |....|
       5 5x3  |résum|  |.....|
              |é····|  |.....|
              |café·|  |.....|
       6 6x2  |résumé|  |......|
              |café··|  |......|
       7 6x2  |résumé·|  |.......|
              |café···|  |.......|
       8 6x2  |résumé··|  |........|
              |café····|  |........|
       9 6x2  |résumé···|  |.........|
              |café·····|  |.........|
      10 6x2  |résumé····|  |..........|
              |café······|  |..........|
      11 11x1  |résumé café|  |...........|
      12 11x1  |résumé café·|  |............|
      """
    }
  }

  /// Requirement: a wrapped span keeps its attributes on every row it reaches.
  @Test
  func `styled spans keep their styles across a break at and inside a span boundary`() {
    let text = TextRows(
      TextSpan("run "), TextSpan("just warm", style: textTableBold), TextSpan(" un"),
      TextSpan("do", style: textTableItalic))
    assertInlineSnapshot(of: textTable(text, widths: 1...19), as: .lines) {
      """
       1 1x15  |r|  |.|
              |u|  |.|
              |n|  |.|
              |j|  |B|
              |u|  |B|
              |s|  |B|
              |t|  |B|
              |w|  |B|
              |a|  |B|
              |r|  |B|
              |m|  |B|
              |u|  |.|
              |n|  |.|
              |d|  |I|
              |o|  |I|
       2 2x8  |ru|  |..|
              |n·|  |..|
              |ju|  |BB|
              |st|  |BB|
              |wa|  |BB|
              |rm|  |BB|
              |un|  |..|
              |do|  |II|
       3 3x7  |run|  |...|
              |jus|  |BBB|
              |t··|  |B..|
              |war|  |BBB|
              |m··|  |B..|
              |und|  |..I|
              |o··|  |I..|
       4 4x4  |run·|  |....|
              |just|  |BBBB|
              |warm|  |BBBB|
              |undo|  |..II|
       5 4x4  |run··|  |.....|
              |just·|  |BBBB.|
              |warm·|  |BBBB.|
              |undo·|  |..II.|
       6 4x4  |run···|  |......|
              |just··|  |BBBB..|
              |warm··|  |BBBB..|
              |undo··|  |..II..|
       7 4x4  |run····|  |.......|
              |just···|  |BBBB...|
              |warm···|  |BBBB...|
              |undo···|  |..II...|
       8 8x3  |run just|  |....BBBB|
              |warm····|  |BBBB....|
              |undo····|  |..II....|
       9 9x2  |run just·|  |....BBBB.|
              |warm undo|  |BBBB...II|
      10 9x2  |run just··|  |....BBBB..|
              |warm undo·|  |BBBB...II.|
      11 9x2  |run just···|  |....BBBB...|
              |warm undo··|  |BBBB...II..|
      12 9x2  |run just····|  |....BBBB....|
              |warm undo···|  |BBBB...II...|
      13 13x2  |run just warm|  |....BBBBBBBBB|
              |undo·········|  |..II.........|
      14 13x2  |run just warm·|  |....BBBBBBBBB.|
              |undo··········|  |..II..........|
      15 13x2  |run just warm··|  |....BBBBBBBBB..|
              |undo···········|  |..II...........|
      16 13x2  |run just warm···|  |....BBBBBBBBB...|
              |undo············|  |..II............|
      17 13x2  |run just warm····|  |....BBBBBBBBB....|
              |undo·············|  |..II.............|
      18 18x1  |run just warm undo|  |....BBBBBBBBB...II|
      19 18x1  |run just warm undo·|  |....BBBBBBBBB...II.|
      """
    }
  }

  /// Requirement: text preserves normalized source newline rows.
  @Test
  func `hard newlines end a row and each source line wraps on its own`() {
    assertInlineSnapshot(
      of: textTable(TextRows("ship it now\n\nok\r\n"), widths: 1...12), as: .lines
    ) {
      """
       1 1x13  |s|  |.|
              |h|  |.|
              |i|  |.|
              |p|  |.|
              |i|  |.|
              |t|  |.|
              |n|  |.|
              |o|  |.|
              |w|  |.|
              |·|  |.|
              |o|  |.|
              |k|  |.|
              |·|  |.|
       2 2x8  |sh|  |..|
              |ip|  |..|
              |it|  |..|
              |no|  |..|
              |w·|  |..|
              |··|  |..|
              |ok|  |..|
              |··|  |..|
       3 3x7  |shi|  |...|
              |p··|  |...|
              |it·|  |...|
              |now|  |...|
              |···|  |...|
              |ok·|  |...|
              |···|  |...|
       4 4x6  |ship|  |....|
              |it··|  |....|
              |now·|  |....|
              |····|  |....|
              |ok··|  |....|
              |····|  |....|
       5 4x6  |ship·|  |.....|
              |it···|  |.....|
              |now··|  |.....|
              |·····|  |.....|
              |ok···|  |.....|
              |·····|  |.....|
       6 6x5  |ship··|  |......|
              |it now|  |......|
              |······|  |......|
              |ok····|  |......|
              |······|  |......|
       7 7x5  |ship it|  |.......|
              |now····|  |.......|
              |·······|  |.......|
              |ok·····|  |.......|
              |·······|  |.......|
       8 7x5  |ship it·|  |........|
              |now·····|  |........|
              |········|  |........|
              |ok······|  |........|
              |········|  |........|
       9 7x5  |ship it··|  |.........|
              |now······|  |.........|
              |·········|  |.........|
              |ok·······|  |.........|
              |·········|  |.........|
      10 7x5  |ship it···|  |..........|
              |now·······|  |..........|
              |··········|  |..........|
              |ok········|  |..........|
              |··········|  |..........|
      11 11x4  |ship it now|  |...........|
              |···········|  |...........|
              |ok·········|  |...........|
              |···········|  |...........|
      12 11x4  |ship it now·|  |............|
              |············|  |............|
              |ok··········|  |............|
              |············|  |............|
      """
    }
  }

  /// Requirement: line limit sets a row budget; the last visible row holds its remainder.
  @Test
  func `a line limit of one cuts the remainder of the first row`() {
    assertInlineSnapshot(
      of: textTable(
        TextRows("Ship one thing"), widths: 1...15, environment: environment(lineLimit: 1)
      ),
      as: .lines
    ) {
      """
       1 1x1  |…|  |.|
       2 2x1  |S…|  |..|
       3 3x1  |Sh…|  |...|
       4 4x1  |Shi…|  |....|
       5 5x1  |Ship…|  |.....|
       6 6x1  |Ship …|  |......|
       7 7x1  |Ship o…|  |.......|
       8 8x1  |Ship on…|  |........|
       9 9x1  |Ship one…|  |.........|
      10 10x1  |Ship one …|  |..........|
      11 11x1  |Ship one t…|  |...........|
      12 12x1  |Ship one th…|  |............|
      13 13x1  |Ship one thi…|  |.............|
      14 14x1  |Ship one thing|  |..............|
      15 14x1  |Ship one thing·|  |...............|
      """
    }
  }

  @Test
  func `a line limit of two wraps the first row and cuts the rest of its source line`() {
    assertInlineSnapshot(
      of: textTable(
        TextRows("Ship one thing\nlater"), widths: 1...15,
        environment: environment(lineLimit: 2)
      ),
      as: .lines
    ) {
      """
       1 1x2  |S|  |.|
              |…|  |.|
       2 2x2  |Sh|  |..|
              |i…|  |..|
       3 3x2  |Shi|  |...|
              |p …|  |...|
       4 4x2  |Ship|  |....|
              |one…|  |....|
       5 5x2  |Ship·|  |.....|
              |one …|  |.....|
       6 6x2  |Ship··|  |......|
              |one t…|  |......|
       7 7x2  |Ship···|  |.......|
              |one th…|  |.......|
       8 8x2  |Ship one|  |........|
              |thing…··|  |........|
       9 8x2  |Ship one·|  |.........|
              |thing…···|  |.........|
      10 8x2  |Ship one··|  |..........|
              |thing…····|  |..........|
      11 8x2  |Ship one···|  |...........|
              |thing…·····|  |...........|
      12 8x2  |Ship one····|  |............|
              |thing…······|  |............|
      13 8x2  |Ship one·····|  |.............|
              |thing…·······|  |.............|
      14 14x2  |Ship one thing|  |..............|
              |later·········|  |..............|
      15 14x2  |Ship one thing·|  |...............|
              |later··········|  |...............|
      """
    }
  }

  /// Requirement: a finite height proposal is a row budget; the smaller budget wins.
  @Test
  func `a finite height is a row budget of at least one row and the smaller limit wins`()
  {
    let text = TextRows("Ship one thing")
    let tables = [
      textTable(text, widths: 4...9, height: 1),
      textTable(text, widths: 4...9, height: 2, environment: environment(lineLimit: 1)),
      textTable(text, widths: 4...9, height: 9),
      textTable(text, widths: 4...9, height: 0),
    ]
    assertInlineSnapshot(of: tables.joined(separator: "\n\n"), as: .lines) {
      """
       4 4x1  |Shi…|  |....|
       5 5x1  |Ship…|  |.....|
       6 6x1  |Ship …|  |......|
       7 7x1  |Ship o…|  |.......|
       8 8x1  |Ship on…|  |........|
       9 9x1  |Ship one…|  |.........|

       4 4x1  |Shi…|  |....|
       5 5x1  |Ship…|  |.....|
       6 6x1  |Ship …|  |......|
       7 7x1  |Ship o…|  |.......|
       8 8x1  |Ship on…|  |........|
       9 9x1  |Ship one…|  |.........|

       4 4x4  |Ship|  |....|
              |one·|  |....|
              |thin|  |....|
              |g···|  |....|
       5 5x3  |Ship·|  |.....|
              |one··|  |.....|
              |thing|  |.....|
       6 5x3  |Ship··|  |......|
              |one···|  |......|
              |thing·|  |......|
       7 5x3  |Ship···|  |.......|
              |one····|  |.......|
              |thing··|  |.......|
       8 8x2  |Ship one|  |........|
              |thing···|  |........|
       9 8x2  |Ship one·|  |.........|
              |thing····|  |.........|

       4 4x1  |Shi…|  |....|
       5 5x1  |Ship…|  |.....|
       6 6x1  |Ship …|  |......|
       7 7x1  |Ship o…|  |.......|
       8 8x1  |Ship on…|  |........|
       9 9x1  |Ship one…|  |.........|
      """
    }
  }

  /// Requirement: a text that cuts at words draws the mark against the words it joins, and its
  /// row measures the cells it draws.
  @Test
  func `a cut drops the spaces beside its mark and the row measures what it draws`() {
    var text = TextRows("one two three four")
    text.cutsAtWords = true
    let tables = [TruncationMode.tail, .head, .middle].map { mode in
      textTable(text, widths: 1...9, environment: environment(lineLimit: 1, mode: mode))
    }
    assertInlineSnapshot(of: tables.joined(separator: "\n\n"), as: .lines) {
      """
       1 1x1  |…|  |.|
       2 2x1  |o…|  |..|
       3 3x1  |on…|  |...|
       4 4x1  |one…|  |....|
       5 4x1  |one…·|  |.....|
       6 4x1  |one…··|  |......|
       7 4x1  |one…···|  |.......|
       8 8x1  |one two…|  |........|
       9 8x1  |one two…·|  |.........|

       1 1x1  |…|  |.|
       2 2x1  |…r|  |..|
       3 3x1  |…ur|  |...|
       4 4x1  |…our|  |....|
       5 5x1  |…four|  |.....|
       6 5x1  |…four·|  |......|
       7 7x1  |…e four|  |.......|
       8 8x1  |…ee four|  |........|
       9 9x1  |…ree four|  |.........|

       1 1x1  |…|  |.|
       2 2x1  |o…|  |..|
       3 3x1  |o…r|  |...|
       4 4x1  |on…r|  |....|
       5 5x1  |on…ur|  |.....|
       6 6x1  |one…ur|  |......|
       7 7x1  |one…our|  |.......|
       8 8x1  |one…four|  |........|
       9 9x1  |one…four·|  |.........|
      """
    }
  }

  /// Requirement: a text that cuts at words keeps the wide grapheme that would straddle the
  /// cut out of the row, with the mark against what is left.
  @Test
  func `a wide grapheme at the cut moves behind the mark`() {
    var text = TextRows("a 界界 b")
    text.cutsAtWords = true
    let tables = [TruncationMode.tail, .head, .middle].map { mode in
      textTable(text, widths: 1...7, environment: environment(lineLimit: 1, mode: mode))
    }
    assertInlineSnapshot(of: tables.joined(separator: "\n\n"), as: .lines) {
      """
       1 1x1  |…|  |.|
       2 2x1  |a…|  |..|
       3 2x1  |a…·|  |...|
       4 2x1  |a…··|  |....|
       5 2x1  |a…···|  |.....|
       6 2x1  |a…····|  |......|
       7 7x1  |a 界界…|  |.......|

       1 1x1  |…|  |.|
       2 2x1  |…b|  |..|
       3 2x1  |…b·|  |...|
       4 2x1  |…b··|  |....|
       5 5x1  |…界 b|  |.....|
       6 5x1  |…界 b·|  |......|
       7 7x1  |…界界 b|  |.......|

       1 1x1  |…|  |.|
       2 2x1  |a…|  |..|
       3 3x1  |a…b|  |...|
       4 4x1  |a…b·|  |....|
       5 5x1  |a…b··|  |.....|
       6 6x1  |a…界 b|  |......|
       7 7x1  |a…界 b·|  |.......|
      """
    }
  }

  /// Requirement: a text that cuts at words ends its last row after the last whole word that
  /// fits, also when the offered height is below its line limit; a word wider than a row, or
  /// the only word, is cut where the cells run out.
  @Test
  func `a tail cut inside a word ends after the word before it`() {
    var text = TextRows("one two three four five")
    text.cutsAtWords = true
    let tables = [1, 2, 3].map { lines in
      textTable(
        text, widths: 6...14, environment: environment(lineLimit: lines, mode: .tail))
    }
    var single = TextRows("one extraordinarily")
    single.cutsAtWords = true
    let wide = textTable(
      single, widths: 4...10, environment: environment(lineLimit: 1, mode: .tail))
    var plain = TextRows("one two three four five")
    plain.cutsAtWords = false
    let unchanged = textTable(
      plain, widths: 6...14, environment: environment(lineLimit: 2, mode: .tail))
    assertInlineSnapshot(
      of: (tables + [wide, unchanged]).joined(separator: "\n\n"), as: .lines
    ) {
      """
       6 4x1  |one…··|  |......|
       7 4x1  |one…···|  |.......|
       8 8x1  |one two…|  |........|
       9 8x1  |one two…·|  |.........|
      10 8x1  |one two…··|  |..........|
      11 8x1  |one two…···|  |...........|
      12 8x1  |one two…····|  |............|
      13 8x1  |one two…·····|  |.............|
      14 14x1  |one two three…|  |..............|

       6 4x2  |one···|  |......|
              |two…··|  |......|
       7 7x2  |one two|  |.......|
              |three…·|  |.......|
       8 7x2  |one two·|  |........|
              |three…··|  |........|
       9 7x2  |one two··|  |.........|
              |three…···|  |.........|
      10 7x2  |one two···|  |..........|
              |three…····|  |..........|
      11 11x2  |one two····|  |...........|
              |three four…|  |...........|
      12 11x2  |one two·····|  |............|
              |three four…·|  |............|
      13 13x2  |one two three|  |.............|
              |four five····|  |.............|
      14 13x2  |one two three·|  |..............|
              |four five·····|  |..............|

       6 6x3  |one···|  |......|
              |two···|  |......|
              |three…|  |......|
       7 7x3  |one two|  |.......|
              |three··|  |.......|
              |four…··|  |.......|
       8 7x3  |one two·|  |........|
              |three···|  |........|
              |four…···|  |........|
       9 9x3  |one two··|  |.........|
              |three····|  |.........|
              |four five|  |.........|
      10 10x3  |one two···|  |..........|
              |three four|  |..........|
              |five······|  |..........|
      11 10x3  |one two····|  |...........|
              |three four·|  |...........|
              |five·······|  |...........|
      12 10x3  |one two·····|  |............|
              |three four··|  |............|
              |five········|  |............|
      13 13x2  |one two three|  |.............|
              |four five····|  |.............|
      14 13x2  |one two three·|  |..............|
              |four five·····|  |..............|

       4 4x1  |one…|  |....|
       5 4x1  |one…·|  |.....|
       6 6x1  |one e…|  |......|
       7 7x1  |one ex…|  |.......|
       8 8x1  |one ext…|  |........|
       9 9x1  |one extr…|  |.........|
      10 10x1  |one extra…|  |..........|

       6 6x2  |one···|  |......|
              |two t…|  |......|
       7 7x2  |one two|  |.......|
              |three …|  |.......|
       8 8x2  |one two·|  |........|
              |three f…|  |........|
       9 9x2  |one two··|  |.........|
              |three fo…|  |.........|
      10 10x2  |one two···|  |..........|
              |three fou…|  |..........|
      11 11x2  |one two····|  |...........|
              |three four…|  |...........|
      12 12x2  |one two·····|  |............|
              |three four …|  |............|
      13 13x2  |one two three|  |.............|
              |four five····|  |.............|
      14 13x2  |one two three·|  |..............|
              |four five·····|  |..............|
      """
    }
  }

  /// Requirement: a text that cuts at words draws the mark in the style of the span that holds
  /// the first glyph the cut hides, or for a cut at the start the last glyph it hides, the one
  /// beside the mark; any other text draws it in the style the spans share.
  @Test
  func `the mark takes the style of the span the cut falls in`() {
    let spans = [
      TextSpan("ok ", style: Style(attributes: .italic)),
      TextSpan("error text here", style: Style(attributes: .bold)),
    ]
    var cutting = TextRows(spans)
    cutting.cutsAtWords = true
    let plain = TextRows(spans)
    let environments = [TruncationMode.tail, .head, .middle].map {
      environment(lineLimit: 1, mode: $0)
    }
    let tables =
      environments.map {
        textTable(cutting, widths: 8...9, environment: $0)
      } + [textTable(plain, widths: 8...9, environment: environments[0])]
    assertInlineSnapshot(of: tables.joined(separator: "\n\n"), as: .lines) {
      """
       8 3x1  |ok…·····|  |III.....|
       9 9x1  |ok error…|  |IIIBBBBBB|

       8 8x1  |…xt here|  |BBBBBBBB|
       9 9x1  |…ext here|  |BBBBBBBBB|

       8 8x1  |ok e…ere|  |IIIBBBBB|
       9 9x1  |ok e…here|  |IIIBBBBBB|

       8 8x1  |ok erro…|  |IIIBBBB.|
       9 9x1  |ok error…|  |IIIBBBBB.|
      """
    }
  }

  /// Requirement: each truncation mode cuts the last visible row's remainder.
  @Test
  func `each truncation mode cuts the last row's remainder under a row budget`() {
    let text = TextRows("Ship one thing\nlater")
    let tables = [TruncationMode.tail, .head, .middle, .clip].map { mode in
      textTable(text, widths: 1...15, environment: environment(lineLimit: 2, mode: mode))
    }
    assertInlineSnapshot(of: tables.joined(separator: "\n\n"), as: .lines) {
      """
       1 1x2  |S|  |.|
              |…|  |.|
       2 2x2  |Sh|  |..|
              |i…|  |..|
       3 3x2  |Shi|  |...|
              |p …|  |...|
       4 4x2  |Ship|  |....|
              |one…|  |....|
       5 5x2  |Ship·|  |.....|
              |one …|  |.....|
       6 6x2  |Ship··|  |......|
              |one t…|  |......|
       7 7x2  |Ship···|  |.......|
              |one th…|  |.......|
       8 8x2  |Ship one|  |........|
              |thing…··|  |........|
       9 8x2  |Ship one·|  |.........|
              |thing…···|  |.........|
      10 8x2  |Ship one··|  |..........|
              |thing…····|  |..........|
      11 8x2  |Ship one···|  |...........|
              |thing…·····|  |...........|
      12 8x2  |Ship one····|  |............|
              |thing…······|  |............|
      13 8x2  |Ship one·····|  |.............|
              |thing…·······|  |.............|
      14 14x2  |Ship one thing|  |..............|
              |later·········|  |..............|
      15 14x2  |Ship one thing·|  |...............|
              |later··········|  |...............|

       1 1x2  |S|  |.|
              |…|  |.|
       2 2x2  |Sh|  |..|
              |…g|  |..|
       3 3x2  |Shi|  |...|
              |…ng|  |...|
       4 4x2  |Ship|  |....|
              |…ing|  |....|
       5 5x2  |Ship·|  |.....|
              |…hing|  |.....|
       6 6x2  |Ship··|  |......|
              |…thing|  |......|
       7 7x2  |Ship···|  |.......|
              |… thing|  |.......|
       8 8x2  |Ship one|  |........|
              |thing…··|  |........|
       9 8x2  |Ship one·|  |.........|
              |thing…···|  |.........|
      10 8x2  |Ship one··|  |..........|
              |thing…····|  |..........|
      11 8x2  |Ship one···|  |...........|
              |thing…·····|  |...........|
      12 8x2  |Ship one····|  |............|
              |thing…······|  |............|
      13 8x2  |Ship one·····|  |.............|
              |thing…·······|  |.............|
      14 14x2  |Ship one thing|  |..............|
              |later·········|  |..............|
      15 14x2  |Ship one thing·|  |...............|
              |later··········|  |...............|

       1 1x2  |S|  |.|
              |…|  |.|
       2 2x2  |Sh|  |..|
              |i…|  |..|
       3 3x2  |Shi|  |...|
              |p…g|  |...|
       4 4x2  |Ship|  |....|
              |on…g|  |....|
       5 5x2  |Ship·|  |.....|
              |on…ng|  |.....|
       6 6x2  |Ship··|  |......|
              |one…ng|  |......|
       7 7x2  |Ship···|  |.......|
              |one…ing|  |.......|
       8 8x2  |Ship one|  |........|
              |thing…··|  |........|
       9 8x2  |Ship one·|  |.........|
              |thing…···|  |.........|
      10 8x2  |Ship one··|  |..........|
              |thing…····|  |..........|
      11 8x2  |Ship one···|  |...........|
              |thing…·····|  |...........|
      12 8x2  |Ship one····|  |............|
              |thing…······|  |............|
      13 8x2  |Ship one·····|  |.............|
              |thing…·······|  |.............|
      14 14x2  |Ship one thing|  |..............|
              |later·········|  |..............|
      15 14x2  |Ship one thing·|  |...............|
              |later··········|  |...............|

       1 1x2  |S|  |.|
              |h|  |.|
       2 2x2  |Sh|  |..|
              |ip|  |..|
       3 3x2  |Shi|  |...|
              |p o|  |...|
       4 4x2  |Ship|  |....|
              |one·|  |....|
       5 5x2  |Ship·|  |.....|
              |one t|  |.....|
       6 6x2  |Ship··|  |......|
              |one th|  |......|
       7 7x2  |Ship···|  |.......|
              |one thi|  |.......|
       8 8x2  |Ship one|  |........|
              |thing···|  |........|
       9 8x2  |Ship one·|  |.........|
              |thing····|  |.........|
      10 8x2  |Ship one··|  |..........|
              |thing·····|  |..........|
      11 8x2  |Ship one···|  |...........|
              |thing······|  |...........|
      12 8x2  |Ship one····|  |............|
              |thing·······|  |............|
      13 8x2  |Ship one·····|  |.............|
              |thing········|  |.............|
      14 14x2  |Ship one thing|  |..............|
              |later·········|  |..............|
      15 14x2  |Ship one thing·|  |...............|
              |later··········|  |...............|
      """
    }
  }

  /// Requirement: a text offered no width asks for its longest word, with every word on the
  /// row it takes there.
  @Test
  func `a text offered no width is as wide as its longest word`() {
    var state: Void = ()
    let size = TextRows("Ship one\nthing").sizeThatFits(
      ProposedSize(width: 0, height: nil), state: &state, environment: EnvironmentValues()
    )

    #expect(size == TerminalSize(columns: 5, rows: 3))
  }

  /// Requirement: text lays out again at a smaller assigned rectangle and marks the cut.
  @Test
  func `text drawn in fewer rows than it measured marks the last row it draws`() {
    let text = TextRows("Ship one thing")
    var state: Void = ()
    let buffer = withTestFrame(size: TerminalSize(columns: 8, rows: 1)) { frame in
      frame.withRenderRegion(
        in: Rect(
          origin: TerminalPosition(column: 0, row: 0),
          size: TerminalSize(columns: 8, rows: 1))
      ) { region in
        text.render(in: &region, state: &state, environment: EnvironmentValues())
      }
    }.buffer

    #expect(
      (0..<8).map { column in
        if case .grapheme(let grapheme) = buffer[0, column].content {
          grapheme
        } else {
          "·"
        }
      }.joined() == "Ship on…")
  }
}
