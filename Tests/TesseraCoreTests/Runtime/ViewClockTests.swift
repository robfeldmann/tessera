import Foundation
import TesseraTerminalBuffer
import TesseraTerminalCore
import Testing

@testable import TesseraCore

/// What the program holds, and what the graph did with its views.
private final class Page {
  var hidden: Set<Int> = []
  /// Each evaluation and drawing since the last ``takeLog()``, with the time it read in
  /// milliseconds.
  var log: [String] = []
  var requirements: [String: TickRequirement] = [:]
  var scroll = 0
  var handColumns = 4

  func note(_ what: String, at time: Duration) {
    log.append("\(what) \(Int(time / .milliseconds(1)))")
  }

  func takeLog() -> [String] {
    defer { log = [] }
    return log
  }
}

/// A leaf, four cells wide, that draws the time and asks for what the page says.
private struct Hand: _TickingLeaf {
  let name: String
  let page: Page

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: page.handColumns, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    page.note("draw \(name)", at: environment.now)
  }

  func tickRequirement(
    state: Void, size: TerminalSize, environment: EnvironmentValues
  ) -> TickRequirement {
    page.requirements[name] ?? .none
  }
}

/// A view whose body reads the time and asks for what the page says.
private struct Label: DescribedView {
  let name: String
  let page: Page

  var viewDescription: ViewDescription {
    ViewDescription(role: "label", label: name)
  }

  var body: some View {
    EnvironmentReader { environment in
      note(environment)
    }
  }

  func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    page.requirements[name] ?? .none
  }

  private func note(_ environment: EnvironmentValues) -> TextRows {
    page.note("body \(name)", at: environment.now)
    return TextRows(name)
  }
}

/// A view equal to its last value, which keeps when it appeared and shows for one second.
private struct Notice: Equatable, StatefulView {
  struct Shown: Equatable {
    var since: Duration?
    var isOver = false
  }

  var viewState = Shown()

  var viewDescription: ViewDescription {
    ViewDescription(role: "notice")
  }

  var body: some View {
    TextRows(viewState.isOver ? "over" : "shown")
  }

  func reconcile(
    _ state: inout Shown, isFocused: Bool, in environment: EnvironmentValues
  ) {
    let since = state.since ?? environment.now
    state = Shown(since: since, isOver: environment.now >= since + .seconds(1))
  }

  func tickRequirement(
    state: Shown, in environment: EnvironmentValues
  ) -> TickRequirement {
    state.isOver ? .none : state.since.map { .at($0 + .seconds(1)) } ?? .none
  }
}

/// A view of no cells that holds a passive layer open for two seconds, as the holder of a
/// toast does.
private struct Holder: StatefulView {
  /// Whether the layer was taken down.
  var viewState = false

  var viewDescription: ViewDescription {
    ViewDescription(role: "holder")
  }

  var body: some View {
    EmptyView().layer(
      isOpen: !viewState, policy: .passive, placement: .screen(.bottom),
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: { TextRows("up") })
  }

  func reconcile(
    _ isDown: inout Bool, isFocused: Bool, in environment: EnvironmentValues
  ) {
    isDown = environment.now >= .seconds(2)
  }

  func tickRequirement(
    state isDown: Bool, in environment: EnvironmentValues
  ) -> TickRequirement {
    isDown ? .none : .at(.seconds(2))
  }
}

/// A view that takes no room until five seconds have passed.
private struct Later: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "later")
  }

  var body: some View {
    EnvironmentReader { environment in
      if environment.now >= .seconds(5) {
        TextRows("now")
      }
    }
  }

  func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    .at(.seconds(5))
  }
}

/// A view that asks for one second, and tells the view it holds that it has come.
private struct Leader: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "leader")
  }

  var body: some View {
    EnvironmentReader { environment in
      Follower(isAsking: environment.now >= .seconds(1))
    }
  }

  func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    .at(.seconds(1))
  }
}

/// A view that asks for five seconds once it is told to, and draws the same before and
/// after.
private struct Follower: DescribedView {
  let isAsking: Bool

