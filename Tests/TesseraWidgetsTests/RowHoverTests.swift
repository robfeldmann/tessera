import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The kinds whose rows show hover until a program turns it off.
enum RowKind: String, CaseIterable, CustomTestStringConvertible {
  case list
  case table
  case tree

  var testDescription: String { rawValue }

  /// Rows that take the screen's first lines, `beta` on the one with index 1.
  @MainActor
  @ViewBuilder
  var view: some View {
    switch self {
    case .list:
      List(selection: "alpha") {
        Item("alpha").id("alpha")
        Item("beta").id("beta")
      }
      .onSelect { _ in }
    case .table:
      TableControl(
        columns: [TableControlColumn("name", grow: 1)],
        rows: [
          TableControlRow("alpha", cells: ["name": "alpha"]),
          TableControlRow("beta", cells: ["name": "beta"]),
        ]
      )
      .selectable()
    case .tree:
      TreeControl([
        TreeNode("alpha", id: "alpha"), TreeNode("beta", id: "beta"),
        TreeNode("gamma", id: "gamma"),
      ])
    }
  }

  /// More rows than the screen holds, so the scroll mark takes the last column.
  @MainActor
  @ViewBuilder
  var overflowing: some View {
    let names = (0..<12).map { "row\($0)" }
    switch self {
    case .list:
      List(selection: nil) {
        ForEach(names, id: \.self) { Item($0) }
      }
      .onSelect { (_: String) in }
      .max(.lines(6))
    case .table:
      TableControl(
        columns: [TableControlColumn("name", grow: 1)],
        rows: names.map { name in TableControlRow(name, cells: ["name": .text(name)]) }
      )
      .selectable()
    case .tree:
      TreeControl(names.map { TreeNode($0, id: $0) })
    }
  }
}

/// A table whose second row holds a button in its last four columns.
@MainActor private let tableWithButton = TableControl(
  columns: [TableControlColumn("name", grow: 1), TableControlColumn("act")],
  rows: [
    TableControlRow("alpha", cells: ["name": "alpha"]),
    TableControlRow(
      "beta",
      cells: ["name": "beta", "act": .button(TableControlButton("Go", action: "go"))]),
  ])

/// A line that owns an open layer under it, which holds `rows`.
private struct LayerOpener<Rows: View>: DescribedView {
  let rows: Rows

  var viewDescription: ViewDescription {
    ViewDescription(role: "opener", label: "open")
  }

  var body: some View {
    Text("open")
      .layer(
        isOpen: true, policy: .exclusive, placement: .besideOwner(.below),
        closeEvent: { _ in DescribedEvent(name: "close") },
        content: { rows })
  }
}

/// `content`, told by any key to switch `isOn`.
private final class SwitchApp<Content: View>: Application {
  private var isOn: Bool
  private let content: (Bool) -> Content

  var body: some View { content(isOn) }

  init(isOn: Bool = true, @ViewBuilder _ content: @escaping (Bool) -> Content) {
    self.isOn = isOn
    self.content = content
  }

  func apply(_ event: InputEvent) {
    if case .key = event {
      isOn.toggle()
    }
  }
}

/// A screen's cells and what its program asks of the pointer.
private struct Screen: Equatable {
  var grid: String
  var tracking: PointerTracking
}

private final class Screens {
  var taken: [Screen] = []
}

/// The screen of `app` at 24 by 6, at first and after each of `events`.
@MainActor
private func screens<Content: View>(
  _ app: @escaping @MainActor () -> SwitchApp<Content>, after events: InputEvent...
) async throws -> [Screen] {
  var registry = ApplicationRegistry()
  registry.register("rows", viewports: [.desktop]) { app() }
  let screens = Screens()
  try await registry.withHeadlessHost(
    "rows", at: .custom(TerminalSize(columns: 24, rows: 6)),
    terminal: TerminalProfile(colors: .truecolor, theme: .probe)
  ) { host in
    screens.taken.append(
      Screen(grid: try host.screen.styledGridText(), tracking: host.pointerTracking))
    for event in events {
      try await host.send(event, queued: [])
      screens.taken.append(
        Screen(grid: try host.screen.styledGridText(), tracking: host.pointerTracking))
    }
  }
  return screens.taken
}

private func move(_ column: Int, _ row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .move, position: TerminalPosition(column: column, row: row)))
}

private func press(_ column: Int, _ row: Int) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: .press(.left), position: TerminalPosition(column: column, row: row)))
}

private let down = InputEvent.key(Key(code: .down))

/// A key no kind here declares.
private let flip = InputEvent.key(Key(code: .character("z")))

