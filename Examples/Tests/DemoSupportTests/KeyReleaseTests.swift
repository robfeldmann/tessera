import CustomDump
import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// A terminal with the Kitty keyboard protocol reports a key's release, which a program
/// does not take for a second press.
@MainActor
struct KeyReleaseTests {
  @Test
  func `the workspace types a letter once for its press and its release`() async throws {
    let rows = ScreenRows()
    try await Workspace.registry().withHeadlessHost("workspace", at: .desktop) { host in
      try await host.send(.key(Key(code: .character("a"))))
      try await host.send(.key(Key(code: .character("a"), kind: .release)))
      rows.value = host.screenRows
    }

    let typed = rows.value.compactMap { row in
      row.firstMatch(of: #/Typed: a*/#).map { String($0.output) }
    }
    expectNoDifference(typed, ["Typed: a"])
  }
}

/// The rows a host's screen showed, kept past the host's closure.
@MainActor
private final class ScreenRows {
  var value: [String] = []
}
