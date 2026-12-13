import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let service = [
  StatsItem("Requests", value: "1.2k/s", sub: "+4% on last hour"),
  StatsItem("Error rate", value: "0.42%", sub: "SLO 0.50%", tone: .warning),
  StatsItem("p95 latency", value: "182 ms", sub: "target 250 ms"),
  StatsItem("Deploys today", value: "3", sub: "1 reverted"),
]

private let shared: KindLooks = {
  var looks = KindLooks()
  looks.statsWrapColumns = .sharedColumns
  return looks
}()

@MainActor
@Suite
struct `Stats kind with wrapped rows sharing columns` {
  @Test
  func `lines the hairlines up across wrapped rows at 40 columns`() async throws {
    let picture = try await drawnPicture(
      Stats(service).environment(\.kindLooks, shared), columns: 40, rows: 7)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      Requests          │  Error rate
      1.2k/s            │  0.42%
      +4% on last hour  │  SLO 0.50%

      p95 latency       │  Deploys today
      182 ms            │  3
      target 250 ms     │  1 reverted
      """
    }
  }

  @Test
  func `draws a strip that fits one row as each row spacing its own tiles does`()
    async throws
  {
    let drawn = try await drawnPicture(Stats(service), columns: 80, rows: 3)
    let alternative = try await drawnPicture(
      Stats(service).environment(\.kindLooks, shared), columns: 80, rows: 3)
    #expect(alternative.styles == drawn.styles)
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
    let picture = try await drawnPicture(
      Stats(items).environment(\.kindLooks, shared), columns: 40, rows: 15)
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
}
