import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The kind of view with rows a test gives focus to.
enum ChoosingSubject: Sendable {
  case list
  case table
  case tree
}

/// A view with rows the program chooses from, between two one-row lists that take focus
/// before and after it, with a confirm under them while `asks` is set. The program records
/// every row the view sends it and chooses that row.
@MainActor
private final class ChoosingApp: @MainActor Application {
  let subject: ChoosingSubject
  var rows: [String]
  var disabled: Set<String>
  var selection: String?
  var sent: [String] = []
  var asks = false
  /// Whether the view between the two lists has focus by default.
  var prefersFocus = false
  /// Whether the list before the view is gone.
  var hidesLead = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if !hidesLead {
        List(selection: "lead") { Item("lead").id("lead") }.onSelect { _ in }
      }
      subjectView.prefersDefaultFocus(prefersFocus)
      List(selection: "trail") { Item("trail").id("trail") }.onSelect { _ in }
      if asks {
        Confirm("Remove the chosen row?", action: "Remove")
          .onConfirm { [self] in
            rows.removeAll { $0 == selection }
            asks = false
          }
          .onCancel { [self] in asks = false }
      }
    }
  }

  @ViewBuilder private var subjectView: some View {
    switch subject {
    case .list:
      List(selection: selection) {
        ForEach(rows, id: \.self) { id in
          Item("row \(id)").disabled(self.disabled.contains(id)).id(id)
        }
      }
      .onSelect { [self] id in choose(id) }
    case .table:
      TableControl(
        columns: [TableControlColumn("name", head: "Name", grow: 1)],
        rows: rows.map { id in
          TableControlRow(id, cells: ["name": "row \(id)"]).disabled(
            self.disabled.contains(id))
        }
      )
      .selectable()
      .selected(selection)
      .onSelect { [self] id in choose(id) }
    case .tree:
      TreeControl(rows.map { id in TreeNode("row \(id)", id: id) })
        .cursor(selection)
        .onCursor { [self] id in choose(id) }
    }
  }

  init(
    _ subject: ChoosingSubject, rows: [String] = ["a", "b", "c", "d"],
    disabled: Set<String> = [],
    selection: String? = nil
  ) {
    self.subject = subject
    self.rows = rows
    self.disabled = disabled
    self.selection = selection
  }

  private func choose(_ id: String) {
    sent.append(id)
    selection = id
  }

  func apply(_ event: InputEvent) {}
}

/// A list after a one-row list that the program swaps for a table at the same place, the
/// two written behind `AnyView` so they share one identity. The program records each row
/// the view sends it, and the table's choice stands.
@MainActor
private final class SwappingApp: @MainActor Application {
  var asTable = false
  var selection: String?
  var sent: [String] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      List(selection: "lead") { Item("lead").id("lead") }.onSelect { _ in }
      subject
    }
  }

  private var subject: AnyView {
    if asTable {
      AnyView(
        TableControl(
          columns: [TableControlColumn("name", head: "Name", grow: 1)],
          rows: ["a", "b"].map { TableControlRow($0, cells: ["name": "row \($0)"]) }
        )
        .selectable()
        .selected(selection)
        .onSelect { [self] id in
          sent.append("table \(id)")
          selection = id
        })
    } else {
      AnyView(
        List(selection: selection) {
          ForEach(["a", "b"], id: \.self) { Item("row \($0)").id($0) }
        }
        .onSelect { [self] id in sent.append("list \(id)") })
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func makeGraph(for app: ChoosingApp) -> ViewGraph {
  let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 14))
  graph.layoutIfNeeded()
  return graph
}

/// Sends each of `events` to `app` as a step, and lays the graph out after it, as a host
/// does before it draws.
@MainActor
private func send(_ events: [InputEvent], to app: ChoosingApp, in graph: ViewGraph) {
  for event in events {
    Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    graph.layoutIfNeeded()
  }
}

private let tab = InputEvent.key(Key(code: .tab))
private let shiftTab = InputEvent.key(Key(code: .tab, modifiers: .shift))

