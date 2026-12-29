import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminal
import TesseraTerminalCore
import TesseraTerminalInMemory
import TesseraTerminalInput
import Testing

@testable import TesseraHarness

/// A status list drawn in roles: each line's glyph says what its colour says.
private final class StatusApp: Application {
  var body: some View {
    EnvironmentReader { environment in
      let roles = environment.styleRoles
      VStack(spacing: 0) {
        TextRows("✓ build passed", style: roles[.success])
        TextRows("✗ lint failed", style: roles[.error])
        TextRows("› deploy", style: roles[.selectionFill])
        TextRows("  queued", style: roles[.secondary])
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
      ✓ build passed
      ✗ lint failed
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
      ✓ build passed
      ✗ lint failed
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
      ✓ build passed
      ✗ lint failed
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
  func `a passive live run sends the terminal no query`() async throws {
    let size = TerminalSize(columns: 16, rows: 4)
    let device = InMemoryTerminalDevice(size: size)
    let configuration = TerminalApplicationConfiguration(
      modes: [], synchronizedOutput: .disabled, colorCapability: .force(.truecolor))

    try await InMemoryTerminalSession(device: device).withApplicationTerminal(
      configuration: configuration
    ) { session in
      _ = try await LiveHost.drive(StatusApp(), in: session, colorFGBG: nil)
    }

    let output = try #require(String(bytes: await device.bytes, encoding: .utf8))
    #expect(output.contains("build passed"))
    // OSC 4, 10 and 11 ask for colours, and DA1 closes every probe round.
    #expect(!output.contains("\u{1B}]"))
    #expect(!output.contains("\u{1B}[c"))
  }

  @Test
  func `a colour depth that changes mid-run redraws the roles in the new depth`()
    async throws
  {
    let size = TerminalSize(columns: 16, rows: 4)
    let device = InMemoryTerminalDevice(
      size: size, cellPixelSize: nil, inputBytes: [], keepsInputOpen: true)
    let configuration = TerminalApplicationConfiguration(
      modes: [], synchronizedOutput: .disabled, colorCapability: .force(.noColor))
    var drawn: ArraySlice<UInt8> = []
    let scope: @MainActor (TerminalSession) async throws -> Void = { session in
      let driver = Driver(app: StatusApp(), size: size, session: session)
      try await driver.start()
      let before = await device.bytes.count
      await session.setColorCapability(.force(.ansi16))
      try await driver.step(.key(Key(code: .character("x"))))
      drawn = await device.bytes.dropFirst(before)
    }

    try await InMemoryTerminalSession(device: device).withApplicationTerminal(
      configuration: configuration
    ) { session in
      do {
        try await scope(session)
      } catch {
        await device.closeInput()
        throw error
      }
      await device.closeInput()
    }

    let output = try #require(String(bytes: drawn, encoding: .utf8))
    assertInlineSnapshot(of: output.debugDescription, as: .lines) {
      #"""
      "\u{1B}[2J\u{1B}[1;1H\u{1B}[0m\u{1B}[92m✓ build passed\u{1B}[0m  \u{1B}[2;1H\u{1B}[91m✗ lint failed\u{1B}[0m   \u{1B}[3;1H\u{1B}[7m› deploy\u{1B}[0m        \u{1B}[4;1H\u{1B}[2m  queued\u{1B}[0m        \u{1B}[0m\u{1B}[?25l"
      """#
    }
  }
}
