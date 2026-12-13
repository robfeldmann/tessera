import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let pairs = [
  KVItem("context", "prod"),
  KVItem("namespace", "default"),
  KVItem("pods", "9 running"),
  KVItem("region", "eu-west-1"),
]

private let own: KindLooks = {
  var looks = KindLooks()
  looks.kvColumn = .own
  return looks
}()

@MainActor
@Suite
struct `KV kind with its own value column` {
  @Test
  func `puts each value one cell after its own key at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        KV(pairs).environment(\.kindLooks, own), columns: columns, rows: 4)
      assertInlineSnapshot(of: picture.text, as: .lines) {
        """
        context prod
        namespace default
        pods 9 running
        region eu-west-1
        """
      }
    }
  }

  @Test
  func `draws the same roles under colour and under NO_COLOR`() async throws {
    let coloured = try await drawnPicture(
      KV(pairs).environment(\.kindLooks, own), columns: 40, rows: 4)
    assertInlineSnapshot(of: coloured.styles, as: .lines) {
      """
      ── chars ──
      context prod
      namespace default
      pods 9 running
      region eu-west-1
      ── style ──
      AAAAAAA.BBBB
      AAAAAAAAA.BBBBBBB
      AAAA.BBBBBBBBB
      AAAAAA.BBBBBBBBB
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary

      """
    }
    let plain = try await drawnPicture(
      KV(pairs).environment(\.kindLooks, own), columns: 40, rows: 4, profile: .noColor)
    #expect(plain.rows == coloured.rows)
  }

  @Test
  func `wraps a value within its own column and stacks it below 8 cells`() async throws {
    let items = [KVItem("note", "a value that wraps"), KVItem("k", "v")]
    let wide = try await drawnPicture(
      KV(items).environment(\.kindLooks, own), columns: 14, rows: 4)
    assertInlineSnapshot(of: wide.text, as: .lines) {
      """
      note a value
           that
           wraps
      k v
      """
    }
    let narrow = try await drawnPicture(
      KV(items).environment(\.kindLooks, own), columns: 8, rows: 5)
    assertInlineSnapshot(of: narrow.text, as: .lines) {
      """
      note
      a value
      that
      wraps
      k v
      """
    }
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { KV(pairs).environment(\.kindLooks, own) }, columns: columns, rows: 4)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }

  @Test
  func `keeps the shared column in the default looks`() async throws {
    let picture = try await drawnPicture(
      KV(pairs).environment(\.kindLooks, KindLooks()), columns: 40, rows: 4)
    #expect(picture.rows[0] == "context    prod")
  }
}
