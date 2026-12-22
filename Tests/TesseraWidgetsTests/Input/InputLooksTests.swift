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
    colors: TerminalColors = .truecolor, pointerAt column: Int? = nil,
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
      if let column {
        let position = TerminalPosition(column: column, row: 0)
        try await host.send(
          .mouse(MouseEvent(kind: .move, position: position)), queued: [])
      }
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
  func `a disabled input draws no decoration`() async throws {
    let decorated = Input("api-gateway").decor([EditorDecor(from: 0, to: 3, .strong)])

    let plain = try await grid(Input("api-gateway").disabled()) { _ in }
    let disabled = try await grid(decorated.disabled()) { _ in }
    let enabled = try await grid(decorated) { _ in }

    #expect(disabled == plain)
    #expect(enabled.contains("bold"))
  }

  @Test
  func `a read-only input draws no clear mark and lights no half of its stepper`()
    async throws
  {
    let input = Input("4").stepper().clear().onAction { _ in }
    let editable = try await grid(input, isFocused: true) { _ in }
    let rest = try await grid(input.readonly(), isFocused: true) { _ in }

    #expect(editable.contains("⊗"))
    #expect(!rest.contains("⊗"))
    #expect(rest.contains("˄"))
    for column in [34, 38] {
      let hovered = try await grid(
        input.readonly(), isFocused: true, pointerAt: column
      ) { _ in }
      #expect(hovered == rest, "column \(column)")
    }
  }

  @Test
  func `the mark under the pointer is underlined, and nothing else is`() async throws {
    let input = Input("4").stepper().clear().onAction { _ in }
    let rest = try await grid(input, isFocused: true) { _ in }
    let overText = try await grid(input, isFocused: true, pointerAt: 1) { _ in }
    let overClear = try await grid(input, isFocused: true, pointerAt: 30) { _ in }
    let overUp = try await grid(input, isFocused: true, pointerAt: 34) { _ in }
    let disabled = try await grid(input.disabled(), isFocused: true, pointerAt: 34) { _ in
    }

    #expect(!rest.contains("underline"))
    #expect(overText == rest)
    #expect(!disabled.contains("underline"))
    assertInlineSnapshot(of: overClear, as: .lines) {
      """
      ── chars ──
      ┃4                            ⊗ │ ˄ │ ˅┃
      ── style ──
      AB...........................CD.EBBBEBBA
      ── legend ──
      .  default
      A  fg=focus bold
      B  fg=primary
      C  fg=secondary
      D  fg=secondary underline
      E  fg=border

      """
    }
    assertInlineSnapshot(of: overUp, as: .lines) {
      """
      ── chars ──
      ┃4                            ⊗ │ ˄ │ ˅┃
      ── style ──
      AB...........................CC.DBEBDBBA
      ── legend ──
      .  default
      A  fg=focus bold
      B  fg=primary
      C  fg=secondary
      D  fg=border
      E  fg=primary underline

      """
    }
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
  func `a text hidden whole shows the placeholder and the clear mark`() async throws {
    let hidden = try await grid(
      Input("!").placeholder("Ask").clear().decor([EditorDecor(from: 0, to: 1, .hide)])
    ) { _ in }

    #expect(hidden.contains("\n Ask                                  ⊗\n"), "\(hidden)")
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
