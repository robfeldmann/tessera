import CustomDump
import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalANSI
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@testable import TesseraWidgets

/// The Text kind, which the core text view of the same name would hide.

/// What the Text kind draws, at the widths its page draws it at.
@MainActor
@Suite
struct `Text drawing` {
  private let prose =
    "Scanning the project for symbols and imports, then rebuilding the type checker."

  private func span(_ text: String, _ tokens: SpanToken...) -> TextSpan {
    TextSpan(text, tokens: tokens)
  }

  @Test
  func
    `a program's private-use characters stay outside a Nerd Font, a kind's words lose them`()
  {
    let branch = "\u{E0A0} main"
    expectNoDifference(drawnText(Text(branch), columns: 8, rows: 1), branch)
    expectNoDifference(
      drawnText(Text(Substring(branch)), columns: 8, rows: 1), branch)
    expectNoDifference(
      drawnText(Text(words: Spans([TextSpan(branch)])), columns: 8, rows: 1), " main")
  }

  @Test
  func `where a text is cut leaves its line breaks alone, in any order of modifiers`() {
    let words = "one two three four five six"
    let limit: Int? = 2
    let color = Color.ansi(.red)
    func rows(_ view: some View) -> Int {
      drawnText(VStack { view }, columns: 12, rows: 9).split(separator: "\n").count
    }

    #expect(rows(Text(words).truncationMode(.middle)) == 3)
    #expect(rows(Text(words).truncationMode(.middle).lineLimit(limit)) == 2)
    #expect(rows(Text(words).lineLimit(limit).truncationMode(.middle)) == 2)
    #expect(rows(VStack { Text(words).truncationMode(.middle) }.lineLimit(2)) == 2)
    #expect(rows(Text(words).foreground(color).truncationMode(.middle)) == 3)
    #expect(rows(Text(words).truncationMode(.middle).foreground(color)) == 3)
    #expect(
      rows(VStack { Text(words).truncationMode(.middle).lineLimit(nil) }.lineLimit(2))
        == 3)
  }

  @Test
  func `lines that find no room leave a mark and the view below in place`() {
    let five = Text("l1\nl2\nl3\nl4\nl5")
    for text in [five, five.truncationMode(.tail), five.wrap(.none)] {
      let stack = VStack {
        text
        Text("foot")
      }
      expectNoDifference(drawnText(stack, columns: 8, rows: 3), "l1\nl2…\nfoot")
      expectNoDifference(drawnText(text, columns: 8, rows: 3), "l1\nl2\nl3…")
    }
  }

  /// A text of several kept lines draws its lines one by one, apart from a single block.
  @Test(arguments: ["ab", "ab\ncd"])
  func `a primary style set by the app reaches every kept line`(words: String) {
    let primary = Style(foreground: .ansi(.red), attributes: [.italic])
    var environment = EnvironmentValues()
    environment.styleRoles.override(.primary, with: primary)
    let size = TerminalSize(columns: 4, rows: 2)
    var buffer = Buffer(size: size)
    var cursorPosition: TerminalPosition?
    var state: Void = ()
    withUnsafeMutablePointer(to: &buffer) { bufferStorage in
      withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
        Frame(buffer: bufferStorage, cursorPosition: cursorStorage)
          .withRenderRegion(
            in: Rect(column: 0, row: 0, columns: size.columns, rows: size.rows)
          ) { region in
            Text(words).wrap(.none)
              .render(in: &region, state: &state, environment: environment)
          }
      }
    }

    #expect(buffer[0, 0].style == primary)
  }

  @Test
  func `lines a limit hides leave a mark where each source line keeps one row`() {
    let text = Text("one two three\nl2\nl3").wrap(.none)
    expectNoDifference(
      drawnText(text.lineLimit(2), columns: 8, rows: 5), "one two…\nl2…\n\n\n")
    expectNoDifference(
      drawnText(text.lineLimit(2).truncationMode(.clip), columns: 8, rows: 5),
      "one two\nl2\n\n\n")
  }

  @Test
  func `a text cut in the middle draws the same row laid out at the size it measured`() {
    let text = Text("東京 中文 한글 日本語の見出し").lineLimit(1).truncationMode(.middle)
    for columns in 10...24 {
      var state: Void = ()
      let measured = text.sizeThatFits(
        ProposedSize(width: columns, height: 1), state: &state,
        environment: EnvironmentValues())
      expectNoDifference(
        drawnText(text, columns: measured.columns, rows: 1),
        drawnText(text, columns: columns, rows: 1),
        "\(columns) columns")
    }
  }

  @Test
  func `a plain text wraps by word at 80 and at 40 columns`() {
    let text = Text(prose)
    assertInlineSnapshot(of: drawnText(text, columns: 80, rows: 1), as: .lines) {
      """
      Scanning the project for symbols and imports, then rebuilding the type checker.
      """
    }
    assertInlineSnapshot(of: drawnText(text, columns: 40, rows: 3), as: .lines) {
      """
      Scanning the project for symbols and
      imports, then rebuilding the type
      checker.
      """
    }
  }

  @Test
  func `a word wider than the row breaks by character and a char wrap fills each row`() {
    let long = "abcdefghijklmnopqrstuvwxyz and paths like src/routes/seeds.ts."
    assertInlineSnapshot(of: drawnText(Text(long), columns: 12, rows: 6), as: .lines) {
      """
      abcdefghijkl
      mnopqrstuvwx
      yz and paths
      like
      src/routes/s
      eeds.ts.
      """
    }
    assertInlineSnapshot(
      of: drawnText(Text(long).wrap(.character), columns: 12, rows: 6), as: .lines
    ) {
      """
      abcdefghijkl
      mnopqrstuvwx
      yz and paths
      like src/rou
      tes/seeds.ts
      .
      """
    }
  }

  @Test
  func `a keycap draws its glyphs in one cell run and is never broken across rows`() {
    let keys = Text(
      span("ctrl+r", .key), span(" "), span("shift+enter", .key), span(" "),
      span("F5", .key),
      span(" to accept", .dim))
    assertInlineSnapshot(of: drawnText(keys, columns: 40, rows: 1), as: .lines) {
      """
       ⌃R   ⇧⏎   F5  to accept
      """
    }
    assertInlineSnapshot(of: drawnText(keys, columns: 10, rows: 3), as: .lines) {
      """
       ⌃R   ⇧⏎
       F5  to
      accept
      """
    }
  }

  @Test
  func `a path keeps its name and a middle cut drops whole directories first`() {
    let path = Text(
      span("Edited ", .muted), span("app/src/routes/seeds.ts", .path),
      span(" +12", .inserted)
    ).truncationMode(.middle).lineLimit(1)
    assertInlineSnapshot(of: drawnText(path, columns: 40, rows: 1), as: .lines) {
      """
      Edited app/src/routes/seeds.ts +12
      """
    }
    assertInlineSnapshot(of: drawnText(path, columns: 26, rows: 1), as: .lines) {
      """
      Edited …/seeds.ts +12
      """
    }
  }

  @Test
  func `each truncation cuts one row and the mark stands against its words`() {
    for (mode, expected) in [(TruncationMode.tail, "…"), (.middle, "…"), (.head, "…")] {
      let text = Text(prose).wrap(.none).truncationMode(mode)
      let drawn = drawnText(text, columns: 40, rows: 1)
      #expect(drawn.contains(expected))
      #expect(!drawn.contains(" …") && !drawn.contains("… "))
      #expect(drawn.count <= 40)
    }
  }

  @Test
  func `a middle cut keeps no space beside its mark at any width`() {
    let text = Text("I named it Gerald and he is very quiet").lineLimit(1)
      .truncationMode(.middle)
    for columns in 5...30 {
      let drawn = drawnText(text, columns: columns, rows: 1)
      #expect(drawn.contains("…"), "\(columns) columns")
      #expect(!drawn.contains(" …") && !drawn.contains("… "), "\(columns) columns")
    }
  }

  @Test
  func `a line limit ends the last row after its last whole word`() {
    let text = Text("lines=2 " + prose + " " + prose).lineLimit(2)
    assertInlineSnapshot(of: drawnText(text, columns: 40, rows: 2), as: .lines) {
      """
      lines=2 Scanning the project for symbols
      and imports, then rebuilding the type…
      """
    }
    assertInlineSnapshot(of: drawnText(text, columns: 80, rows: 2), as: .lines) {
      """
      lines=2 Scanning the project for symbols and imports, then rebuilding the type
      checker. Scanning the project for symbols and imports, then rebuilding the type…
      """
    }
  }

  @Test
  func
    `an icon span draws its glyph and a gap cell and an unlisted codepoint draws nothing`()
  {
    let icons = Text(
      span("\u{F00C}", .icon, .success), span("done"), span(" "), span("\u{E000}", .icon),
      span("gone"))
    assertInlineSnapshot(of: drawnText(icons, columns: 20, rows: 1), as: .lines) {
      """
      ✔ done gone
      """
    }
  }

  @Test
  func
    `a wrapped and clamped text holding line breaks draws each line inside its bounds`()
    async throws
  {
    let two = Text("first line too long for the row\nsecond line").lineLimit(3)
    assertInlineSnapshot(of: drawnText(two, columns: 16, rows: 4), as: .lines) {
      """
      first line too
      long for the row
      second line

      """
    }
    for columns in [8, 16, 40] {
      let found = try await violations(of: { two }, columns: columns, rows: 4)
      #expect(errors(in: found).isEmpty, "at \(columns) columns: \(found.map(\.text))")
    }
  }

  @Test
  func `the prose measure caps a wide text at 80 cells`() {
    let wide = Text(String(repeating: "word ", count: 40)).measure(.prose)
    let rows = drawnText(wide, columns: 120, rows: 4).split(separator: "\n")
    #expect(rows.allSatisfy { $0.count <= 80 })
    #expect(rows.first?.count ?? 0 > 40)
  }

  @Test(arguments: [TextWrap.none, .character])
  func `a line or paragraph separator starts a line however the text wraps`(
    wrap: TextWrap
  ) {
    let text = Text("ab\u{2028}cd\u{2029}ef\r\ngh").wrap(wrap)
    #expect(drawnText(text, columns: 8, rows: 5) == "ab\ncd\nef\ngh\n")
  }
}
