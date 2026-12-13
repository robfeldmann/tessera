import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The seg page's `tones` state: a segment on its own, then a strip with one in each tone.
@MainActor
private func tonesState() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Seg("outside a status", icon: .info).tone(.muted)
    Status {
      Seg("neutral").tone(.neutral)
      Seg("accent").tone(.accent)
      Seg("info", icon: .info).tone(.info)
      Seg("success").tone(.success)
      Seg("warning", icon: .warn).tone(.warning)
      Seg("error", icon: .warn).tone(.error)
      Seg("pending", icon: .clock).tone(.pending)
      Seg("muted").tone(.muted)
      Seg("user").tone(.user)
    }
  }
}

/// One segment in each tone, each on its own row, with `icon` before the text.
@MainActor
private func everyone(icon: IconName?) -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Seg("untoned", icon: icon)
    Seg("neutral", icon: icon).tone(.neutral)
    Seg("accent", icon: icon).tone(.accent)
    Seg("info", icon: icon).tone(.info)
    Seg("success", icon: icon).tone(.success)
    Seg("warning", icon: icon).tone(.warning)
    Seg("error", icon: icon).tone(.error)
    Seg("pending", icon: icon).tone(.pending)
    Seg("muted", icon: icon).tone(.muted)
    Seg("user", icon: icon).tone(.user)
  }
}

@MainActor
@Suite
struct `Seg kind` {
  // MARK: Tones

