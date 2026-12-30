import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A terminal that tells every role apart.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

private struct Field: DescribedView {
  let label: String
  let isFocusable = true

  var viewDescription: ViewDescription {
    ViewDescription(role: "field", label: label)
  }

  var body: some View {
    Text(label)
  }
}

/// What a pane of a test holds.
@MainActor
private indirect enum Nest {
  /// A view that has focus from the start.
  case field(String)
  /// Its content one cell from each edge of the pane.
  case padded(Self)
  /// A split of two or three panes, each with the cells of `cells` along `axis`.
  case split(String, Axis, [Int], [Self])
  case text(String)
}

/// A program that shows one ``Nest``, whose splits keep the sizes their dividers ask for.
@MainActor
private final class Program: @MainActor Application {
  let nest: Nest
  /// The panes of each split, by its name.
  var panes: [String: [SplitViewPane]] = [:]
  let isEnabled: Bool

  var body: some View {
    view(of: nest).environment(\.isEnabled, isEnabled)
  }

  init(_ nest: Nest, isEnabled: Bool = true) {
    self.nest = nest
    self.isEnabled = isEnabled
    adopt(nest)
  }

  /// Letters act from the program's side: c collapses the inner split's second pane.
  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("c") {
      panes["inner"]?[1].isCollapsed = true
    }
  }

  private func adopt(_ nest: Nest) {
    switch nest {
    case .text, .field: break
    case .padded(let content): adopt(content)
    case .split(let name, _, let cells, let contents):
      panes[name] = cells.enumerated().map { index, cells in
        SplitViewPane(
          id: "\(name)\(index)", sizing: .init(minimum: .cells(0), ideal: cells))
      }
      contents.forEach(adopt)
    }
  }

  private func view(of nest: Nest) -> AnyView {
    switch nest {
    case .text(let text):
      return AnyView(Text(text))
    case .field(let label):
      return AnyView(Field(label: label).prefersDefaultFocus())
    case .padded(let content):
      return AnyView(view(of: content).padding(1))
    case .split(let name, let axis, _, let contents):
      let binding = Binding(
        get: { self.panes[name] ?? [] }, set: { self.panes[name] = $0 })
      if contents.count == 3 {
        return AnyView(
          SplitView(axis: .constant(axis), panes: binding) {
            view(of: contents[0])
            view(of: contents[1])
            view(of: contents[2])
          })
      }
      return AnyView(
        SplitView(axis: .constant(axis), panes: binding) {
          view(of: contents[0])
          view(of: contents[1])
        })
    }
  }
}

/// The page's nested layout: files, an editor over a terminal, and an inspector.
private struct Page: View {
  static var files: Lines {
    Lines([
      [("Files", .title)],
      [("▾ Sources", .plain)],
      [("  App.swift", .plain)],
      [("  main.swift", .selected)],
      [("▸ Tests", .plain)],
    ])
  }

  static var editor: Lines {
    Lines([
      [("main.swift", .title)],
      [("import Tessera", .plain)],
      [],
      [("@main", .accent)],
      [("struct Demo: App {", .plain)],
      [("    var body: some Scene { … }", .plain)],
      [("}", .plain)],
    ])
  }

  let columns: Binding<[SplitViewPane]>
  let rows: Binding<[SplitViewPane]>

  var body: some View {
    SplitView(panes: columns) {
      Self.files
      SplitView(axis: .constant(.vertical), panes: rows) {
        Self.editor
        Lines([
          [("Terminal", .title)],
          [("$ swift build", .plain)],
          [("Compiling Demo main.swift", .quiet)],
          [("Build complete!", .success)],
        ])
      }
      Lines([
        [("Inspector", .title)],
        [("Size   1.2 KB", .plain)],
        [("Lines  48", .plain)],
        [("Saved  2 min ago", .plain)],
      ])
    }
  }

  /// The page with dividers that move, or, without input, that stay at rest.
  init(isAtRest: Bool = false) {
    func binding(_ panes: [SplitViewPane]) -> Binding<[SplitViewPane]> {
      isAtRest ? .constant(panes) : Binding(get: { panes }, set: { _ in })
    }
    func pane(_ id: String, _ cells: Int) -> SplitViewPane {
      SplitViewPane(id: id, sizing: .init(minimum: .cells(1), ideal: cells))
    }
    columns = binding([pane("files", 13), pane("work", 46), pane("inspector", 19)])
    rows = binding([pane("editor", 8), pane("terminal", 5)])
  }
}

