import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The page of Lua the sample panes show.
private let source = "print(\"hello\")"  // swiftlint:disable:this no_print

@MainActor
private func lines(_ lines: String...) -> some View {
  VStack(spacing: .none) {
    ForEach(lines, id: \.self) { TextRows($0) }
  }
}

/// A wireframe of the page, or its cells in `columns` and `rows`, without the text colours
/// its grid gives blanks.
private func cut(
  _ fence: Wireframe, columns: Range<Int>? = nil, rows: Range<Int>? = nil
) -> Wireframe {
  var fence = fence
  let rows = rows ?? 0..<fence.rows.count
  let columns = columns ?? 0..<fence.columns
  fence.rows = rows.map { row in
    let texts = Wireframe.columnTexts(of: fence.rows[row])
    return columns.map { $0 < texts.count ? texts[$0] : " " }.joined()
  }
  func cells(_ styles: [String]) -> [String] {
    rows.map { row in
      let letters = row < styles.count ? Array(styles[row]) : []
      return String(columns.map { $0 < letters.count ? letters[$0] : "." })
    }
  }
  if let styles = fence.styled?.rows {
    fence.styled?.rows = cells(styles)
  }
  if let styles = fence.monochrome?.rows {
    fence.monochrome?.rows = cells(styles)
  }
  fence.columns = columns.count
  return fence
}

/// Holds `root` to `fence` at its size, after the terminal sent `events`. With
/// `focusBelow`, a field under `root` has focus at launch, so that no divider of it has.
@MainActor
private func expect<Root: View>(
  _ fence: Wireframe, _ profile: TerminalProfile = listProbe,
  after events: [InputEvent] = [], focusBelow: Bool = false,
  sourceLocation: SourceLocation = #_sourceLocation,
  @ViewBuilder _ root: @escaping @MainActor () -> Root
) async throws {
  let screen = try await listScreen(
    of: {
      ListViewApp {
        VStack(spacing: 0) {
          root()
          if focusBelow {
            Input(.constant("")).prefersDefaultFocus()
          }
        }
      }
    }, columns: fence.columns, rows: fence.rows.count + (focusBelow ? 1 : 0),
    profile: profile, keys: events)
  let difference = fence.difference(
    from: screen, column: 0, row: 0, isWholeScreen: !focusBelow)
  #expect(
    difference == nil,
    "\(fence.reference): \(difference.map { "\($0)" } ?? "")\n\(screen.textRows.joined(separator: "\n"))",
    sourceLocation: sourceLocation)
}

private func pointer(_ column: Int, _ row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .move, position: TerminalPosition(column: column, row: row)))
}

/// The wireframes of the page of the kind `split`.
@MainActor
@Suite
struct `Split wireframes` {
  nonisolated private static let looks: [SplitViewStyle] = [.hairline, .gutter, .tiles]

  /// The five splits of the catalogue's section.
  private var section: some View {
    VStack(spacing: .md) {
      SplitView(sizes: [0.36, 0.64]) {
        lines("server.lua", "client.lua")
        lines(source)
      }
      .minimums([.characters(18), .characters(30)])
      SplitView(.vertical, sizes: [0.6, 0.4]) {
        lines("build facts")
        lines("the second card")
      }
      .height(.lines(11)).active(0).splitViewStyle(.gutter)
      SplitView(sizes: [0.5, 0.25, 0.25]) {
        lines("pane one")
        lines("pane two")
        lines("pane three")
      }
      .minimum(.characters(18)).splitViewStyle(.tiles)
      SplitView(sizes: [0.5, 0.5]) {
        lines("no minimum")
        lines("a fifth of the split")
      }
      .minimums([nil, .fraction(0.2)])
      SplitView { lines("the split keeps 30 cells") }
    }
  }

  /// A divider held in one look, or at rest in one.
  private func files(_ look: SplitViewStyle, active: Int? = nil) -> some View {
    SplitView(sizes: [0.39, 0.61]) {
      lines("server.lua", "client.lua", "router.lua")
      lines(source)
    }
    .active(active).splitViewStyle(look)
  }

  private func services(sizes: Binding<[Double]> = .constant([0.39, 0.61])) -> some View {
    SplitView(sizes: sizes) {
      List(selection: "worker") {
        ForEach(["booking-api", "worker", "billing", "search"], id: \.self) {
          Item($0).id($0)
        }
      }
      .onSelect { _ in }
      lines("12:04 GET /orders", "12:04 GET /stock", "12:05 POST /pay")
    }
  }

  @Test
  func `the catalogue's splits draw at 80 and at 40 columns`() async throws {
    try await expect(cut(Wireframe.fence("docs/design/kinds/split.md", "default-80"))) {
      section
    }
    try await expect(cut(Wireframe.fence("docs/design/kinds/split.md", "default-40"))) {
      section
    }
  }

  @Test
  func `a divider draws at rest and in hand`() async throws {
    try await expect(cut(Wireframe.fence("docs/design/kinds/split.md", "drag-80"))) {
      SplitView(sizes: [0.37, 0.63]) {
        lines("server.lua")
        lines(source)
      }
    }
    try await expect(cut(Wireframe.fence("docs/design/kinds/split.md", "drag-step-1-80")))
    {
      SplitView(sizes: [0.3, 0.7]) {
        lines("server.lua")
        lines(source)
      }
      .active(0)
    }
  }

