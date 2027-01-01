import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A terminal that tells every role apart.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A program holding the panes of one split, each showing its identifier, as a button
/// where the pane is to take presses and focus.
@MainActor
private final class Program: @MainActor Application {
  var panes: [SplitViewPane]
  var axis: Axis
  /// Whether the program holds the sizes the split asks for.
  let takes: Bool
  let isConstant: Bool
  let hasButtons: Bool
  /// The panes whose button was pressed.
  private(set) var pressed: [String] = []
  /// The keys no view took.
  private(set) var applied: [KeyCode] = []
  /// The sizes the split asked for, the ideal of each pane.
  private(set) var asked: [[Int]] = []

  var body: some View {
    // A split counts its content's own children, so a third pane has its own branch.
    if panes.count == 3 {
      SplitView(axis: axisBinding, panes: isConstant ? .constant(panes) : binding) {
        content(of: 0)
        content(of: 1)
        content(of: 2)
      }
    } else {
      SplitView(axis: axisBinding, panes: isConstant ? .constant(panes) : binding) {
        content(of: 0)
        content(of: 1)
      }
    }
  }

  private var axisBinding: Binding<Axis> {
    Binding(get: { self.axis }, set: { self.axis = $0 })
  }

  private var binding: Binding<[SplitViewPane]> {
    Binding(
      get: { self.panes },
      set: { panes in
        self.asked.append(panes.map(\.sizing.ideal))
        if self.takes {
          self.panes = panes
        }
      })
  }

  var ideals: [Int] { panes.map(\.sizing.ideal) }

  init(
    _ panes: [SplitViewPane], axis: Axis = .horizontal, takes: Bool = true,
    isConstant: Bool = false, hasButtons: Bool = false
  ) {
    self.panes = panes
    self.axis = axis
    self.takes = takes
    self.isConstant = isConstant
    self.hasButtons = hasButtons
  }

  @ViewBuilder
  private func content(of index: Int) -> some View {
    let name = "\(panes[index].id.base)"
    if hasButtons {
      Button(name) { self.pressed.append(name) }
    } else {
      Text(name)
    }
  }

  /// Letters, which no divider takes, act from the program's side: c collapses the second
  /// pane, k shows it again, and h collapses the first.
  func apply(_ event: InputEvent) {
    guard case .key(let key) = event else {
      return
    }
    applied.append(key.code)
    switch key.code {
    case .character("c"):
      panes[1].isCollapsed = true
    case .character("k"):
      panes[1].isCollapsed = false
    case .character("x"):
      panes[0].isCollapsed = true
    default:
      break
    }
  }
}

private func pane(
  _ id: String, _ ideal: Int, defaultIdeal: Int? = nil, minimum: Int = 2,
  maximum: Int? = nil
) -> SplitViewPane {
  SplitViewPane(
    id: id,
    sizing: .init(
      minimum: .cells(minimum), ideal: ideal, defaultIdeal: defaultIdeal,
      maximum: maximum))
}

/// Two panes of 10 columns each beside a divider, in 21 columns.
private func pair() -> [SplitViewPane] {
  [pane("a", 10), pane("b", 10)]
}

/// Shows `program` with `columns` by `rows` cells inside the ring of its split, which is
/// where every column and row below counts from.
@MainActor
private func run(
  _ program: Program, columns: Int = 21, rows: Int = 3, terminal: TerminalProfile = probe,
  _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
) async throws {
  var registry = ApplicationRegistry()
  registry.register("split", viewports: [.desktop]) { program }
  try await registry.withHeadlessHost(
    "split", at: .custom(TerminalSize(columns: columns + 2, rows: rows + 2)),
    terminal: terminal,
    body)
}

private func key(_ code: KeyCode, _ modifiers: Modifiers = []) -> InputEvent {
  .key(Key(code: code, modifiers: modifiers))
}

private func mouse(_ kind: MouseEventKind, _ column: Int, _ row: Int = 0) -> InputEvent {
  .mouse(
    MouseEvent(kind: kind, position: TerminalPosition(column: column + 1, row: row + 1)))
}

@MainActor
private func send(_ host: any ScenarioHost, _ events: InputEvent...) async throws {
  for event in events {
    try await host.send(event, queued: [])
  }
}

@MainActor
private func clickTwice(_ host: any ScenarioHost, _ column: Int, _ row: Int = 0)
  async throws
{
  try await host.send(
    mouse(.press(.left), column, row), at: .zero,
    queued: [
      mouse(.release(.left), column, row), mouse(.press(.left), column, row),
      mouse(.release(.left), column, row),
    ],
    queuedAt: [.zero, .milliseconds(100), .milliseconds(100)],
    advancesClock: false)
}

