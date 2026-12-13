import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let oneRow: KindLooks = {
  var looks = KindLooks()
  looks.meterBarSizes = .oneRow
  return looks
}()

private let colourOnly: KindLooks = {
  var looks = KindLooks()
  looks.meterLevelMark = .colourOnly
  return looks
}()

private func sizes() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Meter(0.6).size(.sm).label("sm")
    Meter(0.6).size(.md).label("md")
    Meter(0.6).size(.lg).label("lg")
  }
}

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
struct `Meter kind with one row for every bar size` {
  @Test
  func `draws the small, medium and large bar alike at 80 and 40 columns`() async throws {
    let wide = try await drawnPicture(
      sizes().environment(\.kindLooks, oneRow), columns: 80, rows: 3)
    assertInlineSnapshot(of: wide.text, as: .lines) {
      """
      ██████████████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ sm
      ██████████████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ md
      ██████████████████████████████████████████████░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░░ lg
      """
    }
    let narrow = try await drawnPicture(
      sizes().environment(\.kindLooks, oneRow), columns: 40, rows: 3)
    assertInlineSnapshot(of: narrow.text, as: .lines) {
      """
      ██████████████████████░░░░░░░░░░░░░░░ sm
      ██████████████████████░░░░░░░░░░░░░░░ md
      ██████████████████████░░░░░░░░░░░░░░░ lg
      """
    }
  }

  @Test
  func `draws the medium glyphs in ASCII and the same roles with and without colour`()
    async throws
  {
    let ascii = try await drawnPicture(
      sizes().environment(\.kindLooks, oneRow), columns: 40, rows: 3, profile: .ascii)
    assertInlineSnapshot(of: ascii.text, as: .lines) {
      """
      ######################............... sm
      ######################............... md
      ######################............... lg
      """
    }
    let coloured = try await drawnPicture(
      sizes().environment(\.kindLooks, oneRow), columns: 40, rows: 3)
    assertInlineSnapshot(of: coloured.styles, as: .lines) {
      """
      ── chars ──
      ██████████████████████░░░░░░░░░░░░░░░ sm
      ██████████████████████░░░░░░░░░░░░░░░ md
      ██████████████████████░░░░░░░░░░░░░░░ lg
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAABBBBBBBBBBBBBBB.CC
      AAAAAAAAAAAAAAAAAAAAAABBBBBBBBBBBBBBB.CC
      AAAAAAAAAAAAAAAAAAAAAABBBBBBBBBBBBBBB.CC
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border
      C  fg=secondary

      """
    }
    let plain = try await drawnPicture(
      sizes().environment(\.kindLooks, oneRow), columns: 40, rows: 3, profile: .noColor)
    #expect(plain.rows == coloured.rows)
  }

  @Test
  func `leaves a block grid and a ring at their sizes`() async throws {
    let shapes = VStack(alignment: .leading, spacing: 0) {
      Meter(0.5).style(.blocks).size(.sm)
      Meter(0.5).style(.ring).size(.lg)
    }
    let looks = try await drawnPicture(
      shapes.environment(\.kindLooks, oneRow), columns: 40, rows: 3)
    let drawn = try await drawnPicture(shapes, columns: 40, rows: 3)
    #expect(looks.rows == drawn.rows)
    #expect(looks.styles == drawn.styles)
  }

  @Test
  func `keeps the sizes apart in the default looks`() async throws {
    let picture = try await drawnPicture(
      sizes().environment(\.kindLooks, KindLooks()), columns: 20, rows: 4)
    #expect(picture.rows[0].hasPrefix("━"))
    #expect(picture.rows[2].hasPrefix("█"))
    #expect(picture.rows[3].hasPrefix("█"))
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { sizes().environment(\.kindLooks, oneRow) }, columns: columns, rows: 3)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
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