  @Test(arguments: [
    Result { try Wireframe.fence("docs/design/kinds/split.md", "preview-80") },
    Result { try Wireframe.fence("docs/design/kinds/split.md", "preview-40") },
  ])
  func `the preview draws the three looks`(fence: Result<Wireframe, any Error>)
    async throws
  {
    try await expect(cut(fence.get())) {
      VStack(spacing: .md) {
        SplitView(sizes: [0.36, 0.64]) {
          lines("server.lua")
          lines("client.lua")
        }
        SplitView(.vertical, sizes: [0.6, 0.4]) {
          lines("build facts")
          lines("the second card")
        }
        .height(.lines(8)).splitViewStyle(.gutter)
        SplitView(sizes: [0.5, 0.25, 0.25]) {
          lines("one")
          lines("two")
          lines("three")
        }
        .minimum(.characters(10)).splitViewStyle(.tiles)
      }
    }
  }

  @Test(arguments: Array(looks.enumerated()))
  func `a look draws its divider at rest and held`(index: Int, look: SplitViewStyle)
    async throws
  {
    let rows = (1 + 6 * index)..<(6 + 6 * index)
    try await expect(
      cut(
        Wireframe.fence("docs/design/kinds/split.md", "looks-80"), columns: 0..<39,
        rows: rows)
    ) { files(look) }
    try await expect(
      cut(
        Wireframe.fence("docs/design/kinds/split.md", "looks-80"), columns: 41..<80,
        rows: rows)
    ) {
      files(look, active: 0)
    }
  }

  @Test(arguments: Array(looks.enumerated()))
  func `a divider lights under the pointer in every look`(
    index: Int, look: SplitViewStyle
  )
    async throws
  {
    let columns = (27 * index)..<(27 * index + 26)
    try await expect(
      cut(
        Wireframe.fence("docs/design/kinds/split.md", "hover-80"), columns: columns,
        rows: 1..<6), after: [pointer(16, 1)], focusBelow: true
    ) {
      SplitView(sizes: [0.6, 0.4]) {
        lines("server.lua", "client.lua", "router.lua")
        lines("x = 1")
      }
      .onChange { _ in }
      .splitViewStyle(look)
    }
  }

  @Test
  func `the pane that holds focus shows it on its own edges`() async throws {
    try await expect(
      cut(
        Wireframe.fence("docs/design/kinds/split.md", "focus-80"), columns: 0..<39,
        rows: 1..<7), after: [listKey(.tab)]
    ) {
      services()
    }
    try await expect(
      cut(
        Wireframe.fence("docs/design/kinds/split.md", "focus-80"), columns: 41..<80,
        rows: 1..<7), after: [listKey(.tab)]
    ) {
      services(sizes: Binding(get: { [0.39, 0.61] }, set: { _ in }))
    }
    try await expect(
      cut(
        Wireframe.fence("docs/design/kinds/split.md", "focus-80"), columns: 41..<80,
        rows: 9..<12)
    ) {
      SplitView(sizes: .constant([0.39, 0.61])) {
        lines("worker")
        lines("12:04 GET /orders")
      }
      .minimums([.characters(14), .characters(22)])
      .onChange { _ in }
    }
  }

  @Test
  func `a split in a pane joins its lines`() async throws {
    try await expect(
      cut(Wireframe.fence("docs/design/kinds/split.md", "nested-80")),
      after: [listKey(.tab)]
    ) {
      SplitView(sizes: [0.25, 0.75]) {
        lines("Services", "booking-api", "worker")
        SplitView(.vertical, sizes: Binding(get: { [0.67, 0.33] }, set: { _ in })) {
          lines("Log", "12:04 GET /orders")
          lines("Lines a second", "142")
        }
      }
      .height(.lines(12))
    }
  }

  @Test
  func `the last pane is cut at the ring where the minimums do not fit`() async throws {
    try await expect(cut(Wireframe.fence("docs/design/kinds/split.md", "kind-narrow-40")))
    {
      SplitView(sizes: [0.36, 0.64]) {
        lines("server.lua", "client.lua")
        lines(
          "12:04 GET /v1/orders", "12:04 GET /v1/stock", "12:05 POST /v1/payments")
      }
      .minimums([.characters(18), .characters(30)])
      .height(.lines(6))
      .onChange { _ in }
    }
  }

  @Test
  func `the looks draw in ASCII and without colour`() async throws {
    let ascii = try Wireframe.fence("docs/design/kinds/split.md", "ascii-80")
    let mono = try Wireframe.fence("docs/design/kinds/split.md", "mono-80")
    for (fence, profile) in [(ascii, listProbeASCII), (mono, listNoColour)] {
      try await expect(cut(fence, columns: 0..<39), profile) {
        files(.hairline, active: 0)
      }
      try await expect(cut(fence, columns: 41..<80), profile) { files(.gutter) }
    }
  }
}
