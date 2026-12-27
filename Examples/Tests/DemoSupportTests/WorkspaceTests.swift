import CustomDump
import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

@MainActor
struct WorkspaceTests {
  @Test
  func `the workspace types the letters its catalogue could scroll by`() async throws {
    let line = TypedLine()
    try await Demos.registry().withHeadlessHost("workspace", at: .desktop) { host in
      for character in "jkGg" {
        try await host.send(.key(Key(code: .character(character))))
      }
      line.value = host.screenRows.compactMap { row in
        row.firstMatch(of: #/Typed: [a-zG]*/#).map { String($0.output) }
      }
    }

    expectNoDifference(line.value, ["Typed: jkGg"])
  }
}

/// What the screen said was typed, kept past the host's closure.
@MainActor
private final class TypedLine {
  var value: [String] = []
}
