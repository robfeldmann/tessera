import CustomDump
import Foundation
import InlineSnapshotTesting
import SnapshotTesting
import SnapshotTestingCustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness

private struct Row: Equatable, Sendable {
  var id: String
  var title: String
}

private final class RowsApp: Application {
  let rows: [Row]

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(rows, id: \.id) { row in
        TextRows(row.title)
      }
    }
  }

  init(rows: [Row]) {
    self.rows = rows
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func projection(of rows: [Row]) async throws -> Projection {
  final class Box {
    var projection: Projection?
  }
  let box = Box()
  var registry = ApplicationRegistry()
  registry.register("rows", viewports: [.desktop]) { RowsApp(rows: rows) }
  try await registry.withHeadlessHost(
    "rows", at: .custom(TerminalSize(columns: 20, rows: 6))
  ) { host in
    box.projection = host.projection
  }
  return try #require(box.projection)
}

private func violations(of rows: [Row]) async throws -> [Violation] {
  Checker.run([.uniqueCollectionIds], on: try await projection(of: rows))
}

@MainActor
struct UniqueCollectionIdsTests {
  @Test
  func `two items with one id fail on the collection and name the id`() async throws {
    let found = try await violations(of: [
      Row(id: "a", title: "one"), Row(id: "b", title: "two"),
      Row(id: "a", title: "three"),
    ])

    assertInlineSnapshot(of: found, as: .customDump) {
      """
      [
        [0]: Violation(
          rule: "unique-collection-ids",
          severity: "error",
          node: "root/index(0)/index(0)",
          detail: "2 children of ForEach carry the id a (root/index(0)/index(0)/id(a)), so no event, focus, or state can tell them apart"
        )
      ]
      """
    }
  }

  @Test
  func `an id repeated three times is one violation that counts the children`()
    async throws
  {
    let found = try await violations(of: [
      Row(id: "x", title: "1"), Row(id: "x", title: "2"), Row(id: "x", title: "3"),
    ])

    expectNoDifference(found.count, 1)
    #expect(found.first?.detail.hasPrefix("3 children of ForEach carry the id x") == true)
  }

  @Test
  func `an id that holds a slash is named whole`() async throws {
    let found = try await violations(of: [
      Row(id: "docs/a.md", title: "one"), Row(id: "docs/a.md", title: "two"),
    ])

    #expect(
      found.first?.detail.hasPrefix("2 children of ForEach carry the id docs/a.md (")
        == true)
  }

  @Test
  func `distinct ids pass`() async throws {
    let found = try await violations(of: [
      Row(id: "a", title: "one"), Row(id: "b", title: "two"),
    ])

    expectNoDifference(found, [])
  }

  @Test
  func `a bare check in a scenario fails on duplicate ids and names the rule`()
    async throws
  {
    var registry = ApplicationRegistry()
    registry.register("dupes", viewports: [.desktop]) {
      RowsApp(rows: [Row(id: "a", title: "one"), Row(id: "a", title: "two")])
    }
    let scenario = try ScenarioParser.parse(
      "app dupes\nsize 20x6\ncheck\n", file: "t.scn", knownApps: ["dupes"])
    let report = await ScenarioPlayer.run(scenario, name: "t.scn", registry: registry)

    // The two items also sit on one frame, which `siblings-disjoint` reports too.
    let own = report.failures.filter { $0.rule == "unique-collection-ids" }
    expectNoDifference(
      own.map { "\($0.verb) \($0.node ?? "")" }, ["check root/index(0)/index(0)"])
  }
}
