import Foundation
import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

// MARK: - The dashboard's tabs, declared as the deploy dashboard declares them

/// Stands for the keys the program itself binds, such as `q quit`, which no kind declares:
/// the program declares them on the same priority scale as the kinds' keys.
private struct ProgramKeys: InteractiveKind {
  static var role: String { "program-keys" }
  static var cells: KindCells { .drawn }
  static var props: [KindProp<Self>] { [] }

  let keys: [KeyDeclaration]

  var keyBindings: [KeyDeclaration] { keys }
  var takesFocus: Bool { false }

  var body: some View {
    Spacer().frame(width: 1, height: 1)
  }

  /// A key of `code` read as `label`, at `priority`.
  static func key(_ code: KeyCode, _ label: String, priority: Double) -> KeyDeclaration {
    KeyDeclaration(
      KeyPattern(code), label: label, event: DescribedEvent(name: label),
      priority: priority)
  }

  func receive(_: DescribedEvent) -> EventDisposition {
    .handled
  }
}

private enum DashboardTab: String, CaseIterable {
  case activity
  case config
  case deploys
  case pods

  static let inOrder: [Self] = [.deploys, .pods, .activity, .config]
}

private struct Dashboard: View {
  let tab: DashboardTab
  let legend: AnyView

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      menubar
      Buttons {
        Button("Refresh", icon: .repeat) {}.keyboardShortcut("r")
      }
      Tabs(
        [
          TabsItem("Deploys", id: "deploys"), TabsItem("Pods", id: "pods"),
          TabsItem("Activity", id: "activity"), TabsItem("Config", id: "config"),
        ], selection: tab.rawValue
      )
      .variant(.underline)
      .onSelect { _ in }
      content
      ProgramKeys(keys: [ProgramKeys.key(.character("q"), "quit", priority: 4)])
      Spacer().grow()
      legend
    }
  }

  private var menubar: some View {
    Menubar([
      MenubarMenu(
        "Deploy", id: "deploy",
        items: [
          MenuItem("promote", label: "Promote").keyboardShortcut("p"),
          MenuItem("roll-back", label: "Roll back").keyboardShortcut("R"),
          MenuItem("logs", label: "Logs").keyboardShortcut("l"),
        ]),
      MenubarMenu("Help", id: "help", items: [MenuItem("keys", label: "Keys")]),
    ])
    .variant(.strip)
  }

  @ViewBuilder
  private var content: some View {
    switch tab {
    case .deploys:
      Table(
        columns: [
          TableColumn("version", head: "Version"), TableColumn("state", head: "State"),
        ],
        rows: (1...6).map { row in
          TableRow(
            "v\(row)",
            cells: ["version": TableCell("v\(row)"), "state": TableCell("live")])
        }
      )
      .selectable()
      .selected("v1")
      .onSelect { _ in }
      .onActivate { _ in }
      List(selection: nil as String?) {
        Item("Smoke tests").id("check0")
        Item("Contract tests").id("check1")
      }
      .onSelect { _ in }
      .onActivate { _ in }
      Buttons {
        Button("Roll back", icon: .undo) {}.keyboardShortcut("R")
        Button("Logs") {}.keyboardShortcut("l")
      }
      .variant(.joined)
    case .pods:
      Tree([
        TreeNode(
          "eu-west-1a", id: "zone",
          children: [
            TreeNode("node-a1", id: "node-a1"), TreeNode("node-a2", id: "node-a2"),
          ]
        )
        .open(true)
      ])
      Button("Restart", icon: .repeat) {}.keyboardShortcut("S")
    case .activity:
      List(selection: "event1") {
        ForEach(1...4, id: \.self) { row in
          Item("Event \(row)").hint("⏎").id("event\(row)")
        }
      }
      .onSelect { _ in }
      .onActivate { _ in }
    case .config:
      Nav(
        [NavItem("General", id: "general"), NavItem("Hooks", id: "hooks")],
        active: "general"
      )
      .variant(.pills)
      Button("Edit", icon: .pen) {}.keyboardShortcut("e")
    }
  }
}

@MainActor
private final class DashboardApp<Root: View>: @MainActor Application {
  private let root: @MainActor () -> Root

  var body: some View { root() }