  @Test
  func `colours a toned icon in the tone's role and lifts the text to primary`()
    async throws
  {
    let picture = try await drawnPicture(everyone(icon: .info), columns: 20, rows: 10)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
       ℹ untoned
       ℹ neutral
       ℹ accent
       ℹ info
       ℹ success
       ℹ warning
       ℹ error
       ℹ pending
       ℹ muted
       ℹ user
      ── style ──
      .A.AAAAAAA
      .B.BBBBBBB
      .C.BBBBBB
      .D.BBBB
      .E.BBBBBBB
      .F.BBBBBBB
      .G.BBBBB
      .H.BBBBBBB
      .A.BBBBB
      .I.BBBB
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary
      C  fg=accent
      D  fg=info
      E  fg=success
      F  fg=warning
      G  fg=error
      H  fg=pending
      I  fg=user

      """
    }
  }

  @Test
  func `colours the text of a toned segment with no icon in the tone's role`()
    async throws
  {
    let picture = try await drawnPicture(everyone(icon: nil), columns: 20, rows: 10)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
       untoned
       neutral
       accent
       info
       success
       warning
       error
       pending
       muted
       user
      ── style ──
      .AAAAAAA
      .BBBBBBB
      .CCCCCC
      .DDDD
      .EEEEEEE
      .FFFFFFF
      .GGGGG
      .HHHHHHH
      .AAAAA
      .IIII
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary
      C  fg=accent
      D  fg=info
      E  fg=success
      F  fg=warning
      G  fg=error
      H  fg=pending
      I  fg=user

      """
    }
  }

  @Test
  func `draws every tone with the hue taken away under NO_COLOR`() async throws {
    let icon = try await drawnPicture(
      everyone(icon: .warn), columns: 20, rows: 10, profile: .noColor)
    let plain = try await drawnPicture(
      everyone(icon: nil), columns: 20, rows: 10, profile: .noColor)
    assertInlineSnapshot(of: icon.styles + "\n\n" + plain.styles, as: .lines) {
      """
      ── chars ──
       ⚠ untoned
       ⚠ neutral
       ⚠ accent
       ⚠ info
       ⚠ success
       ⚠ warning
       ⚠ error
       ⚠ pending
       ⚠ muted
       ⚠ user
      ── style ──
      .A.AAAAAAA

      .B





      .A
      ── legend ──
      .  default
      A  dim
      B  bold


      ── chars ──
       untoned
       neutral
       accent
       info
       success
       warning
       error
       pending
       muted
       user
      ── style ──
      .AAAAAAA

      .BBBBBB





      .AAAAA
      ── legend ──
      .  default
      A  dim
      B  bold

      """
    }
  }

  @Test
  func `draws the icons of the page in their ASCII forms`() async throws {
    let picture = try await drawnPicture(
      Status {
        Seg("info", icon: .info).tone(.info)
        Seg("warn", icon: .warn).tone(.warning)
        Seg("pending", icon: .clock).tone(.pending)
        Seg("main", icon: .branch)
      },
      columns: 80, rows: 2, profile: .ascii)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      --------------------------------------------------------------------------------
       (i) info  [!] warn  [*] pending  git: main
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .BBB.CCCC..DDD.CCCC..EEE.CCCCCCC..FFFF.FFFF
      ── legend ──
      .  default
      A  fg=border
      B  fg=info
      C  fg=primary
      D  fg=warning
      E  fg=pending
      F  fg=secondary

      """
    }
  }

  @Test
  func `draws the page's tones at 80 columns, and four of them at 40`() async throws {
    let wide = try await drawnPicture(tonesState(), columns: 80, rows: 3)
    let narrow = try await drawnPicture(tonesState(), columns: 40, rows: 3)
    assertInlineSnapshot(of: wide.styles + "\n\n" + narrow.styles, as: .lines) {
      """
      ── chars ──
       ℹ outside a status
      ────────────────────────────────────────────────────────────────────────────────
       neutral  accent  ℹ info  success  ⚠ warning  ⚠ error  ◷ pending  muted  user
      ── style ──
      .A.BBBBBBBBBBBBBBBB
      CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
      .BBBBBBB..DDDDDD..E.BBBB..FFFFFFF..G.BBBBBBB..H.BBBBB..I.BBBBBBB..AAAAA..JJJJ
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary
      C  fg=border
      D  fg=accent
      E  fg=info
      F  fg=success
      G  fg=warning
      H  fg=error
      I  fg=pending
      J  fg=user


      ── chars ──
       ℹ outside a status
      ────────────────────────────────────────
       neutral  accent  ℹ info  success
      ── style ──
      .A.BBBBBBBBBBBBBBBB
      CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
      .BBBBBBB..DDDDDD..E.BBBB..FFFFFFF
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary
      C  fg=border
      D  fg=accent
      E  fg=info
      F  fg=success

      """
    }
  }

  @Test
  func `draws the page's tones under NO_COLOR at 80 and at 40 columns`() async throws {
    let wide = try await drawnPicture(
      tonesState(), columns: 80, rows: 3, profile: .noColor)
    let narrow = try await drawnPicture(
      tonesState(), columns: 40, rows: 3, profile: .noColor)
    assertInlineSnapshot(of: wide.styles + "\n\n" + narrow.styles, as: .lines) {
      """
      ── chars ──
       ℹ outside a status
      ────────────────────────────────────────────────────────────────────────────────
       neutral  accent  ℹ info  success  ⚠ warning  ⚠ error  ◷ pending  muted  user
      ── style ──
      .A
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ..........BBBBBB..................................................AAAAA
      ── legend ──
      .  default
      A  dim
      B  bold


      ── chars ──
       ℹ outside a status
      ────────────────────────────────────────
       neutral  accent  ℹ info  success
      ── style ──
      .A
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ..........BBBBBB
      ── legend ──
      .  default
      A  dim
      B  bold

      """
    }
  }

  @Test
  func `fits the page's tones to the ASCII widths at 80 and at 40 columns`() async throws
  {
    let wide = try await drawnPicture(
      tonesState(), columns: 80, rows: 3, profile: .ascii)
    let narrow = try await drawnPicture(
      tonesState(), columns: 40, rows: 3, profile: .ascii)
    assertInlineSnapshot(of: wide.styles + "\n\n" + narrow.styles, as: .lines) {
      """
      ── chars ──
       (i) outside a status
      --------------------------------------------------------------------------------
       neutral  accent  (i) info  success  [!] warning  [!] error  [*] pending  muted
      ── style ──
      .AAA.BBBBBBBBBBBBBBBB
      CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
      .BBBBBBB..DDDDDD..EEE.BBBB..FFFFFFF..GGG.BBBBBBB..HHH.BBBBB..III.BBBBBBB..AAAAA
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary
      C  fg=border
      D  fg=accent
      E  fg=info
      F  fg=success
      G  fg=warning
      H  fg=error
      I  fg=pending


      ── chars ──
       (i) outside a status
      ----------------------------------------
       neutral  accent  (i) info  success
      ── style ──
      .AAA.BBBBBBBBBBBBBBBB
      CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC
      .BBBBBBB..DDDDDD..EEE.BBBB..FFFFFFF
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=primary
      C  fg=border
      D  fg=accent
      E  fg=info
      F  fg=success

      """
    }
  }

  // MARK: Anatomy

  @Test
  func `draws one row of a blank, the icon and a blank, the text, and a blank`()
    async throws
  {
    let plain = try await drawnPicture(Seg("text"), columns: 20, rows: 1)
    let icon = try await drawnPicture(Seg("text", icon: .info), columns: 20, rows: 1)
    #expect(plain.rows == [" text"])
    #expect(icon.rows == [" ℹ text"])
    #expect(measuredSize(Seg("text"), ProposedSize(width: nil, height: nil)).columns == 6)
    #expect(
      measuredSize(Seg("text", icon: .info), ProposedSize(width: nil, height: nil))
        .columns
        == 8)
  }

  @Test
  func `puts a child between the icon and the text with a blank after it`() async throws {
    let seg = Seg("cpu", icon: .info) { Meter(0.5) }
    let picture = try await drawnPicture(seg, columns: 40, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
       ℹ ████░░░░ cpu
      ── style ──
      .A.BBBBCCCC.AAA
      ── legend ──
      .  default
      A  fg=secondary
      B  fg=accent
      C  fg=border

      """
    }
    let size = measuredSize(seg, ProposedSize(width: nil, height: nil))
    #expect(size.rows == 1)
  }

  @Test
  func `draws a child ahead of the text of a segment with no icon`() async throws {
    let seg = Seg("cpu") { Meter(0.5) }
    let picture = try await drawnPicture(seg, columns: 40, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
       ████░░░░ cpu
      ── style ──
      .AAAABBBB.CCC
      ── legend ──
      .  default
      A  fg=accent
      B  fg=border
      C  fg=secondary

      """
    }
  }

  @Test
  func `keeps the cells of wide characters whole, and truncates between them`()
    async throws
  {
    let text = "日本語テキスト"
    let natural = try await drawnPicture(Seg(text), columns: 20, rows: 1)
    #expect(natural.rows == [" 日本語テキスト"])
    #expect(measuredSize(Seg(text), ProposedSize(width: nil, height: nil)).columns == 16)
    var cut: [String] = []
    for columns in 8...10 {
      let picture = try await drawnPicture(
        Seg(text).frame(width: columns), columns: 12, rows: 1)
      cut.append(picture.rows[0])
    }
    assertInlineSnapshot(of: cut.joined(separator: "\n"), as: .lines) {
      """
       日本…
       日本語…
       日本語…
      """
    }
  }

  @Test
  func `keeps a span's own look and styles the rest of the text in the segment's role`()
    async throws
  {
    let text = Spans([TextSpan("see "), TextSpan("src/server.lua", tokens: [.accent])])
    let picture = try await drawnPicture(
      Seg(text, icon: .info).tone(.warning), columns: 30, rows: 1)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
       ℹ see src/server.lua
      ── style ──
      .A.BBBBCCCCCCCCCCCCCC
      ── legend ──
      .  default
      A  fg=warning
      B  fg=primary
      C  fg=accent

      """
    }
  }

  @Test
  func `draws outside a strip the row it draws inside one, with no rule`() async throws {
    let alone = try await drawnPicture(Seg("ready", icon: .info), columns: 20, rows: 1)
    let inside = try await drawnPicture(
      Status { Seg("ready", icon: .info) }, columns: 20, rows: 2)
    #expect(alone.rows == [" ℹ ready"])
    #expect(inside.rows == ["────────────────────", " ℹ ready"])
  }

  @Test
  func `draws an icon with no text in three cells, the icon between two blanks`()
    async throws
  {
    let picture = try await drawnPicture(Seg(icon: .warn), columns: 20, rows: 1)
    #expect(picture.rows == [" ⚠"])
    #expect(
      measuredSize(Seg(icon: .warn), ProposedSize(width: nil, height: nil)).columns == 3)
  }

  @Test
  func `draws children with no text between two blanks`() async throws {
    let seg = Seg { TesseraCore.Text("ab") }
    #expect(measuredSize(seg, ProposedSize(width: nil, height: nil)).columns == 4)
    let picture = try await drawnPicture(
      Status {
        Seg { TesseraCore.Text("ab") }
        Seg("x")
      }, columns: 20, rows: 2)
    #expect(picture.rows[1] == " ab  x")
  }
}
