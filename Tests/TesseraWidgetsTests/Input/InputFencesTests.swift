import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// One field of a wireframe that stacks several, drawn on a screen of its own, since a
/// screen has one focused view and a page draws several.
private struct Drawn {
  var isFocused = false
  var isInvalid = false
  var limit: Int?
  let input: Input
  var style: InputStyle

  @MainActor var view: some View {
    input.characterLimit(limit).inputStyle(style)
      .environment(\.isFieldInvalid, isInvalid)
  }

  init(
    _ input: Input, style: InputStyle = .automatic, isFocused: Bool = false,
    isInvalid: Bool = false, limit: Int? = nil
  ) {
    self.input = input
    self.style = style
    self.isFocused = isFocused
    self.isInvalid = isInvalid
    self.limit = limit
  }
}

@MainActor
private final class FieldApp: @MainActor Application {
  private let field: Drawn

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      field.view
      if !field.isFocused {
        Input("elsewhere")
      }
    }
  }

  init(_ field: Drawn) {
    self.field = field
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private final class Shot {
  var screen: ScreenGrid?
}

/// The screen of `field`, which has focus or gives it to a field under it that the screen
/// leaves out, with the terminal's cursor drawn in reverse where it stands, as a
/// page's grids draw it.
@MainActor
private func screen(
  of field: Drawn, columns: Int, rows: Int, profile: TerminalProfile
) async throws -> ScreenGrid {
  var registry = ApplicationRegistry()
  registry.register("field", viewports: [.desktop]) { FieldApp(field) }
  let shot = Shot()
  try await registry.withHeadlessHost(
    "field", at: .custom(TerminalSize(columns: columns, rows: rows + 1)),
    terminal: profile
  ) { host in
    if !field.isFocused {
      try await host.send(.key(Key(code: .tab)), queued: [])
    }
    shot.screen = host.screen
  }
  var screen = try #require(shot.screen)
  screen.rows.removeLast()
  if field.isFocused {
    let cursor = screen.cursor
    let next = cursor.column + 1
    screen.rows[cursor.row][cursor.column].cell.drawCursor()
    if next < columns, screen.rows[cursor.row][next].isContinuation {
      screen.rows[cursor.row][next].cell.drawCursor()
    }
  }
  return screen
}

extension RenderedCell {
  /// Covers the cell with the terminal's cursor, which paints over the cell's own style.
  fileprivate mutating func drawCursor() {
    self = Self(
      character: character, foreground: .default, background: .default, bold: false,
      dim: false, italic: false, reverse: true, strikethrough: false)
  }
}

extension Wireframe {
  /// The rows `range` of the wireframe, as one of their own.
  fileprivate func slice(_ range: Range<Int>) -> Self {
    func rows(of all: [String]) -> [String] {
      range.map { all.indices.contains($0) ? all[$0] : "" }
    }
    var slice = self
    slice.rows = rows(of: self.rows)
    if let styled {
      slice.styled?.rows = rows(of: styled.rows)
    }
    if let monochrome {
      slice.monochrome?.rows = rows(of: monochrome.rows)
    }
    return slice
  }
}

private func span(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  TextSpan(text, tokens: tokens)
}

private let probe = TerminalProfile(colors: .truecolor, theme: .probe)
private let noColour = TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"])
private let ascii = TerminalProfile(
  colors: .truecolor, glyphs: .ascii, theme: .probe)

/// The wireframes of the page of `Input`: each field is the kind drawn as the page shows it.
@MainActor
@Suite
struct `Input in the wireframes of its page` {
  private static let addons: [Drawn] = [
    Drawn(
      Input("alice").placeholder("Search rows").icon(.search)
        .keyboardShortcut("cmd", "f").clear().cursor(5)),
    Drawn(Input("4096").stepper().unit("bytes")),
    Drawn(deploy()),
    Drawn(
      Input("vk-test-7b3d5e").secret().reveal(false)
        .buttons([EditorButton("copy", icon: .copy).help("Copy key")])),
    Drawn(Input("vk-test-7b3d5e").secret().reveal().mono()),
    Drawn(
      Input("Summarize the logs").placeholder("Ask a question…").cursor(18)
        .buttons([
          EditorButton("send", text: "Send", role: .primary).keyboardShortcut("enter")
            .help("Send"),
          EditorButton("clear", icon: .x, style: .plain).help("Clear"),
          EditorButton("stop", text: "Stop", role: .danger).keyboardShortcut("esc")
            .help("Stop run"),
          EditorButton("save", text: "Save").disabled(reason: "Nothing to save"),
          EditorButton("mode=fast", text: "Fast"),
          EditorButton("run", text: "Run", role: .primary).busy(),
          EditorButton("delete", icon: .trash).disabled().help("Delete"),
        ])),
    Drawn(Input().icon(.search).placeholder("Search").keyboardShortcut("esc")),
  ]

  private static let looks: [Drawn] = [
    Drawn(Input("booking-api")),
    Drawn(Input().placeholder("Service name")),
    Drawn(Input("booking-api").cursor(11), isFocused: true),
    Drawn(Input().placeholder("Service name"), isFocused: true),
    Drawn(Input("booking api"), isInvalid: true),
    Drawn(Input("booking api").cursor(7), isFocused: true, isInvalid: true),
    Drawn(Input("booking-api").disabled()),
    Drawn(Input("booking-api").readonly()),
  ]

  private static func deploy() -> Input {
    Input("api.example").mono().icon(.link).prefix("https://").suffix(".com")
      .buttons([EditorButton("open", text: "Open", icon: .open)])
  }

  /// Holds `fields`, each `height` tall with `gap` rows between, to `wireframe`.
  private func pin(
    _ wireframe: Wireframe, profile: TerminalProfile = probe,
    heights: [Int: Int] = [:],
    height: Int = 1, gap: Int = 1, _ fields: [Drawn]
  ) async throws {
    var top = 0
    for (index, field) in fields.enumerated() {
      let height = heights[index] ?? height
      let screen = try await screen(
        of: field, columns: wireframe.columns, rows: height, profile: profile)
      let difference = wireframe.slice(top..<top + height).difference(
        from: screen, column: 0, row: 0, isWholeScreen: true)
      #expect(
        difference == nil,
        "\(wireframe.reference), field \(index): \(difference.map { "\($0)" } ?? "")\n\(screen.textRows)"
      )
      top += height + gap
    }
    #expect(
      top - gap == wireframe.rowCount,
      "\(wireframe.reference) has \(wireframe.rowCount) rows")
  }

  @Test
  func `the anatomy`() async throws {
    try await pin(
      Wireframe.fence("docs/design/kinds/input.md", "anatomy"),
      [Drawn(Self.deploy().clear())])
  }

  @Test
  func `at rest and focused`() async throws {
    let prompt = [span("/", .muted)]
    let fields = [
      Drawn(Input().placeholder("Filter").prompt(prompt)),
      Drawn(Input("deploy logs").prompt(prompt).cursor(6).anchor(0), isFocused: true),
    ]
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/input.md", "default-80"),
      Wireframe.fence("docs/design/kinds/input.md", "default-40"),
    ] {
      try await pin(wireframe, fields)
    }
  }

  @Test
  func `the addons`() async throws {
    try await pin(Wireframe.fence("docs/design/kinds/input.md", "addons-80"), Self.addons)
    try await pin(
      Wireframe.fence("docs/design/kinds/input.md", "addons-40"), heights: [5: 3],
      Self.addons)
    try await pin(
      Wireframe.fence("docs/design/kinds/input.md", "addons-ascii-40"), profile: ascii,
      heights: [5: 3], Self.addons)
  }

  @Test
  func `typing`() async throws {
    let field = { (text: String) in
      Drawn(
        Input(text).icon(.search).clear().placeholder("Search rows")
          .cursor(text.utf16.count), isFocused: true)
    }
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/input.md", "typing-80"),
      Wireframe.fence("docs/design/kinds/input.md", "typing-40"),
    ] {
      try await pin(wireframe, [field("al")])
    }
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/input.md", "typing-step-1-80"),
      Wireframe.fence("docs/design/kinds/input.md", "typing-step-1-40"),
    ] {
      try await pin(wireframe, [field("alice")])
    }
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/input.md", "typing-step-2-80"),
      Wireframe.fence("docs/design/kinds/input.md", "typing-step-2-40"),
    ] {
      try await pin(wireframe, [field("")])
    }
  }

  @Test
  func `the preview`() async throws {
    let fields = [
      Drawn(
        Input("worker logs").cursor(6).anchor(0).placeholder("Filter")
          .prompt([span("/", .muted)])),
      Drawn(Input("alice").icon(.search).clear().placeholder("Search rows")),
      Drawn(
        Input().icon(.search).keyboardShortcut("cmd", "f").placeholder("Search rows")),
      Drawn(Input("4096").stepper().unit("bytes")),
      Drawn(Input("vk-test-7b3d5e").secret()),
      Drawn(
        Input("api.example").mono().prefix("https://").suffix(".com")
          .buttons([EditorButton("open", text: "Open", icon: .open)])),
      Drawn(
        Input("Summarize the logs")
          .buttons([
            EditorButton("send", text: "Send", role: .primary)
              .keyboardShortcut("enter"),
            EditorButton("stop", text: "Stop", role: .danger),
          ])),
    ]
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/input.md", "preview-80"),
      Wireframe.fence("docs/design/kinds/input.md", "preview-40"),
    ] {
      try await pin(wireframe, fields)
    }
  }

  @Test
  func `the looks`() async throws {
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/input.md", "looks-80"),
      Wireframe.fence("docs/design/kinds/input.md", "looks-40"),
      Wireframe.fence("docs/design/kinds/input.md", "looks-12"),
    ] {
      try await pin(wireframe, Self.looks)
    }
    try await pin(
      Wireframe.fence("docs/design/kinds/input.md", "looks-no-colour-40"),
      profile: noColour,
      Self.looks)
    try await pin(
      Wireframe.fence("docs/design/kinds/input.md", "looks-ascii-40"), profile: ascii,
      Self.looks)
  }

  @Test
  func `disabled with a reason`() async throws {
    let locked = Input("booking-api").disabled(reason: "Locked while a deploy runs")
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/input.md", "reason-80"),
      Wireframe.fence("docs/design/kinds/input.md", "reason-40"),
      Wireframe.fence("docs/design/kinds/input.md", "reason-16"),
    ] {
      try await pin(wireframe, height: wireframe.rowCount, [Drawn(locked)])
    }
  }

  @Test
  func `a long value`() async throws {
    let url =
      "https://ci.example.com/hooks/deploy/vale-api/production?retry=3&notify=oncall-primary"
    let fields = [
      Drawn(Input(url)),
      Drawn(Input(url).cursor(url.utf16.count), isFocused: true),
      Drawn(Input(url).cursor(12), isFocused: true),
    ]
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/input.md", "long-80"),
      Wireframe.fence("docs/design/kinds/input.md", "long-40"),
      Wireframe.fence("docs/design/kinds/input.md", "long-12"),
    ] {
      try await pin(wireframe, fields)
    }
  }

  @Test
  func `wide characters`() async throws {
    let name = "東京リージョンの本番環境で使うサーバー名 🚀 café"
    let fields = [
      Drawn(Input(name)),
      Drawn(Input(name).cursor(name.utf16.count), isFocused: true),
      Drawn(Input(name).cursor(2), isFocused: true),
    ]
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/input.md", "wide-80"),
      Wireframe.fence("docs/design/kinds/input.md", "wide-40"),
    ] {
      try await pin(wireframe, fields)
    }
  }

  @Test
  func `a secret`() async throws {
    let key = "vk-test-7b3d5e"
    let fields = [
      Drawn(Input().secret().placeholder("Required")),
      Drawn(Input(key).secret().cursor(14), isFocused: true),
      Drawn(Input(key).secret().reveal().cursor(14), isFocused: true),
      Drawn(Input(key).secret().disabled()),
    ]
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/input.md", "secret-80"),
      Wireframe.fence("docs/design/kinds/input.md", "secret-40"),
      Wireframe.fence("docs/design/kinds/input.md", "secret-12"),
    ] {
      try await pin(wireframe, fields)
    }
  }

  @Test
  func `the character counter`() async throws {
    let field = { (text: String, isFocused: Bool) in
      Drawn(Input(text).cursor(text.utf16.count), isFocused: isFocused, limit: 24)
    }
    let fields = [
      field("Rotate keys", true),
      field("Rotate the signing keys!", false),
      field("Rotate the signing keys now", false),
    ]
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/input.md", "counter-80"),
      Wireframe.fence("docs/design/kinds/input.md", "counter-40"),
    ] {
      try await pin(wireframe, fields)
    }
  }

  @Test
  func `the ring`() async throws {
    let fields = [
      Drawn(
        Input().icon(.search).placeholder("Search rows").keyboardShortcut("cmd", "f"),
        style: .field),
      Drawn(
        Input("alice").icon(.search).clear().cursor(5), style: .field, isFocused: true),
      Drawn(Input("alice!"), style: .field, isInvalid: true),
    ]
    for wireframe in try [
      Wireframe.fence("docs/design/kinds/input.md", "ring-80"),
      Wireframe.fence("docs/design/kinds/input.md", "ring-40"),
    ] {
      try await pin(wireframe, height: 3, gap: 0, fields)
    }
  }
}
