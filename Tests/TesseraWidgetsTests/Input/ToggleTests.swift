import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// One toggle, the program holding its state and every state it was asked for.
@MainActor
private final class ToggleApp: @MainActor Application {
  var isOn: Bool
  var asked: [Bool] = []
  /// The keys no view took.
  private(set) var applied: [InputEvent] = []
  let style: BuiltInToggleStyle
  let hint: String?
  let label: String?
  let isDisabled: Bool
  /// Whether the sides are named past what a narrow row holds.
  let hasLongNames: Bool
  /// Whether the program sets `isOn` to what the toggle asks for.
  let answers: Bool

  var body: some View {
    var control = Toggle(label, isOn: isOn).disabled(isDisabled)
    if let hint {
      control = control.hint(hint)
    }
    if hasLongNames {
      control = control.labels(off: longNames.off, on: longNames.on)
    }
    let asking = control.onChange {
      self.asked.append($0)
      if self.answers {
        self.isOn = $0
      }
    }
    .toggleStyle(style)
    // A line under the toggle, so a pointer can leave it.
    return VStack {
      asking
      TextRows("below")
    }
  }

  init(
    _ label: String? = "Wrap text", isOn: Bool = false,
    style: BuiltInToggleStyle = .automatic, hint: String? = nil, isDisabled: Bool = false,
    answers: Bool = true,
    hasLongNames: Bool = false
  ) {
    self.label = label
    self.isOn = isOn
    self.style = style
    self.hint = hint
    self.isDisabled = isDisabled
    self.answers = answers
    self.hasLongNames = hasLongNames
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

private let longNames = (off: "Follow the system", on: "Always use the dark theme")
private let space = listKey(" ")
private let tab = listKey(.tab)

@MainActor
private func makeGraph(for app: ToggleApp, columns: Int = 40, rows: Int = 4) -> ViewGraph
{
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
@discardableResult
private func send(_ event: InputEvent, to app: ToggleApp, _ graph: ViewGraph)
  -> EventDisposition
{
  Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
}

private func mouse(_ kind: MouseEventKind, column: Int, row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

@MainActor
private func click(column: Int, row: Int = 0, _ app: ToggleApp, _ graph: ViewGraph) {
  send(mouse(.press(.left), column: column, row: row), to: app, graph)
  send(mouse(.release(.left), column: column, row: row), to: app, graph)
}

@MainActor
private func toggleNode(in graph: ViewGraph) throws -> NodeDiagnostics {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.role == "switch" })
}

/// The difference between what `root` draws and `wireframe` on a screen of its rows, or
/// `nil` when they are the same cell for cell. A call that names its fence in literals pins
/// it for `tessera conform`.
@MainActor
private func difference<Root: View>(
  from wireframe: Wireframe, columns: Int, profile: TerminalProfile = listProbe,
  of root: @escaping @MainActor () -> Root
) async throws -> String? {
  let screen = try await listScreen(
    of: { ListViewApp(root) }, columns: columns, rows: wireframe.rowCount,
    profile: profile)
  return wireframe.difference(from: screen, column: 0, row: 0, isWholeScreen: true).map {
    "\($0)"
  }
}

// MARK: - The page's samples

/// The samples of the page's default state.
@MainActor
@ViewBuilder
private func defaultSample() -> some View {
  VStack(spacing: .sm) {
    Toggle("Wrap text", isOn: true).hint("Fold lines to fit the pane")
    Toggle("Clock on lines", isOn: false)
    Toggle("Sync preferences", isOn: true).disabled(reason: "Managed by your team")
    Toggle("Offline mode", isOn: false).disabled()
    Toggle("Auto-scroll", isOn: true).toggleStyle(.compactSwitch)
    Toggle("Show dotfiles", isOn: false).toggleStyle(.compactSwitch)
    Toggle("Group by owner", isOn: true).disabled(reason: "Locked").toggleStyle(
      .compactSwitch)
    Toggle("Telemetry", isOn: false).toggleStyle(.segmented)
    Toggle("Theme", isOn: true).labels(off: "Light", on: "Dark").toggleStyle(.segmented)
    Toggle("Mode", isOn: false).labels(off: "dry", on: "live").disabled()
      .toggleStyle(.segmented)
  }
}

@MainActor
@ViewBuilder
private func narrowSample() -> some View {
  VStack(spacing: .sm) {
    Toggle("Hide blank rows in the pane", isOn: true)
    Toggle("Auto-scroll", isOn: true).toggleStyle(.compactSwitch)
    Toggle("Send telemetry", isOn: false).toggleStyle(.segmented)
  }
}

@MainActor
@ViewBuilder
private func previewSample() -> some View {
  VStack(spacing: .sm) {
    Toggle("Hide blank rows", isOn: true).hint("Closes up the gaps in a report")
    Toggle("Mute the bell", isOn: true).toggleStyle(.compactSwitch)
    Toggle("Theme", isOn: true).labels(off: "Light", on: "Dark").toggleStyle(.segmented)
  }
}

@MainActor
@ViewBuilder
private func asciiSample() -> some View {
  VStack(spacing: .sm) {
    Toggle("Wrap text", isOn: true).hint("Fold lines to fit the pane")
    Toggle("Clock on lines", isOn: false)
    Toggle("Auto-scroll", isOn: true).toggleStyle(.compactSwitch)
    Toggle("Show dotfiles", isOn: false).toggleStyle(.compactSwitch)
    Toggle("Theme", isOn: true).labels(off: "Light", on: "Dark").toggleStyle(.segmented)
    Toggle("Sync preferences", isOn: true).disabled(reason: "Managed by your team")
    Toggle("Offline mode", isOn: false).disabled()
  }
}

/// The four toggles the page draws focused, one of each place focus shows.
@MainActor
@ViewBuilder
private func focusedSample() -> some View {
  VStack(spacing: .sm) {
    Toggle("Wrap text", isOn: true).hint("Fold lines to fit the pane")
    Toggle("Auto-scroll", isOn: true).toggleStyle(.compactSwitch)
    Toggle("Telemetry", isOn: false).toggleStyle(.segmented)
    Toggle(isOn: true)
  }
}

@MainActor
@ViewBuilder
private func fieldSample() -> some View {
  VStack(spacing: .sm) {
    Field("Wrap text") { Toggle(isOn: true) }.fieldStyle(.grid)
    Field("Auto-update") { Toggle(isOn: true) }.fieldStyle(.grid)
    Field("Clock") { Toggle(isOn: false) }.fieldStyle(.grid)
    Field("Offline mode") { Toggle(isOn: false).disabled(true) }
      .disabledAround()
      .fieldStyle(.grid)
  }
}

@MainActor
@ViewBuilder
private func fieldLineSample() -> some View {
  VStack(spacing: .sm) {
    Field("Wrap text") { Toggle(isOn: true).hint("Fold long lines") }.fieldStyle(.grid)
    Field("Auto-update") {
      Toggle(isOn: false).disabled(reason: "Managed by your team")
    }
    .hint("Checked each day")
    .fieldStyle(.grid)
  }
}

@MainActor
@ViewBuilder
private func rowFieldSample() -> some View {
  VStack(spacing: .sm) {
    Field("Wrap text") { Toggle(isOn: true) }.fieldStyle(.row)
    Field("Clock") { Toggle(isOn: false).hint("Fold long lines") }.fieldStyle(.row)
    Field("Auto-update") {
      Toggle(isOn: false).disabled(reason: "Managed by your team at work")
    }.fieldStyle(.row)
  }
}

private let switchProbeMono = TerminalProfile(
  colors: .none, theme: .probe, environment: ["NO_COLOR": "1"])

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Switch kind` {
  // MARK: The page's wireframes

  @Test(arguments: [("default-80", 80), ("default-40", 40)])
  func `the default state is the page's wireframe`(id: String, columns: Int) async throws
  {
    let difference = try await listDifference(
      kind: "switch", id: id, columns: columns
    ) { defaultSample().inert() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `twenty columns wrap the label and drop the sides under it`() async throws {
    let difference = try await difference(
      from: Wireframe.fence("docs/design/kinds/switch.md", "narrow-20"), columns: 20
    ) { narrowSample().inert() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [("preview-80", 80), ("preview-40", 40)])
  func `the preview is the page's wireframe`(id: String, columns: Int) async throws {
    let difference = try await listDifference(
      kind: "switch", id: id, columns: columns
    ) { previewSample().inert() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [
    ("flip-80", 80, false), ("flip-40", 40, false), ("flip-step-1-80", 80, true),
    ("flip-step-1-40", 40, true),
  ])
  func `a flip turns only the box`(id: String, columns: Int, isOn: Bool) async throws {
    let difference = try await listDifference(kind: "switch", id: id, columns: columns) {
      Toggle("Wrap text", isOn: isOn).hint("Fold lines to fit the pane").inert()
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [80, 40])
  func `each toggle with focus shows it where the page draws it`(columns: Int)
    async throws
  {
    let wireframe =
      try columns == 80
      ? Wireframe.fence("docs/design/kinds/switch.md", "focused-80")
      : Wireframe.fence("docs/design/kinds/switch.md", "focused-40")
    // The page draws the four focused together and a screen focuses one, so each toggle's
    // rows come from a screen where it has the focus: the first from launch, and each Tab
    // the next.
    let rows = [0..<3, 3..<5, 5..<7, 7..<8]
    var composed: ScreenGrid?
    for (index, range) in rows.enumerated() {
      let screen = try await listScreen(
        of: { ListViewApp { focusedSample() } }, columns: columns,
        rows: wireframe.rowCount, keys: Array(repeating: tab, count: index))
      if composed == nil {
        composed = screen
      } else {
        composed?.rows.replaceSubrange(range, with: screen.rows[range])
      }
    }
    let difference = wireframe.difference(
      from: try #require(composed), column: 0, row: 0, isWholeScreen: true)

    #expect(difference == nil, "\(String(describing: difference))")
  }

  @Test(arguments: [80, 40])
  func `in a field a toggle with no label is the word true or false`(columns: Int)
    async throws
  {
    let wireframe =
      try columns == 80
      ? Wireframe.fence("docs/design/kinds/switch.md", "form-row-80")
      : Wireframe.fence("docs/design/kinds/switch.md", "form-row-40")
    let difference = try await difference(from: wireframe, columns: columns) {
      fieldSample()
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [80, 40])
  func `a toggle in a field draws its hint or reason under its word`(columns: Int)
    async throws
  {
    let wireframe =
      try columns == 80
      ? Wireframe.fence("docs/design/kinds/switch.md", "form-note-80")
      : Wireframe.fence("docs/design/kinds/switch.md", "form-note-40")
    let difference = try await difference(from: wireframe, columns: columns) {
      fieldLineSample()
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [80, 40])
  func `a toggle in a row field keeps its word at the right edge under or over a line`(
    columns: Int
  ) async throws {
    let wireframe =
      try columns == 80
      ? Wireframe.fence("docs/design/kinds/switch.md", "form-row-note-80")
      : Wireframe.fence("docs/design/kinds/switch.md", "form-row-note-40")
    let difference = try await difference(from: wireframe, columns: columns) {
      rowFieldSample()
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `a segment in a row field keeps its sides at the right edge over a line`()
    async throws
  {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Field("Theme") {
            Toggle(isOn: false).hint("Light or dark").toggleStyle(.segmented)
          }.fieldStyle(.row)
        }
      }, columns: 40, rows: 2)

    #expect(
      screen.textRows == [
        "Theme                          ▐Off▌ On",
        "                           Light or dark",
      ])
  }

  @Test(arguments: [FieldStyle.stacked, .grid])
  func `a toggle in a stacked or a grid field starts its word and line in one column`(
    style: FieldStyle
  ) async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Field("Clock") {
            Toggle(isOn: false).hint("Fold long lines")
          }
          .fieldStyle(style)
        }
      }, columns: 40, rows: 3)

    let expected =
      style == .grid
      ? ["       Clock  false", "              Fold long lines"]
      : ["Clock", "false", "Fold long lines"]
    #expect(screen.textRows.filter { !$0.isEmpty } == expected)
  }

  /// A row too narrow for its label beside its control stacks, which the control is not
  /// told: the word ends where its line does.
  @Test
  func `a toggle in a row field too narrow for a row ends its word where its line does`()
    async throws
  {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Field("Clock") { Toggle(isOn: false).hint("Fold long lines") }.fieldStyle(.row)
        }
      }, columns: 30, rows: 3)

    #expect(screen.textRows == ["Clock", "          false", "Fold long lines"])
  }

