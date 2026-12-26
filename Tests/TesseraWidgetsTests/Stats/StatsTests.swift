import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private let overview = [
  StatsItem("Services", value: "24", sub: "2 lagging"),
  StatsItem("Failure rate", value: "0.42%", sub: "last quarter hour", tone: .warning),
  StatsItem("Response time", value: "182 ms"),
  StatsItem("Deploys this week", value: "7", sub: "1 reverted"),
]

private let alerts = [
  StatsItem("Open alerts", value: "3", sub: "1 paging", tone: .error),
  StatsItem("Queue", value: "0", tone: .success),
]

private let service = [
  StatsItem("Requests", value: "1.2k/s", sub: "+4% on last hour"),
  StatsItem("Error rate", value: "0.42%", sub: "SLO 0.50%", tone: .warning),
  StatsItem("Median wait", value: "182 ms", sub: "budget 250 ms"),
  StatsItem("Updates today", value: "3", sub: "1 reverted"),
]

/// Expects `content` at the wireframe's width to draw `wireframe`, on a terminal that tells
/// every role apart.
@MainActor
private func expectDrawing(
  _ content: some View, is wireframe: Wireframe,
  sourceLocation: SourceLocation = #_sourceLocation
) async throws {
  let screen = try await screen(
    of: { content }, columns: wireframe.columns, rows: wireframe.rowCount,
    profile: TerminalProfile(colors: .truecolor, theme: .probe))
  let difference = wireframe.difference(
    from: screen, column: 0, row: 0, isWholeScreen: true)
  #expect(
    difference == nil, "\(difference.map { "\($0)" } ?? "")",
    sourceLocation: sourceLocation)
}

