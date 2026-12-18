import CustomDump
import Foundation
import InlineSnapshotTesting
import SnapshotTesting
import SnapshotTestingCustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness

// MARK: Fixtures

/// A list's own state: the row its cursor is on and the title it shows.
private struct Cursor: Equatable, Sendable {
  var row = 0
  var title = "files"
}

/// A list that owns its cursor: it takes focus, declares Up where the cursor can move up
/// and Down where it can move down, and names its state for tools.
private struct CursorList: StatefulView {
  let rows: [String]
  var viewState = Cursor()

  var viewDescription: ViewDescription {
    ViewDescription(role: "cursorList", label: "files")
  }

  var isFocusable: Bool {
    true
  }

  var declaredKeys: [KeyDeclaration] {
    var keys: [KeyDeclaration] = []
    if viewState.row > 0 {
      keys.append(
        KeyDeclaration(KeyPattern(.up), label: "up", event: DescribedEvent(name: "up")))
    }
    if viewState.row < rows.count - 1 {
      keys.append(
        KeyDeclaration(
          KeyPattern(.down), label: "down", event: DescribedEvent(name: "down")))
    }
    return keys
  }

  var stateDescription: [String: DescriptionValue] {
    ["cursor": .integer(viewState.row), "title": .string(viewState.title)]
  }

  var body: some View {
    Text(
      rows.enumerated().map { ($0.offset == viewState.row ? ">" : " ") + $0.element }
        .joined(separator: "\n"))
  }

  func receive(_ event: DescribedEvent, state: inout Cursor) -> EventDisposition {
    switch event.name {
    case "up": state.row = max(0, state.row - 1)
    case "down": state.row = min(rows.count - 1, state.row + 1)
    default: return .ignored
    }
    return .handled
  }
}

/// A view that takes no focus and is reached by the key it declares.
private struct SaveButton: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "button", label: "Save")
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.character("s")), label: "save", event: DescribedEvent(name: "save"))
    ]
  }

  var body: some View {
    Text("Save (s)")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    event.name == "save" ? .handled : .ignored
  }
}

/// A view that takes no focus and declares Tab, which the graph answers itself while any
/// view takes focus.
private struct TabHint: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "hint", label: "Next")
  }

  var declaredKeys: [KeyDeclaration] {
    [KeyDeclaration(KeyPattern(.tab), label: "next", event: DescribedEvent(name: "next"))]
  }

  var body: some View {
    Text("Tab: next")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

private final class ListApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      CursorList(rows: ["alpha", "beta", "gamma"])
      SaveButton()
      Text("status")
    }
  }

  func apply(_ event: InputEvent) {}
}

private final class DeadKeyApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      CursorList(rows: ["alpha", "beta"])
      TabHint()
    }
  }

  func apply(_ event: InputEvent) {}
}

