import Tessera
import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

/// What the fixture views did, and what the app shows.
private final class Page {
  var bodies = 0
  var applied: [InputEvent] = []
  var showsRows = true
  var hovers = true
  var isCovered = false
  var showsMenu = false
  var rowCount = 3
}

/// Rows drawn as one leaf, two lines each and five cells wide, which mark the one the
/// pointer rests on with `>`. The last two cells of a row belong to no part.
private struct Rows: DescribedView {
  let page: Page
  var hovers = true
  var name = "r"

  var viewDescription: ViewDescription {
    ViewDescription(role: "rows", label: "rows")
  }

  var pointerInterest: PointerInterest {
    hovers ? [.presses, .hover] : .presses
  }

  var body: some View {
    page.bodies += 1
    return EnvironmentReader { environment in
      TextRows(
        (0..<page.rowCount).map { row in
          let mark = row == environment.hoveredPart ? ">" : " "
          return "\(mark)\(name)\(row)  \n     "
        }.joined(separator: "\n"))
    }
  }

  func hoverPart(at pointer: PointerEvent) -> Int? {
    pointer.position.column < 3 ? pointer.position.row / 2 : nil
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    DescribedEvent(name: "pointer")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A one-row view that takes presses, and those outside it as an open menu does when
/// `isMenu`.
private struct Cover: DescribedView {
  var isMenu = false

  var viewDescription: ViewDescription {
    ViewDescription(role: "cover", label: "cover")
  }

  var pointerInterest: PointerInterest {
    isMenu ? [.presses, .outsidePresses] : .presses
  }

  var body: some View {
    TextRows("cover")
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    DescribedEvent(name: "pointer")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A view that draws hover as a whole, on its first line, and holds a ``Cover`` on its
/// second.
private struct Card: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "card", label: "card")
  }

  var pointerInterest: PointerInterest {
    [.presses, .hover]
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      EnvironmentReader { environment in
        TextRows(environment.hoveredPart == nil ? " card" : ">card")
      }
      Cover()
      TextRows("end")
    }
  }

  func hoverPart(at pointer: PointerEvent) -> Int? {
    0
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    DescribedEvent(name: "pointer")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A one-row view that draws hover as a whole and owns a layer under it, over the views
/// that follow, which holds the rows of `dialog`, named `d`, and a line that says whether
/// the layer was told that the pointer rests on its owner. A press outside closes it.
private struct Opener: DescribedView {
  let dialog: Page
  var policy = LayerPolicy.exclusive
  /// Whether the layer stays open when it is asked to close.
  var isStubborn = false
  var takesPointer = true

  var viewDescription: ViewDescription {
    ViewDescription(role: "opener", label: "opener")
  }

  var pointerInterest: PointerInterest {
    guard takesPointer else {
      return []
    }
    return dialog.hovers ? [.presses, .hover] : .presses
  }

  var body: some View {
    EnvironmentReader { environment in
      TextRows(environment.hoveredPart == nil ? " open" : ">open")
    }
    .layer(
      isOpen: dialog.showsRows, policy: policy, placement: .besideOwner(.below),
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: {
        VStack(alignment: .leading, spacing: 0) {
          Rows(page: dialog, hovers: dialog.hovers, name: "d")
          EnvironmentReader { environment in
            TextRows(environment.hoveredPart == nil ? " told" : ">told")
          }
        }
      }
    )
  }

  func hoverPart(at pointer: PointerEvent) -> Int? {
    0
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    if !isStubborn {
      dialog.showsRows = false
    }
    return .handled
  }
}

/// A one-row view that takes no pointer input and owns an open dialog under it, which holds
/// an ``Opener`` that takes none either, for a menu over the views that follow, and the
/// rows of `rows`.
private struct DialogOpener: DescribedView {
  let rows: Page
  let menu: Page

  var viewDescription: ViewDescription {
    ViewDescription(role: "opener", label: "dialog")
  }

  var body: some View {
    TextRows("dialog")
      .layer(
        isOpen: true, policy: .exclusive, placement: .besideOwner(.below),
        closeEvent: { _ in DescribedEvent(name: "close") },
        content: {
          VStack(alignment: .leading, spacing: 0) {
            Opener(dialog: menu, takesPointer: false)
            Rows(page: rows)
          }
        }
      )
  }
}

/// A view that draws hover and takes no presses.
private struct Hoverer: DescribedView {
  var viewDescription: ViewDescription { ViewDescription(role: "hoverer", label: "h") }

  var pointerInterest: PointerInterest { .hover }

  var body: some View {
    EnvironmentReader { environment in
      TextRows(environment.hoveredPart == nil ? " h " : ">h ")
    }
  }

  func hoverPart(at pointer: PointerEvent) -> Int? { 0 }
}

/// A one-row view that draws hover as a whole, and takes the pointer on the two cells
/// before it too, as a divider does beside its line.
private struct Grip: DescribedView {
  var viewDescription: ViewDescription { ViewDescription(role: "grip", label: "grip") }
  var pointerInterest: PointerInterest { [.presses, .hover] }
  var hitOutsets: EdgeInsets {
    EdgeInsets(top: 0, leading: 2, bottom: 0, trailing: 0)
  }
  var body: some View {
    EnvironmentReader { environment in
      TextRows(environment.hoveredPart == nil ? " grip" : ">grip")
    }
  }
  func hoverPart(at pointer: PointerEvent) -> Int? { 0 }
  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    DescribedEvent(name: "pointer")
  }
  func receive(_ event: DescribedEvent) -> EventDisposition { .handled }
}

/// A view that takes the presses on what it holds and draws no hover.
private struct Holder<Content: View>: DescribedView {
  @ViewBuilder let content: Content

