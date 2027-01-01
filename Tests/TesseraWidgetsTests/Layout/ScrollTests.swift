import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A program whose page is `page` over what a test holds in `state`.
private final class PageApp<State, Page: View>: Application {
  var state: State
  private let page: (Binding<State>) -> Page

  var body: some View {
    page(Binding(get: { self.state }, set: { self.state = $0 }))
  }

  init(_ state: State, @ViewBuilder page: @escaping (Binding<State>) -> Page) {
    self.state = state
    self.page = page
  }

  func apply(_ event: InputEvent) {}
}

/// The host of a running ``PageApp``.
@MainActor
private struct Running {
  let host: any ScenarioHost

  /// The screen's text.
  var text: String { host.screen.textRows.joined(separator: "\n") }

  /// The screen's text and styles.
  var grid: String {
    get throws { try host.screen.styledGridText() }
  }

  func key(_ code: KeyCode) async throws {
    try await host.send(.key(Key(code: code)))
  }

  /// Draws the page again, by a key that no view declares.
  func redraw() async throws {
    try await key(.function(9))
  }

  func mouse(_ kind: MouseEventKind, _ column: Int, _ row: Int) async throws {
    try await host.send(
      .mouse(
        MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row))))
  }

  func click(_ column: Int, _ row: Int) async throws {
    try await mouse(.press(.left), column, row)
    try await mouse(.release(.left), column, row)
  }

  /// The identity of the view that holds focus.
  func focus() -> String? {
    host.projection.focus.focused
  }

  /// The label of the pill or the chip in sight.
  func tagLabel() -> String? {
    host.projection.nodes.first { $0.type == "ScrollTagButton" }?.label
  }
}