  @Test(arguments: [
    // The label, the word, and the first cell of the toggle, where a label's press lands.
    (2, 0, true), (36, 0, true), (25, 0, true),
    // The blank cells beside the word, and the line.
    (30, 0, false), (25, 1, false), (36, 1, false),
  ])
  func `a press in a row field acts on the label and the word, and not beside them`(
    column: Int, row: Int, acts: Bool
  ) {
    var asked: [Bool] = []
    let graph = ViewGraph(
      root: {
        Field("Clock") {
          Toggle(isOn: false).onChange { asked.append($0) }.hint("Fold long lines")
        }.fieldStyle(.row)
      }, size: TerminalSize(columns: 40, rows: 2))
    graph.layoutIfNeeded()

    click(column: column, row: row, ToggleApp(), graph)

    #expect(asked == (acts ? [true] : []))
  }

  @Test
  func `ASCII draws bracket boxes and bracket caps`() async throws {
    let difference = try await difference(
      from: Wireframe.fence("docs/design/kinds/switch.md", "ascii-40"), columns: 40,
      profile: listProbeASCII
    ) { asciiSample().inert() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `without colour the box is brackets and the focused label is underlined`()
    async throws
  {
    let difference = try await difference(
      from: Wireframe.fence("docs/design/kinds/switch.md", "no-colour-40"), columns: 40,
      profile: TerminalProfile(
        colors: .none, theme: .probe, environment: ["NO_COLOR": "1"])
    ) {
      VStack(spacing: .sm) {
        Toggle("Wrap text", isOn: true).hint("Fold lines to fit the pane")
        Toggle("Clock on lines", isOn: false)
        Toggle("Theme", isOn: true).labels(off: "Light", on: "Dark").toggleStyle(
          .segmented)
        Toggle("Sync preferences", isOn: true).disabled(reason: "Managed by your team")
        Toggle("Offline mode", isOn: false).disabled()
      }
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `the Nerd Font charset draws the same filled box`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          VStack {
            Toggle("Wrap text", isOn: true)
            Toggle("Mute the bell", isOn: false).toggleStyle(.compactSwitch)
          }
        }
      }, columns: 20, rows: 2,
      profile: TerminalProfile(colors: .truecolor, glyphs: .nerdFont, theme: .probe))

    #expect(screen.textRows == ["Wrap text        ▐✓▌", "▐ ▌ Mute the bell"])
  }