  var viewDescription: ViewDescription { ViewDescription(role: "holder", label: "") }

  var pointerInterest: PointerInterest { .presses }

  var body: some View { content }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    DescribedEvent(name: "pointer")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition { .handled }
}

/// A line with the keys, which takes every key and paste it is offered.
private struct KeyTaker: DescribedView {
  var viewDescription: ViewDescription { ViewDescription(role: "keys", label: "keys") }
  var isFocusable: Bool { true }
  var body: some View { TextRows("keys") }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    DescribedEvent(name: "key")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition { .handled }
}

/// A line whose event names the click count of the press it is for.
private struct Clicked: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "clicked", label: "clicked")
  }
  var pointerInterest: PointerInterest { [.presses, .hover] }
  var body: some View { TextRows("clicked") }

  func hoverPart(at pointer: PointerEvent) -> Int? { 0 }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    DescribedEvent(name: "click\(pointer.clickCount)")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition { .handled }
}

private final class PageApp: Application {
  let page: Page

  var body: some View {
    ZStack(alignment: .topLeading) {
      if page.showsRows {
        Rows(page: page, hovers: page.hovers)
      }
      if page.isCovered {
        Cover().padding(EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
      }
      if page.showsMenu {
        Cover(isMenu: true).padding(
          EdgeInsets(top: 7, leading: 0, bottom: 0, trailing: 0))
      }
    }
  }

  init(page: Page) {
    self.page = page
  }

  func apply(_ event: InputEvent) {
    page.applied.append(event)
  }
}

private func mouse(_ kind: MouseEventKind, _ column: Int, _ row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

private func key(_ code: KeyCode, _ kind: KeyEventKind = .press) -> InputEvent {
  .key(Key(code: code, kind: kind))
}

/// The rows drawn as under the pointer, each by its first three cells, `>r1`, on a screen of
/// `rows` rows, which is what the graph is laid out in.
@MainActor
private func marks(_ graph: ViewGraph, rows: Int = 8) -> [String] {
  let size = TerminalSize(columns: 12, rows: rows)
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  var found: [String] = []
  for row in 0..<size.rows {
    let line = (0..<size.columns).map { column -> String in
      if case .grapheme(let text) = buffer[row, column].content {
        return text
      }
      return " "
    }
    for column in line.indices where line[column] == ">" {
      found.append(line[column...].prefix(3).joined())
    }
  }
  return found
}

@MainActor
private func makeGraph<Root: View>(
  columns: Int = 12, rows: Int = 8, @ViewBuilder _ root: @escaping () -> Root
) -> ViewGraph {
  let graph = ViewGraph(root: root, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

/// A cell where a turn of the wheel reaches other views than the pointer does.
private enum WheelCell: CaseIterable {
  case grab, owner, passive
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct HoverTests {
  /// An app over `page` and its graph, sent `events`.
  private func run(_ page: Page, _ events: InputEvent...) -> (PageApp, ViewGraph) {
    let app = PageApp(page: page)
    let graph = makeGraph { app.body }
    for event in events {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    return (app, graph)
  }

  @Test
  func `only a view that draws hover has the terminal asked for every movement`() {
    let page = Page()
    page.hovers = false
    let (_, graph) = run(page)

    let without = graph.pointerTracking
    page.hovers = true
    graph.update()
    let with = graph.pointerTracking
    page.showsRows = false
    graph.update()

    #expect(without == .buttons)
    #expect(with == .motion)
    #expect(graph.pointerTracking == .none)
  }

  @Test
  func `a view scrolled out of sight goes on asking, so scrolling changes no mode`() {
    let page = Page()
    let graph = makeGraph(rows: 2) {
      ScrollView(offset: .constant(TerminalPosition(column: 0, row: 3))) {
        VStack(spacing: 0) {
          Rows(page: page).frame(height: 2)
          TextRows("a\nb\nc\nd\ne")
        }
      }
    }

    #expect(graph.pointerTracking == .motion)
  }

  @Test
  func `a move no view draws hover for reaches the app, and one for hover does not`() {
    let page = Page()
    page.hovers = false
    let (app, graph) = run(page, mouse(.move, 1, 0))
    #expect(page.applied == [mouse(.move, 1, 0)])

    page.hovers = true
    graph.update()
    Step.run(app, graph: graph, event: mouse(.move, 1, 2), isolation: MainActor.shared)
    #expect(page.applied == [mouse(.move, 1, 0)])

    // An app that asked its host for every movement itself still gets them.
    graph.programReadsMoves = true
    Step.run(app, graph: graph, event: mouse(.move, 1, 4), isolation: MainActor.shared)
    #expect(page.applied == [mouse(.move, 1, 0), mouse(.move, 1, 4)])
    #expect(marks(graph) == [">r2"])
  }

  @Test
  func `a move inside one part evaluates no body and leaves nothing to draw`() {
    let page = Page()
    let (app, graph) = run(page, mouse(.move, 1, 0))
    #expect(marks(graph) == [">r0"])
    let bodies = page.bodies

    for (column, row) in [(2, 0), (0, 1), (2, 1)] {
      Step.run(
        app, graph: graph, event: mouse(.move, column, row), isolation: MainActor.shared)
      #expect(!graph.needsLayout)
      #expect(!graph.needsRender)
      #expect(graph.statistics.bodyEvaluations == 0)
      #expect(graph.statistics.nodesUpdated == 0)
    }
    #expect(page.bodies == bodies)

    Step.run(app, graph: graph, event: mouse(.move, 1, 2), isolation: MainActor.shared)
    #expect(page.bodies == bodies + 1)
    #expect(marks(graph) == [">r1"])
  }

  @Test
  func `hover ends where the pointer leaves the part or the view`() {
    let page = Page()
    let (app, graph) = run(page, mouse(.move, 1, 0))

    Step.run(app, graph: graph, event: mouse(.move, 4, 0), isolation: MainActor.shared)
    #expect(marks(graph).isEmpty)
    Step.run(app, graph: graph, event: mouse(.move, 1, 0), isolation: MainActor.shared)
    #expect(marks(graph) == [">r0"])
    Step.run(app, graph: graph, event: mouse(.move, 11, 7), isolation: MainActor.shared)
    #expect(marks(graph).isEmpty)
  }

  @Test
  func `hover ends when the terminal loses focus, until the pointer moves again`() {
    let page = Page()
    let (app, graph) = run(page, mouse(.move, 1, 0), .focusLost)
    #expect(marks(graph).isEmpty)

    Step.run(app, graph: graph, event: .focusGained, isolation: MainActor.shared)
    #expect(marks(graph).isEmpty)
    Step.run(app, graph: graph, event: mouse(.move, 1, 2), isolation: MainActor.shared)
    #expect(marks(graph) == [">r1"])
  }

  @Test
  func `hover ends when the row or its view goes away under a still pointer`() {
    let page = Page()
    let (_, graph) = run(page, mouse(.move, 1, 4))
    #expect(marks(graph) == [">r2"])

    page.rowCount = 2
    graph.update()
    #expect(marks(graph).isEmpty)
    page.rowCount = 3
    graph.update()
    #expect(marks(graph) == [">r2"])

    page.showsRows = false
    graph.update()
    #expect(marks(graph).isEmpty)
    // The view that comes back is another one, and the terminal reported no movement
    // since, so where the pointer is now is not known.
    page.showsRows = true
    graph.update()
    #expect(marks(graph).isEmpty)
  }

  @Test
  func `a hovered view that went away is not evaluated again`() {
    let gone = Page()
    let kept = Page()
    let graph = makeGraph {
      VStack(alignment: .leading, spacing: 0) {
        if gone.showsRows {
          Rows(page: gone).frame(height: 2)
        }
        Rows(page: kept)
      }
    }
    _ = graph.dispatch(mouse(.move, 1, 0))
    graph.updateHover()
    let bodies = gone.bodies

    gone.showsRows = false
    graph.update()

    #expect(marks(graph) == [">r0"])
    #expect(kept.bodies == 3)
    #expect(gone.bodies == bodies)
  }

  @Test
  func `hover ends when a view that takes presses covers the row, and comes back after`()
  {
    // The cover lies over the row's second line, so the line with the mark stays in sight.
    let page = Page()
    let (_, graph) = run(page, mouse(.move, 1, 1))

    page.isCovered = true
    graph.update()
    #expect(marks(graph).isEmpty)
    page.isCovered = false
    graph.update()
    #expect(marks(graph) == [">r0"])
  }

  @Test
  func `a view that holds another is not hovered where that one takes the presses`() {
    let graph = makeGraph { Card() }
    func move(_ row: Int) -> [String] {
      _ = graph.dispatch(mouse(.move, 1, row))
      graph.updateHover()
      return marks(graph)
    }

    #expect(move(0) == [">ca"])
    #expect(move(1).isEmpty)
    #expect(move(2) == [">ca"])
  }

  @Test
  func `nothing outside an open menu is hovered, since a press there only closes it`() {
    let page = Page()
    let (app, graph) = run(page, mouse(.move, 1, 0))

    page.showsMenu = true
    graph.update()
    #expect(marks(graph).isEmpty)
    Step.run(app, graph: graph, event: mouse(.move, 1, 2), isolation: MainActor.shared)
    #expect(marks(graph).isEmpty)
    page.showsMenu = false
    graph.update()
    #expect(marks(graph) == [">r1"])
  }

  @Test
  func `a scroll under a still pointer moves hover to the row that comes under it`() {
    let page = Page()
    var offset = TerminalPosition(column: 0, row: 0)
    let graph = makeGraph(rows: 4) {
      ScrollView(offset: Binding(get: { offset }, set: { offset = $0 })) {
        VStack(alignment: .leading, spacing: 0) {
          Rows(page: page)
          TextRows("a\nb\nc\nd\ne\nf")
        }
      }
    }
    _ = graph.dispatch(mouse(.move, 1, 0))
    graph.updateHover()
    #expect(marks(graph, rows: 4) == [">r0"])

    offset = TerminalPosition(column: 0, row: 2)
    graph.update()
    #expect(marks(graph, rows: 4) == [">r1"])
    offset = TerminalPosition(column: 0, row: 7)
    graph.update()
    #expect(marks(graph, rows: 4).isEmpty)
  }

  @Test
  func `a resize that moves the rows settles hover in the same frame`() {
    let page = Page()
    let graph = makeGraph {
      VStack(alignment: .leading, spacing: 0) {
        Spacer()
        Rows(page: page)
      }
    }
    _ = graph.dispatch(mouse(.move, 1, 2))
    graph.updateHover()
    #expect(marks(graph) == [">r0"])

    graph.resize(to: TerminalSize(columns: 12, rows: 6))
    #expect(marks(graph, rows: 6) == [">r1"])
    graph.resize(to: TerminalSize(columns: 12, rows: 12))
    #expect(marks(graph, rows: 12).isEmpty)
  }

  @Test
  func `while a press is held only the view that holds it is hovered`() {
    let left = Page()
    let right = Page()
    let graph = makeGraph {
      HStack(alignment: .top, spacing: 0) {
        Rows(page: left)
        Rows(page: right)
      }
    }
    func send(_ kind: MouseEventKind, _ column: Int) -> [String] {
      _ = graph.dispatch(mouse(kind, column, 0))
      graph.update()
      return marks(graph)
    }

    #expect(send(.move, 1) == [">r0"])
    #expect(send(.press(.left), 1) == [">r0"])
    #expect(send(.drag(.left), 6).isEmpty)
    #expect(send(.drag(.left), 1) == [">r0"])
    #expect(send(.drag(.left), 6).isEmpty)
    #expect(send(.release(.left), 6) == [">r0"])
  }

  // MARK: Layers

  /// An opener on the first row and the page's rows under it: with one row in `dialog` its
  /// layer covers rows 1 to 3, which are `r0` and the first line of `r1`.
  private func makeLayerGraph(
    page: Page, dialog: Page, policy: LayerPolicy = .exclusive, isStubborn: Bool = false,
    isInert: Bool = false
  ) -> ViewGraph {
    dialog.rowCount = 1
    dialog.showsRows = false
    return makeGraph {
      VStack(alignment: .leading, spacing: 0) {
        Opener(dialog: dialog, policy: policy, isStubborn: isStubborn).inert(isInert)
        Rows(page: page, hovers: page.hovers)
      }
    }
  }

  /// Sends `events` as an app's steps do, and answers what is then drawn as hovered.
  private func send(_ events: InputEvent..., to graph: ViewGraph) -> [String] {
    for event in events {
      _ = graph.dispatch(event)
      if graph.lastDispatch?.stage == .hover {
        graph.updateHover()
      } else {
        graph.update()
      }
    }
    return marks(graph)
  }

  @Test
  func `a layer that opens under a still pointer takes hover, and gives it back`() {
    let page = Page()
    let dialog = Page()
    let graph = makeLayerGraph(page: page, dialog: dialog)
    #expect(send(mouse(.move, 1, 1), to: graph) == [">r0"])

    dialog.showsRows = true
    graph.update()
    #expect(marks(graph) == [">d0"])
    dialog.showsRows = false
    graph.update()
    #expect(marks(graph) == [">r0"])
  }

  @Test
  func `a layout that moves a part of a layer under the pointer is finished with it`() {
    let page = Page()
    let dialog = Page()
    let graph = makeLayerGraph(page: page, dialog: dialog)
    dialog.showsRows = true
    graph.update()
    #expect(send(mouse(.move, 1, 3), to: graph).isEmpty)

    dialog.rowCount = 2
    graph.update()
    graph.layoutIfNeeded()
    #expect(!graph.needsLayout)
    #expect(marks(graph) == [">d1"])
  }

  @Test
  func `nothing of the page is hovered under a layer that takes focus`() {
    let page = Page()
    let dialog = Page()
    let graph = makeLayerGraph(page: page, dialog: dialog)
    dialog.showsRows = true
    graph.update()

    #expect(send(mouse(.move, 1, 1), to: graph) == [">d0"])
    // Beside the layer's part, on its line that draws no hover, and outside it.
    #expect(send(mouse(.move, 4, 1), to: graph).isEmpty)
    #expect(send(mouse(.move, 1, 3), to: graph).isEmpty)
    #expect(send(mouse(.move, 1, 5), to: graph).isEmpty)
    // A press on the owner's own cells goes to the owner, and its hover stays its own.
    #expect(send(mouse(.move, 1, 0), to: graph) == [">op"])
  }

  @Test
  func `a move inside a layer brings up to date only what it came to and left`() {
    let page = Page()
    let dialog = Page()
    let graph = makeLayerGraph(page: page, dialog: dialog)
    dialog.showsRows = true
    graph.update()
    _ = send(mouse(.move, 4, 1), to: graph)
    let bodies = (page: page.bodies, dialog: dialog.bodies)

    _ = graph.dispatch(mouse(.move, 1, 1))
    graph.updateHover()
    #expect(marks(graph) == [">d0"])
    #expect(page.bodies == bodies.page)
    #expect(dialog.bodies == bodies.dialog + 1)
  }

  @Test
  func `a press outside a layer says where the pointer is when it closes or stays`() {
    let page = Page()
    let dialog = Page()
    let closing = makeLayerGraph(page: page, dialog: dialog)
    dialog.showsRows = true
    closing.update()
    #expect(send(mouse(.move, 1, 1), to: closing) == [">d0"])
    #expect(send(mouse(.press(.left), 1, 5), to: closing) == [">r2"])

    let staying = makeLayerGraph(page: page, dialog: dialog, isStubborn: true)
    dialog.showsRows = true
    staying.update()
    #expect(send(mouse(.move, 1, 1), to: staying) == [">d0"])
    #expect(send(mouse(.press(.left), 1, 5), to: staying).isEmpty)
  }

  @Test(arguments: [LayerPolicy.exclusive, .passive])
  func `an inert layer is not hovered and hides what is under it`(
    policy: LayerPolicy
  ) {
    let page = Page()
    let dialog = Page()
    let graph = makeLayerGraph(
      page: page, dialog: dialog, policy: policy, isInert: true)
    #expect(send(mouse(.move, 1, 1), to: graph) == [">r0"])

    dialog.showsRows = true
    graph.update()
    #expect(marks(graph).isEmpty)
    #expect(graph.dispatch(mouse(.press(.left), 1, 1)) == .ignored)
    #expect(send(mouse(.move, 1, 5), to: graph) == [">r2"])
    #expect(send(mouse(.move, 1, 1), to: graph).isEmpty)
  }

  @Test
  func `an open layer asks for every movement only when it or the page draws hover`() {
    let page = Page()
    let dialog = Page()
    page.hovers = false
    dialog.hovers = false
    let graph = makeLayerGraph(page: page, dialog: dialog)
    func tracking(isOpen: Bool, page pageHovers: Bool, dialog dialogHovers: Bool)
      -> PointerTracking
    {
      page.hovers = pageHovers
      dialog.hovers = dialogHovers
      dialog.showsRows = isOpen
      graph.update()
      return graph.pointerTracking
    }

    #expect(tracking(isOpen: true, page: false, dialog: false) == .buttons)
    // The page goes on asking, so it is hovered again once the layer closes.
    #expect(tracking(isOpen: true, page: true, dialog: false) == .motion)
    #expect(send(mouse(.move, 1, 1), to: graph).isEmpty)
    #expect(tracking(isOpen: false, page: true, dialog: false) == .motion)
    #expect(marks(graph) == [">r0"])
  }

  @Test
  func `a dialog that draws hover asks for every movement under a menu that draws none`()
  {
    let rows = Page()
    let menu = Page()
    menu.hovers = false
    menu.rowCount = 1
    menu.showsRows = false
    let graph = makeGraph { DialogOpener(rows: rows, menu: menu) }
    #expect(send(mouse(.move, 1, 2), to: graph) == [">r0"])

    menu.showsRows = true
    graph.update()
    #expect(graph.pointerTracking == .motion)
    #expect(send(mouse(.move, 1, 5), to: graph).isEmpty)

    menu.showsRows = false
    graph.update()
    #expect(marks(graph) == [">r1"])
  }

  @Test
  func `the views of a layer in an inert view ask for no movement`() {
    let dialog = Page()
    let inInertView = makeGraph {
      VStack(alignment: .leading, spacing: 0) {
        Opener(dialog: dialog, takesPointer: false)
        Rows(page: dialog).inert()
      }
    }
    let open = inInertView.pointerTracking
    dialog.hovers = false
    inInertView.update()

    #expect(open == .motion)
    // The rows on the page still draw hover, and are inert.
    #expect(inInertView.pointerTracking == .buttons)
  }

  @Test
  func `the terminal reports every movement only while a layer that draws hover is open`()
  {
    let dialog = Page()
    dialog.showsRows = false
    let graph = makeGraph {
      Opener(dialog: dialog, takesPointer: false)
    }
    let before = graph.pointerTracking
    dialog.showsRows = true
    graph.update()
    let open = graph.pointerTracking
    dialog.showsRows = false
    graph.update()

    #expect(before == .none)
    #expect(open == .motion)
    #expect(graph.pointerTracking == .none)
  }

  // MARK: Presses

  @Test
  func `a view that leaves its presses to the one around it is hovered while that holds`()
  {
    let graph = makeGraph {
      HStack(alignment: .top, spacing: 0) {
        Holder { Hoverer() }
        Holder { Hoverer() }
      }
    }
    func send(_ kind: MouseEventKind, _ column: Int) -> [String] {
      _ = graph.dispatch(mouse(kind, column, 0))
      graph.update()
      return marks(graph)
    }

    #expect(send(.move, 1) == [">h "])
    #expect(send(.press(.left), 1) == [">h "])
    #expect(send(.drag(.left), 4).isEmpty)
    #expect(send(.release(.left), 4) == [">h "])
  }

  @Test
  func `a press with no movement before it hovers nothing`() {
    // A terminal that reports no movement would leave the row drawn as hovered for good.
    let page = Page()
    let (_, graph) = run(page, mouse(.press(.left), 1, 0), mouse(.release(.left), 1, 0))

    #expect(marks(graph).isEmpty)
  }

  // MARK: Typing

  @Test(
    arguments: [
      key(.down), key(.down, .repeat), key(.character("z")), .paste("z"),
    ], [false, true])
  func `typing takes the hover away, whether or not a view takes it`(
    typed: InputEvent, isTaken: Bool
  ) {
    let page = Page()
    let graph = makeGraph {
      VStack(alignment: .leading, spacing: 0) {
        Rows(page: page)
        if isTaken {
          KeyTaker()
        }
      }
    }

    #expect(send(mouse(.move, 1, 0), to: graph) == [">r0"])
    #expect(send(typed, to: graph).isEmpty)
    #expect(graph.lastDispatch?.disposition == (isTaken ? .handled : .ignored))
  }

  @Test(
    arguments: [
      key(.down, .release), key(.modifier(.leftShift)), key(.capsLock),
      key(.numLock), key(.scrollLock),
    ])
  func `a key let go, or a modifier alone, leaves the hover`(typed: InputEvent) {
    let graph = makeGraph { Rows(page: Page()) }

    #expect(send(mouse(.move, 1, 0), to: graph) == [">r0"])
    #expect(send(typed, to: graph) == [">r0"])
  }

  @Test
  func `after a key no layout and no resize brings hover back, but a report does`() {
    let page = Page()
    let graph = makeGraph { Rows(page: page) }
    #expect(send(mouse(.move, 1, 2), key(.down), to: graph).isEmpty)

    page.rowCount = 4
    graph.update()
    #expect(marks(graph).isEmpty)
    graph.resize(to: TerminalSize(columns: 12, rows: 7))
    graph.update()
    #expect(marks(graph, rows: 7).isEmpty)

    // The same cell as before the key.
    #expect(send(mouse(.move, 1, 2), to: graph) == [">r1"])
    #expect(send(key(.down), mouse(.move, 1, 4), to: graph) == [">r2"])
  }

  @Test
  func `after a key neither a scroll nor a closing layer brings hover back`() {
    let page = Page()
    page.rowCount = 6
    var offset = TerminalPosition(column: 0, row: 0)
    let scrolled = makeGraph(rows: 4) {
      ScrollView(offset: Binding(get: { offset }, set: { offset = $0 })) {
        Rows(page: page)
      }
    }
    _ = send(mouse(.move, 1, 2), key(.down), to: scrolled)
    offset = TerminalPosition(column: 0, row: 2)
    scrolled.update()
    #expect(marks(scrolled, rows: 4).isEmpty)

    let dialog = Page()
    dialog.rowCount = 1
    dialog.showsRows = false
    let layered = makeGraph {
      VStack(alignment: .leading, spacing: 0) {
        Opener(dialog: dialog)
        Rows(page: Page())
      }
    }
    #expect(send(mouse(.move, 1, 5), to: layered) == [">r2"])
    _ = send(key(.character("z")), to: layered)
    dialog.showsRows = true
    layered.update()
    dialog.showsRows = false
    layered.update()
    #expect(marks(layered).isEmpty)
  }

  @Test(
    arguments: [
      MouseEventKind.press(.left), .drag(.left), .release(.left), .scroll(.down),
    ])
  func `a press, a drag, a release or the wheel brings hover back`(
    kind: MouseEventKind
  ) {
    let graph = makeGraph { Rows(page: Page()) }

    #expect(send(mouse(.move, 1, 0), key(.down), to: graph).isEmpty)
    #expect(send(mouse(kind, 1, 0), to: graph) == [">r0"])
  }

  /// A graph in which `cell` is at the answered position.
  private func graph(at cell: WheelCell) -> (ViewGraph, column: Int, row: Int) {
    if cell == .grab {
      let graph = makeGraph {
        HStack(alignment: .top, spacing: 0) {
          TextRows("side  ")
          Grip()
        }
      }
      return (graph, 5, 0)
    }
    let dialog = Page()
    let graph = makeLayerGraph(
      page: Page(), dialog: dialog, policy: cell == .owner ? .exclusive : .passive)
    dialog.showsRows = true
    graph.update()
    return (graph, 1, cell == .owner ? 0 : 1)
  }

  @Test(arguments: WheelCell.allCases)
  fileprivate func `after a key the wheel hovers what the pointer itself reaches`(
    cell: WheelCell
  ) {
    let (graph, column, row) = self.graph(at: cell)
    let lit = send(mouse(.move, column, row), to: graph)
    #expect(!lit.isEmpty)
    #expect(send(key(.character("z")), to: graph).isEmpty)
    #expect(send(mouse(.scroll(.down), column, row), to: graph) == lit)
  }

  @Test(arguments: WheelCell.allCases)
  fileprivate func `a wheel turn on a view already hovered lays nothing out again`(
    cell: WheelCell
  ) {
    let (graph, column, row) = self.graph(at: cell)
    let lit = send(mouse(.move, column, row), to: graph)
    graph.update()
    _ = graph.dispatch(mouse(.scroll(.down), column, row))
    graph.update()
    graph.layoutIfNeeded()
    #expect(graph.statistics.placements == 0)
    #expect(marks(graph) == lit)
  }

  @Test
  func `the wheel beside an open layer brings hover back for when it closes`() {
    let page = Page()
    let dialog = Page()
    let graph = makeLayerGraph(page: page, dialog: dialog)
    #expect(send(mouse(.move, 1, 5), to: graph) == [">r2"])
    dialog.showsRows = true
    graph.update()
    let turn = mouse(.scroll(.down), 1, 5)
    #expect(send(key(.character("z")), turn, to: graph).isEmpty)
    dialog.showsRows = false
    graph.update()
    #expect(marks(graph) == [">r2"])
  }

  @Test
  func `a key during a drag leaves the drag with the view that holds the press`() {
    let graph = makeGraph { Rows(page: Page()) }
    _ = send(
      mouse(.move, 1, 0), mouse(.press(.left), 1, 0), key(.character("z")), to: graph)
    #expect(marks(graph).isEmpty)

    for kind in [MouseEventKind.drag(.left), .release(.left)] {
      _ = send(mouse(kind, 1, 1), to: graph)
      #expect(graph.lastDispatch?.stage == .captured)
      #expect(graph.lastDispatch?.disposition == .handled)
    }
    #expect(marks(graph) == [">r0"])
  }

  @Test
  func `a key between two presses leaves them a double click`() {
    let graph = makeGraph { Clicked() }
    for (event, time) in [
      (mouse(.press(.left), 1, 0), 0), (mouse(.release(.left), 1, 0), 50),
      (key(.character("z")), 100), (mouse(.press(.left), 1, 0), 150),
    ] {
      _ = graph.dispatch(event, at: .milliseconds(time))
      graph.update()
    }

    #expect(graph.lastDispatch?.describedEvent?.name == "click2")
  }

  @Test
  func `a key draws again only the view whose hovered part goes`() {
    let left = Page()
    let right = Page()
    let graph = makeGraph {
      HStack(alignment: .top, spacing: 0) {
        Rows(page: left)
        Rows(page: right)
      }
    }
    _ = send(mouse(.move, 1, 0), to: graph)
    let (leftBodies, rightBodies) = (left.bodies, right.bodies)

    _ = graph.dispatch(key(.down))
    graph.updateHover()
    #expect(left.bodies == leftBodies + 1)
    #expect(right.bodies == rightBodies)
    _ = marks(graph)

    _ = graph.dispatch(key(.down))
    graph.updateHover()
    #expect(graph.statistics.bodyEvaluations == 0)
    #expect(!graph.needsLayout)
    #expect(!graph.needsRender)
  }
}
