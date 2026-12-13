import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let liftOnly: KindLooks = {
  var looks = KindLooks()
  looks.segToneNoIcon = .liftOnly
  return looks
}()

/// An untoned segment, three toned words with no icon, and a toned one with an icon.
@MainActor
private func tones() -> some View {
  Status {
    Seg("plain")
    Seg("ready").tone(.success)
    Seg("slow").tone(.warning)
    Seg("2", icon: .warn).tone(.error)
  }
}

@MainActor
@Suite
struct `Seg kind with a tone with no icon that only lifts` {
  @Test
  func `lifts a toned word with no icon to primary at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        tones().environment(\.kindLooks, liftOnly), columns: columns, rows: 2,
        profile: .roles)
      #expect(picture.rows.last == " plain  ready  slow  ⚠ 2")
      if columns == 80 {
        assertInlineSnapshot(of: picture.styles, as: .lines) {
          """
          ── chars ──
          ────────────────────────────────────────────────────────────────────────────────
           plain  ready  slow  ⚠ 2
          ── style ──
          AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
          .BBBBB..CCCCC..CCCC..D.C
          ── legend ──
          .  default
          A  fg=border
          B  fg=secondary
          C  fg=primary
          D  fg=error

          """
        }
      }
    }
  }

  @Test
  func `colours a toned word with no icon in the default looks`() async throws {
    let picture = try await drawnPicture(tones(), columns: 80, rows: 2, profile: .roles)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ────────────────────────────────────────────────────────────────────────────────
       plain  ready  slow  ⚠ 2
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .BBBBB..CCCCC..DDDD..E.F
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  fg=success
      D  fg=warning
      E  fg=error
      F  fg=primary

      """
    }
  }

  @Test
  func `draws the same characters and styles under NO_COLOR as the tinted text does`()
    async throws
  {
    let lifted = try await drawnPicture(
      tones().environment(\.kindLooks, liftOnly), columns: 40, rows: 2, profile: .noColor)
    let tinted = try await drawnPicture(tones(), columns: 40, rows: 2, profile: .noColor)
    #expect(lifted.styles == tinted.styles)
  }

  @Test
  func `draws the same characters in ASCII, where the colours still differ`() async throws
  {
    let lifted = try await drawnPicture(
      tones().environment(\.kindLooks, liftOnly), columns: 40, rows: 2, profile: .ascii)
    let tinted = try await drawnPicture(tones(), columns: 40, rows: 2, profile: .ascii)
    #expect(lifted.rows == tinted.rows)
    #expect(lifted.styles != tinted.styles)
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { tones().environment(\.kindLooks, liftOnly) }, columns: columns, rows: 2)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }
}
