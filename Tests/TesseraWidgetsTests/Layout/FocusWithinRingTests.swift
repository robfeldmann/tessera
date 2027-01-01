import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private final class PageApp<Page: View>: Application {
  private let page: () -> Page

  var body: some View {
    page()
  }

  init(@ViewBuilder page: @escaping () -> Page) {
    self.page = page
  }

  func apply(_ event: InputEvent) {}
}

/// The host of a running ``PageApp``, read one cell at a time.
@MainActor
private struct Running {
  let host: any ScenarioHost

  /// The character at `column` of `row`.
  func glyph(_ column: Int, _ row: Int) -> Character {
    Array(host.screen.textRows[row])[column]
  }

  /// The style of the cell at `column` of `row`, its colours named by role, or "" for the
  /// default style.
  func style(_ column: Int, _ row: Int) -> String {
    host.screen.styleRuns.first {
      $0.row == row && ($0.column..<($0.column + $0.columns)).contains(column)
    }?.style ?? ""
  }

  func tab() async throws {
    try await host.send(.key(Key(code: .tab)))
  }
}

@MainActor
private func run<Page: View>(
  _ app: PageApp<Page>, columns: Int = 20, rows: Int = 9,
  terminal: TerminalProfile = TerminalProfile(colors: .truecolor, theme: .probe),
  _ body: @escaping @MainActor (Running) async throws -> Void
) async throws {
  var registry = ApplicationRegistry()
  registry.register("page", viewports: [.desktop]) { app }
  try await registry.withHeadlessHost(
    "page", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: terminal
  ) { host in
    try await body(Running(host: host))
  }
}

/// Two boxes of three rows, each around one input.
private func twoBoxes() -> some View {
  VStack(spacing: 0) {
    Box(title: "One") { Input(text: "a") }
    Box(title: "Two") { Input(text: "b") }
  }
}

private func redFocus(_ roles: StyleRoles) -> StyleRoles {
  var roles = roles
  roles.override(.focus, with: Style(foreground: .ansi(.red)))
  return roles
}

@Suite(.timeLimit(.minutes(1)))
struct `Focus within a box` {
  @Test
  func `the box holding focus has an accent ring and a focus title; Tab moves them`()
    async throws
  {
    try await run(PageApp { twoBoxes() }) { page in
      // The corner, a side, and the title of each box. The ring keeps its weight.
      #expect(page.glyph(0, 0) == "╭")
      #expect(page.style(0, 0) == "fg=accent")
      #expect(page.style(0, 1) == "fg=accent")
      #expect(page.style(3, 0) == "fg=focus bold")
      #expect(page.style(0, 3) == "fg=border")
      #expect(!page.style(3, 3).contains("accent"))
      #expect(!page.style(3, 3).contains("focus"))

      try await page.tab()

      #expect(page.glyph(0, 3) == "╭")
      #expect(page.style(0, 0) == "fg=border")
      #expect(!page.style(3, 0).contains("focus"))
      #expect(page.style(0, 3) == "fg=accent")
      #expect(page.style(3, 3) == "fg=focus bold")
    }
  }

  @Test
  func `of nested boxes only the one nearest the view with focus is tinted`()
    async throws
  {
    let page = PageApp {
      Box(title: "Outer") {
        Box(title: "Inner") { Input(text: "a") }
        Input(text: "b")
      }
    }
    try await run(page) { page in
      #expect(page.style(0, 0) == "fg=border")
      #expect(page.style(2, 1) == "fg=accent")

      try await page.tab()

      #expect(page.style(0, 0) == "fg=accent")
      #expect(page.style(2, 1) == "fg=border")
    }
  }

  @Test
  func `a bare card leaves the tint to the box around it`() async throws {
    let page = PageApp {
      Box(title: "Outer") { Card("Inner") { Input(text: "a") }.cardStyle(.bare) }
    }
    try await run(page) { page in
      #expect(page.style(0, 0) == "fg=accent")
      #expect(!page.style(2, 1).contains("focus"))
    }
  }

  @Test
  func `a box under a modal stays plain while a box in the modal is tinted`()
    async throws
  {
    let page = PageApp {
      VStack(alignment: .leading, spacing: 0) {
        Box(title: "Page") { Input(text: "a") }
        Overlay("Ask") { Box { Input(text: "asked") } }.modal()
        Spacer()
      }
    }
    try await run(page, columns: 60, rows: 20) { page in
      // The page is dimmed under the modal, ring and all.
      #expect(!page.style(0, 0).contains("accent"))
      let rows = page.host.screen.textRows
      let row = try #require(rows.firstIndex { $0.contains("asked") })
      let column = try #require(Array(rows[row - 1]).lastIndex(of: "╭"))
      #expect(page.style(column, row - 1) == "fg=accent")
    }
  }

