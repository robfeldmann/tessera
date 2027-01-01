import InlineSnapshotTesting
import SnapshotTesting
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

private func span(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  TextSpan(text, tokens: tokens)
}

/// A surface of `columns` by `rows` that stacks `content` with no gaps, in ASCII, whose
/// shades tell the light apart by glyph alone.
@MainActor
private func asciiGraph<Content: View>(
  columns: Int, rows: Int, @ViewBuilder _ content: @escaping @MainActor () -> Content
) -> ViewGraph {
  ViewGraph(
    root: {
      VStack(alignment: .leading, spacing: 0) { content() }
        .environment(\.charset, .ascii)
    },
    size: TerminalSize(columns: columns, rows: rows))
}

/// The text of `graph` after its clock reaches `milliseconds`.
@MainActor
private func text(of graph: ViewGraph, at milliseconds: Int, columns: Int, rows: Int)
  -> String
{
  _ = graph.advance(to: .milliseconds(milliseconds))
  graph.layoutIfNeeded()
  return drawnText(of: graph, columns: columns, rows: rows)
}

/// The first row of `graph`, 20 cells, after its clock reaches `milliseconds`.
@MainActor
private func cells(of graph: ViewGraph, at milliseconds: Int) -> [Cell] {
  _ = graph.advance(to: .milliseconds(milliseconds))
  graph.layoutIfNeeded()
  var buffer = Buffer(size: TerminalSize(columns: 20, rows: 1))
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<20).map { buffer[0, $0] }
}

private final class ShownApp<Content: View>: @MainActor Application {
  let body: Content

  init(_ body: Content) {
    self.body = body
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private final class ShownScreen {
  var screen: ScreenGrid?
}

/// The styled grid of `content` on a terminal of `profile`, at time zero.
@MainActor
private func grid<Content: View>(
  _ content: Content, profile: TerminalProfile, columns: Int, rows: Int
) async throws -> String {
  var registry = ApplicationRegistry()
  registry.register("show", viewports: [.desktop]) { ShownApp(content) }
  let shot = ShownScreen()
  try await registry.withHeadlessHost(
    "show", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: profile
  ) { host in
    shot.screen = host.screen
  }
  return try #require(shot.screen).styledGridText()
}

@MainActor
@Suite
struct `Skeleton's light` {
  @Test
  func `passes one band over every line`() {
    let graph = asciiGraph(columns: 20, rows: 2) { Skeleton().lines(2) }
    let drawn = stride(from: 0, through: 2_000, by: 400)
      .map { "\($0)\n\(text(of: graph, at: $0, columns: 20, rows: 2))" }
      .joined(separator: "\n")

    assertInlineSnapshot(of: drawn, as: .lines) {
      """
      0
      ...................
      ...........
      400
      ###::..............
      ###::......
      800
      ...::####::........
      ...::####::
      1200
      ........::####::...
      ........::#
      1600
      ..............::###
      ...........
      2000
      ...................
      ...........
      """
    }
  }

  @Test
  func `has the band of a shimmer of the same width`() {
    let size = TerminalSize(columns: 20, rows: 1)
    let skeleton = ViewGraph(
      root: { Skeleton(.block).frame(minHeight: .lines(1)) }, size: size)
    let shimmer = ViewGraph(
      root: { Shimmer(String(repeating: "a", count: 20)) }, size: size)
    // A skeleton tells its light by the shade here, a shimmer by the style.
    let low = cells(of: shimmer, at: 0)[0].style

    for milliseconds in stride(from: 0, through: 2_000, by: 80) {
      let blocks = cells(of: skeleton, at: milliseconds)
      let letters = cells(of: shimmer, at: milliseconds)
      #expect(
        blocks.map { $0.content != .grapheme("░") } == letters.map { $0.style != low },
        "at \(milliseconds) ms")
    }
  }

  @Test
  func `makes every block a step brighter every other second when it pulses`() {
    let graph = asciiGraph(columns: 24, rows: 2) {
      Skeleton(.avatar).skeletonStyle(.pulse)
    }
    let drawn = [0, 960, 1_000, 1_920, 2_000]
      .map { "\($0)\n\(text(of: graph, at: $0, columns: 24, rows: 2))" }
      .joined(separator: "\n")

    assertInlineSnapshot(of: drawn, as: .lines) {
      """
      0
      ......  ................
      ......  ..........
      960
      ......  ................
      ......  ..........
      1000
      ::::::  ::::::::::::::::
      ::::::  ::::::::::
      1920
      ::::::  ::::::::::::::::
      ::::::  ::::::::::
      2000
      ......  ................
      ......  ..........
      """
    }
  }

  @Test
  func `lights two skeletons of one width together wherever they stand`() {
    let graph = ViewGraph(
      root: {
        HStack(alignment: .top, spacing: 1) {
          Skeleton(.rows).rows(1).frame(width: 20)
          Skeleton(.rows).rows(1).frame(width: 20)
        }
        .environment(\.charset, .ascii)
      },
      size: TerminalSize(columns: 41, rows: 1))
    let drawn = text(of: graph, at: 960, columns: 41, rows: 1)

    #expect(drawn.prefix(20) == drawn.suffix(20))
    #expect(drawn.contains(":"))
  }

  @Test
  func `draws the band of its new width after a resize between beats`() {
    let resized = asciiGraph(columns: 40, rows: 1) { Skeleton().lines(1) }
    let wide = text(of: resized, at: 960, columns: 40, rows: 1)
    resized.resize(to: TerminalSize(columns: 20, rows: 1))
    resized.layoutIfNeeded()
    let narrow = drawnText(of: resized, columns: 20, rows: 1)
    let fresh = asciiGraph(columns: 20, rows: 1) { Skeleton().lines(1) }

    #expect(narrow == text(of: fresh, at: 960, columns: 20, rows: 1))
    #expect(narrow != String(wide.prefix(narrow.count)))
  }

  @Test
  func `draws the blocks of time zero where motion is reduced`() {
    for variant in [SkeletonStyle.shimmer, .pulse] {
      let graph = asciiGraph(columns: 24, rows: 2) {
        Skeleton(.avatar).skeletonStyle(variant).environment(\.reducesMotion, true)
      }
      let atZero = text(of: graph, at: 0, columns: 24, rows: 2)

      #expect(text(of: graph, at: 1_200, columns: 24, rows: 2) == atZero, "\(variant)")
      #expect(!atZero.contains(":"), "\(variant)")
    }
  }

  @Test
  func `draws nothing in no columns`() {
    let graph = ViewGraph(
      root: { Skeleton(.block).frame(width: 0) }, size: TerminalSize(columns: 10, rows: 4)
    )

    #expect(text(of: graph, at: 960, columns: 10, rows: 4) == "\n\n\n")
  }
}

@MainActor
@Suite
struct `Skeleton's clock` {
  private static let size = TerminalSize(columns: 40, rows: 4)

