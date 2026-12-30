import Synchronization
import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

/// A leaf that takes any main-axis length from its minimum up and keeps its cross depth.
private struct FlexibleLeaf: LeafView, Equatable {
  let axis: Axis
  let ideal: TerminalSize
  let minimum: TerminalSize

  init(minimum: Int = 0, ideal: Int, cross: Int = 1, axis: Axis = .horizontal) {
    self.axis = axis
    switch axis {
    case .horizontal:
      self.minimum = TerminalSize(columns: minimum, rows: cross)
      self.ideal = TerminalSize(columns: ideal, rows: cross)
    case .vertical:
      self.minimum = TerminalSize(columns: cross, rows: minimum)
      self.ideal = TerminalSize(columns: cross, rows: ideal)
    }
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    switch axis {
    case .horizontal:
      TerminalSize(
        columns: resolved(proposal.width, minimum: minimum.columns, ideal: ideal.columns),
        rows: ideal.rows
      )
    case .vertical:
      TerminalSize(
        columns: ideal.columns,
        rows: resolved(proposal.height, minimum: minimum.rows, ideal: ideal.rows)
      )
    }
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {}

  private func resolved(_ proposal: Int?, minimum: Int, ideal: Int) -> Int {
    guard let proposal else {
      return ideal
    }
    return max(proposal, minimum)
  }
}

private struct IntrinsicLeaf: LeafView, Equatable {
  let ideal: TerminalSize
  let minimum: TerminalSize

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(
      columns: resolved(proposal.width, minimum: minimum.columns, ideal: ideal.columns),
      rows: resolved(proposal.height, minimum: minimum.rows, ideal: ideal.rows)
    )
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {}

  private func resolved(_ proposal: Int?, minimum: Int, ideal: Int) -> Int {
    guard let proposal else {
      return ideal
    }
    return min(max(proposal, minimum), ideal)
  }
}

private struct LeadingLayout: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews.reduce(into: TerminalSize(columns: 0, rows: 0)) { result, subview in
      let size = subview.sizeThatFits(.unspecified)
      result = TerminalSize(
        columns: result.columns + size.columns,
        rows: max(result.rows, size.rows)
      )
    }
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    var column = bounds.origin.column
    for subview in subviews {
      let size = subview.sizeThatFits(.unspecified)
      subview.place(
        at: TerminalPosition(column: column, row: bounds.origin.row),
        proposal: .unspecified
      )
      column += size.columns
    }
  }
}

private func laidOut<Root: View>(
  size: TerminalSize,
  @ViewBuilder root: @escaping () -> Root
) -> ViewGraph {
  let graph = ViewGraph(root: root, size: size)
  graph.layoutIfNeeded()
  return graph
}

private func nodes<T>(of type: T.Type, in graph: ViewGraph) -> [NodeDiagnostics] {
  graph.diagnostics.nodes.filter { $0.viewType == String(reflecting: type) }
}

private func flexibleFrames(in graph: ViewGraph) -> [Rect] {
  nodes(of: FlexibleLeaf.self, in: graph).map(\.frame)
}

private struct ConstraintFixture: Sendable {
  let constraint: FlexConstraint?
  let expectedWidth: Int
  let ideal: Int
  let name: String
}

@Test(arguments: [
  ConstraintFixture(constraint: .length(4), expectedWidth: 4, ideal: 8, name: "length"),
  ConstraintFixture(
    constraint: .percentage(25), expectedWidth: 5, ideal: 8, name: "percentage"),
  ConstraintFixture(constraint: .ratio(1, 4), expectedWidth: 5, ideal: 8, name: "ratio"),
  ConstraintFixture(constraint: .max(4), expectedWidth: 4, ideal: 8, name: "max"),
  ConstraintFixture(constraint: .min(3), expectedWidth: 20, ideal: 6, name: "min"),
  ConstraintFixture(constraint: .fill(2), expectedWidth: 20, ideal: 6, name: "fill"),
  ConstraintFixture(constraint: nil, expectedWidth: 20, ideal: 6, name: "default"),
])
private func `flex resolves every public constraint and the default constraint`(
  _ fixture: ConstraintFixture
) {
  let graph = laidOut(size: TerminalSize(columns: 20, rows: 3)) {
    Flex(.horizontal) {
      if let constraint = fixture.constraint {
        FlexibleLeaf(minimum: 1, ideal: fixture.ideal).flex(constraint)
      } else {
        FlexibleLeaf(minimum: 1, ideal: fixture.ideal)
      }
    }
  }

  #expect(
    flexibleFrames(in: graph).map(\.size.columns) == [fixture.expectedWidth],
    Comment(rawValue: fixture.name)
  )
}