/// `fence` without the text colours its grid gives the spaces between words,
/// which ``pinWireframe(_:profile:keys:_:)`` takes off the screen too.
private func clean(_ fence: Wireframe) -> Wireframe {
  var fence = fence
  guard var styled = fence.styled else {
    return fence
  }
  for row in styled.rows.indices {
    styled.rows[row] = String(
      zip(styled.rows[row], Wireframe.columnTexts(of: fence.rows[row]))
        .map { letter, text in "KM".contains(letter) && text == " " ? "." : letter })
  }
  fence.styled = styled
  return fence
}

/// Lines of text one column in from the pane's edge.
private struct Lines: View {
  enum Ink {
    case accent, plain, quiet, selected, success, title
  }

  let lines: [[(String, Ink)]]

  var body: some View {
    EnvironmentReader { environment in
      TextRows(
        lines.enumerated().flatMap { index, line in
          [TextSpan(index == 0 ? " " : "\n ")]
            + line.map { TextSpan($0.0, style: style($0.1, environment.styleRoles)) }
        })
    }
  }

  init(_ lines: [[(String, Ink)]]) {
    self.lines = lines
  }

  private func style(_ ink: Ink, _ roles: StyleRoles) -> Style {
    switch ink {
    case .accent: roles[.accent]
    case .plain: roles[.primary]
    case .quiet: roles[.secondary]
    case .selected: roles[.primary].merging(roles[.selectionFill])
    case .success: roles[.success]
    case .title: roles[.secondary].merging(Style(attributes: .bold))
    }
  }
}

@MainActor
private func run(
  _ program: Program, columns: Int = 11, rows: Int = 7, isASCII: Bool = false,
  _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
) async throws {
  var terminal = probe
  if isASCII {
    terminal.glyphs = .ascii
  }
  var registry = ApplicationRegistry()
  registry.register("nest", viewports: [.desktop]) { program }
  try await registry.withHeadlessHost(
    "nest", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: terminal,
    body)
}

@MainActor
private func send(_ host: any ScenarioHost, _ codes: KeyCode...) async throws {
  for code in codes {
    try await host.send(.key(Key(code: code, modifiers: [])), queued: [])
  }
}

@MainActor
private func mouse(
  _ host: any ScenarioHost, _ kind: MouseEventKind, _ column: Int, _ row: Int
) async throws {
  let position = TerminalPosition(column: column, row: row)
  try await host.send(
    .mouse(MouseEvent(kind: kind, position: position)), queued: [])
}

@MainActor
private func style(_ host: any ScenarioHost, _ column: Int, _ row: Int) -> Set<String> {
  let run = host.screen.styleRuns.first {
    $0.row == row && ($0.column..<($0.column + $0.columns)).contains(column)
  }
  return Set((run?.style ?? "").split(separator: " ").map(String.init))
}

@MainActor
private func screen(_ host: any ScenarioHost) -> String {
  host.screenRows.joined(separator: "\n")
}

/// A column of two panes.
@MainActor
private func column(_ name: String = "inner", _ rows: [Int] = [2, 2]) -> Nest {
  .split(name, .vertical, rows, rows.map { .text("\($0)") })
}

/// Two panes side by side.
@MainActor
private func pair(_ name: String = "inner", _ columns: [Int] = [4, 4]) -> Nest {
  .split(name, .horizontal, columns, columns.map { .text("\($0)") })
}

