import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@testable import TesseraLayout

/// Words that wrap at the proposed width, breaking a word longer than the width between
/// characters, and draw their lines. Text in this library does not wrap, so the page's
/// fixtures are written with this leaf.
private struct Words: LeafView, Equatable {
  let text: String

  init(_ text: String) {
    self.text = text
  }

  func lines(width: Int?) -> [String] {
    guard let width else {
      return [text]
    }
    guard width > 0 else {
      return [""]
    }
    var lines: [String] = []
    var line = ""
    for word in text.split(separator: " ").map(String.init) {
      var word = word
      while word.count > width {
        if !line.isEmpty {
          lines.append(line)
          line = ""
        }
        lines.append(String(word.prefix(width)))
        word = String(word.dropFirst(width))
      }
      if line.isEmpty {
        line = word
      } else if line.count + 1 + word.count <= width {
        line += " " + word
      } else {
        lines.append(line)
        line = word
      }
    }
    lines.append(line)
    return lines
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    let lines = lines(width: proposal.width)
    let rows = min(lines.count, proposal.height ?? lines.count)
    return TerminalSize(columns: lines.map(\.count).max() ?? 0, rows: rows)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    for (row, line) in lines(width: region.bounds.size.columns).enumerated()
    where row < region.bounds.size.rows {
      region.write(line, at: TerminalPosition(column: 0, row: row))
    }
  }
}

/// Proposes `proposal` to its one child, whatever it is offered, and reports the child.
private struct Probe: Layout {
  let proposal: ProposedSize

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews.first?.sizeThatFits(self.proposal) ?? TerminalSize(columns: 0, rows: 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(at: bounds.origin, proposal: self.proposal)
  }
}

private var region: some View {
  ViewThatFits(in: .horizontal) {
    HStack(spacing: 1) {
      Words("Region")
      Words("Frankfurt")
    }
    VStack {
      Words("Region")
      Words("Frankfurt")
    }
  }
}

private var deploying: some View {
  ViewThatFits(in: .vertical) {
    Words("Deploying to Frankfurt")
    Words("Deploying")
  }
}

@MainActor
private func graph<Root: View>(
  _ size: TerminalSize = TerminalSize(columns: 80, rows: 24),
  @ViewBuilder _ root: @escaping () -> Root
) -> ViewGraph {
  let graph = ViewGraph(root: root, size: size)
  graph.layoutIfNeeded()
  return graph
}

/// The size `view` reports when its parent proposes `width` by `height`.
@MainActor
private func size<Content: View>(
  _ view: Content,
  _ width: Int?,
  _ height: Int?
) -> TerminalSize? {
  let graph = graph {
    Probe(proposal: ProposedSize(width: width, height: height)) { view }
  }
  return graph.diagnostics.nodes
    .first { $0.viewType.hasPrefix("TesseraLayout.ViewThatFits<") }?.measuredSize
}

private func frames(in graph: ViewGraph, of prefix: String) -> [Rect] {
  graph.diagnostics.nodes.filter { $0.viewType.hasPrefix(prefix) }.map(\.frame)
}

@MainActor
private func drawn(_ graph: ViewGraph, _ size: TerminalSize) -> String {
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<size.rows)
    .map { row in
      let line = (0..<size.columns)
        .map { column -> String in
          switch buffer[row, column].content {
          case .grapheme(let grapheme): grapheme
          default: " "
          }
        }
        .joined()
      return String(line.reversed().drop { $0 == " " }.reversed())
    }
    .joined(separator: "\n")
}

private func cells(_ columns: Int, _ rows: Int) -> TerminalSize {
  TerminalSize(columns: columns, rows: rows)
}

// MARK: Selection and sizing

@Test
@MainActor
func `view that fits chooses the first candidate whose ideal fits on the tested axes`() {
  #expect(size(region, 16, 1) == cells(16, 1))
  #expect(size(region, 15, nil) == cells(9, 2))
  #expect(size(region, 9, nil) == cells(9, 2))
}

@Test
@MainActor
func `view that fits proposes nil on tested axes and passes the others through`() {
  let recorder = ProposalRecorder()
  _ = graph(cells(12, 2)) {
    ViewThatFits(in: .vertical) {
      Recorded(recorder: recorder, label: "first", size: cells(12, 3))
      Recorded(recorder: recorder, label: "last", size: cells(9, 1))
    }
  }
  #expect(
    recorder.proposals["first"] == [ProposedSize(width: 12, height: nil)]
  )
}

@Test
@MainActor
func `view that fits treats a nil incoming axis as fitting`() {
  #expect(size(region, nil, nil) == cells(16, 1))
  #expect(size(deploying, 12, nil) == cells(12, 2))
  #expect(size(deploying, nil, nil) == cells(22, 1))
}

@Test
@MainActor
func `view that fits chooses the last candidate when none fits`() {
  #expect(size(region, 5, nil) == cells(5, 4))
  #expect(size(region, 0, nil) == cells(0, 2))
  #expect(size(deploying, 5, 1) == cells(5, 1))
  #expect(size(deploying, 12, 1) == cells(9, 1))
}

