import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// One field of a wireframe that stacks several, drawn on a screen of its own, since a
/// screen has one focused view and a page draws several.
private struct Drawn {
  var isFocused = false
  var isInvalid = false
  let editor: Editor

  @MainActor var view: some View {
    editor.environment(\.isFieldInvalid, isInvalid)
  }

  init(_ editor: Editor, isFocused: Bool = false, isInvalid: Bool = false) {
    self.editor = editor
    self.isFocused = isFocused
    self.isInvalid = isInvalid
  }
}

/// A screen holding `content`, and a field under it that takes the focus when `content`
/// is not to have it.
@MainActor
private final class PageApp<Content: View>: @MainActor Application {
  private let content: Content
  private let isFocused: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      content
      if !isFocused {
        Input(text: "elsewhere")
      }
    }
  }

  init(_ content: Content, isFocused: Bool) {
    self.content = content
    self.isFocused = isFocused
  }

  func apply(_ event: InputEvent) {}
}

/// The first `rows` rows of a screen holding `content`, with the terminal's cursor drawn
/// in reverse where it stands, as a page's grids draw it.
@MainActor
private func screen<Content: View>(
  of content: Content, columns: Int, rows: Int, isFocused: Bool, profile: TerminalProfile
) async throws -> ScreenGrid {
  var screen = try await fenceScreen(
    of: { PageApp(content, isFocused: isFocused) }, columns: columns, rows: rows,
    isFocused: isFocused, profile: profile)
  if isFocused {
    screen.drawCursor()
  }
  return screen
}

private func end(_ text: String) -> Int {
  text.utf16.count
}

/// The wireframes of the page of `Editor`: each editor is the kind drawn as the page shows
/// it.
@MainActor
@Suite
struct `Editor in the wireframes of its page` {
  private static let sentence =
    "Page the on-call only when a deploy to production fails twice."

  private static let looks: [Drawn] = [
    Drawn(Editor(text: sentence)),
    Drawn(Editor().placeholder("What should the on-call know?")),
    Drawn(Editor(text: sentence).cursor(end(sentence)), isFocused: true),
    Drawn(Editor(text: "Page"), isInvalid: true),
    Drawn(Editor(text: "Page").cursor(4), isFocused: true, isInvalid: true),
    Drawn(Editor(text: sentence).disabled()),
    Drawn(Editor(text: sentence).readOnly()),
  ]

  private static let longDraft = [
    "Plan for the greeting:", "1. Add a welcome function to src/greet.py",
    "2. Keep greet as an alias for one release", "3. Rename the tests to match",
    "4. Update the README example", "5. Run the suite with coverage",
    "6. Check the docs build", "7. Bump the version", "8. Write the changelog entry",
  ].joined(separator: "\n")

  private static let longPath =
    "Open /Users/example/projects/greeting-service/packages/core/src/templates/"
    + "localized/ja/welcome-message-template-with-a-very-long-name.json"