/// `nest` beside a view that has focus, so every divider is at rest.
@MainActor
private func atRest(_ nest: Nest) -> Nest {
  .split("outer", .horizontal, [4, 4], [.field("ok"), nest])
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SplitViewJunctionTests {
  @Test
  func `nested splits draw as the page's wireframes, at rest and with focus`()
    async throws
  {
    try await pinWireframe(
      clean(Wireframe.fence("docs/design/kinds/split.md", "junctions-80")),
      Page(isAtRest: true))
    try await pinWireframe(
      clean(Wireframe.fence("docs/design/kinds/split.md", "junctions-inner-focus-80")),
      keys: [Key(code: .tab)], Page())
    try await pinWireframe(
      clean(Wireframe.fence("docs/design/kinds/split.md", "junctions-outer-focus-80")),
      Page())
  }

  @Test
  func `a pane keeps the cells its rows need beside one that cuts its own rows`()
    async throws
  {
    try await pinWireframe(
      clean(Wireframe.fence("docs/design/kinds/split.md", "panes-content-40")),
      SplitView(
        panes: .constant([
          SplitViewPane(id: "files", sizing: .init(minimum: .content, ideal: 1)),
          SplitViewPane(id: "editor", sizing: .init(ideal: 46)),
          SplitViewPane(id: "inspector", sizing: .init(ideal: 16), isCollapsed: true),
        ])
      ) {
        Page.files
        ForEach(Array(Page.editor.lines.enumerated()), id: \.offset) { _, line in
          Lines([line]).lineLimit(1)
        }
        .layoutPriority(1)
        Text("inspector")
      })
  }

  @Test
  func `a stacked split joins the dividers on both sides of its pane`() async throws {
    let nest = Nest.split(
      "outer", .horizontal, [4, 4, 4], [.field("ok"), column(), .text("c")])
    try await run(Program(nest), columns: 16) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭────┬────┬────╮
        │ ok │ 2  │ c  │
        │    │    │    │
        │    ├────┤    │
        │    │ 2  │    │
        │    │    │    │
        ╰────┴────┴────╯
        """
      }
      #expect(style(host, 5, 3) == ["fg=focus"])
      #expect(style(host, 10, 3) == ["fg=border"])
    }
  }

  @Test
  func `a split side by side joins the dividers above and below its pane`() async throws {
    let nest = Nest.split(
      "outer", .vertical, [1, 1, 1], [.field("ok"), pair(), .text("c")])
    try await run(Program(nest)) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭─────────╮
        │ ok      │
        ├────┬────┤
        │ 4  │ 4  │
        ├────┴────┤
        │ c       │
        ╰─────────╯
        """
      }
      #expect(style(host, 5, 2) == ["fg=focus"])
      #expect(style(host, 5, 4) == ["fg=border"])
    }
  }

  @Test
  func `splits that end at one cell of a divider from both sides cross it`() async throws
  {
    let sideBySide = Nest.split(
      "outer", .horizontal, [4, 4],
      [.split("l", .vertical, [2, 2], [.field("ok"), .text("b")]), column("r")])
    try await run(Program(sideBySide)) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭────┬────╮
        │ ok │ 2  │
        │    │    │
        ├────┼────┤
        │ b  │ 2  │
        │    │    │
        ╰────┴────╯
        """
      }
    }
    let stacked = Nest.split(
      "outer", .vertical, [2, 2],
      [.split("l", .horizontal, [4, 4], [.field("ok"), .text("b")]), pair("r")])
    try await run(Program(stacked)) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭────┬────╮
        │ ok │ b  │
        │    │    │
        ├────┼────┤
        │ 4  │ 4  │
        │    │    │
        ╰────┴────╯
        """
      }
    }
  }

  @Test
  func `splits that end at different cells of a divider join it one by one`() async throws
  {
    let nest = Nest.split(
      "outer", .horizontal, [4, 4],
      [
        .split("l", .vertical, [1, 3], [.field("ok"), .text("b")]), column("r", [3, 1]),
      ])
    try await run(Program(nest)) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭────┬────╮
        │ ok │ 3  │
        ├────┤    │
        │ b  │    │
        │    ├────┤
        │    │ 1  │
        ╰────┴────╯
        """
      }
    }
  }

  @Test
  func `a split joins every divider it ends at, however deep it is`() async throws {
    let deepest = column("deepest", [1, 1])
    let deep = Nest.split("deep", .horizontal, [4, 4], [deepest, .text("d")])
    try await run(
      Program(atRest(.split("inner", .vertical, [2, 3], [.text("b"), deep]))),
      columns: 14, rows: 6
    ) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭──────┬─────╮
        │ ok   │ b   │
        │      ├──┬──┤
        │      │  │  │
        │      ├──┤  │
        ╰──────┴──┴──╯
        """
      }
    }
  }

  @Test
  func `a focused inner divider is heavy with heavy joints at both ends`() async throws {
    let nest = Nest.split(
      "outer", .horizontal, [4, 4, 4], [.text("a"), column(), .text("c")])
    try await run(Program(nest), columns: 16) { host in
      try await send(host, .tab)
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭────┬────┬────╮
        │ a  │ 2  │ c  │
        │    │    │    │
        │    ┣━━⠿━┫    │
        │    │ 2  │    │
        │    │    │    │
        ╰────┴────┴────╯
        """
      }
      for column in 4...9 {
        #expect(style(host, column + 1, 3).isSuperset(of: ["bold", "fg=focus"]))
      }
      #expect(style(host, 5, 2) == ["fg=border"])
    }
  }

  @Test
  func `a focused outer divider has a heavy joint where a light one ends`() async throws {
    let nest = Nest.split("outer", .horizontal, [4, 4], [.text("a"), column()])
    try await run(Program(nest)) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭────┳────╮
        │ a  ┃ 2  │
        │    ⠿    │
        │    ┣────┤
        │    ┃ 2  │
        │    ┃    │
        ╰────┻────╯
        """
      }
      #expect(style(host, 5, 3).isSuperset(of: ["bold", "fg=focus"]))
      #expect(style(host, 6, 3) == ["fg=border"])
    }
  }

  @Test
  func `one heavy divider of two that cross an outer one makes the joint heavy`()
    async throws
  {
    let nest = Nest.split("outer", .horizontal, [4, 4], [column("l"), column("r")])
    try await run(Program(nest)) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭────┬────╮
        │ 2  │ 2  │
        │    │    │
        ┣━━⠿━╋────┤
        │ 2  │ 2  │
        │    │    │
        ╰────┴────╯
        """
      }
    }
  }

  @Test
  func `a held inner divider takes its joint along in the frame that moves it`()
    async throws
  {
    try await run(Program(atRest(column()))) { host in
      try await mouse(host, .press(.left), 7, 3)
      #expect(host.screenRows[3] == "│    ┣━━⠿━┫")
      let frames = host.records.count
      try await mouse(host, .drag(.left), 7, 4)
      #expect(host.records.count == frames + 1)
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭────┬────╮
        │ ok │ 2  │
        │    │    │
        │    │    │
        │    ┣━━⠿━┫
        │    │ 2  │
        ╰────┴────╯
        """
      }
      // One layout pass places each view once.
      let diagnostics = host.diagnostics
      #expect(diagnostics.statistics.placements <= diagnostics.nodes.count)
      try await mouse(host, .release(.left), 7, 4)
    }
  }

  @Test
  func `a collapsed pane takes its split's divider and the joint away`() async throws {
    try await run(Program(atRest(column()))) { host in
      #expect(host.screenRows[3] == "│    ├────┤")
      try await send(host, .character("c"))
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭────┬────╮
        │ ok │ 2  │
        │    │    │
        │    │    │
        │    │    │
        │    │    │
        ╰────┴────╯
        """
      }
    }
  }

  @Test
  func `a divider at the end of its split joins there, beside a pane of no cells`()
    async throws
  {
    try await run(Program(atRest(column("inner", [0, 4])))) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭────┬────╮
        │ ok ├────┤
        │    │ 4  │
        │    │    │
        │    │    │
        │    │    │
        ╰────┴────╯
        """
      }
    }
    try await run(Program(atRest(column("inner", [4, 0])))) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭────┬────╮
        │ ok │ 4  │
        │    │    │
        │    │    │
        │    │    │
        │    ├────┤
        ╰────┴────╯
        """
      }
    }
  }

  @Test
  func `a split in a pane of no cells joins nothing`() async throws {
    let nest = Nest.split("outer", .horizontal, [8, 0], [.field("ok"), column()])
    try await run(Program(nest)) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭────────┬╮
        │ ok     ││
        │        ││
        │        ││
        │        ││
        │        ││
        ╰────────┴╯
        """
      }
    }
  }

  @Test
  func `a split that ends short of the divider does not join it`() async throws {
    let program = Program(atRest(.padded(column("inner", [1, 1]))))
    try await run(program, columns: 13) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        ╭─────┬─────╮
        │ ok  │     │
        │     │  1  │
        │     │ ─── │
        │     │  1  │
        │     │     │
        ╰─────┴─────╯
        """
      }
    }
  }

  @Test
  func `text beside a divider that looks like a line does not join it`() async throws {
    try await run(Program(atRest(.text("────")))) { host in
      #expect(host.screenRows[1].dropFirst(4) == " │ ── │")
    }
    try await run(Program(atRest(.text("----"))), isASCII: true) { host in
      #expect(host.screenRows[1].dropFirst(4) == " | -- |")
    }
  }

  @Test
  func `in ASCII a joint is a plus, bold where a divider it joins is focused`()
    async throws
  {
    try await run(Program(atRest(column())), isASCII: true) { host in
      assertInlineSnapshot(of: screen(host), as: .lines) {
        """
        +----+----+
        | ok | 2  |
        |    |    |
        |    +----+
        |    | 2  |
        |    |    |
        +----+----+
        """
      }
      #expect(style(host, 5, 3).contains("bold"))
      try await send(host, .tab, .tab)
      #expect(host.screenRows[3] == "|    +--:-+")
      #expect(style(host, 5, 3).contains("bold"))
      #expect(!style(host, 5, 2).contains("bold"))
    }
  }

  @Test
  func `disabled splits join in the disabled role`() async throws {
    let nest = Nest.split("outer", .horizontal, [4, 4], [.text("a"), column()])
    try await run(Program(nest, isEnabled: false)) { host in
      #expect(host.screenRows[3] == "│    ├────┤")
      #expect(style(host, 5, 3) == style(host, 5, 2))
      #expect(style(host, 5, 3) == style(host, 7, 3))
    }
  }
}
