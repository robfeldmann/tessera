import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTestSupport
import Testing

@_spi(Kinds) @testable import TesseraWidgets

// MARK: - Fixtures

/// Numbered rows twelve columns wide, the interior of a box sixteen wide, so a row that
/// loses a column to a reserved indicator wraps.
private func numberedRows(_ count: Int = 10) -> some View {
  VStack(alignment: .leading, spacing: 0) {
    ForEach(0..<count, id: \.self) {
      TesseraCore.Text("row \($0) abcdef")
    }
  }
}

/// A box titled Log around a scroll view of `count` rows, with the thumb on its border.
private func loggedBox(_ count: Int = 10) -> some View {
  Box(title: "Log") {
    ScrollView { numberedRows(count) }
  }
  .scrollIndicatorPlacement(.border)
}

/// Counts the measurements of every row that holds it.
private final class MeasureCounter {
  var measures = 0
}

/// A row one line tall as wide as its text, which counts each time it is measured.
private struct CountedRow: Equatable, LeafView {
  let text: String
  let counter: MeasureCounter

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.text == rhs.text && lhs.counter === rhs.counter
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    counter.measures += 1
    return TerminalSize(columns: text.count, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    region.write(text, at: TerminalPosition(column: 0, row: 0), style: Style())
  }
}

/// What `graph` draws, each line's trailing spaces trimmed.
@MainActor
private func drawn(_ graph: ViewGraph, _ size: TerminalSize) -> [String] {
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<size.rows).map { row in
    let line = (0..<size.columns)
      .map { column -> String in
        switch buffer[row, column].content {
        case .grapheme(let grapheme): grapheme
        case .continuation: ""
        default: " "
        }
      }
      .joined()
    return String(line.reversed().drop { $0 == " " }.reversed())
  }
}

/// The placements two readers saw, one outside a placement modifier and one inside it.
private final class PlacementsRead {
  var outside: ScrollIndicatorPlacement?
  var inside: ScrollIndicatorPlacement?
}

@MainActor
private func scrollPortView(
  in graph: ViewGraph, last: Bool = false
) throws -> any _ScrollPortView {
  let scrollViews = graph.diagnostics.nodes.filter {
    $0.viewType.hasPrefix("TesseraWidgets.ScrollView<")
  }
  let node = try #require(last ? scrollViews.last : scrollViews.first)
  return try #require(graph.view(at: node.identity) as? any _ScrollPortView)
}

/// Short numbered rows that never wrap in a box sixteen columns wide.
private func shortRows(_ count: Int = 20) -> some View {
  VStack(alignment: .leading, spacing: 0) {
    ForEach(0..<count, id: \.self) {
      TesseraCore.Text("row \($0)")
    }
  }
}

/// The rows of `lines` that show a thumb in `column`.
private func thumbRows(_ lines: [String], column: Int) -> [Int] {
  lines.indices.filter { row in
    let cells = Array(lines[row])
    return column < cells.count && cells[column] == "█"
  }
}

/// What `content` draws at the top and with its last scroll view moved to the end.
@MainActor
private func topAndEnd<Content: View>(
  _ content: Content, _ size: TerminalSize
) throws -> [[String]] {
  let graph = ViewGraph(root: { content }, size: size)
  graph.layoutIfNeeded()
  let top = drawn(graph, size)
  _ = try scrollPortView(in: graph, last: true)
    .scroll(to: TerminalPosition(column: 0, row: 1_000))
  graph.layoutIfNeeded()
  return [top, drawn(graph, size)]
}

/// Expects the thumb a box sixteen columns wide draws on its border for `body` to take the
/// rows the reserved indicator takes in the interior's last column, at the top and at the
/// end, and the two to differ.
@MainActor
private func expectBorderThumbOnReservedRows<Body: View>(
  rows: Int = 9,
  sourceLocation: SourceLocation = #_sourceLocation,
  @ViewBuilder _ body: () -> Body
) throws {
  let size = TerminalSize(columns: 16, rows: rows)
  let border = try topAndEnd(
    Box(title: "Log") { body() }.scrollIndicatorPlacement(.border), size)
  let reserved = try topAndEnd(Box(title: "Log") { body() }, size)
  for (border, reserved) in zip(border, reserved) {
    let rows = thumbRows(reserved, column: 13)
    #expect(!rows.isEmpty, "\(reserved)", sourceLocation: sourceLocation)
    #expect(
      thumbRows(border, column: 15) == rows, "\(border)", sourceLocation: sourceLocation)
    #expect(
      thumbRows(border, column: 13).isEmpty, "\(border)", sourceLocation: sourceLocation)
  }
  #expect(
    thumbRows(border[0], column: 15) != thumbRows(border[1], column: 15),
    sourceLocation: sourceLocation)
}

