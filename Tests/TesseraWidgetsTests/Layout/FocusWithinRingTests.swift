import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

private typealias Text = TesseraCore.Text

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
    Box(title: "One") { Input("a") }
    Box(title: "Two") { Input("b") }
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
  func `the ring and title of the box holding focus draw in focus, and Tab moves them`()
    async throws
  {
    try await run(PageApp { twoBoxes() }) { page in
      // The corner, a side, and the title of each box. The ring keeps its weight.
      #expect(page.glyph(0, 0) == "╭")
      #expect(page.style(0, 0) == "fg=focus")
      #expect(page.style(0, 1) == "fg=focus")
      #expect(page.style(3, 0) == "fg=focus bold")
      #expect(page.style(0, 3) == "fg=border")
      #expect(!page.style(3, 3).contains("focus"))

      try await page.tab()

      #expect(page.glyph(0, 3) == "╭")
      #expect(page.style(0, 0) == "fg=border")
      #expect(!page.style(3, 0).contains("focus"))
      #expect(page.style(0, 3) == "fg=focus")
      #expect(page.style(3, 3) == "fg=focus bold")
    }
  }

  @Test
  func `of nested boxes only the one nearest the view with focus is tinted`()
    async throws
  {
    let page = PageApp {
      Box(title: "Outer") {
        Box(title: "Inner") { Input("a") }
        Input("b")
      }
    }
    try await run(page) { page in
      #expect(page.style(0, 0) == "fg=border")
      #expect(page.style(2, 1) == "fg=focus")

      try await page.tab()

      #expect(page.style(0, 0) == "fg=focus")
      #expect(page.style(2, 1) == "fg=border")
    }
  }

  @Test
  func `a bare card leaves the tint to the box around it`() async throws {
    let page = PageApp {
      Box(title: "Outer") { Card("Inner") { Input("a") }.cardStyle(.bare) }
    }
    try await run(page) { page in
      #expect(page.style(0, 0) == "fg=focus")
      #expect(!page.style(2, 1).contains("focus"))
    }
  }

  @Test
  func `a box under a modal stays plain while a box in the modal is tinted`()
    async throws
  {
    let page = PageApp {
      VStack(alignment: .leading, spacing: 0) {
        Box(title: "Page") { Input("a") }
        Overlay("Ask") { Box { Input("asked") } }.modal()
        Spacer()
      }
    }
    try await run(page, columns: 60, rows: 20) { page in
      // The page is dimmed under the modal, ring and all.
      #expect(!page.style(0, 0).contains("focus"))
      let rows = page.host.screen.textRows
      let row = try #require(rows.firstIndex { $0.contains("asked") })
      let column = try #require(Array(rows[row - 1]).lastIndex(of: "╭"))
      #expect(page.style(column, row - 1) == "fg=focus")
    }
  }

  @Test
  func `a disabled box stays plain`() async throws {
    let page = PageApp {
      VStack(spacing: 0) {
        Box { Input("a").disabled() }
        Box { Input("b") }
      }
    }
    try await run(page) { page in
      #expect(!page.style(0, 0).contains("focus"))
      #expect(page.style(0, 3) == "fg=focus")
    }
  }

  @Test
  func `focus that leaves every box leaves every ring plain`() async throws {
    let page = PageApp {
      VStack(spacing: 0) {
        Box(title: "One") { Input("a") }
        Input("outside")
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
        Input("a").border(.single)
      }
    }
    try await run(page) { page in
      #expect(page.style(0, 0) == "fg=focus")
      #expect(page.glyph(2, 1) == "┌")
      #expect(page.style(2, 1) == "fg=border")
    }
  }

  @Test
  func `turned off or in a focus section rings stay plain, and none further out tints`()
    async throws
  {
    let page = PageApp {
      VStack(spacing: 0) {
        Box { Input("a") }.focusWithinBorder(false)
        Box { Input("b") }.focusSection()
        Box {
          Box { Input("c") }.focusWithinBorder(false)
        }
        // What is set on a box's content says nothing of the box's own ring.
        Box { Input("d").focusWithinBorder(false) }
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
      #expect(page.style(0, 11) == "fg=focus")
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
  func `in ASCII the ring tinted by focus within is bold whatever the focus role is`()
    async throws
  {
    // A program's own `focus` colour carries no weight, and ASCII has no heavier line.
    let page = PageApp {
      EnvironmentReader { environment in
        twoBoxes().environment(\.styleRoles, redFocus(environment.styleRoles))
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
        Card("Deploy", meta: "eu-1") { Input("a") }.status(.done)
        Card("Logs", meta: "eu-2") { Input("b") }.status(.done)
      }
    }
    try await run(page, columns: 30, rows: 8) { page in
      let top = Array(page.host.screen.textRows[0])
      let rule = top.indices.filter { "╭─╮".contains(top[$0]) }
      // The corners, the rule beside them, and the run between the meta text and the chip.
      #expect(rule.count >= 8)
      for column in rule {
        #expect(page.style(column, 0) == "fg=focus", "column \(column)")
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
        Card("Selected") { Input("a") }.selected()
        Card("Failed") { Input("b") }.tone(.error)
        Card("Plain") { Input("c") }
      }
    }
    try await run(page, rows: 12) { page in
      #expect(page.style(0, 0) == "fg=accent")
      try await page.tab()
      #expect(page.style(0, 3) == "fg=error")
      try await page.tab()
      #expect(page.style(0, 6) == "fg=focus")
    }
  }

  @Test(arguments: [(false, "fg=focus"), (true, "fg=accent")])
  func `a drop zone's ring is tinted while nothing is held over it`(
    over: Bool, ring: String
  ) async throws {
    let page = PageApp {
      Empty("Files") { Input("path") }.variant(.drop).over(over)
    }
    try await run(page, columns: 30, rows: 9) { page in
      #expect(page.host.screen.textRows.contains { $0.contains("▌path") })
      #expect(page.style(0, 0) == ring)
    }
  }

  @Test
  func `a title run that is not bold takes focus and stays so`() async throws {
    let page = PageApp {
      Box {
        Input("a")
      } title: {
        HStack(spacing: 1) {
          Text("Log")
          Text("tail").bold(false)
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
          Input("page")
        } title: {
          HStack {
            Text("T")
            Overlay("Ask") {
              Box {
                Text("body").bold()
                Input("asked")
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
      #expect(page.style(column - 2, row - 1) == "fg=indexed(1) bold")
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
