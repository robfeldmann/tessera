import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

/// SplitMix64: the same numbers from the same seed on every platform.
private struct Generator: RandomNumberGenerator {
  var state: UInt64

  mutating func next() -> UInt64 {
    state &+= 0x9E37_79B9_7F4A_7C15
    var mixed = state
    mixed = (mixed ^ (mixed >> 30)) &* 0xBF58_476D_1CE4_E5B9
    mixed = (mixed ^ (mixed >> 27)) &* 0x94D0_49BB_1331_11EB
    return mixed ^ (mixed >> 31)
  }

  /// One of `choices`, of which there is at least one.
  mutating func pick<Choice>(_ choices: [Choice]) -> Choice {
    choices[Int.random(in: choices.indices, using: &self)]
  }
}

/// Puts its one child `by` cells from its own origin, so that it can lie beyond the frame.
private struct Moved: Equatable, Layout {
  let by: TerminalPosition

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews.first?.sizeThatFits(proposal) ?? TerminalSize(columns: 0, rows: 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(
      at: TerminalPosition(
        column: bounds.origin.column + by.column, row: bounds.origin.row + by.row),
      proposal: proposal)
  }
}

/// A view that takes focus and draws nothing, so a pane can have focus and no leaf.
private struct Hollow: DescribedView {
  let isFocusable = true

  var viewDescription: ViewDescription { ViewDescription(role: "hollow") }

  var body: some View {
    EmptyView().frame(width: 6, height: 2)
  }
}

/// Two panes side by side, the first of which draws nothing, and the line between them.
private struct BarePanes: _LayoutView, _PaneStackView {
  typealias Body = Never

  func _hasSameLayout(as other: any View) -> Bool { other is Self }

  func _sizeThatFits(
    _ proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    TerminalSize(columns: 11, rows: 1)
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    for (index, (column, width)) in [(0, 5), (6, 5), (5, 1)].enumerated() {
      subviews[index].place(
        TerminalPosition(column: bounds.origin.column + column, row: bounds.origin.row),
        ProposedSize(width: width, height: 1))
    }
  }

  func _visitChildren(
    in environment: EnvironmentValues, environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    let views: [any View] = [
      BarePane(content: Hollow().prefersDefaultFocus()), BarePane(content: Text("other")),
      BareLine(),
    ]
    for (index, view) in views.enumerated() {
      visit(
        _ViewChild(
          slot: .index(index), view: view, environment: environment,
          environmentOverrides: environmentOverrides))
    }
  }
}

private struct BarePane<Content: View>: _FocusRingHost, _PaneView {
  let content: Content
  let isCollapsed = false
  let takesFocusWithinTint = true

  var body: some View { content }
}

/// Draws `f` where it stands on the edge of the pane that has focus.
private struct BareLine: _LineLeaf {
  func line(
    cells: Rect, at origin: TerminalPosition, environment: EnvironmentValues
  ) -> _DrawnLine? { nil }

  func render(
    in region: inout RenderRegion, environment: EnvironmentValues,
    at origin: TerminalPosition, around: _LinesAround
  ) {
    let isEdge = around.isFocusEdge(column: origin.column, row: origin.row)
    region.write(
      isEdge ? "f" : "-", at: TerminalPosition(column: 0, row: 0), style: Style())
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize { TerminalSize(columns: 1, rows: 1) }
}

/// A view that opens a layer and is asked to close it.
private struct Opener: DescribedView {
  let close: () -> Void
  let content: AnyView
  let dims: Bool
  let isOpen: Bool
  let layer: AnyView
  let placement: LayerPlacement
  var policy = LayerPolicy.passive

  var viewDescription: ViewDescription { ViewDescription(role: "opener") }

