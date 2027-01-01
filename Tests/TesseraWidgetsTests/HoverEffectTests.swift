import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraWidgets

/// The kinds whose rows show hover until a program disables it.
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
  try await screens(app, after: events)
}

@MainActor
private func screens<Content: View>(
  _ app: @escaping @MainActor () -> SwitchApp<Content>, after events: [InputEvent]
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

private func drag(_ column: Int, _ row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: .drag(.left), position: TerminalPosition(column: column, row: row)))
}

private func release(_ column: Int, _ row: Int) -> InputEvent {
  .mouse(
    MouseEvent(
      kind: .release(.left), position: TerminalPosition(column: column, row: row)))
}

private let down = InputEvent.key(Key(code: .down))

/// A key let go, which no kind here declares and which leaves the hover, as a press does not.
private let flip = InputEvent.key(Key(code: .character("z"), kind: .release))

@MainActor
@Suite
struct HoverEffectTests {
  @Test(arguments: RowKind.allCases)
  func `rows show the pointer until the effect is disabled, and the request goes with it`(
    kind: RowKind
  ) async throws {
    let on = try await screens({ SwitchApp { _ in kind.view } }, after: move(2, 1))
    let off = try await screens(
      { SwitchApp { _ in kind.view.hoverEffectDisabled() } }, after: move(2, 1))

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

  @Test(arguments: RowKind.allCases)
  func `the effect ends and comes back under a still pointer`(
    kind: RowKind
  ) async throws {
    let taken = try await screens(
      { SwitchApp { isOn in kind.view.hoverEffectDisabled(!isOn) } },
      after: move(2, 1), flip, flip)

    #expect(taken.map(\.tracking) == [.motion, .motion, .buttons, .motion])
    #expect(taken[1].grid.contains("bg=hover"))
    #expect(taken[2].grid == taken[0].grid)
    #expect(taken[3].grid == taken[1].grid)
  }

  @Test
  func `enabling the effect inside a view that disables it leaves it disabled`()
    async throws
  {
    let inner = try await screens(
      {
        SwitchApp { _ in
          RowKind.list.view.hoverEffectDisabled(false).hoverEffectDisabled()
        }
      }, after: move(2, 1))
    let outer = try await screens(
      {
        SwitchApp { _ in
          RowKind.list.view.hoverEffectDisabled().hoverEffectDisabled(false)
        }
      }, after: move(2, 1))

    for taken in [inner, outer] {
      #expect(taken.map(\.tracking) == [.buttons, .buttons])
      #expect(taken[1].grid == taken[0].grid)
    }
  }

  @Test
  func `only the views inside it are disabled`() async throws {
    let taken = try await screens(
      {
        SwitchApp { _ in
          VStack(alignment: .leading, spacing: 0) {
            Button("Save") {}.hoverEffectDisabled()
            Button("Open") {}
          }
        }
      }, after: move(2, 0), move(2, 1))

    #expect(taken.map(\.tracking) == [.motion, .motion, .motion])
    #expect(taken[1].grid == taken[0].grid)
    #expect(taken[2].grid != taken[0].grid)
  }

  @Test
  func `a menu opened where the effect is disabled does not follow the pointer`()
    async throws
  {
    // The button below keeps the terminal reporting movements, so they reach the menu.
    func menu(isDisabled: Bool) async throws -> [Screen] {
      try await screens(
        {
          SwitchApp { _ in
            VStack(alignment: .leading, spacing: 0) {
              MenuBar([
                MenuBarMenu(
                  "File", id: "file",
                  items: [MenuItem(act: "new"), MenuItem(act: "open")])
              ])
              .hoverEffectDisabled(isDisabled)
              Button("Save") {}
            }
          }
        }, after: press(2, 0), release(2, 0), move(4, 3), move(4, 4))
    }
    let on = try await menu(isDisabled: false)
    let off = try await menu(isDisabled: true)

    #expect(on[1].grid != on[0].grid)
    #expect(on[4].grid != on[3].grid)
    #expect(off[2].grid != off[0].grid)
    #expect(off[3].grid == off[2].grid)
    #expect(off[4].grid == off[2].grid)
  }

  @Test
  func `a toast and its button follow the view that shows the toasts`() async throws {
    let toasts = Toasts()
    toasts.show("Deleted") { Button("Undo") {} }
    let taken = try await screens(
      { SwitchApp { _ in Text("page").toasts(toasts).hoverEffectDisabled() } },
      after: (0..<24).map { move($0, 4) })

    #expect(taken[0].grid.contains("Undo"))
    #expect(taken.allSatisfy { $0 == taken[0] })
    #expect(taken[0].tracking == .buttons)
  }

  @Test
  func `a slider is dragged where the effect is disabled`() async throws {
    var values: [SliderValue] = []
    let taken = try await screens(
      {
        SwitchApp { _ in
          Slider(value: 0, in: 0...16, step: 1)
            .onChange { values.append($0) }
            .hoverEffectDisabled()
        }
      }, after: press(10, 1), drag(14, 1), drag(18, 1), release(18, 1))

    #expect(taken.allSatisfy { $0.tracking == .buttons })
    #expect(values.count == 1)
    #expect(Set(taken[1...3].map(\.grid)).count == 3)
  }

  @Test
  func `a split divider is dragged where the effect is disabled`() async throws {
    let taken = try await screens(
      {
        SwitchApp { _ in
          SplitView(.horizontal) {
            Text("a")
            Text("b")
          }
          .onChange { _ in }
          .hoverEffectDisabled()
        }
      }, after: press(12, 1), drag(15, 1), drag(17, 1), release(17, 1))

    #expect(taken.allSatisfy { $0.tracking == .buttons })
    #expect(taken[2].grid != taken[1].grid)
    #expect(taken[3].grid != taken[2].grid)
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
          TabBar(selection: "one") {
            Text("One").tag("one")
            Text("Two").tag("two")
          }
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
