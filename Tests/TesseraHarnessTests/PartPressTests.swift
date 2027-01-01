import CustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
@_spi(Kinds) import TesseraWidgets
import Testing

@testable import TesseraHarness

/// What the kinds of the fixture apps reported to their program.
private final class Calls {
  var selected: [String] = []
  var actions: [String] = []
  var toggled: [String] = []
}

private final class TableApp: Application {
  let calls: Calls

  var body: some View {
    TableControl(
      columns: [
        TableControlColumn("name", head: "Service", grow: 1),
        TableControlColumn("act", head: "Act"),
        TableControlColumn("note", head: "Note", grow: 1),
      ],
      rows: [
        TableControlRow(
          "api",
          cells: [
            "name": "api",
            "act": .button(TableControlButton("Restart now", action: "restart")),
            "note": "ok",
          ]),
        TableControlRow("old", cells: ["name": "old", "note": "gone"]).disabled(
          reason: "Retired"),
      ]
    )
    .selectable()
    .onSelect { self.calls.selected.append($0) }
    .onAction { action, rows in
      self.calls.actions.append("\(action) \(rows.joined(separator: ","))")
    }
  }

  init(_ calls: Calls) {
    self.calls = calls
  }

  func apply(_ event: InputEvent) {}
}

/// A table that is not selectable and whose only column is a button that fills it.
private final class ButtonRowApp: Application {
  let calls: Calls

  var body: some View {
    TableControl(
      columns: [TableControlColumn("act", head: "Act", grow: 1)],
      rows: [
        TableControlRow(
          "api",
          cells: ["act": .button(TableControlButton("Restart now", action: "restart"))])
      ]
    )
    .onAction { action, rows in
      self.calls.actions.append("\(action) \(rows.joined(separator: ","))")
    }
  }

  init(_ calls: Calls) {
    self.calls = calls
  }

  func apply(_ event: InputEvent) {}
}

private final class TreeApp: Application {
  let calls: Calls

  var body: some View {
    TreeControl([
      TreeNode(
        "src", id: "src",
        children: [
          TreeNode(
            "kinds", id: "src/kinds",
            children: [TreeNode("tree.swift", id: "src/kinds/tree.swift")]
          ).open()
        ]
      ).open(),
      TreeNode("Cargo.toml", id: "Cargo.toml"),
    ])
    .onToggle { id, collapsed in self.calls.toggled.append("\(id) \(collapsed)") }
  }

  init(_ calls: Calls) {
    self.calls = calls
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func play(_ source: String, _ calls: Calls) async throws -> ScenarioReport {
  var registry = ApplicationRegistry()
  registry.register("table", viewports: [.desktop]) { TableApp(calls) }
  registry.register("buttonRow", viewports: [.desktop]) { ButtonRowApp(calls) }
  registry.register("tree", viewports: [.desktop]) { TreeApp(calls) }
  let scenario = try ScenarioParser.parse(
    source, file: "t.scn", knownApps: ["table", "buttonRow", "tree"])
  return await ScenarioPlayer.run(scenario, name: "t.scn", registry: registry)
}

@MainActor
@Suite
struct PartPressTests {
  @Test(arguments: [40, 30, 22])
  func
    `a click on a table row selects it at any width, though a button lies in its middle`(
      width: Int
    ) async throws
  {
    let calls = Calls()
    let report = try await play(
      """
      app table
      size \(width)x6
      click role=tableRow label=api
      """, calls)

    expectNoDifference(report.failures, [])
    // The program keeps no selection, so the table, focused at launch with no row chosen,
    // chooses its first row, and the click chooses it again.
    expectNoDifference(calls.selected, ["api", "api"])
    expectNoDifference(calls.actions, [])
  }

  @Test
  func
    `a click on a table row's button still acts, and a disabled row is found and takes none`()
    async throws
  {
    let calls = Calls()
    let report = try await play(
      """
      app table
      size 30x6
      expect node role=tableRow label=old frame 0,3,30x1
      click role=tableRow label=old
      click 12,2
      """, calls)

    expectNoDifference(report.failures, [])
    // The one choice is the first row's, as focus arrives at launch.
    expectNoDifference(calls.selected, ["api"])
    expectNoDifference(calls.actions.count, 1)
  }

  @Test(arguments: ["unicode", "ascii"])
  func `a click on a table row that its buttons cover fails and presses nothing`(
    glyphs: String
  ) async throws {
    let calls = Calls()
    let report = try await play(
      """
      app buttonRow
      term glyphs=\(glyphs)
      size 10x4
      click role=tableRow label=api
      """, calls)

    expectNoDifference(report.failures.count, 1)
    #expect(report.failures.first?.message.contains("cover") == true)
    expectNoDifference(calls.actions, [])
  }

  @Test(arguments: [40, 10, 6])
  func `a click on a tree row moves the cursor and never folds it at any width`(
    width: Int
  ) async throws {
    let calls = Calls()
    let report = try await play(
      """
      app tree
      size \(width)x6
      click role=treeRow label=kinds
      expect state role=tree cursor "src/kinds"
      """, calls)

    expectNoDifference(report.failures, [])
    expectNoDifference(calls.toggled, [])
  }

  @Test
  func `a click on the chevron of a tree row folds it`() async throws {
    let calls = Calls()
    let report = try await play(
      """
      app tree
      size 10x6
      click role=treeFold label=kinds
      """, calls)

    expectNoDifference(report.failures, [])
    expectNoDifference(calls.toggled, ["src/kinds true"])
  }
}
