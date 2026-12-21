import CustomDump
import DemoSupport
import TesseraHarness
import Testing

/// Scenarios from the corpus run through the Swift entry point an app author's own tests use.
///
/// CI runs the whole corpus with `tessera run --repeat 2 Examples/Scenarios`, which checks
/// every scenario against its goldens on both runs and fails one whose second run differs.
/// These tests run a few scenarios, one per demo they cover, to prove the same guarantees
/// hold for `ScenarioRunner` called from a test.
@MainActor
struct ScenarioCorpusTests {
  /// `Examples/Scenarios`, found from this file's own path: three components up (the file,
  /// `DemoSupportTests`, and `Tests`), split at either separator so a Windows path works.
  private static let corpus: String = {
    var parts = #filePath.split(omittingEmptySubsequences: false) { "/\\".contains($0) }
    parts.removeLast(3)
    return (parts + ["Scenarios"]).joined(separator: "/")
  }()

  /// Runs a counter, a workspace, and a looks page, each with committed goldens.
  private static func runSample(_ runner: ScenarioRunner) async -> [ScenarioReport] {
    await runner.run(
      corpus + "/counter-basics.scn", corpus + "/looks-relaunch-desktop.scn",
      corpus + "/workspace-desktop.scn")
  }

  @Test
  func `scenarios from the corpus pass against their committed goldens`() async {
    let reports = await Self.runSample(ScenarioRunner(registry: Demos.registry()))

    expectNoDifference(reports.filter { !$0.passed }, [])
    #expect(reports.count == 3)
  }

  @Test
  func `two runs of scenarios from the corpus produce the same bytes`() async {
    let runner = ScenarioRunner(registry: Demos.registry())

    let first = await Self.runSample(runner).map(\.json)
    let second = await Self.runSample(runner).map(\.json)

    expectNoDifference(first, second)
    #expect(first.count == 3)
  }
}
