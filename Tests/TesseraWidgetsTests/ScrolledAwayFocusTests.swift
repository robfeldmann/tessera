import Foundation
import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
@_spi(Kinds) import TesseraWidgets
import Testing

/// A one-row view that takes focus and draws its name, in brackets while it has focus.
private struct Stop: DescribedView {
  let name: String
  var prefersDefault = false

  var viewDescription: ViewDescription {
    ViewDescription(role: "stop", label: name)
  }

  var isFocusable: Bool {
    true
  }

  var body: some View {
    EnvironmentReader { environment in
      TesseraCore.Text(environment.isFocused ? "[\(name)]" : name)
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

/// A control three rows tall whatever it is offered, which asks to have the row `revealRow`
/// brought into sight, or with none its whole self.
private struct TallStop: DescribedView {
  var revealRow: Int?

  var viewDescription: ViewDescription {
    ViewDescription(role: "stop", label: "tall")
  }

  var isFocusable: Bool {
    true
  }

  var revealRect: Rect? {
    revealRow.map { Rect(column: 0, row: $0, columns: 1, rows: 1) }
  }

  var body: some View {
    TesseraCore.Text("tall").frame(height: 3)
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

private let tab = InputEvent.key(Key(code: .tab))
private let backTab = InputEvent.key(Key(code: .tab, modifiers: .shift))

/// A one-row control that draws the same with focus and without.
private struct QuietStop: DescribedView {
  let name: String

  var viewDescription: ViewDescription {
    ViewDescription(role: "stop", label: name)
  }

  var isFocusable: Bool {
    true
  }

  var body: some View {
    TesseraCore.Text(name)
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

/// A view that captures input and takes no focus, so the focused view draws as unfocused.
private struct Capturing: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "capture")
  }

  var capturesInput: Bool {
    true
  }

  var body: some View {
    TesseraCore.Text("capture")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

/// `rows` blank rows.
private func gap(_ rows: Int) -> TesseraCore.Text {
  TesseraCore.Text(String(repeating: "\n", count: rows - 1))
}

/// Ten controls, each four rows below the one before it, in a page that scrolls.
private struct LongPage: View {
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(Array(0..<10), id: \.self) { index in
          Stop(name: "c\(index)")
          gap(3)
        }
      }
    }
  }
}

/// A page that scrolls and holds a smaller one between two controls of its own.
private struct NestedPage: View {
  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Stop(name: "before")
        gap(6)
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            Stop(name: "in0")
            gap(4)
            Stop(name: "in1")
            gap(4)
            Stop(name: "in2")
          }
        }
        .frame(height: 3)
        gap(6)
        Stop(name: "after")
      }
    }
  }
}

/// A page that scrolls under an open layer that takes focus and scrolls too. The view
/// itself takes no focus; a layer needs a described view as its owner.
private struct Covered: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "owner")
  }

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Stop(name: "page0")
        gap(12)
        Stop(name: "page1")
      }
    }
    .layer(
      isOpen: true, policy: .exclusive, placement: .screen(.center),
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: {
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            Stop(name: "layer0")
            gap(3)
            Stop(name: "layer1")
          }
        }
        .frame(width: 10, height: 2)
      })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

/// A control with a layer open beside it that shares the keys and holds one control of its
/// own. The view itself takes no focus; a layer needs a described view as its owner.
private struct WithSharedLayer: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "owner")
  }

  var body: some View {
    Stop(name: "anchor")
      .layer(
        isOpen: true, policy: .shared, placement: .besideOwner(.below),
        closeEvent: { _ in DescribedEvent(name: "close") },
        content: {
          Stop(name: "menu")
        })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

/// A control with a layer that takes focus and keys from the page, open when `isOpen`.
private struct WithExclusiveLayer: DescribedView {
  let isOpen: Bool

  var viewDescription: ViewDescription {
    ViewDescription(role: "owner")
  }

  var body: some View {
    TesseraCore.Text("opener")
      .layer(
        isOpen: isOpen, policy: .exclusive, placement: .screen(.center),
        closeEvent: { _ in DescribedEvent(name: "close") },
        content: {
          Stop(name: "dialog")
        })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

/// A control with a layer open beside it that shares the keys and holds no control, so the
/// view, which takes no focus of its own, has the layer's keys.
private struct WithBareSharedLayer: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "owner", label: "holder")
  }

  var body: some View {
    Stop(name: "anchor")
      .layer(
        isOpen: true, policy: .shared, placement: .besideOwner(.below),
        closeEvent: { _ in DescribedEvent(name: "close") },
        content: {
          TesseraCore.Text("hint")
        })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

/// Four controls, the first and third with one identity, in a scroll view that the program
/// holds at its eighth row, so only the second of those two shows.
private struct SharedPage: View {
  let offset: Offset

  var body: some View {
    ScrollView(offset: offset.binding(row: 7)) {
      VStack(alignment: .leading, spacing: 0) {
        ForEach([1, 2, 1, 4], id: \.self) { index in
          Stop(name: "d\(index)")
          gap(3)
        }
      }
    }
    .frame(height: 6)
  }
}

/// The screens a program has pushed.
private final class Path {
  var screens: [Int] = []

  var binding: Binding<[Int]> {
    Binding(get: { self.screens }, set: { self.screens = $0 })
  }
}

/// A page that scrolls, holding `prefix0` and, eight rows below it, `prefix1`.
private struct TwoStops: View {
  let prefix: String

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Stop(name: "\(prefix)0")
        gap(8)
        Stop(name: "\(prefix)1")
      }
    }
  }
}

