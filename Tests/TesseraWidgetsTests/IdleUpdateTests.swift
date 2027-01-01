import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTestSupport
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private final class WorkspaceModel {
  var offset = TerminalPosition(column: 0, row: 0)
  var panes = [
    SplitViewPane(id: "list", sizing: .init(ideal: 4)),
    SplitViewPane(id: "detail", sizing: .init(ideal: 5)),
  ]
  var scrollAxes = Axis.Set.vertical
  var splitAxis = Axis.horizontal
}

/// A workspace screen: a split view whose first pane scrolls, both driven by bindings.
private struct WorkspaceScreen: View {
  let model: WorkspaceModel

  var body: some View {
    SplitView(
      axis: Binding(get: { model.splitAxis }, set: { model.splitAxis = $0 }),
      panes: Binding(get: { model.panes }, set: { model.panes = $0 })
    ) {
      ScrollView(
        model.scrollAxes,
        offset: Binding(get: { model.offset }, set: { model.offset = $0 })
      ) {
        VStack {
          Text("one")
          Text("two")
          Text("three")
          Text("four")
        }
      }
      Text("detail")
    }
  }
}

/// A change to one value the split view or the scroll view lays out from.
private enum WorkspaceChange: CaseIterable, CustomTestStringConvertible {
  case paneCollapsed
  case paneIdeal
  case scrollAxes
  case scrollOffset
  case splitAxis

  var testDescription: String {
    "\(self)"
  }

  func apply(to model: WorkspaceModel) {
    switch self {
    case .paneCollapsed: model.panes[1].isCollapsed = true
    case .paneIdeal: model.panes[0].sizing = .init(ideal: 3)
    case .scrollAxes: model.scrollAxes = .all
    case .scrollOffset: model.offset = TerminalPosition(column: 0, row: 1)
    case .splitAxis: model.splitAxis = .vertical
    }
  }
}

private func laidOutWorkspace(_ model: WorkspaceModel) -> ViewGraph {
  drawn(TerminalSize(columns: 10, rows: 2)) { WorkspaceScreen(model: model) }
}

private func drawn(_ size: TerminalSize, root: @escaping () -> some View) -> ViewGraph {
  let graph = ViewGraph(root: root, size: size)
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return graph
}

@Test
func `an idle update of a split view holding a scroll view draws nothing`() {
  let graph = laidOutWorkspace(WorkspaceModel())

  graph.update()

  #expect(graph.statistics.invalidationReasons.values == [.updateRequested])
  #expect(!graph.needsLayout)
  #expect(!graph.needsRender)
}

@Test
func `an idle update of Markdown and a checklist draws nothing`() {
  let graph = drawn(TerminalSize(columns: 30, rows: 12)) {
    VStack {
      MarkdownView("Some *prose*.\n\n- a list\n\n  ```\n  code\n  ```")
      ChecklistControl(phases: [
        ChecklistControlPhase("a", items: [ChecklistControlStep("b", id: "b")])
      ])
    }
  }

  graph.update()

  #expect(graph.statistics.invalidationReasons.values == [.updateRequested])
  #expect(!graph.needsLayout)
  #expect(!graph.needsRender)
}

@Test(arguments: WorkspaceChange.allCases)
private func `a split view or scroll view whose layout value changes is laid out again`(
  change: WorkspaceChange
) {
  let model = WorkspaceModel()
  let graph = laidOutWorkspace(model)

  change.apply(to: model)
  graph.update()

  #expect(graph.statistics.invalidationReasons.values.contains(.layoutViewChanged))
  #expect(graph.needsLayout)
}

private final class FollowModel {
  var offset = TerminalPosition(column: 0, row: 0)
  var follow = TerminalPosition(column: 0, row: 0)
}

/// A body that builds its scroll view, then moves the offset, as one that follows a
/// selection would.
private struct FollowScreen: View {
  let model: FollowModel

  var body: some View {
    let scroll = ScrollView(
      .vertical,
      offset: Binding(get: { model.offset }, set: { model.offset = $0 })
    ) {
      VStack {
        Text("1")
        Text("2")
        Text("3")
        Text("4")
      }
    }
    model.offset = model.follow
    return scroll
  }
}

private func frames(_ graph: ViewGraph) -> [String] {
  graph.diagnostics.nodes.map { "\($0.identity) \($0.frame) \($0.clip)" }
}

@Test
func `a scroll view lays out the offset it was built with, as a fresh graph does`() {
  let size = TerminalSize(columns: 4, rows: 2)
  let model = FollowModel()
  let graph = ViewGraph(root: { FollowScreen(model: model) }, size: size)
  graph.layoutIfNeeded()

  model.follow = TerminalPosition(column: 0, row: 2)
  graph.update()
  graph.layoutIfNeeded()

  let freshModel = FollowModel()
  freshModel.follow = TerminalPosition(column: 0, row: 2)
  let fresh = ViewGraph(root: { FollowScreen(model: freshModel) }, size: size)
  fresh.layoutIfNeeded()

  #expect(frames(graph) == frames(fresh))
}
