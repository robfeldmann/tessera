import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let spaced: KindLooks = {
  var looks = KindLooks()
  looks.avatarsGap = .spaced
  return looks
}()

private let reviewers = [
  AvatarsItem("Ada"), AvatarsItem("Grace"), AvatarsItem("Kay"),
  AvatarsItem("Mina"), AvatarsItem("Odo"), AvatarsItem("Quin"),
]

@MainActor
@Suite
struct `Avatars kind with a blank cell between tiles` {
  @Test
  func `puts one blank cell between sm, md and xs tiles at 80 and 40 columns`()
    async throws
  {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        Avatars(reviewers, max: 4, size: .sm)
        Avatars(reviewers, max: 4, size: .md)
        Avatars(reviewers, max: 4, size: .xs, label: "6 reviewers")
      }.environment(\.kindLooks, spaced), columns: 80, rows: 3)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      ▐AD▌ ▐GR▌ ▐KA▌ ▐MI▌ ▐+2▌
      ▐ AD ▌ ▐ GR ▌ ▐ KA ▌ ▐ MI ▌ ▐ +2 ▌
      AD GR KA MI +2  6 reviewers
      """
    }
    let narrow = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        Avatars(reviewers, max: 4, size: .sm)
        Avatars(reviewers, max: 4, size: .md)
        Avatars(reviewers, max: 4, size: .xs, label: "6 reviewers")
      }.environment(\.kindLooks, spaced), columns: 40, rows: 3)
    assertInlineSnapshot(of: narrow.text, as: .lines) {
      """
      ▐AD▌ ▐GR▌ ▐KA▌ ▐MI▌ ▐+2▌
      ▐ AD ▌ ▐ GR ▌ ▐ KA ▌ ▐ MI ▌ ▐ +2 ▌
      AD GR KA MI +2  6 reviewers
      """
    }
  }

  @Test
  func `spaces the three rows of an lg tile`() async throws {
    let picture = try await drawnPicture(
      Avatars(Array(reviewers.prefix(3)), size: .lg).environment(\.kindLooks, spaced),
      columns: 40, rows: 3)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      ▗▄▄▄▄▖ ▗▄▄▄▄▖ ▗▄▄▄▄▖
      ▐ AD ▌ ▐ GR ▌ ▐ KA ▌
      ▝▀▀▀▀▘ ▝▀▀▀▀▘ ▝▀▀▀▀▘
      """
    }
  }

  @Test
  func `draws the same under NO_COLOR and puts the blank between brackets in ASCII`()
    async throws
  {
    let sample = Avatars(reviewers, max: 4, size: .sm).environment(\.kindLooks, spaced)
    let coloured = try await drawnPicture(sample, columns: 40, rows: 1)
    let plain = try await drawnPicture(sample, columns: 40, rows: 1, profile: .noColor)
    #expect(plain.rows == coloured.rows)
    let ascii = try await drawnPicture(sample, columns: 40, rows: 1, profile: .ascii)
    assertInlineSnapshot(of: ascii.text, as: .lines) {
      """
      [AD] [GR] [KA] [MI] [+2]
      """
    }
    let xs = try await drawnPicture(
      Avatars(reviewers, max: 4, size: .xs).environment(\.kindLooks, spaced),
      columns: 40, rows: 1, profile: .ascii)
    assertInlineSnapshot(of: xs.text, as: .lines) {
      """
      [AD] [GR] [KA] [MI] [+2]
      """
    }
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: {
          Avatars(reviewers, max: 4, label: "6 reviewers").environment(
            \.kindLooks, spaced)
        },
        columns: columns, rows: 1)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }

  @Test
  func `keeps the tiles touching in the default looks`() async throws {
    let picture = try await drawnPicture(
      Avatars(reviewers, max: 4, size: .sm).environment(\.kindLooks, KindLooks()),
      columns: 40, rows: 1)
    #expect(picture.rows[0] == "▐AD▌▐GR▌▐KA▌▐MI▌▐+2▌")
  }
}
