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
@_spi(Kinds) import TesseraWidgets
import Testing

@testable import TesseraHarness

// MARK: Fixtures

/// What the form's save key was told.
private final class Form {
  var saved = 0
}

/// A view that takes focus and draws brackets around its name while it holds it.
private struct Field: DescribedView {
  let name: String

  var viewDescription: ViewDescription {
    ViewDescription(role: "field", label: name)
  }

  var isFocusable: Bool {
    true
  }

  var body: some View {
    EnvironmentReader { environment in
      Text(environment.isFocused ? "[\(name)]" : " \(name) ")
    }
  }
}

/// A view that takes no focus and is reached by the key it declares.
private struct SaveButton: DescribedView {
  let form: Form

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
    guard event.name == "save" else {
      return .ignored
    }
    form.saved += 1
    return .handled
  }
}

private final class FormApp: Application {
  let form = Form()

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Field(name: "name")
      Field(name: "email")
      Field(name: "notes")
      SaveButton(form: form)
      Text("saved \(form.saved)")
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A focusable view that is `Equatable`, so the graph skips its body unless it is told the
/// view changed.
private struct EqField: DescribedView, Equatable {
  let name: String

  var viewDescription: ViewDescription {
    ViewDescription(role: "field", label: name)
  }

  var isFocusable: Bool {
    true
  }

  var body: some View {
    EnvironmentReader { environment in
      Text(environment.isFocused ? "[\(name)]" : " \(name) ")
    }
  }
}

private final class EqApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      EqField(name: "a")
      EqField(name: "b")
      EqField(name: "c")
    }
  }

  func apply(_ event: InputEvent) {}
}

/// Six fields in a two-row scroll view that the application scrolls on PageDown without
/// declaring the key, so the focused field can scroll out of sight.
private final class ScrollFormApp: Application {
  var row = 0

  var body: some View {
    ScrollView(
      offset: Binding(get: { TerminalPosition(column: 0, row: self.row) }, set: { _ in })
    ) {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(Array(0..<6), id: \.self) { Field(name: "f\($0)") }
      }
    }
    .frame(height: 2)
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .pageDown {
      row = 4
    }
  }
}

private final class PlainApp: Application {
  var body: some View {
    Text("nothing takes focus")
  }

  func apply(_ event: InputEvent) {}
}

/// An app that draws what it was given.
private final class ContentApp<Content: View>: Application {
  private let content: () -> Content

  var body: some View {
    content()
  }

