import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// The core text view, which the Text page's kind of the same name would hide.
private typealias Text = TesseraCore.Text

private let shaded: KindLooks = {
  var looks = KindLooks()
  looks.statusRule = .surfaceFill
  return looks
}()

/// A line of text, a strip with a segment in each group, and a line of text.
@MainActor
private func strip() -> some View {
  Col(spacing: .none) {
    Text("above the bar")
    Status {
      Seg("main", icon: .branch)
      Seg("ready").tone(.success)
      Seg("2", icon: .warn, side: .right).tone(.error)
      Seg("12:00", side: .right)
    }
    Text("below the bar")
  }
}

@MainActor
@Suite
struct `Status kind on a shaded row` {
  @Test
  func `takes one row with no rule above it at 80 and 40 columns`() async throws {
    let wide = try await drawnPicture(
      strip().environment(\.kindLooks, shaded), columns: 80, rows: 3)
    assertInlineSnapshot(of: wide.text, as: .lines) {
      """
      above the bar
       ⎇ main  ready                                                       ⚠ 2  12:00
      below the bar
      """
    }
    let narrow = try await drawnPicture(
      strip().environment(\.kindLooks, shaded), columns: 40, rows: 3)
    assertInlineSnapshot(of: narrow.text, as: .lines) {
      """
      above the bar
       ⎇ main  ready               ⚠ 2  12:00
      below the bar
      """
    }
  }

  @Test
  func `fills the whole row with the surface colour`() async throws {
    let picture = try await drawnPicture(
      strip().environment(\.kindLooks, shaded), columns: 40, rows: 3, profile: .roles)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      above the bar
       ⎇ main  ready               ⚠ 2  12:00
      below the bar
      ── style ──

      ABABBBBAACCCCCAAAAAAAAAAAAAAADAEAABBBBBA
      ── legend ──
      .  default
      A  bg=surface
      B  fg=secondary bg=surface
      C  fg=success bg=surface
      D  fg=error bg=surface
      E  fg=primary bg=surface

      """
    }
  }

  @Test
  func `looks like a bar with no rule under NO_COLOR and in ASCII, where a fill shows`()
    async throws
  {
    let plain = try await drawnPicture(
      strip().environment(\.kindLooks, shaded), columns: 40, rows: 3, profile: .noColor)
    assertInlineSnapshot(of: plain.text, as: .lines) {
      """
      above the bar
       ⎇ main  ready               ⚠ 2  12:00
      below the bar
      """
    }
    let ascii = try await drawnPicture(
      strip().environment(\.kindLooks, shaded), columns: 40, rows: 3, profile: .ascii)
    assertInlineSnapshot(of: ascii.text, as: .lines) {
      """
      above the bar
       git: main  ready          [!] 2  12:00
      below the bar
      """
    }
  }

  @Test
  func `draws a transparent strip as one row with no fill`() async throws {
    let picture = try await drawnPicture(
      Status { Seg("main") }.transparent().environment(\.kindLooks, shaded),
      columns: 20, rows: 2, profile: .roles)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
       main
      ── style ──
      .AAAA
      ── legend ──
      .  default
      A  fg=secondary

      """
    }
  }

  @Test
  func `draws the rule above in the default looks`() async throws {
    let picture = try await drawnPicture(strip(), columns: 40, rows: 4)
    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      above the bar
      ────────────────────────────────────────
       ⎇ main  ready               ⚠ 2  12:00
      below the bar
      """
    }
  }

  @Test
  func `breaks no invariant at 80 and 40 columns`() async throws {
    for columns in [80, 40] {
      let found = try await violations(
        of: { strip().environment(\.kindLooks, shaded) }, columns: columns, rows: 3)
      #expect(errors(in: found).isEmpty, "\(found)")
    }
  }
}
