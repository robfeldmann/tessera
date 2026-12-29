import CustomDump
import InlineSnapshotTesting
import SnapshotTestingCustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness

// MARK: Ticking views

/// Beats every 80ms for as long as it is in sight, and shows how many beats have passed.
private struct Beats: DescribedView {
  var viewDescription: ViewDescription { ViewDescription(role: "label", label: "beats") }
  var body: some View {
    EnvironmentReader { environment in
      TextRows("beat \(Int(environment.now / .milliseconds(80)))")
    }
  }
  func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    .every(.milliseconds(80))
  }
}

/// Grows by a mark every 100ms until 300ms. It starts with one cell drawn, as a view with no
/// cell in sight asks for nothing.
private struct Growth: DescribedView {
  var viewDescription: ViewDescription { ViewDescription(role: "label", label: "growth") }
  var body: some View {
    EnvironmentReader { environment in
      TextRows(
        "g"
          + String(
            repeating: "#", count: min(3, Int(environment.now / .milliseconds(100)))))
    }
  }
  func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    .every(.milliseconds(100), until: .milliseconds(300))
  }
}

/// Shows for one second from when it appeared, then says it is over.
private struct Notice: Equatable, StatefulView {
  struct Shown: Equatable {
    var since: Duration?
    var isOver = false
  }
  var viewState = Shown()
  var viewDescription: ViewDescription { ViewDescription(role: "notice") }
  var body: some View { TextRows(viewState.isOver ? "over" : "shown") }

  func reconcile(
    _ state: inout Shown, isFocused: Bool, in environment: EnvironmentValues
  ) {
    let since = state.since ?? environment.now
    state = Shown(since: since, isOver: environment.now >= since + .seconds(1))
  }

  func tickRequirement(state: Shown, in environment: EnvironmentValues) -> TickRequirement
  {
    state.isOver ? .none : state.since.map { .at($0 + .seconds(1)) } ?? .none
  }
}

/// Always asks for one more instant, a second from now.
private struct Restless: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "label", label: "restless")
  }
  var body: some View { TextRows("restless") }
  func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    .at(environment.now + .seconds(1))
  }
}

/// Beats every 100ms until 1s, and ends its application at 200ms.
private struct Fuse: DescribedView {
  let app: FuseApp
  var viewDescription: ViewDescription { ViewDescription(role: "label", label: "fuse") }
  var body: some View {
    EnvironmentReader { environment in
      text(at: environment.now)
    }
  }
  func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
    .every(.milliseconds(100), until: .seconds(1))
  }
  private func text(at time: Duration) -> TextRows {
    MainActor.assumeIsolated { app.burn(until: time) }
    return TextRows("burning")
  }
}

@MainActor
private final class FuseApp: @MainActor Application {
  private(set) var isFinished = false
  var body: some View { Fuse(app: self) }

  func apply(_ event: InputEvent) {}

  func burn(until time: Duration) {
    isFinished = time >= .milliseconds(200)
  }
}

private final class ClockApp<Content: View>: Application {
  private let content: Content

  var body: some View { content }