/// Runs `app` at `columns` by `rows`.
@MainActor
private func run<State, Page: View>(
  _ app: PageApp<State, Page>, columns: Int = 24, rows: Int = 6,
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

/// The lines `ids` name, as a program's log holds them.
@MainActor
private func lines(_ ids: Range<Int>) -> some View {
  ForEach(ids, id: \.self) { TextRows("line \($0)") }
}

/// A request of a server's log, numbered `id`.
@MainActor
private func requests(_ ids: Range<Int>) -> some View {
  ForEach(ids, id: \.self) { TextRows("\($0) GET /v1/orders 200") }
}

/// The lines of a list of ten changes.
private let changes = [
  "one", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten",
]

/// A log that a program writes to and sends to its end or its start.
private struct LogState {
  var ids: Range<Int>
  var isPinned = true
}

@MainActor
private func log(_ state: LogState) -> some View {
  ScrollView { requests(state.ids) }.followsEnd(.constant(state.isPinned)).noun("line")
}

/// A log whose rows draw another view once they are done.
private struct SwitchingLog {
  var ids: Range<Int>
  var done: Set<Int> = []
}

@MainActor
private func switchingLog(_ state: SwitchingLog) -> some View {
  ScrollView {
    ForEach(state.ids, id: \.self) { id in
      if state.done.contains(id) {
        TextRows("\(id) done")
      } else {
        TextRows("\(id) runs").bold()
      }
    }
  }
  .followsEnd()
  .noun("line")
}

/// The first `count` changes, `offset` rows down, fading at the edges.
@MainActor
private func changeList(_ count: Int, at offset: Int = 0, noun: String? = nil)
  -> some View
{
  ScrollView(offset: .constant(TerminalPosition(column: 0, row: offset))) {
    ForEach(changes.prefix(count), id: \.self) { TextRows("change \($0)") }
  }
  .modifying { noun == nil ? $0 : $0.noun(noun ?? "") }
  .scrollViewStyle(.fade)
}

extension ScrollView {
  fileprivate func modifying(_ change: (Self) -> Self) -> Self {
    change(self)
  }
}

/// The cells of `wireframe` in `rows` and `columns`.
private func crop(_ wireframe: Wireframe, rows: Range<Int>, columns: Range<Int>)
  -> Wireframe
{
  func cut(_ lines: [String]) -> [String] {
    rows.map { row in
      lines.indices.contains(row)
        ? String(lines[row].dropFirst(columns.lowerBound).prefix(columns.count)) : ""
    }
  }
  var cropped = wireframe
  cropped.columns = columns.count
  cropped.rows = cut(wireframe.rows)
  cropped.styled?.rows = cut(wireframe.styled?.rows ?? [])
  cropped.monochrome?.rows = cut(wireframe.monochrome?.rows ?? [])
  return cropped
}

private func leading(_ columns: Int) -> EdgeInsets {
  EdgeInsets(top: 0, leading: columns, bottom: 0, trailing: 0)
}

/// The box with a title that the page draws around a scroll.
private struct Pane<Content: View>: View {
  let title: String
  @ViewBuilder let content: Content

  var body: some View {
    Box(title: title) { VStack(alignment: .leading, spacing: 0) { content } }
      .scrollIndicatorPlacement(.border)
  }
}

private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// The boxes and panes whose ring a scroll view's mark stands on: one that pads what it
/// holds, and others whose content runs up to the ring.
enum Ringed: CaseIterable {
  case box, card, insetSplit, insetTiles, split

  @MainActor
  @ViewBuilder
  func around(_ scroll: some View) -> some View {
    switch self {
    case .box: Box(title: "Log") { scroll }
    case .card: Card("Log") { scroll }.inset()
    case .insetSplit:
      SplitView {
        TextRows("list")
        scroll
      }.inset().height(.lines(6))
    case .insetTiles:
      SplitView {
        TextRows("list")
        scroll
      }.inset().height(.lines(6)).splitViewStyle(.tiles)
    case .split:
      SplitView {
        TextRows("list")
        scroll
      }.height(.lines(6))
    }
  }
}

/// Nine lines that run past the right side of any view here, four rows in sight, with the
/// view let go at its start: the pill counts the five below.
@MainActor private var longLog: some View {
  ScrollView {
    ForEach(0..<9, id: \.self) { line in
      TextRows("\(line) " + String(repeating: "x", count: 80))
        .lineLimit(1)
        .truncationMode(.clip)
    }
  }
  .followsEnd(.constant(false))
  .noun("line")
  .frame(maxHeight: .lines(4))
}

@MainActor
@Suite
struct ScrollTests {
  /// What draws a tag over the last row.
  enum Tag: CaseIterable {
    case chip
    case pill

    @MainActor
    @ViewBuilder
    fileprivate func applied<Content: View>(to scroll: ScrollView<Content>) -> some View {
      switch self {
      case .chip: scroll.scrollViewStyle(.fade)
      case .pill: scroll.followsEnd(.constant(false))
      }
    }
  }

  // MARK: - The page's wireframes

  /// Holds the running page to the cells of `wireframe`.
  private func expect(
    _ page: Running, shows wireframe: Wireframe, column: Int = 0, row: Int = 0,
    sourceLocation: SourceLocation = #_sourceLocation
  ) {
    let difference = wireframe.difference(
      from: page.host.screen, column: column, row: row,
      isWholeScreen: column == 0 && row == 0)
    #expect(
      difference == nil, "\(difference.map { "\($0)" } ?? "")\n\(page.text)",
      sourceLocation: sourceLocation)
  }

  @Test
  func `a log that lets go keeps its rows, counts what comes, and follows again`()
    async throws
  {
    let fence = try Wireframe.fence("docs/design/kinds/scroll.md", "stick-parts-80")
    let app = PageApp((title: "Following", log: LogState(ids: 41..<53))) { state in
      Pane(title: state.wrappedValue.title) { log(state.wrappedValue.log) }
    }
    try await run(app, columns: 39, rows: 7) { page in
      self.expect(page, shows: crop(fence, rows: 0..<7, columns: 0..<39))

      app.state.title = "Let go"
      for _ in 0..<3 {
        try await page.key(.up)
      }
      self.expect(page, shows: crop(fence, rows: 0..<7, columns: 41..<80))

      app.state.title = "Let go, three more came"
      app.state.log.ids = 41..<56
      try await page.redraw()
      self.expect(page, shows: crop(fence, rows: 8..<15, columns: 0..<39))

      app.state.title = "Followed again"
      try await page.key(.end)
      self.expect(page, shows: crop(fence, rows: 8..<15, columns: 41..<80))
    }
  }

  @Test
  func `the pill gives way to a narrow view and to one of a single row`() async throws {
    let fence = try Wireframe.fence("docs/design/kinds/scroll.md", "pill-room-80")
    let cases: [(rows: Range<Int>, columns: Range<Int>)] = [
      (1..<4, 0..<38), (1..<4, 42..<58), (1..<4, 62..<71), (6..<7, 0..<38),
      (6..<9, 42..<45),
    ]
    for (rows, columns) in cases {
      let count = rows.count == 1 ? 9 : rows.count + 3
      let app = PageApp(()) { _ in
        ScrollView {
          ForEach(0..<count, id: \.self) { _ in
            TextRows("GET /v1/orders 200 14ms").lineLimit(1).truncationMode(.clip)
          }
        }
        .followsEnd(.constant(false))
        .noun("line")
      }
      try await run(app, columns: columns.count, rows: rows.count) { page in
        self.expect(page, shows: crop(fence, rows: rows, columns: columns))
      }
    }
  }

  @Test
  func `the edges beyond which a fading view goes on are quiet`() async throws {
    let fence = try Wireframe.fence("docs/design/kinds/scroll.md", "fade-80")
    let app = PageApp(()) { _ in
      HStack(spacing: 0) {
        Pane(title: "At the start") { changeList(10) }.frame(width: 25)
        Pane(title: "In the middle") { changeList(10, at: 2) }
          .frame(width: 25).padding(leading(2))
        Pane(title: "At the end") { changeList(10, at: 4) }
          .frame(width: 25).padding(leading(3))
      }
    }
    try await run(app, columns: 80, rows: 8) { page in
      self.expect(page, shows: fence)
    }
  }

  @Test
  func `a head above the scroll stays while its rows move beside the mark`() async throws
  {
    let fence = try Wireframe.fence("docs/design/kinds/scroll.md", "head-40")
    let names = [
      "docs", "web", "mail", "worker", "billing", "search", "cron", "booking-api",
      "queue", "cache", "proxy", "auth", "audit",
    ]
    let app = PageApp(()) { _ in
      Pane(title: "Deploys") {
        HStack {
          Text([TextSpan("Service", tokens: [.strong, .muted])])
          Text([TextSpan("Result", tokens: [.strong, .muted])])
        }
        .justify(.between)
        ScrollView(offset: .constant(TerminalPosition(column: 0, row: 3))) {
          ForEach(names, id: \.self) { name in
            let result = name == "billing" ? "failed" : "ok"
            HStack {
              TextRows(name)
              Text([
                TextSpan(result, tokens: [result == "ok" ? .muted : .error])
              ])
            }
            .justify(.between)
          }
        }
      }
    }
    try await run(app, columns: 40, rows: 8) { page in
      self.expect(page, shows: fence)
    }
  }

  @Test(arguments: [
    TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe),
    TerminalProfile(colors: .none, theme: .probe),
  ])
  func `the pill and the chip are read without colour and in ASCII`(
    terminal: TerminalProfile
  ) async throws {
    let fence =
      terminal.glyphs == .ascii
      ? try Wireframe.fence("docs/design/kinds/scroll.md", "ascii-80")
      : try Wireframe.fence("docs/design/kinds/scroll.md", "mono-80")
    let app = PageApp(LogState(ids: 41..<53)) { state in
      HStack(spacing: 2) {
        Pane(title: "Release notes") { changeList(9, at: 1, noun: "change") }.frame(
          width: 39)
        Pane(title: "Log") { log(state.wrappedValue) }.frame(width: 39)
      }
    }
    try await run(app, columns: 80, rows: 7, terminal: terminal) { page in
      for _ in 0..<3 {
        try await page.mouse(.scroll(.up), 50, 2)
      }
      app.state.ids = 41..<56
      try await page.redraw()
      self.expect(page, shows: fence)
    }
  }

  @Test
  func `the words of the pill and the chip are underlined under the pointer`()
    async throws
  {
    let fence = try Wireframe.fence("docs/design/kinds/scroll.md", "pointer-80")
    let texts = [
      "GET /v1/orders 200 14ms", "GET /v1/stock/118 200 3ms",
      "POST /v1/orders 201 41ms", "GET /healthz 200 1ms",
    ]
    let pill = PageApp(9) { count in
      Pane(title: "The pill") {
        ScrollView {
          ForEach(0..<count.wrappedValue, id: \.self) {
            TextRows(texts[$0 % texts.count])
          }
        }
        .followsEnd()
        .noun("line")
      }
    }
    try await run(pill, columns: 38, rows: 6) { page in
      try await page.key(.home)
      pill.state = 12
      try await page.redraw()
      try await page.mouse(.move, 22, 4)
      self.expect(page, shows: crop(fence, rows: 0..<6, columns: 0..<38))
    }
    let chip = PageApp(()) { _ in
      Pane(title: "The chip") {
        // The last change takes three rows, which the chip counts as one.
        ScrollView {
          ForEach(changes.prefix(8), id: \.self) {
            TextRows($0 == "eight" ? "change eight\nits\ndetails" : "change \($0)")
          }
        }
        .scrollViewStyle(.fade)
      }
    }
    try await run(chip, columns: 38, rows: 6) { page in
      try await page.mouse(.move, 30, 4)
      self.expect(page, shows: crop(fence, rows: 0..<6, columns: 41..<79))
    }
  }

  @Test
  func `a control in a scroll shows its focus, and the mark keeps its colours`()
    async throws
  {
    let fence = try Wireframe.fence("docs/design/kinds/scroll.md", "within-40")
    let names = ["Region    eu-1", "Replicas  3"]
    let more = ["Notify    #deploys", "Timeout   30 s", "Log level info", "Notes"]
    let app = PageApp(()) { _ in
      Pane(title: "Deploy") {
        ScrollView(offset: .constant(TerminalPosition(column: 0, row: 1))) {
          ForEach(names, id: \.self) { TextRows($0) }
          HStack(spacing: 0) {
            TextRows("Owner").frame(width: 9, alignment: .leading)
            Input(text: "platform").frame(width: 24)
          }
          ForEach(more, id: \.self) { TextRows($0) }
        }
      }
    }
    try await run(app, columns: 40, rows: 8) { page in
      #expect(page.focus() != nil)
      self.expect(page, shows: fence)
    }
  }

  // MARK: - The pill and the chip

  /// The end of the last row in sight of a view `columns` wide and four rows tall, over
  /// `count` children of one letter each.
  private func lastRow(
    _ look: Tag, columns: Int, rows: Int = 4, count: Int = 7, noun: String = "line"
  ) async throws -> (text: String, label: String?) {
    var last = ""
    var label: String?
    let app = PageApp(()) { _ in
      look.applied(
        to: ScrollView { ForEach(0..<count, id: \.self) { _ in TextRows("x") } }.noun(
          noun))
    }
    // The mark takes the column beside the view.
    try await run(app, columns: columns + 1, rows: rows) { page in
      last = String(page.host.screen.textRows[rows - 1].dropFirst().prefix(columns - 1))
        .trimmingSpaces()
      label = page.tagLabel()
    }
    return (last, label)
  }

  @Test(arguments: [
    (20, "▐˅ 3 new lines▌", "3 more lines ˅"), (19, "▐˅ 3 new▌", "3 more ˅"),
    (12, "▐˅ 3 new▌", "3 more ˅"), (11, "▐˅▌", "˅"), (6, "▐˅▌", "˅"), (5, "", ""),
  ])
  func `the tag says less in a narrow view and nothing in the narrowest`(
    columns: Int, pill: String, chip: String
  ) async throws {
    #expect(try await lastRow(.pill, columns: columns).text == pill)
    #expect(try await lastRow(.chip, columns: columns).text == chip)
  }

  @Test
  func `a noun that leaves its row fewer than five columns is given up`() async throws {
    // `3 new notifications` and `3 more notifications` with their arrows and ends.
    #expect(
      try await lastRow(.pill, columns: 28, noun: "notification").text
        == "▐˅ 3 new notifications▌")
    #expect(
      try await lastRow(.pill, columns: 27, noun: "notification").text == "▐˅ 3 new▌")
    #expect(
      try await lastRow(.chip, columns: 28, noun: "notification").text
        == "3 more notifications ˅")
    #expect(
      try await lastRow(.chip, columns: 27, noun: "notification").text == "3 more ˅")
  }

  @Test
  func `a count past 999 is cut`() async throws {
    #expect(
      try await lastRow(.pill, columns: 40, count: 1_003).text == "▐˅ 999 new lines▌")
    #expect(
      try await lastRow(.pill, columns: 40, count: 1_004).text == "▐˅ 999+ new lines▌")
    #expect(
      try await lastRow(.chip, columns: 40, count: 1_004).text == "999+ more lines ˅")
  }

  @Test
  func `a view of one row shows the arrow alone, and its label says the rest`()
    async throws
  {
    let pill = try await lastRow(.pill, columns: 40, rows: 1)
    let chip = try await lastRow(.chip, columns: 40, rows: 1)

    #expect(pill == ("▐˅▌", "6 new lines, go to newest"))
    #expect(chip == ("˅", "6 more lines, page down"))
  }

  @Test
  func `the label of a tag with nothing to count says what a press does`() async throws {
    let app = PageApp(()) { _ in
      ScrollView { TextRows("a\nb\nc\nd\ne\nf") }.noun("line").scrollViewStyle(.fade)
    }
    try await run(app, rows: 4) { page in
      #expect(page.host.screen.textRows[3].contains("More ˅"))
      #expect(page.tagLabel() == "More, page down")
    }

    let opened = PageApp(LogState(ids: 0..<9)) { log($0.wrappedValue) }
    try await run(opened, rows: 4) { page in
      #expect(page.tagLabel() == nil)
      try await page.key(.up)
      #expect(page.tagLabel() == "Go to newest")
    }
  }

  @Test
  func `a press on the pill follows the end and leaves focus where it is`() async throws {
    let app = PageApp(LogState(ids: 0..<9)) { state in
      VStack(alignment: .leading, spacing: 0) {
        log(state.wrappedValue).frame(maxHeight: .lines(4))
        Input(text: "name")
      }
    }
    try await run(app, rows: 5) { page in
      let focused = page.focus()
      #expect(focused != nil)
      try await page.mouse(.scroll(.up), 2, 3)
      #expect(page.tagLabel() == "Go to newest")

      try await page.click(20, 3)

      #expect(page.host.screen.textRows[3].hasPrefix("8 GET"))
      #expect(page.tagLabel() == nil)
      app.state.ids = 0..<12
      try await page.redraw()
      #expect(page.host.screen.textRows[3].hasPrefix("11 GET"))
      #expect(page.focus() == focused)
    }
  }

  @Test
  func `a press on the chip moves down by the view less a row, at least one`()
    async throws
  {
    let app = PageApp(()) { _ in
      ScrollView { ForEach(0..<20, id: \.self) { TextRows("\($0)") } }.scrollViewStyle(
        .fade)
    }
    try await run(app, rows: 4) { page in
      try await page.click(20, 3)
      #expect(page.host.screen.textRows[0].hasPrefix("3 "))
    }
    try await run(app, rows: 1) { page in
      try await page.click(21, 0)
      #expect(page.host.screen.textRows[0].hasPrefix("1 "))
    }
  }

  @Test
  func `the wheel over the pill moves the rows under it`() async throws {
    let app = PageApp(LogState(ids: 0..<20, isPinned: false)) { log($0.wrappedValue) }
    try await run(app, rows: 4) { page in
      try await page.mouse(.scroll(.down), 20, 3)
      #expect(page.host.screen.textRows[0].hasPrefix("1 GET"))
    }
  }

  @Test(arguments: [
    TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe),
    TerminalProfile(colors: .none, theme: .probe),
  ])
  func `the pointer changes no text of a tag in ASCII or without colour`(
    terminal: TerminalProfile
  ) async throws {
    for tag in Tag.allCases {
      let app = PageApp(()) { _ in
        tag.applied(to: ScrollView { ForEach(0..<9, id: \.self) { _ in TextRows("x") } })
      }
      try await run(app, rows: 4, terminal: terminal) { page in
        let text = page.text
        #expect(try !page.grid.contains("underline"))

        try await page.mouse(.move, 19, 3)

        #expect(try page.grid.contains("underline"))
        #expect(page.text == text)
      }
    }
  }

  // MARK: - The pill beside a ring

  @Test(arguments: Ringed.allCases)
  func `a pill beside a ring leaves one blank cell before it`(host: Ringed) async throws {
    let app = PageApp(()) { _ in host.around(longLog) }
    try await run(app, columns: 60, rows: 6) { page in
      let row = try #require(page.host.screen.textRows.first { $0.contains("▐") })
      #expect(row.hasSuffix("▌ │"))
      #expect(!row.hasSuffix("▌  │"))
    }
  }

  @Test
  func `a pill beside a mark in a column of its own is flush against it`() async throws {
    let app = PageApp(()) { _ in
      Card("Log") { longLog.scrollIndicatorPlacement(.reserved) }.inset()
    }
    try await run(app, columns: 40, rows: 6) { page in
      #expect(page.host.screen.textRows[4].hasSuffix("▐˅ 5 new lines▌││"))
    }
  }

  @Test(arguments: [(23, true), (37, true), (38, false)])
  func `a press beside a ring follows the end from the pill's cells alone`(
    column: Int, follows: Bool
  ) async throws {
    let app = PageApp(()) { _ in Card("Log") { longLog }.inset() }
    try await run(app, columns: 40, rows: 6) { page in
      #expect(page.host.screen.textRows[4].hasSuffix("x▐˅ 5 new lines▌ │"))

      try await page.click(column, 4)

      #expect((page.tagLabel() == nil) == follows)
      #expect(page.host.screen.textRows[4].hasPrefix(follows ? "│8 " : "│3 "))
    }
  }

  @Test(arguments: [
    (23, "▐˅ 5 new lines▌"), (22, "▐˅ 5 new▌"), (15, "▐˅ 5 new▌"), (14, "▐˅▌"),
    (9, "▐˅▌"), (8, ""),
  ])
  func `a narrow view beside a ring counts the blank cell among its columns`(
    columns: Int, pill: String
  ) async throws {
    let app = PageApp(()) { _ in Card("") { longLog }.inset() }
    try await run(app, columns: columns, rows: 6) { page in
      let row = page.host.screen.textRows[4]
      if pill.isEmpty {
        #expect(!row.contains("▐"))
      } else {
        #expect(row.hasSuffix("x" + pill + " │") || row.hasSuffix("3" + pill + " │"))
        #expect(row.hasPrefix("│"))
      }
    }
  }

  // MARK: - Following

  @Test
  func `a view whose children all fit draws nothing else and follows whatever comes`()
    async throws
  {
    let app = PageApp(LogState(ids: 0..<0, isPinned: false)) { log($0.wrappedValue) }
    try await run(app, rows: 4) { page in
      #expect(page.text.trimmingSpaces().allSatisfy { $0 == "\n" })

      app.state.ids = 0..<4
      try await page.redraw()
      #expect(page.host.screen.textRows[3] == "3 GET /v1/orders 200")
      #expect(page.tagLabel() == nil)

      app.state.ids = 0..<9
      try await page.redraw()
      #expect(page.host.screen.textRows[3].hasPrefix("8 GET"))
      #expect(page.tagLabel() == nil)
    }
  }

  @Test
  func `only a value of following that changes moves the view`() async throws {
    let app = PageApp(LogState(ids: 0..<9)) { log($0.wrappedValue) }
    try await run(app, rows: 4) { page in
      try await page.key(.home)
      try await page.redraw()
      #expect(page.host.screen.textRows[0].hasPrefix("0 GET"))

      app.state.isPinned = false
      try await page.key(.end)
      #expect(page.host.screen.textRows[3].hasPrefix("8 GET"))

      app.state.isPinned = true
      try await page.redraw()
      try await page.key(.home)
      app.state.isPinned = false
      try await page.redraw()
      #expect(page.host.screen.textRows[0].hasPrefix("0 GET"))
      app.state.isPinned = true
      try await page.redraw()
      #expect(page.host.screen.textRows[3].hasPrefix("8 GET"))
    }
  }

  @Test
  func `a view that follows its end opens there and follows until it is moved`()
    async throws
  {
    let app = PageApp(0..<9) { ids in
      ScrollView { requests(ids.wrappedValue) }.followsEnd()
    }
    try await run(app, rows: 4) { page in
      #expect(page.host.screen.textRows[3].hasPrefix("8 GET"))

      app.state = 0..<12
      try await page.redraw()
      #expect(page.host.screen.textRows[3].hasPrefix("11 GET"))

      try await page.key(.up)
      app.state = 0..<15
      try await page.redraw()
      #expect(page.host.screen.textRows[0].hasPrefix("7 GET"))

      try await page.key(.end)
      app.state = 0..<18
      try await page.redraw()
      #expect(page.host.screen.textRows[3].hasPrefix("17 GET"))
    }
  }

  @Test
  func `a binding of following is written as the reader leaves the end and returns`()
    async throws
  {
    let app = PageApp(LogState(ids: 0..<9)) { state in
      ScrollView { requests(state.wrappedValue.ids) }.followsEnd(state.isPinned)
    }
    try await run(app, rows: 4) { page in
      #expect(page.host.screen.textRows[3].hasPrefix("8 GET"))
      app.state.ids = 0..<12
      try await page.redraw()
      #expect(page.host.screen.textRows[3].hasPrefix("11 GET"))
      #expect(app.state.isPinned)

      try await page.key(.up)
      #expect(app.state.isPinned == false)
      app.state.ids = 0..<15
      try await page.redraw()
      #expect(page.host.screen.textRows[0].hasPrefix("7 GET"))
      #expect(app.state.isPinned == false)

      app.state.isPinned = true
      try await page.redraw()
      #expect(page.host.screen.textRows[3].hasPrefix("14 GET"))
      #expect(app.state.isPinned)

      try await page.key(.up)
      try await page.key(.down)
      #expect(app.state.isPinned)
      app.state.ids = 0..<18
      try await page.redraw()
      #expect(page.host.screen.textRows[3].hasPrefix("17 GET"))

      app.state.isPinned = false
      app.state.ids = 0..<21
      try await page.redraw()
      #expect(page.host.screen.textRows[3].hasPrefix("17 GET"))
      #expect(app.state.isPinned == false)
    }
  }

  @Test
  func `a following binding that starts false waits at the start for the end`()
    async throws
  {
    let app = PageApp(LogState(ids: 0..<9, isPinned: false)) { state in
      ScrollView { requests(state.wrappedValue.ids) }.followsEnd(state.isPinned)
    }
    try await run(app, rows: 4) { page in
      app.state.ids = 0..<12
      try await page.redraw()
      #expect(page.host.screen.textRows[0].hasPrefix("0 GET"))
      #expect(app.state.isPinned == false)

      try await page.key(.end)
      #expect(app.state.isPinned)
      app.state.ids = 0..<15
      try await page.redraw()
      #expect(page.host.screen.textRows[3].hasPrefix("14 GET"))
    }
  }

  @Test
  func `a binding of following that starts false is written once content all fits`()
    async throws
  {
    let app = PageApp(LogState(ids: 0..<2, isPinned: false)) { state in
      ScrollView { requests(state.wrappedValue.ids) }.followsEnd(state.isPinned)
    }
    try await run(app, rows: 4) { page in
      #expect(app.state.isPinned)
      app.state.ids = 0..<9
      try await page.redraw()
      #expect(page.host.screen.textRows[3].hasPrefix("8 GET"))
    }
  }

  @Test
  func `a number of rows stands between the children`() async throws {
    let app = PageApp(()) { _ in ScrollView(spacing: 2) { lines(0..<3) } }
    try await run(app, columns: 12, rows: 7) { page in
      let rows = page.host.screen.textRows
      #expect(rows.indices.filter { rows[$0].hasPrefix("line") } == [0, 3, 6])
    }
  }

  @Test
  func `binding and unbinding following keeps the rows in sight`() async throws {
    let app = PageApp((isBound: true, isPinned: true)) { state in
      let log = ScrollView { requests(0..<20) }
      return state.wrappedValue.isBound
        ? log.followsEnd(
          Binding(
            get: { state.wrappedValue.isPinned },
            set: { state.wrappedValue.isPinned = $0 }))
        : log.followsEnd(.constant(false))
    }
    try await run(app, rows: 4) { page in
      try await page.key(.up)
      #expect(page.host.screen.textRows[0].hasPrefix("15 GET"))

      app.state.isBound = false
      try await page.redraw()
      #expect(page.host.screen.textRows[0].hasPrefix("15 GET"))

      app.state.isBound = true
      try await page.redraw()
      #expect(page.host.screen.textRows[0].hasPrefix("15 GET"))
    }
  }

  @Test
  func `a binding of the offset holds where the user moved and moves the view`()
    async throws
  {
    let app = PageApp(TerminalPosition(column: 0, row: 2)) { offset in
      ScrollView(offset: offset) { requests(0..<20) }
    }
    try await run(app, rows: 4) { page in
      #expect(page.host.screen.textRows[0].hasPrefix("2 GET"))

      try await page.key(.down)
      #expect(app.state.row == 3)

      app.state = TerminalPosition(column: 0, row: 9)
      try await page.redraw()
      #expect(page.host.screen.textRows[0].hasPrefix("9 GET"))
    }
  }

  // MARK: - Sizing

  @Test
  func `the view is as tall as its children up to its height`() async throws {
    let app = PageApp(2) { count in
      VStack(alignment: .leading, spacing: 0) {
        ScrollView { requests(0..<count.wrappedValue) }.frame(maxHeight: .lines(3))
        TextRows("below")
      }
    }
    try await run(app) { page in
      #expect(page.host.screen.textRows[2].hasPrefix("below"))
      app.state = 9
      try await page.redraw()
      #expect(page.host.screen.textRows[3].hasPrefix("below"))
    }
  }

  @Test
  func `a view offered no height is as tall as children short of its own`() async throws {
    let app = PageApp(()) { _ in
      ScrollView {
        ScrollView { requests(0..<2) }.frame(maxHeight: .lines(3))
        TextRows("below")
      }
    }
    try await run(app) { page in
      #expect(page.host.screen.textRows[2].hasPrefix("below"))
    }
  }

  @Test
  func `a view offered no height is still held to its own`() async throws {
    let app = PageApp(()) { _ in
      ScrollView {
        ScrollView { requests(0..<9) }.frame(maxHeight: .lines(3))
        TextRows("below")
      }
    }
    try await run(app) { page in
      #expect(page.host.screen.textRows[0] == "0 GET /v1/orders 200   █")
      #expect(page.host.screen.textRows[2] == "2 GET /v1/orders 200   │")
      #expect(page.host.screen.textRows[3].hasPrefix("below"))
    }
  }

  @Test
  func `a view of columns alone is as tall as its children and its mark`() async throws {
    let app = PageApp(()) { _ in
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(.horizontal) { TextRows("a line wider than the screen is") }
        TextRows("below")
        ScrollView(.horizontal) { TextRows("short") }
        TextRows("last")
      }
    }
    try await run(app, columns: 12, rows: 8) { page in
      #expect(page.host.screen.textRows[2] == "below")
      #expect(Array(page.host.screen.textRows[3...4]) == ["short", "last"])
    }
  }

  @Test
  func `a view of columns alone offered fewer rows than its children keeps to them`()
    async throws
  {
    let app = PageApp(()) { _ in
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(.horizontal) { requests(0..<5) }.frame(height: 3)
        ScrollView(.horizontal) { requests(0..<5) }.frame(maxHeight: 2)
        TextRows("below")
      }
    }
    try await run(app, columns: 12, rows: 8) { page in
      #expect(page.host.screen.textRows[5] == "below")
      #expect(page.host.screen.textRows[3].hasPrefix("0 GET"))
      #expect(page.host.screen.textRows[4].contains("━"))
    }
  }

  @Test
  func `a strip of one row keeps its mark above a long view`() async throws {
    let app = PageApp(()) { _ in
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(.horizontal) { TextRows("a line wider than the screen is") }
        ScrollView { lines(0..<20) }
      }
    }
    try await run(app, columns: 16, rows: 8) { page in
      #expect(page.host.screen.textRows[0].hasPrefix("a line wider"))
      #expect(page.host.screen.textRows[1].contains("━"))
      #expect(page.host.screen.textRows[2].hasPrefix("line 0"))
    }
  }

  @Test
  func `a strip of one row keeps its mark in a page that scrolls`() async throws {
    let app = PageApp(()) { _ in
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          TextRows("Title")
          ScrollView(.horizontal) { TextRows("one two three four five six") }
          lines(0..<20)
        }
      }
    }
    try await run(app, columns: 24, rows: 8) { page in
      #expect(page.host.screen.textRows[1].hasPrefix("one two three four five"))
      #expect(page.host.screen.textRows[2].contains("━"))
      #expect(page.host.screen.textRows[3].hasPrefix("line 0"))
    }
  }

  @Test
  func `children stand their gap apart, and one of no rows takes none`() async throws {
    let app = PageApp(()) { _ in
      ScrollView(spacing: .sm) {
        TextRows("one")
        TextRows("gone").frame(height: 0)
        TextRows("two")
      }
    }
    try await run(app, columns: 6, rows: 4) { page in
      #expect(page.host.screen.textRows == ["one", "", "two", ""])
    }
  }

  // MARK: - Rows that stay who they are

  @Test
  func `rows that change what they draw stay where a view that let go shows them`()
    async throws
  {
    let app = PageApp(SwitchingLog(ids: 0..<20)) { switchingLog($0.wrappedValue) }
    try await run(app, rows: 4) { page in
      try await page.key(.pageUp)
      try await page.key(.pageUp)
      let first = try #require(page.host.screen.textRows[0].split(separator: " ").first)
      let top = try #require(Int(first))
      #expect((1..<16).contains(top))

      app.state.done = [top]
      try await page.redraw()
      #expect(page.host.screen.textRows[0].hasPrefix("\(top) done"))
      #expect(page.host.screen.textRows[2].hasPrefix("\(top + 2) runs"))

      app.state.done = Set(app.state.ids)
      try await page.redraw()
      #expect(page.host.screen.textRows[0].hasPrefix("\(top) done"))
      #expect(page.host.screen.textRows[2].hasPrefix("\(top + 2) done"))
    }
  }

  @Test
  func `a row already seen that changes what it draws is no new one`() async throws {
    let app = PageApp(SwitchingLog(ids: 0..<20)) { switchingLog($0.wrappedValue) }
    try await run(app, rows: 4) { page in
      try await page.key(.pageUp)
      app.state.done = [19]
      try await page.redraw()
      #expect(page.tagLabel() == "Go to newest")

      app.state.ids = 0..<21
      try await page.redraw()
      #expect(page.tagLabel() == "1 new line, go to newest")
    }
  }

  @Test(arguments: [false, true])
  func `a log that shares its row keeps its rows, with a fraction in it or not`(
    hasFraction: Bool
  ) async throws {
    let app = PageApp(0..<20) { ids in
      HStack {
        TextRows("a").frame(width: 6)
        ScrollView {
          ForEach(ids.wrappedValue, id: \.self) { id in
            TextRows("\(id) sent").frame(maxWidth: hasFraction ? .fraction(0.9) : nil)
          }
        }
        .followsEnd()
        .noun("line")
      }
    }
    try await run(app, rows: 4) { page in
      try await page.key(.pageUp)
      let row = page.host.screen.textRows[0]
      #expect(row.contains("sent"))

      app.state = 5..<22
      try await page.redraw()
      #expect(page.host.screen.textRows[0] == row)
      #expect(page.tagLabel() == "2 new lines, go to newest")
    }
  }

  @Test
  func `each view of an element that gives several is a row of its own`() async throws {
    let app = PageApp(0..<10) { ids in
      ScrollView {
        ForEach(ids.wrappedValue, id: \.self) { id in
          TextRows("\(id) sent")
          TextRows("\(id) received")
        }
      }
      .followsEnd()
      .noun("line")
    }
    try await run(app, rows: 4) { page in
      try await page.key(.up)
      try await page.key(.up)
      #expect(page.host.screen.textRows[0].hasPrefix("7 sent"))

      app.state = 2..<12
      try await page.redraw()
      #expect(page.host.screen.textRows[0].hasPrefix("7 sent"))
      #expect(page.tagLabel() == "4 new lines, go to newest")
    }
  }

  @Test(arguments: [false, true])
  func `a view that comes or goes above another in its element moves no row`(
    comes: Bool
  ) async throws {
    let app = PageApp(comes ? [] : [14]) { (warned: Binding<Set<Int>>) in
      ScrollView {
        ForEach(0..<20, id: \.self) { id in
          if warned.wrappedValue.contains(id) {
            TextRows("warning \(id)")
          }
          TextRows("line \(id)")
        }
      }
      .followsEnd()
      .noun("line")
    }
    try await run(app, columns: 12, rows: 4) { page in
      for _ in 0..<2 {
        try await page.key(.up)
      }
      let before = page.text
      #expect(before.hasPrefix("line 14"))

      app.state = comes ? [14] : []
      try await page.redraw()
      let shown = page.host.screen.textRows.map { $0.prefix(7) }
      #expect(shown == ["line 14", "line 15", "line 16", "line 17"])
      #expect(page.tagLabel() == "Go to newest")
    }
  }

  // MARK: - In a card

  @Test(arguments: [false, true])
  func `a scroll in a card with a greatest height follows its end beside its mark`(
    isBare: Bool
  ) async throws {
    let app = PageApp(()) { _ in
      Card("Log") {
        TextRows("HEAD")
        ScrollView { lines(0..<20) }.followsEnd()
      }
      .cardStyle(isBare ? .bare : .automatic)
      .frame(maxHeight: .lines(7))
    }
    try await run(app, columns: 20, rows: 12) { page in
      let rows = page.host.screen.textRows
      let last = isBare ? 6 : 5
      #expect(rows[1].contains("HEAD"))
      #expect(rows[last].contains("line 19"))
      #expect(rows[last].contains("█"))
      #expect(rows[7].allSatisfy { $0 == " " })
    }
  }

  @Test
  func `a card between two lines of a stack gives its scroll the rows left`()
    async throws
  {
    let app = PageApp(()) { _ in
      VStack(alignment: .leading, spacing: 0) {
        TextRows("HEAD")
        Card("Log") { ScrollView { lines(0..<20) }.followsEnd() }
        TextRows("FOOT")
      }
    }
    try await run(app, columns: 20, rows: 8) { page in
      assertInlineSnapshot(of: page.text, as: .lines) {
        """
        HEAD
        ╭─ Log ────────────╮
        │ line 16          │
        │ line 17          │
        │ line 18          │
        │ line 19          █
        ╰──────────────────╯
        FOOT
        """
      }
    }
  }

  @Test
  func `a card in a pane of a split view gives its scroll the pane's rows`()
    async throws
  {
    let app = PageApp(()) { _ in
      SplitView(
        axis: .constant(.horizontal),
        panes: .constant([
          SplitViewPane(id: "left", sizing: .init(ideal: 14)),
          SplitViewPane(id: "right", sizing: .init(ideal: 14)),
        ])
      ) {
        Card("Log") { ScrollView { lines(0..<20) }.followsEnd() }
        TextRows("right")
      }
    }
    try await run(app, columns: 30, rows: 8) { page in
      let rows = page.host.screen.textRows
      #expect(rows[2].contains("line 16"))
      #expect(rows[5].contains("line 19"))
      #expect(rows[5].contains("█"))
      #expect(rows[6].contains("╰"))
      #expect(rows[7].hasPrefix("╰"))
    }
  }

  @Test
  func `a card given no height is as tall as the scroll in it`() async throws {
    let app = PageApp(()) { _ in
      ScrollView { Card("Log") { ScrollView { lines(0..<20) }.followsEnd() } }
    }
    try await run(app, columns: 20, rows: 6) { page in
      #expect(page.host.screen.textRows[1].contains("line 0 "))
      try await page.key(.end)
      #expect(page.host.screen.textRows[4].contains("line 19"))
      #expect(page.host.screen.textRows[5].hasPrefix("╰"))
    }
  }

  @Test
  func `a card with rows to spare is as tall as its content`() async throws {
    let app = PageApp(()) { _ in
      VStack(alignment: .leading, spacing: 0) {
        Card("Log") { ScrollView { lines(0..<2) }.frame(minHeight: .fraction(1)) }
        TextRows("FOOT")
      }
    }
    try await run(app, columns: 20, rows: 8) { page in
      #expect(page.host.screen.textRows[4].hasPrefix("FOOT"))
    }
  }

  // MARK: - In a column

  @Test
  func `a stuck scroll under a head in a column takes the rows left and follows its end`()
    async throws
  {
    for grows in [false, true] {
      let app = PageApp(()) { _ in
        VStack {
          TextRows("HEAD")
          ScrollView { lines(0..<20) }.followsEnd().grow(grows ? 1 : 0)
        }
        .frame(height: 5)
      }
      try await run(app, columns: 12, rows: 5) { page in
        let rows = page.host.screen.textRows
        #expect(rows[0] == "HEAD")
        #expect(rows[1].hasPrefix("line 16"))
        #expect(rows[4].hasPrefix("line 19"))
        #expect(rows[4].hasSuffix("█"))
      }
    }
  }

  @Test
  func `a scroll view under a head in a column takes the rows left`() async throws {
    let app = PageApp(()) { _ in
      VStack {
        TextRows("HEAD")
        ScrollView { VStack(alignment: .leading, spacing: 0) { lines(0..<20) } }
        TextRows("FOOT")
      }
      .frame(height: 5)
    }
    try await run(app, columns: 12, rows: 5) { page in
      #expect(page.host.screen.textRows[0] == "HEAD")
      #expect(page.host.screen.textRows[1].hasPrefix("line 0"))
      #expect(page.host.screen.textRows[4] == "FOOT")

      try await page.key(.end)
      #expect(page.host.screen.textRows[3].hasPrefix("line 19"))
    }
  }

  // MARK: - Props and cost

  @Test
  func `a tone set on a scroll does not reach its children`() async throws {
    func badge(isToned: Bool) async throws -> String {
      let app = PageApp(()) { _ in
        ScrollView { Badge("new") }.tone(isToned ? .error : nil)
      }
      var grid = ""
      try await run(app, columns: 8, rows: 2) { grid = try $0.grid }
      return grid
    }
    let toned = try await badge(isToned: true)
    let plain = try await badge(isToned: false)
    #expect(toned == plain)
  }

  @Test
  func `the height of a scroll does not bound a scroll in it`() async throws {
    let app = PageApp(()) { _ in
      ScrollView {
        ScrollView { lines(0..<9) }
        TextRows("below")
      }
      .frame(maxHeight: .lines(4))
    }
    try await run(app, columns: 12, rows: 6) { page in
      try await page.key(.end)
      #expect(page.host.screen.textRows[0] == "line 6     │")
      #expect(page.host.screen.textRows[3] == "below      █")
    }
  }

  @Test(arguments: Tag.allCases)
  func `a long log that did not change is neither measured nor placed`(tag: Tag) {
    let graph = ViewGraph(
      root: { tag.applied(to: ScrollView { requests(0..<5_000) }) },
      size: TerminalSize(columns: 24, rows: 6))
    graph.layoutIfNeeded()

    graph.update()
    graph.layoutIfNeeded()

    #expect(graph.statistics.measurements == 0)
    #expect(graph.statistics.placements == 0)
  }

  @Test
  func `an empty noun is no noun`() async throws {
    let pill = try await lastRow(.pill, columns: 40, noun: "")
    #expect(pill.text == "▐˅ 3 new▌")
    #expect(pill.label == "3 new, go to newest")
  }

  @Test
  func `a scroll in the box of a picker's preview puts its mark on the box`() async throws
  {
    let app = PageApp(()) { _ in
      SearchPanelControl(items: [SearchPanelRow("one", id: "one")], selection: "one") {
        Box { ScrollView { lines(0..<20) } }.frame(height: 6)
      }
      .preview(.side)
    }
    try await run(app, columns: 100, rows: 20) { page in
      let row = try #require(page.host.screen.textRows.first { $0.contains("line 0") })
      #expect(row.split(separator: " ") == ["│", "│", "line", "0", "█", "│"])
    }
  }

  @Test
  func `a divider and a spacer in a scroll follow its column, in a row too`() {
    let page = ScrollView {
      TextRows("A")
      Divider()
      TextRows("B")
      Spacer(minLength: 2)
      TextRows("C")
    }

    assertInlineSnapshot(of: drawnText(page, columns: 3, rows: 6), as: .lines) {
      """
      A
      ───
      B


      C
      """
    }
    assertInlineSnapshot(
      of: drawnText(HStack { page }, columns: 3, rows: 6), as: .lines
    ) {
      """
      A
      ───
      B


      C
      """
    }
  }
}

extension String {
  fileprivate func trimmingSpaces() -> String {
    String(drop { $0 == " " }.reversed().drop { $0 == " " }.reversed())
  }
}
