@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

// MARK: - The page behind

/// A line of the settings form: what stands to the left of its field, or the header.
private struct Words: LeafView {
  static var header: Self {
    var words = Self("")
    words.runs = [
      (0, "Settings", .primary, true), (10, "acme-api", .secondary, false),
    ]
    words.columns = 18
    return words
  }

  var runs: [(column: Int, text: String, role: StyleRole?, bold: Bool)]
  var columns: Int

  init(_ label: String) {
    // The label ends in column 11, and the field starts in column 14.
    runs = [(max(0, 12 - label.count), label, nil, false)]
    columns = 14
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: columns, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    for run in runs {
      var style = environment.defaultStyle
      if let role = run.role {
        style = style.merging(environment.styleRoles[role])
      }
      if run.bold {
        style = style.merging(Style(attributes: .bold))
      }
      region.write(
        run.text, at: TerminalPosition(column: run.column, row: 0), style: style)
    }
  }
}

/// A field of the settings form at rest, as `Input` and `Select` draw one.
private struct Field: LeafView {
  var value: String
  var isSelect = false

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 1_000, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let columns = region.bounds.size.columns
    let roles = environment.styleRoles
    let hasSurface = roles[.surface].background != .default
    var style = environment.defaultStyle.merging(roles[.primary])
    if hasSurface {
      style = style.merging(roles[.surface])
    }
    region.fill(
      Cell(content: .blank, style: style),
      in: Rect(column: 0, row: 0, columns: columns, rows: 1))
    if !hasSurface {
      region.write("│", at: TerminalPosition(column: 0, row: 0), style: style)
      region.write("│", at: TerminalPosition(column: columns - 1, row: 0), style: style)
    }
    region.write(value, at: TerminalPosition(column: 1, row: 0), style: style)
    if isSelect {
      var marker = environment.defaultStyle.merging(roles[.secondary])
      if hasSurface {
        marker = marker.merging(roles[.surface])
      }
      region.write(
        environment.charset == .ascii ? "v" : "▾",
        at: TerminalPosition(column: columns - 2, row: 0), style: marker)
    }
  }
}

/// The dock of the anchor states: a rule over a command being typed, which holds focus and
/// so the terminal's cursor.
private struct Prompt: LeafView, DescribedView {
  var viewDescription: ViewDescription { ViewDescription(role: "prompt") }

  var isFocusable: Bool { true }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 1_000, rows: 2)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    region.write(
      String(repeating: "─", count: region.bounds.size.columns),
      at: TerminalPosition(column: 0, row: 0),
      style: environment.defaultStyle.merging(roles[.border]))
    region.write(
      ">", at: TerminalPosition(column: 0, row: 1),
      style: environment.defaultStyle.merging(roles[.accent]))
    region.write(
      "/re", at: TerminalPosition(column: 2, row: 1), style: environment.defaultStyle)
    region.requestCursor(at: TerminalPosition(column: 5, row: 1))
  }
}

private let fields: [(label: String, value: String, isSelect: Bool)] = [
  ("Name", "acme-api", false),
  ("Region", "eu-west-1", true),
  ("Owner", "platform", false),
  ("Timeout", "30 s", false),
  ("Notify", "#deploys", true),
  ("Log level", "info", true),
]

/// The settings form every state of the page lies over, `rows` tall, with `layer` open
/// over it, and an editor docked on its last rows when `isDocked`.
private struct Settings<Layer: View>: View {
  var rows: Int
  var isDocked: Bool
  var saveKey: String
  var layer: Layer

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Words.header
      ForEach(Array(fields.prefix((rows - 3) / 2)), id: \.label) { field in
        Words("")
        HStack(spacing: 0) {
          Words(field.label)
          Field(value: field.value, isSelect: field.isSelect)
            .overlayAnchor(field.label)
        }
      }
      layer
      if isDocked {
        Spacer(minLength: 0)
        Prompt().overlayAnchor("draft").dock()
      } else {
        Words("")
        Row(spacing: .md) {
          Button("Save").variant(.primary).keyboardShortcut(saveKey)
          Button("Discard").variant(.quiet)
        }
      }
    }
  }
}

// MARK: - The layers

private func span(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  TextSpan(text, tokens: tokens)
}

private func close() -> some View {
  Button(icon: .x).variant(.quiet).controlSize(.sm).help("Close")
}

private func answers(_ answer: String) -> some View {
  Row(spacing: .sm) {
    Button("Cancel").variant(.quiet).keyboardShortcut("esc")
    Button(answer).variant(.danger).keyboardShortcut("enter")
  }
  .justify(.end)
}

private func removal<End: View>(
  inPlace: Bool = false, @ViewBuilder end: () -> End
) -> some View {
  Overlay(
    span("Remove 3 notes?", .strong), icon: .trash, meta: "in acme-api", size: .sm
  ) {
    TesseraWidgets.Text(span("This can't be undone.", .muted))
  } end: {
    end()
  } foot: {
    answers("Delete")
  }
  .modal()
  .inPlace(inPlace)
}

private func sized(_ size: OverlaySize, _ head: String, _ body: String) -> some View {
  Overlay(head, size: size) {
    Text(body)
  }
}

