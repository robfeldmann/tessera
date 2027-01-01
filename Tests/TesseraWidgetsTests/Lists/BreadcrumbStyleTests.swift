import Observation
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private let trail = ["home", "infra", "clusters", "k8s", "prod"].map {
  BreadcrumbItem($0, id: .string($0))
}

@Observable
private final class Model {
  var style = BreadcrumbStyle.chevron
  var selected: [BreadcrumbID] = []
}

@MainActor
private func screen(_ model: Model, columns: Int) -> StyledScreen {
  StyledScreen(columns: columns, rows: 8) {
    Breadcrumb(trail).max(3).onSelect { model.selected.append($0) }
      .breadcrumbStyle(model.style)
  }
}

@MainActor
@Suite
struct `Breadcrumb styles` {
  @Test
  func `a style reaches every trail under it, and the nearest one wins`() {
    let view = VStack {
      Breadcrumb(trail)
      Card("Runs") { Breadcrumb(trail) }
      Breadcrumb(trail).breadcrumbStyle(.chevron)
      Breadcrumb(trail).breadcrumbStyle(.automatic)
    }
    .breadcrumbStyle(.path)

    #expect(
      sentLooks(of: "breadcrumb", in: view) == [
        .name("path"), .name("path"), .name("chevron"), nil,
      ])
  }

  @Test(
    arguments: [
      (BreadcrumbStyle.automatic, nil, "›"), (.chevron, "chevron", "›"),
      (.path, "path", "/"),
    ] as [(BreadcrumbStyle, String?, String)])
  func `a trail draws the look it is sent as`(
    style: BreadcrumbStyle, sent: String?, separator: String
  ) {
    let view = Breadcrumb([trail[0], trail[1]]).breadcrumbStyle(style)

    #expect(sentLooks(of: "breadcrumb", in: view) == [sent.map { .name($0) }])
    #expect(drawnText(view, columns: 40, rows: 1) == "home \(separator) infra")
  }

  @Test(arguments: [60, 24])
  func `a chevron trail opens its fold to a click and walks it with keys`(columns: Int)
    throws
  {
    let model = Model()
    let trail = screen(model, columns: columns)

    try trail.click("home")
    try trail.click("…")
    try trail.click("clusters")
    try trail.click("…")
    trail.press(.down)
    trail.press(.enter)

    #expect(model.selected == ["home", "clusters", "clusters"])
  }

  @Test(arguments: [60, 24])
  func `a path's fold takes no click, and the keys step over it`(columns: Int) throws {
    let model = Model()
    model.style = .path
    let trail = screen(model, columns: columns)

    try trail.click("home")
    try trail.click("…")
    trail.press(.right)
    trail.press(.enter)

    #expect(model.selected == ["home", "k8s"])
  }

  @Test
  func `an open fold keeps its cursor through a path and back`() throws {
    let model = Model()
    let trail = screen(model, columns: 60)
    try trail.click("…")
    trail.press(.down)
    let before = trail.text
    let focused = trail.graph.focusedIdentity

    model.style = .path
    #expect(trail.text != before)
    model.style = .chevron

    #expect(trail.text == before)
    #expect(trail.graph.focusedIdentity == focused)
    trail.press(.enter)
    #expect(model.selected == ["clusters"])
  }

  @Test
  func `a trail without onSelect takes no focus, key or press`() {
    var control = BreadcrumbControl(Breadcrumb(trail).identified()).max(3).open()
    #expect(!control.takesFocus)
    #expect(control.keyBindings.isEmpty)
    #expect(control.pointerEvents.isEmpty)
    var state = BreadcrumbState()
    #expect(
      control.receive(
        DescribedEvent(name: "select", value: .record(["string": .string("home")])),
        state: &state) == .ignored)
    // Neither the program's `open` nor a fold a person had opened shows a menu.
    control.viewState = BreadcrumbState(hasOpened: true, isOpen: true)
    control.reconcile(&control.viewState, isFocused: false)
    #expect(control.stateDescription.isEmpty)
    #expect(
      drawnText(Breadcrumb(trail).max(3).open(), columns: 40, rows: 6)
        .split(separator: "\n")
        == ["home › ▐…▌ › k8s › prod"])
  }

  @Test
  func `the keys reach every crumb of a trail that repeats a name`() {
    var chosen: [Folder] = []
    let trail = [
      Folder(rawValue: "home", depth: 0), Folder(rawValue: "src", depth: 1),
      Folder(rawValue: "src", depth: 2), Folder(rawValue: "main", depth: 3),
    ]
    let app = BreadcrumbViewApp(
      Breadcrumb(trail.map { BreadcrumbItem($0.rawValue, value: $0) }).onSelect {
        chosen.append($0)
      })
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 40, rows: 1))
    graph.layoutIfNeeded()
    func press(_ code: KeyCode) {
      Step.run(
        app, graph: graph, event: .key(Key(code: code)), isolation: MainActor.shared)
      graph.update()
    }

    // The keys start on the nearest parent and walk toward the root.
    press(.tab)
    press(.enter)
    press(.left)
    press(.enter)
    press(.left)
    press(.enter)

    #expect(chosen == [trail[2], trail[1], trail[0]])
  }
}

private struct Folder: RawRepresentable, Hashable {
  let rawValue: String
  let depth: Int

  init?(rawValue: String) {
    self.init(rawValue: rawValue, depth: 0)
  }

  init(rawValue: String, depth: Int) {
    self.rawValue = rawValue
    self.depth = depth
  }
}

@MainActor
private final class BreadcrumbViewApp<Root: View>: @MainActor Application {
  let root: Root

  var body: some View { root }

  init(_ root: Root) {
    self.root = root
  }

  func apply(_ event: InputEvent) {}
}