@Test
func `flex rejects invalid public constraints`() async {
  await #expect(processExitsWith: .failure) {
    _ = FlexibleLeaf(ideal: 1).flex(.length(-1))
  }
  await #expect(processExitsWith: .failure) {
    _ = FlexibleLeaf(ideal: 1).flex(.min(-1))
  }
  await #expect(processExitsWith: .failure) {
    _ = FlexibleLeaf(ideal: 1).flex(.max(-1))
  }
  await #expect(processExitsWith: .failure) {
    _ = FlexibleLeaf(ideal: 1).flex(.percentage(-1))
  }
  await #expect(processExitsWith: .failure) {
    _ = FlexibleLeaf(ideal: 1).flex(.percentage(101))
  }
  await #expect(processExitsWith: .failure) {
    _ = FlexibleLeaf(ideal: 1).flex(.ratio(-1, 1))
  }
  await #expect(processExitsWith: .failure) {
    _ = FlexibleLeaf(ideal: 1).flex(.ratio(1, 0))
  }
  await #expect(processExitsWith: .failure) {
    _ = FlexibleLeaf(ideal: 1).flex(.fill(-1))
  }
}

@Test
func `flex rejects negative spacing and line spacing`() async {
  await #expect(processExitsWith: .failure) {
    _ = Flex(.horizontal, spacing: -1) {
      FlexibleLeaf(ideal: 1)
    }
  }
  await #expect(processExitsWith: .failure) {
    _ = Flex(.horizontal, wrap: .wrap(lineSpacing: -1)) {
      FlexibleLeaf(ideal: 1)
    }
  }
}

private struct WeightFixture: Sendable, CustomTestStringConvertible {
  let children: [(ideal: Int, weight: Int)]
  let expected: [Int]
  let width: Int

  var testDescription: String {
    "\(children.map { "\($0.ideal)w\($0.weight)" }) at \(width)"
  }
}

// Each pair of fills is wider than the space, so the fill phase must give cells back. The
// cells kept are shared by weight from zero, capped at each child's ideal, with the odd
// cells to the earliest children, so a heavier fill never ends below a lighter one.
@Test(arguments: [
  WeightFixture(children: [(30, 1), (30, 2)], expected: [14, 26], width: 40),
  WeightFixture(children: [(30, 2), (30, 1)], expected: [27, 13], width: 40),
  WeightFixture(children: [(30, 1), (30, 1)], expected: [21, 20], width: 41),
  WeightFixture(
    children: [(20, 1), (20, 2), (20, 3)], expected: [5, 10, 15], width: 30),
  WeightFixture(children: [(5, 2), (30, 1)], expected: [5, 15], width: 20),
  WeightFixture(children: [(60, 1), (60, 3)], expected: [20, 60], width: 80),
])
private func `flex keeps fill weight order when children overflow`(
  _ fixture: WeightFixture
) {
  let graph = laidOut(size: TerminalSize(columns: fixture.width, rows: 1)) {
    Flex(.horizontal) {
      ForEach(Array(fixture.children.enumerated()), id: \.offset) { _, child in
        FlexibleLeaf(ideal: child.ideal).flex(.fill(child.weight))
      }
    }
  }

  #expect(flexibleFrames(in: graph).map(\.size.columns) == fixture.expected)
}

private struct AlignmentFixture: Sendable, CustomTestStringConvertible {
  let alignment: FlexAlignment
  let horizontal: Int
  let vertical: Int

  var testDescription: String {
    "\(alignment)"
  }
}

// A horizontal Flex places a one-row child beside a three-row one; a vertical Flex places
// a one-column child below an eight-column one. The offset is the child's cross origin.
@Test(arguments: [
  AlignmentFixture(alignment: .start, horizontal: 0, vertical: 0),
  AlignmentFixture(alignment: .center, horizontal: 1, vertical: 3),
  AlignmentFixture(alignment: .end, horizontal: 2, vertical: 7),
])
private func `flex places a child smaller than the cross extent by its alignment`(
  _ fixture: AlignmentFixture
) {
  let horizontal = laidOut(size: TerminalSize(columns: 10, rows: 3)) {
    Flex(.horizontal, spacing: 1, alignment: fixture.alignment) {
      intrinsic(columns: 1, rows: 3).flex(.length(1))
      intrinsic(columns: 1, rows: 1).flex(.length(1))
    }
  }
  let vertical = laidOut(size: TerminalSize(columns: 8, rows: 5)) {
    Flex(.vertical, spacing: 1, alignment: fixture.alignment) {
      intrinsic(columns: 8, rows: 1).flex(.length(1))
      intrinsic(columns: 1, rows: 1).flex(.length(1))
    }
  }

  #expect(
    intrinsicFrames(in: horizontal) == [
      Rect(column: 0, row: 0, columns: 1, rows: 3),
      Rect(column: 2, row: fixture.horizontal, columns: 1, rows: 1),
    ])
  #expect(
    intrinsicFrames(in: vertical) == [
      Rect(column: 0, row: 0, columns: 8, rows: 1),
      Rect(column: fixture.vertical, row: 2, columns: 1, rows: 1),
    ])
}

