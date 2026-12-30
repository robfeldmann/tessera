import InlineSnapshotTesting
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTestSupport
import Testing

@testable import TesseraCore

/// `Text` under a line limit: what it measures and draws at every width from 0 to one past
/// its natural width, in each truncation mode.
///
/// Each table row is the proposed width, the measured size, the cells drawn inside the
/// proposed width (`·` is a blank cell, a wide grapheme shows once over its two cells), and
/// each cell's style (`.` unstyled, `B` bold).
struct TextTruncationTests {
  private static let bold = Style(attributes: [.bold])

  /// Two-cell graphemes, a combining mark, and spans that change style inside the cut:
  /// `ab` unstyled, `東京` bold, `éx` unstyled. Its natural width is 8.
  private static var mixed: TextRows {
    TextRows(TextSpan("ab"), TextSpan("東京", style: bold), TextSpan("e\u{301}x"))
  }

  private func environment(
    lineLimit: Int? = 1,
    mode: TruncationMode = .tail
  ) -> EnvironmentValues {
    var environment = EnvironmentValues()
    environment.lineLimit = lineLimit
    environment.truncationMode = mode
    return environment
  }

  /// Measures and draws `text` at every width from 0 to `natural + 1`, one table row each.
  private func table(
    _ text: TextRows,
    natural: Int,
    environment: EnvironmentValues
  ) -> String {
    textTable(text, widths: 0...(natural + 1), environment: environment)
  }

  /// Requirement: text does not wrap under a nil width proposal.
  @Test
  func `without a width text keeps its natural size whatever the height`() {
    var state: Void = ()
    let sizes = [nil, 1, 2, 9].map { height in
      Self.mixed.sizeThatFits(
        ProposedSize(width: nil, height: height), state: &state,
        environment: EnvironmentValues()
      )
    }

    #expect(sizes == Array(repeating: TerminalSize(columns: 8, rows: 1), count: 4))
  }

  @Test
  func
    `tail-truncated text is the default and uses the mark at a grapheme-safe boundary`()
  {
    assertInlineSnapshot(
      of: table(Self.mixed, natural: 8, environment: environment(mode: .tail)), as: .lines
    ) {
      """
       0 0x1  ||  ||
       1 1x1  |…|  |.|
       2 2x1  |a…|  |..|
       3 3x1  |ab…|  |...|
       4 4x1  |ab·…|  |....|
       5 5x1  |ab東…|  |..BB.|
       6 6x1  |ab東·…|  |..BB..|
       7 7x1  |ab東京…|  |..BBBB.|
       8 8x1  |ab東京éx|  |..BBBB..|
       9 8x1  |ab東京éx·|  |..BBBB...|
      """
    }
  }

  @Test
  func `head-truncated text keeps trailing cells behind a leading mark`() {
    assertInlineSnapshot(
      of: table(Self.mixed, natural: 8, environment: environment(mode: .head)), as: .lines
    ) {
      """
       0 0x1  ||  ||
       1 1x1  |…|  |.|
       2 2x1  |…x|  |..|
       3 3x1  |…éx|  |...|
       4 4x1  |…·éx|  |....|
       5 5x1  |…京éx|  |.BB..|
       6 6x1  |…·京éx|  |..BB..|
       7 7x1  |…東京éx|  |.BBBB..|
       8 8x1  |ab東京éx|  |..BBBB..|
       9 8x1  |ab東京éx·|  |..BBBB...|
      """
    }
  }

  @Test
  func `middle-truncated text keeps at most ceil((width - 1) / 2) leading cells`() {
    assertInlineSnapshot(
      of: table(Self.mixed, natural: 8, environment: environment(mode: .middle)),
      as: .lines
    ) {
      """
       0 0x1  ||  ||
       1 1x1  |…|  |.|
       2 2x1  |a…|  |..|
       3 3x1  |a…x|  |...|
       4 4x1  |ab…x|  |....|
       5 5x1  |ab…éx|  |.....|
       6 6x1  |ab…·éx|  |......|
       7 7x1  |ab…京éx|  |...BB..|
       8 8x1  |ab東京éx|  |..BBBB..|
       9 8x1  |ab東京éx·|  |..BBBB...|
      """
    }
  }