/// A stack of two screens that scroll.
private struct TwoScreens: View {
  let path: Path

  var body: some View {
    NavigationStack(path: path.binding) {
      TwoStops(prefix: "under")
    } destination: { _ in
      TwoStops(prefix: "top")
    }
  }
}

private let wheelDown = InputEvent.mouse(
  MouseEvent(kind: .scroll(.down), position: TerminalPosition(column: 0, row: 0)))
private let wheelUp = InputEvent.mouse(
  MouseEvent(kind: .scroll(.up), position: TerminalPosition(column: 0, row: 0)))

/// Shows all of its one view but the first row, which is above its own frame.
private struct HeadCut: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    let size = subviews[0].sizeThatFits(proposal)
    return TerminalSize(columns: size.columns, rows: size.rows - 1)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews[0].place(
      at: TerminalPosition(column: bounds.origin.column, row: bounds.origin.row - 1),
      proposal: proposal)
  }
}

/// `content` six rows down a page.
private struct DownPage<Content: View>: View {
  @ViewBuilder let content: Content

  var body: some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        gap(6)
        content
        gap(6)
      }
    }
  }
}

/// A field three rows tall: its label, a control and a note.
@MainActor private var named: some View {
  Field("Name") { Stop(name: "a") }.hint("note")
}

/// Makes `change` in a step of its own, as a host does.
@MainActor
private func step(_ graph: ViewGraph, _ change: () -> Void) {
  graph.beginStep()
  change()
  graph.update()
  graph.layoutIfNeeded()
}

@MainActor
private func laidOut<Root: View>(
  columns: Int = 20, rows: Int = 6, @ViewBuilder _ root: @escaping () -> Root
) -> ViewGraph {
  let graph = ViewGraph(root: root, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

/// Presses `event` and draws the frame after it, as a host's step does.
@MainActor
private func press(_ event: InputEvent, in graph: ViewGraph) {
  graph.beginStep()
  _ = graph.dispatch(event)
  graph.update()
  graph.layoutIfNeeded()
}

@MainActor
private func label(_ identity: NodeIdentity?, in graph: ViewGraph) -> String {
  graph.diagnostics.nodes.first { $0.identity == identity }?.viewDescription?.label ?? "-"
}

/// The name of the focused view, with `?` after it when it shows no cell.
@MainActor
private func focused(_ graph: ViewGraph) -> String {
  // Views that share an id share the focus, and any of them may be the one that shows.
  let nodes = graph.diagnostics.nodes.filter { $0.identity == graph.focusedIdentity }
  guard let name = nodes.first?.viewDescription?.label else {
    return "-"
  }
  let shows = nodes.contains { node in
    node.frame.intersection(node.clip).map { !$0.isEmpty } == true
  }
  return shows ? name : name + "?"
}

/// The rows of text the frame of `graph`, `size` large, draws.
@MainActor
private func drawn(_ graph: ViewGraph, size: TerminalSize) -> [String] {
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<size.rows).map { row in
    (0..<size.columns).map { column in
      if case .grapheme(let grapheme) = buffer[row, column].content {
        grapheme
      } else {
        " "
      }
    }
    .joined()
    .trimmingCharacters(in: .whitespaces)
  }
}

/// How far down its content each scroll view is.
@MainActor
private func offsets(_ graph: ViewGraph) -> [Int] {
  graph.diagnostics.nodes.compactMap { node in
    guard node.viewType.contains(".ScrollView<"),
      case .integer(let row)? = node.viewState["scroll"]
    else {
      return nil
    }
    return row
  }
}

/// The names of the views that show a cell.
@MainActor
private func shown(_ graph: ViewGraph) -> Set<String> {
  Set(
    graph.diagnostics.nodes.compactMap { node in
      node.frame.intersection(node.clip).map { !$0.isEmpty } == true
        ? node.viewDescription?.label : nil
    })
}

/// Ten controls, each two rows below the one before it, along `axis`, in a scroll view.
private struct Run: View {
  let axis: Axis

  var body: some View {
    if axis == .vertical {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(0..<10), id: \.self) { index in
            Stop(name: "c\(index)")
            gap(2)
          }
        }
      }
    } else {
      ScrollView(.horizontal) {
        HStack(spacing: 0) {
          ForEach(Array(0..<10), id: \.self) { index in
            Stop(name: "c\(index)")
            TesseraCore.Text("..")
          }
        }
      }
      .scrollIndicators(.hidden)
    }
  }
}

