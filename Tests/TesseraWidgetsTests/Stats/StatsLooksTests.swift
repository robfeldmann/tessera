import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let overview = [
  StatsItem("Services", value: "24", sub: "2 lagging"),
  StatsItem("Failure rate", value: "0.42%", sub: "last quarter hour", tone: .warning),
  StatsItem("Response time", value: "182 ms"),
  StatsItem("Deploys this week", value: "7", sub: "1 reverted"),
]

private let marked = KindLooks(statsTonedValue: .toneMark)

@MainActor
@Suite
struct `Stats kind with a tone mark before a toned value` {
  @Test
  func `draws the mark before a toned value at 80 and 40 columns`() async throws {
    let wide = try await drawnPicture(
      Stats(overview).environment(\.kindLooks, marked), columns: 80, rows: 3)
    assertInlineSnapshot(of: wide.text, as: .lines) {
      """
      Services        │  Failure rate       │  Response time   │  Deploys this week
      24              │  ⚠ 0.42%            │  182 ms          │  7
      2 lagging       │  last quarter hour  │                  │  1 reverted
      """
    }
    let narrow = try await drawnPicture(
      Stats(overview).environment(\.kindLooks, marked), columns: 40, rows: 7)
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
  func `draws the mark in the tone's role and bold`() async throws {
    let picture = try await drawnPicture(
      Stats(overview).environment(\.kindLooks, marked), columns: 80, rows: 3)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Services        │  Failure rate       │  Response time   │  Deploys this week
      24              │  ⚠ 0.42%            │  182 ms          │  7
      2 lagging       │  last quarter hour  │                  │  1 reverted
      ── style ──
      AAAAAAAA........B..AAAAAAAAAAAA.......B..AAAAAAAAAAAAA...B..AAAAAAAAAAAAAAAAA
      CC..............B..DDDDDDD............B..CCCCCC..........B..C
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
  func `leaves a toned value with a mark under NO_COLOR and in ASCII`() async throws {
    let plain = try await drawnPicture(
      Stats(overview).environment(\.kindLooks, marked), columns: 80, rows: 3,
      profile: .noColor)
    assertInlineSnapshot(of: plain.styles, as: .lines) {
      """
      ── chars ──
      Services        │  Failure rate       │  Response time   │  Deploys this week
      24              │  ⚠ 0.42%            │  182 ms          │  7
      2 lagging       │  last quarter hour  │                  │  1 reverted
      ── style ──
      AAAAAAAA........A..AAAAAAAAAAAA.......A..AAAAAAAAAAAAA...A..AAAAAAAAAAAAAAAAA
      BB..............A..BBBBBBB............A..BBBBBB..........A..B
      AAAAAAAAA.......A..AAAAAAAAAAAAAAAAA..A..................A..AAAAAAAAAA
      ── legend ──
      .  default
      A  dim
      B  bold

      """
    }
    let ascii = try await drawnPicture(
      Stats(overview).environment(\.kindLooks, marked), columns: 80, rows: 3,
      profile: .ascii)
    assertInlineSnapshot(of: ascii.text, as: .lines) {
      """
      Services        |  Failure rate       |  Response time   |  Deploys this week
      24              |  [!] 0.42%          |  182 ms          |  7
      2 lagging       |  last quarter hour  |                  |  1 reverted
      """
    }
  }

  @Test
  func `leaves a value with no tone, and a tone with no mark, as it is`() async throws {
    let items = [
      StatsItem("Plain", value: "1"), StatsItem("Neutral", value: "2", tone: .neutral),
    ]
    let looks = try await drawnPicture(
      Stats(items).environment(\.kindLooks, marked), columns: 40, rows: 3)
    let drawn = try await drawnPicture(Stats(items), columns: 40, rows: 3)
    #expect(looks.rows == drawn.rows)
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { Stats(overview).environment(\.kindLooks, marked) }, columns: columns,
        rows: 7)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }
}
