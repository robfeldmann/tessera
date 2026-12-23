import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// A scenario cannot say that the program ended, so these say which ways off the settings
/// form end it.
@MainActor
struct SettingsDemoTests {
  nonisolated private static let escape = InputEvent.key(Key(code: .escape))
  nonisolated private static let enter = InputEvent.key(Key(code: .enter))
  nonisolated private static let tab = InputEvent.key(Key(code: .tab))
  nonisolated private static let letter = InputEvent.key(Key(code: .character("x")))
  nonisolated private static let discard = InputEvent.key(
    Key(code: .character("d"), modifiers: .control))

  /// Whether the program has ended after each of `events`.
  private func ends(after events: [InputEvent]) async throws -> [Bool] {
    var ends: [Bool] = []
    try await Demos.registry().withHeadlessHost("settings", at: .desktop) { host in
      for event in events {
        try await host.send(event)
        ends.append(host.isFinished)
      }
    }
    return ends
  }

  @Test
  func `Escape ends the program at once when nothing is unsaved`() async throws {
    #expect(try await ends(after: [Self.escape]) == [true])
  }

  @Test(arguments: [discard, enter])
  func `with a change it ends only once the changes are discarded or saved`(
    _ answer: InputEvent
  ) async throws {
    let ends = try await ends(after: [Self.letter, Self.escape, answer])
    #expect(ends == [false, false, true])
  }

  @Test
  func `Escape on the question goes on editing`() async throws {
    let ends = try await ends(after: [Self.letter, Self.escape, Self.escape])
    #expect(ends == [false, false, false])
  }

  @Test
  func `saving to leave with a wrong field goes on editing`() async throws {
    let retries = [Self.tab, Self.tab, Self.tab, Self.letter]
    let ends = try await ends(after: retries + [Self.escape, Self.enter])
    #expect(ends.allSatisfy { !$0 })
  }
}
