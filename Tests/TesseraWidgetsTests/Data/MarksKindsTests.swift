import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A terminal with no colour.
private let mono = TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"])

/// A terminal with ASCII glyphs and no colour.
private let ascii = TerminalProfile(colors: .none, glyphs: .ascii)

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

/// One badge in each tone, untoned first, in a row that wraps.
@MainActor
private func wrappingBadges() -> some View {
  Row(spacing: .sm) {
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
  .wrap()
}

/// A circle at each size and a square at each size, centred on the middle row.
@MainActor
private func avatarsAtEverySize() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Row(alignment: .center, spacing: .sm) {
      Avatar("Ada").size(.xs)
      Avatar("Ada").size(.sm)
      Avatar("Ada").size(.md)
      Avatar("Ada").size(.lg)
    }
    Row(alignment: .center, spacing: .sm) {
      Avatar("ci").variant(.square).size(.xs)
      Avatar("ci").variant(.square).size(.sm)
      Avatar("ci").variant(.square).size(.md)
      Avatar("ci").variant(.square).size(.lg)
    }
  }
}

/// An avatar with a status in each tone, at `md`, and one at `lg`.
@MainActor
private func avatarsWithStatus() -> some View {
  Row(alignment: .center, spacing: .sm) {
    Avatar("Grace").status(.neutral)
    Avatar("Grace").status(.accent)
    Avatar("Grace").status(.info)
    Avatar("Grace").status(.success)
    Avatar("Grace").status(.warning)
    Avatar("Grace").status(.error)
    Avatar("Grace").status(.pending)
    Avatar("Grace").status(.muted)
    Avatar("Grace").status(.user)
    Avatar("k8").variant(.square).size(.lg).status(.error)
  }
}

/// Whether every row holds only printable ASCII bytes.
private func isPrintableASCII(_ rows: [String]) -> Bool {
  rows.allSatisfy { $0.utf8.allSatisfy { (0x20...0x7E).contains($0) } }
}

@MainActor
@Suite
struct `Badge kind` {
  @Test
  func `each tone fills its chip as the composite styles give it`() async throws {
    let screen = try await screen(
      of: badgesInEveryTone, columns: 20, rows: 10, profile: probe)
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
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
      A  fg=primary
      B  fg=contrast bg=primary bold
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
  func
    `without colour the label is reversed, bold for a solid tone, and the caps keep their glyphs`()
    async throws
  {
    let screen = try await screen(
      of: badgesInEveryTone, columns: 20, rows: 10, profile: mono)
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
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
      .BBBBBBB
      .BBBBB
      .BBBB
      ── legend ──
      .  default
      A  bold reverse
      B  reverse

      """
    }
  }

  @Test
  func `in ASCII a badge is its label in brackets with no fill`() async throws {
    let screen = try await screen(
      of: badgesInEveryTone, columns: 20, rows: 10, profile: ascii)
    #expect(
      screen.textRows == [
        "[untoned]", "[neutral]", "[accent]", "[info]", "[passed]", "[warning]",
        "[failed]",
        "[pending]", "[muted]", "[user]",
      ])
    #expect(isPrintableASCII(screen.textRows))
  }

  @Test(arguments: [(8, "▐unton…▌"), (3, "▐…▌"), (9, "▐untoned▌")])
  func `a badge offered less than its width ends its label in the mark inside the caps`(
    columns: Int, expected: String
  ) async throws {
    let screen = try await screen(
      of: { Badge("untoned") }, columns: columns, rows: 1, profile: mono)
    #expect(screen.textRows == [expected])
  }

  @Test(arguments: [
    (
      80, 3,
      [
        "▐untoned▌  ▐neutral▌  ▐accent▌  ▐info▌  ▐passed▌  ▐warning▌  ▐failed▌  ▐pending▌",
        "", "▐muted▌  ▐user▌",
      ]
    ),
    (
      40, 5,
      [
        "▐untoned▌  ▐neutral▌  ▐accent▌  ▐info▌", "",
        "▐passed▌  ▐warning▌  ▐failed▌  ▐pending▌", "", "▐muted▌  ▐user▌",
      ]
    ),
  ])
  func `badges wrap onto lines one blank row apart at 80 and at 40 columns`(
    columns: Int, rows: Int, expected: [String]
  ) async throws {
    let screen = try await screen(
      of: wrappingBadges, columns: columns, rows: rows, profile: mono)
    #expect(screen.textRows == expected)
  }

  @Test
  func `a long label never wraps`() async throws {
    let screen = try await screen(
      of: { Badge("a label that does not fit") }, columns: 12, rows: 3, profile: mono)
    #expect(screen.textRows == ["▐a label t…▌", "", ""])
  }
}

@MainActor
@Suite
struct `Avatar kind` {
  @Test
  func `each size draws its tile and the circle's initials are upper-case and bold`()
    async throws
  {
    let screen = try await screen(
      of: avatarsAtEverySize, columns: 40, rows: 6, profile: probe)
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
                        ▗▄▄▄▄▖
      AD  ▐AD▌  ▐ AD ▌  ▐ AD ▌
                        ▝▀▀▀▀▘
                        ▗▄▄▄▄▖
      ci  ▐ci▌  ▐ ci ▌  ▐ ci ▌
                        ▝▀▀▀▀▘
      ── style ──
      ..................AAAAAA
      BB..ABBA..ABBBBA..ABBBBA
      ..................AAAAAA
      ..................AAAAAA
      CC..ACCA..ACCCCA..ACCCCA
      ..................AAAAAA
      ── legend ──
      .  default
      A  fg=faint(secondary)
      B  fg=primary bg=faint(secondary) bold
      C  fg=primary bg=faint(secondary)

      """
    }
  }

