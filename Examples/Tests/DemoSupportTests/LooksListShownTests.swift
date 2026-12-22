import DemoSupport
import Foundation
import TesseraHarness
import Testing

/// `expect node SEL visible` and `expect node SEL clipped` on the list of picks the looks
/// program draws, where the first rows fit the screen and the last do not.
@MainActor
struct LooksListShownTests {
  private let header = """
    app looks/test-list
    size 80x24
    term colors=256 theme=dark
    key b
    key a
    type "nnnnnnnnnnnnnnnnnnnnn"
    key a

    """

  /// The failures of the scenario the header and `statements` make, as `line: message`.
  private func failures(_ statements: String) async throws -> [String] {
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("looks-shown-\(UUID().uuidString)")
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: directory) }
    let file = directory.appendingPathComponent("list.scn")
    try (header + statements).write(to: file, atomically: true, encoding: .utf8)

    let reports = await ScenarioRunner(registry: Demos.registry()).run(file.path)
    return reports.flatMap(\.failures).map { "\($0.line): \($0.message)" }
  }

  @Test
  func `a row in the screen is visible, and a row below its bottom edge is clipped`()
    async throws
  {
    let found = try await failures(
      """
      expect node id=listSample1 visible
      expect node id=listSample20 clipped
      """)

    #expect(found.isEmpty)
  }

  @Test
  func
    `a row in the screen is not clipped, and a row below its bottom edge is not visible`()
    async throws
  {
    let found = try await failures(
      """
      expect node id=listSample1 clipped
      expect node id=listSample20 visible
      """)

    #expect(
      found == [
        "8: the clip of `id=listSample1` does not cut its frame",
        "9: `id=listSample20` shows no cell",
      ])
  }
}
