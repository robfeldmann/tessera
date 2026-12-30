import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@testable import TesseraLayout

// MARK: The solver

private struct FitCase: CustomTestStringConvertible, Sendable {
  let testDescription: String
  let items: [PriorityFitItem]
  let spacing: Int
  let available: Int?
  let widths: [Int?]
  let total: Int
}

private func item(
  _ width: Int,
  least: Int? = nil,
  priority: Int = 0,
  rank: Int,
  growth: Int = 0,
  holds: Bool = false
) -> PriorityFitItem {
  PriorityFitItem(
    width: width, least: least, priority: priority, rank: rank, growth: growth,
    holds: holds)
}

private func spacer(_ width: Int = 0) -> PriorityFitItem {
  PriorityFitItem(width: width, rank: 0, growth: 1, role: .spacer)
}

private let threeItems = [
  item(4, priority: 2, rank: 0),
  item(3, priority: 0, rank: 2),
  item(2, priority: 1, rank: 4),
]

private let fitCases = [
  FitCase(
    testDescription: "everything fits",
    items: threeItems, spacing: 1, available: 11,
    widths: [4, 3, 2], total: 11
  ),
  FitCase(
    testDescription: "a nil proposal drops nothing",
    items: threeItems, spacing: 1, available: nil,
    widths: [4, 3, 2], total: 11
  ),
  FitCase(
    testDescription: "the lowest priority drops first",
    items: threeItems, spacing: 1, available: 10,
    widths: [4, nil, 2], total: 7
  ),
  FitCase(
    testDescription: "dropping goes on until the rest fit",
    items: threeItems, spacing: 1, available: 6,
    widths: [4, nil, nil], total: 4
  ),
  FitCase(
    testDescription: "nothing fits and the last item gives up the overflow",
    items: threeItems, spacing: 1, available: 3,
    widths: [3, nil, nil], total: 3
  ),
  FitCase(
    testDescription: "at zero width the last item keeps zero cells",
    items: threeItems, spacing: 1, available: 0,
    widths: [0, nil, nil], total: 0
  ),
  FitCase(
    testDescription: "on a tie the larger rank drops first",
    items: [item(3, rank: 0), item(3, rank: 4), item(3, rank: 2)],
    spacing: 1, available: 9,
    widths: [3, nil, 3], total: 7
  ),
  FitCase(
    testDescription: "the growing item takes what is left",
    items: [item(4, rank: 0, growth: 1), item(3, priority: 1, rank: 2)],
    spacing: 1, available: 12,
    widths: [8, 3], total: 12
  ),
  FitCase(
    testDescription: "growing items share by weight and the earliest takes the odd cell",
    items: [item(2, rank: 0, growth: 1), item(2, rank: 2, growth: 2)],
    spacing: 0, available: 9,
    widths: [4, 5], total: 9
  ),
  FitCase(
    testDescription: "a dropped growing item takes nothing",
    items: [item(4, rank: 0, growth: 1), item(3, priority: 1, rank: 2)],
    spacing: 1, available: 7,
    widths: [nil, 3], total: 3
  ),
  FitCase(
    testDescription: "a spacer never drops, takes no spacing, and grows",
    items: [item(3, rank: 0), spacer(), item(2, rank: 1)],
    spacing: 2, available: 10,
    widths: [3, 3, 2], total: 10
  ),
  FitCase(
    testDescription: "a spacer keeps its width when content drops",
    items: [item(3, priority: 1, rank: 0), spacer(1), item(2, rank: 1)],
    spacing: 2, available: 6,
    widths: [3, 3, nil], total: 6
  ),
  FitCase(
    testDescription: "saturated growth weights share no more than is left",
    items: [item(1, rank: 0, growth: .max), item(1, rank: 2, growth: .max)],
    spacing: 0, available: 10,
    widths: [9, 1], total: 10
  ),
  FitCase(
    testDescription:
      "the drop test counts the least width, which keeps an item that fits",
    items: [item(8, least: 4, priority: 1, rank: 0), item(5, priority: 0, rank: 1)],
    spacing: 0, available: 9,
    widths: [4, 5], total: 9
  ),
  FitCase(
    testDescription: "natural widths that fit truncate nothing",
    items: [item(8, least: 4, priority: 1, rank: 0), item(5, priority: 0, rank: 1)],
    spacing: 0, available: 13,
    widths: [8, 5], total: 13
  ),
  FitCase(
    testDescription: "an overflow of one cell cuts one cell",
    items: [item(8, least: 4, priority: 1, rank: 0), item(5, priority: 2, rank: 1)],
    spacing: 0, available: 12,
    widths: [7, 5], total: 12
  ),
  FitCase(
    testDescription:
      "an overflow cuts the spacer's neighbour and leaves the spacer nothing",
    items: [
      item(8, least: 4, priority: 1, rank: 0), spacer(), item(5, priority: 2, rank: 1),
    ],
    spacing: 0, available: 12,
    widths: [7, 0, 5], total: 12
  ),
  FitCase(
    testDescription: "an overflow past the slack of the first item reaches the second",
    items: [
      item(8, least: 6, priority: 1, rank: 0), item(6, least: 3, priority: 2, rank: 1),
      item(5, priority: 3, rank: 2),
    ],
    spacing: 0, available: 15,
    widths: [6, 4, 5], total: 15
  ),
  FitCase(
    testDescription: "the item of the larger rank gives way first on a tie of priority",
    items: [
      item(8, least: 4, priority: 1, rank: 0), item(8, least: 4, priority: 1, rank: 1),
    ],
    spacing: 0, available: 14,
    widths: [8, 6], total: 14
  ),
  FitCase(
    testDescription: "every least width is reached when the counted widths just fit",
    items: [
      item(8, least: 4, priority: 1, rank: 0), item(6, least: 3, priority: 2, rank: 1),
      item(5, priority: 3, rank: 2),
    ],
    spacing: 0, available: 12,
    widths: [4, 3, 5], total: 12
  ),
  FitCase(
    testDescription: "dropping comes before truncating",
    items: [
      item(8, least: 4, priority: 2, rank: 0), item(5, least: 2, priority: 1, rank: 1),
      item(5, least: 5, priority: 3, rank: 2),
    ],
    spacing: 0, available: 10,
    widths: [5, nil, 5], total: 10
  ),
  FitCase(
    testDescription: "the last item standing truncates past its least width",
    items: [item(8, least: 4, priority: 1, rank: 0), item(5, priority: 0, rank: 1)],
    spacing: 0, available: 3,
    widths: [3, nil], total: 3
  ),
  FitCase(
    testDescription: "a lone item with a least width fills what it is offered",
    items: [item(8, least: 4, rank: 0)],
    spacing: 0, available: 6,
    widths: [6], total: 6
  ),
  FitCase(
    testDescription: "a holding item truncates like any other while every item is kept",
    items: [
      item(8, least: 4, priority: 1, rank: 0, holds: true), item(5, priority: 0, rank: 1),
    ],
    spacing: 0, available: 12,
    widths: [7, 5], total: 12
  ),
  FitCase(
    testDescription: "a holding item is cut back to its least width once another drops",
    items: [
      item(8, least: 4, priority: 1, rank: 0, holds: true), item(5, priority: 0, rank: 1),
    ],
    spacing: 0, available: 8,
    widths: [4, nil], total: 4
  ),
  FitCase(
    testDescription:
      "a holding item that grows takes the room a drop frees by its growth",
    items: [
      item(8, least: 4, priority: 1, rank: 0, growth: 1, holds: true),
      item(5, priority: 0, rank: 1),
    ],
    spacing: 0, available: 8,
    widths: [8, nil], total: 8
  ),
  FitCase(
    testDescription: "an item that does not hold takes the room a drop frees",
    items: [item(8, least: 4, priority: 1, rank: 0), item(5, priority: 0, rank: 1)],
    spacing: 0, available: 8,
    widths: [8, nil], total: 8
  ),
  FitCase(
    testDescription: "the last holding item standing drops whole under its least width",
    items: [
      item(8, least: 4, priority: 1, rank: 0, holds: true), item(5, priority: 0, rank: 1),
    ],
    spacing: 0, available: 3,
    widths: [nil, nil], total: 0
  ),
  FitCase(
    testDescription: "a holding item with no least width drops whole rather than cut",
    items: [item(5, rank: 0, holds: true)],
    spacing: 0, available: 4,
    widths: [nil], total: 0
  ),
  FitCase(
    testDescription: "a lone holding item fills what it is offered above its least width",
    items: [item(8, least: 4, rank: 0, holds: true)],
    spacing: 0, available: 6,
    widths: [6], total: 6
  ),
  FitCase(
    testDescription: "no items take no width",
    items: [], spacing: 1, available: 5,
    widths: [], total: 0
  ),
]

