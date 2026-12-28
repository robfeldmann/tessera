import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraCore
@testable import TesseraHarness

/// An application left alone wakes only to change its screen.
///
/// Each run starts the application, sends it no input, and moves the harness's clock from
/// one instant its views ask for to the next, for two seconds of the application's time. A
/// wake-up after which every cell looks as it did is wasted. One a second is allowed: a clock
/// that beats twice for each second it shows and the last beat of a schedule stay within it,
/// and a view that polls several times a second does not.
@MainActor
struct IdleTests {
  private static let seconds = 2
  private static let allowedWaste = seconds

  /// In colour, since some motion changes nothing else.
  private static let terminal = TerminalProfile(colors: .truecolor, theme: .dark)

  /// A sentence for each application and viewport of `registry` that wastes more wake-ups
  /// than are allowed.
  private static func faults(in registry: ApplicationRegistry) async throws -> [String] {
    let log = FaultLog()
    for entry in try registry.checkedEntries() {
      for viewport in entry.viewports {
        let name = entry.name
        try await registry.withHeadlessHost(name, at: viewport, terminal: terminal) {
          if let fault = try await fault(of: $0) {
            log.faults.append("\(name) at \(viewport.name) \(fault)")
          }
        }
      }
    }
    return log.faults
  }

  /// Lets the clock of `host` run, and says what is wrong when too many wake-ups are wasted.
  private static func fault(of host: any ScenarioHost) async throws -> String? {
    let end = host.time + .seconds(seconds)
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
      woke \(wakes) times in \(seconds) seconds with no input, and \(changes) of them changed \
      the screen. Its views ask for: \(asked.joined(separator: ", "))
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
        polling at mobile woke 20 times in 2 seconds with no input, and 0 of them changed the \
        screen. Its views ask for: every 0.1 seconds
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