  init(_ root: @escaping @MainActor () -> Root) {
    self.root = root
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private final class Rows {
  var grid: ScreenGrid?
  /// What `tessera check` reports of the screen where the legend lists a key nothing handles.
  var unhandled: [String] = []
}

/// The screen `root` draws at `columns` by `rows`, after Tab once when `focus` is set and
/// then each key of `presses`. The screen passes `tessera check`'s `legend-keys-handled`
/// rule: every key its legend lists is one routing hands to the view that declared it.
@MainActor
private func screen(
  of root: @escaping @MainActor () -> some View, columns: Int, rows: Int = 24,
  focus: Bool = false, presses: [KeyCode] = [],
  profile: TerminalProfile = TerminalProfile(colors: .truecolor, theme: .probe)
) async throws -> ScreenGrid {
  var registry = ApplicationRegistry()
  registry.register("dashboard", viewports: [.desktop]) { DashboardApp(root) }
  let seen = Rows()
  try await registry.withHeadlessHost(
    "dashboard", at: .custom(TerminalSize(columns: columns, rows: rows)),
    terminal: profile
  ) { host in
    if focus {
      try await host.send(.key(Key(code: .tab)), queued: [])
    }
    for code in presses {
      try await host.send(.key(Key(code: code)), queued: [])
    }
    seen.grid = host.screen
    seen.unhandled = Checker.run([.legendKeysHandled], on: host.projection).map(\.text)
  }
  #expect(seen.unhandled.isEmpty, "\(seen.unhandled)")
  return try #require(seen.grid)
}

/// The legend row of `tab` at `columns`, the legend in the dock's `Status`, as drawn.
@MainActor
private func dockRow(
  _ tab: DashboardTab, columns: Int, look: KeyLegend.Look = .keycaps,
  presses: [KeyCode] = []
) async throws -> String {
  let grid = try await screen(
    of: {
      Dashboard(tab: tab, legend: AnyView(Status { KeyLegend(look: look) }))
    }, columns: columns, focus: tab != .config, presses: presses)
  return grid.textRows[grid.textRows.count - 1]
}

/// The words of `row`, each key and each label of the legend as a word.
private func words(_ row: String) -> [String] {
  row.split(whereSeparator: \.isWhitespace).map(String.init)
}

// MARK: - Tests

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct DashboardLegendTests {
  @Test
  func `the four tabs' dock rows at 80 and 120 columns`() async throws {
    var rows: [String] = []
    for columns in [80, 120] {
      for tab in DashboardTab.inOrder {
        rows.append("\(tab.rawValue) \(columns)")
        rows.append(try await dockRow(tab, columns: columns))
      }
    }
    rows.append("deploys 40")
    rows.append(try await dockRow(.deploys, columns: 40))
    assertInlineSnapshot(of: rows.joined(separator: "\n"), as: .lines) {
      """
      deploys 80
       ↑↓  move   ⇟  page   ⏎  open   F10  menus   [/]  view   q  quit
      pods 80
       ↑↓  move   →←  open   F10  menus   [/]  view   q  quit
      activity 80
       ↑↓  move   ⏎  open   F10  menus   [/]  view   q  quit
      config 80
       F10  menus   [/]  view   1/2  section   q  quit
      deploys 120
       ↑↓  move   ⇟  page   ⏎  open   F10  menus   [/]  view   q  quit
      pods 120
       ↑↓  move   →←  open   F10  menus   [/]  view   q  quit
      activity 120
       ↑↓  move   ⏎  open   F10  menus   [/]  view   q  quit
      config 120
       F10  menus   [/]  view   1/2  section   q  quit
      deploys 40
       ↑↓  move   [/]  view   q  quit
      """
    }
  }

  @Test
  func `tabs declare their two keys as one view entry`() async throws {
    let row = try await dockRow(.config, columns: 80, look: .plain)

    #expect(row.contains("[/] view"))
    #expect(!row.contains("prev tab"))
    #expect(!row.contains("next tab"))
  }

  @Test
  func `a focused table or tree reads its move keys up before down`() async throws {
    for tab in [DashboardTab.deploys, .pods, .activity] {
      let row = try await dockRow(tab, columns: 80, look: .plain)

      #expect(row.contains("↑↓ move"), "\(tab): \(row)")
    }
  }

  @Test
  func `a focused list lists no j or k`() async throws {
    let row = try await dockRow(.activity, columns: 120, look: .plain)

    #expect(!words(row).contains { $0.contains("j") || $0.contains("k") })
  }

  @Test
  func `home and end are not listed beside move`() async throws {
    for tab in [DashboardTab.deploys, .pods, .activity] {
      let row = try await dockRow(tab, columns: 120, look: .plain)

      #expect(!row.contains("first"), "\(tab): \(row)")
      #expect(!row.contains("last"), "\(tab): \(row)")
    }
  }

  @Test
  func `a tree reads → and ← as one open entry and lists no toggle`() async throws {
    let row = try await dockRow(.pods, columns: 120, look: .plain)

    #expect(row.contains("→← open"))
    #expect(!row.contains("close"))
    #expect(!row.contains("toggle"))
  }

  @Test
  func `a tree on a leaf reads ← as out and on a closed parent below the top as well`()
    async throws
  {
    let leaf = try await dockRow(.pods, columns: 120, look: .plain, presses: [.down])

    #expect(leaf.contains("← out"), "\(leaf)")
    #expect(!leaf.contains("open"), "\(leaf)")
  }

  @Test
  func `move stays alone in a row too narrow for view and quit`() async throws {
    for tab in [DashboardTab.deploys, .pods, .activity] {
      for columns in 20...26 {
        let row = try await dockRow(tab, columns: columns, look: .plain)

        #expect(row == "↑↓ move", "\(tab) at \(columns): \(row)")
      }
      for columns in 20...30 {
        let row = try await dockRow(tab, columns: columns)

        #expect(
          row.trimmingCharacters(in: .whitespaces) == "↑↓  move",
          "\(tab) at \(columns): \(row)")
      }
    }
  }

  @Test
  func `a focused list keeps menus beside move, view and quit at 40 columns`()
    async throws
  {
    let row = try await dockRow(.activity, columns: 40, look: .plain)

    #expect(row == "↑↓ move · F10 menus · [/] view · q quit")
  }

  @Test
  func `move, view and quit outlast a focused view's other keys as the row narrows`()
    async throws
  {
    let row = try await dockRow(.deploys, columns: 40, look: .plain)

    #expect(row == "↑↓ move · [/] view · q quit")
  }

  @Test
  func `menus and the focused view's page and open keys keep their place at 80 columns`()
    async throws
  {
    for tab in [DashboardTab.deploys, .pods, .activity] {
      let row = try await dockRow(tab, columns: 80, look: .plain)

      #expect(row.contains("F10 menus"), "\(tab): \(row)")
      #expect(row.contains("[/] view"), "\(tab): \(row)")
      #expect(row.contains("q quit"), "\(tab): \(row)")
    }
  }

  @Test
  func `a focused list's unlisted keys still hold them against an outer declaration`()
    async throws
  {
    let grid = try await screen(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          List(selection: "a") {
            Item("a").id("a")
            Item("b").id("b")
          }
          .onSelect { _ in }
          ProgramKeys(
            keys: [
              ProgramKeys.key(.home, "top", priority: 4),
              ProgramKeys.key(.character("j"), "jump", priority: 4),
            ])
          Spacer().grow()
          Status { KeyLegend(look: .plain) }
        }
      }, columns: 80, focus: true)