  @Test
  func `a disabled box stays plain`() async throws {
    let page = PageApp {
      VStack(spacing: 0) {
        Box { Input(text: "a").disabled() }
        Box { Input(text: "b") }
      }
    }
    try await run(page) { page in
      #expect(page.style(0, 0) == "fg=border")
      #expect(page.style(0, 3) == "fg=accent")
    }
  }

  @Test
  func `focus that leaves every box leaves every ring plain`() async throws {
    let page = PageApp {
      VStack(spacing: 0) {
        Box(title: "One") { Input(text: "a") }
        Input(text: "outside")
      }
    }
    try await run(page) { page in
      try await page.tab()

      #expect(page.style(0, 0) == "fg=border")
      #expect(!page.style(3, 0).contains("focus"))
    }
  }

  @Test
  func `a border that is no box's keeps its colour around the view with focus`()
    async throws
  {
    let page = PageApp {
      Box {
        Input(text: "a").border(.single)
      }
    }
    try await run(page) { page in
      #expect(page.style(0, 0) == "fg=accent")
      #expect(page.glyph(2, 1) == "┌")
      #expect(page.style(2, 1) == "fg=border")
    }
  }

  @Test
  func `turned off, rings stay plain, and none further out tints`()
    async throws
  {
    let page = PageApp {
      VStack(spacing: 0) {
        Box { Input(text: "a") }.focusWithinBorder(false)
        VStack { Box { Input(text: "b") } }.focusWithinBorder(false)
        Box {
          Box { Input(text: "c") }.focusWithinBorder(false)
        }
        // What is set on a box's content says nothing of the box's own ring.
        Box { Input(text: "d").focusWithinBorder(false) }
      }
    }
    try await run(page, rows: 14) { page in
      #expect(page.style(0, 0) == "fg=border")
      try await page.tab()
      #expect(page.style(0, 3) == "fg=border")
      try await page.tab()
      #expect(page.style(0, 6) == "fg=border")
      #expect(page.style(2, 7) == "fg=border")
      try await page.tab()
      #expect(page.style(0, 11) == "fg=accent")
    }
  }

  @Test
  func `without colour the ring tinted by focus within is bold, and light`() async throws
  {
    let terminal = TerminalProfile(colors: .none)
    try await run(PageApp { twoBoxes() }, terminal: terminal) { page in
      #expect(page.glyph(0, 0) == "╭")
      #expect(page.style(0, 0) == "bold")
      #expect(!page.style(0, 3).contains("bold"))
    }
  }

  @Test
  func `in 16 colours the tinted ring is the accent, and the one at rest stays dim`()
    async throws
  {
    let terminal = TerminalProfile(colors: .ansi16)
    try await run(PageApp { twoBoxes() }, terminal: terminal) { page in
      // The accent is bright cyan; the ring at rest is dim.
      #expect(page.style(0, 0) == "fg=indexed(14)")
      #expect(page.style(0, 3) == "dim")
    }
  }

