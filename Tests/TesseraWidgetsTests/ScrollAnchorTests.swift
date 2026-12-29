import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

// MARK: - Fixtures

/// A line of a log: `rows` rows tall, each drawing the line's number, or a tree that takes
/// focus. A line that is done draws the same from another branch of its element.
private struct LogLine: Equatable {
  let id: Int
  var rows = 1
  var takesFocus = false
  var isDone = false
}

/// What the layouts of a page did: how often a line was measured, and the children the
/// column noted at each proposal.
private final class LayoutRecord {
  var measures = 0
  var children: [ProposedSize: [ScrollChild]] = [:]
}

private struct LogLineView: Equatable, LeafView {
  let line: LogLine
  let record: LayoutRecord

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.line == rhs.line && lhs.record === rhs.record
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    record.measures += 1
    return TerminalSize(columns: 6, rows: line.rows)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    for row in 0..<line.rows {
      let part = row == 0 ? "" : ".\(row)"
      region.write(
        "\(line.id)\(part)", at: TerminalPosition(column: 0, row: row), style: Style())
    }
  }
}

/// A column of lines that says which child covers which rows, `spacing` rows apart.
private struct AnchoredColumn: View, _ScrollAnchoring {
  typealias Body = Never

  let lines: [LogLine]
  let spacing: Int
  let scrollPin: ScrollPin?
  let record: LayoutRecord

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      ForEach(lines, id: \.id) { line in
        if line.takesFocus {
          ExampleTree(branches: [(id: "a", leaves: [])])
        } else if line.isDone {
          LogLineView(line: line, record: record)
        } else {
          LogLineView(line: line, record: record)
        }
      },
      in: environment, environmentOverrides: environmentOverrides, visit)
  }

  func _sizeThatFits(
    _ proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    var columns = 0
    var bottom = 0
    var children: [ScrollChild] = []
    children.reserveCapacity(lines.count)
    for subview in subviews {
      let size = subview.measure(ProposedSize(width: proposal.width, height: nil))
      let top = children.isEmpty ? 0 : bottom + spacing
      bottom = top + size.rows
      columns = max(columns, size.columns)
      children.append(ScrollChild(id: subview.id, rows: top..<bottom))
    }
    record.children[proposal] = children
    return TerminalSize(columns: columns, rows: bottom)
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    for (child, subview) in zip(_scrollChildren(at: proposal), subviews) {
      subview.place(
        TerminalPosition(
          column: bounds.origin.column, row: bounds.origin.row + child.rows.lowerBound),
        ProposedSize(width: proposal.width, height: nil))
    }
  }

  func _hasSameLayout(as other: any View) -> Bool {
    guard let other = other as? Self else {
      return false
    }
    return spacing == other.spacing && scrollPin == other.scrollPin
  }

  func _scrollChildren(at proposal: ProposedSize) -> [ScrollChild] {
    record.children[proposal] ?? []
  }
}

/// A page that is one scroll view over a log, seven columns by five rows.
@MainActor
private final class LogPage {
  var lines: [LogLine]
  var spacing = 0
  var axes: Axis.Set
  var pin: ScrollPin?
  /// The program's offset, when it binds one.
  var offset: TerminalPosition?
  var refusesMoves = false
  let record = LayoutRecord()
  private var size = TerminalSize(columns: 7, rows: 5)
  private lazy var graph = ViewGraph(
    root: { [weak self] in self?.page }, size: size)

  private var page: some View {
    let binding = Binding<TerminalPosition>(
      get: { self.offset ?? TerminalPosition(column: 0, row: 0) },
      set: { offset in
        if !self.refusesMoves {
          self.offset = offset
        }
      })
    return ScrollViewport(
      axes, offset: offset == nil ? nil : binding,
      keepingPlaceIn: AnchoredColumn(
        lines: lines, spacing: spacing, scrollPin: pin, record: record))
  }

