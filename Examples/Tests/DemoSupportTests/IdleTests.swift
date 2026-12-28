import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraCore
@testable import TesseraHarness

/// An application left alone wakes only to change its screen.
///
/// Each run starts the application at its narrowest viewport, sends it no input, and moves
/// the harness's clock from one instant its views ask for to the next, for a second at the
/// start and for a second after a minute, by when what the application had to do is done. A
/// wake-up after which every cell looks as it did is wasted. One a second is allowed: a clock
/// that beats twice for each second it shows and the last beat of a schedule stay within it,
/// and a view that polls several times a second does not.
///
/// Waste that begins only after input, or that only a wider layout has, is not seen.
@MainActor
struct IdleTests {
  private static let allowedWaste = 1
  private static let settled = Duration.seconds(60)

  /// In colour, since some motion changes nothing else.
  private static let terminal = TerminalProfile(colors: .truecolor, theme: .dark)

  /// A sentence for each application of `registry` that wastes more wake-ups than are
  /// allowed.
  private static func faults(in registry: ApplicationRegistry) async throws -> [String] {
    let log = FaultLog()
    for entry in try registry.checkedEntries() {
      // A demo lists its viewports from the widest to the narrowest.
      let viewport = try #require(entry.viewports.last)
      let name = entry.name
      try await registry.withHeadlessHost(name, at: viewport, terminal: terminal) {
        if let fault = try await fault(of: $0) {
          log.faults.append("\(name) at \(viewport.name) \(fault)")
        }
      }
    }
    return log.faults
  }

  /// What is wrong in the first second of `host`, or else in the second after a minute.
  private static func fault(of host: any ScenarioHost) async throws -> String? {
    if let fault = try await secondFault(of: host) {
      return fault
    }
    guard !host.isFinished, host.nextTick != nil else {
      return nil
    }
    try await host.advance(to: settled)
    return try await secondFault(of: host)
  }

  /// Lets the clock of `host` run for a second, and says what is wrong when too many
  /// wake-ups are wasted.
  private static func secondFault(of host: any ScenarioHost) async throws -> String? {
    let start = host.time
    let end = start + .seconds(1)
    var screen = host.screen
    var wakes = 0
    var changes = 0
    var asked: [String] = []
    while !host.isFinished, let tick = host.nextTick, tick <= end {
      let requirements = host.tickRequirements
      try await host.advance(to: tick)
      let next = host.screen
      wakes += 1
      if next == screen {
        asked = requirements.map(text)
      } else {
        changes += 1
      }
      screen = next
    }
    guard wakes - changes > allowedWaste else {
      return nil
    }
    return """
      woke \(wakes) times in the second after \(start) with no input, and \(changes) of \
      them changed the screen. Its views ask for: \(asked.joined(separator: ", "))
      """
  }

  private static func text(of requirement: TickRequirement) -> String {
    switch requirement {
    case .at(let instant): "once at \(instant)"
    case .every(let interval, until: nil): "every \(interval)"
    case .every(let interval, until: let end?): "every \(interval) until \(end)"
    case .none: "nothing"
    }
  }

  @Test
  func `no demo keeps waking while its screen stays the same`() async throws {
    for fault in try await Self.faults(in: Demos.registry()) {
      Issue.record("\(fault)")
    }
  }

  @Test
  func `an app that beats while its screen stays the same is named with its numbers`()
    async throws
  {
    var registry = ApplicationRegistry()
    registry.register("polling", viewports: [.mobile]) {
      BeatingApp(every: .milliseconds(100)) { "\($0.components.seconds / 60) min" }
    }

    #expect(
      try await Self.faults(in: registry) == [
        """
        polling at mobile woke 10 times in the second after 0.0 seconds with no input, and 0 \
        of them changed the screen. Its views ask for: every 0.1 seconds
        """
      ])
  }

  @Test
  func `an app that beats on after its screen has settled is named`() async throws {
    var registry = ApplicationRegistry()
    registry.register("settling", viewports: [.mobile]) {
      BeatingApp(every: .milliseconds(100)) { "\(min($0, .seconds(5)))" }
    }

    #expect(
      try await Self.faults(in: registry) == [
        """
        settling at mobile woke 10 times in the second after 60.0 seconds with no input, and \
        0 of them changed the screen. Its views ask for: every 0.1 seconds
        """
      ])
  }

  @Test
  func `an app may beat as fast as its screen changes`() async throws {
    var registry = ApplicationRegistry()
    registry.register("moving", viewports: [.mobile]) {
      BeatingApp(every: .milliseconds(20)) { "\($0)" }
    }

    #expect(try await Self.faults(in: registry).isEmpty)
  }
}

@MainActor
private final class FaultLog {
  var faults: [String] = []
}

/// A line of text written anew at each beat.
private final class BeatingApp: @MainActor Application {
  private let interval: Duration
  private let line: (Duration) -> String
  let isFinished = false

  var body: some View {
    TimelineView(.every(interval)) { [line] context in
      Text(line(context.now))
    }
  }

  init(every interval: Duration, line: @escaping (Duration) -> String) {
    self.interval = interval
    self.line = line
  }

  func apply(_ event: InputEvent) {}
}
