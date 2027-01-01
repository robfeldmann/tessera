import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private let pairs = [
  KeyValueItem("context", "prod"),
  KeyValueItem("namespace", "default"),
  KeyValueItem("pods", "9 running"),
  KeyValueItem("region", "eu-west-1"),
]

private let inlinePairs = [
  KeyValueItem("branch", "main"),
  KeyValueItem("ahead", "2"),
  KeyValueItem("draft", "yes"),
]

@MainActor
@Suite
struct `KeyValueView kind` {
  @Test
  func
    `draws the grid with a key column as wide as the widest key and values two cells after it`()
    async throws
  {
    for columns in [80, 40] {
      let picture = try await drawnPicture(KeyValueView(pairs), columns: columns, rows: 4)
      assertInlineSnapshot(of: picture.text, as: .lines) {
        """
        context    prod
        namespace  default
        pods       9 running
        region     eu-west-1
        """
      }
    }
  }

  @Test
  func `colours keys in secondary and values in primary`() async throws {
    let picture = try await drawnPicture(KeyValueView(pairs), columns: 40, rows: 4)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      context    prod
      namespace  default
      pods       9 running
      region     eu-west-1
      ── style ──
      AAAAAAA....BBBB
      AAAAAAAAA..BBBBBBB
      AAAA.......BBBBBBBBB
      AAAAAA.....BBBBBBBBB
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary

      """
    }
  }

  @Test
  func `draws no colour under NO_COLOR and keeps the text`() async throws {
    let picture = try await drawnPicture(
      KeyValueView(pairs), columns: 40, rows: 4, profile: .noColor)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      context    prod
      namespace  default
      pods       9 running
      region     eu-west-1
      ── style ──
      AAAAAAA
      AAAAAAAAA
      AAAA
      AAAAAA
      ── legend ──
      .  default
      A  dim

      """
    }
    #expect(picture.rows.first == "context    prod")
  }

  @Test
  func `draws the inline layout as pairs on one line joined by a separator`() async throws
  {
    let picture = try await drawnPicture(
      KeyValueView(inlinePairs).keyValueViewStyle(.inline), columns: 40, rows: 1)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      branch main · ahead 2 · draft yes
      """
    }
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      branch main · ahead 2 · draft yes
      ── style ──
      AAAAAA.BBBB.C.AAAAA.B.C.AAAAA.BBB
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary
      C  fg=border

      """
    }
  }

  @Test
  func `draws the inline separator as a bar in ASCII`() async throws {
    let picture = try await drawnPicture(
      KeyValueView(inlinePairs).keyValueViewStyle(.inline), columns: 40, rows: 1,
      profile: .ascii)
    #expect(picture.text == "branch main | ahead 2 | draft yes")
  }

  @Test
  func `wraps the inline layout between pairs and leaves no separator at a line's end`()
    async throws
  {
    for (columns, expected) in [
      (22, "branch main · ahead 2\ndraft yes"),
      (20, "branch main\nahead 2 · draft yes"),
      (10, "branch\nmain\nahead 2\ndraft yes"),
    ] {
      let picture = try await drawnPicture(
        KeyValueView(inlinePairs).keyValueViewStyle(.inline), columns: columns,
        rows: expected.split(separator: "\n").count)
      #expect(picture.text == expected, "\(columns) columns")
    }
  }

  @Test
  func `wraps a pair wider than its line by word and never inside a key that fits`()
    async throws
  {
    for (columns, expected) in [
      (12, "branch main\nahead 2\ndraft yes"),
      (9, "branch\nmain\nahead 2\ndraft yes"),
    ] {
      let picture = try await drawnPicture(
        KeyValueView(inlinePairs).keyValueViewStyle(.inline), columns: columns,
        rows: expected.split(separator: "\n").count)
      #expect(picture.text == expected, "\(columns) columns")
    }
  }

  @Test
  func `keeps a key on one line and wraps a value within its column`() async throws {
    let items = [
      KeyValueItem("namespace", "default"),
      KeyValueItem("note", "a value that has to wrap in its column"),
      KeyValueItem("pods", "9"),
    ]
    let picture = try await drawnPicture(KeyValueView(items), columns: 24, rows: 5)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      namespace  default
      note       a value that
                 has to wrap
                 in its column
      pods       9
      """
    }
  }

  @Test
  func `stacks a row whose value column is narrower than 8 cells`() async throws {
    let items = [
      KeyValueItem("namespace", "default"), KeyValueItem("pods", "nine running"),
    ]
    let picture = try await drawnPicture(KeyValueView(items), columns: 12, rows: 4)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      namespace
      default
      pods
      nine running
      """
    }
  }

  @Test
  func `holds the grid down to 19 columns and stacks every row at 18`() async throws {
    let held = try await drawnPicture(KeyValueView(pairs), columns: 19, rows: 6)
    assertInlineSnapshot(of: held.text, as: .lines) {
      """
      context    prod
      namespace  default
      pods       9
                 running
      region     eu-west-
                 1
      """
    }
    let stacked = try await drawnPicture(KeyValueView(pairs), columns: 18, rows: 8)
    assertInlineSnapshot(of: stacked.text, as: .lines) {
      """
      context
      prod
      namespace
      default
      pods
      9 running
      region
      eu-west-1
      """
    }
  }

  @Test
  func `keeps the widest key's column while a long list is cut to its first rows`()
    async throws
  {
    let items = [
      KeyValueItem("a", "one"), KeyValueItem("b", "two"),
      KeyValueItem("widest key", "three"),
    ]
    let picture = try await drawnPicture(
      KeyValueView(items).frame(height: 2), columns: 30, rows: 2)
    #expect(picture.text == "a           one\nb           two")
  }

  @Test
  func `measures the grid at its ideal size and does not stretch`() {
    let grid = KeyValueView(pairs)
    #expect(
      measuredSize(grid, ProposedSize(width: nil, height: nil))
        == TerminalSize(columns: 20, rows: 4))
    #expect(
      measuredSize(grid, ProposedSize(width: 20, height: 4))
        == TerminalSize(columns: 20, rows: 4))
    #expect(
      measuredSize(grid, ProposedSize(width: 80, height: nil))
        == TerminalSize(columns: 20, rows: 4))
  }

  @Test
  func `measures the inline line at its ideal width and wraps it under a narrower one`() {
    let line = KeyValueView(inlinePairs).keyValueViewStyle(.inline)
    #expect(
      measuredSize(line, ProposedSize(width: 33, height: 1))
        == TerminalSize(columns: 33, rows: 1))
    #expect(measuredSize(line, ProposedSize(width: 20, height: nil)).rows == 2)
  }

  @Test
  func `stacks every row when offered 8 cells and takes the wrapped lines`() {
    let size = measuredSize(KeyValueView(pairs), ProposedSize(width: 8, height: nil))
    #expect(size.columns == 8)
    // The 9-cell key `namespace` is wider than the row, so it wraps too: the keys take 5
    // rows and the values 1, 1, 2 and 2.
    #expect(size.rows == 11)
  }

  @Test
  func `draws a value span in the role of its token and a key span as a key`()
    async throws
  {
    let items = [
      KeyValueItem("context", [TextSpan("prod", tokens: [.error, .strong])]),
      KeyValueItem([TextSpan("region", tokens: [.dim])], "eu-west-1"),
      KeyValueItem([TextSpan("pods", tokens: [.strong])], "9"),
      KeyValueItem([TextSpan("state", tokens: [.warning])], "up"),
    ]
    let picture = try await drawnPicture(KeyValueView(items), columns: 40, rows: 4)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      context  prod
      region   eu-west-1
      pods     9
      state    up
      ── style ──
      AAAAAAA..BBBB
      AAAAAA...CCCCCCCCC
      DDDD.....C
      EEEEE....CC
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=error bold
      C  fg=primary
      D  fg=secondary bold
      E  fg=warning

      """
    }
  }
}

/// Facts whose values carry a toned icon, one of each tone, after a plain one.
private let tonedPairs = [
  KeyValueItem("plain", "none", icon: .fileCode),
  KeyValueItem("ok", "success", icon: .fileCode, tone: .success),
  KeyValueItem("warn", "warning", icon: .fileCode, tone: .warning),
  KeyValueItem("bad", "error", icon: .fileCode, tone: .error),
  KeyValueItem("note", "info", icon: .fileCode, tone: .info),
  KeyValueItem("wait", "pending", icon: .fileCode, tone: .pending),
  KeyValueItem("quiet", "muted", icon: .fileCode, tone: .muted),
  KeyValueItem("flat", "neutral", icon: .fileCode, tone: .neutral),
]

@MainActor
@Suite
struct `KeyValueView tone` {
  @Test
  func `colours the icon in the tone's role and leaves the key and the value`()
    async throws
  {
    let picture = try await toneFacts(
      KeyValueView(tonedPairs), columns: 30, rows: 8, glyphs: .unicode)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      plain  ▯ none
      ok     ▯ success
      warn   ▯ warning
      bad    ▯ error
      note   ▯ info
      wait   ▯ pending
      quiet  ▯ muted
      flat   ▯ neutral
      ── style ──
      AAAAA..BBCCCC
      AA.....DDCCCCCCC
      AAAA...EECCCCCCC
      AAA....FFCCCCC
      AAAA...GGCCCC
      AAAA...HHCCCCCCC
      AAAAA..AACCCCC
      AAAA...CCCCCCCCC
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=accent
      C  fg=primary
      D  fg=success
      E  fg=warning
      F  fg=error
      G  fg=info
      H  fg=pending

      """
    }
  }

  @Test
  func
    `colours the value when a fact has a tone and no icon, keeping a span's own colour`()
    async throws
  {
    let items = [
      KeyValueItem("plain", "none"),
      KeyValueItem("ok", "success", tone: .success),
      KeyValueItem("bad", "error", tone: .error),
      KeyValueItem("span", [TextSpan("muted span", tokens: [.muted])], tone: .warning),
      KeyValueItem(
        "mixed", [TextSpan("bold", tokens: [.strong]), TextSpan(" part")], tone: .info),
    ]
    let picture = try await toneFacts(
      KeyValueView(items), columns: 30, rows: 5, glyphs: .unicode)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      plain  none
      ok     success
      bad    error
      span   muted span
      mixed  bold part
      ── style ──
      AAAAA..BBBB
      AA.....CCCCCCC
      AAA....DDDDD
      AAAA...AAAAAAAAAA
      AAAAA..EEEEFFFFF
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary
      C  fg=success
      D  fg=error
      E  fg=primary bold
      F  fg=info

      """
    }
  }

  @Test
  func `aligns the values of a mixed list in the grid, the icon inside the value column`()
    async throws
  {
    let items = [
      KeyValueItem("name", "tessera"),
      KeyValueItem("build", "passing", icon: .fileCode, tone: .success),
      KeyValueItem("tests", "4 failing", icon: .fileCode, tone: .error),
      KeyValueItem("owner", "rob"),
    ]
    for columns in [80, 40] {
      let picture = try await toneFacts(
        KeyValueView(items), columns: columns, rows: 4, glyphs: .unicode)
      assertInlineSnapshot(of: picture.text, as: .lines) {
        """
        name   tessera
        build  ▯ passing
        tests  ▯ 4 failing
        owner  rob
        """
      }
    }
  }

  @Test
  func `draws the icon before the value of an inline pair, one blank after it`()
    async throws
  {
    let items = [
      KeyValueItem("branch", "main"),
      KeyValueItem("build", "passing", icon: .fileCode, tone: .success),
      KeyValueItem("tests", "failing", tone: .error),
    ]
    let picture = try await toneFacts(
      KeyValueView(items).keyValueViewStyle(.inline), columns: 60, rows: 1,
      glyphs: .unicode)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      branch main · build ▯ passing · tests failing
      ── style ──
      AAAAAA.BBBB.C.AAAAA.DDBBBBBBB.C.AAAAA.EEEEEEE
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary
      C  fg=border
      D  fg=success
      E  fg=error

      """
    }
  }

  @Test
  func `measures the value column and wraps a value with its icon`() async throws {
    let items = [
      KeyValueItem("namespace", "default"),
      KeyValueItem("note", "a value that has to wrap", icon: .fileCode, tone: .info),
      KeyValueItem("pods", "9"),
    ]
    let picture = try await toneFacts(
      KeyValueView(items), columns: 24, rows: 5, glyphs: .unicode)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      namespace  default
      note       ▯ a value
                 that has to
                 wrap
      pods       9
      """
    }
    let stacked = try await toneFacts(
      KeyValueView(items), columns: 12, rows: 8, glyphs: .unicode)
    assertInlineSnapshot(of: stacked.text, as: .lines) {
      """
      namespace
      default
      note
      ▯ a value
      that has to
      wrap
      pods
      9
      """
    }
  }

  @Test
  func `draws a listed icon in ASCII and the label's tone where the charset has none`()
    async throws
  {
    // `rocket` has an ASCII form; `fileCode` has none.
    let items = [
      KeyValueItem("plain", "none"),
      KeyValueItem("rocket", "success", icon: .rocket, tone: .success),
      KeyValueItem("file", "success", icon: .fileCode, tone: .success),
    ]
    let picture = try await toneFacts(
      KeyValueView(items), columns: 30, rows: 3, glyphs: .ascii)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      plain   none
      rocket  ^ success
      file    success
      ── style ──
      AAAAA...BBBB
      AAAAAA..CCBBBBBBB
      AAAA....CCCCCCC
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary
      C  fg=success

      """
    }
  }

  @Test
  func `draws a toned icon in the Nerd Font charset, the legacy dot included`()
    async throws
  {
    let items = [
      KeyValueItem("plain", "none", icon: .fileCode),
      KeyValueItem("ok", "success", icon: .fileCode, tone: .success),
      KeyValueItem("dot", "enabled", icon: .enabled, tone: .error),
    ]
    let picture = try await toneFacts(
      KeyValueView(items), columns: 30, rows: 3, glyphs: .nerdFont)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      plain  ▯ none
      ok     ▯ success
      dot     enabled
      ── style ──
      AAAAA..BBCCCC
      AA.....DDCCCCCCC
      AAA....EECCCCCCC
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=accent
      C  fg=primary
      D  fg=success
      E  fg=error

      """
    }
  }

  @Test
  func `draws a fact with no tone as it always drew, the icon in accent`() async throws {
    let picture = try await toneFacts(
      KeyValueView([KeyValueItem("ok", "success", icon: .fileCode)]), columns: 30,
      rows: 1,
      glyphs: .unicode)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ok  ▯ success
      ── style ──
      AA..BBCCCCCCC
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=accent
      C  fg=primary

      """
    }
  }

  @Test
  func `puts a tone and an icon in the item's description`() {
    let item = KeyValueItem("k", "v", icon: .file, tone: .warning)

    #expect(
      item.descriptionValue
        == .record([
          "key": .spans(["k"]), "value": .spans(["v"]),
          "icon": IconName.file.descriptionValue, "tone": Tone.warning.descriptionValue,
        ]))
    #expect(
      KeyValueItem("k", "v").descriptionValue
        == .record(["key": .spans(["k"]), "value": .spans(["v"])]))
    #expect(KeyValueItem.fields == ["icon", "key", "tone", "value"])
  }
}

/// `content` drawn with the probe palette, which names each colour by its role, in the
/// `glyphs` charset.
@MainActor
private func toneFacts<Content: View>(
  _ content: Content, columns: Int, rows: Int, glyphs: TerminalGlyphs
) async throws -> DrawnPicture {
  let grid = try await screen(
    of: { content }, columns: columns, rows: rows,
    profile: TerminalProfile(colors: .truecolor, glyphs: glyphs, theme: .probe))
  return DrawnPicture(rows: grid.textRows, styles: try grid.styledGridText())
}
