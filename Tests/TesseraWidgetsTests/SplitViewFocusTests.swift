@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The panes the program holds, the views each has, and what a paste reached.
private final class Model {
  var panes: [SplitViewPane]
  /// The panes of the split in the pane named `inner`, when there are any.
  var inner: [SplitViewPane]
  /// The names of the views of each pane. A pane with none shows its name, which takes no
  /// focus.
  var views: [String: [String]]
  var disabled: Set<String> = []
  var focus: String?
  var hasSplit = true
  var opensDialog = false
  /// Whether the dialog holds the split, which the page then does not.
  var dialogHasSplit = false
  var dialogPolicy = LayerPolicy.exclusive
  var told: [String] = []
  /// Whether the split is the root screen of a stack, whose other screens show the views
  /// of the pane named `screen`.
  var hasStack = false
  var path: [String] = []

  init(_ views: [(String, [String])], inner: [(String, [String])] = []) {
    panes = views.map { pane($0.0) }
    self.inner = inner.map { pane($0.0) }
    self.views = Dictionary(uniqueKeysWithValues: views + inner)
  }

  func collapse(_ names: String..., isCollapsed: Bool = true) {
    for name in names {
      if let index = panes.firstIndex(where: { $0.id == AnyHashable(name) }) {
        panes[index].isCollapsed = isCollapsed
      } else if let index = inner.firstIndex(where: { $0.id == AnyHashable(name) }) {
        inner[index].isCollapsed = isCollapsed
      }
    }
  }

  func open(_ names: String...) {
    for name in names {
      collapse(name, isCollapsed: false)
    }
  }
}

private func pane(_ name: String) -> SplitViewPane {
  SplitViewPane(id: name, sizing: SplitViewPaneSizing(ideal: 9))
}

/// A view that takes focus unless disabled, and answers a paste with its name.
private struct Field: DescribedView {
  let name: String
  let isDisabled: Bool
  let model: Model

  var viewDescription: ViewDescription {
    ViewDescription(role: "field", label: name)
  }

  var isFocusable: Bool {
    !isDisabled
  }

  var body: some View {
    TesseraCore.Text(name)
  }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard case .paste = input else {
      return nil
    }
    return DescribedEvent(name: "paste")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    model.told.append(name)
    return .handled
  }
}

private struct Fields: View {
  let pane: String
  let model: Model

  var body: some View {
    let names = model.views[pane] ?? []
    if pane == "scrolled" {
      ScrollView {
        fields(names)
      }
    } else {
      fields(names)
    }
  }

  private func fields(_ names: [String]) -> some View {
    VStack(spacing: 0) {
      if names.isEmpty {
        TesseraCore.Text(pane)
      }
      ForEach(names, id: \.self) { name in
        Field(name: name, isDisabled: model.disabled.contains(name), model: model)
          .focused(
            Binding(get: { model.focus }, set: { model.focus = $0 }), equals: name)
      }
    }
  }
}

/// A split of the model's panes, under a view that is in none of them, which the model
/// names `menu`, and under a dialog the program opens.
private struct Program: DescribedView {
  let model: Model
  let hasMenu: Bool

  var viewDescription: ViewDescription {
    ViewDescription(role: "program")
  }

  var declaredKeys: [KeyDeclaration] {
    [KeyDeclaration(KeyPattern(.character("x")), label: "x", event: .init(name: "x"))]
  }

  var body: some View {
    VStack(spacing: 0) {
      if hasMenu {
        Field(name: "menu", isDisabled: false, model: model)
      }
      if model.hasStack {
        NavigationStack(path: Binding(get: { model.path }, set: { model.path = $0 })) {
          split
        } destination: { _ in
          Fields(pane: "screen", model: model)
        }
      } else if model.hasSplit, !model.dialogHasSplit {
        split
      }
    }
    .layer(
      isOpen: model.opensDialog,
      policy: model.dialogPolicy,
      placement: .screen(.center),
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: {
        if model.dialogHasSplit {
          split
        } else {
          Field(name: "dialog", isDisabled: false, model: model)
        }
      })
  }

