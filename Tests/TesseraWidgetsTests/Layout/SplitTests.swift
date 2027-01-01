import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A program that keeps what its split tells it.
@MainActor
private final class SplitApp: @MainActor Application {
  var sizes: [Double]
  /// The values `change` was sent.
  var sent: [[Double]] = []
  /// How many panes the split has.
  var count = 2
  /// Whether the program hides the pane that the split's tests hide.
  var hides = false
  private let root: @MainActor (SplitApp) -> AnyView

  var body: some View { root(self) }

  /// The shares, which the dividers write as they move.
  var bound: Binding<[Double]> {
    Binding(get: { self.sizes }, set: { self.sizes = $0 })
  }

  init(_ sizes: [Double] = [0.5, 0.5], root: @escaping @MainActor (SplitApp) -> AnyView) {
    self.sizes = sizes
    self.root = root
  }

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event else {
      return
    }
    switch key.code {
    case .character("a"): sizes = [0.2, 0.8]
    case .character("x"): hides.toggle()
    case .character("p"): count += 1
    default: break
    }
  }
}

/// Runs `app` on a terminal of `columns` by `rows` and hands the host to `body`.
@MainActor
private func run(
  _ app: SplitApp, columns: Int = 23, rows: Int = 3,
  _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
) async throws {
  var registry = ApplicationRegistry()
  registry.register("split", viewports: [.desktop]) { app }
  try await registry.withHeadlessHost(
    "split", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: listProbe,
    body)
}

@MainActor
private func mouse(
  _ host: any ScenarioHost, _ kind: MouseEventKind, _ column: Int, _ row: Int
) async throws {
  try await host.send(
    .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row))),
    queued: [])
}

/// Drags with the left button from the first position to the second, and lets go when told.
@MainActor
private func drag(
  _ host: any ScenarioHost, from start: (Int, Int), to end: (Int, Int),
  letsGo: Bool = true
) async throws {
  try await mouse(host, .press(.left), start.0, start.1)
  try await mouse(host, .drag(.left), end.0, end.1)
  if letsGo {
    try await mouse(host, .release(.left), end.0, end.1)
  }
}

