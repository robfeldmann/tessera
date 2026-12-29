import CustomDump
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

/// The state the fixture kind's selection lives in, owned by the app as a model is.
private final class Choices {
  var selected = "a"
}

/// A fixture kind: a list of letters with one selected, that takes `select` with the key of
/// the letter to select, and no other event.
private struct Chooser: DescribedView {
  let items: [String]
  let choices: Choices

  var viewDescription: ViewDescription {
    ViewDescription(
      role: "picker", label: "Letters",
      props: ["selection": .string(choices.selected)])
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(items, id: \.self) { item in
        TextRows(item == choices.selected ? "> \(item)" : "  \(item)")
      }
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "select", case .string(let key)? = event.value,
      items.contains(key)
    else {
      return .ignored
    }
    choices.selected = key
    return .handled
  }
}

private final class ChooserApp: Application {
  let choices = Choices()

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Chooser(items: ["a", "b", "c"], choices: choices)
      Divider()
      TextRows("chosen \(choices.selected)")
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func registry() -> ApplicationRegistry {
  var registry = ApplicationRegistry()
  registry.register("picker", viewports: [.desktop]) { ChooserApp() }
  return registry
}

private func parse(_ source: String) throws -> Scenario {
  try ScenarioParser.parse(source, file: "t.scn", knownApps: ["picker"] + handlerApps)
}

// MARK: Fixture kinds that change the app through what they hold

/// What the handler fixtures change, and how often the app was handed raw input.
private final class Model {
  var isOn = false
  var clicks = 0
  var applied = 0
}

/// A kind that writes a flag through a `Binding`, and shows its own label as a `Text`.
private struct Switch: DescribedView {
  let isOn: Binding<Bool>

  var viewDescription: ViewDescription {
    ViewDescription(
      role: "switch", label: "Dark", props: ["on": .bool(isOn.wrappedValue)])
  }

  var body: some View {
    HStack(spacing: 1) {
      TextRows("Dark")
      TextRows(isOn.wrappedValue ? "on" : "off")
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "toggle" else {
      return .ignored
    }
    isOn.wrappedValue.toggle()
    return .handled
  }
}

/// A kind that calls an action closure, and shows its own label as a `Text`.
private struct Clicker: DescribedView {
  let action: () -> Void

  var viewDescription: ViewDescription {
    ViewDescription(role: "clicker", label: "Go")
  }

  var body: some View {
    TextRows("Go")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "click" else {
      return .ignored
    }
    action()
    return .handled
  }
}

/// A kind that takes `press` and draws a line of text that holds "Save" itself, so its own
/// cells match a `text` selector.
private struct Saver: LeafView, DescribedView {
  let action: () -> Void

  var viewDescription: ViewDescription {
    ViewDescription(role: "saver", label: "Keep")
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 7, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.write("Save it", at: TerminalPosition(column: 0, row: 0))
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "press" else {
      return .ignored
    }
    action()
    return .handled
  }
}

/// A kind whose own body, not a slot, holds a `Clicker`.
private struct Casing: DescribedView {
  let action: () -> Void

  var viewDescription: ViewDescription {
    ViewDescription(role: "casing")
  }

  var body: some View {
    Clicker(action: action)
  }
}

/// A layout that puts every child on the same cells.
private struct Pile: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews.map { $0.sizeThatFits(proposal) }.first ?? TerminalSize(columns: 0, rows: 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    for subview in subviews {
      subview.place(at: bounds.origin, proposal: proposal)
    }
  }
}

/// A layout that places its first child and drops every other one.
private struct KeepsFirst: Layout {
  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    subviews.map { $0.sizeThatFits(proposal) }.first ?? TerminalSize(columns: 0, rows: 0)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    subviews.first?.place(at: bounds.origin, proposal: proposal)
  }
}

private final class HandlerApp<Content: View>: Application {
  let model: Model
  let content: (Model) -> Content

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      content(model)
      TextRows("clicks \(model.clicks) dark \(model.isOn)")
    }
  }

  init(_ model: Model, @ViewBuilder content: @escaping (Model) -> Content) {
    self.model = model
    self.content = content
  }

  func apply(_ event: InputEvent) {
    if case .resize = event {
      return
    }
    model.applied += 1
  }
}

private let handlerApps = [
  "switch", "click", "layered", "piled", "cased", "dropped", "duplicate", "saved",
]