  @Test
  func
    `without colour a tile keeps its caps and its initials are reversed, bold for a circle`()
    async throws
  {
    let screen = try await screen(
      of: avatarsAtEverySize, columns: 40, rows: 6, profile: mono)
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
                        ▗▄▄▄▄▖
      AD  ▐AD▌  ▐ AD ▌  ▐ AD ▌
                        ▝▀▀▀▀▘
                        ▗▄▄▄▄▖
      ci  ▐ci▌  ▐ ci ▌  ▐ ci ▌
                        ▝▀▀▀▀▘
      ── style ──

      AA...AA....AAAA....AAAA


      BB...BB....BBBB....BBBB
      ── legend ──
      .  default
      A  bold reverse
      B  reverse

      """
    }
  }

  @Test
  func `in ASCII a tile is its initials in brackets at every size`() async throws {
    let screen = try await screen(
      of: avatarsAtEverySize, columns: 40, rows: 2, profile: ascii)
    #expect(screen.textRows == ["[AD]  [AD]  [AD]  [AD]", "[ci]  [ci]  [ci]  [ci]"])
  }

  @Test
  func `the initials are the first two characters that are not spaces`() async throws {
    let screen = try await screen(
      of: {
        Row(spacing: .sm) {
          Avatar("Ada Lim").size(.sm)
          Avatar("  b  c d").size(.sm)
          Avatar("x").size(.sm)
          Avatar("Ada", blob: "face").size(.sm)
        }
      }, columns: 30, rows: 1, profile: mono)
    #expect(screen.textRows == ["▐AD▌  ▐BC▌  ▐X▌  ▐AD▌"])
  }

  @Test
  func
    `an icon replaces the initials, and an avatar with nothing to show draws the user icon`()
    async throws
  {
    let unicode = try await screen(
      of: {
        Row(spacing: .sm) {
          Avatar("main", icon: .branch).variant(.square)
          Avatar()
          Avatar(icon: .provider("anthropic")).size(.sm)
        }
      }, columns: 30, rows: 1, profile: mono)
    #expect(unicode.textRows == ["▐ ⎇  ▌  ▐ ◯  ▌  ▐AN▌"])
    let ascii = try await screen(
      of: {
        Row(spacing: .sm) {
          Avatar()
          Avatar(icon: .provider("anthropic")).size(.lg)
          Avatar(icon: .branch).variant(.square)
        }
      }, columns: 30, rows: 1, profile: ascii)
    #expect(ascii.textRows == ["[@ ]  [AN]  [br]"])
  }

  @Test
  func
    `a program's icon has no glyph, so its tile takes the initials of the program's name`()
    async throws
  {
    let screen = try await screen(
      of: {
        Row(spacing: .sm) {
          Avatar(icon: .app(.claude)).size(.sm)
          Avatar(icon: .app(.codex)).size(.sm)
          Avatar(icon: .app(.docker)).size(.sm)
        }
      }, columns: 30, rows: 1, profile: mono)
    #expect(screen.textRows == ["▐CL▌  ▐CO▌  ▐DO▌"])
  }

  @Test
  func
    `under ASCII an icon of two cells fills the tile and a wider one gives way to initials`()
    async throws
  {
    let screen = try await screen(
      of: {
        Row(spacing: .sm) {
          Avatar(icon: .code)
          Avatar(icon: .check)
          Avatar(icon: .braces).variant(.square).size(.lg)
        }
      }, columns: 30, rows: 1, profile: ascii)
    #expect(screen.textRows == ["[<>]  [CH]  [{}]"])
  }

  @Test(arguments: [("ßa", "▐ ßA ▌"), ("ﬁx", "▐ ﬁX ▌"), ("ab", "▐ AB ▌")])
  func `a circle's upper-case initials stay two characters`(
    text: String, expected: String
  )
    async throws
  {
    let screen = try await screen(
      of: { Avatar(text) }, columns: 12, rows: 1, profile: mono)
    #expect(screen.textRows == [expected])
  }

  @Test
  func
    `the quadrant corners of a large tile are drawn only where there is a fill to round`()
  {
    #expect(TileEdges.edges(in: .ascii) == nil)
    #expect(TileEdges.edges(in: .unicode) == TileEdges.edges(in: .nerdFont))
    #expect(TileEdges.edges(in: .unicode)?.top.leading == "▗")
  }

  @Test
  func
    `a status mark follows the tile in its tone, and the tones with no icon draw a dot`()
    async throws
  {
    let screen = try await screen(
      of: avatarsWithStatus, columns: 100, rows: 3, profile: probe)
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
                                                                                       ▗▄▄▄▄▖
      ▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR ▌⚠  ▐ GR ▌✘  ▐ GR ▌◷  ▐ GR ▌○  ▐ GR ▌●  ▐ k8 ▌
                                                                                       ▝▀▀▀▀▘✘
      ── style ──
      .................................................................................AAAAAA
      ABBBBAC..ABBBBAD..ABBBBAE..ABBBBAF..ABBBBAG..ABBBBAH..ABBBBAI..ABBBBAJ..ABBBBAK..ALLLLA
      .................................................................................AAAAAAH
      ── legend ──
      .  default
      A  fg=faint(secondary)
      B  fg=primary bg=faint(secondary) bold
      C  fg=primary
      D  fg=accent
      E  fg=info
      F  fg=success
      G  fg=warning
      H  fg=error
      I  fg=pending
      J  fg=secondary
      K  fg=user
      L  fg=primary bg=faint(secondary)

      """
    }
  }

  @Test
  func `a status row that does not fit is cut at the view's edge, not shortened`()
    async throws
  {
    let screen = try await screen(
      of: avatarsWithStatus, columns: 40, rows: 3, profile: mono)
    #expect(screen.textRows[1] == "▐ GR ▌○  ▐ GR ▌●  ▐ GR ▌ℹ  ▐ GR ▌✔  ▐ GR")
  }

  @Test
  func `in ASCII the status marks are the icon catalog's words and the dots o and *`()
    async throws
  {
    let screen = try await screen(
      of: avatarsWithStatus, columns: 100, rows: 1, profile: ascii)
    #expect(
      screen.textRows == [
        "[GR]o  [GR]*  [GR](i)  [GR][ok]  [GR][!]  [GR][!!]  [GR][*]  [GR]o  [GR]*  [k8][!!]"
      ])
    #expect(isPrintableASCII(screen.textRows))
  }
}