@MainActor
@Suite
struct `Stats kind` {
  @Test
  func
    `draws a tile as a label, a bold value, and a sub line, with a hairline between tiles`()
    async throws
  {
    let picture = try await drawnPicture(Stats(overview), columns: 80, rows: 3)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Services        │  Failure rate       │  Response time   │  Deploys this week
      24              │  0.42%              │  182 ms          │  7
      2 lagging       │  last quarter hour  │                  │  1 reverted
      ── style ──
      AAAAAAAA........B..AAAAAAAAAAAA.......B..AAAAAAAAAAAAA...B..AAAAAAAAAAAAAAAAA
      CC..............B..DDDDD..............B..CCCCCC..........B..C
      AAAAAAAAA.......B..AAAAAAAAAAAAAAAAA..B..................B..AAAAAAAAAA
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=primary bold
      D  fg=warning bold

      """
    }
  }

  @Test
  func `wraps whole tiles onto a new row after one blank row at 40 columns`() async throws
  {
    let picture = try await drawnPicture(Stats(overview), columns: 40, rows: 7)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Services        │  Failure rate
      24              │  0.42%
      2 lagging       │  last quarter hour

      Response time   │  Deploys this week
      182 ms          │  7
                      │  1 reverted
      ── style ──
      AAAAAAAA........B..AAAAAAAAAAAA
      CC..............B..DDDDD
      AAAAAAAAA.......B..AAAAAAAAAAAAAAAAA

      AAAAAAAAAAAAA...B..AAAAAAAAAAAAAAAAA
      CCCCCC..........B..C
      ................B..AAAAAAAAAA
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=primary bold
      D  fg=warning bold

      """
    }
  }

  @Test
  func `lines the hairlines up across wrapped rows at 40 columns`() async throws {
    let wireframe = try Wireframe.fence("docs/design/kinds/stats.md", "shared-columns-40")
    try await expectDrawing(Stats(service), is: wireframe)
  }

  @Test
  func `keeps each tile at its own width in a strip that fits one row`() async throws {
    let picture = try await drawnPicture(Stats(service), columns: 80, rows: 3)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      Requests          │  Error rate      │  Median wait     │  Updates today
      1.2k/s            │  0.42%           │  182 ms          │  3
      +4% on last hour  │  SLO 0.50%       │  budget 250 ms   │  1 reverted
      """
    }
  }

  @Test
  func `puts every tile on a row of its own when two shared columns do not fit`()
    async throws
  {
    // Each row of two fits 40 columns (20 + 5 + 14), but two columns 20 cells wide do not.
    let items = [
      StatsItem("Requests this minute", value: "1.2k"),
      StatsItem("Errors", value: "3"),
      StatsItem("Latency", value: "182 ms"),
      StatsItem("Deploys in last week", value: "7"),
    ]
    let picture = try await drawnPicture(Stats(items), columns: 40, rows: 15)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      Requests this minute
      1.2k


      Errors
      3


      Latency
      182 ms


      Deploys in last week
      7

      """
    }
  }

  @Test
  func `colours a toned value in the tone's role and keeps the labels in secondary`()
    async throws
  {
    let picture = try await drawnPicture(Stats(alerts), columns: 80, rows: 3)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Open alerts     │  Queue
      3               │  0
      1 paging        │
      ── style ──
      AAAAAAAAAAA.....B..AAAAA
      C...............B..D
      AAAAAAAA........B
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=border
      C  fg=error bold
      D  fg=success bold

      """
    }
  }

  @Test
  func `loses the hue under NO_COLOR and puts the tone's mark, bold, before the value`()
    async throws
  {
    let picture = try await drawnPicture(
      Stats(alerts), columns: 80, rows: 3, profile: .noColor)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Open alerts     │  Queue
      ✘ 3             │  ✔ 0
      1 paging        │
      ── style ──
      AAAAAAAAAAA.....A..AAAAA
      BBB.............A..BBB
      AAAAAAAA........A
      ── legend ──
      .  default
      A  dim
      B  bold

      """
    }
  }

  @Test
  func `marks a warning value under NO_COLOR at 80 and 40 columns`() async throws {
    let wide = try await drawnPicture(
      Stats(overview), columns: 80, rows: 3, profile: .noColor)
    assertInlineSnapshot(of: wide.text, as: .lines) {
      """
      Services        │  Failure rate       │  Response time   │  Deploys this week
      24              │  ⚠ 0.42%            │  182 ms          │  7
      2 lagging       │  last quarter hour  │                  │  1 reverted
      """
    }
    let narrow = try await drawnPicture(
      Stats(overview), columns: 40, rows: 7, profile: .noColor)
    assertInlineSnapshot(of: narrow.text, as: .lines) {
      """
      Services        │  Failure rate
      24              │  ⚠ 0.42%
      2 lagging       │  last quarter hour

      Response time   │  Deploys this week
      182 ms          │  7
                      │  1 reverted
      """
    }
  }

  @Test
  func `spells the tone's mark in ASCII without colour`() async throws {
    let picture = try await drawnPicture(
      Stats(overview).environment(\.charset, .ascii), columns: 80, rows: 3,
      profile: .noColor)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      Services        |  Failure rate       |  Response time   |  Deploys this week
      24              |  [!] 0.42%          |  182 ms          |  7
      2 lagging       |  last quarter hour  |                  |  1 reverted
      """
    }
  }

  @Test
  func `leaves a value with no tone, and a tone with no mark, unmarked under NO_COLOR`()
    async throws
  {
    let items = [
      StatsItem("Plain", value: "1"), StatsItem("Neutral", value: "2", tone: .neutral),
    ]
    let picture = try await drawnPicture(
      Stats(items), columns: 40, rows: 3, profile: .noColor)
    #expect(picture.rows[1] == "1               │  2")
  }

  @Test
  func `draws the hairline as a bar in ASCII`() async throws {
    let picture = try await drawnPicture(
      Stats(alerts), columns: 80, rows: 3, profile: .ascii)
    #expect(
      picture.text == "Open alerts     |  Queue\n3               |  0\n1 paging        |")
  }

  @Test
  func `keeps the third row of a tile without a sub line blank`() async throws {
    let picture = try await drawnPicture(
      Stats([StatsItem("Queue", value: "0"), StatsItem("Jobs", value: "5", sub: "late")]),
      columns: 40, rows: 3)
    #expect(
      picture.text
        == "Queue           │  Jobs\n0               │  5\n                │  late")
  }

  @Test
  func `cuts a line longer than the row with an ellipsis, or a tilde in ASCII`()
    async throws
  {
    let item = StatsItem("A long label that cannot fit", value: "1")
    let unicode = try await drawnPicture(Stats([item]), columns: 12, rows: 3)
    #expect(unicode.rows[0] == "A long labe…")
    let ascii = try await drawnPicture(
      Stats([item]), columns: 12, rows: 3, profile: .ascii)
    #expect(ascii.rows[0] == "A long labe~")
  }

  @Test
  func `never stretches a tile, and a row's first tile has no hairline before it`()
    async throws
  {
    let picture = try await drawnPicture(Stats(alerts), columns: 80, rows: 3)
    #expect(picture.rows[0].hasPrefix("Open alerts     │  Queue"))
    #expect(picture.rows[0].count == 24)
  }

  @Test
  func `measures the strip at the width of its tiles and the rows they wrap to`() {
    let strip = Stats(overview)
    #expect(
      measuredSize(strip, ProposedSize(width: nil, height: nil))
        == TerminalSize(columns: 77, rows: 3))
    #expect(
      measuredSize(strip, ProposedSize(width: 40, height: nil))
        == TerminalSize(columns: 36, rows: 7))
  }

  @Test
  func `draws a sub line span in the role of its token`() async throws {
    let item = StatsItem(
      "Deploys", value: "7", sub: [TextSpan("1 turned back", tokens: [.error])])
    let picture = try await drawnPicture(Stats([item]), columns: 40, rows: 3)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Deploys
      7
      1 turned back
      ── style ──
      AAAAAAA
      B
      CCCCCCCCCCCCC
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary bold
      C  fg=error

      """
    }
  }
}