  var body: some View {
    content.layer(
      isOpen: isOpen, policy: policy, placement: placement, dimsPage: dims,
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: { layer })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    close()
    return .handled
  }
}

/// A random view. A name keeps what the program holds for it.
@MainActor
private indirect enum Nest {
  case boxed(Self)
  case button(Int)
  case framed(Self, width: Int?, height: Int?)
  /// A list whose every view has the frame, for the layout around it to place. What is
  /// larger than its frame is drawn beyond it.
  case framedEach([Self], width: Int?, height: Int?)
  case hollow
  case input(Int)
  case layered(Self, over: Self, name: Int, LayerPlacement, dims: Bool)
  case list(Self, name: Int)
  case moved(Self, by: TerminalPosition)
  case overlaid(Self, over: Self)
  case recolored(Self)
  case scrolled(Self, Axis.Set, name: Int)
  /// A scroll view of several views: the first, and a list of them that grows and shrinks.
  case scrolledEach([Self], Axis.Set, name: Int)
  case shimmer
  case spinner(Int)
  case split([Self], Axis, name: Int)
  /// Panes whose dividers take the colour of the pane that has focus.
  case splitKind([Self], Axis)
  case stacked([Self], Axis)
  case text(Int)
  /// Its content on every other second only.
  case timed(Self)

  static func random(
    depth: Int, names: inout Int, using generator: inout Generator
  ) -> Self {
    names += 1
    let name = names
    guard depth > 0 else {
      return generator.pick([
        .button(name), .hollow, .input(name), .shimmer, .spinner(name), .text(name),
        .text(name),
      ])
    }
    func one() -> Self { random(depth: depth - 1, names: &names, using: &generator) }
    func some(_ count: ClosedRange<Int>) -> [Self] {
      (0..<Int.random(in: count, using: &generator)).map { _ in one() }
    }
    let axis: Axis = Bool.random(using: &generator) ? .horizontal : .vertical
    let width = generator.pick([nil, 3, 12])
    let height = generator.pick([nil, 0, 1, 2, 6])
    switch Int.random(in: 0..<19, using: &generator) {
    case 0, 1: return .boxed(one())
    case 2: return .framed(one(), width: width, height: height)
    case 3:
      return .layered(
        one(), over: one(), name: name,
        generator.pick([
          .besideOwner(.below), .besideOwner(.above), .screen(.bottom), .screen(.center),
        ]), dims: Bool.random(using: &generator))
    case 4, 5: return .list(one(), name: name)
    case 6:
      return .moved(
        one(),
        by: TerminalPosition(
          column: Int.random(in: -6...6, using: &generator),
          row: Int.random(in: -4...4, using: &generator)))
    case 7: return .overlaid(one(), over: one())
    case 8: return .recolored(one())
    case 9, 10:
      return .scrolled(
        .stacked(some(2...6), .vertical),
        generator.pick([.vertical, .horizontal, [.horizontal, .vertical]]), name: name)
    case 11:
      return .scrolledEach(
        some(2...4),
        generator.pick([.vertical, .horizontal, [.horizontal, .vertical]]), name: name)
    case 12: return .split(some(2...3), axis, name: name)
    case 13: return .splitKind(some(2...3), axis)
    case 14, 15: return .stacked(some(2...5), axis)
    case 16, 17: return .framedEach(some(2...4), width: width, height: height)
    default: return .timed(one())
    }
  }
}

/// A program that shows one ``Nest``. A letter it is sent changes what one of them holds.
@MainActor
private final class Program: @MainActor Application {
  let isFinished = false
  private var counts: [Int: Int] = [:]
  private let nest: Nest
  private var offsets: [Int: TerminalPosition] = [:]
  private var openLayers: Set<Int> = []
  private var panes: [Int: [SplitViewPane]] = [:]
  private var tallies: [Int: Int] = [:]
  private var texts: [Int: String] = [:]

  var body: some View { view(of: nest) }

  init(_ nest: Nest) {
    self.nest = nest
  }

  /// Changes something of every name by `generator`'s numbers.
  func change(names: Int, using generator: inout Generator) {
    for name in 1...names where Int.random(in: 0..<3, using: &generator) == 0 {
      offsets[name] = TerminalPosition(
        column: Int.random(in: 0..<20, using: &generator),
        row: Int.random(in: 0..<40, using: &generator))
      counts[name] = Int.random(in: 0..<25, using: &generator)
      openLayers.formSymmetricDifference([name])
      let first = Int.random(in: 0..<30, using: &generator)
      if panes[name] != nil {
        panes[name]?[0].sizing.ideal = first
        panes[name]?[1].isCollapsed.toggle()
      }
    }
  }

  /// Changes only what texts say: a tally of as many digits as the last keeps a text's
  /// width, and another does not.
  func retally(names: Int, using generator: inout Generator) {
    for name in 1...names where Bool.random(using: &generator) {
      tallies[name] = Int.random(in: 0..<25, using: &generator)
    }
  }

