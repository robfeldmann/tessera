import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let tinted: KindLooks = {
  var looks = KindLooks()
  looks.badgeFill = .tinted
  return looks
}()

private let quietNeutral: KindLooks = {
  var looks = KindLooks()
  looks.badgeNeutral = .secondary
  return looks
}()

private let tintedAndQuiet: KindLooks = {
  var looks = KindLooks()
  looks.badgeFill = .tinted
  looks.badgeNeutral = .secondary
  return looks
}()

/// One badge in each tone, untoned first.
@MainActor
private func badgesInEveryTone() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Badge("untoned")
    Badge("neutral").tone(.neutral)
    Badge("accent").tone(.accent)
    Badge("info").tone(.info)
    Badge("passed").tone(.success)
    Badge("warning").tone(.warning)
    Badge("failed").tone(.error)
    Badge("pending").tone(.pending)
    Badge("muted").tone(.muted)
    Badge("user").tone(.user)
  }
}

@MainActor
@Suite
struct `Badge kind with every tone tinted` {
  @Test
  func `draws every chip on a faint fill at 80 and 40 columns`() async throws {
    let picture = try await drawnPicture(
      badgesInEveryTone().environment(\.kindLooks, tinted), columns: 80, rows: 10)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ▐untoned▌
      ▐neutral▌
      ▐accent▌
      ▐info▌
      ▐passed▌
      ▐warning▌
      ▐failed▌
      ▐pending▌
      ▐muted▌
      ▐user▌
      ── style ──
      ABBBBBBBA
      ABBBBBBBA
      CDDDDDDC
      EFFFFE
      GHHHHHHG
      IJJJJJJJI
      KLLLLLLK
      MNNNNNNNM
      OPPPPPO
      QRRRRQ
      ── legend ──
      .  default
      A  fg=faint(primary)
      B  fg=primary bg=faint(primary)
      C  fg=faint(accent)
      D  fg=accent bg=faint(accent)
      E  fg=faint(info)
      F  fg=info bg=faint(info)
      G  fg=faint(success)
      H  fg=success bg=faint(success)
      I  fg=faint(warning)
      J  fg=warning bg=faint(warning)
      K  fg=faint(error)
      L  fg=error bg=faint(error)
      M  fg=faint(pending)
      N  fg=pending bg=faint(pending)
      O  fg=faint(secondary)
      P  fg=secondary bg=faint(secondary)
      Q  fg=faint(user)
      R  fg=user bg=faint(user)

      """
    }
    let narrow = try await drawnPicture(
      badgesInEveryTone().environment(\.kindLooks, tinted), columns: 40, rows: 10)
    assertInlineSnapshot(of: narrow.styles, as: .lines) {
      """
      ── chars ──
      ▐untoned▌
      ▐neutral▌
      ▐accent▌
      ▐info▌
      ▐passed▌
      ▐warning▌
      ▐failed▌
      ▐pending▌
      ▐muted▌
      ▐user▌
      ── style ──
      ABBBBBBBA
      ABBBBBBBA
      CDDDDDDC
      EFFFFE
      GHHHHHHG
      IJJJJJJJI
      KLLLLLLK
      MNNNNNNNM
      OPPPPPO
      QRRRRQ
      ── legend ──
      .  default
      A  fg=faint(primary)
      B  fg=primary bg=faint(primary)
      C  fg=faint(accent)
      D  fg=accent bg=faint(accent)
      E  fg=faint(info)
      F  fg=info bg=faint(info)
      G  fg=faint(success)
      H  fg=success bg=faint(success)
      I  fg=faint(warning)
      J  fg=warning bg=faint(warning)
      K  fg=faint(error)
      L  fg=error bg=faint(error)
      M  fg=faint(pending)
      N  fg=pending bg=faint(pending)
      O  fg=faint(secondary)
      P  fg=secondary bg=faint(secondary)
      Q  fg=faint(user)
      R  fg=user bg=faint(user)

      """
    }
  }

  @Test
  func `draws the tinted chips without bold under NO_COLOR`() async throws {
    let picture = try await drawnPicture(
      badgesInEveryTone().environment(\.kindLooks, tinted), columns: 40, rows: 10,
      profile: .noColor)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ▐untoned▌
      ▐neutral▌
      ▐accent▌
      ▐info▌
      ▐passed▌
      ▐warning▌
      ▐failed▌
      ▐pending▌
      ▐muted▌
      ▐user▌
      ── style ──
      .AAAAAAA
      .AAAAAAA
      .AAAAAA
      .AAAA
      .AAAAAA
      .AAAAAAA
      .AAAAAA
      .AAAAAAA
      .AAAAA
      .AAAA
      ── legend ──
      .  default
      A  reverse

      """
    }
  }

  @Test
  func `draws brackets in each tone's role under ASCII`() async throws {
    let picture = try await drawnPicture(
      badgesInEveryTone().environment(\.kindLooks, tinted), columns: 40, rows: 10,
      profile: .ascii)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      [untoned]
      [neutral]
      [accent]
      [info]
      [passed]
      [warning]
      [failed]
      [pending]
      [muted]
      [user]
      ── style ──
      AAAAAAAAA
      AAAAAAAAA
      BBBBBBBB
      CCCCCC
      DDDDDDDD
      EEEEEEEEE
      FFFFFFFF
      GGGGGGGGG
      HHHHHHH
      IIIIII
      ── legend ──
      .  default
      A  fg=primary
      B  fg=accent
      C  fg=info
      D  fg=success
      E  fg=warning
      F  fg=error
      G  fg=pending
      H  fg=secondary
      I  fg=user

      """
    }
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { badgesInEveryTone().environment(\.kindLooks, tinted) }, columns: columns,
        rows: 10)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }

  @Test
  func `keeps every tone solid in the default looks`() async throws {
    let picture = try await drawnPicture(
      badgesInEveryTone().environment(\.kindLooks, KindLooks()), columns: 40, rows: 10)
    #expect(picture.styles.contains("fg=contrast bg=accent bold"))
    #expect(picture.styles.contains("fg=contrast bg=primary bold"))
    #expect(!picture.styles.contains("fg=faint(primary)"))
  }
}

@MainActor
@Suite
struct `Badge kind with a secondary neutral` {
  @Test
  func `fills an untoned and a neutral badge in secondary at 80 and 40 columns`()
    async throws
  {
    let picture = try await drawnPicture(
      badgesInEveryTone().environment(\.kindLooks, quietNeutral), columns: 80,
      rows: 10)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ▐untoned▌
      ▐neutral▌
      ▐accent▌
      ▐info▌
      ▐passed▌
      ▐warning▌
      ▐failed▌
      ▐pending▌
      ▐muted▌
      ▐user▌
      ── style ──
      ABBBBBBBA
      ABBBBBBBA
      CDDDDDDC
      EFFFFE
      GHHHHHHG
      IJJJJJJJI
      KLLLLLLK
      MNNNNNNNM
      OPPPPPO
      QRRRRQ
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=contrast bg=secondary bold
      C  fg=accent
      D  fg=contrast bg=accent bold
      E  fg=info
      F  fg=contrast bg=info bold
      G  fg=success
      H  fg=contrast bg=success bold
      I  fg=warning
      J  fg=contrast bg=warning bold
      K  fg=error
      L  fg=contrast bg=error bold
      M  fg=faint(pending)
      N  fg=pending bg=faint(pending)
      O  fg=faint(secondary)
      P  fg=secondary bg=faint(secondary)
      Q  fg=faint(user)
      R  fg=user bg=faint(user)

      """
    }
    let narrow = try await drawnPicture(
      badgesInEveryTone().environment(\.kindLooks, quietNeutral), columns: 40,
      rows: 10)
    assertInlineSnapshot(of: narrow.styles, as: .lines) {
      """
      ── chars ──
      ▐untoned▌
      ▐neutral▌
      ▐accent▌
      ▐info▌
      ▐passed▌
      ▐warning▌
      ▐failed▌
      ▐pending▌
      ▐muted▌
      ▐user▌
      ── style ──
      ABBBBBBBA
      ABBBBBBBA
      CDDDDDDC
      EFFFFE
      GHHHHHHG
      IJJJJJJJI
      KLLLLLLK
      MNNNNNNNM
      OPPPPPO
      QRRRRQ
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=contrast bg=secondary bold
      C  fg=accent
      D  fg=contrast bg=accent bold
      E  fg=info
      F  fg=contrast bg=info bold
      G  fg=success
      H  fg=contrast bg=success bold
      I  fg=warning
      J  fg=contrast bg=warning bold
      K  fg=error
      L  fg=contrast bg=error bold
      M  fg=faint(pending)
      N  fg=pending bg=faint(pending)
      O  fg=faint(secondary)
      P  fg=secondary bg=faint(secondary)
      Q  fg=faint(user)
      R  fg=user bg=faint(user)

      """
    }
  }

  @Test
  func `draws a neutral badge reversed under NO_COLOR and in secondary under ASCII`()
    async throws
  {
    let plain = try await drawnPicture(
      Row(spacing: .sm) {
        Badge("untoned")
        Badge("neutral").tone(.neutral)
      }.environment(\.kindLooks, quietNeutral), columns: 40, rows: 1, profile: .noColor)
    assertInlineSnapshot(of: plain.styles, as: .lines) {
      """
      ── chars ──
      ▐untoned▌  ▐neutral▌
      ── style ──
      .AAAAAAA....AAAAAAA
      ── legend ──
      .  default
      A  bold reverse

      """
    }
    let ascii = try await drawnPicture(
      Row(spacing: .sm) {
        Badge("untoned")
        Badge("neutral").tone(.neutral)
      }.environment(\.kindLooks, quietNeutral), columns: 40, rows: 1, profile: .ascii)
    assertInlineSnapshot(of: ascii.styles, as: .lines) {
      """
      ── chars ──
      [untoned]  [neutral]
      ── style ──
      AAAAAAAAA..AAAAAAAAA
      ── legend ──
      .  default
      A  fg=secondary

      """
    }
  }

  @Test
  func `tints a neutral badge in secondary when every tone is tinted`() async throws {
    let picture = try await drawnPicture(
      Row(spacing: .sm) {
        Badge("untoned")
        Badge("accent").tone(.accent)
      }.environment(\.kindLooks, tintedAndQuiet), columns: 40, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ▐untoned▌  ▐accent▌
      ── style ──
      ABBBBBBBA..CDDDDDDC
      ── legend ──
      .  default
      A  fg=faint(secondary)
      B  fg=secondary bg=faint(secondary)
      C  fg=faint(accent)
      D  fg=accent bg=faint(accent)

      """
    }
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { badgesInEveryTone().environment(\.kindLooks, quietNeutral) },
        columns: columns, rows: 10)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }

  @Test
  func `keeps neutral in primary in the default looks`() async throws {
    let picture = try await drawnPicture(
      Badge("untoned").environment(\.kindLooks, KindLooks()), columns: 40, rows: 1)
    #expect(picture.styles.contains("bg=primary"))
    #expect(!picture.styles.contains("bg=secondary"))
  }
}