@MainActor
private func registry(_ model: Model) -> ApplicationRegistry {
  func clicker(_ model: Model) -> Clicker { Clicker { model.clicks += 1 } }
  var registry = ApplicationRegistry()
  registry.register("switch", viewports: [.desktop]) {
    HandlerApp(model) { model in
      Switch(isOn: Binding(get: { model.isOn }, set: { model.isOn = $0 }))
    }
  }
  registry.register("click", viewports: [.desktop]) {
    HandlerApp(model) { clicker($0) }
  }
  registry.register("layered", viewports: [.desktop]) {
    HandlerApp(model) { model in ZStack { clicker(model) } }
  }
  registry.register("piled", viewports: [.desktop]) {
    HandlerApp(model) { model in Pile { clicker(model) } }
  }
  registry.register("cased", viewports: [.desktop]) {
    HandlerApp(model) { model in Casing { model.clicks += 1 } }
  }
  registry.register("dropped", viewports: [.desktop]) {
    HandlerApp(model) { model in
      KeepsFirst {
        TextRows("kept")
        clicker(model)
      }
    }
  }
  registry.register("saved", viewports: [.desktop]) {
    HandlerApp(model) { model in
      TextRows("Save")
      Saver { model.clicks += 1 }
    }
  }
  registry.register("duplicate", viewports: [.desktop]) {
    HandlerApp(model) { model in
      ForEach(["k", "k"], id: \.self) { _ in clicker(model) }
    }
  }
  return registry
}

// MARK: Parsing

struct EventStatementParserTests {
  private func statement(_ line: String) throws -> Statement {
    try #require(try parse("app picker\n" + line).lines.first?.statement)
  }

