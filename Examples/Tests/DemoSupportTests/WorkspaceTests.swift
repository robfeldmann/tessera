import CustomDump
import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// A program that reads its own keys: its letters, and the scroll keys of a view it holds.
@MainActor
struct WorkspaceTests {
  /// `Tests/WorkspaceScenarios`, two components up from this file, split at either separator
  /// so a Windows path works.
  private static let scenarios: String = {
    var parts = #filePath.split(omittingEmptySubsequences: false) { "/\\".contains($0) }
    parts.removeLast(2)
    return (parts + ["WorkspaceScenarios"]).joined(separator: "/")
  }()

  @Test(arguments: ["compact", "desktop", "input", "scroll-keys"])
  func `the workspace plays its scenario`(name: String) async {
    let reports = await ScenarioRunner(registry: Workspace.registry())
      .run("\(Self.scenarios)/\(name).scn")

    expectNoDifference(reports.map(\.passed), [true])
    expectNoDifference(reports.flatMap(\.failures), [])
  }

  @Test
  func `the workspace types the letters its catalogue could scroll by`() async throws {
    let line = TypedLine()
    try await Workspace.registry().withHeadlessHost("workspace", at: .desktop) { host in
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