  init(content: @escaping () -> Content) {
    self.content = content
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func registry() -> ApplicationRegistry {
  var registry = ApplicationRegistry()
  registry.register("form", viewports: [.desktop]) { FormApp() }
  // A menu bar holds focus while its menu is open and is never a Tab stop.
  registry.register("menu", viewports: [.desktop]) {
    ContentApp {
      MenuBar([MenuBarMenu("File", id: "file", items: [MenuItem(act: "new")])])
    }
  }
  registry.register("plain", viewports: [.desktop]) { PlainApp() }
  registry.register("eq", viewports: [.desktop]) { EqApp() }
  registry.register("scroll", viewports: [.desktop]) { ScrollFormApp() }
  return registry
}

private func parse(_ source: String) throws -> Scenario {
  try ScenarioParser.parse(
    source, file: "t.scn", knownApps: ["eq", "form", "menu", "plain", "scroll"])
}

@MainActor
private func play(_ source: String) async throws -> ScenarioReport {
  await ScenarioPlayer.run(try parse(source), name: "t.scn", registry: registry())
}

private func failures(_ report: ScenarioReport) -> String {
  report.failures.map { "\($0.line) \($0.verb): \($0.message)" }.joined(separator: "\n")
}

// MARK: Parsing

struct FocusStatementParserTests {
  private func statement(_ line: String) throws -> Statement {
    try #require(try parse("app form\n" + line).lines.first?.statement)
  }

  @Test
  func `focus takes a locator and expect focused takes a locator or none`() throws {
    expectNoDifference(
      try [
        statement("focus role=field label=email"),
        statement("expect focused label=name"),
        statement("expect focused none"),
      ],
      [
        .focus(Locator(role: "field", label: "email")),
        .expectFocused(Locator(label: "name")),
        .expectFocused(nil),
      ]
    )
  }

  @Test
  func `focus and expect focused without a locator are usage errors`() {
    func message(_ line: String) -> String? {
      #expect(throws: ScenarioParseError.self) { try parse("app form\n" + line) }?.message
    }

    assertInlineSnapshot(
      of: [message("focus"), message("expect focused")], as: .customDump
    ) {
      """
      [
        [0]: "usage: focus SEL (e.g. focus role=field label=Name)",
        [1]: "usage: expect focused SEL | expect focused none"
      ]
      """
    }
  }
}

// MARK: Playing

@MainActor
struct FocusStatementPlayerTests {
  @Test
  func `a scenario moves focus by Tab and by focus and asserts where it is`() async throws
  {
    let report = try await play(
      """
      app form
      size 30x8
      expect focused label=name
      key Tab
      expect focused label=email
      key Tab
      expect focused label=notes
      focus role=field label=name
      expect focused label=name
      key Shift+Tab
      expect focused label=notes
      expect text "[notes]"
      key s
      expect text "saved 1"
      expect focused label=notes
      check
      """)

    expectNoDifference(failures(report), "")
    expectNoDifference(
      report.trace.map(\.event.type), ["resize", "key", "key", "focus", "key", "key"])
  }

  @Test
  func `focus on a node that takes no focus fails and says so`() async throws {
    let report = try await play(
      """
      app form
      focus role=button
      focus role=field
      focus label=nobody
      expect focused role=button
      """)

    assertInlineSnapshot(of: failures(report), as: .lines) {
      """
      2 focus: `root/index(0)/index(3)` (SaveButton) is not focusable: it takes no focus and Tab does not reach it
      3 focus: locator `role=field` matches 3 focusable nodes; add nth=
      4 focus: locator `label="nobody"` matches no node
      5 expect focused: `root/index(0)/index(3)` (SaveButton) is not focusable: it takes no focus and Tab does not reach it
      """
    }
  }

  @Test
  func `expect focused accepts the view that holds focus and is no Tab stop`()
    async throws
  {
    let report = try await play(
      """
      app menu
      size 30x8
      key F10
      expect focused role=menubar
      key Escape
      expect focused none
      expect focused role=menubar
      """)

    assertInlineSnapshot(of: failures(report), as: .lines) {
      """
      7 expect focused: `root/index(0)` (MenuBar) is not focusable: it takes no focus and Tab does not reach it
      """
    }
  }

  @Test
  func `expect focused fails with the node that does hold focus`() async throws {
    let report = try await play(
      """
      app form
      expect focused label=email
      focus label=notes
      expect focused label=name
      expect focused none
      """)

    assertInlineSnapshot(of: failures(report), as: .lines) {
      """
      2 expect focused: `root/index(0)/index(1)` does not hold focus
      4 expect focused: `root/index(0)/index(0)` does not hold focus
      5 expect focused: a view holds focus
      """
    }
    expectNoDifference(
      report.failures.map(\.actual),
      ["root/index(0)/index(0)", "root/index(0)/index(2)", "root/index(0)/index(2)"])
  }

  @Test
  func `focus takes a view scrolled out of sight, though the program keeps the offset`()
    async throws
  {
    let report = try await play(
      """
      app scroll
      size 30x8
      expect focused label=f0
      key PageDown
      expect text "f4"
      expect focused label=f0
      focus label=f1
      expect focused label=f1
      """)

    expectNoDifference(failures(report), "")
  }

  @Test
  func `tree and dump mark the controls a scroll view holds out of sight`() async throws {
    let report = try await play(
      """
      app scroll
      size 30x8
      tree
      dump
      """)

    expectNoDifference(failures(report), "")
    let lines = try #require(report.observations.first { $0.verb == "tree" }?.lines)
    #expect(lines.filter { $0.contains(" focusable out-of-sight") }.count == 4)
    #expect(lines.filter { $0.contains(" focusable") }.count == 6)
    let dumped = try #require(
      report.observations.first { $0.verb == "dump" }?.projection)
    expectNoDifference(
      dumped.nodes.filter { $0.outOfSight == true }.map(\.label),
      ["f2", "f3", "f4", "f5"])
  }

  @Test
  func `an app with no focusable view has an empty order and none focused`() async throws
  {
    let report = try await play(
      """
      app plain
      expect focused none
      key Tab
      expect focused none
      check
      """)

    expectNoDifference(failures(report), "")
  }

  @Test
  func `tree marks the focusable and the focused nodes and ends with the focus order`()
    async throws
  {
    let report = try await play(
      """
      app form
      size 30x8
      focus label=email
      tree
      """)

    expectNoDifference(failures(report), "")
    let lines = try #require(report.observations.first { $0.verb == "tree" }?.lines)
    #expect(lines.filter { $0.hasSuffix(" focusable") }.count == 2)
    #expect(lines.filter { $0.hasSuffix(" focusable focused") }.count == 1)
    #expect(lines.last?.hasPrefix("focus order=[") == true)
    #expect(lines.last?.hasSuffix("] focused=root/index(0)/index(1)") == true)
  }
}

// MARK: Locators and the projection

@MainActor
struct FocusProjectionTests {
  private let tab = InputEvent.key(Key(code: .tab))

