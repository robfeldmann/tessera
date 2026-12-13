import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

@MainActor
@Suite
struct `Rule drawing` {
  private let hairline80 = String(repeating: "─", count: 80)

  @Test
  func `a bare rule is a hairline the full width`() {
    #expect(drawnText(Rule(), columns: 80, rows: 1) == hairline80)
    #expect(drawnText(Rule(), columns: 40, rows: 1) == String(repeating: "─", count: 40))
  }

  @Test
  func `a label sits centred in the line one cell clear of it`() {
    #expect(
      drawnText(Rule("Yesterday"), columns: 80, rows: 1)
        == String(repeating: "─", count: 34) + " Yesterday "
        + String(repeating: "─", count: 35))
    #expect(
      drawnText(Rule("Yesterday"), columns: 40, rows: 1)
        == String(repeating: "─", count: 14) + " Yesterday "
        + String(repeating: "─", count: 15))
  }

  @Test
  func `a time follows the label after a separator`() {
    #expect(
      drawnText(Rule("Checkpoint 4", time: "14:10"), columns: 40, rows: 1)
        == "───────── Checkpoint 4 · 14:10 ─────────")
  }

  @Test
  func `an end control sits after the line at the right edge`() {
    let rule = Rule("Checkpoint 4", time: "14:10") { Text("Open") }
    #expect(
      drawnText(rule, columns: 80, rows: 1)
        == "────────────────────────── Checkpoint 4 · 14:10 ─────────────────────────── Open"
    )
    #expect(
      drawnText(rule, columns: 40, rows: 1)
        == "────── Checkpoint 4 · 14:10 ─────── Open")
  }

  @Test
  func `a label too long for the line is cut and the line keeps a cell each side`() {
    let drawn = drawnText(
      Rule("History trimmed · 96k → 22k"), columns: 20, rows: 2)
    #expect(drawn.hasPrefix("─ History trimmed"))
  }

  @Test
  func `a line short of room cuts its label first and keeps a cell of line each side`() {
    let rule = Rule("History trimmed · 96k → 22k", icon: .warn, time: "14:02")
    for (columns, line) in [
      (40, "─ ⚠ History trimmed · 96k → 2… · 14:02 ─"),
      (30, "─ ⚠ History trimmed… · 14:02 ─"),
      (20, "─ ⚠ Histo… · 14:02 ─"),
      (12, "─ ⚠ Histo… ─"),
      (8, "─ ⚠ H… ─"),
      (5, "─ … ─"),
      (4, "────"),
      (2, "──"),
      (1, "─"),
      (0, ""),
    ] {
      #expect(drawnText(rule, columns: columns, rows: 1) == line, "at \(columns) columns")
    }
  }

  @Test
  func `a note puts the time at the right edge`() {
    let rule = Rule("Ben joined the session", time: "14:01").variant(.note)
    #expect(
      drawnText(rule, columns: 80, rows: 1)
        == "Ben joined the session" + String(repeating: " ", count: 53) + "14:01")
    #expect(
      drawnText(rule, columns: 40, rows: 1)
        == "Ben joined the session" + String(repeating: " ", count: 13) + "14:01")
  }

  @Test
  func `a note with an end is framed and the end follows the time`() {
    let rule = Rule("Save point 3", time: "14:02") { Text("Restore") }.variant(.note)
    #expect(
      drawnText(rule, columns: 40, rows: 3)
        == """
        ╭──────────────────────────────────────╮
        │ Save point 3          14:02  Restore │
        ╰──────────────────────────────────────╯
        """)
  }

  @Test
  func `a pin is a tee and a label on a raised pill with the end after it`() {
    let rule = Rule("Joined", time: "14:05") { Text("Restore") }.variant(.pin)
    #expect(drawnText(rule, columns: 40, rows: 1) == "├─ Joined · 14:05  Restore")
  }

  @Test
  func `ascii folds the hairline and the tee`() async throws {
    let picture = try await drawnPicture(
      Col(spacing: .none) {
        Rule("Yesterday")
        Rule("Save point", time: "14:02").variant(.pin)
      },
      columns: 30, rows: 2, profile: .ascii)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      --------- Yesterday ----------
      +- Save point | 14:02
      ── style ──
      AAAAAAAAA.BBBBBBBBB.AAAAAAAAAA
      AACDDDDDDDDDDCDCEEEEEC
      ── legend ──
      .  default
      A  fg=border
      B  fg=secondary
      C  bg=surface
      D  fg=secondary bg=surface
      E  fg=secondary bg=surface dim

      """
    }
  }

  @Test
  func `with no colour a toned pin is marked by its tee and its pill in reverse`()
    async throws
  {
    let picture = try await drawnPicture(
      Col(spacing: .none) {
        Rule("Yesterday").tone(.warning)
        Rule("Save point", time: "14:02").variant(.pin).tone(.warning)
      },
      columns: 30, rows: 2, profile: .noColor)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ───────── Yesterday ──────────
      ├─ Save point · 14:02
      ── style ──
      ..........AAAAAAAAA
      ..BCCCCCCCCCCBCBCCCCCB
      ── legend ──
      .  default
      A  dim
      B  reverse
      C  dim reverse

      """
    }
  }

  @Test
  func `a tone colours the line and the pill`() async throws {
    let picture = try await drawnPicture(
      Col(spacing: .none) {
        Rule("Yesterday", time: "12:00").tone(.warning)
        Rule("Save point", time: "14:02").variant(.pin).tone(.warning)
        Rule("Plain", time: "14:03").variant(.pin)
      },
      columns: 30, rows: 3, profile: .roles)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ───── Yesterday · 12:00 ──────
      ├─ Save point · 14:02
      ├─ Plain · 14:03
      ── style ──
      AAAAA.BBBBBBBBB.B.CCCCC.AAAAAA
      AADEEEEEEEEEEDEDFFFFFD
      GGHIIIIIHIHJJJJJH
      ── legend ──
      .  default
      A  fg=warning
      B  fg=secondary
      C  fg=secondary dim
      D  fg=warning bg=faint(warning)
      E  fg=secondary bg=faint(warning)
      F  fg=secondary bg=faint(warning) dim
      G  fg=border
      H  bg=surface
      I  fg=secondary bg=surface
      J  fg=secondary bg=surface dim

      """
    }
  }
}