    let row = grid.textRows[grid.textRows.count - 1]
    #expect(row.contains("↑↓ move"), "\(row)")
    #expect(!row.contains("top"), "\(row)")
    #expect(!row.contains("jump"), "\(row)")
  }

  @Test
  func `a focused tree on a parent keeps Enter against an outer declaration of it`()
    async throws
  {
    let grid = try await screen(
      of: {
        VStack(alignment: .leading, spacing: 0) {
          Tree([
            TreeNode("zone", id: "zone", children: [TreeNode("node", id: "node")]).open()
          ])
          ProgramKeys(keys: [ProgramKeys.key(.enter, "save", priority: 4)])
          Spacer().grow()
          Status { KeyLegend(look: .plain) }
        }
      }, columns: 80, focus: true)

    let row = grid.textRows[grid.textRows.count - 1]
    #expect(row.contains("→← open"), "\(row)")
    #expect(!row.contains("save"), "\(row)")
  }

  @Test
  func `a key legend in a status takes no more than the row it is given`() async throws {
    let keys = ["alpha", "bravo", "charlie", "delta", "echo", "foxtrot", "golf"]
    var registry = ApplicationRegistry()
    registry.register("strip", viewports: [.desktop]) {
      DashboardApp {
        VStack(alignment: .leading, spacing: 0) {
          ProgramKeys(
            keys: keys.enumerated().map { index, name in
              ProgramKeys.key(
                .character(Character("\(index)")), name,
                priority: Double(keys.count - index))
            })
          Status { KeyLegend(look: .plain) }
        }
      }
    }
    try await registry.withHeadlessHost(
      "strip", at: .custom(TerminalSize(columns: 40, rows: 6))
    ) { host in
      let violations = Checker.run(
        [.frameInsideClip, .measuredWithinProposal], on: host.projection)

      #expect(violations.isEmpty, "\(violations.map(\.text))")
      #expect(host.screenRows.contains { $0.contains("alpha") && !$0.contains("golf") })
    }
  }
}