private func completions() -> some View {
  Overlay(anchor: .caret("draft")) {
    List(selection: "review") {
      Item("/review").detail("check the working tree").id("review")
      Item("/revert").detail("discard the last change").id("revert")
      Item("/rename").detail("retitle the session").id("rename")
    }
  }
}

private func apply(_ variant: ButtonVariant) -> some View {
  Row(spacing: .sm) {
    Button("Cancel").variant(.quiet).keyboardShortcut("esc")
    Button("Apply").variant(variant).keyboardShortcut("enter")
  }
  .justify(.end)
}

private func inspector() -> some View {
  Overlay("Inspector", side: .right, size: .lg) {
    TesseraWidgets.Text(span("service", .muted), span("   api-gateway"))
    TesseraWidgets.Text(span("replicas", .muted), span("  3"))
  } end: {
    close()
  } foot: {
    apply(.primary)
  }
  .modal()
}

private func services() -> some View {
  Overlay("Services", icon: .list, side: .left, variant: .edge, size: .sm) {
    TesseraWidgets.Text(span("api-gateway", .strong), span("  4", .muted))
    TesseraWidgets.Text(span("billing      2"))
  } end: {
    close()
  }
}

private func logs() -> some View {
  Overlay(
    "Logs", meta: "api-gateway", side: .bottom, size: .fraction(0.55)
  ) {
    TesseraWidgets.Text(span("GET /health  ", .muted), span("200", .success))
    TesseraWidgets.Text(span("GET /search  ", .muted), span("503", .error))
  } end: {
    close()
  }
}

private func floating(_ body: String) -> some View {
  Overlay("Inset sheet", side: .right, variant: .inset, size: .fraction(0.4)) {
    Text(body)
  } foot: {
    Row(spacing: .sm) {
      Button("Apply").variant(.primary)
    }
    .justify(.end)
  }
}

private func restart() -> some View {
  Overlay("Restart acme-api?", icon: .repeat, side: .bottom, variant: .inset) {
    Text("Running requests end.")
  } foot: {
    answers("Restart")
  }
  .modal()
}

private func replicas() -> some View {
  Overlay("Inspector", side: .right, size: .md) {
    ForEach(Array(1...40), id: \.self) { replica in
      Text("replica \(replica): healthy")
    }
  } foot: {
    Row(spacing: .sm) {
      Button("Apply")
    }
    .justify(.end)
  }
}

private func edit() -> some View {
  Overlay("Edit service") {
    Text("        Name   api-gateway")
    Text(" ")
    Text(" ")
    Text("      Region   eu-west-1")
    Text(" ")
    Text(" ")
    Text(" ")
    Text(" ")
    Overlay("Discard changes?", size: .sm) {
      Text("2 fields changed.")
    } foot: {
      Row(spacing: .sm) {
        Button("Keep").variant(.quiet).keyboardShortcut("esc")
        Button("Discard").variant(.danger).keyboardShortcut("enter")
      }
      .justify(.end)
    }
    .modal()
  } end: {
    close()
  } foot: {
    apply(.primary)
  }
  .modal()
}

// MARK: - Shooting

extension ScreenGrid {
  /// Drops what a space shows nothing of: a layer that dims the page restyles the spaces
  /// written on it too, and the page's grids mark them as unstyled.
  fileprivate mutating func clearBlankStyles() {
    for row in rows.indices {
      for column in rows[row].indices {
        let cell = rows[row][column].cell
        if cell.character == " ", cell.background == .default, !cell.reverse {
          rows[row][column].cell = RenderedCell(
            character: " ", foreground: .default, background: .default, bold: false,
            dim: false, italic: false, reverse: false, strikethrough: false)
        }
      }
    }
  }
}

@MainActor
private final class FenceApp<Content: View>: @MainActor Application {
  private let content: Content

  var body: some View { content }

  init(_ content: Content) {
    self.content = content
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private final class Shot {
  var screen: ScreenGrid?
}

private let probe = TerminalProfile(colors: .truecolor, theme: .probe)
private let noColour = TerminalProfile(
  colors: .none, environment: ["NO_COLOR": "1"])
private let ascii = TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)

/// Holds `content`, drawn at the size of `fence` after `keys`, to it. Where the fence draws
/// `▏` for the terminal's own cursor, the cursor has to stand there.
@MainActor
private func pin<Content: View>(
  _ fence: Wireframe, profile: TerminalProfile = probe, keys: [Key] = [],
  _ content: Content
) async throws {
  var wireframe = fence
  var caret: TerminalPosition?
  for (row, text) in wireframe.rows.enumerated() {
    var columns = Wireframe.columnTexts(of: text)
    guard let column = columns.firstIndex(of: "▏") else {
      continue
    }
    caret = TerminalPosition(column: column, row: row)
    columns[column] = " "
    wireframe.rows[row] = columns.joined()
    if var styled = wireframe.styled {
      var letters = Array(styled.rows[row])
      letters[column] = "."
      styled.rows[row] = String(letters)
      wireframe.styled = styled
    }
  }
  var registry = ApplicationRegistry()
  registry.register("page", viewports: [.desktop]) { FenceApp(content) }
  let shot = Shot()
  try await registry.withHeadlessHost(
    "page",
    at: .custom(TerminalSize(columns: wireframe.columns, rows: wireframe.rowCount)),
    terminal: profile
  ) { host in
    for key in keys {
      try await host.send(.key(key), queued: [])
    }
    shot.screen = host.screen
  }
  var screen = try #require(shot.screen)
  screen.clearBlankStyles()
  let difference = wireframe.difference(
    from: screen, column: 0, row: 0, isWholeScreen: true)
  #expect(
    difference == nil,
    "\(wireframe.reference): \(difference.map { "\($0)" } ?? "")\n\(screen.textRows.joined(separator: "\n"))"
  )
  if let caret {
    #expect(screen.cursor == caret, "\(wireframe.reference)")
  }
}