// MARK: - Placement

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A scroll indicator on a box border` {
  @Test
  func `on-border placement rides the edge and reserves no cell`() async throws {
    let picture = try await drawnPicture(loggedBox(), columns: 16, rows: 6)

    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ╭─ Log ────────╮
      │ row 0 abcdef █
      │ row 1 abcdef │
      │ row 2 abcdef │
      │ row 3 abcdef │
      ╰──────────────╯
      ── style ──
      AA.BBB.AAAAAAAAA
      A..............C
      A..............A
      A..............A
      A..............A
      AAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=border
      B  fg=primary bold
      C  fg=accent

      """
    }
  }

  @Test
  func `the thumb of a scroll view in a bare card rides the box around the card`() throws
  {
    try expectBorderThumbOnReservedRows {
      Card("Rows") { ScrollView { numberedRows() } }.cardStyle(.bare)
    }
  }

  @Test
  func `the thumb on a box's border takes the preset set for its scroll view`()
    async throws
  {
    let picture = try await drawnPicture(
      VStack(spacing: 0) {
        Box(title: "In") {
          ScrollView { numberedRows() }.scrollIndicatorStyle(.thin)
        }
        Box(title: "Out") {
          ScrollView { numberedRows() }
        }
        .scrollIndicatorStyle(.inner)
      }
      .scrollIndicatorPlacement(.border),
      columns: 16, rows: 12)
    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ╭─ In ─────────╮
      │ row 0 abcdef ┃
      │ row 1 abcdef │
      │ row 2 abcdef │
      │ row 3 abcdef │
      ╰──────────────╯
      ╭─ Out ────────╮
      │ row 0 abcdef ▌
      │ row 1 abcdef │
      │ row 2 abcdef │
      │ row 3 abcdef │
      ╰──────────────╯
      ── style ──
      AA.BB.AAAAAAAAAA
      A..............C
      A..............A
      A..............A
      A..............A
      AAAAAAAAAAAAAAAA
      AA.BBB.AAAAAAAAA
      A..............C
      A..............A
      A..............A
      A..............A
      AAAAAAAAAAAAAAAA
      ── legend ──
      .  default
      A  fg=border
      B  fg=primary bold
      C  fg=accent

      """
    }
  }

  @Test
  func `box paints the border placement thumb on its ring`() throws {
    let counter = MeasureCounter()
    let size = TerminalSize(columns: 14, rows: 6)
    let graph = ViewGraph(
      root: {
        Box(title: "Log") {
          ScrollView {
            VStack(alignment: .leading, spacing: 0) {
              ForEach(0..<20, id: \.self) {
                CountedRow(text: "row \($0)", counter: counter)
              }
            }
          }
        }
        .scrollIndicatorPlacement(.border)
      },
      size: size)
    graph.layoutIfNeeded()
    let top = drawn(graph, size)
    counter.measures = 0

    _ = try scrollPortView(in: graph).scroll(to: TerminalPosition(column: 0, row: 16))
    graph.layoutIfNeeded()

    assertInlineSnapshot(of: [top, drawn(graph, size)], as: .dump) {
      """
      ▿ 2 elements
        ▿ 6 elements
          - "╭─ Log ──────╮"
          - "│ row 0      █"
          - "│ row 1      │"
          - "│ row 2      │"
          - "│ row 3      │"
          - "╰────────────╯"
        ▿ 6 elements
          - "╭─ Log ──────╮"
          - "│ row 16     │"
          - "│ row 17     │"
          - "│ row 18     │"
          - "│ row 19     █"
          - "╰────────────╯"

      """
    }
    #expect(counter.measures == 0)
  }

  @Test
  func `the border placement draws its thumb in ASCII as the reserved one does`()
    async throws
  {
    let picture = try await drawnPicture(
      loggedBox(), columns: 16, rows: 6, profile: .ascii)

    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      +- Log --------+
      | row 0 abcdef #
      | row 1 abcdef |
      | row 2 abcdef |
      | row 3 abcdef |
      +--------------+
      """
    }
  }

  @Test
  func `a card's ring carries the thumb of a scroll view in its body`() async throws {
    let picture = try await drawnPicture(
      Card("Deploys") {
        ScrollView { numberedRows() }.frame(height: 4)
      }
      .scrollIndicatorPlacement(.border),
      columns: 18, rows: 6)

    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      ╭─ Deploys ──────╮
      │ row 0 abcdef   █
      │ row 1 abcdef   │
      │ row 2 abcdef   │
      │ row 3 abcdef   │
      ╰────────────────╯
      """
    }
  }

  @Test
  func `content that fits paints no thumb and leaves the ring whole`() async throws {
    let fitting = try await drawnPicture(loggedBox(3), columns: 16, rows: 6)
    let reserved = try await drawnPicture(
      Box(title: "Log") { ScrollView { numberedRows(3) } }, columns: 16, rows: 6)

    #expect(fitting.styles == reserved.styles)
    #expect(!fitting.text.contains("█"))
  }

  @Test
  func `border placement without a box ancestor falls back to reserved placement`()
    async throws
  {
    let border = try await drawnPicture(
      ScrollView { numberedRows() }.scrollIndicatorPlacement(.border),
      columns: 16, rows: 4)
    let reserved = try await drawnPicture(
      ScrollView { numberedRows() }, columns: 16, rows: 4)

    #expect(border.styles == reserved.styles)
    #expect(border.rows[0].hasSuffix("█"))
  }

  @Test
  func `a scroll view in another scroll view's content rides no box beyond it`()
    async throws
  {
    let picture = try await drawnPicture(
      Box(title: "Log") {
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            ScrollView { numberedRows() }.frame(height: 3)
            numberedRows()
          }
        }
      }
      .scrollIndicatorPlacement(.border),
      columns: 16, rows: 6)

    assertInlineSnapshot(of: picture.text, as: .lines) {
      """
      ╭─ Log ────────╮
      │ row 0      █ █
      │ abcdef     │ │
      │ row 1      │ │
      │ row 0 abcdef │
      ╰──────────────╯
      """
    }
  }

  @Test
  func `the thumb rides the edge rows beside the viewport, not a header or footer`()
    throws
  {
    try expectBorderThumbOnReservedRows {
      VStack(alignment: .leading, spacing: 0) {
        TesseraCore.Text("HEAD")
        ScrollView { shortRows() }
        TesseraCore.Text("FOOT")
      }
    }
  }

  @Test
  func `the thumb rides only the ring rows beside a viewport shorter than the box`()
    throws
  {
    try expectBorderThumbOnReservedRows {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView { shortRows() }.frame(height: 3)
        Spacer()
      }
    }
  }

  @Test
  func `the thumb of a two-axis scroll view leaves the horizontal bar's row as ring`()
    throws
  {
    try expectBorderThumbOnReservedRows(rows: 8) {
      ScrollView([.vertical, .horizontal]) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(0..<20, id: \.self) {
            TesseraCore.Text("a wide row \($0) past the frame")
          }
        }
      }
    }
  }

  @Test
  func `a scroll view that fits leaves the edge to one that overflows after it`() throws {
    try expectBorderThumbOnReservedRows(rows: 10) {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView { shortRows(2) }.frame(height: 3)
        ScrollView { shortRows() }.frame(height: 4)
      }
    }
  }

  @Test
  func `of two scroll views side by side the one beside the edge rides it`() {
    let size = TerminalSize(columns: 16, rows: 6)
    let graph = ViewGraph(
      root: {
        Box(title: "Log") {
          HStack(spacing: 0) {
            ScrollView { shortRows() }
            ScrollView { shortRows() }
          }
        }
        .scrollIndicatorPlacement(.border)
      },
      size: size)
    graph.layoutIfNeeded()
    let lines = drawn(graph, size)

    #expect(thumbRows(lines, column: 15) == [1], "\(lines)")
    #expect(thumbRows(lines, column: 7) == [1], "\(lines)")
    #expect(thumbRows(lines, column: 13).isEmpty, "\(lines)")
  }

  @Test
  func `a scroll view short of the box's right side keeps its own column`() async throws {
    func list() -> some View {
      Box(title: "Log") {
        HStack(spacing: 1) {
          ScrollView { shortRows() }.frame(width: 6)
          TesseraCore.Text("detail pane")
        }
      }
    }
    let border = try await drawnPicture(
      list().scrollIndicatorPlacement(.border), columns: 20, rows: 6)
    let reserved = try await drawnPicture(list(), columns: 20, rows: 6)

    #expect(border.styles == reserved.styles)
    #expect(border.rows[1].contains("█"))
  }

  /// The columns of the last scroll view in `graph`.
  private func lastScrollViewWidth(_ graph: ViewGraph) throws -> Int {
    let node = try #require(
      graph.diagnostics.nodes.last {
        $0.viewType.hasPrefix("TesseraWidgets.ScrollView<")
      })
    return node.frame.size.columns
  }

  @Test
  func `a box sized to its content keeps a second rider's column`() throws {
    final class FirstRows {
      var count = 2
    }
    func content(_ first: FirstRows) -> some View {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<first.count, id: \.self) { _ in TesseraCore.Text("aaaa") }
          }
        }
        .frame(height: 3)
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<20, id: \.self) { _ in TesseraCore.Text("bbbbb") }
          }
        }
        .frame(height: 3)
      }
    }
    let size = TerminalSize(columns: 16, rows: 10)
    let first = FirstRows()
    let graph = ViewGraph(
      root: {
        HStack(spacing: 0) {
          Box(title: "Log") { content(first) }.scrollIndicatorPlacement(.border)
          Spacer()
        }
      },
      size: size)
    graph.layoutIfNeeded()
    first.count = 20
    graph.update()
    graph.layoutIfNeeded()
    let flipped = try lastScrollViewWidth(graph)
    graph.resize(to: TerminalSize(columns: 16, rows: 11))
    graph.layoutIfNeeded()
    let reserved = ViewGraph(
      root: {
        HStack(spacing: 0) {
          Box(title: "Log") { content(first) }
          Spacer()
        }
      },
      size: size)
    reserved.layoutIfNeeded()

    #expect(flipped == (try lastScrollViewWidth(graph)))
    #expect(flipped == (try lastScrollViewWidth(reserved)))
  }

  @Test
  func `a scroll view given no rows draws no thumb on the ring`() {
    let size = TerminalSize(columns: 16, rows: 6)
    let graph = ViewGraph(
      root: {
        Box(title: "Log") {
          VStack(alignment: .leading, spacing: 0) {
            ScrollView { shortRows() }.frame(height: 0)
            TesseraCore.Text("after")
          }
        }
        .scrollIndicatorPlacement(.border)
      },
      size: size)
    graph.layoutIfNeeded()
    let lines = drawn(graph, size)

    #expect(lines.allSatisfy { !$0.contains("█") }, "\(lines)")
  }

  @Test
  func `a bare border between the scroll view and the box keeps the reserved placement`()
    throws
  {
    let size = TerminalSize(columns: 16, rows: 8)
    let border = try topAndEnd(
      Box(title: "Log") { ScrollView { shortRows() }.border() }
        .scrollIndicatorPlacement(.border),
      size)
    let reserved = try topAndEnd(
      Box(title: "Log") { ScrollView { shortRows() }.border() }, size)

    #expect(border == reserved)
    #expect(!thumbRows(border[0], column: 12).isEmpty, "\(border[0])")
  }

  @Test
  func `a bare card with no box around it keeps the reserved placement`() throws {
    let size = TerminalSize(columns: 16, rows: 8)
    let border = try topAndEnd(
      Card("Outer") { ScrollView { shortRows() } }
        .cardStyle(.bare)
        .scrollIndicatorPlacement(.border),
      size)
    let reserved = try topAndEnd(
      Card("Outer") { ScrollView { shortRows() } }.cardStyle(.bare), size)

    #expect(border == reserved)
    #expect(!thumbRows(border[0], column: 15).isEmpty, "\(border[0])")
  }

  @Test
  func `the placement modifier sets its subtree's environment value`() {
    let read = PlacementsRead()
    let view = VStack {
      EnvironmentReader { environment in
        read.outside = environment.scrollIndicatorPlacement
        return EmptyView()
      }
      EnvironmentReader { environment in
        read.inside = environment.scrollIndicatorPlacement
        return EmptyView()
      }
      .scrollIndicatorPlacement(.border)
    }
    _ = drawnText(view, columns: 4, rows: 1)

    #expect(read.outside == .reserved)
    #expect(read.inside == .border)
  }
}