  @Test
  func `moves its light without evaluating, measuring, or placing`() {
    let graph = asciiGraph(columns: 24, rows: 4) {
      Skeleton(.avatar)
      Skeleton().lines(2).skeletonStyle(.pulse)
    }
    var frames = [text(of: graph, at: 0, columns: 24, rows: 4)]
    var work = 0
    for milliseconds in [480, 960, 1_280] {
      frames.append(text(of: graph, at: milliseconds, columns: 24, rows: 4))
      let statistics = graph.statistics
      work += statistics.bodyEvaluations + statistics.measurements + statistics.placements
    }

    #expect(work == 0)
    #expect(Set(frames).count == frames.count)
  }

  @Test
  func `asks to be drawn every 80 ms as a shimmer and every second as a pulse`() {
    let shimmer = ViewGraph(root: { Skeleton() }, size: Self.size)
    shimmer.layoutIfNeeded()
    let pulse = ViewGraph(root: { Skeleton().skeletonStyle(.pulse) }, size: Self.size)
    pulse.layoutIfNeeded()

    #expect(shimmer.nextTick == .milliseconds(80))
    #expect(pulse.nextTick == .seconds(1))
  }

  @Test
  func `asks for no instant as a wire or where motion is reduced`() {
    let wire = ViewGraph(root: { Skeleton().skeletonStyle(.wire) }, size: Self.size)
    wire.layoutIfNeeded()
    let still = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          Skeleton().lines(1)
          Skeleton().lines(1).skeletonStyle(.pulse)
        }
        .environment(\.reducesMotion, true)
      },
      size: Self.size)
    still.layoutIfNeeded()

    #expect(wire.nextTick == nil)
    #expect(still.nextTick == nil)
  }

  @Test
  func `asks for no instant on a described surface`() {
    let graph = ViewGraph(root: { Skeleton() }, size: Self.size)
    var environment = EnvironmentValues()
    environment.surfaceKind = .described
    graph.setEnvironment(environment)
    graph.update()
    graph.layoutIfNeeded()

    #expect(graph.nextTick == nil)
  }
}