/// ``pin(_:profile:keys:_:)`` of `layer` over the settings form.
@MainActor
private func over<Layer: View>(
  _ fence: Wireframe, rows: Int = 15, isDocked: Bool = false,
  profile: TerminalProfile = probe, keys: [Key] = [], _ layer: Layer
) async throws {
  try await pin(
    fence, profile: profile, keys: keys,
    Settings(
      rows: rows, isDocked: isDocked,
      saveKey: profile == ascii ? "ctrl-s" : "⌃s", layer: layer))
}

/// The wireframes of the page of `Overlay`: each state is the kind open over the settings
/// form the page draws.
@MainActor
@Suite
struct `Overlay in the wireframes of its page` {
  @Test
  func `a centered dialog`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "center-80"),
      removal { close() })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "center-40"),
      removal { close() })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "center-34"),
      removal { close() })
  }

  @Test
  func `each size`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "size-small-80"),
      rows: 11, sized(.sm, "Small", "320 px wide"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "size-medium-80"),
      rows: 11, sized(.md, "Medium", "480 px wide"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "size-large-80"),
      rows: 11, sized(.lg, "Large", "600 px wide"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "size-full-80"),
      rows: 11, sized(.full, "Full", "a panel covering the layer"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "size-medium-40"),
      rows: 11, sized(.md, "Medium", "480 px wide"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "size-full-40"),
      rows: 11, sized(.full, "Full", "a panel covering the layer"))
  }

  @Test
  func `the top and bottom of the screen`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-top-80"),
      isDocked: true,
      Overlay("Top", anchor: .top, size: .sm) { Text("24 px from the top") })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-bottom-80"),
      isDocked: true,
      Overlay("Bottom", anchor: .bottom) { Text("12 px from the bottom") })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-top-40"),
      isDocked: true,
      Overlay("Top", anchor: .top, size: .sm) { Text("24 px from the top") })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-bottom-40"),
      isDocked: true,
      Overlay("Bottom", anchor: .bottom) { Text("12 px from the bottom") })
  }

  @Test
  func `beside a node and at a caret`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-above-80"),
      isDocked: true,
      Overlay(anchor: .node("Timeout", side: .above), size: .sm) {
        Text("above the target")
      })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-below-80"),
      isDocked: true,
      Overlay("Below", anchor: .node("Timeout", side: .below)) {
        Text("below the target")
      })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-caret-80"),
      isDocked: true, completions())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-above-40"),
      isDocked: true,
      Overlay(anchor: .node("Timeout", side: .above), size: .sm) {
        Text("above the target")
      })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-below-40"),
      isDocked: true,
      Overlay("Below", anchor: .node("Timeout", side: .below)) {
        Text("below the target")
      })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "anchor-caret-40"),
      isDocked: true, completions())
  }

  @Test
  func `a sheet on each side`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-right-80"),
      inspector())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-left-80"),
      services())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-bottom-80"),
      logs())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-right-40"),
      inspector())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-left-40"),
      services())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-bottom-40"),
      logs())
  }

  @Test
  func `an inset sheet and drawer`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-inset-80"),
      floating("floats 8 px off the edges"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-inset-40"),
      floating("floats off the edges"))
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-drawer-80"),
      restart())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "sheet-drawer-40"),
      restart())
  }

  @Test
  func `a body that scrolls`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "preview-sheet-80"),
      replicas())
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "preview-sheet-40"),
      keys: [Key(code: .end)], replicas())
  }

  @Test
  func `drawn in place`() async throws {
    try await pin(
      Wireframe.fence("docs/design/kinds/overlay.md", "preview-in-place-40"),
      removal(inPlace: true) { close() })
  }

  @Test
  func `a layer over a layer`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "nested-80"),
      edit())
  }

  // `Button(icon: .x)` has no ASCII form of its own, so the close button is written here.
  @Test
  func `ASCII glyphs`() async throws {
    let button = Button("x").variant(.quiet).controlSize(.sm)
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "ascii-80"),
      profile: ascii, removal { button })
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "ascii-40"),
      profile: ascii, removal { button })
  }

  @Test
  func `no color`() async throws {
    try await over(
      Wireframe.fence("docs/design/kinds/overlay.md", "mono-80"),
      profile: noColour, removal { close() })
  }
}