  /// Every look of the page's section `editor`, with the composer under them.
  private static var everyLook: some View {
    VStack(spacing: .md) {
      Editor(text: "Post the changelog after @review")
        .cursor(32)
        .anchor(25)
        .suggestedText(" and tag it")
        .decor([EditorDecor(from: 25, to: 32, .accent)])
        .prompt([tokenSpan("> ", .muted)])
        .lineLimit(6)
      Editor()
        .placeholder("Write a reply, Enter to send")
        .buttons([
          EditorButton("attach", icon: .plus).help("Attach file"),
          EditorButton("send", text: "Send", role: .primary).keyboardShortcut("enter"),
        ])
        .onSubmit {}
        .editorStyle(.field)
      Editor(text: "local total = 42\nprint(total)\n")
        .language("lua")
        .highlight(false)
        .cursor(6)
        .decor([EditorDecor(from: 6, to: 11, .accent, effect: .pulse)])
        .gutter(["1 | ", "2 | ", "3 | "])
        .virtualText(["  : integer", "", ""])
        .wrap(false)
        .lineLimit(2)
        .topline(1)
        .followCursor(false)
      Editor(text: "Ship the notes to the teamm.")
        .language("markdown")
        .highlight(true)
        .decor([EditorDecor(from: 22, to: 27, .typo)])
      Editor(text: "pnpm test")
        .prompt([tokenSpan("$ ", .muted)])
        .cursor(9)
        .typeahead()
      Editor(text: "git status").mode("INSERT").cursor(3).editorStyle(.well)
      Editor(text: "git status").mode("NORMAL").cursor(0)
      Editor(text: "Two files changed, one test added.").readOnly()
      Editor(text: "Old draft").hidden()
      Editor(text: "Summarize the failing test")
        .cursor(26)
        .prompt([tokenSpan("> ", .muted)])
        .buttons([
          EditorButton("attach", icon: .plus).help("Attach file"),
          EditorButton("copy", icon: .copy, style: .plain).help("Copy draft"),
          EditorButton("stop", icon: .xmark, role: .destructive).help("Stop")
            .disabled(reason: "Nothing running"),
          EditorButton("run", text: "Run", role: .primary).busy(),
          EditorButton("send", text: "Send", role: .primary).keyboardShortcut("enter"),
        ])
        .onSubmit {}
        .editorStyle(.field)
    }
  }