  private func projection(_ events: [InputEvent] = []) async throws -> Projection {
    final class Box {
      var projection: Projection?
    }
    let box = Box()
    try await registry().withHeadlessHost(
      "form", at: .custom(TerminalSize(columns: 30, rows: 8))
    ) { host in
      for event in events {
        try await host.send(event)
      }
      box.projection = host.projection
    }
    return try #require(box.projection)
  }

  @Test
  func `the projection holds the focus order and the focused identity`() async throws {
    let before = try await projection()
    let after = try await projection([tab])

    expectNoDifference(
      before.focus.order,
      ["root/index(0)/index(0)", "root/index(0)/index(1)", "root/index(0)/index(2)"])
    #expect(before.focus.focused == "root/index(0)/index(0)")
    #expect(after.focus.focused == "root/index(0)/index(1)")
    expectNoDifference(
      after.nodes.filter(\.focused).map(\.path), ["root/index(0)/index(1)"])
    expectNoDifference(
      after.nodes.filter(\.focusable).map(\.path), before.focus.order)
  }

  @Test
  func `the locator keys focused and focusable select by those flags`() async throws {
    let projection = try await projection([tab])

    guard
      case .node(let focused) = try Locator.parse(["focused=true"]).resolve(
        in: projection)
    else {
      Issue.record("focused=true did not select one node")
      return
    }
    #expect(focused.label == "email")
    guard
      case .ambiguous(let focusable) = try Locator.parse(["focusable=true"])
        .resolve(in: projection)
    else {
      Issue.record("focusable=true did not select several nodes")
      return
    }
    #expect(focusable.map(\.label) == ["name", "email", "notes"])
    guard
      case .node(let second) = try Locator.parse(["focusable=true", "nth=2"])
        .resolve(in: projection)
    else {
      Issue.record("focusable=true nth=2 did not select one node")
      return
    }
    #expect(second.label == "notes")
    let others = try Locator.parse(["focused=false", "role=field"]).resolve(
      in: projection)
    guard case .ambiguous(let unfocused) = others else {
      Issue.record("focused=false role=field did not select several nodes")
      return
    }
    #expect(unfocused.map(\.label) == ["name", "notes"])
    #expect(throws: Locator.Failure.self) { try Locator.parse(["focused=maybe"]) }
  }
}

// MARK: Rules

struct FocusRuleTests {
  private func node(
    _ path: String, focusable: Bool = true, focused: Bool = false,
    frame: Projection.Box = Projection.Box(column: 0, row: 0, columns: 4, rows: 1),
    clip: Projection.Box? = nil, parent: String? = nil
  ) -> Projection.Node {
    Projection.Node(
      path: path, parent: parent, children: [], depth: 0, paintOrder: 0, type: "Text",
      module: "TesseraLayout", layout: nil, isList: false, proposal: nil, measured: nil,
      frame: frame, clip: clip ?? frame, needsLayout: false, needsRender: false,
      environmentOverrides: [], handlerKinds: [], focusable: focusable, focused: focused,
      requirements: [], text: nil, role: "text")
  }