  /// A split counts its content's own children, so each number of panes has its branch.
  @ViewBuilder
  private var split: some View {
    let panes = Binding(get: { model.panes }, set: { model.panes = $0 })
    if model.panes.count == 3 {
      SplitView(panes: panes) {
        content(of: 0)
        content(of: 1)
        content(of: 2)
      }
    } else {
      SplitView(panes: panes) {
        content(of: 0)
        content(of: 1)
      }
    }
  }

  @ViewBuilder
  private func content(of index: Int) -> some View {
    let name = "\(model.panes[index].id.base)"
    if name == "inner" {
      SplitView(
        axis: .constant(.vertical),
        panes: Binding(get: { model.inner }, set: { model.inner = $0 })
      ) {
        Fields(pane: "\(model.inner[0].id.base)", model: model)
        Fields(pane: "\(model.inner[1].id.base)", model: model)
      }
    } else {
      Fields(pane: name, model: model)
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    model.told.append(event.name)
    return .handled
  }
}

private let tab = InputEvent.key(Key(code: .tab))

@MainActor
private func laidOut(_ model: Model, hasMenu: Bool = false) -> ViewGraph {
  let graph = ViewGraph(
    root: { Program(model: model, hasMenu: hasMenu) },
    size: TerminalSize(columns: 40, rows: 12))
  graph.layoutIfNeeded()
  return graph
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
private func pressTab(_ graph: ViewGraph) {
  step(graph) { _ = graph.dispatch(tab) }
}

/// The name of the view a paste reaches, which is the focused one, or `-`.
@MainActor
private func focused(_ graph: ViewGraph, _ model: Model) -> String {
  let count = model.told.count
  _ = graph.dispatch(.paste("text"))
  guard model.told.count == count + 1 else {
    return "-"
  }
  return model.told.removeLast()
}

/// Presses Tab until `name` has focus.
@MainActor
private func tabTo(_ name: String, _ graph: ViewGraph, _ model: Model) throws {
  for _ in 0..<30 where focused(graph, model) != name {
    pressTab(graph)
  }
  try #require(focused(graph, model) == name)
}

@MainActor
private func causes(_ graph: ViewGraph) -> [FocusChange.Cause] {
  graph.focusChangesThisStep.map(\.cause)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Split view focus` {
  @Test
  func `collapsing the focused pane gives focus to the next pane in sight`() throws {
    let model = Model([("a", ["a1"]), ("b", ["b1"]), ("c", ["c1", "c2"])])
    let graph = laidOut(model)
    try tabTo("b1", graph, model)

    step(graph) { model.collapse("b") }

    #expect(causes(graph) == [.paneCollapsed])
    #expect(focused(graph, model) == "c1")
  }

  @Test
  func `collapsing the last pane gives focus to the pane before it`() throws {
    let model = Model([("a", ["a1"]), ("b", ["b1", "b2"]), ("c", ["c1"])])
    let graph = laidOut(model)
    try tabTo("c1", graph, model)

    step(graph) { model.collapse("c") }

    #expect(focused(graph, model) == "b1")
  }

  @Test
  func `focus goes to the pane before when the next holds nothing that takes it`() throws
  {
    let model = Model([("a", ["a1"]), ("b", ["b1"]), ("c", [])])
    let graph = laidOut(model)
    try tabTo("b1", graph, model)

    step(graph) { model.collapse("b") }

    #expect(focused(graph, model) == "a1")
  }

  @Test
  func `a pane that opens with nothing focused gives focus back to the view it had`()
    throws
  {
    let model = Model([("a", []), ("b", ["b1", "b2"])])
    let graph = laidOut(model)
    try tabTo("b2", graph, model)

    step(graph) { model.collapse("b") }

    #expect(causes(graph) == [.paneCollapsed])
    #expect(focused(graph, model) == "-")

    step(graph) { model.open("b") }

    #expect(causes(graph) == [.paneReopened])
    #expect(focused(graph, model) == "b2")
  }

  @Test
  func `a pane that opens takes focus from no view that has it`() throws {
    let model = Model([("a", ["a1"]), ("b", ["b1"])])
    let graph = laidOut(model)
    try tabTo("b1", graph, model)
    step(graph) { model.collapse("b") }

    step(graph) { model.open("b") }

    #expect(causes(graph).isEmpty)
    #expect(focused(graph, model) == "a1")
  }

  @Test
  func `focus the program moves while a pane is closed stays where it put it`() throws {
    let model = Model([("a", []), ("b", ["b1"])])
    let graph = laidOut(model, hasMenu: true)
    try tabTo("b1", graph, model)
    step(graph) { model.collapse("b") }
    #expect(focused(graph, model) == "-")
    step(graph) { model.views["a"] = ["a1"] }
    #expect(focused(graph, model) == "-")

    step(graph) { model.focus = "a1" }
    #expect(focused(graph, model) == "a1")
    step(graph) { model.open("b") }

    #expect(focused(graph, model) == "a1")
  }

  @Test
  func `a view the program names as it collapses the focused pane takes focus`() throws {
    let model = Model([("a", ["a1", "a2"]), ("b", ["b1"]), ("c", ["c1"])])
    let graph = laidOut(model)
    try tabTo("b1", graph, model)

    step(graph) {
      model.collapse("b")
      model.focus = "a2"
    }

    #expect(focused(graph, model) == "a2")
  }

  @Test
  func `a view scrolled out of sight in a pane that opens takes focus back`() throws {
    let views = (1...20).map { "s\($0)" }
    let model = Model([("a", []), ("scrolled", views)])
    let graph = laidOut(model)
    try tabTo("s20", graph, model)
    step(graph) { model.collapse("scrolled") }

    // Fewer rows than before, so the view is below what the pane shows.
    step(graph) {
      graph.resize(to: TerminalSize(columns: 40, rows: 4))
      model.open("scrolled")
    }

    #expect(causes(graph) == [.paneReopened])
    #expect(focused(graph, model) == "s20")
  }

  @Test(arguments: [true, false])
  func `a view removed or disabled while its pane is closed is not given focus`(
    isRemoved: Bool
  ) throws {
    let model = Model([("a", []), ("b", ["b1", "b2"])])
    let graph = laidOut(model)
    try tabTo("b2", graph, model)
    step(graph) { model.collapse("b") }

    step(graph) {
      if isRemoved {
        model.views["b"] = ["b1"]
      } else {
        model.disabled = ["b2"]
      }
    }
    step(graph) { model.open("b") }

    #expect(causes(graph).isEmpty)
    #expect(focused(graph, model) == "-")
  }

  @Test
  func `two panes that collapse at once send focus past both, and keep it there`() throws
  {
    let model = Model([("a", ["a1"]), ("b", ["b1"]), ("c", ["c1"])])
    let graph = laidOut(model)
    try tabTo("a1", graph, model)

    step(graph) { model.collapse("a", "b") }

    #expect(focused(graph, model) == "c1")

    step(graph) { model.open("a", "b") }

    #expect(focused(graph, model) == "c1")
  }

  @Test
  func `focus stays on none while the one pane left holds nothing that takes it`() throws
  {
    let model = Model([("a", []), ("b", ["b1"])])
    let graph = laidOut(model, hasMenu: true)
    try tabTo("b1", graph, model)

    step(graph) { model.collapse("b") }

    #expect(focused(graph, model) == "-")
    step(graph) { model.views["a"] = [] }
    #expect(causes(graph).isEmpty)
    #expect(focused(graph, model) == "-")

    pressTab(graph)

    #expect(focused(graph, model) == "menu")
    step(graph) { model.open("b") }
    #expect(focused(graph, model) == "menu")
  }

  @Test
  func `a view takes focus again once the split that was left with none goes`() throws {
    let model = Model([("a", []), ("b", ["b1"])])
    let graph = laidOut(model, hasMenu: true)
    try tabTo("b1", graph, model)
    step(graph) { model.collapse("b") }
    #expect(focused(graph, model) == "-")

    step(graph) { model.hasSplit = false }

    #expect(focused(graph, model) == "menu")
  }

  @Test
  func `collapsing a pane without focus changes nothing`() throws {
    let model = Model([("a", ["a1"]), ("b", ["b1"]), ("c", ["c1"])])
    let graph = laidOut(model)
    try tabTo("a1", graph, model)

    step(graph) { model.collapse("b") }
    #expect(causes(graph).isEmpty)
    #expect(focused(graph, model) == "a1")

    step(graph) { model.open("b") }
    #expect(causes(graph).isEmpty)
    #expect(focused(graph, model) == "a1")
  }

  @Test
  func `the divider beside a pane that collapses goes as any removed view does`() throws {
    let model = Model([("a", ["a1"]), ("b", ["b1"])])
    let graph = laidOut(model)
    try tabTo("a1", graph, model)
    pressTab(graph)
    #expect(focused(graph, model) == "-")

    step(graph) { model.collapse("b") }

    #expect(causes(graph) == [.removed])
    #expect(focused(graph, model) == "a1")

    step(graph) { model.open("b") }
    #expect(focused(graph, model) == "a1")
  }

  @Test
  func `a split in a pane sends focus between its own panes`() throws {
    let model = Model(
      [("a", ["a1"]), ("inner", [])], inner: [("top", ["t1"]), ("end", ["e1"])])
    let graph = laidOut(model)
    try tabTo("e1", graph, model)

    step(graph) { model.collapse("end") }
    #expect(focused(graph, model) == "t1")
    step(graph) { model.open("end") }

    step(graph) { model.collapse("inner") }
    #expect(focused(graph, model) == "a1")
  }

  @Test
  func `a view under two collapsed panes comes back when both have opened`() throws {
    let model = Model(
      [("a", []), ("inner", [])], inner: [("top", []), ("end", ["e1", "e2"])])
    let graph = laidOut(model)
    try tabTo("e2", graph, model)

    step(graph) { model.collapse("inner", "end") }
    #expect(focused(graph, model) == "-")

    step(graph) { model.open("inner") }
    #expect(focused(graph, model) == "-")

    step(graph) { model.open("end") }
    #expect(focused(graph, model) == "e2")
  }

  @Test
  func `a pane collapsed under a dialog sends focus on when the dialog closes`() throws {
    let model = Model([("a", ["a1"]), ("b", ["b1"]), ("c", ["c1"])])
    let graph = laidOut(model)
    try tabTo("b1", graph, model)
    step(graph) { model.opensDialog = true }
    step(graph) { model.collapse("b") }
    #expect(focused(graph, model) == "dialog")

    step(graph) { model.opensDialog = false }

    #expect(causes(graph) == [.paneCollapsed])
    #expect(focused(graph, model) == "c1")
  }

  @Test
  func `a pane a closing dialog opens gives focus back when nothing had it`() throws {
    let model = Model([("a", []), ("b", ["b1", "b2"])])
    let graph = laidOut(model)
    try tabTo("b2", graph, model)
    step(graph) { model.collapse("b") }
    step(graph) { model.opensDialog = true }

    step(graph) {
      model.opensDialog = false
      model.open("b")
    }

    #expect(focused(graph, model) == "b2")
  }

  @Test
  func `a collapse passes over the divider of a nested split`() throws {
    let model = Model(
      [("a", ["a1"]), ("inner", [])], inner: [("top", []), ("end", ["e1"])])
    let graph = laidOut(model)
    try tabTo("a1", graph, model)

    step(graph) { model.collapse("a") }

    #expect(focused(graph, model) == "e1")
  }

  @Test
  func `a collapse beside a split with only a divider to take focus leaves it on none`()
    throws
  {
    let model = Model([("a", ["a1"]), ("inner", [])], inner: [("top", []), ("end", [])])
    let graph = laidOut(model)
    try tabTo("a1", graph, model)

    step(graph) { model.collapse("a") }

    #expect(graph.focusedIdentity == nil)

    step(graph) { model.open("a") }

    #expect(focused(graph, model) == "a1")
  }

  @Test(arguments: [LayerPolicy.exclusive, .shared])
  func `a collapse in a layer that leaves no pane view gives the layer's owner its keys`(
    policy: LayerPolicy
  ) throws {
    let model = Model([("a", []), ("b", ["b1"])])
    model.dialogHasSplit = true
    model.dialogPolicy = policy
    let graph = laidOut(model)
    step(graph) { model.opensDialog = true }
    try tabTo("b1", graph, model)

    step(graph) { model.collapse("b") }
    step(graph) { model.views["a"] = ["a1"] }
    _ = graph.dispatch(.key(Key(code: .character("x"))))

    #expect(model.told.last == "x")
    _ = graph.dispatch(.key(Key(code: .escape)))
    #expect(model.told.last == "close")
    #expect(focused(graph, model) == "-")

    step(graph) { model.open("b") }

    #expect(focused(graph, model) == "b1")
  }

  @Test
  func `panes swapped in one update each take back the view they had`() throws {
    let model = Model([("a", ["a1", "a2"]), ("b", ["b1", "b2"])])
    model.collapse("a")
    let graph = laidOut(model)
    try tabTo("b2", graph, model)

    step(graph) {
      model.open("a")
      model.collapse("b")
    }
    #expect(focused(graph, model) == "a1")
    pressTab(graph)

    step(graph) {
      model.open("b")
      model.collapse("a")
    }
    #expect(focused(graph, model) == "b2")

    step(graph) {
      model.open("a")
      model.collapse("b")
    }
    #expect(focused(graph, model) == "a2")
  }

  @Test
  func `a pane opened under a dialog gives focus back when the dialog closes`() throws {
    let model = Model([("a", []), ("b", ["b1", "b2"])])
    let graph = laidOut(model, hasMenu: true)
    try tabTo("b2", graph, model)
    step(graph) { model.collapse("b") }
    step(graph) { model.opensDialog = true }
    step(graph) { model.open("b") }
    #expect(focused(graph, model) == "dialog")

    step(graph) { model.opensDialog = false }

    #expect(focused(graph, model) == "b2")
  }

  @Test
  func `a dialog opened and closed after a collapse leaves focus on none`() throws {
    let model = Model([("a", []), ("b", ["b1", "b2"])])
    let graph = laidOut(model, hasMenu: true)
    try tabTo("b2", graph, model)
    step(graph) { model.collapse("b") }
    step(graph) { model.opensDialog = true }

    step(graph) { model.opensDialog = false }

    #expect(graph.focusedIdentity == nil)

    step(graph) { model.open("b") }

    #expect(focused(graph, model) == "b2")
  }

  @Test
  func `a dialog that outlives the collapsed pane gives focus to the default view`()
    throws
  {
    let model = Model([("a", []), ("b", ["b1"])])
    let graph = laidOut(model, hasMenu: true)
    try tabTo("b1", graph, model)
    step(graph) { model.collapse("b") }
    step(graph) { model.opensDialog = true }
    step(graph) { model.hasSplit = false }

    step(graph) { model.opensDialog = false }

    #expect(focused(graph, model) == "menu")
  }

  @Test
  func `a shared layer closed after a collapse under it leaves focus on none`() throws {
    let model = Model([("a", []), ("b", ["b1", "b2"])])
    model.dialogPolicy = .shared
    let graph = laidOut(model, hasMenu: true)
    try tabTo("menu", graph, model)
    step(graph) { model.opensDialog = true }
    try tabTo("b2", graph, model)
    step(graph) { model.collapse("b") }

    step(graph) { model.opensDialog = false }

    #expect(graph.focusedIdentity == nil)

    step(graph) { model.open("b") }

    #expect(focused(graph, model) == "b2")
  }

  @Test(arguments: [false, true])
  func `a screen pushed after a collapse focuses its first field when that appears`(
    hasDialog: Bool
  ) throws {
    let model = Model([("a", []), ("b", ["b1"])])
    model.hasStack = true
    let graph = laidOut(model)
    try tabTo("b1", graph, model)
    step(graph) { model.collapse("b") }
    step(graph) { model.opensDialog = hasDialog }
    step(graph) { model.path = ["next"] }
    step(graph) { model.opensDialog = false }

    step(graph) { model.views["screen"] = ["s1"] }

    #expect(focused(graph, model) == "s1")
  }
}
