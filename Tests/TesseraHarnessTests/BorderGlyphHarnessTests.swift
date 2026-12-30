import Foundation
import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminal
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness

/// One word inside a ring of one family.
private final class RingApp: Application {
  private let style: BorderStyle

  var body: some View {
    TextRows("ring").border(style)
  }

  init(_ style: BorderStyle) {
    self.style = style
  }

  func apply(_ event: InputEvent) {}
}

/// A titled box, a heavy ring, a dashed ring, and a rule: the border kinds' pieces.
private final class FamiliesApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Box(title: "Card") {
        TextRows("body")
      }
      TextRows("sel").border(.heavy)
      TextRows("drop").border(.dashed)
      Divider()
    }
  }

  func apply(_ event: InputEvent) {}
}

private let truecolor = TerminalProfile(colors: .truecolor, theme: .dark)
private let truecolorAscii = TerminalProfile(
  colors: .truecolor, glyphs: .ascii, theme: .dark)

@MainActor
struct BorderGlyphHarnessTests {
  private func styledGrid(
    _ style: BorderStyle,
    _ profile: TerminalProfile
  ) async throws -> String {
    var grid = ""
    let make: @MainActor () -> RingApp = { RingApp(style) }
    try await HeadlessHost<RingApp>.run(
      name: "ring",
      viewport: .custom(TerminalSize(columns: 6, rows: 3)),
      profile: profile,
      make: make
    ) { host in
      grid = try host.screen.styledGridText()
    }
    return grid
  }

  private func run(
    _ profile: TerminalProfile,
    size: TerminalSize
  ) async throws -> (rows: [String], bytes: [UInt8]) {
    var rows: [String] = []
    var bytes: [UInt8] = []
    let make: @MainActor () -> FamiliesApp = { FamiliesApp() }
    try await HeadlessHost<FamiliesApp>.run(
      name: "families",
      viewport: .custom(size),
      profile: profile,
      make: make
    ) { host in
      rows = host.screenRows
      bytes = await host.writtenBytes()
    }
    return (rows, bytes)
  }

  // MARK: Families beside their ASCII fallbacks

  @Test
  func
    `single border grids draw the light set in the border role and fall back to plus dash pipe`()
    async throws
  {
    var grid = try await styledGrid(.single, truecolor)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      ┌────┐
      │ring│
      └────┘
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
    grid = try await styledGrid(.single, truecolorAscii)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      +----+
      |ring|
      +----+
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
  }

  @Test
  func `rounded border grids draw the arc corners and fall back to the ascii ring`()
    async throws
  {
    var grid = try await styledGrid(.rounded, truecolor)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      ╭────╮
      │ring│
      ╰────╯
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
    grid = try await styledGrid(.rounded, truecolorAscii)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      +----+
      |ring|
      +----+
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
  }

  @Test
  func `heavy border grids draw the heavy set and fall back to the ascii ring`()
    async throws
  {
    var grid = try await styledGrid(.heavy, truecolor)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      ┏━━━━┓
      ┃ring┃
      ┗━━━━┛
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
    grid = try await styledGrid(.heavy, truecolorAscii)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      +----+
      |ring|
      +----+
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
  }

  @Test
  func `double border grids draw the double set and fall back to the ascii ring`()
    async throws
  {
    var grid = try await styledGrid(.double, truecolor)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      ╔════╗
      ║ring║
      ╚════╝
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
    grid = try await styledGrid(.double, truecolorAscii)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      +----+
      |ring|
      +----+
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
  }

  @Test
  func `dashed border grids draw the light dashes and fall back to plus dash colon`()
    async throws
  {
    var grid = try await styledGrid(.dashed, truecolor)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      ╌╌╌╌╌╌
      ╎ring╎
      ╌╌╌╌╌╌
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
    grid = try await styledGrid(.dashed, truecolorAscii)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      +----+
      :ring:
      +----+
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
  }