  private func projection(
    _ nodes: [Projection.Node], focused: String? = nil,
    order: [String]? = nil  // swiftlint:disable:this discouraged_optional_collection
  ) -> Projection {
    Projection(
      pass: 1, nodes: nodes,
      requirements: Projection.Requirements(effective: nil, requested: []),
      screen: Projection.Screen(
        columns: 10, cursor: Projection.Screen.Cursor(column: 0, row: 0, visible: false),
        rows: [],
        styles: []),
      statistics: Projection.Statistics(
        bodyEvaluations: 0, equatableSkips: 0, focusChanges: 0, invalidationReasons: [],
        leafUpdates: 0, measurements: 0, nodesCreated: 0, nodesDestroyed: 0,
        nodesUpdated: 0, placements: 0, renderedNodes: 0, terminalRequirementChanges: 0),
      focus: Projection.Focus(focused: focused, order: order ?? nodes.map(\.path)))
  }

  private func run(_ rule: CheckRule, _ projection: Projection) -> [String] {
    Checker.run([rule], on: projection).map {
      "\($0.node): \($0.detail)"
    }
  }

  // MARK: exactly-one-focus

  @Test
  func `one focused node that is the graph's focused view passes, and none passes`() {
    let one = projection([node("a"), node("b", focused: true)], focused: "b")
    let none = projection([node("a"), node("b")])

    #expect(run(.exactlyOneFocus, one).isEmpty)
    #expect(run(.exactlyOneFocus, none).isEmpty)
  }

  @Test
  func `two focused nodes, a stray flag, and an unflagged focused view each fail`() {
    let two = projection(
      [node("a", focused: true), node("b", focused: true)], focused: "a")
    let stray = projection([node("a", focused: true), node("b")], focused: "b")
    let unflagged = projection([node("a"), node("b")], focused: "b")

    expectNoDifference(
      run(.exactlyOneFocus, two),
      ["b: is focused as well as a; one view at most holds focus"])
    expectNoDifference(
      run(.exactlyOneFocus, stray),
      ["a: is focused, but the graph's focused view is b"])
    expectNoDifference(
      run(.exactlyOneFocus, unflagged),
      ["b: is the graph's focused view and is not drawn as focused"])
  }

  // MARK: focus-resolves

  @Test
  func `a focused view and an order that are nodes of the projection resolve`() {
    let found = projection([node("a", focused: true), node("b")], focused: "a")

    #expect(run(.focusResolves, found).isEmpty)
  }

  @Test
  func `a focused view or an order entry that is not a node fails`() {
    let gone = projection([node("a")], focused: "ghost", order: ["a", "phantom"])

    expectNoDifference(
      run(.focusResolves, gone),
      [
        "ghost: is the graph's focused view and is not a node",
        "phantom: is in the focus order and is not a node",
      ])
  }

  // MARK: focused-visible

  @Test
  func `a focused node that shows a cell passes, and none focused passes`() {
    let shown = projection([node("a", focused: true)], focused: "a")

    #expect(run(.focusedVisible, shown).isEmpty)
    #expect(run(.focusedVisible, projection([node("a")])).isEmpty)
  }