  var viewDescription: ViewDescription {
    ViewDescription(role: "follower")
  }

  var body: some View {
    TextRows("a")
  }

  func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    isAsking ? .at(.seconds(5)) : .none
  }
}

/// A column of one-row views that leaves some out and starts some rows above its bounds, as
/// a scrolled one does.
private struct Window<Content: View>: View, _LayoutView {
  typealias Body = Never

  let page: Page
  @ViewBuilder let content: Content

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: environmentOverrides, visit)
  }

  func _sizeThatFits(
    _ proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    size
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    for (index, subview) in subviews.enumerated() where !page.hidden.contains(index) {
      subview.place(
        TerminalPosition(column: 0, row: bounds.origin.row + index - page.scroll),
        ProposedSize(width: size.columns, height: 1))
    }
  }
}

private let size = TerminalSize(columns: 8, rows: 2)

/// Renders the graph and answers its first cell.
@discardableResult
private func draw(_ graph: ViewGraph) -> Cell.Content {
  withTestFrame(size: size) { graph.render(into: $0) }.buffer[0, 0].content
}

/// A drawn graph of `content` in a ``Window``, whose root notes each of its evaluations.
private func drawnGraph<Content: View>(
  _ page: Page, @ViewBuilder _ content: @escaping () -> Content
) -> ViewGraph {
  let graph = ViewGraph(
    root: {
      page.log.append("root")
      return Window(page: page, content: content)
    }, size: size)
  draw(graph)
  page.log = []
  return graph
}

// MARK: - The requirement

@Test
func `beats fall on the whole multiples of the interval, whenever they are asked for`() {
  let beats = TickRequirement.every(.milliseconds(80))

  #expect(beats.next(after: .zero) == .milliseconds(80))
  #expect(beats.next(after: .milliseconds(79)) == .milliseconds(80))
  #expect(beats.next(after: .milliseconds(80)) == .milliseconds(160))
  #expect(beats.next(after: .seconds(1)) == .milliseconds(1_040))
  #expect(TickRequirement.every(.zero).next(after: .zero) == nil)
}

@Test
func `beats end with one at the time given, on a multiple of the interval or not`() {
  let even = TickRequirement.every(.milliseconds(100), until: .milliseconds(300))
  #expect(even.next(after: .milliseconds(200)) == .milliseconds(300))
  #expect(even.next(after: .milliseconds(300)) == nil)

  let uneven = TickRequirement.every(.milliseconds(100), until: .milliseconds(250))
  #expect(uneven.next(after: .milliseconds(100)) == .milliseconds(200))
  #expect(uneven.next(after: .milliseconds(200)) == .milliseconds(250))
  #expect(uneven.next(after: .milliseconds(250)) == nil)
  #expect(uneven.next(after: .seconds(1)) == nil)

  let short = TickRequirement.every(.seconds(1), until: .milliseconds(30))
  #expect(short.next(after: .zero) == .milliseconds(30))
  #expect(TickRequirement.every(.seconds(1), until: .zero).next(after: .zero) == nil)
}

@Test
func `an instant is asked for until it comes`() {
  let instant = TickRequirement.at(.seconds(2))

  #expect(instant.next(after: .seconds(1)) == .seconds(2))
  #expect(instant.next(after: .seconds(2)) == nil)
}

@Test
func `only beats without an end are unbounded`() {
  #expect(TickRequirement.none.isBounded)
  #expect(TickRequirement.at(.seconds(1)).isBounded)
  #expect(TickRequirement.every(.seconds(1), until: .seconds(9)).isBounded)
  #expect(!TickRequirement.every(.seconds(1)).isBounded)
}

@Test
func `a decorative requirement asks for nothing on a described surface`() {
  let beats = TickRequirement.every(.seconds(1))
  var environment = EnvironmentValues()
  #expect(beats.decorative(in: environment) == beats)

  environment.surfaceKind = .described
  #expect(beats.decorative(in: environment) == .none)
}

// MARK: - A tick