private func intrinsic(columns: Int, rows: Int) -> IntrinsicLeaf {
  let size = TerminalSize(columns: columns, rows: rows)
  return IntrinsicLeaf(ideal: size, minimum: size)
}

private func intrinsicFrames(in graph: ViewGraph) -> [Rect] {
  nodes(of: IntrinsicLeaf.self, in: graph).map(\.frame)
}

/// Five capped tags, 30, 20, 25, 10, and 40 cells wide, one spacing cell apart: each
/// keeps its ideal width and takes no surplus, so the lines show where they break.
@ViewBuilder
private func tags(lineSpacing: Int = 0) -> some View {
  Flex(.horizontal, spacing: 1, wrap: .wrap(lineSpacing: lineSpacing)) {
    FlexibleLeaf(ideal: 30).flex(.max(30))
    FlexibleLeaf(ideal: 20).flex(.max(20))
    FlexibleLeaf(ideal: 25).flex(.max(25))
    FlexibleLeaf(ideal: 10).flex(.max(10))
    FlexibleLeaf(ideal: 40).flex(.max(40))
  }
}

private func flexSize(in graph: ViewGraph) throws -> TerminalSize {
  let node = try #require(graph.diagnostics.nodes.first { $0.viewType.contains("Flex<") })
  return try #require(node.measuredSize)
}

@Test
func `wrapped flex starts a new line when the next child would pass the width`() throws {
  let desktop = laidOut(size: TerminalSize(columns: 80, rows: 4)) { tags() }
  let reported = laidOut(size: TerminalSize(columns: 77, rows: 4)) { tags() }
  let mobile = laidOut(size: TerminalSize(columns: 40, rows: 4)) { tags() }
  let spaced = laidOut(size: TerminalSize(columns: 40, rows: 8)) { tags(lineSpacing: 1) }

  // At 80: 30 + 1 + 20 + 1 + 25 is 77, and the 10 would make 88, so it opens line 2.
  let desktopFrames = [
    Rect(column: 0, row: 0, columns: 30, rows: 1),
    Rect(column: 31, row: 0, columns: 20, rows: 1),
    Rect(column: 52, row: 0, columns: 25, rows: 1),
    Rect(column: 0, row: 1, columns: 10, rows: 1),
    Rect(column: 11, row: 1, columns: 40, rows: 1),
  ]
  #expect(flexibleFrames(in: desktop) == desktopFrames)
  #expect(try flexSize(in: desktop) == TerminalSize(columns: 77, rows: 2))
  // Re-proposed the 77 columns it reported, it keeps the same lines.
  #expect(flexibleFrames(in: reported) == desktopFrames)
  // At 40: 30 alone, 20 alone, 25 + 1 + 10 is 36, and 40 fills the last line exactly.
  #expect(
    flexibleFrames(in: mobile) == [
      Rect(column: 0, row: 0, columns: 30, rows: 1),
      Rect(column: 0, row: 1, columns: 20, rows: 1),
      Rect(column: 0, row: 2, columns: 25, rows: 1),
      Rect(column: 26, row: 2, columns: 10, rows: 1),
      Rect(column: 0, row: 3, columns: 40, rows: 1),
    ])
  #expect(try flexSize(in: mobile) == TerminalSize(columns: 40, rows: 4))
  // Line spacing puts one row between lines and none after the last.
  #expect(flexibleFrames(in: spaced).map(\.origin.row) == [0, 2, 4, 4, 6])
  #expect(try flexSize(in: spaced) == TerminalSize(columns: 40, rows: 7))
}

