import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness

/// A status list drawn in roles: each line's glyph says what its colour says.
private final class StatusApp: Application {
  var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      VStack(spacing: 0) {
        Text("✓ build passed", style: roles[.success])
        Text("✗ lint failed", style: roles[.error])
        Text("› deploy", style: roles[.selectionFill])
        Text("  queued", style: roles[.secondary])
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
struct StyleRoleHarnessTests {
  private func styledGrid(_ profile: TerminalProfile) async throws -> String {
    var grid = ""
    let make: @MainActor () -> StatusApp = { StatusApp() }
    try await HeadlessHost<StatusApp>.run(
      name: "status",
      viewport: .custom(TerminalSize(columns: 16, rows: 4)),
      profile: profile,
      make: make
    ) { host in
      grid = try host.screen.styledGridText()
    }
    return grid
  }

  private func chars(of grid: String) -> Substring {
    grid.split(separator: "── style ──", maxSplits: 1)[0]
  }

  @Test
  func `a reported dark theme draws the roles in colours derived from it`() async throws {
    let grid = try await styledGrid(TerminalProfile(colors: .truecolor, theme: .dark))

    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      ✓build passed
      ✗lint failed
      › deploy
        queued
      ── style ──
      AAAAAAAAAAAAAA
      BBBBBBBBBBBBB
      CCCCCCCC
      DDDDDDDD
      ── legend ──
      .  default
      A  fg=indexed(10)
      B  fg=#ff8080
      C  bg=#194242
      D  fg=#8b8b8b

      """
    }
  }

  @Test
  func `colors none draws no colour and keeps every glyph`() async throws {
    let coloured = try await styledGrid(TerminalProfile(colors: .truecolor, theme: .dark))
    let grid = try await styledGrid(TerminalProfile(colors: .none, theme: .dark))

    #expect(chars(of: grid) == chars(of: coloured))
    #expect(!grid.contains("fg=") && !grid.contains("bg="))
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      ✓build passed
      ✗lint failed
      › deploy
        queued
      ── style ──


      AAAAAAAA
      BBBBBBBB
      ── legend ──
      .  default
      A  reverse
      B  dim

      """
    }
  }

  @Test
  func `NO_COLOR draws no colour and keeps every glyph`() async throws {
    let coloured = try await styledGrid(TerminalProfile(colors: .truecolor, theme: .dark))
    let grid = try await styledGrid(
      TerminalProfile(colors: .truecolor, theme: .dark, environment: ["NO_COLOR": "1"]))

    #expect(chars(of: grid) == chars(of: coloured))
    #expect(!grid.contains("fg=") && !grid.contains("bg="))
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      ✓build passed
      ✗lint failed
      › deploy
        queued
      ── style ──


      AAAAAAAA
      BBBBBBBB
      ── legend ──
      .  default
      A  reverse
      B  dim

      """
    }
  }
}