@MainActor
@Suite
struct `Avatars kind` {
  private static let names = ["Ada", "Grace", "Linus", "Eve", "Ben", "Cara", "Dan"]

  @MainActor
  private static func stack(
    _ count: Int, max: Int? = nil, size: AvatarSize? = nil, label: String? = nil
  ) -> Avatars {
    Avatars(
      names.prefix(count).map { AvatarsItem($0) }, max: max, size: size, label: label)
  }

  @Test
  func `tiles touch and the hidden avatars are counted in a chip`() async throws {
    let screen = try await screen(
      of: { Self.stack(7, max: 4, label: "7 reviewers") }, columns: 80, rows: 1,
      profile: mono)
    #expect(screen.textRows == ["▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ +3 ▌  7 reviewers"])
  }

  @Test
  func `one hidden avatar is drawn in place of a +1 chip`() async throws {
    let one = try await screen(
      of: { Self.stack(5, max: 4) }, columns: 80, rows: 1, profile: mono)
    #expect(one.textRows == ["▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ BE ▌"])
    let two = try await screen(
      of: { Self.stack(6, max: 4) }, columns: 80, rows: 1, profile: mono)
    #expect(two.textRows == ["▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ +2 ▌"])
  }

  @Test
  func `every avatar shows without a max, and a max past the count hides none`()
    async throws
  {
    let all = try await screen(of: { Self.stack(3) }, columns: 40, rows: 1, profile: mono)
    #expect(all.textRows == ["▐ AD ▌▐ GR ▌▐ LI ▌"])
    let past = try await screen(
      of: { Self.stack(3, max: 9) }, columns: 40, rows: 1, profile: mono)
    #expect(past.textRows == all.textRows)
  }