  // MARK: Sizing

  @Test(arguments: [
    (
      Optional("Wrap text"), BuiltInToggleStyle.switch,
      Optional("Fold lines to fit the pane"), 80, 2
    ),
    ("Auto-scroll", BuiltInToggleStyle.compactSwitch, nil, 15, 1),
    ("Send telemetry", BuiltInToggleStyle.segmented, nil, 20, 2),
    (nil, BuiltInToggleStyle.switch, "Fold long lines", 15, 2),
  ])
  func `a toggle is as wide as the page's sizing table says`(
    label: String?, style: BuiltInToggleStyle, hint: String?, columns: Int, rows: Int
  ) throws {
    let app = ToggleApp(label, style: style, hint: hint)
    let graph = makeGraph(for: app, columns: style == .segmented ? 20 : 80)

    #expect(
      try toggleNode(in: graph).measuredSize
        == TerminalSize(columns: columns, rows: rows))
  }

  @Test
  func `a segment with no label is nine columns, and draws the box in eight`()
    async throws
  {
    let nine = try await listScreen(
      of: { ListViewApp { Toggle(isOn: true).toggleStyle(.segmented) } }, columns: 9,
      rows: 1)
    let eight = try await listScreen(
      of: {
        ListViewApp { Toggle("Ok", isOn: true).toggleStyle(.segmented) }
      }, columns: 8, rows: 2)

    #expect(nine.textRows == [" Off ▐On▌"])
    #expect(eight.textRows == ["Ok   ▐✓▌", ""])
  }

  @Test(arguments: [3, 4, 5])
  func `a row too narrow for a word beside the box shows the whole box`(columns: Int)
    async throws
  {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          VStack {
            Toggle("Wrap text", isOn: true)
            if columns < 5 {
              Toggle("Wrap text", isOn: false).toggleStyle(.compactSwitch)
            }
          }
        }
      }, columns: columns, rows: 2)

    // At five columns the row holds one cell of the label before the box.
    #expect(screen.textRows.first?.hasSuffix("▐✓▌") == true)
    #expect(screen.textRows.dropFirst().first == (columns < 5 ? "▐ ▌" : ""))
  }

  @Test(arguments: [
    (true, 1, listProbe, "✓"),
    (true, 2, listProbe, "✓"),
    (true, 2, listProbeASCII, "x"),
    (false, 1, switchProbeMono, "○"),
    (false, 2, switchProbeMono, "○"),
    (false, 2, listProbeASCII, "o"),
  ])
  func `under three columns the box is its middle cell`(
    isOn: Bool, columns: Int, profile: TerminalProfile, row: String
  ) async throws {
    let screen = try await listScreen(
      of: { ListViewApp { Toggle("Wrap text", isOn: isOn) } }, columns: columns, rows: 1,
      profile: profile)

    #expect(screen.textRows == [row])
  }

  // MARK: The box

  @Test(arguments: [false, true])
  func `a focused toggle with no label and no sides is filled in focus`(isOn: Bool)
    async throws
  {
    let screen = try await listScreen(
      of: { ListViewApp { Toggle(isOn: isOn) } }, columns: 3, rows: 1)
    let cells = screen.rows[0].map(\.cell)

    #expect(screen.textRows == [isOn ? "▐✓▌" : "▐ ▌"])
    #expect(ProbePalette.shared.name(of: cells[1].background) == "focus")
    #expect(ProbePalette.shared.name(of: cells[0].foreground) == "focus")
    #expect(ProbePalette.shared.name(of: cells[2].foreground) == "focus")
  }

  @Test(arguments: [(false, "[ ]"), (true, "[✓]")])
  func `without colour a focused box with no label is bold and underlined`(
    isOn: Bool, row: String
  ) async throws {
    let screen = try await listScreen(
      of: { ListViewApp { Toggle(isOn: isOn) } }, columns: 3, rows: 1,
      profile: TerminalProfile(
        colors: .none, theme: .probe, environment: ["NO_COLOR": "1"]))

    #expect(screen.textRows == [row])
    let cells = screen.rows[0].map(\.cell)
    #expect(cells.map(\.bold) == [true, true, true])
    #expect(cells.map(\.underlineStyle) == [.single, .single, .single])
  }

  @Test
  func `a light terminal of 16 colours, with no grey to fill, brackets an off box`()
    async throws
  {
    let light = StyleRoles(TerminalColorInputs(depth: .ansi16, colorFGBG: "0;15"))
    let screen = try await listScreen(
      of: {
        ListViewApp {
          VStack {
            Toggle(isOn: false).inert()
            Toggle(isOn: true).inert()
            Toggle(isOn: true).disabled()
          }
          .environment(\.styleRoles, light)
        }
      }, columns: 3, rows: 3)

    // The on box's fill is the accent reversed, which paints.
    #expect(screen.textRows == ["[ ]", "▐✓▌", "[✓]"])
  }

  @Test
  func `an off box and its caps are a 24 percent grey when the colours are known`()
    async throws
  {
    let foreground = TerminalRGBColor(red: 0xD4, green: 0xD4, blue: 0xD4)
    let background = TerminalRGBColor(red: 0x1E, green: 0x1E, blue: 0x1E)
    func cells(_ inputs: TerminalColorInputs) async throws -> [RenderedCell] {
      let roles = StyleRoles(inputs)
      let screen = try await listScreen(
        of: {
          ListViewApp { Toggle(isOn: false).inert().environment(\.styleRoles, roles) }
        }, columns: 3, rows: 1)
      return screen.rows[0].map(\.cell)
    }
    let derived = try await cells(
      TerminalColorInputs(
        depth: .truecolor, foreground: foreground, background: background))
    let slots = try await cells(
      TerminalColorInputs(
        depth: .ansi16, foreground: foreground, background: background))

    let grey = RenderedColor.rgb(0x4A, 0x4A, 0x4A)
    #expect(derived[1].background == grey)
    #expect([derived[0].foreground, derived[2].foreground] == [grey, grey])
    let slot = RenderedColor.indexed(8)
    #expect(slots[1].background == slot)
    #expect([slots[0].foreground, slots[2].foreground] == [slot, slot])
  }

  // MARK: The reason

  @Test
  func `the reason a toggle is disabled draws in italic where its hint stood, wrapped`()
    async throws
  {
    func screen(isDisabled: Bool) async throws -> ScreenGrid {
      try await listScreen(
        of: {
          ListViewApp {
            var control = Toggle("Sync", isOn: true).hint("Keeps devices alike")
            if isDisabled {
              control = control.disabled(reason: "Managed by your team")
            }
            return control.inert()
          }
        }, columns: 20, rows: 3)
    }
    let enabled = try await screen(isDisabled: false)
    let disabled = try await screen(isDisabled: true)

    #expect(
      enabled.textRows == ["Sync             ▐✓▌", "Keeps devices", "alike"])
    #expect(
      disabled.textRows == ["Sync             ▐✓▌", "Managed by your", "team"])
    for row in disabled.rows[1...2] {
      let words = row.filter { $0.cell.character != " " }
      #expect(!words.map(\.cell.italic).contains(false))
    }
    #expect(enabled.rows.joined().allSatisfy { !$0.cell.italic })
  }

  @Test
  func `a toggle greyed by disabled content draws its hint greyed and upright`()
    async throws
  {
    func screen(isDisabled: Bool) async throws -> ScreenGrid {
      try await listScreen(
        of: {
          ListViewApp {
            Toggle("Sync", isOn: true).hint("Keeps devices alike").inert()
              .disabledAround(isDisabled)
          }
        }, columns: 20, rows: 3)
    }
    let enabled = try await screen(isDisabled: false)
    let disabled = try await screen(isDisabled: true)

    #expect(disabled.textRows == enabled.textRows)
    #expect(
      disabled.textRows == ["Sync             ▐✓▌", "Keeps devices", "alike"])
    let label = disabled.rows[0][0].cell.foreground
    #expect(label != enabled.rows[0][0].cell.foreground)
    for row in disabled.rows[1...2] {
      let words = row.filter { $0.cell.character != " " }
      #expect(words.allSatisfy { $0.cell.foreground == label && !$0.cell.italic })
    }
  }

  @Test(arguments: [false, true])
  func `in a field a toggle's reason draws once, between its label and the field's hint`(
    isFieldDisabled: Bool
  ) async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Field("Backups") {
            Toggle("Sync", isOn: true).hint("Keeps devices alike")
              .disabled(reason: "Managed by IT")
          }
          .hint("Every hour")
          .disabledAround(isFieldDisabled)
        }
      }, columns: 20, rows: 5)

    #expect(
      screen.textRows == [
        "Backups", "Sync             ▐✓▌", "Managed by IT", "Every hour", "",
      ])
    let italicRows = screen.rows.indices.filter { row in
      screen.rows[row].contains(where: \.cell.italic)
    }
    #expect(italicRows == [2])
  }

  @Test
  func `in a place one row high a toggle with no label is its box alone`() throws {
    let graph = ViewGraph(
      root: { Toggle(isOn: false).hint("Fold long lines") },
      size: TerminalSize(columns: 20, rows: 1))
    graph.layoutIfNeeded()

    #expect(
      try toggleNode(in: graph).measuredSize == TerminalSize(columns: 3, rows: 1))
  }

  @Test(arguments: [
    (
      String?.some("Mode"), Disabling?.some(.reason("Managed by IT")), 40,
      ["Mode                           ▐Off▌ On", "Managed by IT"]
    ),
    ("Mode", .reason("Managed by IT"), 20, ["Mode       ▐Off▌ On", "Managed", "by IT"]),
    (
      "Mode", .reason("Managed by IT"), 8,
      ["Mod  ▐ ▌", "e", "Man", "age", "d", "by", "IT"]
    ),
    (String?.none, .reason("Managed by IT"), 40, ["▐Off▌ On", "Managed by IT"]),
    ("Telemetry", nil, 14, ["Telemetry", "     ▐Off▌ On", "Sends counts", "only"]),
  ])
  func `a segment draws its line under its label or under its sides`(
    label: String?, disabled: Disabling?, columns: Int, lines: [String]
  ) async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          var control = Toggle(label, isOn: false).hint("Sends counts only")
          if case .reason(let reason)? = disabled {
            control = control.disabled(reason: reason)
          }
          return control.toggleStyle(.segmented)
        }
      }, columns: columns, rows: lines.count + 1)

    #expect(screen.textRows == lines + [""])
  }

  @Test
  func `a reason under a box with no label wraps, and takes the rows it wraps to`()
    async throws
  {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          VStack {
            Toggle(isOn: false).disabled(reason: "Managed by your team")
            TextRows("below")
          }
        }
      }, columns: 10, rows: 4)

    #expect(screen.textRows == ["▐ ▌", "Managed by", "your team", "below"])
  }

  @Test
  func `an empty reason leaves the hint in its place`() async throws {
    let screen = try await listScreen(
      of: { ListViewApp { Toggle(isOn: false).hint("Fold").disabled(reason: "") } },
      columns: 10, rows: 2)

    #expect(screen.textRows == ["▐ ▌", "Fold"])
  }

  @Test(arguments: [
    // The line under a label, under a box, and under sides.
    (String?.some("Wrap text"), BuiltInToggleStyle.switch, 0, 1),
    ("Wrap text", .compactSwitch, 4, 1),
    ("Theme", .segmented, 2, 1),
    (nil, .automatic, 0, 1),
    (nil, .segmented, 2, 1),
    // The cells beside a box, sides and a compact label that the line outgrows.
    (nil, .automatic, 5, 0),
    (nil, .segmented, 12, 0),
    ("Wrap", .compactSwitch, 12, 0),
  ])
  func `a press on the hint, or beside what it outgrows, asks nothing`(
    label: String?, style: BuiltInToggleStyle, column: Int, row: Int
  ) {
    let app = ToggleApp(label, style: style, hint: "Fold long lines")
    let graph = makeGraph(for: app)

    click(column: column, row: row, app, graph)

    #expect(app.asked.isEmpty)
  }

  @Test
  func `a press on a toggle released on its hint asks nothing`() {
    let app = ToggleApp("Wrap text", style: .switch, hint: "Fold long lines")
    let graph = makeGraph(for: app)

    send(mouse(.press(.left), column: 3, row: 0), to: app, graph)
    send(mouse(.release(.left), column: 3, row: 1), to: app, graph)

    #expect(app.asked.isEmpty)
  }

  @Test
  func `a press on a toggle's hint leaves the focus where it was`() {
    let graph = ViewGraph(
      root: {
        VStack {
          Toggle("First", isOn: false)
          Toggle("Second", isOn: false).hint("Plain words")
        }
      }, size: TerminalSize(columns: 20, rows: 3))
    graph.layoutIfNeeded()
    let app = ToggleApp()
    let focused = graph.focusedIdentity

    send(mouse(.press(.left), column: 3, row: 2), to: app, graph)

    #expect(focused != nil)
    #expect(graph.focusedIdentity == focused)
  }

  @Test(arguments: [
    // A box with no label, and a compact label, above the line.
    (String?.none, BuiltInToggleStyle.automatic, 1, 0),
    ("Wrap", .compactSwitch, 7, 0),
  ])
  func `a toggle with a hint still takes a press on its label and control`(
    label: String?, style: BuiltInToggleStyle, column: Int, row: Int
  ) {
    let app = ToggleApp(label, style: style, hint: "Fold long lines")
    let graph = makeGraph(for: app)

    click(column: column, row: row, app, graph)

    #expect(app.asked == [true])
  }

  // MARK: A side alone

  @Test
  func `a row that does not hold both names draws the chosen one, cut where too wide`()
    async throws
  {
    let difference = try await difference(
      from: Wireframe.fence("docs/design/kinds/switch.md", "long-names-40"), columns: 40
    ) {
      VStack(spacing: .sm) {
        Toggle("Theme", isOn: false)
          .labels(off: longNames.off, on: longNames.on)
          .toggleStyle(.segmented).inert()
        Toggle("Sleep", isOn: true)
          .labels(off: "Never", on: "Only while the computer is plugged into power")
          .toggleStyle(.segmented)
          .inert()
      }
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(arguments: [(9, "▐Always…▌"), (8, "▐✓▌")])
  func `long names are cut down to nine columns, and below them the box draws`(
    columns: Int, row: String
  ) async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Toggle(isOn: true)
            .labels(off: longNames.off, on: longNames.on)
            .toggleStyle(.segmented)
        }
      }, columns: columns, rows: 1)

    #expect(screen.textRows == [row])
  }

  @Test
  func `a press or a key on a side alone asks for the other side`() {
    let app = ToggleApp("Theme", style: .segmented, hasLongNames: true)
    let graph = makeGraph(for: app, columns: 20)

    // The chosen side stands alone on the second row.
    click(column: 10, row: 1, app, graph)
    click(column: 10, row: 1, app, graph)
    send(space, to: app, graph)

    #expect(app.asked == [true, false, true])
  }

  @Test
  func `a side alone with no label underlines its name while focused`() async throws {
    let alone = Toggle(isOn: true)
      .labels(off: longNames.off, on: longNames.on)
      .toggleStyle(.segmented)
    // The only toggle of a screen has the focus, and an inert one never does.
    let focused = try await listScreen(
      of: { ListViewApp { alone } }, columns: 20, rows: 1)
    let unfocused = try await listScreen(
      of: { ListViewApp { alone.inert() } }, columns: 20, rows: 1)

    #expect(focused.textRows == unfocused.textRows)
    #expect(focused.rows != unfocused.rows)
  }

  // MARK: A field

  @Test(arguments: [BuiltInToggleStyle.switch, .compactSwitch])
  func `a style set on a toggle in a field wins over the word`(style: BuiltInToggleStyle)
    async throws
  {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Toggle(isOn: true).toggleStyle(style).environment(\.isInField, true)
        }
      }, columns: 6, rows: 1)

    #expect(screen.textRows == ["▐✓▌"])
  }

  @Test
  func `a label of its own in a field draws the box`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp { Toggle("Wrap", isOn: true).environment(\.isInField, true) }
      }, columns: 9, rows: 1)

    #expect(screen.textRows == ["Wrap  ▐✓▌"])
  }

  // MARK: Wide characters

  @Test
  func `a side of wide characters takes the cells they draw in`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Toggle("Theme", isOn: true).labels(off: "開", on: "關").toggleStyle(.segmented)
        }
      }, columns: 20, rows: 1)

    #expect(screen.textRows == ["Theme        開 ▐關▌"])
  }

  @Test(arguments: [
    (BuiltInToggleStyle.switch, 6, "…  ▐✓▌"), (.compactSwitch, 5, "▐✓▌ …"),
  ])
  func `a wide label with one cell to wrap in draws one cut mark`(
    style: BuiltInToggleStyle, columns: Int, row: String
  ) async throws {
    let screen = try await listScreen(
      of: { ListViewApp { Toggle("漢字漢字", isOn: true).toggleStyle(style) } },
      columns: columns, rows: 3)

    #expect(screen.textRows == [row, "", ""])
  }

  // MARK: Keys

  @Test(arguments: [listKey(" "), listKey(.enter)])
  func `space and enter ask for the other state each time the program answers`(
    key: InputEvent
  ) throws {
    let app = ToggleApp()
    let graph = makeGraph(for: app)
    send(tab, to: app, graph)

    #expect(send(key, to: app, graph) == .handled)
    #expect(send(key, to: app, graph) == .handled)
    #expect(app.asked == [true, false])
    #expect(app.applied.isEmpty)
  }

  @Test
  func `a toggle turns only when the program sets it`() throws {
    let app = ToggleApp(answers: false)
    let graph = makeGraph(for: app)
    send(tab, to: app, graph)
    send(space, to: app, graph)
    send(space, to: app, graph)

    #expect(app.asked == [true, true])
    // An off toggle describes itself without `isOn`; only the program turns it on.
    #expect(try toggleNode(in: graph).viewDescription?.props["isOn"] == nil)
    app.isOn = true
    send(listKey("x"), to: app, graph)
    #expect(try toggleNode(in: graph).viewDescription?.props["isOn"] == .bool(true))
  }

  @Test
  func `left and right on a segment ask for their side, and nothing for the side it is`()
    throws
  {
    let app = ToggleApp(style: .segmented)
    let graph = makeGraph(for: app)
    send(tab, to: app, graph)

    #expect(send(listKey(.left), to: app, graph) == .handled)
    #expect(app.asked.isEmpty)
    #expect(send(listKey(.right), to: app, graph) == .handled)
    #expect(send(listKey(.right), to: app, graph) == .handled)
    #expect(send(listKey(.left), to: app, graph) == .handled)
    #expect(app.asked == [true, false])
    #expect(app.applied.isEmpty)
  }

  @Test(arguments: [BuiltInToggleStyle.switch, .compactSwitch])
  func `left and right are the program's on a toggle that is no segment`(
    style: BuiltInToggleStyle
  ) throws {
    let app = ToggleApp(style: style)
    let graph = makeGraph(for: app)
    send(tab, to: app, graph)
    send(listKey(.left), to: app, graph)
    send(listKey(.right), to: app, graph)

    #expect(app.asked.isEmpty)
    #expect(app.applied == [listKey(.left), listKey(.right)])
  }

  @Test
  func `the legend lists space, and a segment's arrows, and not enter`() {
    let control = ToggleControl(
      isOn: false, label: nil, hint: nil, labels: nil, disabled: nil,
      style: BuiltInToggleStyle.segmented
    ) { _ in }
    let listed = control.keyBindings.filter(\.isListed)

    #expect(listed.map(\.label) == ["toggle", "choose", "choose"])
    #expect(
      listed.map(\.key) == [
        KeyPattern(.character(" ")), KeyPattern(.left), KeyPattern(.right),
      ])
  }

  // MARK: Pointer

  @Test(arguments: [(0, 0), (20, 0), (39, 0)])
  func `a click on a toggle's row asks for the other state and focuses it`(
    column: Int, row: Int
  ) throws {
    let app = ToggleApp(hint: "Fold lines")
    let graph = makeGraph(for: app)
    click(column: column, row: row, app, graph)

    #expect(app.asked == [true])
    #expect(graph.focusedIdentity == (try toggleNode(in: graph).identity))
  }

  @Test(arguments: [(0, true), (1, true), (2, true), (3, false)])
  func `a press on each cell of a box with no label flips it`(column: Int, flips: Bool) {
    let app = ToggleApp(nil)
    let graph = makeGraph(for: app)
    click(column: column, app, graph)

    #expect(app.asked == (flips ? [true] : []))
  }

  @Test
  func `a press alone asks nothing, and one released off the toggle is taken back`() {
    let app = ToggleApp()
    let graph = makeGraph(for: app)

    send(mouse(.press(.left), column: 3, row: 0), to: app, graph)
    #expect(app.asked.isEmpty)
    send(mouse(.drag(.left), column: 3, row: 2), to: app, graph)
    send(mouse(.release(.left), column: 3, row: 2), to: app, graph)
    #expect(app.asked.isEmpty)
  }

  @Test
  func `a click on a side asks for it, and on the chosen side asks nothing`() {
    let app = ToggleApp(style: .segmented)
    let graph = makeGraph(for: app)
    // 40 columns: `Off` in columns 31 to 35, `On` in 36 to 39.
    click(column: 32, app, graph)
    #expect(app.asked.isEmpty)
    click(column: 36, app, graph)
    click(column: 39, app, graph)
    #expect(app.asked == [true])
    click(column: 35, app, graph)
    #expect(app.asked == [true, false])
  }

  @Test
  func `a click on a segment's label flips it`() {
    let app = ToggleApp(style: .segmented)
    let graph = makeGraph(for: app)
    click(column: 2, app, graph)
    click(column: 20, app, graph)

    #expect(app.asked == [true, false])
  }

  @Test
  func `a click on the label over a side flips the switch`() {
    let app = ToggleApp("Send telemetry", style: .segmented)
    let graph = makeGraph(for: app, columns: 20)
    // The label's row, over the columns `Off` takes on the row under it.
    click(column: 12, row: 0, app, graph)

    #expect(app.asked == [true])
  }

  @Test
  func `a release that names no button ends the click`() {
    let app = ToggleApp()
    let graph = makeGraph(for: app)
    send(mouse(.press(.left), column: 3, row: 0), to: app, graph)
    send(mouse(.release(nil), column: 3, row: 0), to: app, graph)

    #expect(app.asked == [true])
  }

  @Test
  func `a click on a side under the label asks for that side`() {
    let app = ToggleApp("Send telemetry", style: .segmented)
    let graph = makeGraph(for: app, columns: 20)
    // The sides stand on the second row, `Off` in columns 11 to 15 and `On` in 16 to 19.
    click(column: 12, row: 1, app, graph)
    #expect(app.asked.isEmpty)
    click(column: 17, row: 1, app, graph)
    #expect(app.asked == [true])
  }

  // MARK: Disabled

  @Test
  func `the last disabled on a toggle wins, and one around it always holds`() {
    var asked: [String] = []
    func body() -> some View {
      VStack {
        VStack {
          Toggle("Around", isOn: false).disabled(false).onChange { _ in
            asked.append("around")
          }
        }
        .disabled()
        .disabled(false)
        Toggle("Own", isOn: false).disabled().disabled(false).onChange { _ in
          asked.append("own")
        }
      }
    }
    let app = ToggleApp()
    let graph = ViewGraph(root: body, size: TerminalSize(columns: 40, rows: 4))
    graph.layoutIfNeeded()
    for event in [tab, space, tab, space] {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }

    #expect(asked == ["own", "own"])
  }

  @Test(arguments: [BuiltInToggleStyle.switch, .segmented])
  func `a disabled toggle takes no focus, key or click`(style: BuiltInToggleStyle) {
    let app = ToggleApp(style: style, isDisabled: true)
    let graph = makeGraph(for: app)

    send(tab, to: app, graph)
    #expect(graph.focusedIdentity == nil)
    #expect(send(space, to: app, graph) == .ignored)
    #expect(send(listKey(.right), to: app, graph) == .ignored)
    #expect(
      send(mouse(.press(.left), column: 38, row: 0), to: app, graph) == .ignored)
    send(mouse(.release(.left), column: 38, row: 0), to: app, graph)
    #expect(app.asked.isEmpty)
  }

  @Test
  func `a change sent to a disabled toggle is ignored`() throws {
    let app = ToggleApp(isDisabled: true)
    let graph = makeGraph(for: app)
    let node = try toggleNode(in: graph)
    let disposition = try Step.deliver(
      DescribedEvent(name: "change", value: .bool(true)), to: node.identity,
      graph: graph, isolation: MainActor.shared)

    #expect(disposition == .ignored)
    #expect(app.asked.isEmpty)
  }

  @Test
  func `a disabled toggle in a focused pane draws unfocused`() async throws {
    func drawing(isFocused: Bool) async throws -> ScreenGrid {
      try await listScreen(
        of: {
          ListViewApp {
            Toggle("Wrap text", isOn: true).disabled()
              .environment(\.isFocused, isFocused)
          }
        }, columns: 20, rows: 1)
    }
    let inFocusedPane = try await drawing(isFocused: true)
    let elsewhere = try await drawing(isFocused: false)

    #expect(inFocusedPane.rows == elsewhere.rows)
  }

  // MARK: Keys, clicks and described events end in equal models

  @Test
  func `keys, clicks and the described events they send end in equal models`() throws {
    let byKey = ToggleApp(style: .segmented)
    let keyGraph = makeGraph(for: byKey)
    send(tab, to: byKey, keyGraph)
    for key in [space, listKey(.left), listKey(.right)] {
      send(key, to: byKey, keyGraph)
    }

    let byClick = ToggleApp(style: .segmented)
    let clickGraph = makeGraph(for: byClick)
    for column in [2, 32, 37] {
      click(column: column, byClick, clickGraph)
    }

    let byEvent = ToggleApp(style: .segmented)
    let eventGraph = makeGraph(for: byEvent)
    let node = try toggleNode(in: eventGraph)
    for isOn in [true, false, true] {
      try Step.deliver(
        DescribedEvent(name: "change", value: .bool(isOn)), to: node.identity,
        graph: eventGraph, isolation: MainActor.shared)
    }

    #expect(byKey.asked == [true, false, true])
    #expect(byClick.asked == byKey.asked)
    #expect(byEvent.asked == byKey.asked)
    #expect(byKey.isOn && byClick.isOn && byEvent.isOn)
  }
}