@Test
func `wrapped flex solves each line by the fill minimum and maximum rules`() throws {
  func content() -> some View {
    Flex(.horizontal, spacing: 1, wrap: .wrap) {
      FlexibleLeaf(ideal: 10).flex(.fill(1))
      FlexibleLeaf(ideal: 12).flex(.length(12))
      FlexibleLeaf(ideal: 10).flex(.fill(2))
      FlexibleLeaf(ideal: 9).flex(.max(6))
      FlexibleLeaf(ideal: 3).flex(.min(8))
    }
  }
  let desktop = laidOut(size: TerminalSize(columns: 80, rows: 2)) { content() }
  let mobile = laidOut(size: TerminalSize(columns: 40, rows: 2)) { content() }

  // At 80 the slots 10, 12, 10, 6, and 8 fit one line, and its 30 spare cells go 1:2:1 to
  // the fills and the min child, the odd cell to the first.
  #expect(
    flexibleFrames(in: desktop) == [
      Rect(column: 0, row: 0, columns: 18, rows: 1),
      Rect(column: 19, row: 0, columns: 12, rows: 1),
      Rect(column: 32, row: 0, columns: 25, rows: 1),
      Rect(column: 58, row: 0, columns: 6, rows: 1),
      Rect(column: 65, row: 0, columns: 15, rows: 1),
    ])
  #expect(try flexSize(in: desktop) == TerminalSize(columns: 80, rows: 1))
  // At 40 the max(6) child would make the first line 41, so it opens line 2. Line 1
  // shares its 6 spare cells 1:2 between the fills; on line 2 the min child takes all 25.
  #expect(
    flexibleFrames(in: mobile) == [
      Rect(column: 0, row: 0, columns: 12, rows: 1),
      Rect(column: 13, row: 0, columns: 12, rows: 1),
      Rect(column: 26, row: 0, columns: 14, rows: 1),
      Rect(column: 0, row: 1, columns: 6, rows: 1),
      Rect(column: 7, row: 1, columns: 33, rows: 1),
    ])
  #expect(try flexSize(in: mobile) == TerminalSize(columns: 40, rows: 2))
}

@Test
func `wrapped flex gives a child wider than the line a line of its own at its width`() {
  let graph = laidOut(size: TerminalSize(columns: 40, rows: 3)) {
    Flex(.horizontal, spacing: 1, wrap: .wrap) {
      FlexibleLeaf(ideal: 9).flex(.max(9))
      FlexibleLeaf(ideal: 50).flex(.length(50))
      FlexibleLeaf(ideal: 3).flex(.length(3))
    }
  }

  #expect(
    flexibleFrames(in: graph) == [
      Rect(column: 0, row: 0, columns: 9, rows: 1),
      Rect(column: 0, row: 1, columns: 40, rows: 1),
      Rect(column: 0, row: 2, columns: 3, rows: 1),
    ])
}

@Test
func `wrapped flex keeps one line when unbounded and one child a line at zero`() throws {
  let unspecified = laidOut(size: TerminalSize(columns: 200, rows: 1)) {
    LeadingLayout { tags() }
  }
  let zero = laidOut(size: TerminalSize(columns: 0, rows: 5)) { tags() }

  #expect(flexibleFrames(in: unspecified).map(\.origin.row) == [0, 0, 0, 0, 0])
  #expect(try flexSize(in: unspecified) == TerminalSize(columns: 129, rows: 1))
  #expect(
    flexibleFrames(in: zero).map(\.origin)
      == (0..<5).map {
        TerminalPosition(column: 0, row: $0)
      })
  #expect(try flexSize(in: zero) == TerminalSize(columns: 0, rows: 5))
}

/// Proposes `proposal` to its one child, whatever it was offered.
private struct ProposingLayout: Layout {
  let proposal: ProposedSize

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews.first?.sizeThatFits(self.proposal) ?? TerminalSize(columns: 0, rows: 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(at: bounds.origin, proposal: self.proposal)
  }
}

/// Lays out `content` under `proposal` in a screen large enough for every case.
private func proposed<Content: View>(
  _ width: Int?,
  _ height: Int? = nil,
  @ViewBuilder content: @escaping () -> Content
) -> ViewGraph {
  laidOut(size: TerminalSize(columns: 100, rows: 24)) {
    ProposingLayout(proposal: ProposedSize(width: width, height: height)) { content() }
  }
}

private func textFrames(in graph: ViewGraph) -> [Rect] {
  nodes(of: TextRows.self, in: graph).map(\.frame)
}

/// The wrapped tags of `flex.md`'s anatomy: Text children of 5, 8, 3, and 6 cells.
private func textTags(spacing: Int = 1) -> some View {
  Flex(.horizontal, spacing: spacing, wrap: .wrap) {
    TextRows("swift")
    TextRows("terminal")
    TextRows("tui")
    TextRows("layout")
  }
}

@Test
func `wrapped flex gives each child a line at width zero whatever its spacing`() throws {
  let zero = proposed(0) { textTags(spacing: 0) }
  let one = proposed(1) { textTags(spacing: 0) }

  #expect(textFrames(in: zero).map(\.origin.row) == [0, 1, 2, 3])
  #expect(try flexSize(in: zero) == TerminalSize(columns: 0, rows: 4))
  // At one column each tag wraps to one grapheme a row.
  #expect(textFrames(in: one).map(\.origin.row) == [0, 5, 13, 16])
  #expect(try flexSize(in: one) == TerminalSize(columns: 1, rows: 22))
}

