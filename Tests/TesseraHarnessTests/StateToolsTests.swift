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

/// What a tag box holds: a list of tags and a note of several words.
private struct Tags: Equatable, Sendable {
  var tags = ["a", "b"]
  var note = "two words"
}

/// A view that owns a list and a string with spaces, found by a label with spaces.
private struct TagBox: StatefulView {
  var viewState = Tags()

  var viewDescription: ViewDescription {
    ViewDescription(role: "tagBox", label: "Tag box")
  }

  var stateDescription: [String: DescriptionValue] {
    [
      "tags": .list(viewState.tags.map { DescriptionValue.string($0) }),
      "note": .string(viewState.note),
    ]
  }

  var body: some View {
    Text(viewState.tags.joined(separator: " "))
  }

  func receive(_ event: DescribedEvent, state: inout Tags) -> EventDisposition {
    .ignored
  }
}

private final class TagsApp: Application {
  var body: some View {
    TagBox()
  }

  func apply(_ event: InputEvent) {}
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

/// A focusable view that declares `c` for picking.
private struct PickerC: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "picker", label: "Pick")
  }

  var isFocusable: Bool {
    true
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.character("c")), label: "pick", event: DescribedEvent(name: "pick"))
    ]
  }

  var body: some View {
    Text("pick")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A view that takes no focus and declares `c` for copying, and `q` for quitting.
private struct CopyHint: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "hint", label: "Copy")
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.character("c")), label: "copy", event: DescribedEvent(name: "copy")),
      KeyDeclaration(
        KeyPattern(.character("q")), label: "quit", event: DescribedEvent(name: "quit")),
    ]
  }

  var body: some View {
    Text("c: copy  q: quit")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A focusable view that takes every typed character and declares none of them.
private struct TypingField: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "field", label: "Name")
  }

  var isFocusable: Bool {
    true
  }

  var body: some View {
    Text("name")
  }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard case .key(let key) = input, case .character = key.code else {
      return nil
    }
    return DescribedEvent(name: "type")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A view that takes no focus, declares `m` to choose, and captures every key while it is
/// open.
private struct OpenMenu: DescribedView {
  var isOpen = true

  var viewDescription: ViewDescription {
    ViewDescription(role: "menu", label: "Menu")
  }

  var capturesInput: Bool {
    isOpen
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.character("m")), label: "choose",
        event: DescribedEvent(name: "choose"))
    ]
  }

  var body: some View {
    Text("menu")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

private final class MenuApp: Application {
  let isOpen: Bool

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      PickerC()
      CopyHint()
      OpenMenu(isOpen: isOpen)
    }
  }

  init(isOpen: Bool) {
    self.isOpen = isOpen
  }

  func apply(_ event: InputEvent) {}
}

private final class ShadowApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      CursorList(rows: ["alpha", "beta"])
      PickerC()
      CopyHint()
    }
  }

  func apply(_ event: InputEvent) {}
}

private final class TypingApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      TypingField()
      CopyHint()
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func registry() -> ApplicationRegistry {
  var registry = ApplicationRegistry()
  registry.register("list", viewports: [.desktop]) { ListApp() }
  registry.register("dead", viewports: [.desktop]) { DeadKeyApp() }
  registry.register("plain", viewports: [.desktop]) { PlainApp() }
  registry.register("tags", viewports: [.desktop]) { TagsApp() }
  registry.register("shadow", viewports: [.desktop]) { ShadowApp() }
  registry.register("menu", viewports: [.desktop]) { MenuApp(isOpen: true) }
  registry.register("closed-menu", viewports: [.desktop]) { MenuApp(isOpen: false) }
  registry.register("typing", viewports: [.desktop]) { TypingApp() }
  return registry
}