  @Test
  func `a focused node whose frame is cut away by its clip fails`() {
    let away = projection(
      [
        node(
          "a", focused: true,
          frame: Projection.Box(column: 0, row: 0, columns: 4, rows: 1),
          clip: Projection.Box(column: 8, row: 0, columns: 2, rows: 1))
      ], focused: "a")
    let empty = projection(
      [
        node(
          "a", focused: true,
          frame: Projection.Box(column: 0, row: 0, columns: 0, rows: 0))
      ], focused: "a")

    expectNoDifference(
      run(.focusedVisible, away),
      ["a: is focused and shows no cell: frame 0,0,4x1, clip 8,0,2x1"])
    #expect(run(.focusedVisible, empty).count == 1)
  }

  @Test
  func `the node flagged focused is judged, not an earlier node with the same path`() {
    let hidden = node(
      "a", frame: Projection.Box(column: 0, row: 0, columns: 4, rows: 1),
      clip: Projection.Box(column: 8, row: 0, columns: 2, rows: 1))
    let shown = node("a", focused: true)
    let flaggedHidden = node(
      "a", focused: true, frame: Projection.Box(column: 0, row: 0, columns: 4, rows: 1),
      clip: Projection.Box(column: 8, row: 0, columns: 2, rows: 1))

    #expect(run(.focusedVisible, projection([hidden, shown], focused: "a")).isEmpty)
    #expect(
      run(.focusedVisible, projection([node("a"), flaggedHidden], focused: "a")).count
        == 1)
  }

  @Test
  func
    `the owner of a layer that asks for no focus is not judged, though it shows no cell`()
  {
    var open = projection(
      [
        node(
          "a", focusable: false, focused: true,
          frame: Projection.Box(column: 0, row: 0, columns: 0, rows: 0)),
        node("a/layer", focusable: false),
      ], focused: "a", order: [])
    open.layers = [
      Projection.Layer(root: "a/layer", owner: "a", policy: "exclusive", keyHolder: "a")
    ]

    #expect(run(.focusedVisible, open).isEmpty)
  }

  // MARK: tab-cycle-terminates

