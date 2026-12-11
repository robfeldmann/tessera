import Foundation
import Testing

@testable import TesseraHarness

/// A repository in a temporary directory: a design page, and the files that may pin it.
private struct Repository {
  static let pageText = """
    ---
    status: implemented
    ---

    ```wireframe 4x1 id=one
    one
    ```

    ```wireframe 4x1
    two
    ```
    """

  let root: URL

  var page: String { root.appendingPathComponent("docs/design/kinds/row.md").path }

  init(status: String = "implemented") throws {
    root = FileManager.default.temporaryDirectory
      .appendingPathComponent("conform-\(UUID().uuidString)").resolvingSymlinksInPath()
    try write(
      "docs/design/kinds/row.md",
      Self.pageText.replacingOccurrences(of: "implemented", with: status))
  }

  func write(_ path: String, _ text: String) throws {
    let file = root.appendingPathComponent(path)
    try FileManager.default.createDirectory(
      at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
    try text.write(to: file, atomically: true, encoding: .utf8)
  }

  func report(pages: [String] = [], scenarios: String? = nil) -> Conformance {
    Conformance.report(
      pages: pages.isEmpty ? [page] : pages, pins: [root.path],
      scenarios: scenarios.map { root.appendingPathComponent($0).path },
      knownApps: ["verdict"])
  }
}

struct ConformanceTests {
  private let scenarioHeader = "app verdict\nsize 8x2\n"

  /// The call that pins a fence of the page, spelled so this file does not pin it itself.
  private func call(_ fence: String) -> String {
    "Wireframe" + ".fence(\"docs/design/kinds/row.md\", \"\(fence)\")"
  }

  @Test
  func `a page with a held fence fails until scenarios pin every fence`() throws {
    let repository = try Repository()

    let held = repository.report()
    #expect(held.exitCode == 1)
    #expect(held.pages.first?.held == ["one", "1"])

    try repository.write(
      "Examples/Scenarios/a.scn",
      scenarioHeader
        + "expect wireframe docs/design/kinds/row.md one\n"
        + "expect wireframe docs/design/kinds/row.md 1\n")
    let pinned = repository.report()
    #expect(pinned.exitCode == 0)
    #expect(pinned.pages.first?.pinned == ["one", "1"])
    #expect(pinned.pages.first?.fences.first?.pinnedBy.count == 1)
  }

  @Test
  func `a pin that names a fence the page lacks is dangling and fails`() throws {
    let repository = try Repository(status: "wireframed")
    try repository.write(
      "Examples/Scenarios/a.scn",
      scenarioHeader + "expect wireframe docs/design/kinds/row.md ghost\n")

    let report = repository.report()

    #expect(report.exitCode == 1)
    #expect(report.dangling.map(\.fence) == ["ghost"])
    #expect(report.dangling.first?.line == 3)
    #expect(report.text.contains("has no fence `ghost`"))
  }

  @Test
  func `a call in a comment pins nothing and a call in code pins`() throws {
    let repository = try Repository()
    try repository.write(
      "Tests/CommentedTests.swift",
      """
      // try \(call("one"))
      /// try \(call("1"))
        let unused = 0 // \(call("1"))
      """)
    #expect(repository.report().pages.first?.pinned.isEmpty == true)

    try repository.write(
      "Tests/RowTests.swift",
      """
      let fence = try \(call("one"))
      """)
    let report = repository.report()
    #expect(report.pages.first?.pinned == ["one"])
    #expect(report.pages.first?.fences.first?.pinnedBy.count == 1)
  }

  @Test
  func `a scenario that does not parse is an error and pins nothing`() throws {
    let repository = try Repository(status: "wireframed")
    try repository.write(
      "Examples/Scenarios/never.scn",
      "app nope\nexpect wireframe docs/design/kinds/row.md 1\n")

    let report = repository.report()

    #expect(report.exitCode == 1)
    #expect(report.pages.first?.pinned.isEmpty == true)
    #expect(report.unreadable.map(\.line) == [1])
    #expect(report.unreadable.first?.message.contains("unknown app `nope`") == true)
  }

