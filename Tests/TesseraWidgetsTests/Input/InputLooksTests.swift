import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

@MainActor
private final class LookApp: @MainActor Application {
  private let input: Input
  private let looks: KindLooks
  private let isFocused: Bool

  var body: some View {
    input.inert(!isFocused).environment(\.kindLooks, looks)
  }

  init(_ input: Input, isFocused: Bool, _ looks: KindLooks) {
    self.input = input
    self.isFocused = isFocused
    self.looks = looks
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private final class SampleApp: @MainActor Application {
  var body: some View {
    Input("api-gateway").kindLooksFocused().inert()
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite
struct `Input alternative looks` {
  private func grid(
    _ input: Input, isFocused: Bool = false, columns: Int = 40, rows: Int = 1,
    glyphs: TerminalGlyphs = .unicode,
    colors: TerminalColors = .truecolor,
    _ change: (inout KindLooks) -> Void
  ) async throws -> String {
    var looks = KindLooks()
    change(&looks)
    let make: @MainActor () -> LookApp = { [looks] in
      LookApp(input, isFocused: isFocused, looks)
    }
    var grid = ""
    try await HeadlessHost<LookApp>.run(
      name: "look", viewport: .custom(TerminalSize(columns: columns, rows: rows)),
      profile: colors == .none
        ? TerminalProfile(colors: .none, glyphs: glyphs)
        : TerminalProfile(colors: colors, glyphs: glyphs, theme: .probe),
      make: make
    ) { host in
      grid = try host.screen.styledGridText()
    }
    return grid
  }

  @Test
  func `the alternative frame puts a ring around an input that names no variant`()
    async throws
  {
    let ring = try await grid(Input("sk-live-4f9a2c").secret(), rows: 3) {
      $0.inputFrame = .ring
    }
    let named = try await grid(Input("api-gateway").variant(.field), rows: 3) {
      $0.inputFrame = .ring
    }
    let drawn = try await grid(Input("api-gateway").variant(.field), rows: 3) { _ in }

    #expect(named == drawn)
    assertInlineSnapshot(of: ring, as: .lines) {
      """
      ── chars ──
      ╭──────────────────────────────────────╮
      │••••••••••••••                  │ Show│
      ╰──────────────────────────────────────╯
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ABBBBBBBBBBBBBB..................ABBBBBA
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=border
      B  fg=primary

      """
    }
  }

  @Test
  func `the alternative focus keeps the fill and marks the start`() async throws {
    let start = try await grid(Input("api-gateway"), isFocused: true) {
      $0.inputFocus = .start
    }

    assertInlineSnapshot(of: start, as: .lines) {
      """
      ── chars ──
      ▌api-gateway
      ── style ──
      ABBBBBBBBBBBCCCCCCCCCCCCCCCCCCCCCCCCCCCA
      ── legend ──
      .  default
      A  fg=accent bg=surface
      B  fg=primary bg=surface
      C  bg=surface

      """
    }
  }

  @Test
  func `a sample that takes no focus draws as if it had it`() async throws {
    let focused = try await grid(Input("api-gateway"), isFocused: true) { _ in }
    var shown = ""
    let make: @MainActor () -> SampleApp = { SampleApp() }
    try await HeadlessHost<SampleApp>.run(
      name: "sample", viewport: .custom(TerminalSize(columns: 40, rows: 1)),
      profile: TerminalProfile(colors: .truecolor, theme: .probe), make: make
    ) { host in
      shown = try host.screen.styledGridText()
    }

    #expect(shown == focused)
  }

  @Test
  func `the alternative disabled input keeps the fill`() async throws {
    let filled = try await grid(Input("api-gateway").disabled()) {
      $0.inputDisabled = .filled
    }
    let colourless = try await grid(Input("api-gateway").disabled(), colors: .none) {
      $0.inputDisabled = .filled
    }

    #expect(colourless.contains("│api-gateway                           │"))

    assertInlineSnapshot(of: filled, as: .lines) {
      """
      ── chars ──
       api-gateway
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=disabled bg=surface

      """
    }
  }

  @Test
  func `the alternative reveal is the eye icon and the word where it has no form`()
    async throws
  {
    let hidden = try await grid(Input("sk-live-4f9a2c").secret()) {
      $0.inputReveal = .eye
    }
    let shown = try await grid(Input("sk-live-4f9a2c").secret().reveal()) {
      $0.inputReveal = .eye
    }
    let ascii = try await grid(
      Input("sk-live-4f9a2c").secret().reveal(), glyphs: .ascii
    ) {
      $0.inputReveal = .eye
    }

    assertInlineSnapshot(of: hidden, as: .lines) {
      """
      ── chars ──
       ••••••••••••••                     │ ◉
      ── style ──
      ABBBBBBBBBBBBBBAAAAAAAAAAAAAAAAAAAAACBBA
      ── legend ──
      .  default
      A  bg=surface
      B  fg=primary bg=surface
      C  fg=border bg=surface

      """
    }
    assertInlineSnapshot(of: shown, as: .lines) {
      """
      ── chars ──
       sk-live-4f9a2c                     │ ⦸
      ── style ──
      ABBBBBBBBBBBBBBAAAAAAAAAAAAAAAAAAAAACBBA
      ── legend ──
      .  default
      A  bg=surface
      B  fg=primary bg=surface
      C  fg=border bg=surface

      """
    }
    assertInlineSnapshot(of: ascii, as: .lines) {
      """
      ── chars ──
       sk-live-4f9a2c                  | Hide
      ── style ──
      ABBBBBBBBBBBBBBAAAAAAAAAAAAAAAAAACBBBBBA
      ── legend ──
      .  default
      A  bg=surface
      B  fg=primary bg=surface
      C  fg=border bg=surface

      """
    }
  }

  @Test
  func `the alternative end of a long value has no mark`() async throws {
    let long = try await grid(Input("0123456789abcdef"), columns: 12) {
      $0.inputLongValue = .unmarked
    }

    assertInlineSnapshot(of: long, as: .lines) {
      """
      ── chars ──
       0123456789
      ── style ──
      ABBBBBBBBBBA
      ── legend ──
      .  default
      A  bg=surface
      B  fg=primary bg=surface

      """
    }
  }
}