private final class PlainApp: Application {
  var body: some View {
    Text("no state")
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func registry() -> ApplicationRegistry {
  var registry = ApplicationRegistry()
  registry.register("list", viewports: [.desktop]) { ListApp() }
  registry.register("dead", viewports: [.desktop]) { DeadKeyApp() }
  registry.register("plain", viewports: [.desktop]) { PlainApp() }
  return registry
}

private func parse(_ source: String) throws -> Scenario {
  try ScenarioParser.parse(source, file: "t.scn", knownApps: ["dead", "list", "plain"])
}

@MainActor
private func play(_ source: String) async throws -> ScenarioReport {
  await ScenarioPlayer.run(try parse(source), name: "t.scn", registry: registry())
}

private func failures(_ report: ScenarioReport) -> String {
  report.failures.map { "\($0.line) \($0.verb): \($0.message)" }.joined(separator: "\n")
}

private let listPath = "root/index(0)/index(0)"

/// The projection and trace of `app` after `events`.
@MainActor
private func observe(_ app: String, _ events: [InputEvent] = []) async throws
  -> (projection: Projection, records: [TraceRecord])
{
  final class Box {
    var projection: Projection?
    var records: [TraceRecord] = []
  }
  let box = Box()
  try await registry().withHeadlessHost(
    app, at: .custom(TerminalSize(columns: 30, rows: 8))
  ) { host in
    for event in events {
      try await host.send(event)
    }
    box.projection = host.projection
    box.records = host.records
  }
  return (try #require(box.projection), box.records)
}

private func key(_ code: KeyCode) -> InputEvent {
  .key(Key(code: code))
}

// MARK: Kind state in the projection

@MainActor
struct KindStateProjectionTests {
  @Test
  func `a stateful view's state is on its node as text and every other node has none`()
    async throws
  {
    let projection = try await observe("list").projection

    let withState = projection.nodes.filter { $0.state != nil }
    expectNoDifference(withState.map(\.path), [listPath])
    expectNoDifference(withState.first?.state, ["cursor": "0", "title": "\"files\""])
  }

  @Test
  func `the state follows the view as keys change it`() async throws {
    let moved = try await observe(
      "list", [key(.tab), key(.down), key(.down), key(.up)]
    ).projection

    expectNoDifference(moved.node(at: listPath)?.state?["cursor"], "1")
  }

  @Test
  func `a node whose view holds no state leaves state out of the JSON`() async throws {
    let projection = try await observe("plain").projection

    #expect(projection.nodes.allSatisfy { $0.state == nil })
    #expect(!JSONText.string(for: projection).contains("\"state\""))
    #expect(try await observe("list").projection.version == 3)
  }

  @Test
  func `tree prints each node's state after its focus flags`() async throws {
    let report = try await play(
      """
      app list
      size 30x8
      focus role=cursorList
      key ArrowDown
      tree
      """)

    expectNoDifference(failures(report), "")
    let lines = try #require(report.observations.first { $0.verb == "tree" }?.lines)
    let line = try #require(lines.first { $0.contains("state=") })
    #expect(line.hasSuffix(" focusable focused state={cursor=1, title=\"files\"}"))
    #expect(lines.filter { $0.contains("state=") }.count == 1)
  }
}

// MARK: expect state

@MainActor
struct ExpectStateTests {
  @Test
  func `expect state takes a locator, a key, and a value as the projection writes it`()
    throws
  {
    func statement(_ line: String) throws -> Statement {
      try #require(try parse("app list\n" + line).lines.first?.statement)
    }

    expectNoDifference(
      try [
        statement("expect state role=cursorList cursor 2"),
        statement("expect state role=cursorList title '\"files\"'"),
        statement("expect state label=files nth=0 cursor 0"),
      ],
      [
        .expectState(Locator(role: "cursorList"), key: "cursor", value: "2"),
        .expectState(Locator(role: "cursorList"), key: "title", value: "\"files\""),
        .expectState(Locator(label: "files", nth: 0), key: "cursor", value: "0"),
      ]
    )
    let usage = #expect(throws: ScenarioParseError.self) {
      try parse("app list\nexpect state cursor 2")
    }
    #expect(usage?.message.hasPrefix("usage: expect state SEL KEY VALUE") == true)
  }

  @Test
  func `expect state passes while the state is what the scenario says`() async throws {
    let report = try await play(
      """
      app list
      size 30x8
      expect state role=cursorList cursor 0
      expect state role=cursorList title '"files"'
      focus role=cursorList
      key ArrowDown
      expect state role=cursorList cursor 1
      key ArrowDown
      key ArrowDown
      expect state role=cursorList cursor 2
      key ArrowUp
      expect state id=\(listPath) cursor 1
      """)

    expectNoDifference(failures(report), "")
  }

  @Test
  func `expect state fails with the state the view holds`() async throws {
    let report = try await play(
      """
      app list
      size 30x8
      focus role=cursorList
      key ArrowDown
      expect state role=cursorList cursor 0
      expect state role=cursorList marked 1
      expect state role=cursorList title files
      """)

    assertInlineSnapshot(of: failures(report), as: .lines) {
      """
      5 expect state: state `cursor` of `root/index(0)/index(0)` is 1
      6 expect state: `root/index(0)/index(0)` holds no state `marked`
      7 expect state: state `title` of `root/index(0)/index(0)` is "files"
      """
    }
    expectNoDifference(
      report.failures.map { [$0.expected ?? "", $0.actual ?? ""] },
      [
        ["cursor=0", "1"],
        ["marked=1", "{cursor=1, title=\"files\"}"],
        ["title=files", "\"files\""],
      ])
  }

  @Test
  func `expect state on a node that holds no state or no node says which`() async throws {
    let report = try await play(
      """
      app list
      expect state role=button cursor 0
      expect state role=text cursor 0
      expect state label=nobody cursor 0
      """)

    assertInlineSnapshot(of: failures(report), as: .lines) {
      """
      2 expect state: `root/index(0)/index(1)` (SaveButton) holds no state: its view names none
      3 expect state: locator `role=text` matches 3 nodes and none holds state
      4 expect state: locator `label="nobody"` matches no node
      """
    }
  }
}

// MARK: State changes in the trace

@MainActor
struct StateTraceTests {
  @Test
  func `a step records the state it changed and a step that changed none records none`()
    async throws
  {
    let records = try await observe(
      "list", [key(.tab), key(.down), key(.down), key(.tab)]
    ).records

    expectNoDifference(
      records.map { $0.state?.map { "\($0.key) \($0.from ?? "-")>\($0.to ?? "-")" } },
      [nil, nil, ["cursor 0>1"], ["cursor 1>2"], nil])
    #expect(records.allSatisfy { $0.version == TraceRecord.currentVersion })
    #expect(TraceRecord.currentVersion == 5)
    expectNoDifference(records[2].state?.map(\.node), [listPath])
  }

  @Test
  func `a replay holds the state changes of each step to the recording`() async throws {
    let records = try await observe("list", [key(.tab), key(.down)]).records
    var drifted = records
    drifted[2].state = [
      TraceRecord.StateChange(node: listPath, key: "cursor", from: "0", to: "2")
    ]

    let faithful = await Replayer.replay(
      text: TraceFile.text(of: records), file: "run.trace.jsonl", app: "list",
      registry: registry())
    let wrong = await Replayer.replay(
      text: TraceFile.text(of: drifted), file: "run.trace.jsonl", app: "list",
      registry: registry())

    expectNoDifference(faithful.failures.map(\.message), [])
    expectNoDifference(
      wrong.failures.map(\.message),
      ["the state changes of the step differ from the recording"])
  }

  @Test
  func `a version 4 recording promises no state, so a replay does not compare it`()
    async throws
  {
    var records = try await observe("list", [key(.tab), key(.down)]).records
    for index in records.indices {
      records[index].version = 4
      records[index].state = nil
    }

    let report = await Replayer.replay(
      text: TraceFile.text(of: records), file: "run.trace.jsonl", app: "list",
      registry: registry())

    expectNoDifference(report.failures.map(\.message), [])
  }
}

// MARK: The legend and legend-keys-handled

@MainActor
struct LegendKeysHandledTests {
  @Test
  func `the projection lists the keys the legend lists and where routing offers each`()
    async throws
  {
    let unfocused = try await observe("list").projection
    let focused = try await observe("list", [key(.tab)]).projection

    // Nothing holds focus, so the focusable list's keys are not listed; the button's are.
    expectNoDifference(unfocused.legend.map(\.key), ["s"])
    assertInlineSnapshot(of: focused.legend, as: .customDump) {
      """
      [
        [0]: Projection.LegendKey(
          key: "ArrowDown",
          label: "down",
          node: "root/index(0)/index(0)",
          drawn: false,
          handler: "root/index(0)/index(0)",
          stage: "focused"
        ),
        [1]: Projection.LegendKey(
          key: "s",
          label: "save",
          node: "root/index(0)/index(1)",
          drawn: false,
          handler: "root/index(0)/index(1)",
          stage: "declared"
        )
      ]
      """
    }
  }

  @Test
  func `a legend whose keys all reach a view passes, at every step of a scenario`()
    async throws
  {
    let report = try await play(
      """
      app list
      size 30x8
      check legend-keys-handled
      focus role=cursorList
      check legend-keys-handled
      key ArrowDown
      check legend-keys-handled
      key ArrowDown
      check
      """)

    expectNoDifference(failures(report), "")
  }

  @Test
  func `a declared Tab that the graph takes for focus is not handled and names the key`()
    async throws
  {
    let report = try await play(
      """
      app dead
      size 30x8
      check legend-keys-handled
      check
      """)

    assertInlineSnapshot(of: failures(report), as: .lines) {
      """
      3 check: legend-keys-handled at root/index(0)/index(1): the legend lists Tab (next) and it is not handled: the graph answers it by moving focus, so no view is offered it
      4 check: legend-keys-handled at root/index(0)/index(1): the legend lists Tab (next) and it is not handled: the graph answers it by moving focus, so no view is offered it
      """
    }
    #expect(report.failures.allSatisfy { $0.rule == "legend-keys-handled" })
  }

  @Test
  func `Tab is handled by the declaring view when nothing takes focus`() async throws {
    // The same hint with no focusable view in the graph: routing offers Tab to the hint.
    final class HintApp: Application {
      var body: some View {
        TabHint()
      }

      func apply(_ event: InputEvent) {}
    }
    var registry = ApplicationRegistry()
    registry.register("hint", viewports: [.desktop]) { HintApp() }

    let report = await ScenarioPlayer.run(
      try ScenarioParser.parse(
        "app hint\ncheck legend-keys-handled", file: "t.scn", knownApps: ["hint"]),
      name: "t.scn", registry: registry)

    expectNoDifference(failures(report), "")
  }

  // MARK: Crafted projections

  private func node(_ path: String) -> Projection.Node {
    let frame = Projection.Box(column: 0, row: 0, columns: 4, rows: 1)
    return Projection.Node(
      path: path, parent: nil, children: [], depth: 0, paintOrder: 0, type: "Text",
      module: "TesseraLayout", layout: nil, isList: false, proposal: nil, measured: nil,
      frame: frame, clip: frame, needsLayout: false, needsRender: false,
      environmentOverrides: [], handlerKinds: [], requirements: [], text: nil,
      role: "text")
  }

  private func projection(legend: [Projection.LegendKey]) -> Projection {
    Projection(
      pass: 1, nodes: [node("root")],
      requirements: Projection.Requirements(effective: nil, requested: []),
      screen: Projection.Screen(
        columns: 10, cursor: Projection.Screen.Cursor(column: 0, row: 0), rows: [],
        styles: []),
      statistics: Projection.Statistics(
        bodyEvaluations: 0, equatableSkips: 0, focusChanges: 0, invalidationReasons: [],
        leafUpdates: 0, measurements: 0, nodesCreated: 0, nodesDestroyed: 0,
        nodesUpdated: 0, placements: 0, renderedNodes: 0, terminalRequirementChanges: 0),
      legend: legend)
  }

  @Test
  func `a legend entry whose declaring view is gone or that no view is offered fails`() {
    let found = Checker.run(
      [.legendKeysHandled],
      on: projection(legend: [
        Projection.LegendKey(
          key: "x", label: "cut", node: "root", drawn: false, handler: "root",
          stage: "declared"),
        Projection.LegendKey(
          key: "Ctrl+s", label: "save", node: "root/gone", drawn: false, handler: nil,
          stage: nil),
        Projection.LegendKey(
          key: "q", label: "quit", node: "root", drawn: false, handler: nil, stage: nil),
      ]))

    assertInlineSnapshot(of: found, as: .customDump) {
      """
      [
        [0]: Violation(
          rule: "legend-keys-handled",
          severity: "error",
          node: "root/gone",
          detail: "the legend lists Ctrl+s (save) and it is not handled: the view that declares it is not in the tree"
        ),
        [1]: Violation(
          rule: "legend-keys-handled",
          severity: "error",
          node: "root",
          detail: "the legend lists q (quit) and it is not handled: routing offers it to no view"
        )
      ]
      """
    }
  }

  @Test
  func `legend-keys-handled is an error that bare check runs last`() {
    #expect(CheckRule.legendKeysHandled.severity == .error)
    #expect(CheckRule.allCases.last == .legendKeysHandled)
  }
}
