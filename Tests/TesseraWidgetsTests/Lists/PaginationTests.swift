@_spi(Kinds) import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

// MARK: - The page's stacks

extension PaginationControl {
  /// This pagination with a program that hears it, so it takes focus and its chip is pressable.
  @MainActor
  fileprivate func heard() -> PaginationControl {
    onChange { _ in }.onMore {}
  }
}

/// A table's foot in the states of the `range` fence.
@MainActor
private func rangeStack() -> some View {
  VStack(spacing: .none) {
    PaginationControl(page: 2, total: 312, size: 12, label: "rows").heard()
    PaginationControl(page: 1, total: 312, size: 12, label: "rows").heard()
    PaginationControl(page: 26, total: 312, size: 12, label: "rows").heard()
    PaginationControl(page: 1, total: 3, size: 25, label: "deployments").heard()
    PaginationControl(page: 9_000, total: 1_048_576, size: 50, label: "rows").heard()
    PaginationControl(page: 3, pages: 26).heard()
    PaginationControl(page: 4, total: 312, size: 12, label: "rows").loading().heard()
    PaginationControl(total: 0, size: 25, label: "rows").heard()
  }
}

/// The page strips of the `pages` fence.
@MainActor
private func pagesStack() -> some View {
  VStack(spacing: .none) {
    PaginationControl(page: 1, pages: 26).heard().paginationStyle(.pages)
    PaginationControl(page: 3, pages: 26).heard().paginationStyle(.pages)
    PaginationControl(page: 13, pages: 26).heard().paginationStyle(.pages)
    PaginationControl(page: 26, pages: 26).heard().paginationStyle(.pages)
    PaginationControl(page: 2, pages: 3).heard().paginationStyle(.pages)
    PaginationControl(page: 1, pages: 1).heard().paginationStyle(.pages)
    PaginationControl(page: 263, total: 1_048_576, size: 2_000).heard().paginationStyle(
      .pages)
    PaginationControl(page: 13, pages: 26).loading().heard().paginationStyle(.pages)
  }
}

/// The more rows of the `more` fence, a row apart.
@MainActor
private func moreStack() -> some View {
  VStack(spacing: .sm) {
    PaginationControl(page: 1, total: 312, size: 50, label: "commits").more().heard()
    PaginationControl(page: 6, total: 312, size: 50, label: "commits").more().heard()
    PaginationControl(page: 7, total: 312, size: 50, label: "commits").more().heard()
    PaginationControl(page: 2, pages: 5).more().heard()
    PaginationControl(size: 100, label: "events").more().heard()
    PaginationControl(page: 9_000, total: 1_048_576, size: 50, label: "rows").more()
      .heard()
  }
}

/// The two more rows of the ASCII fence: the first page and the end.
@MainActor
private func moreASCIIStack() -> some View {
  VStack(spacing: .sm) {
    PaginationControl(page: 1, total: 312, size: 50, label: "commits").more().heard()
    PaginationControl(page: 7, total: 312, size: 50, label: "commits").more().heard()
  }
}

@MainActor
private func loadingRow(page: Int, loading: Bool) -> some View {
  PaginationControl(page: page, total: 312, size: 50, label: "commits").more().heard()
    .loading(
      loading
    )
}

@MainActor
private func previewStack() -> some View {
  VStack(spacing: .sm) {
    PaginationControl(page: 2, total: 312, size: 12, label: "rows").heard()
    PaginationControl(page: 3, total: 312, size: 12).heard().paginationStyle(.pages)
    PaginationControl(page: 1, total: 312, size: 50, label: "commits").more().heard()
  }
}

// MARK: - A program that owns the page

/// A pagination the program drives: it holds `page` and `isLoading`, and records every page and
/// every ask for more that the pagination sent.
@MainActor
private enum PaginationLook {
  case more
  case pages
  case range
}

private final class PaginationApp: @MainActor Application {
  var page: Int
  var isLoading = false
  var asked: [Int] = []
  var askedMore = 0
  let look: PaginationLook

  var body: some View {
    pagination
      .onChange {
        self.asked.append($0)
        self.page = $0
      }
      .onMore {
        self.askedMore += 1
      }
      .paginationStyle(look == .pages ? .pages : .automatic)
  }