@Test
func `motion is not reduced until the environment says so`() {
  var environment = EnvironmentValues()
  #expect(!environment.reducesMotion)
  environment.reducesMotion = true
  #expect(environment.reducesMotion)
}

@Test
func `a decorative requirement asks for nothing where motion is reduced`() {
  var environment = EnvironmentValues()
  environment.reducesMotion = true
  #expect(TickRequirement.every(.milliseconds(80)).decorative(in: environment) == .none)
  #expect(TickRequirement.at(.seconds(1)).decorative(in: environment) == .none)
}

@Test
func `a leaf that is due is drawn, with nothing evaluated, measured, or placed`() {
  let page = Page()
  page.requirements["a"] = .every(.milliseconds(80))
  let graph = drawnGraph(page) { Hand(name: "a", page: page) }
  let visits = graph.inputWalkVisits

  #expect(graph.nextTick == .milliseconds(80))
  #expect(graph.advance(to: .milliseconds(80)))
  #expect(graph.needsRender)
  draw(graph)

  #expect(page.takeLog() == ["draw a 80"])
  #expect(graph.statistics.bodyEvaluations == 0)
  #expect(graph.statistics.nodesUpdated == 0)
  #expect(graph.statistics.measurements == 0)
  #expect(graph.statistics.placements == 0)
  #expect(graph.inputWalkVisits == visits)
  #expect(graph.nextTick == .milliseconds(160))
}

@Test
func `a view that is due is evaluated alone, without the root or a view that is not`() {
  let page = Page()
  page.requirements = ["a": .every(.milliseconds(100)), "b": .every(.seconds(1))]
  let graph = drawnGraph(page) {
    Label(name: "a", page: page)
    Label(name: "b", page: page)
  }

  #expect(graph.advance(to: .milliseconds(100)))
  draw(graph)
  #expect(page.takeLog() == ["body a 100"])
  #expect(graph.nextTick == .milliseconds(200))

  #expect(graph.advance(to: .seconds(1)))
  draw(graph)
  #expect(page.takeLog() == ["body a 1000", "body b 1000"])
}

@Test
func `an advance that comes late brings a view up to date once, at the present`() {
  let page = Page()
  page.requirements["a"] = .every(.milliseconds(80))
  let graph = drawnGraph(page) { Label(name: "a", page: page) }

  #expect(graph.advance(to: .milliseconds(1_000)))
  draw(graph)

  #expect(page.takeLog() == ["body a 1000"])
  #expect(graph.time == .milliseconds(1_000))
  #expect(graph.nextTick == .milliseconds(1_040))
}

@Test
func `an advance before the next instant moves the time and leaves the graph clean`() {
  let page = Page()
  page.requirements["a"] = .every(.milliseconds(80))
  let graph = drawnGraph(page) { Label(name: "a", page: page) }
  let statistics = graph.statistics

  #expect(!graph.advance(to: .milliseconds(79)))

  #expect(graph.time == .milliseconds(79))
  #expect(!graph.needsRender)
  #expect(graph.statistics == statistics)
  #expect(!graph.advance(to: .milliseconds(10)))
  #expect(graph.time == .milliseconds(79))
}

@Test
func `a page where nothing ticks is not walked or drawn as time passes`() {
  let page = Page()
  let graph = drawnGraph(page) {
    Hand(name: "a", page: page)
    Label(name: "b", page: page)
  }
  let statistics = graph.statistics
  let visits = graph.inputWalkVisits

  #expect(graph.nextTick == nil)
  #expect(!graph.advance(to: .seconds(60)))

  #expect(!graph.needsRender)
  #expect(!graph.needsLayout)
  #expect(graph.statistics == statistics)
  #expect(graph.inputWalkVisits == visits)
  #expect(page.takeLog().isEmpty)
}

@Test
func `a new time makes no view unequal, so the next update skips what is unchanged`() {
  let graph = ViewGraph(root: { Notice() }, size: size)
  draw(graph)

  graph.advance(to: .milliseconds(500))
  graph.setEnvironment(EnvironmentValues())
  graph.update()

  #expect(graph.time == .milliseconds(500))
  #expect(graph.statistics.equatableSkips == 1)
  #expect(!graph.needsLayout)
}

