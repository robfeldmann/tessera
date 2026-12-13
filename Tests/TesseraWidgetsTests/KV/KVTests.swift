import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private let pairs = [
  KVItem("context", "prod"),
  KVItem("namespace", "default"),
  KVItem("pods", "9 running"),
  KVItem("region", "eu-west-1"),
]

private let inlinePairs = [
  KVItem("branch", "main"),
  KVItem("ahead", "2"),
  KVItem("dirty", "yes"),
]

@MainActor
@Suite
struct `KV kind` {
  @Test
  func
    `draws the grid with a key column as wide as the widest key and values two cells after it`()
    async throws
  {
    for columns in [80, 40] {
      let picture = try await drawnPicture(KV(pairs), columns: columns, rows: 4)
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
    let picture = try await drawnPicture(KV(pairs), columns: 40, rows: 4)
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
      KV(pairs), columns: 40, rows: 4, profile: .noColor)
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
      KV(inlinePairs, layout: .inline), columns: 40, rows: 1)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      branch main · ahead 2 · dirty yes
      """
    }
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      branch main · ahead 2 · dirty yes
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
      KV(inlinePairs, layout: .inline), columns: 40, rows: 1, profile: .ascii)
    #expect(picture.text == "branch main | ahead 2 | dirty yes")
  }

  @Test
  func `wraps the inline layout between pairs and leaves no separator at a line's end`()
    async throws
  {
    for (columns, expected) in [
      (22, "branch main · ahead 2\ndirty yes"),
      (20, "branch main\nahead 2 · dirty yes"),
      (10, "branch\nmain\nahead 2\ndirty yes"),
    ] {
      let picture = try await drawnPicture(
        KV(inlinePairs, layout: .inline), columns: columns,
        rows: expected.split(separator: "\n").count)
      #expect(picture.text == expected, "\(columns) columns")
    }
  }

  @Test
  func `wraps a pair wider than its line by word and never inside a key that fits`()
    async throws
  {
    for (columns, expected) in [
      (12, "branch main\nahead 2\ndirty yes"),
      (9, "branch\nmain\nahead 2\ndirty yes"),
    ] {
      let picture = try await drawnPicture(
        KV(inlinePairs, layout: .inline), columns: columns,
        rows: expected.split(separator: "\n").count)
      #expect(picture.text == expected, "\(columns) columns")
    }
  }

  @Test
  func `keeps a key on one line and wraps a value within its column`() async throws {
    let items = [
      KVItem("namespace", "default"),
      KVItem("note", "a value that has to wrap in its column"),
      KVItem("pods", "9"),
    ]
    let picture = try await drawnPicture(KV(items), columns: 24, rows: 5)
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
    let items = [KVItem("namespace", "default"), KVItem("pods", "nine running")]
    let picture = try await drawnPicture(KV(items), columns: 12, rows: 4)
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
    let held = try await drawnPicture(KV(pairs), columns: 19, rows: 6)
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
    let stacked = try await drawnPicture(KV(pairs), columns: 18, rows: 8)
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
    let items = [KVItem("a", "one"), KVItem("b", "two"), KVItem("widest key", "three")]
    let picture = try await drawnPicture(
      KV(items).frame(height: 2), columns: 30, rows: 2)
    #expect(picture.text == "a           one\nb           two")
  }

  @Test
  func `measures the grid at its ideal size and does not stretch`() {
    let grid = KV(pairs)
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
    let line = KV(inlinePairs, layout: .inline)
    #expect(
      measuredSize(line, ProposedSize(width: 33, height: 1))
        == TerminalSize(columns: 33, rows: 1))
    #expect(measuredSize(line, ProposedSize(width: 20, height: nil)).rows == 2)
  }

  @Test
  func `stacks every row when offered 8 cells and takes the wrapped lines`() {
    let size = measuredSize(KV(pairs), ProposedSize(width: 8, height: nil))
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
      KVItem("context", [TextSpan("prod", tokens: [.error, .strong])]),
      KVItem([TextSpan("region", tokens: [.dim])], "eu-west-1"),
      KVItem([TextSpan("pods", tokens: [.strong])], "9"),
      KVItem([TextSpan("state", tokens: [.warning])], "up"),
    ]
    let picture = try await drawnPicture(KV(items), columns: 40, rows: 4)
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