  @Test
  func `the ascii charset marks every truncation with a tilde`() {
    var ascii = EnvironmentValues()
    ascii.charset = .ascii
    let hidden = TextRows("deploys\nnotes")
    let tables = [TruncationMode.tail, .head, .middle].map { mode in
      var environment = ascii
      environment.lineLimit = 1
      environment.truncationMode = mode
      return table(hidden, natural: 8, environment: environment).split(separator: "\n")
        .filter { $0.hasPrefix(" 4") }.joined(separator: "\n")
    }
    var wrapped = ascii
    wrapped.lineLimit = 2

    assertInlineSnapshot(
      of: tables.joined(separator: "\n") + "\n\n"
        + table(TextRows("release\nnotes\nlater"), natural: 7, environment: wrapped)
        .split(separator: "\n").suffix(4).joined(separator: "\n"),
      as: .lines
    ) {
      """
       4 4x1  |dep~|  |....|
       4 4x1  |~oys|  |....|
       4 4x1  |de~s|  |....|

       7 7x2  |release|  |.......|
              |notes~·|  |.......|
       8 7x2  |release·|  |........|
              |notes~··|  |........|
      """
    }
  }

  @Test
  func `hidden source lines end the last visible row in the mark in every mode`() {
    let text = TextRows("deploys\nnotes")
    let tables = [TruncationMode.tail, .head, .middle].map { mode in
      table(text, natural: 8, environment: environment(mode: mode))
    }

    assertInlineSnapshot(of: tables.joined(separator: "\n\n"), as: .lines) {
      """
       0 0x1  ||  ||
       1 1x1  |…|  |.|
       2 2x1  |d…|  |..|
       3 3x1  |de…|  |...|
       4 4x1  |dep…|  |....|
       5 5x1  |depl…|  |.....|
       6 6x1  |deplo…|  |......|
       7 7x1  |deploy…|  |.......|
       8 8x1  |deploys…|  |........|
       9 8x1  |deploys…·|  |.........|

       0 0x1  ||  ||
       1 1x1  |…|  |.|
       2 2x1  |…s|  |..|
       3 3x1  |…ys|  |...|
       4 4x1  |…oys|  |....|
       5 5x1  |…loys|  |.....|
       6 6x1  |…ploys|  |......|
       7 7x1  |deploy…|  |.......|
       8 8x1  |deploys…|  |........|
       9 8x1  |deploys…·|  |.........|

       0 0x1  ||  ||
       1 1x1  |…|  |.|
       2 2x1  |d…|  |..|
       3 3x1  |d…s|  |...|
       4 4x1  |de…s|  |....|
       5 5x1  |de…ys|  |.....|
       6 6x1  |dep…ys|  |......|
       7 7x1  |deploy…|  |.......|
       8 8x1  |deploys…|  |........|
       9 8x1  |deploys…·|  |.........|
      """
    }
  }

  @Test
  func `hidden lines that are all empty earn no mark`() {
    let tables = [TextRows("notes\n"), TextRows("\n"), TextRows("a\n\nb")].map { text in
      table(text, natural: 5, environment: environment())
    }

    assertInlineSnapshot(of: tables.joined(separator: "\n\n"), as: .lines) {
      """
       0 0x1  ||  ||
       1 1x1  |…|  |.|
       2 2x1  |n…|  |..|
       3 3x1  |no…|  |...|
       4 4x1  |not…|  |....|
       5 5x1  |notes|  |.....|
       6 5x1  |notes·|  |......|

       0 0x1  ||  ||
       1 0x1  |·|  |.|
       2 0x1  |··|  |..|
       3 0x1  |···|  |...|
       4 0x1  |····|  |....|
       5 0x1  |·····|  |.....|
       6 0x1  |······|  |......|

       0 0x1  ||  ||
       1 1x1  |…|  |.|
       2 2x1  |a…|  |..|
       3 2x1  |a…·|  |...|
       4 2x1  |a…··|  |....|
       5 2x1  |a…···|  |.....|
       6 2x1  |a…····|  |......|
      """
    }
  }

  @Test
  func `middle truncation gives a cell the leading side cannot use to the trailing side`()
  {
    assertInlineSnapshot(
      of: table(TextRows("東京大"), natural: 6, environment: environment(mode: .middle)),
      as: .lines
    ) {
      """
       0 0x1  ||  ||
       1 1x1  |…|  |.|
       2 2x1  |…·|  |..|
       3 3x1  |…大|  |...|
       4 4x1  |東…·|  |....|
       5 5x1  |東…大|  |.....|
       6 6x1  |東京大|  |......|
       7 6x1  |東京大·|  |.......|
      """
    }
  }

  @Test
  func `clipped text takes no width for the spaces its cut leaves at the end`() {
    assertInlineSnapshot(
      of: table(TextRows("東京 ab"), natural: 7, environment: environment(mode: .clip)),
      as: .lines
    ) {
      """
       0 0x1  ||  ||
       1 0x1  |·|  |.|
       2 2x1  |東|  |..|
       3 2x1  |東·|  |...|
       4 4x1  |東京|  |....|
       5 4x1  |東京·|  |.....|
       6 6x1  |東京 a|  |......|
       7 7x1  |東京 ab|  |.......|
       8 7x1  |東京 ab·|  |........|
      """
    }
  }