@MainActor
@Suite
struct RowHoverTests {
  @Test(arguments: RowKind.allCases)
  func `rows show the pointer until rowHover turns it off, and the request goes with it`(
    kind: RowKind
  ) async throws {
    let on = try await screens({ SwitchApp { _ in kind.view } }, after: move(2, 1))
    let off = try await screens(
      { SwitchApp { _ in kind.view.rowHover(false) } }, after: move(2, 1))

    #expect(on.map(\.tracking) == [.motion, .motion])
    #expect(on[1].grid.contains("bg=hover"))
    #expect(off.map(\.tracking) == [.buttons, .buttons])
    #expect(off[1].grid == off[0].grid)
    #expect(off[0].grid == on[0].grid)
  }

  @Test(arguments: RowKind.allCases)
  func `the pointer on the scroll mark is on no row`(kind: RowKind) async throws {
    let taken = try await screens(
      { SwitchApp { _ in kind.overflowing } }, after: move(22, 1), move(23, 1))

    #expect(taken[1].grid.contains("bg=hover"))
    #expect(taken[2].grid == taken[0].grid)
  }

  @Test
  func `a key takes a list row's hover away until the pointer moves`() async throws {
    let taken = try await screens(
      { SwitchApp { _ in RowKind.list.view } },
      after: move(2, 1), down, move(2, 1))

    #expect(taken.map { $0.grid.contains("bg=hover") } == [false, true, false, true])
  }