/// The columns of the first row holding a divider.
@MainActor
private func dividers(_ host: any ScenarioHost) -> [Int] {
  host.screenRows[1].dropFirst().dropLast().enumerated().compactMap { column, character in
    "│┃|".contains(character) ? column : nil
  }
}

/// The rows of the first column holding a stacked split's divider.
@MainActor
private func stackedDividers(_ host: any ScenarioHost) -> [Int] {
  host.screenRows.dropFirst().dropLast().enumerated().compactMap { row, text in
    "─━-".contains(text.dropFirst().first ?? " ") ? row : nil
  }
}

/// The attributes and colours of the cell at `column` of `row`.
@MainActor
private func style(_ host: any ScenarioHost, _ column: Int, _ row: Int = 0) -> Set<String>
{
  let run = host.screen.styleRuns.first {
    $0.row == row + 1 && ($0.column..<($0.column + $0.columns)).contains(column + 1)
  }
  return Set((run?.style ?? "").split(separator: " ").map(String.init))
}

@MainActor
private func isFocusedDivider(_ host: any ScenarioHost, _ column: Int) -> Bool {
  host.screenRows[1].dropFirst(column + 1).first == "┃"
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct SplitViewDividerTests {
  @Test
  func `arrows along the axis move the divider a cell, and five with Shift`() async throws
  {
    let program = Program(pair())
    try await run(program) { host in
      try await send(host, key(.right))
      #expect(dividers(host) == [11])
      try await send(host, key(.left), key(.left))
      #expect(dividers(host) == [9])
      try await send(host, key(.right, .shift))
      #expect(dividers(host) == [14])
      try await send(host, key(.left, .shift))
      #expect(dividers(host) == [9])
      #expect(program.ideals == [9, 11])
      #expect(program.applied.isEmpty)
    }
  }

  @Test
  func `a stacked split moves with Up and Down and leaves Left and Right`() async throws {
    let program = Program([pane("a", 4), pane("b", 4)], axis: .vertical)
    try await run(program, columns: 6, rows: 9) { host in
      try await send(host, key(.down))
      #expect(stackedDividers(host) == [5])
      try await send(host, key(.up), key(.up))
      #expect(stackedDividers(host) == [3])
      try await send(host, key(.left), key(.right))
      #expect(program.applied == [.left, .right])
      #expect(program.ideals == [3, 5])
    }
  }

  @Test
  func `a key at a limit writes nothing and reaches no one else`() async throws {
    let program = Program([pane("a", 10, maximum: 12), pane("b", 10, minimum: 7)])
    try await run(program) { host in
      try await send(host, key(.right, .shift))
      #expect(dividers(host) == [12])
      try await send(host, key(.right), key(.right, .shift))
      #expect(program.asked == [[12, 8]])
      #expect(program.applied.isEmpty)
      // The trailing pane's minimum is the nearer limit on the other side of 12.
      try await send(host, key(.left, .shift), key(.left, .shift), key(.left, .shift))
      #expect(dividers(host) == [2])
    }
  }

  @Test
  func `Tab moves between the dividers, and Tab and Esc are not taken`() async throws {
    let program = Program([pane("a", 6), pane("b", 6), pane("c", 6)])
    try await run(program, columns: 20) { host in
      #expect(isFocusedDivider(host, 6))
      try await send(host, key(.tab))
      #expect(isFocusedDivider(host, 13))
      try await send(host, key(.right))
      #expect(dividers(host) == [6, 14])
      try await send(host, key(.escape))
      #expect(program.applied == [.escape])
    }
  }

  @Test
  func `moving one divider leaves a third pane its cells`() async throws {
    // 40 columns give ideals of 10 their share of 8 spare cells: 13, 13, 12.
    let program = Program([pane("a", 10), pane("b", 10), pane("c", 10)])
    try await run(program, columns: 40) { host in
      #expect(dividers(host) == [13, 27])
      try await send(host, key(.right))
      #expect(dividers(host) == [14, 27])
      #expect(program.ideals == [14, 12, 12])
    }
  }

  @Test
  func `equals shares the pair's cells by the default ideals`() async throws {
    let program = Program([pane("a", 25), pane("b", 50), pane("c", 25)])
    try await run(program, columns: 102) { host in
      #expect(dividers(host) == [25, 76])
      // The divider of b and c, five cells towards b.
      try await send(
        host, mouse(.press(.left), 76), mouse(.drag(.left), 71),
        mouse(.release(.left), 71))
      #expect(dividers(host) == [25, 71])
      #expect(program.ideals == [25, 45, 30])
      // A click on the divider of a and b focuses it.
      try await send(host, mouse(.press(.left), 25), mouse(.release(.left), 25))
      #expect(program.asked.count == 1)
      try await send(host, key(.character("=")))
      #expect(dividers(host) == [23, 71])
      #expect(program.ideals == [23, 47, 30])
    }
  }

  @Test
  func `a double click resets the pair as equals does`() async throws {
    let program = Program([
      pane("a", 14, defaultIdeal: 5), pane("b", 6, defaultIdeal: 15),
    ])
    try await run(program) { host in
      #expect(dividers(host) == [14])
      try await clickTwice(host, 14)
      #expect(dividers(host) == [5])
      #expect(program.ideals == [5, 15])
    }
  }

  @Test
  func `a reset of panes with cells to spare leaves a divider nothing moved`()
    async throws
  {
    // 60 cells give ideals of 10 and 30 ten more each, not a quarter and the rest.
    let program = Program([pane("a", 10), pane("b", 30)])
    try await run(program, columns: 61) { host in
      #expect(dividers(host) == [20])
      try await send(host, key(.character("=")))
      #expect(dividers(host) == [20])
      try await send(host, key(.right))
      #expect(dividers(host) == [21])
      try await send(host, key(.character("=")))
      #expect(dividers(host) == [20])
    }
  }

  @Test
  func `a reset stops at a pane's limit`() async throws {
    let program = Program([
      pane("a", 14, defaultIdeal: 1), pane("b", 6, defaultIdeal: 19, maximum: 12),
    ])
    try await run(program) { host in
      try await send(host, key(.character("=")))
      #expect(program.ideals == [8, 12])
      #expect(dividers(host) == [8])
    }
  }

  @Test
  func `a reset of two default ideals of zero shares evenly`() async throws {
    let program = Program([
      pane("a", 14, defaultIdeal: 0, minimum: 0),
      pane("b", 5, defaultIdeal: 0, minimum: 0),
    ])
    try await run(program, columns: 20) { host in
      try await send(host, key(.character("=")))
      #expect(program.ideals == [10, 9])
    }
  }

  @Test
  func `a press one cell beside the divider takes hold of it, over the pane's button`()
    async throws
  {
    for column in [9, 10, 11] {
      let program = Program(pair(), hasButtons: true)
      try await run(program) { host in
        try await send(host, mouse(.press(.left), column))
        #expect(isFocusedDivider(host, 10), "pressed column \(column)")
        try await send(
          host, mouse(.drag(.left), column + 3), mouse(.release(.left), column + 3))
        #expect(dividers(host) == [13], "pressed column \(column)")
        #expect(program.pressed.isEmpty, "pressed column \(column)")
      }
    }
  }

  @Test
  func `a divider's own cell is its own beside another divider's grab zone`() async throws
  {
    let program = Program([pane("a", 6), pane("b", 6, minimum: 0), pane("c", 6)])
    try await run(program, columns: 20) { host in
      try await send(
        host, mouse(.press(.left), 13), mouse(.drag(.left), 7),
        mouse(.release(.left), 7))
      #expect(dividers(host) == [6, 7])
      try await send(
        host, mouse(.press(.left), 6), mouse(.drag(.left), 3),
        mouse(.release(.left), 3))
      #expect(dividers(host) == [3, 7])
    }
  }

  @Test
  func `a press two cells from the divider is the pane's`() async throws {
    let program = Program([pane("abcdefghij", 10), pane("b", 10)], hasButtons: true)
    try await run(program) { host in
      try await send(host, mouse(.press(.left), 8), mouse(.release(.left), 8))
      #expect(program.pressed == ["abcdefghij"])
      #expect(program.asked.isEmpty)
    }
  }

  @Test
  func `a press and release with no movement writes nothing`() async throws {
    let program = Program(pair(), hasButtons: true)
    try await run(program) { host in
      try await send(host, mouse(.press(.left), 11), mouse(.release(.left), 11))
      #expect(program.asked.isEmpty)
      #expect(program.pressed.isEmpty)
    }
  }

  @Test
  func `a drag past a limit and back follows the pointer again`() async throws {
    let program = Program([pane("a", 10, maximum: 13), pane("b", 10, minimum: 4)])
    try await run(program) { host in
      try await send(host, mouse(.press(.left), 10), mouse(.drag(.left), 20, 2))
      #expect(dividers(host) == [13])
      try await send(host, mouse(.drag(.left), 0, 1))
      #expect(dividers(host) == [2])
      try await send(host, mouse(.drag(.left), 12), mouse(.release(.left), 12))
      #expect(dividers(host) == [12])
    }
  }

  @Test
  func `a drag of a stacked split reads rows from the handle's own`() async throws {
    let program = Program(
      [pane("a", 4), pane("b", 4)], axis: .vertical, hasButtons: true)
    try await run(program, columns: 6, rows: 9) { host in
      try await send(
        host, mouse(.press(.left), 0, 4), mouse(.drag(.left), 5, 6),
        mouse(.release(.left), 5, 6))
      #expect(stackedDividers(host) == [6])
      #expect(program.ideals == [6, 2])
      #expect(program.pressed.isEmpty)
      try await send(
        host, mouse(.press(.left), 3, 6), mouse(.drag(.left), 3, 4),
        mouse(.release(.left), 3, 4))
      #expect(stackedDividers(host) == [4])
    }
  }

  @Test
  func `the row on each side of a stacked split's divider is the pane's`() async throws {
    let program = Program(
      [pane("a", 4), pane("b", 4)], axis: .vertical, hasButtons: true)
    try await run(program, columns: 6, rows: 9) { host in
      #expect(stackedDividers(host) == [4])
      try await send(host, mouse(.press(.left), 1, 5), mouse(.release(.left), 1, 5))
      #expect(program.pressed == ["b"])
      try await send(host, mouse(.press(.left), 0, 3), mouse(.drag(.left), 0, 7))
      #expect(program.asked.isEmpty)
    }
  }

  @Test
  func `a held divider stays under the pointer when the split is resized`() async throws {
    let program = Program([pane("a", 10), pane("b", 10), pane("c", 10)])
    try await run(program, columns: 32) { host in
      #expect(dividers(host) == [10, 21])
      // Held by the cell right of the second divider.
      try await send(
        host, mouse(.press(.left), 22), .resize(TerminalSize(columns: 62 + 2, rows: 5)))
      #expect(dividers(host) == [20, 41])
      try await send(host, mouse(.drag(.left), 24))
      #expect(dividers(host) == [20, 23])
      try await send(host, mouse(.drag(.left), 24))
      #expect(dividers(host) == [20, 23])
      #expect(program.asked.count == 1)
    }
  }

  @Test
  func `a held divider stays under the pointer when a pane before it goes`() async throws
  {
    let program = Program([pane("a", 6), pane("b", 6), pane("c", 6)])
    try await run(program, columns: 20) { host in
      try await send(
        host, mouse(.press(.left), 13), mouse(.drag(.left), 14), key(.character("x")))
      try await send(host, mouse(.drag(.left), 14))
      #expect(dividers(host) == [14])
      let asked = program.asked.count
      try await send(host, mouse(.drag(.left), 14))
      #expect(dividers(host) == [14])
      #expect(program.asked.count == asked)
    }
  }

  @Test
  func `a release with no drag since the press writes nothing`() async throws {
    let program = Program([pane("a", 10), pane("b", 10), pane("c", 10)])
    try await run(program, columns: 32) { host in
      try await send(host, mouse(.press(.left), 21), mouse(.release(.left), 18))
      #expect(program.asked.isEmpty)
      // The layout moves the divider away from the pointer, which has not moved.
      try await send(
        host, mouse(.press(.left), 21), .resize(TerminalSize(columns: 62 + 2, rows: 5)),
        mouse(.release(.left), 21))
      #expect(program.asked.isEmpty)
      #expect(dividers(host) == [20, 41])
    }
  }

  @Test
  func `a program that keeps its sizes keeps the divider where it is`() async throws {
    let program = Program(pair(), takes: false)
    try await run(program) { host in
      try await send(
        host, mouse(.press(.left), 10), mouse(.drag(.left), 13), mouse(.drag(.left), 14),
        mouse(.release(.left), 14))
      #expect(dividers(host) == [10])
      #expect(program.asked == [[13, 7], [14, 6], [14, 6]])
    }
  }

  @Test
  func `a drag ends when a pane beside its divider goes`() async throws {
    let program = Program([pane("a", 6), pane("b", 6), pane("c", 6)])
    try await run(program, columns: 20) { host in
      try await send(
        host, mouse(.press(.left), 6), key(.character("c")), mouse(.drag(.left), 9))
      try await send(host, key(.character("k")), mouse(.drag(.left), 10))
      #expect(program.asked.isEmpty)
      #expect(dividers(host) == [6, 13])
    }
  }

  @Test
  func `a drag ends when its divider loses focus`() async throws {
    let program = Program([pane("a", 6), pane("b", 6), pane("c", 6)])
    try await run(program, columns: 20) { host in
      try await send(host, mouse(.press(.left), 6), key(.tab), mouse(.drag(.left), 9))
      #expect(program.asked.isEmpty)
      #expect(isFocusedDivider(host, 13))
    }
  }

  @Test
  func `keys that arrive together each move the divider`() async throws {
    let program = Program(pair())
    try await run(program) { host in
      try await host.send(key(.right), queued: [key(.right), key(.right)])
      #expect(dividers(host) == [13])
    }
  }

  @Test
  func `a pane held at its content's width moves from where it is drawn`() async throws {
    let program = Program([
      SplitViewPane(id: "abcdefghijkl", sizing: .init(minimum: .content, ideal: 4)),
      pane("b", 16),
    ])
    try await run(program) { host in
      #expect(dividers(host) == [14])
      try await send(host, key(.right))
      #expect(dividers(host) == [15])
      try await send(host, key(.left, .shift))
      #expect(dividers(host) == [14])
    }
  }

  @Test
  func `the divider is light at rest and heavy and bold with focus`() async throws {
    let program = Program([pane("a", 6), pane("b", 6), pane("c", 6)])
    try await run(program, columns: 20) { host in
      #expect(
        host.screenRows[1].dropFirst().dropLast().filter { "│┃".contains($0) } == "┃│")
      #expect(style(host, 6).isSuperset(of: ["bold", "fg=focus"]))
      #expect(style(host, 13) == ["fg=border"])
    }
  }

  @Test
  func `in ASCII the focused divider is the same line, bold`() async throws {
    let program = Program(pair())
    var terminal = probe
    terminal.glyphs = .ascii
    try await run(program, terminal: terminal) { host in
      #expect(host.screenRows[1].dropFirst().dropLast().contains("|"))
      #expect(style(host, 10).contains("bold"))
      try await send(host, key(.right))
      #expect(dividers(host) == [11])
    }
  }

  @Test
  func `without colour the focused divider is told by its line and weight`() async throws
  {
    let program = Program(pair())
    var terminal = probe
    terminal.colors = .none
    try await run(program, terminal: terminal) { host in
      #expect(isFocusedDivider(host, 10))
      #expect(style(host, 10) == ["bold"])
    }
  }

  @Test
  func `panes held at their sizes leave a disabled divider that is no stop`() async throws
  {
    let program = Program(
      [pane("a", 10, minimum: 10, maximum: 10), pane("b", 10, minimum: 10)],
      hasButtons: true)
    try await run(program) { host in
      #expect(style(host, 10) == ["fg=disabled"])
      #expect(!isFocusedDivider(host, 10))
      try await send(host, key(.right), key(.character("=")))
      #expect(program.applied == [.right, .character("=")])
      // The cell beside the divider is the pane's.
      try await send(host, mouse(.press(.left), 1), mouse(.release(.left), 1))
      #expect(program.pressed == ["a"])
      #expect(program.asked.isEmpty)
    }
  }

  @Test
  func `constant panes leave a divider at rest that takes nothing`() async throws {
    let program = Program(
      [pane("abcdefghij", 10), pane("b", 10)], isConstant: true, hasButtons: true)
    try await run(program) { host in
      #expect(host.screenRows[1].dropFirst().dropLast().contains("│"))
      #expect(style(host, 10) == ["fg=border"])
      try await send(host, key(.right))
      #expect(program.applied == [.right])
      try await send(host, mouse(.press(.left), 8), mouse(.release(.left), 8))
      #expect(program.pressed == ["abcdefghij"])
    }
  }

  @Test
  func `the legend offers the move and the reset of a focused divider`() async throws {
    let program = Program(pair())
    try await run(program) { host in
      let listed = host.keyDeclarations.map(\.declaration).filter(\.isListed)
      #expect(listed.map(\.label) == ["move", "move", "reset"])
      #expect(
        listed.map(\.key) == [
          KeyPattern(.left), KeyPattern(.right), KeyPattern(.character("=")),
        ])
    }
  }
}