  @Test
  func `a line limit above one wraps the rows before the last one`() {
    let text = TextRows("release\nnotes\nlater")

    assertInlineSnapshot(
      of: table(text, natural: 7, environment: environment(lineLimit: 2)), as: .lines
    ) {
      """
       0 7x2  ||  ||
              ||  ||
       1 1x2  |r|  |.|
              |…|  |.|
       2 2x2  |re|  |..|
              |l…|  |..|
       3 3x2  |rel|  |...|
              |ea…|  |...|
       4 4x2  |rele|  |....|
              |ase…|  |....|
       5 5x2  |relea|  |.....|
              |se…··|  |.....|
       6 6x2  |releas|  |......|
              |e…····|  |......|
       7 7x2  |release|  |.......|
              |notes…·|  |.......|
       8 7x2  |release·|  |........|
              |notes…··|  |........|
      """
    }
  }

  @Test
  func `a grapheme cluster that spans a span seam takes the first span's attributes`() {
    let text = TextRows(TextSpan("ae"), TextSpan("\u{301}b", style: Self.bold))

    assertInlineSnapshot(
      of: table(text, natural: 3, environment: environment(mode: .tail)), as: .lines
    ) {
      """
       0 0x1  ||  ||
       1 1x1  |…|  |.|
       2 2x1  |a…|  |..|
       3 3x1  |aéb|  |..B|
       4 3x1  |aéb·|  |..B.|
      """
    }
  }

  @Test
  func `truncation mark takes only the attributes every span shares`() {
    let underline = Style(attributes: [.bold], underlineStyle: .single)
    let text = TextRows(
      TextSpan("abc", style: Self.bold), TextSpan("def", style: underline))
    var state: Void = ()
    let size = TerminalSize(columns: 3, rows: 1)
    let buffer = withTestFrame(size: size) { frame in
      frame.withRenderRegion(
        in: Rect(origin: TerminalPosition(column: 0, row: 0), size: size)
      ) { region in
        text.render(in: &region, state: &state, environment: environment())
      }
    }.buffer

    #expect(buffer[0, 2].content == .grapheme("…"))
    #expect(buffer[0, 2].style == Self.bold)
  }

  @Test
  func `line limit and truncation mode inherit from the nearest ancestor`() {
    struct Label: View {
      var body: some View {
        TextRows("crates/tui")
      }
    }

    let size = TerminalSize(columns: 6, rows: 1)
    let graph = ViewGraph(
      root: { Label().truncationMode(.head).lineLimit(1) }, size: size)
    let buffer = withTestFrame(size: size) { graph.render(into: $0) }.buffer

    assertInlineSnapshot(of: buffer, as: .bufferState) {
      """
      … s / t u i
      """
    }
  }

  @Test
  func `invalid line limit traps before layout`() async {
    await #expect(processExitsWith: .failure) {
      var environment = EnvironmentValues()
      environment.lineLimit = -1
    }
    await #expect(processExitsWith: .failure) {
      let size = TerminalSize(columns: 1, rows: 1)
      let graph = ViewGraph(
        root: { TextRows("a").environment(\.lineLimit, 0) }, size: size)
      _ = withTestFrame(size: size) { graph.render(into: $0) }
    }
    await #expect(processExitsWith: .failure) {
      let size = TerminalSize(columns: 1, rows: 1)
      let graph = ViewGraph(root: { TextRows("a").lineLimit(0) }, size: size)
      _ = withTestFrame(size: size) { graph.render(into: $0) }
    }
  }

  /// Requirement: a character the buffer skips keeps the graphemes on either side apart.
  @Test
  func `a skipped character keeps the graphemes on either side apart`() {
    let text = TextRows("🇺\t🇸x")
    var state: Void = ()
    let size = text.sizeThatFits(
      ProposedSize(width: nil, height: nil), state: &state,
      environment: EnvironmentValues())
    let buffer = withTestFrame(size: size) { frame in
      frame.withRenderRegion(
        in: Rect(origin: TerminalPosition(column: 0, row: 0), size: size)
      ) { region in
        text.render(in: &region, state: &state, environment: EnvironmentValues())
      }
    }.buffer

    #expect(size == TerminalSize(columns: 5, rows: 1))
    #expect(buffer[0, 0].content == .grapheme("🇺"))
    #expect(buffer[0, 2].content == .grapheme("🇸"))
    #expect(buffer[0, 4].content == .grapheme("x"))
  }
}
