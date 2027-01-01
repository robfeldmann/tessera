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
  private let editor: Editor
  private let looks: KindLooks

  var body: some View {
    editor.inert().environment(\.kindLooks, looks)
  }

  init(_ editor: Editor, _ looks: KindLooks) {
    self.editor = editor
    self.looks = looks
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite
struct `Editor alternative looks` {
  private var composer: Editor {
    Editor(text: "Summarize the failing test")
      .buttons([
        EditorButton("attach", icon: .plus),
        EditorButton("send", text: "Send", role: .primary).keyboardShortcut("enter"),
      ])
      .onSubmit {}
  }

  private func grid(
    _ editor: Editor, rows: Int, colors: TerminalColors = .truecolor,
    _ change: (inout KindLooks) -> Void
  ) async throws -> String {
    var looks = KindLooks()
    change(&looks)
    let make: @MainActor () -> LookApp = { [looks] in LookApp(editor, looks) }
    var grid = ""
    try await HeadlessHost<LookApp>.run(
      name: "look", viewport: .custom(TerminalSize(columns: 40, rows: rows)),
      profile: colors == .none
        ? TerminalProfile(colors: .none)
        : TerminalProfile(colors: colors, theme: .probe),
      make: make
    ) { host in
      grid = try host.screen.styledGridText()
    }
    return grid
  }

  @Test
  func `the alternative button place draws the buttons in the well's last row`()
    async throws
  {
    let inside = try await grid(composer, rows: 3) { $0.editorButtonPlace = .inside }

    assertInlineSnapshot(of: inside, as: .lines) {
      """
      ── chars ──
       Summarize the failing test
                                ▐+▌ ▐Send  ⏎▌
      ── style ──
      ABBBBBBBBBBBBBBBBBBBBBBBBBBAAAAAAAAAAAAA
      AAAAAAAAAAAAAAAAAAAAAAAAAACDCAEFFFFGGGEA
      ── legend ──
      .  default
      A  bg=surface
      B  fg=primary bg=surface
      C  fg=surface
      D  fg=accent bg=surface
      E  fg=accent
      F  fg=contrast bg=accent bold
      G  fg=contrast bg=accent

      """
    }
  }

  @Test
  func `the alternative mode place puts the mode at the end of the last row`()
    async throws
  {
    let editor = Editor(text: "git status").mode("NORMAL")
    let lastRow = try await grid(editor, rows: 2) { $0.editorMode = .lastRow }

    assertInlineSnapshot(of: lastRow, as: .lines) {
      """
      ── chars ──
       git status                     NORMAL
      ── style ──
      ABBBBBBBBBBAAAAAAAAAAAAAAAAAAAAACCCCCCAA
      ── legend ──
      .  default
      A  bg=surface
      B  fg=primary bg=surface
      C  fg=accent bg=surface

      """
    }
  }

  @Test
  func `an editor with no mode or button draws alike in both places`() async throws {
    let drawn = try await grid(Editor(text: "git status"), rows: 2) { _ in }
    let other = try await grid(Editor(text: "git status"), rows: 2) {
      $0.editorButtonPlace = .inside
      $0.editorMode = .lastRow
    }

    #expect(other == drawn)
  }
  @Test
  func `the mode at the end of the last row stands over text that reaches it`()
    async throws
  {
    let editor = Editor(text: "abcdefghij klmnopqrst uvwxyz 0123456").mode("NORMAL")

    let lastRow = try await grid(editor, rows: 1) { $0.editorMode = .lastRow }

    #expect(lastRow.contains("uvwxyz 01NORMAL"))
  }
}