/// Clicks twice within the time of a double-click.
@MainActor
private func pressTwice(_ host: any ScenarioHost, _ column: Int, _ row: Int) async throws
{
  func event(_ kind: MouseEventKind) -> InputEvent {
    .mouse(
      MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
  }
  try await host.send(
    event(.press(.left)), at: .zero,
    queued: [event(.release(.left)), event(.press(.left)), event(.release(.left))],
    queuedAt: [.zero, .milliseconds(100), .milliseconds(100)], advancesClock: false)
}

/// The roles of the cell at `column` and `row`.
@MainActor
private func style(_ host: any ScenarioHost, _ column: Int, _ row: Int) -> String {
  host.screen.styleRuns.first {
    $0.row == row && ($0.column..<($0.column + $0.columns)).contains(column)
  }?.style ?? ""
}

/// The rows of the screen without the blanks after them.
@MainActor
private func screen(_ host: any ScenarioHost) -> String {
  host.screenRows.map { row in
    String(row.reversed().drop { $0 == " " }.reversed())
  }
  .joined(separator: "\n")
}

/// `split` above a field that has focus at launch, so that no divider has it.
@MainActor
private func overAField(_ split: some View) -> some View {
  VStack(spacing: 0) {
    split
    Input(.constant("")).prefersDefaultFocus()
  }
}

/// The content of a split: a text, and a stacked split of `style`.
@MainActor
@ViewBuilder
private func besideASplit(_ style: SplitViewStyle) -> some View {
  TextRows("a")
  SplitView(.vertical, sizes: [1, 1]) {
    TextRows("b")
    TextRows("c")
  }
  .splitViewStyle(style)
}

/// What a split does with its dividers, its panes and the room it is given.
@MainActor
@Suite
struct `Split behaviour` {
  /// A split of `app` with a pane for each of `texts`, which tells it where a divider was
  /// moved to.
  private func told(
    _ app: SplitApp, _ direction: Axis = .horizontal,
    _ texts: [String] = ["a", "b"]
  ) -> SplitView<some View> {
    SplitView(direction, sizes: app.sizes) {
      ForEach(texts, id: \.self) { TextRows($0) }
    }
    .onChange { app.sent.append($0) }
  }

  // MARK: Moving

  @Test(arguments: [SplitViewStyle.hairline, .gutter, .tiles])
  func `a held divider follows the pointer with its tip, and keeps both with focus`(
    look: SplitViewStyle
  ) async throws {
    let app = SplitApp { app in AnyView(told(app).splitViewStyle(look)) }
    try await run(app) { host in
      try await drag(host, from: (11, 1), to: (14, 1), letsGo: false)
      #expect(app.sent.isEmpty)
      switch look {
      case .hairline:
        #expect(host.screenRows[0] == "╭──────── 65% ┳ 35% ──╮")
        #expect(host.screenRows[1] == "│ a           ⠿ b     │")
      default:
        #expect(host.screenRows[0] == "╭─────── 64% ╮┃╭ 36% ─╮")
        #expect(host.screenRows[1] == "│ a          │⠿│ b    │")
      }
      #expect(style(host, 14, 1) == "fg=focus bold")
      // A press focuses the divider, which draws as it did in hand once it is let go.
      try await mouse(host, .release(.left), 14, 1)
      try await mouse(host, .move, 1, 1)
      #expect(style(host, 14, 1) == "fg=focus bold")
      #expect(host.screenRows[0].contains("%"))
      #expect(app.sent == [look == .hairline ? [0.65, 0.35] : [0.6364, 0.3636]])
    }
  }

  @Test
  func `change is sent only when a divider is let go somewhere new`() async throws {
    let app = SplitApp { app in AnyView(told(app)) }
    try await run(app) { host in
      try await mouse(host, .press(.left), 11, 1)
      try await mouse(host, .release(.left), 11, 1)
      try await mouse(host, .press(.left), 11, 1)
      try await mouse(host, .drag(.left), 15, 1)
      try await mouse(host, .drag(.left), 11, 1)
      try await mouse(host, .release(.left), 11, 1)
      #expect(app.sent.isEmpty)
      try await drag(host, from: (11, 1), to: (8, 1))
      #expect(app.sent == [[0.35, 0.65]])
    }
  }

  @Test
  func `a double-click shares two panes out by the sizes and sends that once`()
    async throws
  {
    let app = SplitApp([0.25, 0.75]) { app in AnyView(told(app)) }
    try await run(app) { host in
      try await pressTwice(host, 6, 1)
      #expect(app.sent.isEmpty)
      try await drag(host, from: (6, 1), to: (16, 1))
      try await pressTwice(host, 16, 1)
      #expect(app.sent == [[0.75, 0.25], [0.25, 0.75]])
      #expect(host.screenRows[1] == "│ a   ⠿ b             │")
    }
  }

  @Test
  func `a reset leaves a divider nothing moved where rounding put it`() async throws {
    let app = SplitApp([1, 1, 1]) { app in
      AnyView(told(app, .horizontal, ["a", "b", "c"]))
    }
    try await run(app, columns: 14) { host in
      #expect(host.screenRows[1] == "│ a ⠿ b │ c  │")
      try await pressTwice(host, 8, 1)
      #expect(app.sent.isEmpty)
      #expect(host.screenRows[1] == "│ a │ b ⠿ c  │")
    }
  }

  @Test
  func `a divider put back leaves the reset of another where rounding put it`()
    async throws
  {
    let app = SplitApp([1, 1, 1]) { app in
      AnyView(told(app, .horizontal, ["a", "b", "c"]))
    }
    try await run(app, columns: 20) { host in
      let start = host.screenRows[1].replacing("⠿", with: "│")
      try await drag(host, from: (6, 1), to: (7, 1))
      #expect(host.screenRows[1].replacing("⠿", with: "│") != start)
      try await pressTwice(host, 7, 1)
      try await pressTwice(host, 13, 1)
      #expect(host.screenRows[1].replacing("⠿", with: "│") == start)
    }
  }

  @Test(arguments: [SplitViewStyle.gutter, .tiles])
  func `a split in a card's place stands inside the cells it is shown in`(
    look: SplitViewStyle
  ) async throws {
    let app = SplitApp { _ in
      AnyView(
        SplitView(sizes: [1, 1]) { besideASplit(look) }.grow().splitViewStyle(look)
      )
    }
    try await run(app, columns: 21, rows: 7) { host in
      let found = host.violations(of: [.frameInsideClip])
      #expect(found.isEmpty)
    }
  }

  @Test
  func `the person's shares stay until the program sets other sizes`() async throws {
    let app = SplitApp { app in
      AnyView(told(app, .horizontal, Array(["a", "b", "c"].prefix(app.count))))
    }
    try await run(app) { host in
      try await drag(host, from: (11, 1), to: (16, 1))
      try await host.send(listKey("x"), queued: [])
      #expect(host.screenRows[1] == "│ a             ⠿ b   │")
      try await host.send(listKey("a"), queued: [])
      #expect(host.screenRows[1] == "│ a  ⠿ b              │")
      try await drag(host, from: (5, 1), to: (16, 1))
      try await host.send(listKey("p"), queued: [])
      // A third pane has no size, and the two it joins have the whole: an average share.
      #expect(host.screenRows[1] == "│ a ⠿ b        │ c    │")
    }
  }

  @Test
  func `a split over a binding is moved by the keys and writes each move`() async throws {
    let app = SplitApp { app in
      AnyView(
        SplitView(sizes: app.bound) {
          TextRows("a")
          TextRows("b")
        })
    }
    try await run(app) { host in
      try await host.send(listKey(.tab), queued: [])
      #expect(host.screenRows[0] == "╭───── 50% ┳ 50% ─────╮")
      try await host.send(listKey(.right), queued: [])
      #expect(app.sizes == [0.55, 0.45])
      #expect(host.screenRows[0] == "╭────── 55% ┳ 45% ────╮")
      try await host.send(.key(Key(code: .left, modifiers: [.shift])), queued: [])
      #expect(app.sizes == [0.3, 0.7])
      try await host.send(listKey("="), queued: [])
      #expect(app.sizes == [0.5, 0.5])
    }
  }

  @Test
  func `a split that only tells of a move is moved by the keys after Tab or a press`()
    async throws
  {
    let app = SplitApp { app in
      AnyView(overAField(told(app, .vertical).height(.lines(13))))
    }
    try await run(app, rows: 14) { host in
      try await host.send(listKey(.tab), queued: [])
      try await host.send(listKey(.up), queued: [])
      try await host.send(listKey("="), queued: [])
      #expect(app.sent == [[0.4, 0.6], [0.5, 0.5]])
      // A press on the field takes focus away, and one on the divider brings it back.
      try await mouse(host, .press(.left), 1, 13)
      try await mouse(host, .release(.left), 1, 13)
      try await mouse(host, .press(.left), 5, 6)
      try await mouse(host, .release(.left), 5, 6)
      try await host.send(listKey(.down), queued: [])
      #expect(app.sent == [[0.4, 0.6], [0.5, 0.5], [0.6, 0.4]])
    }
  }

  @Test
  func `a split that tells no one of a move has dividers no one can move`() async throws {
    let app = SplitApp { app in
      AnyView(
        SplitView(sizes: app.sizes) {
          TextRows("a")
          TextRows("b")
        })
    }
    try await run(app) { host in
      try await host.send(listKey(.tab), queued: [])
      try await drag(host, from: (11, 1), to: (16, 1))
      try await mouse(host, .move, 11, 1)
      #expect(host.screenRows[1] == "│ a        │ b        │")
      #expect(style(host, 11, 1) == "fg=border")
    }
  }

  @Test
  func `a divider moves its own two panes and no other`() async throws {
    let app = SplitApp([1, 1, 1]) { app in
      AnyView(told(app, .horizontal, ["a", "b", "c"]))
    }
    try await run(app, columns: 34) { host in
      try await drag(host, from: (11, 1), to: (15, 1))
      #expect(host.screenRows[1] == "│ a            ⠿ b    │ c        │")
      #expect(app.sent == [[0.4667, 0.2, 0.3333]])
      #expect(app.sent[0].reduce(0, +) == 1)
    }
  }

  // MARK: Tip and pointer

  @Test
  func `a divider has no tip beside a pane narrower than six columns`() async throws {
    let app = SplitApp { app in AnyView(told(app)) }
    try await run(app) { host in
      try await drag(host, from: (11, 1), to: (7, 1), letsGo: false)
      #expect(host.screenRows[0] == "╭─ 30% ┳ 70% ─────────╮")
      try await mouse(host, .drag(.left), 6, 1)
      #expect(host.screenRows[0] == "╭─────┳───────────────╮")
    }
  }

  @Test
  func `a stacked divider has no tip in fewer than seventeen columns`() async throws {
    for (columns, line) in [(17, "┣ ↑ 56% ⠿ ↓ 44% ┫"), (16, "┣━━━━━━━⠿━━━━━━┫")] {
      let app = SplitApp { app in AnyView(told(app, .vertical).active(0)) }
      try await run(app, columns: columns, rows: 12) { host in
        #expect(host.screenRows.contains(line), "\(screen(host))")
      }
    }
  }

  @Test
  func `the columns beside a divider light it, and leaving puts it back`() async throws {
    let app = SplitApp { app in AnyView(overAField(told(app))) }
    try await run(app, rows: 5) { host in
      let rest = screen(host)
      for column in [10, 11, 12] {
        try await mouse(host, .move, column, 1)
        #expect(style(host, 11, 1) == "fg=accent")
        #expect(!host.screenRows[0].contains("%"))
      }
      try await mouse(host, .move, 9, 1)
      #expect(style(host, 11, 1) == "fg=border")
      #expect(screen(host) == rest)
    }
  }

  @Test
  func `a divider that cannot move does not light and takes no focus`() async throws {
    let app = SplitApp { app in
      AnyView(
        SplitView(sizes: app.bound) {
          TextRows("a")
          TextRows("b")
        }
        .minimum(.characters(10)))
    }
    try await run(app) { host in
      try await mouse(host, .move, 11, 1)
      try await host.send(listKey(.tab), queued: [])
      #expect(host.screenRows[0] == "╭──────────┬──────────╮")
      #expect(style(host, 11, 0) == "fg=disabled")
      #expect(style(host, 11, 1) == "fg=disabled")
      #expect(!host.keyDeclarations.contains { $0.declaration.label == "move" })
    }
  }

  @Test
  func `the divider of a split view lights under the pointer`() async throws {
    let app = SplitApp { _ in
      AnyView(
        SplitView(
          panes: Binding(
            get: {
              ["a", "b", "c"].map { SplitViewPane(id: $0, sizing: .init(ideal: 3)) }
            },
            set: { _ in })
        ) {
          TextRows("a")
          TextRows("b")
          TextRows("c")
        })
    }
    try await run(app, columns: 13) { host in
      // The first divider has focus from the start.
      try await mouse(host, .move, 8, 1)
      #expect(host.screenRows == ["╭───┳───┬───╮", "│ a ⠿ b ⠿ c │", "╰───┻───┴───╯"])
      #expect(style(host, 8, 1) == "fg=accent")
      #expect(style(host, 4, 0) == "fg=focus bold")
    }
  }

  @Test
  func `a divider in a lower pane has its tip on the line above it`() async throws {
    let app = SplitApp { app in
      AnyView(
        SplitView(.vertical, sizes: [1, 1]) {
          TextRows("top")
          SplitView(sizes: app.bound) {
            TextRows("a")
            TextRows("b")
          }
        }
        .height(.lines(7)))
    }
    try await run(app, rows: 7) { host in
      // The divider has focus from the start.
      #expect(host.screenRows[3] == "├───── 50% ┳ 50% ─────┤")
      #expect(style(host, 7, 3) == "fg=focus bold")
      #expect(style(host, 5, 3) == "fg=border")
      try await drag(host, from: (11, 4), to: (13, 4), letsGo: false)
      #expect(host.screenRows[3] == "├─────── 60% ┳ 40% ───┤")
    }
  }

  @Test
  func `a tip in a lower pane gives way to what stands on the line`() async throws {
    func line(
      upper: [Double] = [], lower: [Double] = [0.65, 0.35], active: Int? = nil,
      pointed: Bool = false
    ) async throws -> String {
      var line = ""
      let app = SplitApp { _ in
        AnyView(
          overAField(
            SplitView(.vertical, sizes: [1, 1]) {
              SplitView(sizes: upper) { ForEach(upper, id: \.self) { TextRows("\($0)") } }
              SplitView(sizes: lower) {
                TextRows("a")
                TextRows("b")
              }
              .active(0)
            }
            .active(active).height(.lines(7)).onChange { _ in }))
      }
      try await run(app, rows: 8) { host in
        if pointed {
          try await mouse(host, .move, 3, 3)
        }
        line = host.screenRows[3]
      }
      return line
    }
    let alone = try await line()
    #expect(alone == "├──────── 65% ┳ 35% ──┤")
    let isHeld = try await line(active: 0)
    #expect(isHeld == "┣━━━ ↑ 50% ⠿ ↓ 50% ━━━┫")
    let isPointedAt = try await line(pointed: true)
    #expect(isPointedAt == "├──────────⠿──┳───────┤")
    let isJoined = try await line(upper: [0.55, 0.45])
    #expect(isJoined == "├───────────┴─┳───────┤")
  }

  // MARK: Joints

  @Test
  func `the grip takes the nearest cell that is no joint`() async throws {
    let app = SplitApp { _ in
      AnyView(
        overAField(
          SplitView {
            SplitView(.vertical, sizes: [1, 1]) {
              TextRows("a")
              TextRows("b")
            }
            SplitView(.vertical, sizes: [1, 2]) {
              TextRows("c")
              TextRows("d")
            }
          }
          .active(0).height(.lines(9)).onChange { _ in }))
    }
    try await run(app, rows: 10) { host in
      // Joints in the middle row and the one above it, so the grip stands under them.
      let cells = host.screenRows[3...5].map { String(Array($0)[11]) }
      #expect(cells == ["┣", "┫", "⠿"], "\(screen(host))")
    }
  }

  @Test
  func `a joint between the shares of a tip stands without the grip`() async throws {
    let app = SplitApp { _ in
      AnyView(
        overAField(
          SplitView(.vertical, sizes: [1, 1]) {
            SplitView {
              TextRows("a")
              TextRows("b")
            }
            TextRows("c")
          }
          .active(0).height(.lines(7)).onChange { _ in }))
    }
    try await run(app, rows: 8) { host in
      #expect(host.screenRows[3] == "┣━━━ ↑ 50% ┻ ↓ 50% ━━━┫", "\(screen(host))")
    }
  }

  @Test
  func `a joint draws in the stronger role of the lines it joins`() async throws {
    let app = SplitApp { app in
      AnyView(
        overAField(
          SplitView(sizes: app.sizes) {
            TextRows("a")
            SplitView(.vertical, sizes: [0.5, 0.5]) {
              TextRows("b")
              TextRows("c")
            }
            .minimum(.lines(3))
            .onChange { _ in }
          }
          .height(.lines(9))
          .onChange { _ in }))
    }
    try await run(app, rows: 10) { host in
      // The stacked divider cannot move; the one it ends at can.
      #expect(style(host, 15, 4) == "fg=disabled")
      #expect(style(host, 11, 4) == "fg=disabled")
      #expect(style(host, 22, 4) == "fg=disabled")
      try await mouse(host, .move, 11, 2)
      #expect(style(host, 11, 4) == "fg=accent")
      #expect(style(host, 22, 4) == "fg=disabled")
      try await mouse(host, .press(.left), 11, 2)
      #expect(style(host, 11, 4) == "fg=focus bold")
      // The grip stands before the joint in the middle.
      #expect(host.screenRows[3].contains("⠿"))
      #expect(host.screenRows[4].contains("┣"))
    }
  }

  // MARK: Panes

  @Test
  func
    `a pane taller than the split scrolls, with its thumb on the ring or beside the divider`()
    async throws
  {
    let app = SplitApp { app in
      AnyView(
        SplitView(sizes: app.sizes) {
          TextRows("a1\na2\na3\na4\na5\na6")
          TextRows("b1\nb2\nb3\nb4\nb5\nb6")
        }
        .height(.lines(5)))
    }
    try await run(app, rows: 5) { host in
      try await mouse(host, .scroll(.down), 3, 2)
      try await mouse(host, .scroll(.down), 15, 2)
      #expect(
        screen(host) == """
          ╭──────────┬──────────╮
          │ a2      █│ b2       █
          │ a3       │ b3       │
          │ a4       │ b4       │
          ╰──────────┴──────────╯
          """)
    }
  }

  @Test
  func `an inset split has its panes' content flush, and nested lines still join`()
    async throws
  {
    func rows(_ look: SplitViewStyle) async throws -> [String] {
      let app = SplitApp { _ in
        AnyView(
          SplitView(sizes: [1, 1]) {
            TextRows("aaaaaaaaaa")
            SplitView(sizes: [1, 1]) {
              TextRows("b")
              TextRows("c")
            }
          }
          .inset().splitViewStyle(look))
      }
      var rows: [String] = []
      try await run(app, rows: 5) { rows = $0.screenRows }
      return rows
    }
    #expect(
      try await rows(.hairline).prefix(3) == [
        "╭──────────┬─────┬────╮", "│aaaaaaaaaa│ b   │ c  │", "╰──────────┴─────┴────╯",
      ])
    #expect(try await rows(.tiles)[1].hasPrefix("│aaaaaaaaa│"))
  }

  @Test(arguments: [true, false])
  func `a card whose content is a split is no card, and the split's panes are`(
    isControlled: Bool
  ) async throws {
    @MainActor
    func screen(_ outer: SplitViewStyle, _ inner: SplitViewStyle) async throws -> String {
      let panes = ["left", "right"].map {
        SplitViewPane(id: $0, sizing: .init(minimum: .content, ideal: 10))
      }
      let app = SplitApp { _ in
        guard isControlled else {
          return AnyView(
            SplitView(sizes: [1, 1]) { besideASplit(inner) }.grow().splitViewStyle(outer))
        }
        return AnyView(
          SplitView(axis: .constant(.horizontal), panes: .constant(panes)) {
            besideASplit(inner)
          }
          .splitViewStyle(outer))
      }
      var text = ""
      try await run(app, columns: 21, rows: 7) {
        text = TesseraWidgetsTests.screen($0)
      }
      return text
    }
    #expect(
      try await screen(.tiles, .tiles) == """
        ╭────────╮ ╭────────╮
        │ a      │ │ b      │
        │        │ ╰────────╯
        │        │
        │        │ ╭────────╮
        │        │ │ c      │
        ╰────────╯ ╰────────╯
        """)
    #expect(
      try await screen(.tiles, .hairline) == """
        ╭────────╮ ╭────────╮
        │ a      │ │ b      │
        │        │ │        │
        │        │ ├────────┤
        │        │ │ c      │
        │        │ │        │
        ╰────────╯ ╰────────╯
        """)
  }

  @Test
  func `a scroll view in a pane reports each change of its size`() async throws {
    var reported: [Int] = []
    let app = SplitApp { app in
      AnyView(
        SplitView(sizes: [1, 1]) {
          TextRows("a")
          ScrollView {
            ForEach(0..<app.count, id: \.self) { TextRows("line \($0)") }
          }
          .onScrollGeometryChange(for: Int.self) {
            $0.contentSize.rows
          } action: { _, rows in
            reported.append(rows)
          }
        }
        .height(.lines(5)))
    }
    app.count = 4
    try await run(app, rows: 5) { host in
      for _ in 0..<3 {
        try await host.send(.key(Key(code: .character("p"))), queued: [])
      }
    }
    #expect(reported == [4, 5, 6, 7])
  }

  @Test
  func `a hidden child is no pane`() async throws {
    let app = SplitApp { _ in
      AnyView(
        SplitView(sizes: [1, 1]) {
          TextRows("a")
          TextRows("b").hidden()
          TextRows("c")
        })
    }
    try await run(app) { host in
      #expect(host.screenRows[1] == "│ a        │ c        │")
    }
  }

  @Test(arguments: [true, false])
  func `a pane comes back with the share it had`(isBound: Bool) async throws {
    let app = SplitApp([0.2, 0.3, 0.5]) { app in
      let split = SplitView(sizes: isBound ? app.bound : .constant(app.sizes)) {
        TextRows("a")
        TextRows("b").hidden(app.hides)
        TextRows("c")
      }
      return AnyView(isBound ? split : split.onChange { app.sent.append($0) })
    }
    /// The panes' row, whether or not a divider has focus.
    func panes(_ host: any ScenarioHost) -> String {
      String(host.screenRows[1].map { $0 == "┃" || $0 == "⠿" ? "│" : $0 })
    }
    try await run(app, columns: 34) { host in
      try await host.send(listKey("x"), queued: [])
      #expect(panes(host) == "│ a       │ c                    │")
      try await drag(host, from: (10, 1), to: (11, 1))
      #expect(panes(host) == "│ a        │ c                   │")
      #expect((isBound ? app.sizes : app.sent.last) == [0.2258, 0.3, 0.4742])
      try await host.send(listKey("x"), queued: [])
      #expect(panes(host) == "│ a     │ b       │ c            │")
    }
  }

  @Test
  func `a hidden pane keeps its minimum and its handle to itself`() async throws {
    let app = SplitApp { app in
      AnyView(
        SplitView(sizes: [0.5, 0.2, 0.3]) {
          TextRows("a").hidden(app.hides)
          TextRows("b").hidden(!app.hides)
          TextRows("c")
        }
        .minimums([nil, .characters(20)]).active(1))
    }
    try await run(app, columns: 34) { host in
      #expect(host.screenRows[1] == "│ a                 │ c          │")
      try await host.send(listKey("x"), queued: [])
      #expect(host.screenRows[1] == "│ b                  ⠿ c         │")
    }
  }

  @Test(arguments: [Axis.horizontal, .vertical], [SplitViewStyle.hairline, .gutter])
  func `a minimum past any screen leaves the first pane in sight`(
    direction: Axis, look: SplitViewStyle
  ) async throws {
    let app = SplitApp { app in
      AnyView(
        told(app, direction, ["a", "b", "c"]).minimum(.characters(.max))
          .splitViewStyle(look))
    }
    try await run(app, rows: 12) { host in
      #expect(host.screenRows[1].hasPrefix("│ a"))
      #expect(!screen(host).contains("b"))
    }
  }

  @Test
  func `a pane without blank columns keeps one for its thumb`() async throws {
    let rows = Array(repeating: "abcdefghi", count: 5).joined(separator: "\n")
    let app = SplitApp { app in
      AnyView(
        SplitView(sizes: [1, 1]) {
          if app.hides {
            ScrollView { TextRows(rows) }
          } else {
            TextRows(rows)
          }
          TextRows(rows + "\nj")
        }
        .inset().height(.lines(5)))
    }
    try await run(app, columns: 21, rows: 5) { host in
      #expect(host.screenRows[1] == "│abcdefgh█│abcdefghi█")
      #expect(host.screenRows[2] == "│i        │abcdefghi│")
      try await host.send(listKey("x"), queued: [])
      #expect(host.screenRows[1] == "│abcdefgh█│abcdefghi█")
    }
  }

  @Test
  func
    `the height is the content's, twelve rows stacked, or what a split that grows is given`()
    async throws
  {
    func rows(_ split: some View) async throws -> Int {
      var rows = 0
      let app = SplitApp { _ in
        AnyView(VStack(spacing: .none) { split }.frame(minHeight: .lines(20)))
      }
      try await run(app, rows: 20) { host in
        rows = host.screenRows.count { !$0.allSatisfy { $0 == " " } }
      }
      return rows
    }
    func split(_ direction: Axis) -> SplitView<some View> {
      SplitView(direction) {
        TextRows("a\nb")
        TextRows("c")
      }
    }
    #expect(try await rows(split(.horizontal)) == 4)
    #expect(try await rows(split(.vertical)) == 12)
    #expect(try await rows(split(.horizontal).height(.fraction(0.5))) == 10)
    #expect(try await rows(split(.vertical).grow(1)) == 20)
  }

  @Test
  func `sizes are scaled, and a pane without one shares what the others leave`() {
    #expect(SplitNotes.shares(of: [2, 6], count: 2) == [0.25, 0.75])
    #expect(SplitNotes.shares(of: [0.5, 0, -1], count: 3) == [0.5, 0.25, 0.25])
    #expect(SplitNotes.shares(of: [], count: 2) == [0.5, 0.5])
    let ninths = SplitNotes.shares(of: [2, 4], count: 3).map { ($0 * 9).rounded() }
    #expect(ninths == [2, 4, 3])
  }
}