  @Test
  func `a key takes a JSON row's hover away until the pointer moves`() async throws {
    let taken = try await screens(
      { SwitchApp { _ in JSON(text: #"{"a": 1, "b": 2, "c": 3}"#) } },
      after: move(3, 2), down, move(3, 2))

    #expect(taken.map { $0.grid.contains("bg=hover") } == [false, true, false, true])
  }

  @Test
  func `crossing a row of a long list evaluates the two rows it is between`() {
    let app = SwitchApp { _ in
      List(selection: nil) {
        ForEach(0..<1_000, id: \.self) { Item("row\($0)") }
      }
      .onSelect { (_: Int) in }
    }
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 24, rows: 6))
    graph.layoutIfNeeded()
    Step.run(app, graph: graph, event: move(2, 1), isolation: MainActor.shared)

    Step.run(app, graph: graph, event: move(2, 2), isolation: MainActor.shared)

    #expect(graph.statistics.bodyEvaluations == 2)
  }

  @Test
  func `a list row the program does not select stays lit while a press on it is held`()
    async throws
  {
    let taken = try await screens(
      { SwitchApp { _ in RowKind.list.view } }, after: move(2, 1), press(2, 1))

    // The press gives the list focus, which the selected row draws.
    #expect(taken[1].grid.contains("bg=hover"))
    #expect(taken[2].grid.contains("bg=hover"))
  }

  @Test
  func `no item lights in a row that begins with a disabled one`() async throws {
    let taken = try await screens(
      {
        SwitchApp { _ in
          List {
            HStack {
              Item("off").disabled()
              Item("on")
            }
          }
        }
      }, after: move(14, 0), press(14, 0))

    #expect(taken[0].grid.contains("  off         on"))
    #expect(taken[0].tracking == .buttons)
    #expect(taken[1].grid == taken[0].grid)
    #expect(!taken[2].grid.contains("bg=hover"))
  }

  @Test
  func
    `a held row of a list in a layer stays lit, and no row of the page under it lights`()
    async throws
  {
    func mouse(_ kind: MouseEventKind, _ row: Int) -> InputEvent {
      .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: 2, row: row)))
    }

    // The layer's rows lie over `row0` and `row1`; `row2` is in sight on the line with
    // index 3.
    let taken = try await screens(
      {
        SwitchApp { _ in
          VStack(alignment: .leading, spacing: 0) {
            LayerOpener(rows: RowKind.list.view)
            RowKind.list.overflowing
          }
        }
      }, after: move(2, 2), mouse(.press(.left), 2), mouse(.drag(.left), 3),
      mouse(.drag(.left), 2))

    #expect(taken[1].grid.contains("bg=hover"))
    assertInlineSnapshot(of: taken[2].grid, as: .lines) {
      """
      ── chars ──
      open
      ▌ alpha
        beta
        row2                 │
        row3                 │
        row4                 │
      ── style ──
      AAAA
      BCCCCCCCCCCCCCCCCCCCCCCC
      DDDDDDDDDDDDDDDDDDDDDDDD
      .......................E
      .......................E
      .......................E
      ── legend ──
      .  default
      A  fg=primary
      B  fg=accent
      C  bg=selection.fill
      D  bg=hover
      E  fg=border

      """
    }
    #expect(!taken[3].grid.contains("bg=hover"))
    #expect(taken[4].grid == taken[2].grid)
  }

  @Test
  func `a table whose rows take no press shows no hover and asks for no movements`()
    async throws
  {
    let read = try await screens(
      { SwitchApp { _ in tableWithButton } }, after: move(4, 1), move(21, 1))
    let picked = try await screens(
      { SwitchApp { _ in tableWithButton.multi() } }, after: move(4, 1))

    #expect(read.map(\.tracking) == [.buttons, .buttons, .buttons])
    #expect(read[1].grid == read[0].grid)
    #expect(read[2].grid == read[0].grid)
    #expect(picked.map(\.tracking) == [.motion, .motion])
    #expect(picked[1].grid.contains("bg=hover"))
  }

  @Test
  func `a row stays lit while the pointer is over its own button`() async throws {
    let taken = try await screens(
      { SwitchApp { _ in tableWithButton.selectable() } }, after: move(4, 1), move(21, 1))

    #expect(taken[2].grid == taken[1].grid)
    assertInlineSnapshot(of: taken[2].grid, as: .lines) {
      """
      ── chars ──
        alpha
        beta              ▐Go▌
      ── style ──
      ..AAAAA
      BBCCCCBBBBBBBBBBBBBBDEED
      ── legend ──
      .  default
      A  fg=primary
      B  bg=hover
      C  fg=primary bg=hover
      D  fg=faint(accent) bg=hover
      E  fg=accent bg=faint(accent)

      """
    }
  }

  @Test
  func `a danger button looks the same under the pointer and asks for no movements`()
    async throws
  {
    let taken = try await screens(
      { SwitchApp { _ in Button("Delete", role: .destructive) {} } }, after: move(3, 0))

    #expect(taken.map(\.tracking) == [.buttons, .buttons])
    #expect(taken[1].grid == taken[0].grid)
  }

  @Test
  func `turning rowHover off ends the look under a still pointer, and on brings it back`()
    async throws
  {
    let taken = try await screens(
      { SwitchApp { isOn in RowKind.list.view.rowHover(isOn) } }, after: move(2, 1),
      flip, flip, move(2, 1))

    #expect(taken.map(\.tracking) == [.motion, .motion, .buttons, .motion, .motion])
    #expect(taken[2].grid == taken[0].grid)
    #expect(taken[4].grid == taken[1].grid)
  }

  @Test
  func `the nearest rowHover decides, and a button does not read it`() async throws {
    let inner = try await screens(
      { SwitchApp { _ in RowKind.list.view.rowHover(true).rowHover(false) } },
      after: move(2, 1))
    let button = try await screens(
      { SwitchApp { _ in Button("Save") {}.rowHover(false) } }, after: move(2, 0))

    #expect(inner[1].grid.contains("bg=hover"))
    #expect(button[1].grid.contains("underline"))
  }

  @Test
  func `the title of an open menu keeps its look under the pointer`() async throws {
    let taken = try await screens(
      {
        SwitchApp { _ in
          MenuBar([
            MenuBarMenu("File", id: "file", items: [MenuItem(act: "new")]),
            MenuBarMenu("Edit", id: "edit", items: [MenuItem(act: "cut")]),
          ])
        }
      },
      after: .mouse(
        MouseEvent(kind: .press(.left), position: TerminalPosition(column: 2, row: 0))),
      .mouse(
        MouseEvent(
          kind: .release(.left), position: TerminalPosition(column: 2, row: 0))),
      move(1, 0))

    #expect(taken[0].grid != taken[2].grid)
    #expect(taken[3].grid == taken[2].grid)
  }

  @Test
  func `a text link under the pointer takes the fill, the active one too`() async throws {
    let taken = try await screens(
      {
        SwitchApp { _ in
          TabBar(
            selection: "one",
            items: [TabBarItem("One", value: "one"), TabBarItem("Two", value: "two")]
          )
          .tabBarStyle(.underlined)
        }
      }, after: move(1, 0), move(7, 0))

    assertInlineSnapshot(of: taken[1].grid, as: .lines) {
      """
      ── chars ──
       One  Two
      ━━━━━───────────────────
      ── style ──
      ABBBA.CCC
      DDDDDEEEEEEEEEEEEEEEEEEE
      ── legend ──
      .  default
      A  bg=hover
      B  fg=primary bg=hover bold
      C  fg=secondary
      D  fg=accent
      E  fg=border

      """
    }
    assertInlineSnapshot(of: taken[2].grid, as: .lines) {
      """
      ── chars ──
       One  Two
      ━━━━━───────────────────
      ── style ──
      .AAA.BCCCB
      DDDDDEEEEEEEEEEEEEEEEEEE
      ── legend ──
      .  default
      A  fg=primary bold
      B  bg=hover
      C  fg=primary bg=hover
      D  fg=accent
      E  fg=border

      """
    }
  }
}