@Test
func `wrapped flex sizes the text tags by the table of its page`() throws {
  let cases: [(width: Int?, height: Int?, size: TerminalSize)] = [
    (nil, nil, TerminalSize(columns: 25, rows: 1)),
    (25, 1, TerminalSize(columns: 25, rows: 1)),
    (16, nil, TerminalSize(columns: 14, rows: 2)),
    (10, nil, TerminalSize(columns: 10, rows: 3)),
    (8, nil, TerminalSize(columns: 8, rows: 4)),
    (6, nil, TerminalSize(columns: 6, rows: 5)),
    (0, nil, TerminalSize(columns: 0, rows: 4)),
    (80, 24, TerminalSize(columns: 25, rows: 1)),
    (16, 1, TerminalSize(columns: 14, rows: 2)),
  ]
  let sizes = try cases.map { width, height, _ in
    try flexSize(in: proposed(width, height) { textTags() })
  }

  #expect(sizes == cases.map(\.size))
}

@Test
func `wrapped flex never splits a child at a wide grapheme`() throws {
  func cities() -> some View {
    Flex(.horizontal, spacing: 1, wrap: .wrap) {
      TextRows("東京")
      TextRows("大阪")
      TextRows("札幌")
    }
  }
  let sizes = try [9, 8, 3].map { width in
    try flexSize(in: proposed(width) { cities() })
  }
  let narrow = proposed(3) { cities() }

  // Each name is four display cells; at eight columns each stays whole on its own line,
  // and under three each wraps between its graphemes to two rows of two cells.
  #expect(
    sizes == [
      TerminalSize(columns: 9, rows: 2),
      TerminalSize(columns: 4, rows: 3),
      TerminalSize(columns: 3, rows: 6),
    ])
  #expect(
    textFrames(in: narrow).map(\.size)
      == Array(repeating: .init(columns: 2, rows: 2), count: 3))
}

@Test
func `wrapped flex wraps within the allocation its stack gives it`() throws {
  func chips() -> some View {
    HStack(spacing: 1) {
      TextRows(">")
      Flex(.horizontal, spacing: 1, wrap: .wrap) {
        TextRows("sol")
        TextRows("terra")
        TextRows("kimi")
        TextRows("fable")
      }
    }
  }
  func flexFrame(_ graph: ViewGraph) throws -> Rect {
    let flex = graph.diagnostics.nodes.first {
      $0.viewType.hasPrefix("TesseraLayout.Flex<")
    }
    return try #require(flex).frame
  }

  #expect(
    try flexFrame(proposed(14) { chips() })
      == Rect(column: 2, row: 0, columns: 10, rows: 2))
  #expect(
    try flexFrame(proposed(nil) { chips() })
      == Rect(column: 2, row: 0, columns: 20, rows: 1))
}

@Test
func `wrapped flex resolves relative children against their own line's extent`() throws {
  func quarters() -> some View {
    Flex(.horizontal, spacing: 1, wrap: .wrap) {
      FlexibleLeaf(ideal: 1).flex(.percentage(25))
      FlexibleLeaf(ideal: 1).flex(.percentage(25))
      FlexibleLeaf(ideal: 1).flex(.percentage(25))
      FlexibleLeaf(ideal: 1).flex(.percentage(25))
    }
  }
  let wide = proposed(80) { quarters() }
  let reported = proposed(79) { quarters() }
  let halves = proposed(80) {
    Flex(.horizontal, spacing: 1, wrap: .wrap) {
      FlexibleLeaf(ideal: 1).flex(.percentage(50))
      FlexibleLeaf(ideal: 1).flex(.percentage(50))
    }
  }

  // Four quarters of the 77 cells their line has after three spacing cells fit one line,
  // as without wrapping, and the 79 columns it reports give the same line.
  #expect(flexibleFrames(in: wide).map(\.origin.column) == [0, 20, 40, 60])
  #expect(flexibleFrames(in: wide).map(\.size.columns) == [19, 19, 19, 19])
  #expect(try flexSize(in: wide) == TerminalSize(columns: 79, rows: 1))
  #expect(flexibleFrames(in: reported) == flexibleFrames(in: wide))
  // Two halves of the 79 cells after one spacing cell share a line.
  #expect(
    flexibleFrames(in: halves).map(\.origin) == [
      .init(column: 0, row: 0), .init(column: 40, row: 0),
    ])
}

