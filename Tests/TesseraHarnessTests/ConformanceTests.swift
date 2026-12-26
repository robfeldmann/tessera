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

  /// The row page with its first fence holding `waits=` the way `hold` spells it, and a
  /// page for each kind in `kinds`, beside it, saying `cells:` what the kind maps to.
  private func repositoryWithHold(
    _ hold: String, kinds: [String: String] = [:]
  ) throws -> Repository {
    let repository = try Repository()
    try repository.write(
      "docs/design/kinds/row.md",
      Repository.pageText.replacingOccurrences(
        of: "```wireframe 4x1 id=one", with: "```wireframe 4x1 id=one \(hold)"))
    for (kind, cells) in kinds {
      try repository.write("docs/design/kinds/\(kind).md", "---\ncells: \(cells)\n---\n")
    }
    try repository.write(
      "Examples/Scenarios/a.scn",
      scenarioHeader + "expect wireframe docs/design/kinds/row.md 1\n")
    return repository
  }

  @Test
  func `a held fence waiting on a kind that does not draw passes and is counted`() throws
  {
    let repository = try repositoryWithHold("waits=button", kinds: ["button": "fallback"])

    let report = repository.report()

    #expect(report.exitCode == 0)
    #expect(report.pages.first?.waiting == [.init(id: "one", kind: "button")])
    #expect(report.pages.first?.fences.first?.waitsOn == "button")
    #expect(report.text.contains("1 pinned, 1 held, 1 waiting on button"))
    #expect(report.text.contains("`one` waiting on `button`"))
  }

  @Test
  func `a hold that names no kind fails`() throws {
    let report = try repositoryWithHold("waits=").report()

    #expect(report.exitCode == 1)
    #expect(report.text.contains("`waits=` names no kind"))
  }

  @Test
  func `a hold that names a kind with no page fails`() throws {
    let report = try repositoryWithHold("waits=butt", kinds: ["button": "fallback"])
      .report()

    #expect(report.exitCode == 1)
    #expect(report.text.contains("`butt`, which is no kind"))
  }

  @Test
  func `a hold that names a kind that draws now fails`() throws {
    let report = try repositoryWithHold("waits=button", kinds: ["button": "drawn"])
      .report()

    #expect(report.exitCode == 1)
    #expect(report.text.contains("`button`, which draws now"))
  }

  @Test
  func `a hold on a kind whose page says another cells value fails`() throws {
    let report = try repositoryWithHold("waits=button", kinds: ["button": "drwan"])
      .report()

    #expect(report.exitCode == 1)
    #expect(report.text.contains("`button`, whose page says `cells: drwan`"))
  }

  @Test
  func `a hold on a kind whose page has no cells line fails`() throws {
    let repository = try repositoryWithHold("waits=button")
    try repository.write("docs/design/kinds/button.md", "---\nstatus: ready\n---\n")

    let report = repository.report()

    #expect(report.exitCode == 1)
    #expect(report.text.contains("`button`, whose page says no `cells:`"))
  }

  @Test
  func `a hold on a kind that stands in passes`() throws {
    let report = try repositoryWithHold("waits=button", kinds: ["button": "stand-in"])
      .report()

    #expect(report.exitCode == 0)
  }

  @Test
  func `a hold on a fence that is pinned fails`() throws {
    let repository = try repositoryWithHold("waits=button", kinds: ["button": "fallback"])
    try repository.write(
      "Examples/Scenarios/b.scn",
      scenarioHeader + "expect wireframe docs/design/kinds/row.md one\n")

    let report = repository.report()

    #expect(report.exitCode == 1)
    #expect(report.text.contains("is pinned: drop `waits=button`"))
  }

  @Test
  func `a hold excuses only its own fence on an implemented page`() throws {
    let repository = try Repository()
    try repository.write(
      "docs/design/kinds/row.md",
      Repository.pageText.replacingOccurrences(
        of: "```wireframe 4x1\n", with: "```wireframe 4x1 waits=button\n"))
    try repository.write("docs/design/kinds/button.md", "---\ncells: fallback\n---\n")

    let report = repository.report()

    #expect(report.exitCode == 1)
    #expect(report.pages.first?.unexplained == ["one"])
    #expect(report.pages.first?.waiting == [.init(id: "1", kind: "button")])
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
  func `a page or a pin file that is not UTF-8 text is an error`() throws {
    let repository = try Repository(status: "wireframed")
    for path in ["docs/design/kinds/broken.md", "Examples/Scenarios/broken.scn"] {
      let file = repository.root.appendingPathComponent(path)
      try repository.write(path, "")
      try Data([0xFF, 0x0A]).write(to: file)
    }

    let report = repository.report(
      pages: [repository.root.appendingPathComponent("docs/design/kinds").path])

    #expect(report.exitCode == 1)
    #expect(report.unreadable.map(\.line) == [0, 0])
    #expect(report.text.contains("broken.md: the page cannot be read as UTF-8 text"))
    #expect(report.text.contains("broken.scn: the file cannot be read as UTF-8 text"))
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
    try repository.write("docs/design/kinds/plain.md", "```wireframe 4x1\nx\n```\n")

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
  func `a call whose first argument is on the next line is a pin`() throws {
    let repository = try Repository()
    try repository.write(
      "Tests/Wrapped.swift",
      "let wireframe = try Wireframe.fence(\n  \"docs/design/kinds/row.md\", \"one\")\n")
    let pages = repository.report().pages
    #expect(pages.first?.pinned == ["one"])
    let file = "\(repository.root.path)/Tests/Wrapped.swift"
    #expect(pages.first?.fences.first?.pinnedBy == ["\(file):1"])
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