@Test
@MainActor
func `view that fits reports the chosen candidate measured at the incoming proposal`() {
  #expect(size(region, 20, nil) == cells(16, 1))
  #expect(size(region, 80, 24) == cells(16, 1))
  #expect(size(deploying, 12, 2) == cells(12, 2))
  #expect(size(deploying, 40, 24) == cells(22, 1))
}

@Test
@MainActor
func `view that fits with an empty axis set always chooses the first candidate`() {
  let view = ViewThatFits(in: []) {
    Words("Deploying to Frankfurt")
    Words("DL")
  }
  #expect(size(view, 5, 1) == cells(5, 1))
  let graph = graph(cells(5, 1)) { view }
  #expect(drawn(graph, cells(5, 1)) == "Deplo")
}

@Test
@MainActor
func `view that fits without candidates reports zero and places nothing`() {
  #expect(size(ViewThatFits { EmptyView() }, 10, 2) == cells(0, 0))
  #expect(size(ViewThatFits(in: .horizontal) {}, nil, nil) == cells(0, 0))
}

@Test(arguments: [false, true])
@MainActor
func `empty views and absent branches contribute no candidate`(_ shows: Bool) {
  let view = ViewThatFits(in: .horizontal) {
    EmptyView()
    if shows {
      Words("wide words")
    }
    ForEach([String](), id: \.self) { Words($0) }
    Words("ab")
  }
  #expect(size(view, 1, 1) == cells(1, 1))
}

// MARK: Placement and pointer

@Test
@MainActor
func `view that fits places only the chosen candidate at its top leading corner`() {
  let graph = graph(cells(20, 3)) {
    VStack {
      Words("above")
      HStack {
        Words("x")
        region
      }
    }
  }
  #expect(
    frames(in: graph, of: "TesseraLayout.ViewThatFits<") == [
      Rect(column: 1, row: 1, columns: 16, rows: 1)
    ]
  )
  #expect(drawn(graph, cells(20, 3)) == "above\nxRegion Frankfurt\n")
}

@Test
@MainActor
func `unchosen candidates get a zero frame and draw nothing`() {
  let graph = graph(cells(15, 2)) { region }
  let stacks = graph.diagnostics.nodes.filter {
    $0.viewType.hasPrefix("TesseraLayout.HStack<")
      || $0.viewType.hasPrefix("TesseraLayout.VStack<")
  }
  let leaves = graph.diagnostics.nodes.filter {
    $0.viewType == String(reflecting: Words.self)
  }
  #expect(
    stacks.map(\.frame) == [
      Rect(column: 0, row: 0, columns: 0, rows: 0),
      Rect(column: 0, row: 0, columns: 9, rows: 2),
    ])
  #expect(leaves.prefix(2).allSatisfy { $0.frame.size == cells(0, 0) })
  #expect(drawn(graph, cells(15, 2)) == "Region\nFrankfurt")
}

// MARK: Measurement cost

@MainActor
private final class ProposalRecorder {
  var proposals: [String: [ProposedSize]] = [:]
}

/// Reports a fixed size whatever it is proposed, and records each proposal under `label`.
private struct Recorded: LeafView {
  let recorder: ProposalRecorder
  let label: String
  let size: TerminalSize

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    MainActor.assumeIsolated {
      recorder.proposals[label, default: []].append(proposal)
    }
    return size
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {
    region.write(label, at: TerminalPosition(column: 0, row: 0))
  }
}

@Test
@MainActor
func `view that fits stops measuring at the chosen candidate`() {
  let recorder = ProposalRecorder()
  _ = graph(cells(5, 1)) {
    ViewThatFits(in: .horizontal) {
      Recorded(recorder: recorder, label: "wide", size: cells(10, 1))
      Recorded(recorder: recorder, label: "fits", size: cells(4, 1))
      Recorded(recorder: recorder, label: "after", size: cells(2, 1))
    }
  }
  #expect(recorder.proposals["after"] == nil)
}

@Test
@MainActor
func
  `view that fits measures each candidate once per fit test proposal in a layout pass`()
{
  let recorder = ProposalRecorder()
  let graph = graph(cells(8, 1)) {
    HStack(spacing: 1) {
      Recorded(recorder: recorder, label: "ab", size: cells(2, 1))
      ViewThatFits(in: .horizontal) {
        Recorded(recorder: recorder, label: "widest", size: cells(10, 1))
        Recorded(recorder: recorder, label: "fits", size: cells(4, 1))
        Recorded(recorder: recorder, label: "last", size: cells(2, 1))
      }
    }
  }
  #expect(drawn(graph, cells(8, 1)) == "ab fits")
  for label in ["widest", "fits", "last"] {
    let proposals = recorder.proposals[label] ?? []
    #expect(Set(proposals).count == proposals.count, "\(label): \(proposals)")
  }
  #expect(recorder.proposals["widest"]?.allSatisfy { $0.width == nil } == true)
  #expect(
    recorder.proposals["fits"]?.contains(ProposedSize(width: nil, height: 1)) == true)
}