/// A scroll view taller or wider than what shows of it. A frame and the screen cut what
/// does not fit them at its bottom or right.
private enum CutOff: String, CaseIterable {
  case cutParent, frame, parentScrollView, screen, sideways

  @ViewBuilder var view: some View {
    switch self {
    case .cutParent:
      ScrollView { Run(axis: .vertical).frame(height: 20) }.frame(height: 30)
    case .frame: Run(axis: .vertical).frame(height: 16).frame(height: 5)
    case .parentScrollView: ScrollView { Run(axis: .vertical).frame(height: 20) }
    case .screen: Run(axis: .vertical).frame(height: 20)
    case .sideways: Run(axis: .horizontal).frame(width: 30)
    }
  }

  /// The controls some scrolling shows: a cut that no scroll view can scroll leaves out
  /// the content that stops short of what shows.
  var reachable: [String] {
    let controls: ClosedRange<Int> =
      switch self {
      case .cutParent: 0...5
      case .frame: 0...6
      case .parentScrollView: 0...9
      case .screen: 0...5
      case .sideways: 0...5
      }
    return controls.map { "c\($0)" }
  }
}

/// The offset a program keeps for a scroll view, starting where it is first bound.
private final class Offset {
  private var position: TerminalPosition?

  func binding(column: Int = 0, row: Int = 0) -> Binding<TerminalPosition> {
    Binding(
      get: { self.position ?? TerminalPosition(column: column, row: row) },
      set: { self.position = $0 })
  }
}

/// A linear congruential generator, so a seed names one tree.
private struct Seeded: RandomNumberGenerator {
  var state: UInt64

  mutating func next() -> UInt64 {
    state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
    return state >> 16
  }
}

/// A tree of controls, gaps, and scroll views cut by frames and by the screen, laid along
/// one axis.
private indirect enum Tree {
  case frame(Int, Self)
  case gap(Int)
  case scroll(Int, Self)
  case stack([Self])
  case stop(String)

  var names: [String] {
    switch self {
    case .frame(_, let content), .scroll(_, let content): content.names
    case .gap: []
    case .stack(let content): content.flatMap(\.names)
    case .stop(let name): [name]
    }
  }

  /// A scroll view of controls in a frame, with `inner` holding one more such view.
  static func port(
    _ ports: inout Int, _ stops: inout Int, inner: Bool, using rng: inout Seeded
  ) -> Self {
    let id = ports
    ports += 1
    var content: [Self] = []
    for _ in 0..<Int.random(in: 2...4, using: &rng) {
      switch Int.random(in: 0..<4, using: &rng) {
      case 0: content.append(.gap(.random(in: 1...4, using: &rng)))
      case 1 where inner && ports < 2:
        content.append(port(&ports, &stops, inner: false, using: &rng))
      default:
        content.append(.stop("s\(stops)"))
        stops += 1
      }
    }
    return .frame(.random(in: 2...9, using: &rng), .scroll(id, .stack(content)))
  }

  /// The tree along `axis`, each scroll view at its offset in `offsets`, or keeping its
  /// own when `offsets` is empty.
  @MainActor
  func view(_ axis: Axis, offsets: [Int]) -> AnyView {
    switch self {
    case .frame(let length, let content):
      let inner = content.view(axis, offsets: offsets)
      return axis == .vertical
        ? AnyView(inner.frame(height: length)) : AnyView(inner.frame(width: length))
    case .gap(let length):
      return AnyView(
        TesseraCore.Text(String(repeating: ".", count: length))
          .frame(width: axis == .vertical ? 1 : length, height: 1)
          .frame(height: axis == .vertical ? length : 1))
    case .scroll(let id, let content):
      let axes: Axis.Set = axis == .vertical ? .vertical : .horizontal
      let inner = content.view(axis, offsets: offsets)
      guard !offsets.isEmpty else {
        return AnyView(ScrollView(axes) { inner })
      }
      let offset = offsets[id]
      let position = TerminalPosition(
        column: axis == .vertical ? 0 : offset, row: axis == .vertical ? offset : 0)
      return AnyView(ScrollView(axes, offset: .constant(position)) { inner })
    case .stack(let content):
      let views = content.map { $0.view(axis, offsets: offsets) }
      let each = ForEach(Array(views.indices), id: \.self) { views[$0] }
      return axis == .vertical
        ? AnyView(VStack(alignment: .leading, spacing: 0) { each })
        : AnyView(HStack(spacing: 0) { each })
    case .stop(let name):
      return AnyView(Stop(name: name))
    }
  }
}

