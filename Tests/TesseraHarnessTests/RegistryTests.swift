import CustomDump
import InlineSnapshotTesting
import SnapshotTesting
import SnapshotTestingCustomDump
import TesseraTerminalCore
import Testing

@_spi(Kinds) @testable import TesseraHarness

@MainActor
struct ApplicationRegistryTests {
  private func duplicated() -> ApplicationRegistry {
    var registry = Fixtures.registry()
    registry.register("counter", viewports: [.mobile]) { CounterApp() }
    registry.register("stack", viewports: [.mobile]) { StackApp() }
    return registry
  }

  @Test
  func `lookup returns the registration's name, minimum, viewports and instant`() throws {
    let entry = try Fixtures.registry().entry(named: "counter")

    // A dump of the entry differs by platform: Linux prints a duration by its fields.
    #expect(entry.name == "counter")
    #expect(entry.minimum == TerminalSize(columns: 20, rows: 1))
    #expect(entry.viewports == [.desktop])
    #expect(entry.instant == .zero)
  }

  // MARK: An app read after steps

  private func registry(after steps: [String]) -> ApplicationRegistry {
    var registry = ApplicationRegistry()
    registry.register("counted", after: steps, viewports: [.desktop]) { CounterApp() }
    return registry
  }

  @Test
  func `a run and its replay take the steps of the registration once`() async throws {
    let registry = registry(after: ["key +", #"type "++""#])
    let scenario = try ScenarioParser.parse(
      "app counted\nexpect text \"Count: 3\"\nkey +\nexpect text \"Count: 4\"",
      file: "t.scn", knownApps: ["counted"])

    let report = await ScenarioPlayer.run(scenario, name: "t.scn", registry: registry)
    let replayed = await Replayer.replay(
      text: TraceFile.text(of: report.trace), file: "t.trace.jsonl", app: "counted",
      registry: registry)

    expectNoDifference(report.failures.map(\.message), [])
    expectNoDifference(report.trace.count, 5)
    expectNoDifference(replayed.failures.map(\.message), [])
  }

  @Test(arguments: [
    ("key x", "it changes nothing on the screen or in the focus"),
    ("wait 1s", "it changes nothing on the screen or in the focus"),
    (#"expect text "Count: 1""#, "it changes nothing on the screen or in the focus"),
    ("focus label=none", "locator `label=\"none\"` matches no node"),
    ("size 20x4", "a step is one statement of a scenario's body"),
    ("key +\nkey +", "a step is one statement of a scenario's body"),
    ("press +", "unknown statement `press`"),
  ])
  func `a step that cannot be played or changes nothing fails and names the app`(
    step: String, message: String
  ) async throws {
    let error = await #expect(throws: HostError.self) {
      try await registry(after: ["key +", step])
        .withHeadlessHost("counted", at: .desktop) { _ in }
    }

    let found = try #require(error?.message)
    #expect(found.hasPrefix("app `counted`, step `\(step)`: \(message)"), "\(found)")
  }

  @Test
  func `entries and names come back sorted by name`() throws {
    let names = try Fixtures.registry().names()

    assertInlineSnapshot(of: names, as: .customDump) {
      """
      [
        [0]: "counter",
        [1]: "event-log",
        [2]: "greedy",
        [3]: "main-actor-counter",
        [4]: "observed-counter",
        [5]: "stack",
        [6]: "workspace"
      ]
      """
    }
  }

  @Test
  func `a name that is not registered fails and lists the registered names`() {
    let error = #expect(throws: RegistryError.self) {
      try Fixtures.registry().entry(named: "ghost")
    }

    assertInlineSnapshot(of: error, as: .customDump) {
      """
      RegistryError.unknown(
        "ghost",
        accepted: [
          [0]: "counter",
          [1]: "event-log",
          [2]: "greedy",
          [3]: "main-actor-counter",
          [4]: "observed-counter",
          [5]: "stack",
          [6]: "workspace"
        ]
      )
      """
    }
    assertInlineSnapshot(of: error?.description, as: .lines) {
      """
      unknown app `ghost`; accepted: counter, event-log, greedy, main-actor-counter, observed-counter, stack, workspace
      """
    }
  }

  @Test
  func `registering a name twice does not fail at the registration site`() {
    let registry = duplicated()

    #expect(registry.entries.count == Fixtures.registry().entries.count + 2)
  }

  @Test
  func `a duplicate name fails every read of the registry, never last-wins`() {
    let registry = duplicated()
    let expected = RegistryError.duplicate(["counter", "stack"])

    #expect(throws: expected) { try registry.checkedEntries() }
    #expect(throws: expected) { try registry.names() }
    #expect(throws: expected) { try registry.entry(named: "counter") }
    #expect(throws: expected) { try registry.entry(named: "workspace") }
    #expect(
      expected.description == "applications registered more than once: `counter`, `stack`"
    )
  }

  @Test
  func `a duplicate name fails the scenario player with the harness verb`() async throws {
    let scenario = Scenario(app: "workspace")

    let report = await ScenarioPlayer.run(scenario, name: "t.scn", registry: duplicated())

    assertInlineSnapshot(of: report, as: .customDump) {
      """
      ScenarioReport(
        scenario: "t.scn",
        failures: [
          [0]: ScenarioFailure(
            line: 1,
            statement: "",
            verb: "harness",
            message: "applications registered more than once: `counter`, `stack`",
            expected: nil,
            actual: nil,
            screen: nil,
            rule: nil,
            node: nil
          )
        ],
        observations: [],
        recorded: [],
        seconds: [],
        trace: []
      )
      """
    }
  }

  @Test
  func `a registry with no applications lists nothing and finds nothing`() throws {
    let registry = ApplicationRegistry()

    #expect(try registry.names().isEmpty)
    #expect(throws: RegistryError.self) { try registry.entry(named: "any") }
  }
}

struct ViewportTests {
  @Test
  func `fixed viewports name their sizes and mobile has to be measured`() {
    let viewports: [Viewport] = [
      .desktop, .mobileScreen, .custom(TerminalSize(columns: 30, rows: 9)), .mobile,
    ]

    expectNoDifference(
      viewports.map(\.fixedSize),
      [
        TerminalSize(columns: 80, rows: 24),
        TerminalSize(columns: 40, rows: 16),
        TerminalSize(columns: 30, rows: 9),
        nil,
      ]
    )
  }

  @Test
  func `viewports are hashable and spell themselves the way a scenario header does`() {
    let viewports: Set<Viewport> = [
      .desktop, .mobile, .mobileScreen, .custom(TerminalSize(columns: 30, rows: 9)),
    ]

    expectNoDifference(
      viewports.map(\.name).sorted(), ["30x9", "desktop", "mobile", "mobileScreen"])
  }
}