  private var scroller: any _ScrollPortView {
    get throws {
      let node = try #require(
        graph.diagnostics.nodes.first {
          $0.viewType.hasPrefix("TesseraWidgets.ScrollViewport<")
        })
      return try #require(graph.view(at: node.identity) as? any _ScrollPortView)
    }
  }

  var port: ScrollPort {
    get throws { try #require(try scroller.port) }
  }

  var isFollowing: Bool {
    get throws { try #require(try port.anchor).isFollowing }
  }

  var newBelow: Int {
    get throws { try #require(try port.anchor).newBelow }
  }

  var holdsFocus: Bool { graph.focusedIdentity != nil }

  init(
    _ ids: Range<Int>, pin: ScrollPin?, axes: Axis.Set = .vertical, offset: Int? = nil,
    focusable: Int? = nil
  ) {
    lines = ids.map { LogLine(id: $0, takesFocus: $0 == focusable) }
    self.axes = axes
    self.pin = pin
    self.offset = offset.map { TerminalPosition(column: 0, row: $0) }
    graph.layoutIfNeeded()
  }

  /// Changes the page and lays it out once, as one step does.
  func change(_ body: (LogPage) -> Void) {
    body(self)
    graph.update()
    graph.layoutIfNeeded()
  }

  /// Moves the view as the wheel, a key, or a view brought into sight does.
  @discardableResult
  func scroll(to row: Int) throws -> EventDisposition {
    let answer = try scroller.scroll(to: TerminalPosition(column: 0, row: row))
    graph.update()
    graph.layoutIfNeeded()
    return answer
  }

  @discardableResult
  func turn(_ direction: MouseScrollDirection) throws -> EventDisposition {
    let answer = try scroller.wheel(direction)
    graph.update()
    graph.layoutIfNeeded()
    return answer
  }

  /// Presses one of the keys the view declares, by the name it declares it with.
  @discardableResult
  func press(_ name: String) throws -> EventDisposition {
    let view = try #require(try scroller as? any _ProgramKeyView)
    let answer = view.receive(DescribedEvent(name: "scroll", value: .string(name)))
    graph.update()
    graph.layoutIfNeeded()
    return answer
  }

  /// Resizes the page and lays it out once, with what else changed on it.
  func resize(rows: Int, columns: Int = 7) {
    size = TerminalSize(columns: columns, rows: rows)
    graph.resize(to: size)
    graph.update()
    graph.layoutIfNeeded()
  }

  /// The text in sight, a line a row, without the scroll indicator beside it.
  func shown() -> String {
    var buffer = Buffer(size: size)
    var cursorPosition: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { bufferStorage in
      withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
        graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
      }
    }
    return (0..<size.rows).map { row in
      (0..<size.columns - 1).map { column in
        guard case .grapheme(let text)? = buffer.cell(row: row, column: column)?.content,
          text != " "
        else {
          return ""
        }
        return text
      }.joined()
    }.joined(separator: " ")
  }
}

// MARK: - Following

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ScrollAnchorTests {
  @Test
  func `a view pinned to the end opens at the last row and follows rows that come in`()
    throws
  {
    let page = LogPage(0..<20, pin: .end)
    #expect(page.shown() == "15 16 17 18 19")

    page.change { $0.lines += (20..<23).map { LogLine(id: $0) } }

    #expect(page.shown() == "18 19 20 21 22")
  }

  @Test
  func `a last child that grows stays at the last row while the view follows`() throws {
    let page = LogPage(0..<20, pin: .end)

    page.change { $0.lines[19].rows = 3 }

    #expect(page.shown() == "17 18 19 19.1 19.2")
  }

  @Test
  func `a view that follows shows the last row at every height`() {
    let page = LogPage(0..<20, pin: .end)

    page.resize(rows: 3)
    #expect(page.shown() == "17 18 19")
    page.resize(rows: 6)
    #expect(page.shown() == "14 15 16 17 18 19")
  }

  @Test
  func `a move up lets go and a move back to the last row follows again`() throws {
    let page = LogPage(0..<20, pin: .end)

    try page.turn(.up)
    #expect(try page.isFollowing == false)
    page.change { $0.lines.append(LogLine(id: 20)) }
    #expect(page.shown() == "14 15 16 17 18")

    try page.turn(.down)
    #expect(try page.isFollowing == false)
    try page.turn(.down)
    #expect(try page.isFollowing == true)
    page.change { $0.lines.append(LogLine(id: 21)) }
    #expect(page.shown() == "17 18 19 20 21")
  }

  @Test
  func `content that shrinks below the viewport is followed as it grows again`() throws {
    let page = LogPage(0..<20, pin: .end)
    try page.scroll(to: 8)

    page.change { $0.lines.removeSubrange(3...) }
    #expect(page.shown() == "0 1 2  ")
    #expect(try page.isFollowing == true)

    page.change { $0.lines += (30..<36).map { LogLine(id: $0) } }
    #expect(page.shown() == "31 32 33 34 35")
  }

  @Test
  func `a focused child that scrolls away as rows come in does not hold the view back`()
    throws
  {
    let page = LogPage(0..<20, pin: .end, focusable: 17)
    #expect(page.holdsFocus)

    page.change { $0.lines += (20..<30).map { LogLine(id: $0) } }

    #expect(page.shown() == "25 26 27 28 29")
  }

  @Test
  func `a capped log follows past a focused child as many rows come in as are dropped`()
    throws
  {
    let page = LogPage(0..<20, pin: .end, focusable: 17)

    page.change {
      $0.lines.removeSubrange(..<3)
      $0.lines += (20..<23).map { LogLine(id: $0) }
    }

    #expect(page.shown() == "18 19 20 21 22")
    #expect(try page.isFollowing == true)
    #expect(page.holdsFocus)
  }

  @Test
  func `a view pinned to the start that opens empty follows until it is moved`() throws {
    let page = LogPage(0..<0, pin: .start)

    page.change { $0.lines = (0..<20).map { LogLine(id: $0) } }
    #expect(page.shown() == "15 16 17 18 19")

    try page.press("home")
    page.change { $0.lines += (20..<23).map { LogLine(id: $0) } }
    #expect(page.shown() == "0 1 2 3 4")
  }

  // MARK: - Holding the place

  @Test
  func `ten rows dropped above leave the rows in sight where they were`() throws {
    let page = LogPage(0..<40, pin: .end)
    try page.scroll(to: 20)
    let before = page.shown()

    page.change {
      $0.lines.removeSubrange(..<10)
      $0.lines += (40..<44).map { LogLine(id: $0) }
    }

    #expect(before == "20 21 22 23 24")
    #expect(page.shown() == before)
    #expect(try page.port.offset.row == 10)
  }

  @Test
  func `rows that come in above leave the rows in sight where they were`() throws {
    let page = LogPage(10..<40, pin: .start)
    try page.scroll(to: 20)

    page.change { $0.lines.insert(contentsOf: (0..<10).map { LogLine(id: $0) }, at: 0) }

    #expect(page.shown() == "30 31 32 33 34")
  }

  @Test
  func `a child cut by the top edge keeps the rows it has above the edge`() throws {
    let page = LogPage(0..<20, pin: .start)
    page.change { $0.lines[10].rows = 4 }
    try page.scroll(to: 12)

    page.change { $0.lines.removeSubrange(..<5) }
    #expect(page.shown() == "10.2 10.3 11 12 13")

    // A shorter child has no such row, so its last row takes the edge.
    page.change { $0.lines[5].rows = 2 }
    #expect(page.shown() == "10.1 11 12 13 14")
  }

  @Test
  func `a viewport that grows past the last row and shrinks back shows the same rows`()
    throws
  {
    let page = LogPage(0..<40, pin: .end)
    try page.scroll(to: 33)

    page.resize(rows: 10)
    #expect(page.shown() == "30 31 32 33 34 35 36 37 38 39")
    #expect(try page.isFollowing == false)
    page.change { $0.lines.removeSubrange(..<4) }
    page.resize(rows: 5)

    #expect(page.shown() == "33 34 35 36 37")
  }

  @Test
  func `rows that come in after a viewport grew leave the rows in sight where they are`()
    throws
  {
    let page = LogPage(0..<40, pin: .end)
    try page.scroll(to: 33)
    page.resize(rows: 25)
    let grown = page.shown()
    #expect(grown.hasPrefix("15 16 17 "))

    for id in 40..<60 {
      page.change { $0.lines.append(LogLine(id: id)) }
      #expect(page.shown() == grown)
    }

    page.resize(rows: 5)
    #expect(page.shown() == "15 16 17 18 19")
  }

  @Test
  func `rows that come in as a grown viewport is resized do not move it further`() throws
  {
    let page = LogPage(0..<40, pin: .end)
    try page.scroll(to: 33)
    page.resize(rows: 10)

    page.lines += (40..<50).map { LogLine(id: $0) }
    page.resize(rows: 9)

    #expect(page.shown() == "31 32 33 34 35 36 37 38 39")
  }

  @Test
  func `a move in a viewport that grew past the last row is the place it holds`() throws {
    let page = LogPage(0..<40, pin: .end)
    try page.scroll(to: 33)

    page.resize(rows: 10)
    try page.turn(.up)
    page.resize(rows: 5)

    #expect(page.shown() == "29 30 31 32 33")
  }

  @Test
  func
    `a child cut by the top edge that gets shorter and taller again shows the same rows`()
    throws
  {
    let page = LogPage(0..<20, pin: .start)
    page.change { $0.lines[10].rows = 4 }
    try page.scroll(to: 13)
    #expect(page.shown() == "10.3 11 12 13 14")

    page.change { $0.lines[10].rows = 1 }
    #expect(page.shown() == "10 11 12 13 14")
    page.change { $0.lines[10].rows = 4 }

    #expect(page.shown() == "10.3 11 12 13 14")
  }

  @Test
  func `a space at the top edge stays there with the child below it`() throws {
    let page = LogPage(0..<20, pin: .start)
    page.change { $0.spacing = 1 }
    try page.scroll(to: 21)
    #expect(page.shown() == " 11  12 ")

    page.change { $0.lines.removeSubrange(..<5) }

    #expect(page.shown() == " 11  12 ")
  }

  @Test
  func `the next child takes the edge when the one there is dropped`() throws {
    let page = LogPage(0..<40, pin: .end)
    try page.scroll(to: 20)

    page.change { $0.lines.removeSubrange(..<23) }

    #expect(page.shown() == "23 24 25 26 27")
  }

  @Test
  func `what follows the last child left takes the edge when all below it is dropped`()
    throws
  {
    let page = LogPage(0..<40, pin: .end)
    try page.scroll(to: 20)

    page.change {
      $0.lines = ((10..<18).map { LogLine(id: $0) } + (50..<60).map { LogLine(id: $0) })
    }

    #expect(page.shown() == "50 51 52 53 54")
  }

  @Test
  func `rows dropped below that bring the last row into sight follow nothing`() throws {
    let page = LogPage(0..<40, pin: .end)
    try page.scroll(to: 20)

    page.change { $0.lines.removeSubrange(25...) }
    #expect(page.shown() == "20 21 22 23 24")
    page.change { $0.lines.append(LogLine(id: 50)) }
    #expect(page.shown() == "20 21 22 23 24")
  }

  // MARK: - Moves

  @Test
  func `a move to the offset last asked for moves a view rows were dropped above`()
    throws
  {
    let page = LogPage(0..<40, pin: .end)
    try page.scroll(to: 20)
    page.change { $0.lines.removeSubrange(..<10) }

    #expect(try page.scroll(to: 20) == .handled)

    #expect(page.shown() == "30 31 32 33 34")
  }

  @Test
  func `a move down where the last row is already in sight follows it`() throws {
    let page = LogPage(0..<40, pin: .end)
    try page.scroll(to: 20)
    page.change { $0.lines.removeSubrange(25...) }

    // A turn sideways moves nothing, so it passes to the scroll view around this one.
    #expect(try page.turn(.left) == .ignored)
    #expect(try page.isFollowing == false)
    #expect(try page.turn(.down) == .handled)
    #expect(try page.isFollowing == true)
    #expect(try page.turn(.down) == .ignored)
  }

  @Test
  func `End follows the last row in sight of a view that is not at its last column`()
    throws
  {
    let page = LogPage(0..<40, pin: .end, axes: [.horizontal, .vertical])
    page.resize(rows: 5, columns: 5)
    try page.scroll(to: 10)
    page.change { $0.lines.removeSubrange(14...) }
    #expect(try page.port.offset == TerminalPosition(column: 0, row: 10))
    #expect(try page.port.maximumOffset == TerminalPosition(column: 2, row: 10))

    // A turn sideways past the last row in sight follows nothing.
    #expect(try page.turn(.right) == .handled)
    #expect(try page.isFollowing == false)
    #expect(try page.press("end") == .handled)

    #expect(try page.port.offset == TerminalPosition(column: 2, row: 10))
    #expect(try page.isFollowing == true)
  }

  @Test
  func `a move made as rows are dropped shows the rows it was made to`() throws {
    let page = LogPage(0..<40, pin: .end, offset: 0)
    try page.scroll(to: 20)

    page.lines.removeSubrange(..<10)
    try page.scroll(to: 19)

    #expect(page.shown() == "19 20 21 22 23")
  }

  @Test
  func `a program's binding moves the view and rows that come and go never write it`()
    throws
  {
    let page = LogPage(0..<40, pin: .end, offset: 0)
    #expect(page.shown() == "35 36 37 38 39")

    try page.scroll(to: 20)
    page.change { $0.lines.removeSubrange(..<10) }
    #expect(page.shown() == "20 21 22 23 24")
    #expect(page.offset?.row == 20)

    // The program reads its new offset in the lines it has now.
    page.change { $0.offset = TerminalPosition(column: 0, row: 5) }
    #expect(page.shown() == "15 16 17 18 19")
    page.change { $0.offset = TerminalPosition(column: 0, row: 25) }
    #expect(try page.isFollowing == true)
  }

  @Test
  func `a binding that refuses a move leaves the view where it holds its place`() throws {
    let page = LogPage(0..<40, pin: .end, offset: 0)
    try page.scroll(to: 20)
    page.change { $0.lines.removeSubrange(..<10) }
    page.refusesMoves = true

    #expect(try page.turn(.up) == .ignored)

    #expect(page.shown() == "20 21 22 23 24")
  }

  // MARK: - The pin

  @Test
  func `a changed pin wins over whoever moved the view`() throws {
    let page = LogPage(0..<20, pin: .start)
    #expect(page.shown() == "0 1 2 3 4")
    try page.scroll(to: 8)

    page.change { $0.pin = .end }
    #expect(page.shown() == "15 16 17 18 19")

    page.change {
      $0.pin = .start
      $0.lines.append(LogLine(id: 20))
    }
    #expect(page.shown() == "15 16 17 18 19")
    #expect(try page.isFollowing == false)
  }

  @Test
  func `a view that loses its pin stays where it is drawn`() throws {
    let page = LogPage(0..<20, pin: .end)

    page.change { $0.pin = nil }
    page.change { $0.lines.append(LogLine(id: 20)) }
    #expect(page.shown() == "15 16 17 18 19")

    // Without a pin the offset stays and the rows move.
    page.change { $0.lines.removeFirst() }
    #expect(page.shown() == "16 17 18 19 20")
  }

  @Test
  func `lines that turn into another view keep their place and are not new`() throws {
    let page = LogPage(0..<20, pin: .end)
    try page.scroll(to: 11)

    page.change { $0.lines[11].isDone = true }
    #expect(page.shown() == "11 12 13 14 15")

    page.change { page in
      for index in page.lines.indices {
        page.lines[index].isDone = true
      }
    }
    #expect(page.shown() == "11 12 13 14 15")
    #expect(try page.newBelow == 0)
  }

  // MARK: - What came in below

  @Test
  func `what comes in below the lowest child ever in sight is counted`() throws {
    let page = LogPage(0..<20, pin: .end)
    #expect(try page.newBelow == 0)

    page.change { $0.lines.append(LogLine(id: 20)) }
    #expect(try page.newBelow == 0)

    try page.scroll(to: 5)
    #expect(try page.newBelow == 0)
    page.change { $0.lines += (21..<24).map { LogLine(id: $0) } }
    #expect(try page.newBelow == 3)

    // Down past one of them and back up again.
    try page.scroll(to: 17)
    #expect(try page.newBelow == 2)
    try page.scroll(to: 5)
    #expect(try page.newBelow == 2)

    try page.scroll(to: 19)
    #expect(try page.newBelow == 0)
  }

  @Test
  func `children dropped above or at the lowest one seen leave the count of new ones`()
    throws
  {
    let page = LogPage(0..<20, pin: .end)
    try page.scroll(to: 8)
    page.change { $0.lines += (20..<23).map { LogLine(id: $0) } }

    page.change { $0.lines.removeSubrange(..<6) }
    #expect(page.shown() == "8 9 10 11 12")
    #expect(try page.newBelow == 3)

    page.change { page in page.lines.removeAll { $0.id == 19 } }
    #expect(try page.newBelow == 3)

    page.change { page in page.lines.removeAll { $0.id < 22 } }
    #expect(try page.newBelow == 0)
  }

  @Test
  func `rows that come in after a viewport grew are counted and move no row in sight`()
    throws
  {
    let page = LogPage(0..<40, pin: .end)
    try page.scroll(to: 33)
    page.resize(rows: 25)
    let grown = page.shown()

    page.change { $0.lines += (40..<43).map { LogLine(id: $0) } }

    #expect(page.shown() == grown)
    #expect(try page.newBelow == 3)
  }

  // MARK: - Cost

  @Test
  func `a long log measures only the lines that came in`() throws {
    let page = LogPage(0..<5_000, pin: .end)
    page.record.measures = 0

    page.change {
      $0.lines.removeSubrange(..<10)
      $0.lines += (5_000..<5_010).map { LogLine(id: $0) }
    }
    let following = page.record.measures
    try page.scroll(to: 2_000)
    let moving = page.record.measures - following

    // Each line that came in is measured beside the indicator and without it.
    #expect(following <= 20)
    #expect(moving == 0)
    #expect(page.shown() == "2010 2011 2012 2013 2014")
  }

  @Test
  func `content without a pin is drawn at the offset asked for and names no child`()
    throws
  {
    let page = LogPage(0..<40, pin: nil)
    try page.scroll(to: 20)

    page.change { $0.lines.removeSubrange(..<10) }

    #expect(page.shown() == "30 31 32 33 34")
    #expect(try page.port.anchor == nil)
  }
}