  func apply(_ event: InputEvent) {}

  private func view(of nest: Nest) -> AnyView {
    switch nest {
    case .boxed(let content):
      return AnyView(Box(title: "box") { view(of: content) })
    case .button(let name):
      return AnyView(Button("button \(name)") {})
    case .framed(let content, let width, let height):
      return AnyView(view(of: content).frame(width: width, height: height))
    case .framedEach(let contents, let width, let height):
      return AnyView(
        ForEach(contents.indices, id: \.self) { self.view(of: contents[$0]) }
          .frame(width: width, height: height))
    case .hollow:
      return AnyView(Hollow())
    case .input(let name):
      return AnyView(
        Input(
          text: Binding(get: { self.texts[name] ?? "in" }, set: { self.texts[name] = $0 })
        ))
    case .layered(let layer, let content, let name, let placement, let dims):
      return AnyView(
        Opener(
          close: { self.openLayers.remove(name) }, content: view(of: content), dims: dims,
          isOpen: openLayers.contains(name), layer: view(of: layer), placement: placement)
      )
    case .list(let content, let name):
      return AnyView(
        VStack(alignment: .leading, spacing: 0) {
          ForEach(0..<(counts[name] ?? 12), id: \.self) { row in
            if row % 16 == 1 { self.view(of: content) } else { Text("row \(row)") }
          }
        })
    case .moved(let content, let by):
      return AnyView(Moved(by: by) { view(of: content) })
    case .overlaid(let layer, let content):
      return AnyView(view(of: content).overlay { self.view(of: layer) })
    case .recolored(let content):
      return AnyView(
        ZStack(alignment: .topLeading) {
          view(of: content)
          Recolor(.disabled)
        })
    case .scrolled(let content, let axes, let name):
      let offset = Binding(
        get: { self.offsets[name] ?? TerminalPosition(column: 0, row: 0) },
        set: { self.offsets[name] = $0 })
      return AnyView(ScrollView(axes, offset: offset) { view(of: content) })
    case .scrolledEach(let contents, let axes, let name):
      let offset = Binding(
        get: { self.offsets[name] ?? TerminalPosition(column: 0, row: 0) },
        set: { self.offsets[name] = $0 })
      let listed = counts[name].map { $0 % (contents.count + 1) } ?? contents.count
      return AnyView(
        ScrollView(axes, offset: offset) {
          view(of: contents[0])
          ForEach(0..<listed, id: \.self) { self.view(of: contents[$0]) }
        })
    case .shimmer:
      return AnyView(Shimmer("shimmering"))
    case .spinner(let name):
      return AnyView(Spinner("spin \(name)"))
    case .split(let contents, let axis, let name):
      if panes[name] == nil {
        panes[name] = contents.indices.map {
          SplitViewPane(id: $0, sizing: .init(ideal: 12))
        }
      }
      let panes = Binding(get: { self.panes[name] ?? [] }, set: { self.panes[name] = $0 })
      if contents.count == 3 {
        return AnyView(
          SplitView(axis: .constant(axis), panes: panes) {
            view(of: contents[0])
            view(of: contents[1])
            view(of: contents[2])
          })
      }
      return AnyView(
        SplitView(axis: .constant(axis), panes: panes) {
          view(of: contents[0])
          view(of: contents[1])
        })
    case .splitKind(let contents, let axis):
      let direction: Axis = axis == .horizontal ? .horizontal : .vertical
      if contents.count == 3 {
        return AnyView(
          SplitView(direction) {
            view(of: contents[0])
            view(of: contents[1])
            view(of: contents[2])
          })
      }
      return AnyView(
        SplitView(direction) {
          view(of: contents[0])
          view(of: contents[1])
        })
    case .stacked(let contents, .horizontal):
      return AnyView(
        HStack(spacing: 1) {
          ForEach(contents.indices, id: \.self) { self.view(of: contents[$0]) }
        })
    case .stacked(let contents, .vertical):
      return AnyView(
        VStack(alignment: .leading, spacing: 0) {
          ForEach(contents.indices, id: \.self) { self.view(of: contents[$0]) }
        })
    case .text(let name):
      return AnyView(Text("text \(name) of some words \(tallies[name] ?? 0)"))
    case .timed(let content):
      return AnyView(
        TimelineView(.every(.seconds(1))) { context in
          if context.now.components.seconds.isMultiple(of: 2) { self.view(of: content) }
          Text("\(context.now.components.seconds)s")
        })
    }
  }
}

@MainActor
private func drawn(
  _ graph: ViewGraph, size: TerminalSize
) -> (buffer: Buffer, cursor: TerminalPosition?) {
  var buffer = Buffer(size: size)
  var cursor: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { buffer in
    withUnsafeMutablePointer(to: &cursor) { cursor in
      graph.render(into: Frame(buffer: buffer, cursorPosition: cursor))
    }
  }
  return (buffer, cursor)
}

/// A program, its graph, and the screen the last frame left.
@MainActor
private final class Host {
  /// Everything a frame shows or leaves for the next step.
  struct Shown: Equatable {
    var buffer: Buffer
    var cursor: TerminalPosition?
    var described: [DescribedNode]
    /// The tree with every frame, and how many leaves were drawn, without how many views
    /// were measured and placed, which is what skipping a layout saves.
    var dump: String
    var isClean: Bool
    var nextTick: Duration?
    var ticks: [TickRequirement]
  }