/// What has focus after each of `count` presses of `event`.
@MainActor
private func walk(_ event: InputEvent, _ count: Int, in graph: ViewGraph) -> [String] {
  (0..<count).map { _ in
    press(event, in: graph)
    return focused(graph)
  }
}

@MainActor
private func identity(_ name: String, in graph: ViewGraph) throws -> NodeIdentity {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.label == name })
    .identity
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Focus of views scrolled out of sight` {
  @Test
  func `a shared layer stands after its control and before the hidden ones after it`() {
    let graph = laidOut {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          WithSharedLayer()
          gap(12)
          Stop(name: "far")
        }
      }
    }

    #expect(graph.focusOrder.map { label($0, in: graph) } == ["anchor", "menu", "far"])
  }

  @Test
  func `Tab goes on from a cut view past controls that share an id`() throws {
    final class Model {
      var rows: Int?
    }
    let results = try [tab, backTab].map { event in
      let model = Model()
      let offset = Offset()
      let graph = laidOut(rows: 10) {
        VStack(alignment: .leading, spacing: 0) {
          SharedPage(offset: offset)
          Stop(name: "x").frame(height: model.rows)
          Stop(name: "y")
          Stop(name: "z")
        }
      }
      let cut = try identity("x", in: graph)
      #expect(graph.focus(cut))
      model.rows = 0
      graph.update()
      graph.layoutIfNeeded()
      return walk(event, 1, in: graph)
    }

    #expect(results == [["y"], ["d4"]])
  }

  @Test
  func `a program moves on from a cut view that a closed layer gave focus back to`()
    throws
  {
    final class Model {
      var isOpen = false
      var rows: Int?
    }
    let results = try [FocusDirection.forward, .backward].map { direction in
      let model = Model()
      let offset = Offset()
      let graph = laidOut(rows: 10) {
        VStack(alignment: .leading, spacing: 0) {
          SharedPage(offset: offset)
          QuietStop(name: "x").frame(height: model.rows)
          Stop(name: "y")
          Stop(name: "z")
          WithExclusiveLayer(isOpen: model.isOpen)
          Capturing()
        }
      }
      let cut = try identity("x", in: graph)
      #expect(graph.focus(cut))
      for (isOpen, rows) in [(true, 0), (false, 0)] {
        model.isOpen = isOpen
        model.rows = rows
        graph.update()
        graph.layoutIfNeeded()
      }
      #expect(graph.focusedIdentity == cut)
      // A view that captures input keeps the focused view from drawing its focus, so the
      // frame that gave focus back is the last one before the program moves it on.
      graph.advanceFocus(direction)
      graph.update()
      graph.layoutIfNeeded()
      return focused(graph)
    }

    #expect(results == ["y", "d4"])
  }

  @Test
  func `Tab goes on from a layer's owner past controls that share an id`() {
    let results = [tab, backTab].map { event in
      let offset = Offset()
      let graph = laidOut(rows: 10) {
        VStack(alignment: .leading, spacing: 0) {
          SharedPage(offset: offset)
          WithBareSharedLayer()
          Stop(name: "z")
        }
      }
      #expect(label(graph.focusedIdentity, in: graph) == "holder")
      return walk(event, 1, in: graph)
    }

    #expect(results == [["z"], ["anchor"]])
  }

  @Test(arguments: [(80, 24), (40, 12)])
  func `Tab walks every control of a long page, shows each, and wraps both ways`(
    columns: Int, rows: Int
  ) {
    let graph = laidOut(columns: columns, rows: rows) { LongPage() }
    let names = (0..<10).map { "c\($0)" }

    let atLaunch = focused(graph)
    let order = graph.focusOrder.map { label($0, in: graph) }
    let forward = walk(tab, 11, in: graph)
    let backward = walk(backTab, 11, in: graph)

    #expect(atLaunch == "c0")
    #expect(order == names)
    #expect(forward == Array(names.dropFirst()) + ["c0", "c1"])
    #expect(backward == ["c0"] + names.reversed())
  }

  @Test
  func `Tab goes through a nested scroll view in document order and both ports reveal`() {
    let graph = laidOut { NestedPage() }

    let forward = walk(tab, 5, in: graph)
    let backward = walk(backTab, 5, in: graph)

    #expect(forward == ["in0", "in1", "in2", "after", "before"])
    #expect(backward == ["after", "in2", "in1", "in0", "before"])
  }

  @Test
  func `Tab walks a page scrolled sideways`() {
    let graph = laidOut(columns: 8, rows: 1) {
      ScrollView(.horizontal) {
        HStack(spacing: 0) {
          Stop(name: "a")
          TesseraCore.Text("0123456789")
          Stop(name: "b")
          TesseraCore.Text("0123456789")
          Stop(name: "c")
        }
      }
      .scrollIndicators(.hidden)
    }

    let forward = walk(tab, 3, in: graph)
    let backward = walk(backTab, 2, in: graph)

    #expect(forward == ["b", "c", "a"])
    #expect(backward == ["c", "b"])
  }

  @Test
  func `Tab passes over views that something other than the scroll view hides`() throws {
    let graph = laidOut {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Stop(name: "top")
          gap(8)
          VStack(alignment: .leading, spacing: 0) {
            TesseraCore.Text("x")
            Stop(name: "clipped")
          }
          .frame(height: 1)
          Stop(name: "inert").inert()
          Stop(name: "hidden").hidden()
          Stop(name: "flat").frame(height: 0)
          Stop(name: "far")
        }
      }
    }

    let order = graph.focusOrder.map { label($0, in: graph) }
    let refused = try ["clipped", "inert", "hidden", "flat"].filter {
      try !graph.focus(identity($0, in: graph))
    }
    let forward = walk(tab, 2, in: graph)

    #expect(order == ["top", "far"])
    #expect(refused == ["clipped", "inert", "hidden", "flat"])
    #expect(forward == ["far", "top"])
  }

  @Test
  func `under a layer that takes focus Tab walks the layer and nothing of the page`()
    throws
  {
    let graph = laidOut(columns: 20, rows: 10) {
      Covered()
    }

    let order = graph.focusOrder.map { label($0, in: graph) }
    let refused = try !graph.focus(identity("page1", in: graph))
    let forward = walk(tab, 2, in: graph)

    #expect(order == ["layer0", "layer1"])
    #expect(refused)
    #expect(forward == ["layer1", "layer0"])
  }

  @Test
  func `default focus goes to a view on screen, not one scrolled away that asks for it`()
  {
    let graph = laidOut {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Stop(name: "near")
          gap(12)
          Stop(name: "far").prefersDefaultFocus()
        }
      }
    }

    #expect(focused(graph) == "near")
  }

  @Test(arguments: CutOff.allCases)
  private func `Tab stops only on views some scrolling shows, and shows each`(
    _ cut: CutOff
  ) {
    let sideways = cut == .sideways
    let graph = laidOut(columns: sideways ? 12 : 20, rows: sideways ? 1 : 6) { cut.view }
    let order = graph.focusOrder.map { label($0, in: graph) }
    let forward = walk(tab, order.count, in: graph)
    let backward = walk(backTab, order.count, in: graph)

    #expect(order == cut.reachable)
    #expect(Set(forward) == Set(order), "\(forward)")
    #expect(Set(backward) == Set(order), "\(backward)")
  }

  @Test(arguments: [Axis.vertical, .horizontal])
  func `in trees with cut off scroll views the Tab order is what scrolling shows`(
    axis: Axis
  ) {
    for seed in 0..<12 as Range<UInt64> {
      var rng = Seeded(state: seed)
      var ports = 0
      var stops = 0
      let tree = Tree.stack([
        .gap(.random(in: 1...3, using: &rng)),
        .port(&ports, &stops, inner: true, using: &rng),
      ])
      let screen = Int.random(in: 4...7, using: &rng)
      let graph = { (offsets: [Int]) in
        laidOut(
          columns: axis == .vertical ? 8 : screen, rows: axis == .vertical ? screen : 1
        ) { tree.view(axis, offsets: offsets) }
      }
      // What shows with each scroll view at each offset it can take.
      var reachable: Set<String> = []
      let lengths = 0...24
      for outer in lengths {
        for inner in ports > 1 ? 0...12 : 0...0 {
          reachable.formUnion(shown(graph([outer, inner])))
        }
      }

      let live = graph([])
      let order = live.focusOrder.map { label($0, in: live) }
      let forward = walk(tab, order.count * 2, in: live)

      #expect(order == tree.names.filter(reachable.contains), "seed \(seed): \(tree)")
      #expect(forward.allSatisfy(order.contains), "seed \(seed): \(forward) \(tree)")
      #expect(Set(forward) == Set(order), "seed \(seed): \(forward) \(tree)")
    }
  }

  @Test
  func `controls that share an id are one stop each, and Tab goes on past them`() {
    let graph = laidOut {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          ForEach([1, 2, 1, 3], id: \.self) { index in
            Stop(name: "d\(index)")
            gap(3)
          }
        }
      }
    }
    let atLaunch = graph.focusOrder.count
    let forward = walk(tab, 6, in: graph)
    // The first of the two is out of sight here and the second shows.
    let atEnd = walk(tab, 2, in: graph)

    #expect(atLaunch == 3)
    #expect(forward == ["d2", "d3", "d1", "d2", "d3", "d1"])
    #expect(atEnd == ["d2", "d3"])
    #expect(graph.focusOrder.count == 3)
  }

  @Test(arguments: [nil, 0] as [Int?])
  func `Tab scrolls for no more of a control than its frame lets show`(revealRow: Int?) {
    let graph = laidOut {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Stop(name: "top")
          gap(9)
          TallStop(revealRow: revealRow).frame(height: 1, alignment: .top)
          gap(9)
        }
      }
    }

    press(tab, in: graph)

    // The control's one row that can show is row 10, the last of the six in the viewport.
    #expect(offsets(graph) == [5])
  }

  @Test
  func `focus on a shared id goes to the control that shows`() throws {
    let graph = laidOut {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          ForEach([1, 2, 1, 3], id: \.self) { index in
            Stop(name: "d\(index)")
            gap(3)
          }
        }
      }
    }
    let shared = try identity("d1", in: graph)
    // The first of the two shows after two presses, and only the second after three more.
    for presses in [2, 1] {
      _ = walk(tab, presses, in: graph)
      let before = offsets(graph)
      let granted = graph.focus(shared)
      graph.update()
      graph.layoutIfNeeded()

      #expect(granted)
      #expect(!before.isEmpty)
      #expect(offsets(graph) == before)
      let rows = drawn(graph, size: TerminalSize(columns: 20, rows: 6))
      #expect(rows.contains { $0.hasPrefix("[d1]") })
    }
  }

  @Test(arguments: [
    (offset: 5, forward: "c1", backward: "c0"),
    (offset: 14, forward: "c2", backward: "c1"),
    (offset: 44, forward: "c0", backward: "c3"),
  ])
  func `with nothing in sight Tab goes on from where the page is scrolled to`(
    offset: Int, forward: String, backward: String
  ) {
    func page() -> ViewGraph {
      let model = Offset()
      return laidOut(columns: 20, rows: 4) {
        ScrollView(offset: model.binding(row: offset)) {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(0..<4), id: \.self) { index in
              Stop(name: "c\(index)")
              gap(9)
            }
            gap(12)
          }
        }
      }
    }

    #expect(focused(page()) == "-")
    #expect(walk(tab, 1, in: page()) == [forward])
    #expect(walk(backTab, 1, in: page()) == [backward])
  }

  @Test
  func `with a page scrolled sideways past nothing in sight Tab goes on to the right`() {
    func page() -> ViewGraph {
      let model = Offset()
      return laidOut(columns: 4, rows: 1) {
        ScrollView(.horizontal, offset: model.binding(column: 4)) {
          HStack(spacing: 0) {
            Stop(name: "a")
            TesseraCore.Text("0123456789")
            Stop(name: "b")
            TesseraCore.Text("0123456789")
          }
        }
        .scrollIndicators(.hidden)
      }
    }

    #expect(walk(tab, 1, in: page()) == ["b"])
    #expect(walk(backTab, 1, in: page()) == ["a"])
  }

  @Test
  func `with nothing focused Tab takes the first view on screen after the wheel`() {
    let graph = laidOut {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          gap(7)
          Stop(name: "above")
          gap(4)
          Stop(name: "onScreen")
          gap(9)
        }
      }
    }
    let wheel = InputEvent.mouse(
      MouseEvent(kind: .scroll(.down), position: TerminalPosition(column: 1, row: 1)))
    while !shown(graph).contains("onScreen") || shown(graph).contains("above") {
      press(wheel, in: graph)
    }
    let afterWheel = focused(graph)

    #expect(afterWheel == "-")
    #expect(walk(tab, 1, in: graph) == ["onScreen"])
  }

  @Test
  func `views only a scroll view hides keep Tab for focus and out of the legend`() {
    let graph = laidOut {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          gap(12)
          Stop(name: "far")
        }
      }
      .keyBinding("tab", label: "indent") {}
    }

    #expect(graph.keyOffers(for: Key(code: .tab)).map(\.stage) == [.focusMove])
    #expect(!graph.keyDeclarations().map(\.declaration.label).contains("indent"))
    #expect(graph.dump().contains("focus order=["))
  }

  @Test
  func `Tab goes on from where a focused view stands once a frame cuts it off`() {
    final class Model {
      var rows: Int?
    }
    func page(_ model: Model) -> ViewGraph {
      laidOut {
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            Stop(name: "a")
            gap(12)
            Stop(name: "b").frame(height: model.rows)
            gap(2)
            Stop(name: "c")
          }
        }
      }
    }
    let results = [tab, backTab].map { event in
      let model = Model()
      let graph = page(model)
      press(tab, in: graph)
      model.rows = 0
      graph.update()
      graph.layoutIfNeeded()
      return walk(event, 1, in: graph)
    }

    #expect(results == [["c"], ["a"]])
  }

  @Test
  func
    `with nothing on screen to focus, Tab takes the first view and Shift-Tab the last`()
  {
    func page() -> ViewGraph {
      laidOut {
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            gap(12)
            Stop(name: "first")
            gap(12)
            Stop(name: "last")
          }
        }
      }
    }
    let forward = page()
    let backward = page()

    #expect(focused(forward) == "-")
    #expect(walk(tab, 1, in: forward) == ["first"])
    #expect(walk(backTab, 1, in: backward) == ["last"])
  }

  @Test
  func `the program's focus on a view scrolled away is granted and the view revealed`()
    throws
  {
    let graph = laidOut { LongPage() }

    let granted = try graph.focus(identity("c7", in: graph))
    graph.update()
    graph.layoutIfNeeded()

    #expect(granted)
    #expect(focused(graph) == "c7")
  }

  @Test
  func `focus moves though the program refuses the offset, and Tab goes on from there`() {
    let graph = laidOut {
      ScrollView(offset: .constant(TerminalPosition(column: 0, row: 0))) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(0..<3), id: \.self) { index in
            Stop(name: "c\(index)")
            gap(7)
          }
        }
      }
    }

    let forward = walk(tab, 4, in: graph)

    #expect(forward == ["c1?", "c2?", "c0", "c1?"])
  }

  @Test
  func `Tab never reaches a control on a covered screen`() {
    let path = Path()
    let graph = laidOut { TwoScreens(path: path) }
    press(wheelDown, in: graph)
    #expect(focused(graph) == "under0?")

    step(graph) { path.screens = [1] }

    #expect(focused(graph) == "top0")
    #expect(walk(tab, 3, in: graph) == ["top1", "top0", "top1"])
    #expect(walk(backTab, 3, in: graph) == ["top0", "top1", "top0"])
  }

  @Test
  func `Tab never reaches a covered screen of a stack in a page that scrolls`() {
    let path = Path()
    let graph = laidOut {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Stop(name: "head")
          gap(8)
          TwoScreens(path: path).frame(height: 4)
        }
      }
    }
    step(graph) { path.screens = [1] }

    #expect(focused(graph) == "head")
    #expect(walk(tab, 4, in: graph) == ["top0", "top1", "head", "top0"])
    #expect(walk(backTab, 3, in: graph) == ["head", "top1", "top0"])
  }

  @Test
  func
    `back brings the opener scrolled out of sight into sight, and Tab goes on from it`()
  {
    let path = Path()
    let graph = laidOut(rows: 3) {
      NavigationStack(path: path.binding) {
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(0..<9), id: \.self) { row in
              Stop(name: "row\(row)")
            }
          }
        }
      } destination: { _ in
        Stop(name: "top")
      }
    }
    _ = walk(tab, 5, in: graph)
    for _ in 0..<3 {
      press(wheelUp, in: graph)
    }
    #expect(focused(graph) == "row5?")
    step(graph) { path.screens = [1] }

    step(graph) { path.screens = [] }

    #expect(focused(graph) == "row5")
    #expect(offsets(graph) == [3])
    #expect(walk(tab, 1, in: graph) == ["row6"])
  }

  @Test
  func `a pushed screen with its controls below the fold gives Tab its first`() {
    let path = Path()
    func screens() -> ViewGraph {
      let graph = laidOut {
        NavigationStack(path: path.binding) {
          Stop(name: "opener")
        } destination: { _ in
          ScrollView {
            VStack(alignment: .leading, spacing: 0) {
              gap(8)
              Stop(name: "first")
              gap(8)
              Stop(name: "last")
            }
          }
        }
      }
      step(graph) { path.screens = [1] }
      return graph
    }

    let forward = screens()
    #expect(focused(forward) == "-")
    #expect(walk(tab, 3, in: forward) == ["first", "last", "first"])

    path.screens = []
    #expect(walk(backTab, 1, in: screens()) == ["last"])
  }

  @Test
  func `Tab to a field scrolled wholly out of sight shows its label, control, and note`()
  {
    let size = TerminalSize(columns: 20, rows: 4)
    let graph = laidOut(rows: 4) {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          gap(6)
          Field("Name") { Stop(name: "a") }.hint("first")
          gap(6)
          Field("Port") { Stop(name: "b") }.hint("second")
          gap(6)
        }
      }
      .scrollIndicators(.hidden)
    }

    press(tab, in: graph)
    #expect(drawn(graph, size: size) == ["", "Name", "[a]", "first"])
    press(tab, in: graph)
    #expect(drawn(graph, size: size) == ["", "Port", "[b]", "second"])
    press(backTab, in: graph)
    #expect(drawn(graph, size: size) == ["Name", "[a]", "first", ""])
  }

  @Test
  func `Tab skips a disabled field out of sight and scrolls nowhere for it`() {
    let graph = laidOut(rows: 4) {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          gap(6)
          Field("Name") { Stop(name: "a") }.hint("note")
          gap(6)
          Field("Off") { Stop(name: "off") }.hint("note").disabledContent()
          gap(6)
          Field("Port") { Stop(name: "b") }.hint("note")
          gap(6)
        }
      }
    }

    let stops = (0..<3).map { _ in
      press(tab, in: graph)
      return "\(focused(graph)) \(offsets(graph))"
    }

    #expect(stops == ["a [5]", "b [23]", "a [6]"])
  }

  @Test
  func `a field cut off at its foot is scrolled no further than what shows`() {
    let graph = laidOut(rows: 3) { DownPage { named.frame(height: 2) } }

    press(tab, in: graph)

    #expect(focused(graph) == "a")
    #expect(offsets(graph) == [5])
  }

  @Test
  func `a field cut off at its head is scrolled no further than what shows`() {
    let graph = laidOut(rows: 3) { DownPage { HeadCut { named } } }
    for _ in 0..<11 {
      press(wheelDown, in: graph)
    }

    press(tab, in: graph)

    #expect(focused(graph) == "a")
    #expect(offsets(graph) == [6])
  }

  @Test
  func `an error added to a cut field is scrolled no further than what shows`() {
    final class Model {
      var isWrong = false
    }
    let model = Model()
    let graph = laidOut(rows: 3) {
      DownPage {
        Field("Name") { Stop(name: "a") }.error(model.isWrong ? "bad" : "")
          .frame(height: 2)
      }
    }
    press(tab, in: graph)
    let before = offsets(graph)

    step(graph) { model.isWrong = true }

    #expect(before == [5])
    #expect(offsets(graph) == [5])
  }
}