@Test
func `wrapped flex keeps unannotated children at their ideal widths`() throws {
  func words() -> some View {
    Flex(.horizontal, spacing: 1, wrap: .wrap) {
      FlexibleLeaf(ideal: 5)
      FlexibleLeaf(ideal: 8)
      FlexibleLeaf(ideal: 3)
      FlexibleLeaf(ideal: 6)
    }
  }
  // A one-row proposal keeps each child one row tall and never changes where lines break.
  let wide = laidOut(size: TerminalSize(columns: 16, rows: 1)) { words() }
  let narrow = laidOut(size: TerminalSize(columns: 6, rows: 1)) { words() }

  // At 16 the 3 would make line 1 18 cells; neither line takes its spare cells.
  #expect(
    flexibleFrames(in: wide) == [
      Rect(column: 0, row: 0, columns: 5, rows: 1),
      Rect(column: 6, row: 0, columns: 8, rows: 1),
      Rect(column: 0, row: 1, columns: 3, rows: 1),
      Rect(column: 4, row: 1, columns: 6, rows: 1),
    ])
  #expect(try flexSize(in: wide) == TerminalSize(columns: 14, rows: 2))
  // At 6 the 8 is alone on its line at the line's width.
  #expect(flexibleFrames(in: narrow).map(\.size.columns) == [5, 6, 3, 6])
  #expect(try flexSize(in: narrow) == TerminalSize(columns: 6, rows: 4))
}

@Test
func `wrapped flex aligns each child within its own line's cross extent`() {
  func content(_ alignment: FlexAlignment) -> some View {
    Flex(.horizontal, spacing: 1, alignment: alignment, wrap: .wrap(lineSpacing: 1)) {
      intrinsic(columns: 2, rows: 3).flex(.length(2))
      intrinsic(columns: 2, rows: 1).flex(.length(2))
      intrinsic(columns: 3, rows: 2).flex(.length(3))
      intrinsic(columns: 1, rows: 1).flex(.length(1))
    }
  }
  let rows = [FlexAlignment.start, .center, .end].map { alignment in
    intrinsicFrames(
      in: laidOut(size: TerminalSize(columns: 5, rows: 8)) { content(alignment) }
    ).map(\.origin.row)
  }

  // Line 1 is three rows deep and line 2, one spacing row later, two.
  #expect(rows == [[0, 0, 4, 4], [0, 1, 4, 4], [0, 2, 4, 5]])
}

@Test
func `flex saturates overflowing relative allocation without wrapping negative`() throws {
  let graph = laidOut(size: TerminalSize(columns: Int.max, rows: 1)) {
    Flex(.horizontal) {
      FlexibleLeaf(ideal: 1).flex(.ratio(Int.max, 1))
    }
  }

  #expect(
    try #require(flexibleFrames(in: graph).first)
      == Rect(column: 0, row: 0, columns: Int.max, rows: 1))
}

@Test
func `flex resolves fixed fill and capped children in normative order`() {
  let exact = laidOut(size: TerminalSize(columns: 16, rows: 1)) {
    Flex(.horizontal, spacing: 1) {
      FlexibleLeaf(ideal: 4).flex(.length(4))
      FlexibleLeaf(ideal: 6).flex(.fill(1))
      FlexibleLeaf(ideal: 8).flex(.max(4))
    }
  }
  let tight = laidOut(size: TerminalSize(columns: 8, rows: 1)) {
    Flex(.horizontal, spacing: 1) {
      FlexibleLeaf(ideal: 4).flex(.length(4))
      FlexibleLeaf(ideal: 6).flex(.fill(1))
      FlexibleLeaf(ideal: 8).flex(.max(4))
    }
  }
  let capped = laidOut(size: TerminalSize(columns: 30, rows: 1)) {
    Flex(.horizontal, spacing: 1) {
      FlexibleLeaf(ideal: 8).flex(.max(4))
      FlexibleLeaf(ideal: 8).flex(.max(6))
    }
  }

  #expect(
    flexibleFrames(in: exact) == [
      Rect(column: 0, row: 0, columns: 4, rows: 1),
      Rect(column: 5, row: 0, columns: 6, rows: 1),
      Rect(column: 12, row: 0, columns: 4, rows: 1),
    ])
  #expect(
    flexibleFrames(in: tight) == [
      Rect(column: 0, row: 0, columns: 4, rows: 1),
      Rect(column: 5, row: 0, columns: 0, rows: 1),
      Rect(column: 6, row: 0, columns: 4, rows: 1),
    ])
  #expect(
    flexibleFrames(in: capped) == [
      Rect(column: 0, row: 0, columns: 4, rows: 1),
      Rect(column: 5, row: 0, columns: 6, rows: 1),
    ])
}