  private var pagination: PaginationControl {
    switch look {
    case .more:
      PaginationControl(page: page, total: 312, size: 50, label: "commits")
        .more().loading(isLoading)
    case .pages:
      PaginationControl(page: page, pages: 26).loading(isLoading)
    case .range:
      PaginationControl(page: page, total: 312, size: 12, label: "rows").loading(
        isLoading)
    }
  }

  init(page: Int, look: PaginationLook) {
    self.page = page
    self.look = look
  }

  func apply(_ event: InputEvent) {}
}

/// An application whose root view is `root`.
@MainActor
private final class PaginationViewApp<Root: View>: @MainActor Application {
  private let root: Root

  var body: some View { root }

  init(_ root: Root) {
    self.root = root
  }

  func apply(_ event: InputEvent) {}
}

/// A list of 40 whose second page is its last, under another pagination unless
/// `onlyMore`.
private final class LastItemsApp: @MainActor Application {
  var page = 1
  let onlyMore: Bool

  var body: some View {
    VStack(spacing: .none) {
      if !onlyMore {
        PaginationControl(page: 1, pages: 3).onChange { _ in }
      }
      PaginationControl(page: page, total: 40, size: 20).more().onMore {
        self.page = 2
      }
    }
  }

  init(onlyMore: Bool = false) {
    self.onlyMore = onlyMore
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func paginationNode(in graph: ViewGraph) throws -> NodeDiagnostics {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.role == "pager" })
}

/// The page the pagination states in the frame the graph emitted.
@MainActor
private func framedPage(in graph: ViewGraph) throws -> Int? {
  guard
    case .integer(let page)? = try paginationNode(in: graph).viewDescription?.props[
      "page"]
  else {
    return nil
  }
  return page
}