@Test
func `a tick after the environment was replaced updates the whole page`() {
  let page = Page()
  page.requirements["a"] = .every(.milliseconds(100))
  let graph = drawnGraph(page) { Label(name: "a", page: page) }
  var environment = EnvironmentValues()
  environment.surfaceKind = .described
  graph.setEnvironment(environment)

  #expect(graph.advance(to: .milliseconds(100)))
  draw(graph)

  #expect(page.takeLog() == ["root", "body a 100"])
  #expect(graph.nextTick == .milliseconds(200))
}

// MARK: - Joining and leaving

/// How a view of a ``Window`` goes out of sight.
private enum Absence: CaseIterable {
  case clipped
  case hidden

  func begin(_ page: Page) {
    switch self {
    case .clipped: page.scroll = 1
    case .hidden: page.hidden = [0]
    }
  }

  func end(_ page: Page) {
    page.scroll = 0
    page.hidden = []
  }
}

@Test(arguments: Absence.allCases)
private func `a view out of sight asks for nothing, and asks again when it returns`(
  _ absence: Absence
) {
  let page = Page()
  page.requirements = ["a": .every(.milliseconds(80)), "b": .every(.milliseconds(80))]
  let graph = drawnGraph(page) {
    // Two views of one row, so either way of leaving takes both.
    TickingPair(page: page)
    TextRows("below")
  }
  #expect(graph.nextTick == .milliseconds(80))

  absence.begin(page)
  graph.resize(to: TerminalSize(columns: 8, rows: 3))
  graph.resize(to: size)
  #expect(graph.nextTick == nil)
  #expect(!graph.advance(to: .milliseconds(200)))
  #expect(page.takeLog().isEmpty)

  absence.end(page)
  graph.resize(to: TerminalSize(columns: 8, rows: 3))
  graph.resize(to: size)
  draw(graph)
  #expect(graph.nextTick == .milliseconds(240))
  #expect(page.takeLog() == ["body a 200", "draw b 200"])
}

/// A label with a hand in the same row.
private struct TickingPair: View {
  let page: Page

  var body: some View {
    Overlaid {
      Label(name: "a", page: page)
      Hand(name: "b", page: page)
    }
  }
}

/// A layout that places every view at its origin.
private struct Overlaid<Content: View>: View, _LayoutView {
  typealias Body = Never

  @ViewBuilder let content: Content

  func _visitChildren(
    in environment: EnvironmentValues,
    environmentOverrides: [EnvironmentOverride],
    _ visit: (_ViewChild) -> Void
  ) {
    _visitLayoutChildren(
      content, in: environment, environmentOverrides: environmentOverrides, visit)
  }

  func _sizeThatFits(
    _ proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) -> TerminalSize {
    TerminalSize(columns: 8, rows: 1)
  }

  func _placeSubviews(
    in bounds: Rect, proposal: ProposedSize, subviews: _LayoutSubviewsProxy
  ) {
    for subview in subviews {
      subview.place(bounds.origin, proposal)
    }
  }
}

@Test
func `a view whose instant passed out of sight is up to date in the frame it returns in`()
{
  let page = Page()
  let graph = drawnGraph(page) { Notice() }
  page.scroll = 1
  graph.resize(to: TerminalSize(columns: 8, rows: 3))
  graph.advance(to: .seconds(5))

  page.scroll = 0
  graph.resize(to: size)

  #expect(draw(graph) == .grapheme("o"))
  #expect(graph.nextTick == nil)
}

