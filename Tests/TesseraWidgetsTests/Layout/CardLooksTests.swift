import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let focusOnly: KindLooks = {
  var looks = KindLooks()
  looks.cardSelected = .focusRingOnly
  return looks
}()

/// A plain card, a selected one, a focused one, and one that is both.
@MainActor
private func cards() -> some View {
  Col(spacing: .none) {
    Card("plain") { TesseraWidgets.Text("one") }
    Card("selected") { TesseraWidgets.Text("two") }.selected()
    Card("focused") { TesseraWidgets.Text("three") }.focused()
    Card("both") { TesseraWidgets.Text("four") }.selected().focused()
  }
}

@MainActor
@Suite
struct `Card kind with the focus ring alone` {
  @Test
  func
    `draws a selected card as a plain one and a focused card heavy at 80 and 40 columns`()
    async throws
  {
    let picture = try await drawnPicture(
      cards().environment(\.kindLooks, focusOnly), columns: 80, rows: 12,
      profile: .noColor)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      ╭─ plain ──────────────────────────────────────────────────────────────────────╮
      │ one                                                                          │
      ╰──────────────────────────────────────────────────────────────────────────────╯
      ╭─ selected ───────────────────────────────────────────────────────────────────╮
      │ two                                                                          │
      ╰──────────────────────────────────────────────────────────────────────────────╯
      ┏━ focused ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
      ┃ three                                                                        ┃
      ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
      ┏━ both ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
      ┃ four                                                                         ┃
      ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
      """
    }
    let narrow = try await drawnPicture(
      cards().environment(\.kindLooks, focusOnly), columns: 40, rows: 12,
      profile: .noColor)
    assertInlineSnapshot(of: narrow.text, as: .lines) {
      """
      ╭─ plain ──────────────────────────────╮
      │ one                                  │
      ╰──────────────────────────────────────╯
      ╭─ selected ───────────────────────────╮
      │ two                                  │
      ╰──────────────────────────────────────╯
      ┏━ focused ━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
      ┃ three                                ┃
      ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
      ┏━ both ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┓
      ┃ four                                 ┃
      ┗━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━┛
      """
    }
  }

  @Test
  func `gives a selected card its tone's ring and a focused card the focus role`()
    async throws
  {
    let picture = try await drawnPicture(
      Col(spacing: .none) {
        Card("selected") { TesseraWidgets.Text("two") }.selected()
        Card("error") { TesseraWidgets.Text("two") }.selected().tone(.error)
        Card("focused") { TesseraWidgets.Text("three") }.focused().tone(.error)
      }.environment(\.kindLooks, focusOnly), columns: 24, rows: 9)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ╭─ selected ───────────╮
      │ two                  │
      ╰──────────────────────╯
      ╭─ error ──────────────╮
      │ two                  │
      ╰──────────────────────╯
      ┏━ focused ━━━━━━━━━━━━┓
      ┃ three                ┃
      ┗━━━━━━━━━━━━━━━━━━━━━━┛
      ── style ──
      AA.BBBBBBBB.AAAAAAAAAAAA
      A.CCC..................A
      AAAAAAAAAAAAAAAAAAAAAAAA
      DD.BBBBB.DDDDDDDDDDDDDDD
      D.CCC..................D
      DDDDDDDDDDDDDDDDDDDDDDDD
      EE.BBBBBBB.EEEEEEEEEEEEE
      E.CCCCC................E
      EEEEEEEEEEEEEEEEEEEEEEEE
      ── legend ──
      .  default
      A  fg=border
      B  fg=primary bold
      C  fg=primary
      D  fg=error
      E  fg=focus bold

      """
    }
  }

  @Test
  func `keeps the ASCII ring plain for a selected card and bold for a focused one`()
    async throws
  {
    let picture = try await drawnPicture(
      cards().environment(\.kindLooks, focusOnly), columns: 24, rows: 12, profile: .ascii)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      +- plain --------------+
      | one                  |
      +----------------------+
      +- selected -----------+
      | two                  |
      +----------------------+
      +- focused ------------+
      | three                |
      +----------------------+
      +- both ---------------+
      | four                 |
      +----------------------+
      ── style ──
      AA.BBBBB.AAAAAAAAAAAAAAA
      A.CCC..................A
      AAAAAAAAAAAAAAAAAAAAAAAA
      AA.BBBBBBBB.AAAAAAAAAAAA
      A.CCC..................A
      AAAAAAAAAAAAAAAAAAAAAAAA
      DD.BBBBBBB.DDDDDDDDDDDDD
      D.CCCCC................D
      DDDDDDDDDDDDDDDDDDDDDDDD
      DD.BBBB.DDDDDDDDDDDDDDDD
      D.CCCC.................D
      DDDDDDDDDDDDDDDDDDDDDDDD
      ── legend ──
      .  default
      A  fg=border
      B  fg=primary bold
      C  fg=primary
      D  fg=focus bold

      """
    }
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { cards().environment(\.kindLooks, focusOnly) }, columns: columns, rows: 12)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }

  @Test
  func `keeps the heavy accent ring for a selected card in the default looks`()
    async throws
  {
    let picture = try await drawnPicture(
      cards().environment(\.kindLooks, KindLooks()), columns: 24, rows: 12)
    #expect(picture.rows[3].hasPrefix("┏━ selected"))
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ╭─ plain ──────────────╮
      │ one                  │
      ╰──────────────────────╯
      ┏━ selected ━━━━━━━━━━━┓
      ┃ two                  ┃
      ┗━━━━━━━━━━━━━━━━━━━━━━┛
      ┏━ focused ━━━━━━━━━━━━┓
      ┃ three                ┃
      ┗━━━━━━━━━━━━━━━━━━━━━━┛
      ┏━ both ━━━━━━━━━━━━━━━┓
      ┃ four                 ┃
      ┗━━━━━━━━━━━━━━━━━━━━━━┛
      ── style ──
      AA.BBBBB.AAAAAAAAAAAAAAA
      A.CCC..................A
      AAAAAAAAAAAAAAAAAAAAAAAA
      DD.BBBBBBBB.DDDDDDDDDDDD
      D.CCC..................D
      DDDDDDDDDDDDDDDDDDDDDDDD
      EE.BBBBBBB.EEEEEEEEEEEEE
      E.CCCCC................E
      EEEEEEEEEEEEEEEEEEEEEEEE
      EE.BBBB.EEEEEEEEEEEEEEEE
      E.CCCC.................E
      EEEEEEEEEEEEEEEEEEEEEEEE
      ── legend ──
      .  default
      A  fg=border
      B  fg=primary bold
      C  fg=primary
      D  fg=accent
      E  fg=focus bold

      """
    }
  }
}