@MainActor
private func makeGraph(for app: PaginationApp, columns: Int = 80, rows: Int = 2)
  -> ViewGraph
{
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

private func change(_ page: Int) -> DescribedEvent {
  DescribedEvent(name: "change", value: .integer(page))
}

private let more = DescribedEvent(name: "action", value: .string("more"))

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Pagination kind` {
  // MARK: The page's wireframes

  @Test(arguments: [("range-80", 80), ("range-40", 40)])
  func `the range state is the page's wireframe`(id: String, columns: Int) async throws {
    let difference = try await listDifference(
      kind: "pager", id: id, columns: columns
    ) { rangeStack() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("pages-80", 80), ("pages-40", 40)])
  func `the pages state is the page's wireframe`(id: String, columns: Int) async throws {
    let difference = try await listDifference(
      kind: "pager", id: id, columns: columns
    ) { pagesStack() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("more-80", 80), ("more-40", 40)])
  func `the more state is the page's wireframe`(id: String, columns: Int) async throws {
    let difference = try await listDifference(
      kind: "pager", id: id, columns: columns
    ) { moreStack() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [
    ("more-load-80", 80, 1, false), ("more-load-40", 40, 1, false),
    ("more-load-step-1-80", 80, 2, true), ("more-load-step-1-40", 40, 2, true),
    ("more-load-step-2-80", 80, 2, false), ("more-load-step-2-40", 40, 2, false),
  ])
  func `the more row asking and loading is the page's wireframe`(
    id: String, columns: Int, page: Int, loading: Bool
  ) async throws {
    let difference = try await listDifference(
      kind: "pager", id: id, columns: columns
    ) { loadingRow(page: page, loading: loading) }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("preview-80", 80), ("preview-40", 40)])
  func `the preview is the page's wireframe`(id: String, columns: Int) async throws {
    let difference = try await listDifference(
      kind: "pager", id: id, columns: columns
    ) { previewStack() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [
    ("range-ascii-40", 0), ("pages-ascii-40", 1), ("more-ascii-40", 2),
  ])
  func `the states in ASCII are the page's wireframes`(id: String, which: Int)
    async throws
  {
    let difference: String?
    switch which {
    case 0:
      difference = try await listDifference(
        kind: "pager", id: id, columns: 40, profile: listProbeASCII
      ) { rangeStack() }
    case 1:
      difference = try await listDifference(
        kind: "pager", id: id, columns: 40, profile: listProbeASCII
      ) { pagesStack() }
    default:
      difference = try await listDifference(
        kind: "pager", id: id, columns: 40, profile: listProbeASCII
      ) { moreASCIIStack() }
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  // MARK: Colour degradation

  @Test
  func `without colour the current page keeps its caps and turns reverse`() async throws {
    let screen = try await listScreen(
      of: {
        PaginationViewApp(PaginationControl(page: 13, pages: 26).paginationStyle(.pages))
      },
      columns: 40,
      rows: 1, profile: listNoColour)
    let grid = try screen.styledGridText()

    #expect(screen.textRows[0].hasPrefix("‹   1   …  12 ▐13▌ 14"))
    #expect(grid.contains("reverse"))
  }

  @Test
  func `without colour an arrow at a bound is dim`() async throws {
    let screen = try await listScreen(
      of: {
        PaginationViewApp(PaginationControl(page: 1, total: 312, size: 12, label: "rows"))
      },
      columns: 40, rows: 1, profile: listNoColour)
    let grid = try screen.styledGridText()

    #expect(grid.contains("dim"))
  }

  // MARK: The current page

  @Test
  func `the tint look draws the current page in the accent tint, not solid`() async throws
  {
    var looks = KindLooks()
    looks.pagerCurrent = .tint
    // A field above takes the focus, which would draw the current page its own way.
    let solid = try await listScreen(
      of: {
        PaginationViewApp(
          VStack(spacing: .none) {
            Input(text: "")
            PaginationControl(page: 13, pages: 26).paginationStyle(.pages)
          })
      }, columns: 40, rows: 2)
    let tint = try await listScreen(
      of: {
        PaginationViewApp(
          VStack(spacing: .none) {
            Input(text: "")
            PaginationControl(page: 13, pages: 26).paginationStyle(.pages)
          }
          .environment(\.kindLooks, looks))
      }, columns: 40, rows: 2)

    #expect(tint.textRows == solid.textRows)
    #expect(try tint.styledGridText() != solid.styledGridText())
    #expect(try solid.styledGridText().contains("bg=accent"))
    #expect(try !tint.styledGridText().contains("bg=accent"))
  }

  @Test
  func `a page outside the pages is drawn as the nearest one`()
    async throws
  {
    let screen = try await listScreen(
      of: {
        PaginationViewApp(
          VStack(spacing: .none) {
            PaginationControl(page: 9, pages: 4)
            PaginationControl(page: 0, total: 12, size: 4, label: "rows")
          })
      }, columns: 40, rows: 2)

    #expect(screen.textRows[0].hasPrefix("Page 4 of 4"))
    #expect(screen.textRows[1].hasPrefix("1–4 of 12 rows"))
  }

  @Test
  func
    `a pagination nothing hears takes no focus, so its keys go on to the views around`()
    async throws
  {
    let pagination = PaginationControl(page: 2, pages: 4)

    #expect(!pagination.takesFocus)
    #expect(pagination.keyBindings.isEmpty)
    #expect(pagination.pointerEvents.isEmpty)
    #expect(pagination.receive(change(3)) == .ignored)
    #expect(pagination.more().receive(more) == .ignored)
  }

  // MARK: The slots of a strip

  @Test
  func `a strip shows every page up to seven and seven slots beyond`() {
    func slots(_ page: Int, of pages: Int) -> [PaginationFigures.Slot] {
      PaginationFigures(
        variant: .pages, page: page, pages: pages, total: nil, size: nil, label: nil,
        isLoading: false, words: Wording().pagination
      ).slots
    }

    #expect(slots(2, of: 3) == [.page(1), .page(2), .page(3)])
    #expect(slots(4, of: 7).count == 7)
    #expect(slots(1, of: 8) == [1, 2, 3, 4, 5].map { .page($0) } + [.gap, .page(8)])
    #expect(slots(4, of: 8) == [1, 2, 3, 4, 5].map { .page($0) } + [.gap, .page(8)])
    #expect(
      slots(5, of: 8) == [.page(1), .gap] + [4, 5, 6, 7, 8].map { .page($0) })
    #expect(
      slots(13, of: 26)
        == [.page(1), .gap, .page(12), .page(13), .page(14), .gap, .page(26)])
    #expect(
      slots(23, of: 26) == [.page(1), .gap] + [22, 23, 24, 25, 26].map { .page($0) })
    #expect(slots(26, of: 26).count == 7)
  }

  @Test
  func `a page size below one is not given, and a negative total is none`() {
    let unsized = PaginationControl(page: 3, total: 40, size: 0).heard().figures
    #expect(unsized.pageCount == nil)
    #expect(unsized.rangeText(in: .unicode) == "Page 3")

    let empty = PaginationControl(page: 3, total: -40, size: 10).heard()
    #expect(empty.figures.pageCount == 0)
    #expect(empty.figures.rangeText(in: .unicode) == "0 of 0")
    #expect(!empty.takesFocus)
  }

  @Test
  func `the largest numbers count without overflowing`() {
    let full = PaginationControl(page: .max, total: .max, size: 10).heard()
    #expect(full.figures.pageCount == .max / 10 + 1)
    #expect(
      full.figures.rangeText(in: .unicode).hasSuffix("of 9,223,372,036,854,775,807"))
    #expect(!full.declaredKeys.isEmpty)

    let pages = PaginationControl(page: .max, pages: .max, total: 40, size: 10).heard()
    #expect(pages.figures.rangeText(in: .unicode) == "40–40 of 40")

    let endless = PaginationControl(page: .max).heard()
    #expect(endless.declaredKeys.map(\.key).contains(KeyPattern(.left)))
    #expect(!endless.declaredKeys.map(\.key).contains(KeyPattern(.right)))
  }

  @Test
  func `counts are grouped by thousands`() {
    #expect(Wording.grouped(0, by: ",") == "0")
    #expect(Wording.grouped(999, by: ",") == "999")
    #expect(Wording.grouped(1_000, by: ",") == "1,000")
    #expect(Wording.grouped(1_048_576, by: ",") == "1,048,576")
    #expect(Wording.grouped(598_576, by: ",") == "598,576")
  }

  @Test
  func `the pages a chip has left are grouped by thousands`() {
    #expect(Wording().pagination.pagesLeft(1_200) == "1,200 pages left")
    #expect(Wording().pagination.pagesLeft(1) == "1 page left")
  }

  // MARK: Pointer and described events end in equal models

  @Test
  func `clicks on a strip and the events they send end in equal models`() throws {
    let byClick = PaginationApp(page: 3, look: .pages)
    let clickGraph = makeGraph(for: byClick, rows: 1)
    let byEvent = PaginationApp(page: 3, look: .pages)
    let eventGraph = makeGraph(for: byEvent, rows: 1)
    let pagination = try paginationNode(in: eventGraph)

    // Page 3 of 26: slots of four cells from column 2, then the arrow at column 31.
    let clicks = [
      listClick(column: 19, row: 0),  // the page 5 slot
      listClick(column: 31, row: 0),  // the arrow after
      listClick(column: 0, row: 0),  // the arrow before
      listClick(column: 28, row: 0),  // page 26
    ]
    var clickFrames: [Int?] = []
    for click in clicks {
      Step.run(byClick, graph: clickGraph, event: click, isolation: MainActor.shared)
      clickFrames.append(try framedPage(in: clickGraph))
    }
    var eventFrames: [Int?] = []
    for page in [5, 6, 5, 26] {
      try Step.deliver(
        change(page), to: pagination.identity, graph: eventGraph,
        isolation: MainActor.shared)
      eventFrames.append(try framedPage(in: eventGraph))
    }

    #expect(byClick.page == 26)
    #expect(byClick.page == byEvent.page)
    #expect(byClick.asked == [5, 6, 5, 26])
    #expect(byClick.asked == byEvent.asked)
    #expect(clickFrames == [5, 6, 5, 26])
    #expect(clickFrames == eventFrames)
  }

  @Test
  func `clicks on the arrows of a range row send the pages before and after`() throws {
    let app = PaginationApp(page: 2, look: .range)
    let graph = makeGraph(for: app, rows: 1)

    // The arrows are at the right edge: columns 77 and 79 of 80.
    Step.run(
      app, graph: graph, event: listClick(column: 79, row: 0), isolation: MainActor.shared
    )
    Step.run(
      app, graph: graph, event: listClick(column: 77, row: 0), isolation: MainActor.shared
    )
    Step.run(
      app, graph: graph, event: listClick(column: 77, row: 0), isolation: MainActor.shared
    )
    let between = Step.run(
      app, graph: graph, event: listClick(column: 78, row: 0), isolation: MainActor.shared
    )

    #expect(app.asked == [3, 2, 1])
    #expect(between == .ignored)
    #expect(try framedPage(in: graph) == 1)
  }

  @Test
  func `a click on the chip asks for more, and while it loads nothing is asked`() throws {
    let app = PaginationApp(page: 1, look: .more)
    let graph = makeGraph(for: app)

    let first = Step.run(
      app, graph: graph, event: listClick(column: 30, row: 1), isolation: MainActor.shared
    )
    app.isLoading = true
    let graphLoading = makeGraph(for: app)
    let whileLoading = Step.run(
      app, graph: graphLoading, event: listClick(column: 30, row: 1),
      isolation: MainActor.shared)
    app.isLoading = false
    app.page = 2
    let done = makeGraph(for: app)
    let again = Step.run(
      app, graph: done, event: listClick(column: 30, row: 1), isolation: MainActor.shared)
    let hairline = Step.run(
      app, graph: done, event: listClick(column: 30, row: 0), isolation: MainActor.shared)
    let aside = Step.run(
      app, graph: done, event: listClick(column: 5, row: 1), isolation: MainActor.shared)

    #expect(first == .handled)
    #expect(whileLoading == .ignored)
    #expect(again == .handled)
    #expect(hairline == .ignored)
    #expect(aside == .ignored)
    #expect(app.askedMore == 2)
  }

  @Test
  func `the chip's described event and a click on it are the same`() throws {
    let pagination = PaginationControl(page: 1, total: 312, size: 50, label: "commits")
      .more()
    let size = TerminalSize(columns: 80, rows: 2)
    func press(_ column: Int, _ row: Int) -> PointerEvent {
      PointerEvent(
        kind: .press(.left), position: TerminalPosition(column: column, row: row),
        size: size, charset: .unicode)
    }

    // The line is 35 cells from column 22: the chip fills columns 22 to 45.
    #expect(pagination.describedEvent(for: press(22, 1)) == more)
    #expect(pagination.describedEvent(for: press(45, 1)) == more)
    #expect(pagination.describedEvent(for: press(46, 1)) == nil)
    #expect(pagination.describedEvent(for: press(21, 1)) == nil)
    #expect(pagination.describedEvent(for: press(30, 0)) == nil)
  }

  @Test
  func `a pagination at a bound or past the last page sends nothing`() throws {
    let first = PaginationControl(page: 1, pages: 26).holding(\.paginationStyle, .pages)
    let last = PaginationControl(page: 26, pages: 26).holding(\.paginationStyle, .pages)
    let done = PaginationControl(page: 7, total: 312, size: 50, label: "commits").more()
    let size = TerminalSize(columns: 80, rows: 2)
    func press(_ column: Int, _ row: Int) -> PointerEvent {
      PointerEvent(
        kind: .press(.left), position: TerminalPosition(column: column, row: row),
        size: size, charset: .unicode)
    }

    #expect(first.describedEvent(for: press(0, 0)) == nil)
    #expect(first.describedEvent(for: press(31, 0)) == change(2))
    #expect(first.describedEvent(for: press(5, 0)) == nil)
    #expect(last.describedEvent(for: press(31, 0)) == nil)
    #expect(last.describedEvent(for: press(0, 0)) == change(25))
    #expect(done.describedEvent(for: press(40, 1)) == nil)
  }

  @Test
  func `an event for a page the pagination does not have is ignored`() {
    let app = PaginationApp(page: 3, look: .pages)
    let graph = makeGraph(for: app, rows: 1)

    for page in [0, 27, -1] {
      let result = try? Step.deliver(
        change(page), to: paginationNode(in: graph).identity, graph: graph,
        isolation: MainActor.shared)
      #expect(result == .ignored)
    }
    #expect(app.asked.isEmpty)
  }

  // MARK: Keys

  @Test(arguments: [PaginationLook.pages, .range])
  private func `a focused pagination turns pages and goes to the ends by key`(
    look: PaginationLook
  ) {
    let app = PaginationApp(page: 3, look: look)
    let graph = makeGraph(for: app, rows: 1)
    func send(_ code: KeyCode) -> EventDisposition {
      Step.run(
        app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
    }
    _ = send(.tab)
    for code in [
      KeyCode.right, .character("l"), .left, .character("h"), .home, .end,
      .character("g"), .character("G"),
    ] {
      #expect(send(code) == .handled)
    }

    // 312 rows, 12 a page, end at page 26.
    #expect(app.asked == [4, 5, 4, 3, 1, 26, 1, 26])
  }

  @Test
  func `a key that cannot turn the page goes on`() {
    let app = PaginationApp(page: 1, look: .pages)
    let graph = makeGraph(for: app, rows: 1)
    func send(_ code: KeyCode) -> EventDisposition {
      Step.run(
        app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
    }
    _ = send(.tab)

    #expect(send(.left) == .ignored)
    #expect(send(.character("h")) == .ignored)
    #expect(send(.home) == .ignored)
    #expect(app.asked.isEmpty)
  }

  @Test
  func `Enter and Space press the chip of a more row, unless a load is under way`() {
    let app = PaginationApp(page: 1, look: .more)
    let graph = makeGraph(for: app)
    func send(_ code: KeyCode) -> EventDisposition {
      Step.run(
        app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
    }
    _ = send(.tab)

    #expect(send(.enter) == .handled)
    #expect(send(.character(" ")) == .handled)
    app.isLoading = true
    graph.update()
    #expect(send(.enter) == .ignored)
    #expect(app.askedMore == 2)
  }

  @Test
  func `a pagination with nothing to press takes no key from the focused view`() {
    var asked: [String] = []
    // The pagination with focus is on its last page, so it passes these keys on.
    let app = PaginationViewApp(
      VStack(spacing: .none) {
        PaginationControl(page: 26, pages: 26)
        PaginationControl(page: 2, total: 40, size: 20).more().onMore {
          asked.append("more")
        }
        PaginationControl(page: 1, pages: 1).onChange { asked.append("page \($0)") }
      })
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 80, rows: 6))
    graph.layoutIfNeeded()
    func send(_ code: KeyCode) -> EventDisposition {
      Step.run(
        app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
    }
    _ = send(.tab)

    for code in [KeyCode.enter, .character(" "), .right] {
      #expect(send(code) == .ignored)
    }
    #expect(asked.isEmpty)
  }

  @Test
  func `a chip that loads the last items keeps focus until the reader moves on`()
    throws
  {
    let app = LastItemsApp()
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 40, rows: 3))
    graph.layoutIfNeeded()
    let pagers = graph.diagnostics.nodes.filter { $0.viewDescription?.role == "pager" }
    let other = try #require(pagers.first).identity
    let more = try #require(pagers.last).identity
    func send(_ code: KeyCode) -> EventDisposition {
      let disposition = Step.run(
        app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
      graph.update()
      return disposition
    }
    _ = send(.tab)
    #expect(graph.focusedIdentity == more)

    #expect(send(.enter) == .handled)

    #expect(app.page == 2)
    #expect(graph.focusedIdentity == more)
    for code in [KeyCode.enter, .character(" "), .right] {
      #expect(send(code) == .ignored)
    }
    _ = send(.tab)
    #expect(graph.focusedIdentity == other)
    _ = send(.tab)
    #expect(graph.focusedIdentity == other)
  }

  @Test
  func `a focused note that everything is shown draws the focus`() async throws {
    let screen = try await listScreen(
      of: { LastItemsApp(onlyMore: true) }, columns: 40, rows: 2,
      profile: listNoColour, keys: [.key(Key(code: .enter))])

    #expect(screen.textRows[1].contains("All 40 shown"))
    #expect(try screen.styledGridText().contains("reverse"))
  }

  @Test
  func `a more row with everything shown asks for no more`() {
    var asked = 0
    let pagination = PaginationControl(page: 2, total: 40, size: 20).more().onMore {
      asked += 1
    }

    #expect(pagination.receive(more) == .ignored)
    #expect(asked == 0)
  }

  @Test
  func `a pagination declares only the arrows that can turn the page`() {
    func arrows(page: Int) -> [KeyPattern] {
      PaginationControl(page: page, pages: 3).heard().declaredKeys.map(\.key).filter {
        $0 == KeyPattern(.left) || $0 == KeyPattern(.right)
      }
    }

    #expect(arrows(page: 1) == [KeyPattern(.right)])
    #expect(arrows(page: 2) == [KeyPattern(.left), KeyPattern(.right)])
    #expect(arrows(page: 3) == [KeyPattern(.left)])
  }

  @Test
  func `only a pagination with something to press takes focus`() {
    #expect(PaginationControl(page: 1, pages: 2).heard().takesFocus)
    #expect(PaginationControl(page: 4).heard().takesFocus)
    #expect(!PaginationControl(page: 1, pages: 1).heard().takesFocus)
    #expect(!PaginationControl(page: 1, total: 3, size: 25).heard().takesFocus)
    #expect(
      PaginationControl(page: 1, total: 312, size: 50).more().loading().heard().takesFocus
    )
    #expect(!PaginationControl(page: 7, total: 312, size: 50).more().heard().takesFocus)
  }

  @Test
  func `a focused strip underlines its current page number`() {
    let app = PaginationApp(page: 3, look: .pages)
    let graph = makeGraph(for: app, rows: 1)
    func currentStyle() -> Style {
      var buffer = Buffer(size: TerminalSize(columns: 80, rows: 1))
      var cursor: TerminalPosition?
      withUnsafeMutablePointer(to: &buffer) { buffer in
        withUnsafeMutablePointer(to: &cursor) { cursor in
          graph.render(into: Frame(buffer: buffer, cursorPosition: cursor))
        }
      }
      // The number 3 stands in the third slot, each four cells from column 2.
      return buffer[0, 12].style
    }

    // The only stop on the screen starts with the focus.
    _ = Step.run(
      app, graph: graph, event: .key(Key(code: .tab)), isolation: MainActor.shared)

    #expect(currentStyle().underlineStyle == .single)
  }
}