@Test
func `flex gives positive weighted remainder cells to earlier children first`() {
  let equal = laidOut(size: TerminalSize(columns: 5, rows: 1)) {
    Flex(.horizontal) {
      FlexibleLeaf(ideal: 0).flex(.fill(1))
      FlexibleLeaf(ideal: 0).flex(.fill(1))
      FlexibleLeaf(ideal: 0).flex(.fill(1))
    }
  }
  let weighted = laidOut(size: TerminalSize(columns: 4, rows: 1)) {
    Flex(.horizontal) {
      FlexibleLeaf(ideal: 0).flex(.fill(2))
      FlexibleLeaf(ideal: 0).flex(.fill(1))
    }
  }

  #expect(
    flexibleFrames(in: equal) == [
      Rect(column: 0, row: 0, columns: 2, rows: 1),
      Rect(column: 2, row: 0, columns: 2, rows: 1),
      Rect(column: 4, row: 0, columns: 1, rows: 1),
    ])
  #expect(
    flexibleFrames(in: weighted) == [
      Rect(column: 0, row: 0, columns: 3, rows: 1),
      Rect(column: 3, row: 0, columns: 1, rows: 1),
    ])
}

@Test
func `flex allocates higher priority growth before lower priority growth`() {
  let graph = laidOut(size: TerminalSize(columns: 5, rows: 1)) {
    Flex(.horizontal) {
      FlexibleLeaf(ideal: 0).flex(.fill(1))
      FlexibleLeaf(ideal: 0).flex(.fill(1)).layoutPriority(1)
    }
  }

  #expect(
    flexibleFrames(in: graph) == [
      Rect(column: 0, row: 0, columns: 0, rows: 1),
      Rect(column: 0, row: 0, columns: 5, rows: 1),
    ])
}

@Test
func `flex compresses fill then minimum items by ascending priority`() {
  let priority = laidOut(size: TerminalSize(columns: 6, rows: 1)) {
    Flex(.horizontal) {
      FlexibleLeaf(ideal: 5).flex(.fill(1)).layoutPriority(1)
      FlexibleLeaf(ideal: 5).flex(.fill(1))
    }
  }
  let phases = laidOut(size: TerminalSize(columns: 4, rows: 1)) {
    Flex(.horizontal) {
      FlexibleLeaf(minimum: 2, ideal: 5).flex(.min(2))
      FlexibleLeaf(ideal: 4).flex(.fill(1))
    }
  }
  let laterRemainder = laidOut(size: TerminalSize(columns: 8, rows: 1)) {
    Flex(.horizontal) {
      FlexibleLeaf(ideal: 3)
      FlexibleLeaf(ideal: 3)
      FlexibleLeaf(ideal: 3)
    }
  }

  #expect(
    flexibleFrames(in: priority) == [
      Rect(column: 0, row: 0, columns: 5, rows: 1),
      Rect(column: 5, row: 0, columns: 1, rows: 1),
    ])
  #expect(
    flexibleFrames(in: phases) == [
      Rect(column: 0, row: 0, columns: 4, rows: 1),
      Rect(column: 4, row: 0, columns: 0, rows: 1),
    ])
  #expect(
    flexibleFrames(in: laterRemainder) == [
      Rect(column: 0, row: 0, columns: 3, rows: 1),
      Rect(column: 3, row: 0, columns: 3, rows: 1),
      Rect(column: 6, row: 0, columns: 2, rows: 1),
    ])
}

@Test
func `flex clips trailing fixed children when hard floors exceed the proposal`() throws {
  let graph = laidOut(size: TerminalSize(columns: 6, rows: 1)) {
    Flex(.horizontal, spacing: 1) {
      FlexibleLeaf(ideal: 4).flex(.length(4))
      FlexibleLeaf(ideal: 4).flex(.length(4))
    }
  }
  let leaves = nodes(of: FlexibleLeaf.self, in: graph)

  #expect(
    leaves.map(\.frame) == [
      Rect(column: 0, row: 0, columns: 4, rows: 1),
      Rect(column: 5, row: 0, columns: 4, rows: 1),
    ])
  #expect(try #require(leaves.last).clip == Rect(column: 5, row: 0, columns: 1, rows: 1))
}

@Test
func `flex reports initial allocations when its main axis is unspecified`() {
  let graph = laidOut(size: TerminalSize(columns: 30, rows: 2)) {
    LeadingLayout {
      Flex(.horizontal, spacing: 1) {
        FlexibleLeaf(ideal: 4).flex(.length(4))
        FlexibleLeaf(ideal: 6).flex(.fill(1))
        FlexibleLeaf(ideal: 8).flex(.max(4))
      }
    }
  }

  #expect(
    flexibleFrames(in: graph) == [
      Rect(column: 0, row: 0, columns: 4, rows: 1),
      Rect(column: 5, row: 0, columns: 6, rows: 1),
      Rect(column: 12, row: 0, columns: 4, rows: 1),
    ])
}