  @Test
  func
    `an order entry passes when some node with its path is focusable and shows a cell`()
  {
    let away = Projection.Box(column: 8, row: 0, columns: 2, rows: 1)
    let frame = Projection.Box(column: 0, row: 0, columns: 4, rows: 1)
    let scrolledAway = node("a", frame: frame, clip: away)
    let plain = node("a", focusable: false)
    let shown = node("a")

    #expect(
      run(.tabCycleTerminates, projection([scrolledAway, shown], order: ["a"])).isEmpty)
    #expect(run(.tabCycleTerminates, projection([plain, shown], order: ["a"])).isEmpty)
    #expect(run(.tabCycleTerminates, projection([scrolledAway], order: ["a"])).count == 1)
    #expect(
      run(.tabCycleTerminates, projection([scrolledAway, plain], order: ["a"])).count == 1
    )
  }

  @Test
  func `distinct focusable views that show a cell, holding the focused view, pass`() {
    let crafted = projection(
      [node("a"), node("b", focused: true), node("c")], focused: "b")

    #expect(run(.tabCycleTerminates, crafted).isEmpty)
    #expect(run(.tabCycleTerminates, projection([node("a"), node("b")])).isEmpty)
  }

  @Test
  func `an empty focus order passes`() {
    #expect(run(.tabCycleTerminates, projection([])).isEmpty)
    #expect(
      run(.tabCycleTerminates, projection([node("a", focusable: false)], order: []))
        .isEmpty)
  }

  @Test
  func `an entry listed twice, one that takes no focus, or one with no cell fails`() {
    let twice = projection([node("a"), node("b")], order: ["a", "b", "a"])
    let takesNone = projection([node("a"), node("b", focusable: false)])
    let noCell = projection(
      [
        node("a"),
        node(
          "b", frame: Projection.Box(column: 0, row: 0, columns: 4, rows: 1),
          clip: Projection.Box(column: 8, row: 0, columns: 2, rows: 1)),
      ])

    expectNoDifference(
      run(.tabCycleTerminates, twice),
      ["a: is in the focus order more than once, so Tab reaches it twice in one cycle"])
    expectNoDifference(
      run(.tabCycleTerminates, takesNone),
      ["b: is in the focus order and its view does not ask for focus"])
    expectNoDifference(
      run(.tabCycleTerminates, noCell),
      ["b: is in the focus order and shows no cell: Tab would stop on a view nobody sees"]
    )
  }

  @Test
  func `a stop a scroll view holds out of sight passes where scrolling can show it`() {
    let box = { (row: Int, rows: Int) in
      Projection.Box(column: 0, row: row, columns: 4, rows: rows)
    }
    func scrollView(_ path: String, rows: Int, clip: Int, parent: String? = nil)
      -> Projection.Node
    {
      var view = node(
        path, focusable: false, frame: box(0, rows), clip: box(0, clip), parent: parent)
      view.type = "ScrollView"
      view.module = "TesseraWidgets"
      view.state = ["scroll": "0", "viewport": "\(rows)", "content": "10"]
      return view
    }
    func stop(row: Int, rows: Int = 1) -> Projection.Node {
      node("a", frame: box(row, rows), clip: box(0, 0), parent: "s")
    }
    let open = scrollView("s", rows: 2, clip: 2)
    // The frame around this one is four of its eight rows tall, so no scrolling shows the
    // last row of its content.
    let outer = node("o", focusable: false, frame: box(0, 4))
    let cut = scrollView("s", rows: 8, clip: 4, parent: "o")

    #expect(
      run(.tabCycleTerminates, projection([open, stop(row: 6)], order: ["a"])).isEmpty)
    #expect(
      run(.tabCycleTerminates, projection([outer, cut, stop(row: 5)], order: ["a"]))
        .isEmpty)
    #expect(
      run(.tabCycleTerminates, projection([outer, cut, stop(row: 9)], order: ["a"]))
        .count == 1)
    #expect(
      run(.tabCycleTerminates, projection([open, stop(row: 6, rows: 0)], order: ["a"]))
        .count == 1)
  }

  @Test
  func `a focused view outside the focus order fails`() {
    let outside = projection(
      [node("a"), node("b", focused: true)], focused: "b", order: ["a"])

    expectNoDifference(
      run(.tabCycleTerminates, outside),
      [
        "b: is the graph's focused view and is not in the focus order, so Tab cannot return to it"
      ])
  }

  @Test
  func `the owner of a layer with no stop in it keeps focus outside the order`() {
    var bare = projection(
      [node("a", focused: true), node("a/layer", focusable: false)], focused: "a",
      order: [])
    bare.layers = [
      Projection.Layer(root: "a/layer", owner: "a", policy: "exclusive", keyHolder: "a")
    ]
    var stopped = projection(
      [node("a", focused: true), node("a/layer")], focused: "a", order: ["a/layer"])
    stopped.layers = bare.layers
    var unlisted = projection(
      [node("a", focused: true), node("a/layer")], focused: "a", order: [])
    unlisted.layers = bare.layers
    var outside = projection(
      [node("a", focused: true), node("a/layer", focusable: false), node("b")],
      focused: "a", order: ["b"])
    outside.layers = bare.layers

    #expect(run(.tabCycleTerminates, bare).isEmpty)
    #expect(run(.tabCycleTerminates, stopped).count == 1)
    #expect(run(.tabCycleTerminates, unlisted).count == 1)
    #expect(run(.tabCycleTerminates, outside).count == 1)
  }

  @Test
  func `a focused view scrolled out of sight is a warning, and Tab moves on from it`() {
    let away = projection(
      [
        node("a"),
        node(
          "b", focused: true,
          frame: Projection.Box(column: 0, row: 4, columns: 4, rows: 1),
          clip: Projection.Box(column: 0, row: 0, columns: 0, rows: 0)),
      ], focused: "b", order: ["a"])

    let focusedVisible = Checker.run([.focusedVisible], on: away)
    #expect(focusedVisible.map(\.severity) == ["warning"])
    #expect(run(.tabCycleTerminates, away).isEmpty)
  }
}