@MainActor
@Suite
struct `Skeleton's size and colours` {
  @Test
  func `gives a block its least height, else four rows or a lower greatest height`() {
    let drawn = drawnText(
      HStack(alignment: .top, spacing: 1) {
        Skeleton(.block).skeletonStyle(.wire).frame(width: 4)
        Skeleton(.block).skeletonStyle(.wire).frame(minHeight: .lines(6)).frame(width: 4)
        Skeleton(.block).skeletonStyle(.wire).frame(maxHeight: .lines(2)).frame(width: 4)
        Skeleton(.block).skeletonStyle(.wire).frame(maxHeight: .lines(9)).frame(width: 4)
      }
      .environment(\.charset, .ascii),
      columns: 19, rows: 7)

    assertInlineSnapshot(of: drawn, as: .lines) {
      """
      +--+ +--+ +--+ +--+
      :  : :  : +--+ :  :
      :  : :  :      :  :
      +--+ :  :      +--+
           :  :
           +--+

      """
    }
  }

  @Test
  func `takes a height bound that is a fraction of the rows it is offered once`() {
    /// The rows drawn in a frame that is all there is, those drawn over a text, and the
    /// row the text is on.
    func rows(_ least: Extent?, _ most: Extent?) -> [Int] {
      let block = Skeleton(.block).frame(minHeight: least, maxHeight: most)
      let alone = drawnText(block, columns: 8, rows: 20)
      let column = drawnText(
        VStack {
          block
          Text("next")
        }, columns: 8, rows: 20
      ).split(separator: "\n", omittingEmptySubsequences: false)
      return [
        alone.split(separator: "\n").count,
        column.count { !$0.allSatisfy(\.isWhitespace) } - 1,
        column.firstIndex { $0.hasPrefix("next") } ?? -1,
      ]
    }

    #expect(rows(nil, .fraction(0.1)) == [2, 2, 2])
    #expect(rows(nil, .fraction(0.2)) == [4, 4, 4])
    #expect(rows(nil, .fraction(0.3)) == [4, 4, 4])
    #expect(rows(.fraction(0.5), .fraction(0.5)) == [10, 10, 10])
    #expect(rows(.fraction(0.25), .fraction(0.5)) == [5, 5, 5])
    #expect(rows(.fraction(0.5), nil) == [10, 10, 10])
    #expect(rows(.fraction(0.5), .fraction(0.7)) == [10, 10, 10])
    #expect(rows(.fraction(0.5), .lines(5)) == [5, 5, 5])
  }

  @Test
  func `takes its own least height in a parent that gives it more`() {
    func rows(_ view: some View) -> Int {
      drawnText(view, columns: 8, rows: 20).split(separator: "\n").count
    }
    for least in [Extent.fraction(0.25), .lines(5)] {
      let block = Skeleton(.block).frame(minHeight: least)
      let limited = Skeleton(.block).frame(minHeight: least, maxHeight: .fraction(0.5))
      #expect(rows(block) == 5)
      #expect(rows(block.frame(height: 20)) == 5)
      #expect(rows(block.frame(minHeight: 20)) == 5)
      #expect(rows(VStack { block.grow() }) == 5)
      #expect(rows(limited.frame(height: 20)) == 5)
    }

    // A stretching row measures its children at no height, so a fraction is of its own.
    let row = HStack {
      Skeleton(.block).frame(minHeight: .fraction(0.25)).grow()
      TextRows(Array(repeating: "a", count: 12).joined(separator: "\n"))
    }
    .stretchingChildren()
    let lines = drawnText(row, columns: 8, rows: 20).split(separator: "\n")
    #expect(lines.count { !$0.hasPrefix(" ") } == 3)
  }

  @Test
  func `draws shades in the border colour or the tone with 16 colours`() async throws {
    let drawn = try await grid(
      VStack(alignment: .leading, spacing: 0) {
        Skeleton().lines(1)
        Skeleton(.rows).rows(1).skeletonStyle(.wire)
        Skeleton().lines(1).tone(.error)
      },
      profile: TerminalProfile(colors: .ansi16), columns: 20, rows: 3)

    assertInlineSnapshot(of: drawn, as: .lines) {
      """
      ── chars ──
      ░░░░░░░░░░░
      ╌ ╌╌╌╌        ╌╌╌╌╌╌
      ░░░░░░░░░░░
      ── style ──
      AAAAAAAAAAA
      A.AAAA........AAAAAA
      BBBBBBBBBBB
      ── legend ──
      .  default
      A  dim
      B  fg=indexed(9)

      """
    }
  }

