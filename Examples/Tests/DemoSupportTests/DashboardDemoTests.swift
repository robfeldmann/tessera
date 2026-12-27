import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// The deploy dashboard's model, driven by keys through a headless host and read back
/// from the screen.
@MainActor
struct DashboardDemoTests {
  private static let app = "deploy-dashboard"

  private func key(_ character: Character) -> InputEvent {
    .key(Key(code: .character(character)))
  }

  private func screen(after events: [InputEvent]) async throws -> [String] {
    let rows = ScreenRows()
    try await Demos.registry().withHeadlessHost(Self.app, at: .desktop) { host in
      for event in events {
        try await host.send(event)
      }
      rows.value = host.screenRows
    }
    return rows.value
  }

  private func contains(_ rows: [String], _ text: String) -> Bool {
    rows.contains { $0.contains(text) }
  }

  @Test
  func `escape cancels a promotion and leaves the canary where it was`() async throws {
    let cancelled = try await screen(after: [key("p"), .key(Key(code: .escape))])
    #expect(contains(cancelled, "canary running"))
    #expect(!contains(cancelled, "canary at 50%"))
  }

  @Test
  func `q quits`() async throws {
    try await Demos.registry().withHeadlessHost(Self.app, at: .desktop) { host in
      try await host.send(key("q"))
      #expect(host.isFinished)
    }
  }
}

/// The rows a host's screen showed, kept past the host's closure.
@MainActor
private final class ScreenRows {
  var value: [String] = []
}