  @Test
  func `a pin matches its page whether the page is given absolute or from elsewhere`()
    throws
  {
    let repository = try Repository()
    try repository.write(
      "Tests/Nested/RowTests.swift",
      """
      let fence = try \(call("one"))
      """)
    try repository.write(
      "Examples/Scenarios/a.scn",
      scenarioHeader + "expect wireframe ./docs/design/kinds/../kinds/row.md 1\n")
    let roundabout = repository.root.path + "/docs/design/../design/kinds/./row.md"

    let report = repository.report(pages: [roundabout])

    #expect(report.exitCode == 0)
    #expect(report.pages.first?.pinned == ["one", "1"])
  }

  @Test
  func `the JSON form always has the id and status keys`() throws {
    let repository = try Repository()
    let page = try repository.write(
      "docs/design/kinds/plain.md", "```wireframe 4x1\nx\n```\n")
    _ = page

    let json = HarnessCLI.encode(
      repository.report(
        pages: [repository.root.appendingPathComponent("docs/design/kinds/plain.md").path]
      ))

    #expect(json.contains("\"id\":null"))
    #expect(json.contains("\"status\":null"))
    #expect(json.contains("\"unreadable\":[]"))
  }

  @Test
  func `scenarios outside the named corpus pin nothing`() throws {
    let repository = try Repository()
    try repository.write(
      "spikes/never-run.scn",
      scenarioHeader + "expect wireframe docs/design/kinds/row.md one\n")
    try repository.write("spikes/broken.scn", "app nope\n")
    try repository.write(
      "Examples/Scenarios/run.scn",
      scenarioHeader + "expect wireframe docs/design/kinds/row.md 1\n")

    let report = repository.report(scenarios: "Examples/Scenarios")

    #expect(report.pages.first?.pinned == ["1"])
    #expect(report.unreadable.isEmpty)
    #expect(repository.report().unreadable.count == 1)
  }

  @Test
  func `a call counts as a pin only when it is code`() throws {
    let repository = try Repository()
    let comment = call("one")
    try repository.write(
      "Tests/Text.swift",
      [
        "/* \(comment) */",
        "/* outer /* nested */ \(comment) */",
        "let text = \"\"\"",
        "  try \(comment)",
        "  \"\"\"",
        "let single = \"try \(call("1"))\"",
        "let raw = #\"try \(call("1"))\"#",
      ].joined(separator: "\n"))
    #expect(repository.report().pages.first?.pinned.isEmpty == true)

    try repository.write(
      "Tests/Code.swift",
      [
        "let url = \"http://example.com\"; try \(call("one"))",
        "/* a comment */ try \(call("1"))",
        "let interpolated = \"\\(1 + 2)\"; try \(call("one"))",
      ].joined(separator: "\n"))
    let pages = repository.report().pages
    #expect(pages.first?.pinned.sorted() == ["1", "one"])
    let file = "\(repository.root.path)/Tests/Code.swift"
    #expect(pages.first?.fences.first?.pinnedBy == ["\(file):1", "\(file):3"])
    #expect(pages.first?.fences.last?.pinnedBy == ["\(file):2"])
  }

  @Test
  func `pins repeat over several directories and count a file once`() throws {
    let repository = try Repository()
    try repository.write("Tests/A.swift", "try \(call("one"))\n")
    try repository.write("Examples/Tests/B.swift", "try \(call("1"))\n")

    let roots = ["Tests", "Examples/Tests", "Tests"].map {
      repository.root.appendingPathComponent($0).path
    }
    let report = Conformance.report(
      pages: [repository.page], pins: roots, knownApps: ["verdict"])

    #expect(report.pages.first?.pinned.sorted() == ["1", "one"])
    #expect(report.pages.first?.fences.first?.pinnedBy.count == 1)
  }
}