@Test(arguments: fitCases)
private func `priority fit tables drop whole items and grow what is left`(
  _ fixture: FitCase
) {
  let resolution = PriorityFit.resolve(
    fixture.items,
    spacing: fixture.spacing,
    available: fixture.available
  )
  #expect(
    resolution == PriorityFitResolution(widths: fixture.widths, total: fixture.total))
}

// MARK: The row

/// A one-row bar that takes any width it is proposed and draws its letter across it.
private struct Bar: LeafView, Equatable {
  let letter: Character
  let ideal: Int

  init(_ letter: Character, _ ideal: Int) {
    self.letter = letter
    self.ideal = ideal
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? ideal, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    region.write(
      String(repeating: letter, count: region.bounds.size.columns),
      at: TerminalPosition(column: 0, row: 0)
    )
  }
}

@MainActor
private func drawn(_ graph: ViewGraph, columns: Int) -> String {
  let size = TerminalSize(columns: columns, rows: 1)
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  let line = (0..<columns)
    .map { column -> String in
      switch buffer[0, column].content {
      case .grapheme(let grapheme): grapheme
      case .continuation: ""
      default: " "
      }
    }
    .joined()
  return String(line.reversed().drop { $0 == " " }.reversed())
}

/// One line per width from 0 to `widths.upperBound`: what `row` draws in that many columns,
/// then the letters of the bars that got a zero frame.
@MainActor
private func table<Row: View>(
  _ letters: String,
  widths: ClosedRange<Int>,
  @ViewBuilder row: @escaping () -> Row
) -> String {
  let columns = widths.upperBound + 2
  return widths.map { width in
    let graph = ViewGraph(
      root: { row().frame(width: width) },
      size: TerminalSize(columns: columns, rows: 1)
    )
    graph.layoutIfNeeded()
    let frames = graph.diagnostics.nodes
      .filter { $0.viewType == String(reflecting: Bar.self) }
      .map(\.frame)
    let zero = zip(letters, frames)
      .filter { $0.1.size == TerminalSize(columns: 0, rows: 0) }
      .map { String($0.0) }
    let parts =
      ["\(width):", drawn(graph, columns: columns)]
      + (zero.isEmpty ? [] : ["|", "zero"] + zero)
    return parts.filter { !$0.isEmpty }.joined(separator: " ")
  }
  .joined(separator: "\n")
}