/// The line row `index` of the view between the two one-row lists is drawn on: under the
/// first list, and under the header and its rule in a table.
private func line(ofRow index: Int, in subject: ChoosingSubject) -> Int {
  1 + (subject == .table ? 2 : 0) + index
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `A view that gains focus with no row chosen` {
  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `chooses its first row when Tab brings focus, once`(
    subject: ChoosingSubject
  ) {
    let app = ChoosingApp(subject)
    let graph = makeGraph(for: app)

    send([tab], to: app, in: graph)

    #expect(app.sent == ["a"])
  }

  @Test(arguments: [ChoosingSubject.list, .table])
  func `passes over a first row that cannot be chosen`(subject: ChoosingSubject) {
    let app = ChoosingApp(subject, disabled: ["a"])
    let graph = makeGraph(for: app)

    send([tab], to: app, in: graph)

    #expect(app.sent == ["b"])
  }

  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `then moves Down to the second row`(subject: ChoosingSubject) {
    let app = ChoosingApp(subject)
    let graph = makeGraph(for: app)

    send([tab, .key(Key(code: .down))], to: app, in: graph)

    #expect(app.sent == ["a", "b"])
  }

  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `chooses its first row when Shift-Tab brings focus`(subject: ChoosingSubject) {
    let app = ChoosingApp(subject)
    let graph = makeGraph(for: app)

    send([shiftTab, shiftTab], to: app, in: graph)

    #expect(app.sent == ["a"])
  }

  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `chooses its first row when it has focus by default`(subject: ChoosingSubject) {
    let app = ChoosingApp(subject)
    app.prefersFocus = true

    let graph = makeGraph(for: app)

    #expect(graph.focusedIdentity == graph.focusOrder[1])
    #expect(app.sent == ["a"])
  }

  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `chooses its first row when focus returns to it from a view that left`(
    subject: ChoosingSubject
  ) {
    let app = ChoosingApp(subject)
    let graph = makeGraph(for: app)

    // The focused list leaves, and focus goes to the view that has it by default.
    app.hidesLead = true
    app.prefersFocus = true
    graph.update()
    graph.layoutIfNeeded()

    #expect(graph.focusedIdentity == graph.focusOrder[0])
    #expect(app.sent == ["a"])
  }

  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `chooses its first row when the program gives it focus`(
    subject: ChoosingSubject
  ) {
    let app = ChoosingApp(subject)
    let graph = makeGraph(for: app)

    graph.focus(graph.focusOrder[1])
    graph.update()
    graph.layoutIfNeeded()

    #expect(app.sent == ["a"])
  }

  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `sends nothing when a row is chosen`(subject: ChoosingSubject) {
    let app = ChoosingApp(subject, selection: "c")
    let graph = makeGraph(for: app)

    send([tab, shiftTab, tab], to: app, in: graph)

    #expect(app.sent.isEmpty)
  }

  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `chooses its first row when the chosen row is not among its rows`(
    subject: ChoosingSubject
  ) {
    let app = ChoosingApp(subject, selection: "gone")
    let graph = makeGraph(for: app)

    send([tab], to: app, in: graph)

    #expect(app.sent == ["a"])
  }

  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `sends only the row a press chooses when the press brings focus`(
    subject: ChoosingSubject
  ) {
    let app = ChoosingApp(subject)
    let graph = makeGraph(for: app)

    send(
      [
        .mouse(
          MouseEvent(
            kind: .press(.left),
            position: TerminalPosition(column: 6, row: line(ofRow: 2, in: subject))))
      ], to: app, in: graph)

    #expect(app.sent == ["c"])
    #expect(graph.focusedIdentity == graph.focusOrder[1])
  }

  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `sends nothing with no rows`(subject: ChoosingSubject) {
    let app = ChoosingApp(subject, rows: [])
    let graph = makeGraph(for: app)

    send([tab, shiftTab, tab], to: app, in: graph)

    #expect(app.sent.isEmpty)
  }

  @Test(arguments: [ChoosingSubject.list, .table])
  func `sends nothing when no row can be chosen`(subject: ChoosingSubject) {
    let app = ChoosingApp(subject, disabled: ["a", "b", "c", "d"])
    let graph = makeGraph(for: app)

    send([tab], to: app, in: graph)

    #expect(app.sent.isEmpty)
  }

  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `chooses one row when a confirm that removed the chosen row closes`(
    subject: ChoosingSubject
  ) {
    let app = ChoosingApp(subject, selection: "c")
    let graph = makeGraph(for: app)
    send([tab], to: app, in: graph)
    app.asks = true
    graph.update()
    graph.layoutIfNeeded()

    send([.key(Key(code: .character("y")))], to: app, in: graph)

    #expect(app.rows == ["a", "b", "d"])
    // A list and a table know the row after the one that left.
    #expect(app.sent == [subject == .tree ? "a" : "d"])
  }

  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `sends nothing when a confirm closes over a chosen row`(
    subject: ChoosingSubject
  ) {
    let app = ChoosingApp(subject, selection: "c")
    let graph = makeGraph(for: app)
    send([tab], to: app, in: graph)
    app.asks = true
    graph.update()
    graph.layoutIfNeeded()

    send([.key(Key(code: .escape))], to: app, in: graph)

    #expect(app.sent.isEmpty)
  }

  @Test(arguments: [ChoosingSubject.list, .table, .tree])
  func `sends nothing when focus leaves`(subject: ChoosingSubject) {
    let app = ChoosingApp(subject)
    let graph = makeGraph(for: app)
    send([tab], to: app, in: graph)
    app.selection = nil
    graph.update()
    graph.layoutIfNeeded()

    send([tab], to: app, in: graph)

    #expect(app.sent == ["a"])
  }

  @Test
  func `chooses the first row of the view that replaces it in the frame focus arrives`() {
    let app = SwappingApp()
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 40, rows: 14))
    graph.layoutIfNeeded()
    let target = graph.focusOrder[1]

    graph.focus(target)
    app.asTable = true
    graph.update()
    graph.layoutIfNeeded()

    #expect(graph.focusedIdentity == target)
    #expect(app.sent == ["table a"])
  }
}
