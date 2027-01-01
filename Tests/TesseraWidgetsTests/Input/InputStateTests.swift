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
private final class StateApp<Content: View>: @MainActor Application {
  private let content: Content
  private let isFocused: Bool

  var body: some View {
    content.inert(!isFocused)
  }

  init(_ content: Content, isFocused: Bool) {
    self.content = content
    self.isFocused = isFocused
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private final class SampleApp: @MainActor Application {
  var body: some View {
    Input(text: "booking-api").kindLooksFocused().inert()
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite
struct `Input states` {
  private func grid<Content: View>(
    _ content: Content, isFocused: Bool = false, columns: Int = 40, rows: Int = 1,
    glyphs: TerminalGlyphs = .unicode, colors: TerminalColors = .truecolor,
    pointerAt column: Int? = nil
  ) async throws -> String {
    let make: @MainActor () -> StateApp<Content> = {
      StateApp(content, isFocused: isFocused)
    }
    var grid = ""
    try await HeadlessHost<StateApp<Content>>.run(
      name: "state", viewport: .custom(TerminalSize(columns: columns, rows: rows)),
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
  func
    `an input with no style is one filled row, and the field style rings it`()
    async throws
  {
    let well = try await grid(Input(text: "booking-api"), rows: 3)
    let ring = try await grid(Input(text: "booking-api").inputStyle(.field), rows: 3)

    assertInlineSnapshot(of: well, as: .lines) {
      """
      ── chars ──
       booking-api
      ── style ──
      ABBBBBBBBBBBAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  bg=surface
      B  fg=primary bg=surface

      """
    }
    assertInlineSnapshot(of: ring, as: .lines) {
      """
      ── chars ──
      ╭──────────────────────────────────────╮
      │booking-api                           │
      ╰──────────────────────────────────────╯
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ABBBBBBBBBBB...........................A
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=border
      B  fg=primary

      """
    }
  }

  @Test
  func `a focused input keeps its fill and has a half block at both ends`() async throws {
    let focused = try await grid(Input(text: "booking-api"), isFocused: true)
    let ascii = try await grid(
      Input(text: "booking-api"), isFocused: true, glyphs: .ascii)

    assertInlineSnapshot(of: focused, as: .lines) {
      """
      ── chars ──
      ▌booking-api                           ▐
      ── style ──
      ABBBBBBBBBBBCCCCCCCCCCCCCCCCCCCCCCCCCCCA
      ── legend ──
      .  default
      A  fg=focus bg=surface bold
      B  fg=primary bg=surface
      C  bg=surface

      """
    }
    assertInlineSnapshot(of: ascii, as: .lines) {
      """
      ── chars ──
      >booking-api                           <
      ── style ──
      ABBBBBBBBBBBCCCCCCCCCCCCCCCCCCCCCCCCCCCA
      ── legend ──
      .  default
      A  fg=focus bg=surface bold
      B  fg=primary bg=surface
      C  bg=surface

      """
    }
  }

  @Test
  func `a disabled input keeps its fill and greys its text, with no brackets`()
    async throws
  {
    let disabled = try await grid(Input(text: "booking-api").disabled())

    assertInlineSnapshot(of: disabled, as: .lines) {
      """
      ── chars ──
       booking-api
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=disabled bg=surface

      """
    }
  }

  @Test
  func `in ASCII and with no color a disabled input stands between brackets`()
    async throws
  {
    let ascii = try await grid(Input(text: "booking-api").disabled(), glyphs: .ascii)
    let colorless = try await grid(Input(text: "booking-api").disabled(), colors: .none)

    assertInlineSnapshot(of: ascii, as: .lines) {
      """
      ── chars ──
      [booking-api                           ]
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=disabled bg=surface

      """
    }
    assertInlineSnapshot(of: colorless, as: .lines) {
      """
      ── chars ──
      [booking-api                           ]
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  dim

      """
    }
  }

  @Test
  func `a secret shows the word Show while hidden and Hide while shown`() async throws {
    let hidden = try await grid(Input(text: "sk-live").secret(), columns: 20)
    let shown = try await grid(
      Input(text: "sk-live").secret().revealed(), columns: 20, glyphs: .ascii)

    #expect(hidden.contains("\n •••••••     │ Show\n"), "\(hidden)")
    #expect(shown.contains("\n sk-live     | Hide\n"), "\(shown)")
  }

  @Test
  func `a value too long for an input at rest ends in the mark of a cut`() async throws {
    let long = try await grid(Input(text: "0123456789abcdef"), columns: 12)
    let ascii = try await grid(
      Input(text: "0123456789abcdef"), columns: 12, glyphs: .ascii)

    #expect(long.contains("\n 012345678…\n"), "\(long)")
    #expect(ascii.contains("\n 012345678~\n"), "\(ascii)")
  }

  @Test
  func `a disabled input draws its reason in italic on a row under it`() async throws {
    let input = Input(text: "booking-api").disabled(reason: "Locked while deploying")
    let colored = try await grid(input, rows: 2)
    let colorless = try await grid(input, rows: 2, colors: .none)
    let ascii = try await grid(input, rows: 2, glyphs: .ascii)

    assertInlineSnapshot(of: colored, as: .lines) {
      """
      ── chars ──
       booking-api
      Locked while deploying
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      BBBBBB.BBBBB.BBBBBBBBB
      ── legend ──
      .  default
      A  fg=disabled bg=surface
      B  fg=disabled italic

      """
    }
    assertInlineSnapshot(of: colorless, as: .lines) {
      """
      ── chars ──
      [booking-api                           ]
      Locked while deploying
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      BBBBBB.BBBBB.BBBBBBBBB
      ── legend ──
      .  default
      A  dim
      B  dim italic

      """
    }
    assertInlineSnapshot(of: ascii, as: .lines) {
      """
      ── chars ──
      [booking-api                           ]
      Locked while deploying
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      BBBBBB.BBBBB.BBBBBBBBB
      ── legend ──
      .  default
      A  fg=disabled bg=surface
      B  fg=disabled italic

      """
    }
  }

  @Test
  func `a reason wider than the input wraps under it`() async throws {
    let narrow = try await grid(
      Input(text: "api").disabled(reason: "Locked while deploying"), columns: 14, rows: 3)

    assertInlineSnapshot(of: narrow, as: .lines) {
      """
      ── chars ──
       api
      Locked while
      deploying
      ── style ──
      AAAAAAAAAAAAAA
      BBBBBB.BBBBB
      BBBBBBBBB
      ── legend ──
      .  default
      A  fg=disabled bg=surface
      B  fg=disabled italic

      """
    }
  }

  @Test
  func `a disabled input with no reason, or an empty one, is one row`() async throws {
    func stack(_ input: Input) -> some View {
      VStack(alignment: .leading) {
        input
        Text("under")
      }
    }

    let plain = try await grid(stack(Input(text: "api").disabled()), rows: 3)
    let empty = try await grid(stack(Input(text: "api").disabled(reason: "")), rows: 3)

    #expect(empty == plain)
    #expect(!plain.contains("italic"))
  }

  @Test
  func `a disabled input keeps its bars where there is no surface to fill`()
    async throws
  {
    var shown = ""
    let make: @MainActor () -> StateApp<Input> = {
      StateApp(Input(text: "api").disabled(), isFocused: false)
    }
    try await HeadlessHost<StateApp<Input>>.run(
      name: "state", viewport: .custom(TerminalSize(columns: 10, rows: 1)),
      profile: TerminalProfile(colors: .ansi16, theme: .light), make: make
    ) { host in
      shown = host.screen.text(ofRow: 0)
    }

    #expect(shown == "│api     │")
  }

  @Test
  func `a disabled field's note stands under the reason of its input`() async throws {
    let field = Field("Name") {
      Input(text: "booking-api").disabled(reason: "Locked while deploying")
    }
    .hint("Lowercase letters")
    .disabledAround()

    let stacked = try await grid(field, rows: 4)

    assertInlineSnapshot(of: stacked, as: .lines) {
      """
      ── chars ──
      Name
       booking-api
      Locked while deploying
      Lowercase letters
      ── style ──
      AAAA
      BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      CCCCCC.CCCCC.CCCCCCCCC
      AAAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=disabled
      B  fg=disabled bg=surface
      C  fg=disabled italic

      """
    }
  }

  @Test
  func `a disabled editor keeps its fill and draws its reason under it`() async throws {
    let editor = Editor(text: "one\ntwo").disabled(reason: "Nothing running")
    let colored = try await grid(editor, columns: 20, rows: 3)
    let colorless = try await grid(editor, columns: 20, rows: 3, colors: .none)

    assertInlineSnapshot(of: colored, as: .lines) {
      """
      ── chars ──
       one
       two
      Nothing running
      ── style ──
      AAAAAAAAAAAAAAAAAAAA
      AAAAAAAAAAAAAAAAAAAA
      BBBBBBB.BBBBBBB
      ── legend ──
      .  default
      A  fg=disabled bg=surface
      B  fg=disabled italic

      """
    }
    assertInlineSnapshot(of: colorless, as: .lines) {
      """
      ── chars ──
      [one               ]
      [two               ]
      Nothing running
      ── style ──
      AAAAAAAAAAAAAAAAAAAA
      AAAAAAAAAAAAAAAAAAAA
      BBBBBBB.BBBBBBB
      ── legend ──
      .  default
      A  dim
      B  dim italic

      """
    }
  }

  @Test
  func `a disabled code draws its reason in italic in the hint's place`() async throws {
    let code = OneTimeCodeField(text: "48", length: 2).hint("Lapses in 0:24").disabled(
      reason: "Too soon")

    let drawn = try await grid(code, columns: 20, rows: 5)

    assertInlineSnapshot(of: drawn, as: .lines) {
      """
      ── chars ──
      ╭─╮╭─╮
      │4││8│
      ╰─╯╰─╯
      Too
      soon
      ── style ──
      AAAAAA
      AAAAAA
      AAAAAA
      BBB
      BBBB
      ── legend ──
      .  default
      A  fg=disabled
      B  fg=disabled italic

      """
    }
  }

  @Test
  func `a sample that takes no focus draws as if it had it`() async throws {
    let focused = try await grid(Input(text: "booking-api"), isFocused: true)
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
    let decorated = Input(text: "booking-api").decor([
      EditorDecor(from: 0, to: 3, .strong)
    ])

    let plain = try await grid(Input(text: "booking-api").disabled())
    let disabled = try await grid(decorated.disabled())
    let enabled = try await grid(decorated)

    #expect(disabled == plain)
    #expect(enabled.contains("bold"))
  }

  @Test
  func `a read-only input draws no clear mark and lights no half of its stepper`()
    async throws
  {
    let input = Input(text: "4").stepper().clearable().onAction { _ in }
    let editable = try await grid(input, isFocused: true)
    let rest = try await grid(input.readOnly(), isFocused: true)

    #expect(editable.contains("⊗"))
    #expect(!rest.contains("⊗"))
    #expect(rest.contains("˄"))
    for column in [34, 38] {
      let hovered = try await grid(
        input.readOnly(), isFocused: true, pointerAt: column
      )
      #expect(hovered == rest, "column \(column)")
    }
  }

  @Test
  func `the mark under the pointer is underlined, and nothing else is`() async throws {
    let input = Input(text: "4").stepper().clearable().onAction { _ in }
    let rest = try await grid(input, isFocused: true)
    let overText = try await grid(input, isFocused: true, pointerAt: 1)
    let overClear = try await grid(input, isFocused: true, pointerAt: 30)
    let overUp = try await grid(input, isFocused: true, pointerAt: 34)
    let disabled = try await grid(input.disabled(), isFocused: true, pointerAt: 34)

    #expect(!rest.contains("underline"))
    #expect(overText == rest)
    #expect(!disabled.contains("underline"))
    assertInlineSnapshot(of: overClear, as: .lines) {
      """
      ── chars ──
      ▌4                            ⊗ │ ˄ │ ˅▐
      ── style ──
      ABCCCCCCCCCCCCCCCCCCCCCCCCCCCDECFBBBFBBA
      ── legend ──
      .  default
      A  fg=focus bg=surface bold
      B  fg=primary bg=surface
      C  bg=surface
      D  fg=secondary bg=surface
      E  fg=secondary bg=surface underline
      F  fg=border bg=surface

      """
    }
    assertInlineSnapshot(of: overUp, as: .lines) {
      """
      ── chars ──
      ▌4                            ⊗ │ ˄ │ ˅▐
      ── style ──
      ABCCCCCCCCCCCCCCCCCCCCCCCCCCCDDCEBFBEBBA
      ── legend ──
      .  default
      A  fg=focus bg=surface bold
      B  fg=primary bg=surface
      C  bg=surface
      D  fg=secondary bg=surface
      E  fg=border bg=surface
      F  fg=primary bg=surface underline

      """
    }
  }

  @Test
  func `a text hidden whole shows the placeholder and the clear mark`() async throws {
    let hidden = try await grid(
      Input(text: "!").placeholder("Ask").clearable().decor([
        EditorDecor(from: 0, to: 1, .hide)
      ])
    )

    #expect(hidden.contains("\n Ask                                  ⊗\n"), "\(hidden)")
  }
}