  let graph: ViewGraph
  let program: Program
  private var size: TerminalSize

  init(
    _ nest: Nest, size: TerminalSize, laysOutEveryChange: Bool = false,
    paintsEverything: Bool
  ) {
    let program = Program(nest)
    self.program = program
    self.size = size
    graph = ViewGraph(root: { program.body }, size: size)
    graph.laysOutEveryChange = laysOutEveryChange
    graph.paintsEverything = paintsEverything
  }

  func send(_ event: InputEvent) {
    if case .resize(let size) = event {
      self.size = size
    }
    Step.run(program, graph: graph, event: event, isolation: MainActor.shared)
  }

  func frame() -> Shown {
    let (buffer, cursor) = drawn(graph, size: size)
    return Shown(
      buffer: buffer, cursor: cursor, described: graph.describedNodes(),
      dump: graph.dump().replacing(#/measurements=\d+ placements=\d+ /#, with: ""),
      isClean: !graph.needsRender
        && !graph.diagnostics.nodes.contains(where: \.needsRender),
      nextTick: graph.nextTick, ticks: graph.tickRequirements)
  }
}

/// What a frame leaves out: the paint of the views with nothing in sight, and the layout
/// after changes that kept their size.
@MainActor
@Suite(.timeLimit(.minutes(2)))
struct PaintInSightTests {
  @Test(arguments: 0..<12)
  func
    `random pages look as they do when every change is laid out and every view visited`(
      seed: UInt64
    )
  {
    var generator = Generator(state: seed)
    var names = 0
    let nest = Nest.random(depth: 4, names: &names, using: &generator)
    var size = TerminalSize(columns: 50, rows: 16)
    let cut = Host(nest, size: size, paintsEverything: false)
    let whole = Host(nest, size: size, laysOutEveryChange: true, paintsEverything: true)
    let hosts = [cut, whole]
    var time = Duration.zero

    for step in 0..<10 {
      let position = TerminalPosition(
        column: Int.random(in: 0..<max(size.columns, 1), using: &generator),
        row: Int.random(in: 0..<max(size.rows, 1), using: &generator))
      let action = Int.random(in: 0..<12, using: &generator)
      switch action {
      case 0:
        size = TerminalSize(
          columns: Int.random(in: 1...70, using: &generator),
          rows: Int.random(in: 1...24, using: &generator))
        for host in hosts { host.send(.resize(size)) }
      case 1, 2:
        let direction = generator.pick([
          MouseScrollDirection.down, .down, .up, .left, .right,
        ])
        for host in hosts {
          host.send(.mouse(MouseEvent(kind: .scroll(direction), position: position)))
        }
      case 3:
        for host in hosts {
          host.send(.mouse(MouseEvent(kind: .move, position: position)))
        }
      case 4:
        for host in hosts { host.send(.key(Key(code: .tab))) }
      case 5:
        // The same numbers for both programs; a letter then has each evaluate its body.
        let numbers = generator
        for host in hosts {
          generator = numbers
          host.program.change(names: names, using: &generator)
          host.send(.key(Key(code: .character("x"))))
        }
      case 6...9:
        let numbers = generator
        for host in hosts {
          generator = numbers
          host.program.retally(names: names, using: &generator)
          host.send(.key(Key(code: .character("x"))))
        }
      default:
        time += .milliseconds(generator.pick([80, 240, 1_000]))
        for host in hosts {
          host.graph.beginStep()
          _ = host.graph.advance(to: time)
        }
      }

      let (shown, expected) = (cut.frame(), whole.frame())
      #expect(shown.isClean, "seed \(seed), step \(step), action \(action)")
      guard shown == expected else {
        Issue.record(
          """
          seed \(seed), step \(step), action \(action): \
          buffer \(shown.buffer == expected.buffer), cursor \(shown.cursor == expected.cursor), \
          described \(shown.described == expected.described), \
          dump \(shown.dump == expected.dump), ticks \(shown.ticks == expected.ticks)
          """)
        return
      }
    }
    #expect(cut.graph.paintVisits <= whole.graph.paintVisits)
  }