// MARK: Rules over live apps

@MainActor
struct FocusCheckPlayerTests {
  @Test
  func `check passes the four focus rules on an app that moves focus`() async throws {
    let report = try await play(
      """
      app form
      check
      key Tab
      check exactly-one-focus focus-resolves focused-visible tab-cycle-terminates
      focus label=notes
      check tab-cycle-terminates
      expect focused label=notes
      """)

    expectNoDifference(failures(report), "")
  }

  @Test
  func `a check leaves the cost of the next step as it was`() async throws {
    let without = try await play("app eq\nsize 20x5\nkey Tab\nkey z\n")
    let with = try await play("app eq\nsize 20x5\nkey Tab\ncheck\nkey z\n")

    expectNoDifference(failures(with), "")
    let bare = try #require(without.trace.last)
    let checked = try #require(with.trace.last)
    #expect(bare.cost.bodies == 0)
    #expect(checked.cost == bare.cost)
    #expect(checked.focus == nil)
    let bounded = try await play(
      "app eq\nsize 20x5\nkey Tab\ncheck\nkey z\nexpect cost bodies<=0\n")
    expectNoDifference(failures(bounded), "")
  }

  @Test
  func `a trace recorded with a check in it replays clean`() async throws {
    let report = try await play("app eq\nsize 20x5\nkey Tab\ncheck\nkey z\n")

    let replayed = await Replayer.replay(
      text: TraceFile.text(of: report.trace), file: "run.trace.jsonl", app: "eq",
      registry: registry())

    expectNoDifference(replayed.failures.map(\.message), [])
  }

  @Test
  func `bare check runs the focus rules and names them`() async throws {
    let report = try await play("app form\ncheck")

    expectNoDifference(failures(report), "")
    let ran = try #require(report.observations.first { $0.verb == "check" }?.lines.first)
    #expect(
      ran.hasSuffix(
        "exactly-one-focus, focus-resolves, focused-visible, selection-visible, "
          + "tab-cycle-terminates, legend-keys-handled, layer-has-way-out, "
          + "layer-anchor-resolves, unique-collection-ids, presses-have-keys"
      ))
  }
}

// MARK: Trace

@MainActor
struct FocusTraceTests {
  private func records(_ source: String) async throws -> [TraceRecord] {
    try await play(source).trace
  }

  private func replay(_ records: [TraceRecord]) async -> ScenarioReport {
    await Replayer.replay(
      text: TraceFile.text(of: records), file: "run.trace.jsonl", app: "form",
      registry: registry())
  }