  @Test
  func `in ASCII the ring tinted by focus within is bold whatever the accent is`()
    async throws
  {
    // A program's own `accent` colour carries no weight, and ASCII has no heavier line.
    let page = PageApp {
      EnvironmentReader { environment in
        var roles = environment.styleRoles
        roles.override(.accent, with: Style(foreground: .ansi(.red)))
        return twoBoxes().environment(\.styleRoles, roles)
      }
    }
    let terminal = TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe)
    try await run(page, terminal: terminal) { page in
      #expect(page.glyph(0, 0) == "+")
      #expect(page.style(0, 0).hasSuffix(" bold"))
      #expect(page.style(0, 3) == "fg=border")
    }
  }

  @Test
  func `a card tints the whole of its ring, between the runs of its head too`()
    async throws
  {
    let page = PageApp {
      VStack(spacing: 0) {
        Card("Deploy", meta: "eu-1") { Input(text: "a") }.status(.done)
        Card("Logs", meta: "eu-2") { Input(text: "b") }.status(.done)
      }
    }
    try await run(page, columns: 30, rows: 8) { page in
      let top = Array(page.host.screen.textRows[0])
      let rule = top.indices.filter { "╭─╮".contains(top[$0]) }
      // The corners, the rule beside them, and the run between the meta text and the chip.
      #expect(rule.count >= 8)
      for column in rule {
        #expect(page.style(column, 0) == "fg=accent", "column \(column)")
      }
      let second = try #require(
        page.host.screen.textRows.firstIndex { $0.contains("Logs") })
      let plain = Array(page.host.screen.textRows[second])
      for column in plain.indices where "╭─╮".contains(plain[column]) {
        #expect(page.style(column, second) == "fg=border", "column \(column)")
      }
    }
  }

  @Test
  func
    `only a ring in the border role is tinted: a selected or toned card keeps its own`()
    async throws
  {
    let page = PageApp {
      VStack(spacing: 0) {
        Card("Selected") { Input(text: "a") }.selected()
        Card("Failed") { Input(text: "b") }.tone(.error)
        Card("Plain") { Input(text: "c") }
      }
    }
    try await run(page, rows: 12) { page in
      #expect(page.style(0, 0) == "fg=accent")
      try await page.tab()
      #expect(page.style(0, 3) == "fg=error")
      try await page.tab()
      #expect(page.style(0, 6) == "fg=accent")
    }
  }

  @Test(arguments: [false, true])
  func `a drop zone's ring is tinted while nothing is held over it`(
    over: Bool
  ) async throws {
    let page = PageApp {
      Empty("Files") { Input(text: "path") }.dropZone().over(over)
    }
    try await run(page, columns: 30, rows: 9) { page in
      #expect(page.host.screen.textRows.contains { $0.contains("▌path") })
      // Held over or holding focus, in the accent both ways: the heavy dashes tell them apart.
      #expect(page.style(0, 0) == "fg=accent")
      #expect(page.glyph(1, 0) == (over ? "╍" : "╌"))
    }
  }

  @Test
  func `a title run that is not bold takes focus and stays so`() async throws {
    let page = PageApp {
      Box {
        Input(text: "a")
      } title: {
        HStack(spacing: 1) {
          TextRows("Log")
          TextRows("tail").bold(false)
        }
      }
    }
    try await run(page) { page in
      #expect(page.style(3, 0) == "fg=focus bold")
      #expect(page.style(7, 0) == "fg=focus")
    }
  }

  @Test
  func `what a box's title opens in a layer takes nothing from the title`() async throws {
    let page = PageApp {
      EnvironmentReader { environment in
        Box {
          Input(text: "page")
        } title: {
          HStack {
            TextRows("T")
            Overlay("Ask") {
              Box {
                TextRows("body").bold()
                Input(text: "asked")
              }
            }
            .modal()
          }
        }
        .environment(\.styleRoles, redFocus(environment.styleRoles))
      }
    }
    try await run(page, columns: 60, rows: 20) { page in
      let rows = page.host.screen.textRows
      let row = try #require(rows.firstIndex { $0.contains("body") })
      let body = try #require(rows[row].firstRange(of: "body"))
      let column = rows[row].distance(from: rows[row].startIndex, to: body.lowerBound)
      #expect(
        !page.style(column, row).contains("indexed(1)"), "\(page.style(column, row))")
      // The box around it holds focus and is tinted.
      #expect(page.style(column - 2, row - 1) == "fg=accent bold")
    }
  }

  @Test
  func `a move of focus redraws both rings with no body evaluated and no layout`() {
    let size = TerminalSize(columns: 20, rows: 6)
    let graph = ViewGraph(root: { twoBoxes() }, size: size)
    graph.layoutIfNeeded()
    var cursor: TerminalPosition?
    func draw() -> (first: Style, second: Style) {
      var buffer = Buffer(size: size)
      withUnsafeMutablePointer(to: &buffer) { buffer in
        withUnsafeMutablePointer(to: &cursor) { cursor in
          graph.render(into: Frame(buffer: buffer, cursorPosition: cursor))
        }
      }
      // The top corner of each box.
      return (buffer[0, 0].style, buffer[3, 0].style)
    }
    let drawn = draw()
    #expect(drawn.first != drawn.second)
    let before = graph.statistics

    _ = graph.dispatch(.key(Key(code: .tab)))

    #expect(graph.needsRender)
    #expect(!graph.needsLayout)
    #expect(graph.statistics.bodyEvaluations == before.bodyEvaluations)
    #expect(graph.statistics.measurements == before.measurements)
    #expect(graph.statistics.placements == before.placements)
    #expect(draw() == (drawn.second, drawn.first))
  }
}