@Test
@MainActor
func `priority row drops the lowest priority child whole at every width`() {
  let drawing = table("ABC", widths: 0...12) {
    PriorityRow(spacing: 1) {
      Bar("A", 4).layoutPriority(2)
      HStack { Bar("B", 3) }.layoutPriority(0)
      Bar("C", 2).layoutPriority(1)
    }
  }
  #expect(
    drawing == """
      0: | zero B C
      1: A | zero B C
      2: AA | zero B C
      3: AAA | zero B C
      4: AAAA | zero B C
      5: AAAA | zero B C
      6: AAAA | zero B C
      7: AAAA CC | zero B
      8: AAAA CC | zero B
      9: AAAA CC | zero B
      10: AAAA CC | zero B
      11: AAAA BBB CC
      12: AAAA BBB CC
      """
  )
}

@Test
@MainActor
func `priority row bounds a child by its least width and its hold`() {
  let drawing = table("AB", widths: 0...13) {
    PriorityRow(spacing: 1) {
      Bar("A", 8).layoutPriority(2).priorityFitBound(least: 3, holds: true)
      Bar("B", 4).layoutPriority(1).priorityFitBound(holds: true)
    }
  }
  #expect(
    drawing == """
      0: | zero A B
      1: | zero A B
      2: | zero A B
      3: AAA | zero B
      4: AAA | zero B
      5: AAA | zero B
      6: AAA | zero B
      7: AAA | zero B
      8: AAA BBBB
      9: AAAA BBBB
      10: AAAAA BBBB
      11: AAAAAA BBBB
      12: AAAAAAA BBBB
      13: AAAAAAAA BBBB
      """
  )
}

@Test
@MainActor
func `priority row ties drop the child farthest from its edge, trailing first`() {
  let drawing = table("LMR", widths: 0...12) {
    PriorityRow(spacing: 1) {
      Bar("L", 3)
      Bar("M", 3)
      Spacer()
      Bar("R", 3)
    }
  }
  #expect(
    drawing == """
      0: | zero M R
      1: L | zero M R
      2: LL | zero M R
      3: LLL | zero M R
      4: LLL | zero M R
      5: LLL | zero M R
      6: LLL | zero M R
      7: LLL RRR | zero M
      8: LLL  RRR | zero M
      9: LLL   RRR | zero M
      10: LLL    RRR | zero M
      11: LLL MMM RRR
      12: LLL MMM  RRR
      """
  )
}

@Test
@MainActor
func `priority row gives the width left over to the child that grows`() {
  let drawing = table("GK", widths: 0...12) {
    PriorityRow(spacing: 1) {
      Bar("G", 4).flex(.fill(1))
      Bar("K", 3).layoutPriority(1)
    }
  }
  #expect(
    drawing == """
      0: | zero G
      1: K | zero G
      2: KK | zero G
      3: KKK | zero G
      4: KKK | zero G
      5: KKK | zero G
      6: KKK | zero G
      7: KKK | zero G
      8: GGGG KKK
      9: GGGGG KKK
      10: GGGGGG KKK
      11: GGGGGGG KKK
      12: GGGGGGGG KKK
      """
  )
}

