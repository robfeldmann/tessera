import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let colourOnly: KindLooks = {
  var looks = KindLooks()
  looks.meterLevelMark = .colourOnly
  return looks
}()

private let thresholds = Thresholds(warn: 0.8, bad: 0.95)

private func levels() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Meter(0.62).thresholds(thresholds).label("62%")
    Meter(0.84).thresholds(thresholds).label("84%")
    Meter(0.97).thresholds(thresholds).label("97%")
  }
}

@MainActor
@Suite
struct `Meter kind with its level told by colour alone` {
  @Test
  func `draws no mark before the label at 80 and 40 columns`() async throws {
    let wide = try await drawnPicture(
      levels().environment(\.kindLooks, colourOnly), columns: 80, rows: 3)
    assertInlineSnapshot(of: wide.text, as: .lines) {
      """
      ███████████████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ 62%
      ████████████████████████████████████████████████████████████████░░░░░░░░░░░░ 84%
      ██████████████████████████████████████████████████████████████████████████░░ 97%
      """
    }
    let narrow = try await drawnPicture(
      levels().environment(\.kindLooks, colourOnly), columns: 40, rows: 3)
    assertInlineSnapshot(of: narrow.text, as: .lines) {
      """
      ██████████████████████░░░░░░░░░░░░░░ 62%
      ██████████████████████████████░░░░░░ 84%
      ███████████████████████████████████░ 97%
      """
    }
  }

  @Test
  func `still colours the fill by level`() async throws {
    let picture = try await drawnPicture(
      levels().environment(\.kindLooks, colourOnly), columns: 24, rows: 3)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ████████████░░░░░░░░ 62%
      █████████████████░░░ 84%
      ███████████████████░ 97%
      ── style ──
      AAAAAAAAAAAABBBBBBBB.CCC
      DDDDDDDDDDDDDDDDDBBB.CCC
      EEEEEEEEEEEEEEEEEEEB.CCC
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border
      C  fg=secondary
      D  fg=warning
      E  fg=error

      """
    }
  }

  @Test
  func `says nothing of the warn and bad levels under NO_COLOR and in ASCII`()
    async throws
  {
    let none = try await drawnPicture(
      levels().environment(\.kindLooks, colourOnly), columns: 24, rows: 3,
      profile: .noColor)
    assertInlineSnapshot(of: none.styles, as: .lines) {
      """
      ── chars ──
      ████████████░░░░░░░░ 62%
      █████████████████░░░ 84%
      ███████████████████░ 97%
      ── style ──
      AAAAAAAAAAAABBBBBBBB.BBB
      .................BBB.BBB
      ...................B.BBB
      ── legend ──
      .  default
      A  bold
      B  dim

      """
    }
    let ascii = try await drawnPicture(
      levels().environment(\.kindLooks, colourOnly), columns: 24, rows: 3,
      profile: .ascii)
    assertInlineSnapshot(of: ascii.text, as: .lines) {
      """
      ############........ 62%
      #################... 84%
      ###################. 97%
      """
    }
  }

  @Test
  func `marks the level in the default looks`() async throws {
    let picture = try await drawnPicture(
      levels().environment(\.kindLooks, KindLooks()), columns: 24, rows: 3)
    #expect(picture.rows[1].contains("⚠"))
    #expect(picture.rows[2].contains("✘"))
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { levels().environment(\.kindLooks, colourOnly) }, columns: columns, rows: 3)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }
}