@Test
func `flex handles empty single and vertical content without outer spacing`() throws {
  let empty = laidOut(size: TerminalSize(columns: 8, rows: 5)) {
    Flex(.horizontal, spacing: 3) {
      ForEach([Int](), id: \.self) { _ in
        FlexibleLeaf(ideal: 1)
      }
    }
  }
  let single = laidOut(size: TerminalSize(columns: 8, rows: 5)) {
    LeadingLayout {
      Flex(.horizontal, spacing: 3) {
        FlexibleLeaf(ideal: 2).flex(.length(2))
      }
    }
  }
  let vertical = laidOut(size: TerminalSize(columns: 4, rows: 7)) {
    Flex(.vertical, spacing: 1) {
      FlexibleLeaf(ideal: 2, cross: 2, axis: .vertical).flex(.length(2))
      FlexibleLeaf(ideal: 4, cross: 3, axis: .vertical).flex(.fill(1))
    }
  }

  #expect(flexibleFrames(in: empty).isEmpty)
  #expect(flexibleFrames(in: single) == [Rect(column: 0, row: 0, columns: 2, rows: 1)])
  // Each child keeps the cross width it measured, as children of a line do.
  #expect(
    flexibleFrames(in: vertical) == [
      Rect(column: 0, row: 0, columns: 2, rows: 2),
      Rect(column: 0, row: 3, columns: 3, rows: 4),
    ])
}

@Test
func `flex publishes its axis to descendant Divider and Spacer views`() throws {
  let horizontal = laidOut(size: TerminalSize(columns: 8, rows: 4)) {
    Flex(.horizontal) {
      Divider().flex(.length(1))
      Spacer().flex(.fill(1))
    }
  }
  let vertical = laidOut(size: TerminalSize(columns: 4, rows: 8)) {
    Flex(.vertical) {
      Divider().flex(.length(1))
      Spacer().flex(.fill(1))
    }
  }

  #expect(
    try #require(nodes(of: Divider.self, in: horizontal).first).frame.size.columns == 1)
  #expect(try #require(nodes(of: Divider.self, in: vertical).first).frame.size.rows == 1)
}

private struct PublicConstraintConsumer: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    guard let subview = subviews.first else {
      return TerminalSize(columns: 0, rows: 0)
    }
    let constraint: FlexConstraint? = subview[FlexConstraint.self]
    return constraint == .length(7)
      ? TerminalSize(columns: 7, rows: 1)
      : TerminalSize(columns: 0, rows: 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(
      at: bounds.origin,
      proposal: ProposedSize(width: bounds.size.columns, height: bounds.size.rows)
    )
  }
}

@Test
func `custom layouts consume Flex constraints through public layout value APIs`() {
  let graph = laidOut(size: TerminalSize(columns: 10, rows: 2)) {
    PublicConstraintConsumer {
      FlexibleLeaf(ideal: 7).flex(.length(7))
    }
  }

  #expect(
    graph.diagnostics.nodes.first?.measuredSize == TerminalSize(columns: 7, rows: 1))
}

// `LeafView.sizeThatFits` is a synchronous, non-async requirement of the layout pass, so
// an actor cannot back this recorder; a `Mutex` is the smallest Sendable guard for it.
private final class MeasurementRecorder: Sendable {
  private let storage = Mutex<[ProposedSize]>([])

  var proposals: [ProposedSize] {
    storage.withLock { $0 }
  }

  func record(_ proposal: ProposedSize) {
    storage.withLock { $0.append(proposal) }
  }
}

private struct CountingLeaf: LeafView {
  let recorder: MeasurementRecorder

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    recorder.record(proposal)
    return TerminalSize(columns: proposal.width ?? 4, rows: proposal.height ?? 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {}
}

@Test
func `flex reuses per pass measurements for repeated proposals`() {
  let recorder = MeasurementRecorder()
  _ = laidOut(size: TerminalSize(columns: 4, rows: 1)) {
    Flex(.horizontal) {
      CountingLeaf(recorder: recorder).flex(.length(4))
    }
  }

  #expect(
    Set(recorder.proposals)
      == Set([
        ProposedSize(width: nil, height: 1),
        ProposedSize(width: 0, height: 1),
        ProposedSize(width: 4, height: 1),
      ]))
  #expect(recorder.proposals.count == 3)
}

private struct DisjointClipLayout: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 1, rows: proposal.height ?? 1)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(
      at: bounds.origin,
      proposal: ProposedSize(width: 1, height: 1),
      clip: Rect(
        column: bounds.origin.column + bounds.size.columns + 1,
        row: bounds.origin.row,
        columns: 1,
        rows: 1
      )
    )
  }
}

@Test
func `explicit child clip disjoint from its parent produces an empty clip`() throws {
  let graph = laidOut(size: TerminalSize(columns: 1, rows: 1)) {
    DisjointClipLayout {
      TextRows("X")
    }
  }

  #expect(try #require(nodes(of: TextRows.self, in: graph).first).clip.isEmpty)
}