@Test
@MainActor
func `priority row reports its kept width, or the whole proposal when a child grows`() {
  func size<Row: View>(_ width: Int, @ViewBuilder _ row: @escaping () -> Row)
    -> TerminalSize?
  {
    let graph = ViewGraph(root: row, size: TerminalSize(columns: width, rows: 3))
    graph.layoutIfNeeded()
    return graph.diagnostics.nodes
      .first { $0.viewType.contains("PriorityRow<") }?.measuredSize
  }
  #expect(
    size(20) {
      PriorityRow(spacing: 1) {
        Bar("A", 4)
        Bar("B", 3)
      }
    } == TerminalSize(columns: 8, rows: 1)
  )
  #expect(
    size(20) {
      PriorityRow(spacing: 1) {
        Bar("A", 4)
        Spacer()
        Bar("B", 3)
      }
    } == TerminalSize(columns: 20, rows: 1)
  )
  #expect(size(20) { PriorityRow {} } == TerminalSize(columns: 0, rows: 0))
}

/// A bar `rows` tall that takes any width it is proposed.
private struct Tall: LeafView, Equatable {
  let ideal: Int
  let rows: Int

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? ideal, rows: rows)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {}
}

@MainActor
private func measured<Row: View>(_ width: Int, @ViewBuilder _ row: @escaping () -> Row)
  -> [TerminalSize?]
{
  let graph = ViewGraph(root: row, size: TerminalSize(columns: width, rows: 4))
  graph.layoutIfNeeded()
  return graph.diagnostics.nodes
    .filter { $0.viewType.hasPrefix("TesseraLayout.PriorityRow<") }
    .map(\.measuredSize)
}

@Test
@MainActor
func `a dropped child adds nothing to the row's height`() {
  let rows = measured(6) {
    PriorityRow(spacing: 1) {
      Bar("A", 3).layoutPriority(1)
      Tall(ideal: 3, rows: 2)
    }
  }
  #expect(rows == [TerminalSize(columns: 3, rows: 1)])
}

/// Its child, `columns` to the left of its own place.
private struct ShiftedLeft: Layout {
  let columns: Int

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews[0].sizeThatFits(proposal)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews[0].place(
      at: TerminalPosition(
        column: bounds.origin.column - columns, row: bounds.origin.row),
      proposal: proposal)
  }
}

@Test
@MainActor
func `priority row moves whole when its start is out of sight`() {
  let graph = ViewGraph(
    root: {
      ShiftedLeft(columns: 4) {
        PriorityRow(spacing: 1) {
          TextRows("abc")
          TextRows("def")
        }
      }
    },
    size: TerminalSize(columns: 7, rows: 1)
  )
  #expect(drawn(graph, columns: 7) == "def")
}

@Test
@MainActor
func `priority row reads only fill constraints and sizes other children at their ideal`()
{
  let drawing = table("AB", widths: 9...9) {
    PriorityRow(spacing: 1) {
      Bar("A", 2).flex(.length(5))
      Bar("B", 2).flex(.max(1))
    }
  }
  #expect(drawing == "9: AA BB")
}

@Test
@MainActor
func `the last text standing truncates to the width left in a one row frame`() {
  let graph = ViewGraph(
    root: {
      PriorityRow(spacing: 1) {
        TextRows("Deploying")
        TextRows("DL")
      }
      .frame(width: 5, height: 1)
    },
    size: TerminalSize(columns: 7, rows: 1)
  )
  #expect(drawn(graph, columns: 7) == "Depl…")
}

// MARK: The status bar

/// A key legend segment, its key in a box of spaces before its label.
private func segment(_ key: String, _ label: String, priority: Int) -> some View {
  HStack {
    TextRows(" \(key) ")
    TextRows(" \(label)")
  }
  .layoutPriority(priority)
}

private var legend: some View {
  PriorityRow(spacing: 2) {
    segment("tab", "views", priority: 3)
    segment("up+down", "select", priority: 8)
    segment("p", "promote", priority: 7)
    segment("l", "logs", priority: 2)
    segment("shift+r", "restart", priority: 1)
    segment("b", "roll back", priority: 1)
    segment("r", "refresh", priority: 4)
    Spacer()
    segment("q", "quit", priority: 9)
  }
}

@Test
@MainActor
func
  `the key legend status bar keeps its highest priority segments at 80 and 40 columns`()
{
  func line(_ columns: Int) -> String {
    let graph = ViewGraph(root: { legend }, size: TerminalSize(columns: columns, rows: 1))
    return drawn(graph, columns: columns)
  }
  #expect(
    line(80)
      == " tab  views   up+down  select   p  promote   l  logs   r  refresh        q  quit"
  )
  #expect(line(40) == " up+down  select   p  promote    q  quit")
}