@MainActor
private final class BoundPagesApp: @MainActor Application {
  var page = 2
  var isConstant = false
  var heard: [Int] = []

  var body: some View {
    Pagination(
      page: isConstant
        ? .constant(page) : Binding(get: { self.page }, set: { self.page = $0 }),
      pages: 3
    )
    .onChange { self.heard.append($0) }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite
struct `A bound pagination` {
  private func press(_ code: KeyCode, in app: BoundPagesApp, graph: ViewGraph) {
    Step.run(
      app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
    graph.update()
  }

  private func makeGraph(for app: BoundPagesApp) -> ViewGraph {
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 40, rows: 1))
    graph.layoutIfNeeded()
    return graph
  }

  @Test
  func `a key writes the page to the binding, then reports it`() {
    let app = BoundPagesApp()
    let graph = makeGraph(for: app)

    press(.tab, in: app, graph: graph)
    press(.right, in: app, graph: graph)
    press(.right, in: app, graph: graph)
    press(.left, in: app, graph: graph)

    #expect(app.page == 2)
    #expect(app.heard == [3, 2])
  }

  @Test
  func `a constant binding is read only, whatever hears it`() {
    let app = BoundPagesApp()
    app.isConstant = true
    let graph = makeGraph(for: app)

    press(.tab, in: app, graph: graph)
    press(.right, in: app, graph: graph)

    #expect(app.page == 2)
    #expect(app.heard.isEmpty)
  }

  @Test
  func `the chip of a constant binding still asks for more`() {
    var asked = 0
    let app = PaginationViewApp(
      Pagination(page: .constant(2), total: 40, pageSize: 10).more().onMore { asked += 1 }
    )
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 40, rows: 2))
    graph.layoutIfNeeded()

    for code in [KeyCode.tab, .enter] {
      Step.run(
        app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
      graph.update()
    }

    #expect(asked == 1)
  }
}
