import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// A success and an error, each where it stands, under `looks`.
@MainActor
private func picture(
  _ looks: KindLooks, columns: Int, profile: PictureProfile = .roles
) async throws -> DrawnPicture {
  try await drawnPicture(
    VStack(alignment: .leading, spacing: 0) {
      Toast("Saved").noticeInPlace.tone(.success)
      Toast("Sync stalled", sub: "disk full").noticeInPlace.tone(.error)
    }
    .environment(\.kindLooks, looks),
    columns: columns, rows: 6, profile: profile)
}

private let quietRing: KindLooks = {
  var looks = KindLooks()
  looks.toastRingColor = .border
  return looks
}()

private let capped: KindLooks = {
  var looks = KindLooks()
  looks.toastShape = .caps
  return looks
}()

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Toast looks` {
  @Test
  func `the border look rings every tone in the border colour`() async throws {
    let shot = try await picture(quietRing, columns: 48)

    assertInlineSnapshot(of: shot.styles, as: .lines) {
      """
      ── chars ──
      ╭─────────╮
      │ ✔ Saved │
      ╰─────────╯
      ╭───────────────────────────╮
      │ ✘ Sync stalled  disk full │
      ╰───────────────────────────╯
      ── style ──
      AAAAAAAAAAA
      A.B.CCCCC.A
      AAAAAAAAAAA
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      A.D.CCCCCCCCCCCC..EEEEEEEEE.A
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=border
      B  fg=success
      C  fg=primary
      D  fg=error
      E  fg=secondary

      """
    }
  }

  @Test
  func `the caps look is one row of surface between caps`() async throws {
    let shot = try await picture(capped, columns: 48)
    let ascii = try await picture(capped, columns: 48, profile: .ascii)
    let noColor = try await picture(capped, columns: 48, profile: .noColor)

    assertInlineSnapshot(of: shot.styles, as: .lines) {
      """
      ── chars ──
      ▐✔ Saved▌
      ▐✘ Sync stalled  disk full▌
      ── style ──
      ABCDDDDDA
      AECDDDDDDDDDDDDCCFFFFFFFFFA
      ── legend ──
      .  default
      A  fg=surface
      B  fg=success bg=surface
      C  bg=surface
      D  fg=primary bg=surface
      E  fg=error bg=surface
      F  fg=secondary bg=surface

      """
    }
    #expect(ascii.rows.prefix(2) == ["[[ok] Saved]", "[[!!] Sync stalled  disk full]"])
    #expect(noColor.rows.prefix(2) == ["[✔ Saved]", "[✘ Sync stalled  disk full]"])
  }
}