  /// Holds `fields`, each `heights` rows tall with one row between, to `wireframe`.
  private func pin(
    _ wireframe: Wireframe, profile: TerminalProfile = listProbe, heights: [Int],
    _ fields: [Drawn]
  ) async throws {
    var top = 0
    for (index, field) in fields.enumerated() {
      let height = heights[index]
      try await pin(
        wireframe.slice(top..<top + height), field.view, isFocused: field.isFocused,
        profile: profile)
      top += height + 1
    }
    #expect(
      top - 1 == wireframe.rowCount,
      "\(wireframe.reference) has \(wireframe.rowCount) rows")
  }

  private func pin(
    _ wireframe: Wireframe, _ content: some View, isFocused: Bool = true,
    profile: TerminalProfile = listProbe
  ) async throws {
    let screen = try await screen(
      of: content, columns: wireframe.columns, rows: wireframe.rowCount,
      isFocused: isFocused, profile: profile)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(
      difference == nil,
      "\(wireframe.reference): \(difference.map { "\($0)" } ?? "")\n\(screen.textRows)")
  }

  @Test
  func `the anatomy`() async throws {
    let text =
      "Rename greet to welcome.\nKeep the old name as an alias.\nUpdate the tests.\nShip it."
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "anatomy"),
      Editor(text: text)
        .cursor(end("Rename greet to welcome.\nKeep the old name as an alias"))
        .gutter(["1 ", "2 ", "3 ", "4 "])
        .lineLimit(3)
        .mode("INSERT")
        .buttons([
          EditorButton("send", text: "Send", role: .primary).keyboardShortcut("enter")
        ])
        .onSubmit {})
  }

  @Test
  func `every look in one column`() async throws {
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "default-80"), Self.everyLook)
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "default-40"), Self.everyLook)
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "default-ascii-40"), Self.everyLook,
      profile: listProbeASCII)
  }

  @Test
  func `typing`() async throws {
    let written = Editor(text: "Post the changelog").cursor(18)
    try await pin(Wireframe.fence("docs/design/kinds/editor.md", "typing-80"), written)
    try await pin(Wireframe.fence("docs/design/kinds/editor.md", "typing-40"), written)
    let suggested = Editor(text: "Post the changelog after @review").cursor(32)
      .suggestedText(
        " and tag it")
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "typing-step-1-80"), suggested)
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "typing-step-1-40"), suggested)
    let taken = Editor(text: "Post the changelog after @review.").cursor(33)
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "typing-step-2-80"), taken)
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "typing-step-2-40"), taken)
  }

  /// The composer of the previews, holding `text` with the caret at its end.
  private func draft(_ text: String) -> Editor {
    Editor(text: text).cursor(end(text)).sendable()
  }

  /// Holds `editor` to the wireframes of a preview, whose last row is the composer's own
  /// bar and not part of the editor.
  private func preview(
    _ wireframes: Wireframe..., editor: Editor, isFocused: Bool = true
  ) async throws {
    for wireframe in wireframes {
      try await pin(
        wireframe.slice(0..<wireframe.rowCount - 1), editor, isFocused: isFocused)
    }
  }

  @Test
  func `the previews of a draft`() async throws {
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-empty-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-empty-40"),
      editor: draft("").placeholder("What are we cooking?"))
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-ghost-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-ghost-40"),
      editor: draft("/git-sync ").suggestedText("[base branch]"))
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-one-line-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-one-line-40"),
      editor: draft("Rename greet to welcome in src/greet.py"))
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-few-lines-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-few-lines-40"),
      editor: draft(
        "Rename greet to welcome.\nKeep the old name as an alias.\nUpdate the tests."))
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-beyond-max-lines-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-beyond-max-lines-40"),
      editor: draft(Self.longDraft).lineLimit(5))
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-long-unbroken-path-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-long-unbroken-path-40"),
      editor: draft(Self.longPath))
  }

  @Test
  func `the previews of a composer's states`() async throws {
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-readonly-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-readonly-40"),
      editor: draft("Rename greet to welcome").readOnly(), isFocused: false)
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-sendable-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-sendable-40"),
      editor: draft("Rename greet to welcome"))
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-typeahead-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-typeahead-40"),
      editor: draft("git sta").sendable(false).typeahead())
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-mention-decor-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-mention-decor-40"),
      editor: draft("Explain @src/greet.py to me")
        .decor([EditorDecor(from: 8, to: 21, .accent, .strong)]))
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-non-latin-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-non-latin-40"),
      editor: draft("日本語で挨拶する関数を追加して 🚀 cafe\u{301}"))
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-disabled-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-disabled-40"),
      editor: draft("Rename greet to welcome").disabled(), isFocused: false)
  }

  @Test
  func `disabled with a reason`() async throws {
    let locked = Editor(
      text: "Page the on-call only when a deploy to production fails twice."
    )
    .disabled(reason: "Locked while a deploy runs")
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/editor.md", "reason-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "reason-40"),
    ] {
      try await pin(wireframe, locked, isFocused: false)
    }
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "reason-buttons-40"),
      Editor(text: "Roll back api to build 412.").mode("NORMAL")
        .buttons([EditorButton("send", text: "Send", role: .primary)])
        .disabled(reason: "Locked while a deploy runs"),
      isFocused: false)
  }

  @Test
  func `the previews of a shell draft and of vim`() async throws {
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-shell-draft-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-shell-draft-40"),
      editor: draft("!git status --short").language("bash")
        .decor([EditorDecor(from: 0, to: 1, .hide)]))
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-vim-normal-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-vim-normal-40"),
      editor: draft("Rename greet to welcome").mode("NORMAL").cursor(0))
    try await preview(
      Wireframe.fence("docs/design/kinds/editor.md", "preview-vim-visual-80"),
      Wireframe.fence("docs/design/kinds/editor.md", "preview-vim-visual-40"),
      editor: draft("Rename greet to welcome").mode("VISUAL").anchor(7).cursor(12))
  }

  @Test
  func `the looks`() async throws {
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "looks-80"),
      heights: Array(repeating: 1, count: 7), Self.looks)
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "looks-40"),
      heights: [2, 1, 2, 1, 1, 2, 2], Self.looks)
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "looks-no-colour-40"),
      profile: listNoColour, heights: [2, 1, 2, 1, 1, 2, 2], Self.looks)
  }

  @Test
  func `the looks at sixteen columns`() async throws {
    let draft = "Page the on-call when https://ci.example.com/deploy fails."
    try await pin(
      Wireframe.fence("docs/design/kinds/editor.md", "looks-16"), heights: [5, 3],
      [
        Drawn(Editor(text: draft)),
        Drawn(Editor(text: draft).lineLimit(3).cursor(end(draft)), isFocused: true),
      ])
  }
}