@Test
func `a view of no cells asks while not hidden, and closes what it holds open`() {
  let page = Page()
  // The holder gives a layout no subview, so a box around it is what one can leave out.
  let graph = drawnGraph(page) {
    Window(page: Page()) { Holder() }
  }
  func bottom() -> String {
    let buffer = withTestFrame(size: size) { graph.render(into: $0) }.buffer
    return (0..<size.columns).map { column in
      guard case .grapheme(let text) = buffer[1, column].content else {
        return ""
      }
      return text
    }.joined().trimmingCharacters(in: .whitespaces)
  }
  #expect(bottom() == "up")
  #expect(graph.nextTick == .seconds(2))

  page.hidden = [0]
  graph.resize(to: TerminalSize(columns: 8, rows: 3))
  graph.resize(to: size)
  #expect(graph.nextTick == nil)
  page.hidden = []
  graph.resize(to: TerminalSize(columns: 8, rows: 3))
  graph.resize(to: size)
  #expect(graph.nextTick == .seconds(2))

  #expect(graph.advance(to: .seconds(2)))
  #expect(bottom().isEmpty)
  #expect(graph.nextTick == nil)
}

@Test
func `a leaf of no cells asks for nothing, since time never gives it one`() {
  let page = Page()
  page.requirements = ["a": .every(.milliseconds(80))]
  page.handColumns = 0
  let graph = drawnGraph(page) { Hand(name: "a", page: page) }

  #expect(graph.nextTick == nil)
  #expect(!graph.advance(to: .milliseconds(80)))
}

@Test
func `a view that is empty until its instant appears when it comes`() {
  let page = Page()
  let graph = drawnGraph(page) { Later() }
  #expect(graph.nextTick == .seconds(5))

  #expect(graph.advance(to: .seconds(5)))

  #expect(draw(graph) == .grapheme("n"))
}

@Test
func `a view that starts asking as the view holding it catches up is heard`() {
  let page = Page()
  let graph = drawnGraph(page) { Leader() }
  page.scroll = 1
  graph.resize(to: TerminalSize(columns: 8, rows: 3))
  graph.advance(to: .seconds(2))

  page.scroll = 0
  graph.resize(to: size)

  #expect(graph.nextTick == .seconds(5))
  #expect(graph.tickRequirements == [.at(.seconds(5))])
}

@Test
func `a view keeps when it appeared, and stops asking once its instant has come`() {
  let page = Page()
  var isShown = false
  let graph = drawnGraph(page) {
    if isShown {
      Notice()
    }
  }
  graph.advance(to: .milliseconds(300))
  draw(graph)
  isShown = true
  graph.update()

  #expect(graph.tickRequirements == [.at(.milliseconds(1_300))])
  #expect(graph.nextTick == .milliseconds(1_300))
  #expect(graph.advance(to: .milliseconds(1_300)))
  #expect(graph.nextTick == nil)
  #expect(graph.tickRequirements.isEmpty)
  #expect(!graph.advance(to: .seconds(60)))
}

@Test
func `a leaf that stops asking leaves no instant`() {
  let page = Page()
  page.requirements["a"] = .every(.milliseconds(100), until: .milliseconds(200))
  let graph = drawnGraph(page) { Hand(name: "a", page: page) }

  #expect(graph.advance(to: .milliseconds(100)))
  #expect(graph.nextTick == .milliseconds(200))
  #expect(graph.advance(to: .milliseconds(200)))
  #expect(graph.nextTick == nil)
}

@Test
func `a view that starts asking joins without a layout`() {
  let page = Page()
  let graph = ViewGraph(root: { Label(name: "a", page: page) }, size: size)
  draw(graph)
  #expect(graph.nextTick == nil)

  page.requirements["a"] = .at(.seconds(3))
  graph.update()

  #expect(!graph.needsLayout)
  #expect(graph.nextTick == .seconds(3))
}

@Test
func `a view that is removed asks for nothing`() {
  let page = Page()
  page.requirements["a"] = .every(.milliseconds(80))
  var isShown = true
  let graph = drawnGraph(page) {
    if isShown {
      Label(name: "a", page: page)
    }
  }

  isShown = false
  graph.update()

  #expect(graph.nextTick == nil)
  page.log = []
  #expect(!graph.advance(to: .seconds(1)))
  #expect(page.takeLog().isEmpty)
}