  @Test
  func `a frame visits as many views however many rows are out of sight`() {
    func visits(rows: Int, offset: Int) -> Int {
      let offset = Binding.constant(TerminalPosition(column: 0, row: offset))
      let size = TerminalSize(columns: 20, rows: 5)
      let graph = ViewGraph(
        root: {
          ScrollView(offset: offset) {
            VStack(alignment: .leading, spacing: 0) {
              ForEach(0..<rows, id: \.self) { Text("row \($0)") }
            }
          }
        }, size: size)
      _ = drawn(graph, size: size)
      return graph.paintVisits
    }

    #expect(visits(rows: 1_000, offset: 500) == visits(rows: 50, offset: 20))
  }

  @Test
  func `a tick after a key the program ignores visits as many views as one before it`() {
    let nest = Nest.stacked(
      [.spinner(1), .scrolled(.list(.text(2), name: 3), .vertical, name: 4)], .vertical)
    let host = Host(
      nest, size: TerminalSize(columns: 20, rows: 5), paintsEverything: false)
    _ = host.frame()
    var time = Duration.zero
    func visitsOfTick() -> Int {
      let before = host.graph.paintVisits
      time += .milliseconds(80)
      host.graph.beginStep()
      _ = host.graph.advance(to: time)
      _ = host.frame()
      return host.graph.paintVisits - before
    }

    let before = visitsOfTick()
    host.send(.key(Key(code: .character("x"))))
    #expect(visitsOfTick() == before)
  }

  @Test
  func `a caret is found in a layer that lost its rows and is not laid out yet`() {
    let size = TerminalSize(columns: 20, rows: 16)
    var rows = 9
    func opener(
      _ layer: some View, _ placement: LayerPlacement, _ policy: LayerPolicy
    ) -> Opener {
      Opener(
        close: {}, content: AnyView(Text("page")), dims: false, isOpen: true,
        layer: AnyView(layer), placement: placement, policy: policy)
    }
    // The hint is laid out first, and drawing what is named "a" says where its caret is.
    let graphs = [false, true].map { paintsEverything in
      let graph = ViewGraph(
        root: {
          VStack(alignment: .leading, spacing: 0) {
            opener(Text("hint"), .atCaret(anchor: "a", .below), .companion)
            opener(
              VStack(alignment: .leading, spacing: 0) {
                ForEach(0..<rows, id: \.self) { Text("row \($0)") }
                Input(text: "in").prefersDefaultFocus()
              }
              .overlayAnchor("a"), .screen(.center), .shared)
          }
        }, size: size)
      graph.paintsEverything = paintsEverything
      return graph
    }
    func pictures() -> [Buffer] { graphs.map { drawn($0, size: size).buffer } }

    let full = pictures()
    #expect(full[0] == full[1])
    rows = 0
    for graph in graphs { graph.update() }
    let short = pictures()
    #expect(short[0] == short[1])
    #expect(short[0] != full[0])
  }

  @Test
  func `a pane that has focus and draws nothing still colours its divider`() {
    let size = TerminalSize(columns: 11, rows: 1)
    let graph = ViewGraph(root: { BarePanes() }, size: size)

    let line = drawn(graph, size: size).buffer.cell(row: 0, column: 5)
    #expect(line?.content == .grapheme("f"))
  }
}