  init(_ content: Content) {
    self.content = content
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
struct ScenarioClockTests {
  private static var growth: some View {
    VStack(alignment: .leading, spacing: 0) {
      Beats()
      Growth()
    }
  }

  private static func registry() -> ApplicationRegistry {
    var registry = ApplicationRegistry()
    registry.register("beats", viewports: [.desktop]) { ClockApp(Beats()) }
    registry.register("fuse", viewports: [.desktop]) { FuseApp() }
    registry.register("growth", viewports: [.desktop]) { ClockApp(Self.growth) }
    registry.register("later", at: .milliseconds(250), viewports: [.desktop]) {
      ClockApp(Self.growth)
    }
    registry.register("notice", viewports: [.desktop]) { ClockApp(Notice()) }
    registry.register("restless", viewports: [.desktop]) { ClockApp(Restless()) }
    registry.register("still", viewports: [.desktop]) { ClockApp(TextRows("still")) }
    return registry
  }

  private func play(_ source: String) async throws -> ScenarioReport {
    let scenario = try ScenarioParser.parse(
      source, file: "t.scn",
      knownApps: ["beats", "fuse", "growth", "later", "notice", "restless", "still"])
    return await ScenarioPlayer.run(scenario, name: "t.scn", registry: Self.registry())
  }

  /// One line for each step: what it delivered, whether it drew, and what it rendered.
  private func steps(_ records: [TraceRecord]) -> [String] {
    records.map { record in
      "\(record.event.summary): \(record.drew ? "drew" : "no frame"), "
        + "renders \(record.cost.renders)"
    }
  }

  private func failures(_ report: ScenarioReport) -> [String] {
    report.failures.map {
      "\($0.line) \($0.verb): \($0.message) [\($0.expected ?? "")] [\($0.actual ?? "")]"
    }
  }

  private func replay(_ records: [TraceRecord], app: String) async -> ScenarioReport {
    await Replayer.replay(
      text: TraceFile.text(of: records), file: "run.trace.jsonl", app: app,
      registry: Self.registry())
  }

  // MARK: wait

  @Test
  func `wait takes one step to each beat and one to its end`() async throws {
    let report = try await play(
      "app beats\nwait 200ms\nexpect text \"beat 2\"\nwait 120ms\nexpect text \"beat 4\"")

    expectNoDifference(failures(report), [])
    assertInlineSnapshot(of: steps(report.trace), as: .customDump) {
      """
      [
        [0]: "resize 80x24: drew, renders 1",
        [1]: "tick @ 80ms: drew, renders 1",
        [2]: "tick @ 160ms: drew, renders 1",
        [3]: "tick @ 200ms: no frame, renders 0",
        [4]: "tick @ 240ms: drew, renders 1",
        [5]: "tick @ 320ms: drew, renders 1"
      ]
      """
    }
  }

  @Test
  func `expect cost reads the last step of a wait`() async throws {
    let report = try await play(
      """
      app beats
      wait 80ms
      expect cost renders<=0
      wait 40ms
      expect cost renders<=0 bytes<=0
      """)

    expectNoDifference(report.failures.map(\.line), [3])
  }

  @Test
  func `a lower cost bound fails a step that drew nothing`() async throws {
    let report = try await play(
      """
      app beats
      wait 80ms
      expect cost bytes>=1
      wait 40ms
      expect cost bytes>=1
      """)

    expectNoDifference(report.failures.map(\.line), [5])
  }

  @Test
  func `a wait plays the same bytes each time it is run`() async throws {
    let source = "app growth\nwait 500ms\nshot end"

    let first = try await play(source)
    let second = try await play(source)

    expectNoDifference(TraceFile.text(of: first.trace), TraceFile.text(of: second.trace))
    expectNoDifference(first.observations, second.observations)
  }

  @Test
  func `the trace of a wait replays to the same frames`() async throws {
    let report = try await play("app growth\nwait 500ms")

    let replayed = await replay(report.trace, app: "growth")

    expectNoDifference(failures(replayed), [])
    expectNoDifference(replayed.observations.last?.lines.prefix(2), ["beat 6", "g###"])
  }

  // MARK: An app read at an instant

  @Test
  func `a run of an app read at an instant steps there from zero`() async throws {
    let report = try await play("app later\nexpect text \"beat 3\"\nwait 70ms")

    expectNoDifference(failures(report), [])
    assertInlineSnapshot(of: steps(report.trace), as: .customDump) {
      """
      [
        [0]: "resize 80x24: drew, renders 2",
        [1]: "tick @ 80ms: drew, renders 2",
        [2]: "tick @ 100ms: drew, renders 2",
        [3]: "tick @ 160ms: drew, renders 2",
        [4]: "tick @ 200ms: drew, renders 2",
        [5]: "tick @ 240ms: drew, renders 2",
        [6]: "tick @ 250ms: no frame, renders 0",
        [7]: "tick @ 300ms: drew, renders 2",
        [8]: "tick @ 320ms: drew, renders 2"
      ]
      """
    }
  }

  @Test
  func `the trace of an app read at an instant replays to the same frames`() async throws
  {
    let report = try await play("app later\nwait 100ms")

    let replayed = await replay(report.trace, app: "later")

    expectNoDifference(failures(replayed), [])
    expectNoDifference(replayed.observations.last?.lines.prefix(2), ["beat 4", "g###"])
  }

  // MARK: An app that finishes

  @Test(arguments: ["wait 500ms", "settle"])
  func `a tick that finishes the application ends the statement that moved the clock`(
    statement: String
  ) async throws {
    let report = try await play("app fuse\n\(statement)\nexpect text \"burning\"")

    expectNoDifference(
      failures(report),
      [
        "3 expect text: the application finished at line 2 (`\(statement)`), and in a "
          + "terminal nothing after it runs [] []"
      ])
    expectNoDifference(
      report.trace.dropFirst().map(\.event.at), [100_000_000, 200_000_000])
    let replayed = await replay(report.trace, app: "fuse")
    expectNoDifference(failures(replayed), [])
  }

  @Test
  func `a pointer time does not move the views' clock`() async throws {
    let report = try await play(
      """
      app notice
      click 0,0 at 5s
      expect text "shown"
      expect ticks at 1s
      wait 1s
      expect text "over"
      expect ticks none
      """)

    expectNoDifference(failures(report), [])
  }

  @Test
  func `a step of a live session moves the clock again on replay`() async throws {
    var records: [TraceRecord] = []
    try await Self.registry().withHeadlessHost("notice", at: .desktop) { host in
      let key = InputEvent.key(Key(code: .character("x")))
      try await host.send(
        key, at: .seconds(2), queued: [], queuedAt: [], advancesClock: true)
      records = host.records
    }

    expectNoDifference(records.map(\.advancesClock), [nil, true])
    let replayed = await replay(records, app: "notice")
    expectNoDifference(failures(replayed), [])
    expectNoDifference(replayed.observations.last?.lines.first, "over")
  }

  // MARK: settle

  @Test
  func `settle stops when the last tick that comes to an end has passed`() async throws {
    let report = try await play(
      "app growth\nsettle\nexpect text \"g###\"\nexpect ticks every 80ms")

    expectNoDifference(failures(report), [])
    expectNoDifference(
      report.trace.map(\.event.summary).dropFirst(),
      [
        "tick @ 80ms", "tick @ 100ms", "tick @ 160ms", "tick @ 200ms", "tick @ 240ms",
        "tick @ 300ms",
      ])
  }

  @Test
  func `settle takes no step when nothing asks for a tick that ends`() async throws {
    let still = try await play("app still\nsettle")
    let beats = try await play("app beats\nsettle")

    expectNoDifference(failures(still) + failures(beats), [])
    expectNoDifference([still.trace.count, beats.trace.count], [1, 1])
  }

  @Test
  func `settle fails after a minute of the clock`() async throws {
    let report = try await play("app restless\nsettle")

    expectNoDifference(report.trace.count, 61)
    assertInlineSnapshot(of: failures(report), as: .customDump) {
      """
      [
        [0]: "2 settle: the views did not settle within 60s of the clock: a view still asks for a tick that comes to an end [no tick that comes to an end] [at 61000ms]"
      ]
      """
    }
  }

  // MARK: expect ticks

  @Test
  func `expect ticks names the earliest tick asked for`() async throws {
    let report = try await play(
      "app growth\nexpect ticks every 80ms\nwait 80ms\nexpect ticks every 100ms")

    expectNoDifference(failures(report), [])
  }

  @Test
  func `expect ticks says what is asked for instead`() async throws {
    let sources = [
      "app beats\nexpect ticks none",
      "app growth\nexpect ticks every 100ms",
      "app notice\nexpect ticks every 1s",
      "app still\nexpect ticks at 1s",
    ]
    var found: [String] = []
    for source in sources {
      found += try await failures(play(source))
    }

    assertInlineSnapshot(of: found, as: .customDump) {
      """
      [
        [0]: "2 expect ticks: a view asks for a tick at 0ms on the clock [none] [every 80ms]",
        [1]: "2 expect ticks: the earliest tick asked for at 0ms on the clock is not `every 100ms` [every 100ms] [every 80ms]",
        [2]: "2 expect ticks: the earliest tick asked for at 0ms on the clock is not `every 1000ms` [every 1000ms] [at 1000ms]",
        [3]: "2 expect ticks: no view asks for a tick at 0ms on the clock [at 1000ms] [none]"
      ]
      """
    }
  }

  // MARK: Parsing

  @Test
  func `a bad time statement says how to write it`() {
    let statements = [
      "wait", "wait 80ms 2s", "wait 1.5s", "wait 80", "wait 0ms", "wait 90000s",
      "settle 2s", "expect ticks", "expect ticks every", "expect ticks sometimes 80ms",
      "expect ticks none 80ms", "expect ticks at soon",
    ]
    let messages = statements.map { statement in
      let error = #expect(throws: ScenarioParseError.self) {
        try ScenarioParser.parse(
          "app still\n\(statement)", file: "t.scn", knownApps: ["still"])
      }
      return "\(statement) => \(error?.message ?? "")"
    }

    assertInlineSnapshot(of: messages, as: .customDump) {
      """
      [
        [0]: "wait => usage: wait DURATION (e.g. wait 80ms or wait 2s)",
        [1]: "wait 80ms 2s => usage: wait DURATION (e.g. wait 80ms or wait 2s)",
        [2]: "wait 1.5s => bad duration `1.5s`; expected a whole number of milliseconds or seconds, such as 80ms or 2s",
        [3]: "wait 80 => bad duration `80`; expected a whole number of milliseconds or seconds, such as 80ms or 2s",
        [4]: "wait 0ms => a duration is at least 1ms, got `0ms`",
        [5]: "wait 90000s => a duration is at most 86400s (a day), got `90000s`",
        [6]: "settle 2s => usage: settle (it takes no argument; `wait DURATION` waits a set time)",
        [7]: "expect ticks => usage: expect ticks none | expect ticks every DURATION | expect ticks at DURATION (e.g. expect ticks every 80ms)",
        [8]: "expect ticks every => usage: expect ticks none | expect ticks every DURATION | expect ticks at DURATION (e.g. expect ticks every 80ms)",
        [9]: "expect ticks sometimes 80ms => usage: expect ticks none | expect ticks every DURATION | expect ticks at DURATION (e.g. expect ticks every 80ms)",
        [10]: "expect ticks none 80ms => usage: expect ticks none | expect ticks every DURATION | expect ticks at DURATION (e.g. expect ticks every 80ms)",
        [11]: "expect ticks at soon => bad duration `soon`; expected a whole number of milliseconds or seconds, such as 80ms or 2s"
      ]
      """
    }
  }
}