  private func message(_ line: String) -> String? {
    let error = #expect(throws: ScenarioParseError.self) {
      try parse("app picker\n" + line)
    }
    return error?.message
  }

  @Test
  func `an event takes a locator, a name, and no value or one`() throws {
    expectNoDifference(
      try [
        statement("event role=picker select"),
        statement(#"event role=option label="Save as" nth=1 select b"#),
      ],
      [
        .event(Locator(role: "picker"), name: "select", value: nil),
        .event(
          Locator(role: "option", label: "Save as", nth: 1), name: "select",
          value: .string("b")),
      ]
    )
  }

  @Test
  func `a value is typed by how it is written`() throws {
    let values = try [
      "true", "false", "3", "-2", "0.5", "b", #""3""#, #""true""#, #""""#, "a=b",
    ].map { word in
      guard case .event(_, _, let value) = try statement("event role=x change \(word)")
      else {
        Issue.record("not an event")
        return DescriptionValue?.none
      }
      return value
    }

    expectNoDifference(
      values,
      [
        .bool(true), .bool(false), .integer(3), .integer(-2), .number(0.5), .string("b"),
        .string("3"), .string("true"), .string(""), .string("a=b"),
      ]
    )
  }

  @Test
  func `only a plain integer or decimal is a number, and anything else unquoted is text`()
    throws
  {
    let words = [
      "0x10", "1e3", "+4", "9223372036854775808", "-9223372036854775808", "nan", "inf",
      "1.", ".5", "1.2.3", "-", "007", "1_000", "٣",
    ]
    let values = try words.map { word in
      guard case .event(_, _, let value) = try statement("event role=x change \(word)")
      else {
        Issue.record("not an event")
        return DescriptionValue?.none
      }
      return value
    }

    expectNoDifference(
      values,
      [
        .string("0x10"), .string("1e3"), .string("+4"), .string("9223372036854775808"),
        .integer(Int.min), .string("nan"), .string("inf"), .string("1."), .string(".5"),
        .string("1.2.3"), .string("-"), .integer(7), .string("1_000"), .string("٣"),
      ]
    )
  }

  @Test
  func `an event with no locator, no name, or a second value is a parse error`() {
    assertInlineSnapshot(
      of: [
        message("event select"), message("event role=picker"),
        message("event role=picker select a b"),
        message(#"event role=picker "select""#), message("event colour=red select"),
      ],
      as: .customDump
    ) {
      """
      [
        [0]: "event needs a locator (type, layout, role, label, id, text, focused, focusable, nth); usage: event SEL NAME [VALUE] (e.g. event role=list select b)",
        [1]: "usage: event SEL NAME [VALUE] (e.g. event role=list select b)",
        [2]: "usage: event SEL NAME [VALUE] (e.g. event role=list select b)",
        [3]: "usage: event SEL NAME [VALUE] (e.g. event role=list select b)",
        [4]: "unknown locator key `colour`; accepted: type, layout, role, label, id, text, focused, focusable, nth"
      ]
      """
    }
  }
}

// MARK: Playing

@MainActor
struct EventStatementPlayerTests {
  private func play(_ source: String) async throws -> ScenarioReport {
    await ScenarioPlayer.run(try parse(source), name: "t.scn", registry: registry())
  }

  @Test
  func `an event changes the kind's selection and the trace names the node it reached`()
    async throws
  {
    let report = try await play(
      """
      app picker
      expect text "chosen a"
      event role=picker select c
      expect text "chosen c"
      expect text 2 "> c"
      event label=Letters select b
      expect text "chosen b"
      """)

    expectNoDifference(report.failures, [])
    assertInlineSnapshot(
      of: report.trace.map(\.event.summary).joined(separator: "\n"), as: .lines
    ) {
      """
      resize 80x24
      event select on root/index(0)/index(0) "c" (not replayable)
      event select on root/index(0)/index(0) "b" (not replayable)
      """
    }
    assertInlineSnapshot(of: report.trace[1].line, as: .lines) {
      #"""
      {"cost":{"bodies":1,"bytes":31,"measures":20,"placements":14,"renders":5},"drew":true,"event":{"name":"select","node":"root/index(0)/index(0)","type":"event","value":"\"c\""},"nodes":{"added":[],"changed":[],"removed":[]},"reasons":["layoutViewChanged","renderRequested","renderViewChanged","updateRequested"],"rows":[0,2,4],"seq":1,"version":7}
      """#
    }
  }

  @Test
  func `an event the kind does not take fails the step and still shows in the trace`()
    async throws
  {
    let report = try await play(
      """
      app picker
      event role=picker select z
      event role=picker close
      """)

    assertInlineSnapshot(
      of: report.failures.map {
        "\($0.line) \($0.verb): \($0.message) | \($0.actual ?? "")"
      }
      .joined(separator: "\n"),
      as: .lines
    ) {
      """
      2 event: `root/index(0)/index(0)` (role picker) did not take the event `select` with value "z" | (ignored)
      3 event: `root/index(0)/index(0)` (role picker) did not take the event `close` | (ignored)
      """
    }
    #expect(report.trace.map(\.event.type) == ["resize", "event", "event"])
  }

  @Test
  func
    `a selector that matches nothing, several nodes, or a cells node fails the step by name`()
    async throws
  {
    let report = try await play(
      """
      app picker
      event role=dial select a
      event role=text select a
      event type=Text text="chosen a" select a
      """)

    assertInlineSnapshot(
      of: report.failures.map {
        "\($0.line) \($0.verb): \($0.message) | \($0.actual ?? "")"
      }
      .joined(separator: "\n"),
      as: .lines
    ) {
      """
      2 event: locator `role=dial` matches no node, so the event `select` has no receiver | (no node; types: TupleView, VStack, Chooser, ForEach, Text, Divider)
      3 event: locator `role=text` matches 4 nodes, all drawn as cells, and none a described view that takes the event `select` | root/index(0)/index(0)/body/index(0)/index(0)/id(a)/index(0), root/index(0)/index(0)/body/index(0)/index(0)/id(b)/index(0), root/index(0)/index(0)/body/index(0)/index(0)/id(c)/index(0), root/index(0)/index(2)
      4 event: `root/index(0)/index(2)` (Text) is drawn as cells, not as a described view, and takes no events, so the event `select` has no receiver | root/index(0)/index(2)
      """
    }
    #expect(report.trace.count == 1)
  }

  @Test
  func `a kind writes through a binding or calls an action, and apply is not called`()
    async throws
  {
    let model = Model()
    let switched = await ScenarioPlayer.run(
      try parse(
        """
        app switch
        event role=switch toggle
        expect text "dark true"
        event label=Dark toggle
        expect text "dark false"
        """),
      name: "t.scn", registry: registry(model))
    let clicked = await ScenarioPlayer.run(
      try parse(
        """
        app click
        event role=clicker click
        event label=Go click
        expect text "clicks 2"
        """),
      name: "t.scn", registry: registry(model))

    expectNoDifference(switched.failures, [])
    expectNoDifference(clicked.failures, [])
    #expect(model.isOn == false)
    #expect(model.clicks == 2)
    #expect(model.applied == 0)
  }

  @Test
  func `only described nodes are candidates, so a label a kind shows is no tie`()
    async throws
  {
    let report = await ScenarioPlayer.run(
      try parse(
        """
        app click
        event label=Go click
        expect node label=Go frame 0,0,2x1
        """),
      name: "t.scn", registry: registry(Model()))

    assertInlineSnapshot(
      of: report.failures.map { "\($0.line) \($0.verb): \($0.message)" }
        .joined(separator: "\n"),
      as: .lines
    ) {
      """
      3 expect node: locator `label="Go"` matches 2 nodes; add nth=
      """
    }
  }

  @Test
  func `a kind under a ZStack or a layout of the app's own takes the event`() async throws
  {
    let model = Model()
    for app in ["layered", "piled"] {
      let report = await ScenarioPlayer.run(
        try parse("app \(app)\nevent role=clicker click\nevent label=Go click"),
        name: "t.scn", registry: registry(model))
      expectNoDifference(report.failures, [])
    }

    #expect(model.clicks == 4)
    #expect(model.applied == 0)
  }

  @Test
  func `a kind drawn as cells fails the step with the reason and nothing happens`()
    async throws
  {
    let model = Model()
    var failures: [String] = []
    for app in ["cased", "dropped"] {
      let report = await ScenarioPlayer.run(
        try parse("app \(app)\nevent role=clicker click"),
        name: "t.scn", registry: registry(model))
      failures += report.failures.map { "\($0.line) \($0.verb): \($0.message)" }
    }

    assertInlineSnapshot(of: failures.joined(separator: "\n"), as: .lines) {
      """
      2 event: event `click` was not delivered: `root/index(0)/index(0)/index(0)/body/index(0)` is part of the cells `Casing` draws for itself, and takes no events
      2 event: event `click` was not delivered: `root/index(0)/index(0)/index(0)/index(1)` is not placed by the last layout, so it draws nothing and takes no events
      """
    }
    #expect(model.clicks == 0)
    #expect(model.applied == 0)
  }

  @Test
  func `a delivery that throws fails the step by name and is not a harness failure`()
    async throws
  {
    let model = Model()
    let report = await ScenarioPlayer.run(
      try parse(
        """
        app duplicate
        event role=clicker nth=0 click
        expect text "clicks 0"
        """),
      name: "t.scn", registry: registry(model))

    assertInlineSnapshot(
      of: report.failures.map { "\($0.line) \($0.verb): \($0.message)" }
        .joined(separator: "\n"),
      as: .lines
    ) {
      """
      2 event: event `click` was not delivered: the id of `root/index(0)/index(0)/index(0)/id(k)/index(0)` is shared by 2 nodes, so no event can tell which it is for (duplicate `ForEach` ids?)
      """
    }
    #expect(model.clicks == 0)
  }

  @Test
  func `an nth past the described matches says so and never names a described node`()
    async throws
  {
    let model = Model()
    let report = await ScenarioPlayer.run(
      try parse(
        """
        app saved
        event role=saver nth=1 press
        event label=Keep nth=2 press
        event text=Save nth=1 press
        event text=Save nth=0 press
        """),
      name: "t.scn", registry: registry(model))

    assertInlineSnapshot(
      of: report.failures.map { "\($0.line) \($0.verb): \($0.message)" }
        .joined(separator: "\n"),
      as: .lines
    ) {
      """
      2 event: nth=1 is past the 1 described nodes that match locator `role=saver`; nth counts described nodes for `event`
      3 event: nth=2 is past the 1 described nodes that match locator `label="Keep"`; nth counts described nodes for `event`
      4 event: nth=1 is past the 1 described nodes that match locator `text="Save"`; nth counts described nodes for `event`
      """
    }
    #expect(model.clicks == 1)
  }

  @Test
  func `a decimal value is traced in plain decimal form, never with an exponent`()
    async throws
  {
    let report = await ScenarioPlayer.run(
      try parse(
        """
        app click
        event role=clicker click 0.00001
        event role=clicker click 100000000000000000000.0
        event role=clicker click -0.000000123456
        event role=clicker click 1234.5
        """),
      name: "t.scn", registry: registry(Model()))

    expectNoDifference(report.failures, [])
    expectNoDifference(
      report.trace.compactMap(\.event.value),
      ["0.00001", "100000000000000000000.0", "-0.000000123456", "1234.5"])
  }
}