// MARK: Allocation by a stack

@Test
@MainActor
func `view that fits keeps its choice when a stack re-proposes its reported size`() {
  let graph = graph(cells(15, 2)) {
    HStack { region }
  }
  #expect(drawn(graph, cells(15, 2)) == "Region\nFrankfurt")
}

private func pair(priority: Int) -> some View {
  HStack(spacing: 1) {
    ViewThatFits(in: .horizontal) {
      Words("Downloading")
      Words("DL")
    }
    .layoutPriority(priority)
    ViewThatFits(in: .horizontal) {
      Words("model weights")
      Words("weights")
    }
  }
}

@Test
@MainActor
func `stack allocation at equal priority decides which view that fits gives way`() {
  #expect(
    drawn(graph(cells(20, 1)) { pair(priority: 0) }, cells(20, 1)) == "DL model weights")
  #expect(
    drawn(graph(cells(30, 1)) { pair(priority: 0) }, cells(30, 1))
      == "Downloading model weights"
  )
}

@Test
@MainActor
func `higher layout priority keeps a view that fits on its first candidate`() {
  #expect(
    drawn(graph(cells(20, 1)) { pair(priority: 1) }, cells(20, 1))
      == "Downloading weights"
  )
}

@Test
@MainActor
func `view that fits ignores layout priority on its candidates`() {
  let view = ViewThatFits(in: .horizontal) {
    Words("Deploying").layoutPriority(9)
    Words("DL")
  }
  #expect(size(view, 5, nil) == cells(2, 1))
}

// MARK: State and environment

@MainActor
private final class Wording {
  var first: String

  init(_ first: String) {
    self.first = first
  }
}

@Test
@MainActor
func `view that fits stores no node state`() {
  let wording = Wording("Region")
  let graph = graph(cells(12, 1)) {
    ViewThatFits(in: .horizontal) {
      Words(wording.first)
      Words("short")
    }
  }
  #expect(drawn(graph, cells(12, 1)) == "Region")
  wording.first = "Region Frankfurt"
  graph.update()
  #expect(drawn(graph, cells(12, 1)) == "short")
  wording.first = "Frankfurt"
  graph.update()
  #expect(drawn(graph, cells(12, 1)) == "Frankfurt")
}

/// Draws how many times it has been drawn, which it keeps in its node state.
private struct DrawCount: LeafView {
  func makeState() -> Int {
    0
  }

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Int,
    environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 5, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Int,
    environment: EnvironmentValues
  ) {
    state += 1
    region.write("n\(state)", at: TerminalPosition(column: 0, row: 0))
  }
}

@Test
@MainActor
func `an unchosen candidate keeps its node state until it is chosen again`() {
  let graph = graph(cells(5, 1)) {
    ViewThatFits(in: .horizontal) {
      DrawCount()
      Words("ab")
    }
  }
  #expect(drawn(graph, cells(5, 1)) == "n1")
  graph.resize(to: cells(3, 1))
  graph.layoutIfNeeded()
  #expect(drawn(graph, cells(3, 1)) == "ab")
  graph.resize(to: cells(5, 1))
  graph.layoutIfNeeded()
  #expect(drawn(graph, cells(5, 1)) == "n2")
}

@Test
@MainActor
func `switching candidates creates and destroys no nodes`() {
  let graph = graph(cells(16, 2)) { region }
  let created = graph.statistics.nodesCreated
  let destroyed = graph.statistics.nodesDestroyed
  let identities = graph.diagnostics.nodes.map(\.identity)
  graph.resize(to: cells(15, 2))
  graph.layoutIfNeeded()
  #expect(drawn(graph, cells(15, 2)) == "Region\nFrankfurt")
  #expect(graph.statistics.nodesCreated == created)
  #expect(graph.statistics.nodesDestroyed == destroyed)
  #expect(graph.diagnostics.nodes.map(\.identity) == identities)
}

@MainActor
private final class AxisRecorder {
  var axes: [Axis?] = []
}

private struct AxisProbe: LeafView {
  let recorder: AxisRecorder

  func sizeThatFits(
    _ proposal: ProposedSize,
    state: inout Void,
    environment: EnvironmentValues
  ) -> TerminalSize {
    let axis = environment._stackAxis
    MainActor.assumeIsolated {
      recorder.axes.append(axis)
    }
    return TerminalSize(columns: 1, rows: 1)
  }

  func render(
    in region: inout RenderRegion,
    state: inout Void,
    environment: EnvironmentValues
  ) {}
}

@Test
@MainActor
func `view that fits publishes no stack axis`() {
  let inStack = AxisRecorder()
  _ = graph { VStack { ViewThatFits { AxisProbe(recorder: inStack) } } }
  #expect(!inStack.axes.isEmpty)
  #expect(inStack.axes.allSatisfy { $0 == .vertical })

  let atRoot = AxisRecorder()
  _ = graph { ViewThatFits { AxisProbe(recorder: atRoot) } }
  #expect(!atRoot.axes.isEmpty)
  #expect(atRoot.axes.allSatisfy { $0 == nil })
}