  @Test
  func `draws every block dim and drops the tone without colour`() async throws {
    let drawn = try await grid(
      VStack(alignment: .leading, spacing: 0) {
        Skeleton().lines(1)
        Skeleton(.rows).rows(1).skeletonStyle(.wire).tone(.error)
        Skeleton().lines(1).tone(.error)
      },
      profile: TerminalProfile(colors: .none, theme: .probe), columns: 20, rows: 3)

    assertInlineSnapshot(of: drawn, as: .lines) {
      """
      ── chars ──
      ░░░░░░░░░░░
      ╌ ╌╌╌╌        ╌╌╌╌╌╌
      ░░░░░░░░░░░
      ── style ──
      AAAAAAAAAAA
      A.AAAA........AAAAAA
      AAAAAAAAAAA
      ── legend ──
      .  default
      A  dim

      """
    }
  }
}

/// The line every page in these fences is headed by.
@MainActor
private var pageTitle: Text {
  Text(span("Services", .strong), span("  "), span("vale-api", .muted))
}

/// A page of stat tiles, a table of three rows and a paragraph, still on its way.
@MainActor
private var loadingPage: some View {
  VStack(alignment: .leading, spacing: 1) {
    pageTitle
    Skeleton(.card).tiles(3)
    Skeleton(.rows).rows(5)
    Skeleton().lines(3)
  }
}

/// The same page with its content, ending in `paragraph`.
@MainActor
private func loadedPage(_ paragraph: String) -> some View {
  VStack(alignment: .leading, spacing: 1) {
    pageTitle
    Stats([
      StatsItem("Services", value: "24", sub: "2 lagging"),
      StatsItem("Failure rate", value: "0.42%", sub: "last hour"),
      StatsItem("Response time", value: "182 ms", sub: "budget 250 ms"),
    ])
    TableControl(
      columns: [
        TableControlColumn("pod", head: "Pod", grow: 1),
        TableControlColumn("cpu", head: "CPU", alignment: .trailing),
      ],
      rows: [
        TableControlRow("api", cells: ["pod": "api-x2kqp", "cpu": "120m"]),
        TableControlRow("worker", cells: ["pod": "worker-m7lzt", "cpu": "860m"]),
        TableControlRow("scheduler", cells: ["pod": "scheduler-qq8rn", "cpu": "35m"]),
      ])
    Text(paragraph)
  }
}

/// A row of a list of services: its mark and name, and its age at the far edge.
@MainActor
private func service(_ mark: TextSpan, _ name: String, _ age: String) -> some View {
  HStack(spacing: 0) {
    Text(mark, span(" \(name)"))
    Spacer()
    Text(span(age, .muted))
  }
}

@MainActor
@Suite
struct `Skeleton in the wireframes of its page` {
  @Test
  func `takes the rows its loaded page takes at 80 columns`() async throws {
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/skeleton.md", "page-loading-80"), loadingPage)
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/skeleton.md", "page-loaded-80"),
      loadedPage(
        """
        Two services lag behind the release of this morning. Both wait for \
        the same queue, which drains at about 40 jobs a second and should be \
        empty before noon, an hour ahead of the next release.
        """))
  }

  @Test
  func `takes the rows its loaded page takes at 40 columns`() async throws {
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/skeleton.md", "page-loading-40"), loadingPage)
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/skeleton.md", "page-loaded-40"),
      loadedPage(
        """
        Two services lag behind the release of this morning. Both wait for \
        the same queue.
        """))
  }

  @Test
  func `takes the rows its loaded list takes`() async throws {
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/skeleton.md", "list-loading-40"),
      VStack(alignment: .leading, spacing: 1) {
        Skeleton(.avatar)
        Skeleton(.rows).rows(4)
      })
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/skeleton.md", "list-loaded-40"),
      VStack(alignment: .leading, spacing: 1) {
        HStack(alignment: .top, spacing: 2) {
          Avatar("AD")
          VStack(alignment: .leading, spacing: 0) {
            Text(span("Ada Diaz", .strong))
            Text(span("on call", .muted))
          }
        }
        VStack(alignment: .leading, spacing: 0) {
          service(span("●", .success), "api", "3 d")
          service(span("●", .success), "worker", "3 d")
          service(span("⚠", .warning), "scheduler", "12 min")
          service(span("●", .success), "web", "41 s")
        }
      })
  }

  @Test
  func `stands a tile alone and keeps the value of its rows in 14 columns`() async throws
  {
    try await pinWireframe(
      Wireframe.fence("docs/design/kinds/skeleton.md", "narrow-14"),
      VStack(alignment: .leading, spacing: 1) {
        Skeleton(.rows).rows(3)
        Skeleton(.card).tiles(1)
      })
  }
}