  @Test
  func
    `without colour the chip is reversed like a square's initials and the circles' are bold`()
    async throws
  {
    let screen = try await screen(
      of: { Self.stack(4, max: 2, size: .sm) }, columns: 20, rows: 1, profile: mono)
    assertInlineSnapshot(of: try screen.styledGridText(), as: .lines) {
      """
      ── chars ──
      ▐AD▌▐GR▌▐+2▌
      ── style ──
      .AA..AA..BB
      ── legend ──
      .  default
      A  bold reverse
      B  reverse

      """
    }
  }

  @Test
  func `an extra small stack has one blank cell between tiles for the ring`() async throws
  {
    let screen = try await screen(
      of: { Self.stack(4, max: 2, size: .xs, label: "9 watching") }, columns: 40, rows: 1,
      profile: mono)
    #expect(screen.textRows == ["AD GR +2  9 watching"])
  }

  @Test
  func `in ASCII tiles touch as bracketed initials and the chip is bracketed`()
    async throws
  {
    let screen = try await screen(
      of: { Self.stack(5, max: 3, size: .lg, label: "five") }, columns: 40, rows: 1,
      profile: ascii)
    #expect(screen.textRows == ["[AD][GR][LI][+2]  five"])
  }

  @Test(arguments: [
    (40, "▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ BE ▌  5 revie…"),
    (33, "▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ BE ▌  …"),
    (32, "▐ AD ▌▐ GR ▌▐ LI ▌▐ EV ▌▐ BE ▌"),
  ])
  func `the label is cut with a mark where it does not fit, and the tiles never are`(
    columns: Int, expected: String
  ) async throws {
    let screen = try await screen(
      of: { Self.stack(5, label: "5 reviewers") }, columns: columns, rows: 1,
      profile: mono)
    #expect(screen.textRows == [expected])
  }

  @Test
  func `large tiles stack their rows and touch`() async throws {
    let screen = try await screen(
      of: { Self.stack(3, size: .lg) }, columns: 40, rows: 3, profile: mono)
    #expect(
      screen.textRows == [
        "▗▄▄▄▄▖▗▄▄▄▄▖▗▄▄▄▄▖", "▐ AD ▌▐ GR ▌▐ LI ▌", "▝▀▀▀▀▘▝▀▀▀▀▘▝▀▀▀▀▘",
      ])
  }
}
