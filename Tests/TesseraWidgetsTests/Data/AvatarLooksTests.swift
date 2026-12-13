import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

private let dotted: KindLooks = {
  var looks = KindLooks()
  looks.avatarToneMarks = .dots
  return looks
}()

/// An avatar with a status in each tone, one to a row.
@MainActor
private func statusColumn() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Avatar("Grace").status(.neutral)
    Avatar("Grace").status(.accent)
    Avatar("Grace").status(.info)
    Avatar("Grace").status(.success)
    Avatar("Grace").status(.warning)
    Avatar("Grace").status(.error)
    Avatar("Grace").status(.pending)
    Avatar("Grace").status(.muted)
    Avatar("Grace").status(.user)
  }
}

/// An avatar with a status in each tone, side by side.
@MainActor
private func statusRow() -> some View {
  Row(spacing: .sm) {
    Avatar("Grace").status(.neutral)
    Avatar("Grace").status(.accent)
    Avatar("Grace").status(.info)
    Avatar("Grace").status(.success)
    Avatar("Grace").status(.warning)
    Avatar("Grace").status(.error)
    Avatar("Grace").status(.pending)
    Avatar("Grace").status(.muted)
    Avatar("Grace").status(.user)
  }
}

@MainActor
@Suite
struct `Avatar kind with a dot in each tone without a mark` {
  @Test
  func `draws a dot after the tone's tile at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let picture = try await drawnPicture(
        statusColumn().environment(\.kindLooks, dotted), columns: columns, rows: 9)
      assertInlineSnapshot(of: picture.text, as: .lines) {
        """
        ▐ GR ▌○
        ▐ GR ▌●
        ▐ GR ▌ℹ
        ▐ GR ▌✔
        ▐ GR ▌⚠
        ▐ GR ▌✘
        ▐ GR ▌◷
        ▐ GR ▌○
        ▐ GR ▌●
        """
      }
    }
    let row = try await drawnPicture(
      statusRow().environment(\.kindLooks, dotted), columns: 80, rows: 1)
    #expect(
      row.text
        == "▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR ▌⚠  ▐ GR ▌✘  ▐ GR ▌◷  ▐ GR ▌○  ▐ GR ▌●"
    )
  }

  @Test
  func `draws each dot in its tone's role, the same glyphs under NO_COLOR`() async throws
  {
    let coloured = try await drawnPicture(
      Row(spacing: .sm) {
        Avatar("Grace").status(.neutral)
        Avatar("Grace").status(.accent)
        Avatar("Grace").status(.muted)
        Avatar("Grace").status(.user)
      }.environment(\.kindLooks, dotted), columns: 40, rows: 1)
    assertInlineSnapshot(of: coloured.styles, as: .lines) {
      """
      ── chars ──
      ▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌○  ▐ GR ▌●
      ── style ──
      ABBBBAC..ABBBBAD..ABBBBAE..ABBBBAF
      ── legend ──
      .  default
      A  fg=faint(secondary)
      B  fg=primary bg=faint(secondary) bold
      C  fg=primary
      D  fg=accent
      E  fg=secondary
      F  fg=user

      """
    }
    let plain = try await drawnPicture(
      statusRow().environment(\.kindLooks, dotted), columns: 80, rows: 1,
      profile: .noColor)
    let colour = try await drawnPicture(
      statusRow().environment(\.kindLooks, dotted), columns: 80, rows: 1)
    #expect(plain.rows == colour.rows)
  }

  @Test
  func `spells the dots as * and o in ASCII`() async throws {
    let picture = try await drawnPicture(
      statusColumn().environment(\.kindLooks, dotted), columns: 40, rows: 9,
      profile: .ascii)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      [GR]o
      [GR]*
      [GR](i)
      [GR][ok]
      [GR][!]
      [GR][!!]
      [GR][*]
      [GR]o
      [GR]*
      """
    }
  }

  @Test
  func `puts the dot on the bottom row of an lg tile`() async throws {
    let picture = try await drawnPicture(
      Avatar("Grace").size(.lg).status(.accent).environment(\.kindLooks, dotted),
      columns: 40, rows: 3)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      ▗▄▄▄▄▖
      ▐ GR ▌
      ▝▀▀▀▀▘●
      """
    }
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { statusColumn().environment(\.kindLooks, dotted) }, columns: columns, rows: 9
      )
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }

  @Test
  func `keeps the blank cell in the default looks`() async throws {
    let picture = try await drawnPicture(
      statusColumn().environment(\.kindLooks, KindLooks()), columns: 40, rows: 9)
    #expect(picture.rows[0] == "▐ GR ▌")
    #expect(picture.rows[1] == "▐ GR ▌")
    #expect(picture.rows[7] == "▐ GR ▌")
    #expect(picture.rows[8] == "▐ GR ▌")
  }
}