  @Test
  func
    `heavy dashed border grids draw the heavy dashes and fall back to plus dash colon`()
    async throws
  {
    var grid = try await styledGrid(.heavyDashed, truecolor)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      ╍╍╍╍╍╍
      ╏ring╏
      ╍╍╍╍╍╍
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
    grid = try await styledGrid(.heavyDashed, truecolorAscii)
    assertInlineSnapshot(of: grid, as: .lines) {
      """
      ── chars ──
      +----+
      :ring:
      +----+
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
  }

  @Test
  func `ascii border grids are the same in both glyph families`() async throws {
    let unicode = try await styledGrid(.ascii, truecolor)
    let ascii = try await styledGrid(.ascii, truecolorAscii)

    #expect(unicode == ascii)
    assertInlineSnapshot(of: unicode, as: .lines) {
      """
      ── chars ──
      +----+
      |ring|
      +----+
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
  }

  @Test
  func `custom border grids draw the supplied glyphs in both glyph families`()
    async throws
  {
    let style = BorderStyle.custom(
      BorderGlyphs(corner: "◆", horizontal: "═", vertical: "║"))
    let unicode = try await styledGrid(style, truecolor)
    let ascii = try await styledGrid(style, truecolorAscii)

    #expect(unicode == ascii)
    assertInlineSnapshot(of: unicode, as: .lines) {
      """
      ── chars ──
      ◆════◆
      ║ring║
      ◆════◆
      ── style ──
      AAAAAA
      A....A
      AAAAAA
      ── legend ──
      .  default
      A  fg=#707070

      """
    }
  }

  @Test
  func
    `border colours follow the colour tier and a monochrome terminal keeps every glyph`()
    async throws
  {
    let coloured = try await styledGrid(.rounded, truecolor)
    let plain = try await styledGrid(
      .rounded, TerminalProfile(colors: .none, theme: .dark))

    #expect(
      coloured.split(separator: "── style ──")[0]
        == plain.split(separator: "── style ──")[0]
    )
    #expect(coloured.contains("fg="))
    #expect(!plain.contains("fg=") && !plain.contains("bg="))
  }

  // MARK: Glyph family on the terminal

  @Test
  func `glyphs ascii draws only ascii bytes and glyphs unicode draws the families`()
    async throws
  {
    let size = TerminalSize(columns: 16, rows: 10)
    let asciiProfile = try profile(of: "app families\nterm glyphs=ascii colors=none\n")
    let unicodeProfile = try profile(
      of: "app families\nterm glyphs=unicode colors=none\n")
    let ascii = try await run(asciiProfile, size: size)
    let unicode = try await run(unicodeProfile, size: size)

    #expect(!ascii.bytes.isEmpty)
    #expect(ascii.bytes.allSatisfy { $0 <= 0x7E })
    assertInlineSnapshot(of: ascii.rows.joined(separator: "\n"), as: .lines) {
      """
      +- Card -+
      | body   |
      +--------+
      +---+
      |sel|
      +---+
      +----+
      :drop:
      +----+
      ----------------
      """
    }
    #expect(unicode.bytes.contains { $0 > 0x7E })
    assertInlineSnapshot(of: unicode.rows.joined(separator: "\n"), as: .lines) {
      """
      ╭─ Card ─╮
      │ body   │
      ╰────────╯
      ┏━━━┓
      ┃sel┃
      ┗━━━┛
      ╌╌╌╌╌╌
      ╎drop╎
      ╌╌╌╌╌╌
      ────────────────
      """
    }
  }

  @Test
  func `glyphs nerdfont parses to the Nerd Font charset and draws the Unicode families`()
    async throws
  {
    let size = TerminalSize(columns: 16, rows: 10)
    let nerdFontProfile = try profile(
      of: "app families\nterm glyphs=nerdfont colors=none\n")
    let unicodeProfile = try profile(
      of: "app families\nterm glyphs=unicode colors=none\n")

    #expect(nerdFontProfile.glyphs == .nerdFont)
    let nerdFont = try await run(nerdFontProfile, size: size)
    let unicode = try await run(unicodeProfile, size: size)
    #expect(nerdFont.rows == unicode.rows)
    #expect(nerdFont.rows.first == "╭─ Card ─╮")
  }

  @Test
  func `a scenario with term glyphs ascii runs the app in the ascii glyph family`()
    async throws
  {
    let scratch = try ScratchDirectory()
    try scratch.write(
      "families.scn",
      """
      app families
      size 16x10
      term glyphs=ascii colors=none
      shot ring
      """)
    var registry = ApplicationRegistry()
    registry.register("families", viewports: [.desktop]) { FamiliesApp() }

    let reports = await ScenarioRunner(registry: registry, record: true).run(scratch.path)

    #expect(reports.map(\.passed) == [true])
    let screen = try #require(scratch.read("families/ring.txt"))
    #expect(screen.utf8.allSatisfy { $0 <= 0x7E })
    #expect(screen.contains("+- Card"))
  }

  private func profile(of source: String) throws -> TerminalProfile {
    try ScenarioParser.parse(source, file: "t.scn", knownApps: ["families"]).terminal
  }
}