private func parse(_ source: String) throws -> Scenario {
  try ScenarioParser.parse(
    source, file: "t.scn",
    knownApps: [
      "closed-menu", "dead", "list", "menu", "plain", "shadow", "tags", "typing",
    ])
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
    #expect(try await observe("list").projection.version == 6)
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
        statement("expect state role=cursorList title \"files\""),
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
    #expect(usage?.message.contains("expect state needs a locator") == true)
    let noValue = #expect(throws: ScenarioParseError.self) {
      try parse("app list\nexpect state role=cursorList cursor")
    }
    #expect(noValue?.message.contains("needs a value after `cursor`") == true)
  }

  @Test
  func `the value is the rest of the line as written: a list, spaces, quotes, a hash`()
    throws
  {
    func statement(_ line: String) throws -> Statement {
      try #require(try parse("app tags\n" + line).lines.first?.statement)
    }

    expectNoDifference(
      try [
        statement("expect state role=tagBox tags [\"a\", \"b\"]"),
        statement("expect state role=tagBox note \"two words\"  "),
        statement("expect state label=\"Tag box\" note \"a # b\""),
        statement("expect state label=\"Tag box\" nth=0 note   spaced   out"),
      ],
      [
        .expectState(Locator(role: "tagBox"), key: "tags", value: "[\"a\", \"b\"]"),
        .expectState(Locator(role: "tagBox"), key: "note", value: "\"two words\""),
        .expectState(Locator(label: "Tag box"), key: "note", value: "\"a # b\""),
        .expectState(
          Locator(label: "Tag box", nth: 0), key: "note", value: "spaced   out"),
      ]
    )
  }

  @Test
  func `a comment ends the value, and a hash inside quotes or a list does not`() throws {
    func value(_ line: String) throws -> String? {
      let statement = try parse("app tags\n" + line).lines.first?.statement
      guard case .expectState(_, _, let value)? = statement else {
        return nil
      }
      return value
    }

    expectNoDifference(
      try [
        value("expect state role=tagBox note \"two words\"  # why"),
        value("expect state role=tagBox note two words # why"),
        value("expect state role=tagBox note \"a # b\" # why"),
        value("expect state role=tagBox tags [\"#a\", #b] # why"),
        value("expect state role=tagBox note a#b"),
      ],
      ["\"two words\"", "two words", "\"a # b\"", "[\"#a\", #b]", "a#b"]
    )
    let none = #expect(throws: ScenarioParseError.self) {
      try parse("app tags\nexpect state role=tagBox note # nothing")
    }
    #expect(none?.message.contains("needs a value after `note`") == true)
  }

  @Test
  func `a list and a string with spaces match as the tree prints them, and only so`()
    async throws
  {
    let report = try await play(
      """
      app tags
      size 30x4
      expect state label="Tag box" tags ["a", "b"]
      expect state label="Tag box" note "two words"
      expect state role=tagBox tags ["a","b"]
      expect state role=tagBox note two words
      tree
      """)

    assertInlineSnapshot(of: failures(report), as: .lines) {
      """
      5 expect state: state `tags` of `root/index(0)` is ["a", "b"]
      6 expect state: state `note` of `root/index(0)` is "two words"
      """
    }
    let lines = try #require(report.observations.first { $0.verb == "tree" }?.lines)
    let line = try #require(lines.first { $0.contains("state=") })
    #expect(line.hasSuffix(#"state={note="two words", tags=["a", "b"]}"#))
  }

  @Test
  func `expect state passes while the state is what the scenario says`() async throws {
    let report = try await play(
      """
      app list
      size 30x8
      expect state role=cursorList cursor 0
      expect state role=cursorList title "files"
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
    #expect(TraceRecord.currentVersion == 7)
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

private struct Stop: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "stop")
  }

  var isFocusable: Bool {
    true
  }

  var body: some View {
    Text("stop")
  }
}

// MARK: The legend and legend-keys-handled

@MainActor
struct LegendKeysHandledTests {
  @Test
  func `the projection lists the keys the legend lists and where routing offers each`()
    async throws
  {
    let launched = try await observe("list").projection

    // The list has focus at launch, so its key is offered to it as the focused view and
    // the button's as one it declares.
    assertInlineSnapshot(of: launched.legend, as: .customDump) {
      """
      [
        [0]: Projection.LegendKey(
          key: "ArrowDown",
          label: "down",
          node: "root/index(0)/index(0)",
          drawn: false,
          handler: "root/index(0)/index(0)",
          stage: "focused",
          leadsTo: nil
        ),
        [1]: Projection.LegendKey(
          key: "s",
          label: "save",
          node: "root/index(0)/index(1)",
          drawn: false,
          handler: "root/index(0)/index(1)",
          stage: "declared",
          leadsTo: nil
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
  func `the Tab listed under a stop's name is handled and says where it leads`()
    async throws
  {
    final class NamedStopApp: Application {
      var body: some View {
        VStack(alignment: .leading, spacing: 0) {
          Stop()
          Stop().environment(\.tabStopName, "list")
        }
      }

      func apply(_: InputEvent) {}
    }
    var registry = ApplicationRegistry()
    registry.register("named", viewports: [.desktop]) { NamedStopApp() }
    var projections: [Projection] = []

    try await registry.withHeadlessHost(
      "named", at: .custom(TerminalSize(columns: 20, rows: 4))
    ) { host in
      projections.append(host.projection)
    }
    let projection = try #require(projections.first)

    assertInlineSnapshot(of: projection.legend, as: .customDump) {
      """
      [
        [0]: Projection.LegendKey(
          key: "Tab",
          label: "list",
          node: "root/index(0)/index(1)/index(0)",
          drawn: false,
          handler: nil,
          stage: "focusMove",
          leadsTo: "root/index(0)/index(1)/index(0)"
        )
      ]
      """
    }
    expectNoDifference(
      Checker.run([.legendKeysHandled], on: projection).map(\.detail), [])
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

  @Test
  func `at launch a lone list has focus and takes Down as the focused view`() async throws
  {
    let observed = try await observe("list", [key(.down)])

    let stages = observed.records.compactMap { $0.dispatch?.first?.stage }
    let handlers = observed.records.compactMap { $0.dispatch?.first?.handledBy }

    #expect(stages == ["focused"])
    #expect(handlers == [listPath])
    #expect(observed.projection.focus.focused == listPath)
  }

  @Test
  func `while a view captures input the legend lists only its keys, all handled`()
    async throws
  {
    let report = try await play(
      """
      app menu
      size 30x8
      check legend-keys-handled
      check
      """)
    let open = try await observe("menu").projection
    let closed = try await observe("closed-menu").projection

    expectNoDifference(failures(report), "")
    expectNoDifference(open.legend.map(\.key), ["m"])
    expectNoDifference(open.legend.map(\.stage), ["inputCapture"])
    expectNoDifference(closed.legend.map(\.key), ["c", "q", "m"])
  }

  @Test
  func `a key a capturing view swallows is traced as inputCapture`() async throws {
    let observed = try await observe(
      "menu", [.key(Key(code: .character("z"))), .key(Key(code: .tab))])

    let stages = observed.records.compactMap { $0.dispatch?.first?.stage }
    let handlers = observed.records.compactMap { $0.dispatch?.first?.handledBy }

    // Tab is swallowed too, so focus stays on the picker, which has it from launch.
    #expect(stages == ["inputCapture", "inputCapture"])
    #expect(Set(handlers).count == 1)
    #expect(observed.projection.focus.focused == "root/index(0)/index(0)")
  }

  @Test
  func `an unfocused focusable view that declares the same key does not shadow a hint`()
    async throws
  {
    let report = try await play(
      """
      app shadow
      size 30x8
      check legend-keys-handled
      focus role=picker
      check legend-keys-handled
      """)

    // The list has focus at launch, so the picker is offered no key; focused, the legend
    // lists its `c` and not the hint's, so the legend names no key the picker takes away.
    expectNoDifference(failures(report), "")
  }

  @Test
  func `a focused view that takes typed characters it does not declare shadows a hint`()
    async throws
  {
    let report = try await play(
      """
      app typing
      size 30x8
      check legend-keys-handled
      """)

    // The field has focus at launch.
    assertInlineSnapshot(of: failures(report), as: .lines) {
      """
      3 check: legend-keys-handled at root/index(0)/index(1): the legend lists c (copy) and it is not handled: routing offers it first to root/index(0)/index(0) (focused), so root/index(0)/index(1) is not reached
      3 check: legend-keys-handled at root/index(0)/index(1): the legend lists q (quit) and it is not handled: routing offers it first to root/index(0)/index(0) (focused), so root/index(0)/index(1) is not reached
      """
    }
    #expect(report.failures.allSatisfy { $0.rule == "legend-keys-handled" })
  }

  @Test
  func `legend-keys-handled is an error that bare check runs`() {
    #expect(CheckRule.legendKeysHandled.severity == .error)
    #expect(CheckRule.allCases.contains(.legendKeysHandled))
  }
}