  @Test
  func `a Tab step records how it was routed and where focus went`() async throws {
    let records = try await records(
      """
      app form
      key Tab
      key s
      key x
      """)

    #expect(records.map(\.version) == [7, 7, 7, 7])
    assertInlineSnapshot(of: records.map(\.dispatch), as: .customDump) {
      """
      [
        [0]: nil,
        [1]: [
          [0]: TraceRecord.Dispatch(
            event: "key Tab",
            disposition: "handled",
            handledBy: nil,
            stage: "focusMove",
            described: nil,
            path: []
          )
        ],
        [2]: [
          [0]: TraceRecord.Dispatch(
            event: "key s",
            disposition: "handled",
            handledBy: "root/index(0)/index(3)",
            stage: "declared",
            described: "save",
            path: [
              [0]: "root/index(0)/index(1)",
              [1]: "root/index(0)",
              [2]: "root/index(0)/index(3)"
            ]
          )
        ],
        [3]: [
          [0]: TraceRecord.Dispatch(
            event: "key x",
            disposition: "ignored",
            handledBy: nil,
            stage: nil,
            described: nil,
            path: [
              [0]: "root/index(0)/index(1)",
              [1]: "root/index(0)"
            ]
          )
        ]
      ]
      """
    }
    assertInlineSnapshot(of: records.map(\.focus), as: .customDump) {
      """
      [
        [0]: [
          [0]: TraceRecord.FocusMove(
            from: nil,
            to: "root/index(0)/index(0)",
            cause: "default"
          )
        ],
        [1]: [
          [0]: TraceRecord.FocusMove(
            from: "root/index(0)/index(0)",
            to: "root/index(0)/index(1)",
            cause: "tab"
          )
        ],
        [2]: nil,
        [3]: nil
      ]
      """
    }
  }

  @Test
  func `a focus statement is a trace event that names the node and records the move`()
    async throws
  {
    let records = try await records("app form\nfocus label=email")

    expectNoDifference(
      records.map(\.event.type), ["resize", "focus"])
    #expect(records[1].event.node == "root/index(0)/index(1)")
    #expect(records[1].event.summary.hasSuffix("(not replayable)"))
    expectNoDifference(
      records[1].focus,
      [
        TraceRecord.FocusMove(
          from: "root/index(0)/index(0)", to: "root/index(0)/index(1)",
          cause: "programmatic")
      ])
    #expect(records[1].dispatch == nil)
  }

  @Test
  func `a record carries dispatch and focus as JSON keys only when it has them`()
    async throws
  {
    let records = try await records("app form\nresize 40x10\nkey Tab")

    #expect(!records[0].line.contains("dispatch"))
    #expect(records[0].line.contains(#""focus":[{"cause":"default""#))
    #expect(!records[1].line.contains("dispatch"))
    #expect(!records[1].line.contains(#""focus""#))
    #expect(records[2].line.contains(#""dispatch":[{"#))
    #expect(records[2].line.contains(#""focus":[{"cause":"tab""#))
    expectNoDifference(try TraceFile.records(in: records[2].line + "\n"), [records[2]])
  }

  @Test
  func
    `replay fails a step whose outcome differs and ignores the views it was offered to`()
    async throws
  {
    let recorded = try await records(
      """
      app form
      key Tab
      key Tab
      key s
      """)

    let again = await replay(recorded)
    expectNoDifference(again.failures.map(\.message), [])

    var tampered = recorded
    tampered[3].dispatch?[0].handledBy = "root/index(0)/index(0)"
    let differs = await replay(tampered)
    expectNoDifference(
      differs.failures.map(\.message),
      ["the way the step routed its events differs from the recording"])

    var otherPath = recorded
    otherPath[3].dispatch?[0].path = ["root/index(0)/index(0)"]
    let otherPathReport = await replay(otherPath)
    expectNoDifference(otherPathReport.failures.map(\.message), [])

    var moved = recorded
    moved[1].focus?[0].to = "root/index(0)/index(2)"
    let movedReport = await replay(moved)
    expectNoDifference(
      movedReport.failures.map(\.message),
      ["the focus changes of the step differ from the recording"])
  }

  @Test
  func `a version 2 recording replays without a routing record to compare`() async throws
  {
    var recorded = try await records("app form\nkey Tab\nkey s")
    for index in recorded.indices {
      recorded[index].version = 2
      recorded[index].dispatch = nil
      recorded[index].focus = nil
    }

    let line = recorded[1].line
    #expect(line.contains(#""version":2"#))
    #expect(!line.contains("dispatch"))
    let read = try TraceFile.records(in: TraceFile.text(of: recorded))
    let report = await replay(read)

    expectNoDifference(report.failures.map(\.message), [])
  }
}
