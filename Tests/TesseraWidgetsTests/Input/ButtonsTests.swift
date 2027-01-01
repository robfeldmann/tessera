import InlineSnapshotTesting
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A terminal with no colour.
private let noColour = TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"])

/// A terminal with ASCII glyphs and no colour.
private let ascii = TerminalProfile(colors: .none, glyphs: .ascii)

// MARK: - The page's states

/// The page's `default` state: joined, stepper and compact groups, two split buttons, a
/// toolbar, and a compact group with a pressed child.
@MainActor
@ViewBuilder
private func defaultState() -> some View {
  VStack(spacing: .md) {
    HStack(spacing: .lg) {
      Buttons(label: "History") {
        Button("Undo", icon: .undo)
        Button("Redo", icon: .redo)
      }
      .buttonsStyle(.joined)
      Buttons(label: "Dates") {
        Button(icon: .arrowLeft).help("Previous")
        Button("Today")
        Button(icon: .arrowRight).help("Next")
      }
      .buttonsStyle(.joined)
      Buttons {
        Button("Keep")
        Button("Discard", role: .destructive)
        Button("Commit").disabled()
        Button("Saving").busy()
      }
      .controlSize(.sm)
      .buttonsStyle(.joined)
    }
    HStack(spacing: .lg) {
      Buttons {
        Button("Deploy", icon: .rocket, role: .primary)
        Button(icon: .chevronDown, role: .primary).help("Release options")
      }
      .split()
      Buttons {
        Button("Run", icon: .run)
        Button(icon: .chevronDown).help("Run options")
      }
      .split()
      .controlSize(.sm)
    }
    HStack(spacing: .lg) {
      Buttons(label: "View") {
        Button(icon: .search).help("Find")
        Button(icon: .eye).pressed().help("Preview")
        Button(icon: .more).disabled(reason: "Nothing selected").help("More")
        Button(icon: .trash, role: .destructive).help("Delete")
      }
      .buttonsStyle(.toolbar)
      Buttons(label: "Format") {
        Button("Bold", icon: .bold).pressed()
        Button("Italic", icon: .italic)
        Button("Mono", icon: .code)
      }
      .controlSize(.sm)
    }
  }
}

/// The page's `preview` state: a joined group, a decision group, a primary split button
/// and a toolbar, stacked with no gap.
@MainActor
@ViewBuilder
private func previewState() -> some View {
  VStack(spacing: .none) {
    Buttons(label: "History") {
      Button("Undo", icon: .undo)
      Button("Redo", icon: .redo)
    }
    Buttons {
      Button("Keep")
      Button("Discard", role: .destructive)
      Button("Commit").disabled(reason: "Nothing to commit")
      Button("Saving").busy()
    }
    Buttons {
      Button("Deploy", icon: .rocket, role: .primary)
      Button(icon: .chevronDown, role: .primary).help("Deploy options")
    }
    .split()
    Buttons(label: "View") {
      Button(icon: .search).help("Find")
      Button(icon: .eye).pressed().help("Preview")
      Button(icon: .more).help("More")
    }
    .buttonsStyle(.toolbar)
  }
}

@MainActor
private func expectWireframe<Content: View>(
  _ id: String, columns: Int, profile: TerminalProfile = probe,
  @ViewBuilder _ content: @escaping @MainActor @Sendable () -> Content
) async throws {
  let wireframe = try Wireframe.fence("docs/design/kinds/buttons.md", id)
  let screen = try await screen(
    of: content, columns: columns, rows: wireframe.rowCount, profile: profile)
  let difference = wireframe.difference(
    from: screen, column: 0, row: 0, isWholeScreen: true)
  #expect(difference == nil, "\(id): \(difference.map { "\($0)" } ?? "")")
}

// MARK: - The kind

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Buttons kind` {
  @Test(arguments: [80, 40])
  func `the default state is the page's wireframe`(columns: Int) async throws {
    try await expectWireframe("default-\(columns)", columns: columns) { defaultState() }
  }

  @Test(arguments: [80, 40])
  func `the preview state is the page's wireframe`(columns: Int) async throws {
    try await expectWireframe("preview-\(columns)", columns: columns) { previewState() }
  }

  @Test
  func `the ASCII preview at 40 columns is the page's wireframe`() async throws {
    try await expectWireframe("preview-ascii-40", columns: 40, profile: ascii) {
      previewState()
    }
  }
}

// MARK: - Looks and degradation

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Buttons looks` {
  @Test
  func `the light divider look draws the light line, and ASCII keeps the bar`()
    async throws
  {
    var light = KindLooks()
    light.buttonsDivider = .light
    let group = Buttons {
      Button("Undo")
      Button("Redo")
    }

    let drawn = try await drawnPicture(group, columns: 20, rows: 1, profile: .unicode)
    let alternative = try await drawnPicture(
      group.environment(\.kindLooks, light), columns: 20, rows: 1, profile: .unicode)
    let plain = try await drawnPicture(
      group.environment(\.kindLooks, light), columns: 20, rows: 1, profile: .ascii)

    #expect(drawn.rows == ["▐Undo ┊ Redo▌"])
    #expect(alternative.rows == ["▐Undo │ Redo▌"])
    #expect(plain.rows == ["[Undo | Redo]"])
  }

  @Test(arguments: [
    (19, "▐Undo  u ┊ Redo  y▌"), (13, "▐Redo  y▌"), (9, "▐Redo  y▌"),
  ])
  func `a dropped first button leaves no divider before the one that stays`(
    columns: Int, expected: String
  ) async throws {
    let group = Buttons {
      Button("Undo").keyboardShortcut("u").layoutPriority(-1)
      Button("Redo").keyboardShortcut("y")
    }
    let solid = Buttons {
      Button("Undo", role: .primary).keyboardShortcut("u").layoutPriority(-1)
      Button("Redo", role: .primary).keyboardShortcut("y")
    }

    let drawn = try await drawnPicture(
      group, columns: columns, rows: 1, profile: .unicode)
    let filled = try await drawnPicture(
      solid, columns: columns, rows: 1, profile: .unicode)
    let plain = try await drawnPicture(group, columns: columns, rows: 1, profile: .ascii)

    #expect(drawn.rows == [expected])
    #expect(filled.rows == [expected])
    #expect(
      plain.rows == [
        expected.replacingOccurrences(of: "┊", with: "|")
          .replacingOccurrences(of: "▐", with: "[").replacingOccurrences(
            of: "▌", with: "]")
      ])
  }

  @Test
  func `the first button kept leaves its divider out and counts itself that narrow`()
    async throws
  {
    let group = Buttons {
      Button("Undo").keyboardShortcut("u").layoutPriority(-2)
      Button("Redo").keyboardShortcut("y").layoutPriority(-1)
      Button("Clear").keyboardShortcut("c")
    }

    let wide = try await drawnPicture(group, columns: 30, rows: 1, profile: .unicode)
    let kept = try await drawnPicture(group, columns: 21, rows: 1, profile: .unicode)
    let tight = try await drawnPicture(group, columns: 20, rows: 1, profile: .unicode)
    let less = try await drawnPicture(group, columns: 19, rows: 1, profile: .unicode)

    #expect(wide.rows == ["▐Undo  u ┊ Redo  y ┊ Clear  c▌"])
    #expect(kept.rows == ["▐Redo  y ┊ Clear  c▌"])
    #expect(tight.rows == ["▐Redo  y ┊ Clear  c▌"])
    #expect(less.rows == ["▐Clear  c▌"])
  }

  @Test(arguments: [30, 12])
  func `a group built from a ForEach draws as the written-out group`(columns: Int)
    async throws
  {
    let titles = ["Undo", "Redo", "Clear"]
    let each = Buttons {
      ForEach(titles, id: \.self) { Button($0) }
    }
    let written = Buttons {
      Button("Undo")
      Button("Redo")
      Button("Clear")
    }

    let drawn = try await drawnPicture(each, columns: columns, rows: 1, profile: .unicode)
    let expected = try await drawnPicture(
      written, columns: columns, rows: 1, profile: .unicode)

    #expect(drawn.rows == expected.rows)
    #expect(drawn.rows.first?.contains("┊") == (columns == 30))
  }

  @Test
  func `no colour keeps a primary group reversed and bold end to end`() async throws {
    let picture = try await drawnPicture(
      HStack(spacing: .sm) {
        Buttons {
          Button("Deploy", icon: .rocket, role: .primary)
          Button(icon: .chevronDown, role: .primary).help("Options")
        }
        Buttons {
          Button("Run")
          Button("Stop").pressed()
          Button("Kill").disabled()
        }
      }, columns: 60, rows: 1, profile: .noColor)

    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ▐⇑ Deploy ┊ ˅▌  [Run ┊ Stop ┊ Kill]
      ── style ──
      .AAAAAAAAAAAA.......BBBCCCCBBBBBBB
      ── legend ──
      .  default
      A  bold reverse
      B  dim
      C  reverse

      """
    }
  }

  @Test
  func `no colour draws a primary group on a reversed fill unreversed between brackets`()
    async throws
  {
    let picture = try await drawnPicture(
      Status {
        StatusItem {
          HStack(spacing: .sm) {
            Buttons {
              Button("Deploy", role: .primary)
              Button("Stage", role: .primary)
            }
            Buttons {
              Button("Run")
              Button("Stop")
            }
          }
        }
      }
      .filled(.faint(.accent)), columns: 40, rows: 2, profile: .noColor)

    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      ────────────────────────────────────────
       [Deploy ┊ Stage]  [Run ┊ Stop]
      ── style ──
      AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      BCCCCCCCCCCCCCCCCBBBBBBDDDBBBBBBBBBBBBBB
      ── legend ──
      .  default
      A  dim
      B  reverse
      C  bold
      D  dim reverse

      """
    }
  }
}

// MARK: - Interaction

/// An app with a group of `Undo` (key `u`), `Redo` (key `y`) and `Clear` (key `c`), and a
/// button with no key outside it.
private final class GroupApp: Application {
  var undos = 0
  var redos = 0
  var clears = 0
  var isRedoDisabled = false
  var isRedoBusy = false
  private(set) var applied: [InputEvent] = []

  var counts: [Int] { [undos, redos, clears] }

  var body: some View {
    Buttons(label: "Edit") {
      Button("Undo") { self.undos += 1 }.keyboardShortcut("u")
      Button("Redo") { self.redos += 1 }.keyboardShortcut("y")
        .disabled(isRedoDisabled).busy(isRedoBusy)
      Button("Clear") { self.clears += 1 }.keyboardShortcut("c")
        .layoutPriority(3)
    }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

private func key(_ character: Character) -> InputEvent {
  .key(Key(code: .character(character)))
}

/// A press of the primary button at a cell and its release there, or at `end` on its row.
private func click(column: Int, row: Int = 0, releasedAt end: Int? = nil) -> [InputEvent]
{
  [(MouseEventKind.press(.left), column), (.release(.left), end ?? column)].map {
    .mouse(MouseEvent(kind: $0, position: TerminalPosition(column: $1, row: row)))
  }
}

@MainActor
private func makeGraph(for app: GroupApp, columns: Int = 60) -> ViewGraph {
  let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: columns, rows: 1))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func node(_ label: String, in graph: ViewGraph) throws -> NodeIdentity {
  try #require(graph.diagnostics.nodes.first { $0.viewDescription?.label == label })
    .identity
}

@MainActor
private func run(_ events: [InputEvent], on app: GroupApp, in graph: ViewGraph)
  -> [EventDisposition]
{
  events.map { Step.run(app, graph: graph, event: $0, isolation: MainActor.shared) }
}

/// The column of `word` on the screen the group draws in `columns`.
@MainActor
private func column(of word: String, columns: Int = 60, app: GroupApp = GroupApp())
  async throws -> Int
{
  let picture = try await drawnPicture(app.body, columns: columns, rows: 1)
  let row = try #require(picture.rows.first)
  return try #require(row.range(of: word)).lowerBound.utf16Offset(in: row)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Buttons interaction` {
  @Test
  func `a button's key, its click and its described event end in equal models`()
    async throws
  {
    let byKey = GroupApp()
    let keyGraph = makeGraph(for: byKey)
    let byClick = GroupApp()
    let clickGraph = makeGraph(for: byClick)
    let byEvent = GroupApp()
    let eventGraph = makeGraph(for: byEvent)
    let undo = try await column(of: "Undo")
    let clear = try await column(of: "Clear")

    let keyed = run([key("u"), key("c"), key("c")], on: byKey, in: keyGraph)
    let clicked = run(
      click(column: undo) + click(column: clear) + click(column: clear + 1),
      on: byClick, in: clickGraph)
    for label in ["Undo", "Clear", "Clear"] {
      try Step.deliver(
        DescribedEvent(name: "click"), to: node(label, in: eventGraph), graph: eventGraph,
        isolation: MainActor.shared)
    }

    #expect(keyed == [.handled, .handled, .handled])
    #expect(clicked == Array(repeating: .handled, count: 6))
    #expect(byKey.counts == [1, 0, 2])
    #expect(byClick.counts == byKey.counts)
    #expect(byEvent.counts == byKey.counts)
    #expect(byKey.applied.isEmpty)
  }

  @Test
  func `a divider belongs to the button after it, and a cap to none`() async throws {
    let app = GroupApp()
    let graph = makeGraph(for: app)
    let redo = try await column(of: "Redo")

    let sent = run(
      click(column: redo - 1) + click(column: redo - 3) + click(column: 0), on: app,
      in: graph)

    #expect(sent == [.handled, .handled, .handled, .handled, .ignored, .ignored])
    #expect(app.counts == [0, 2, 0])
  }

  @Test
  func `a toolbar's padding belongs to the button it pads, and a cap to none`() {
    final class Tally { var counts = [0, 0] }
    let tally = Tally()
    let app = GroupApp()
    let graph = ViewGraph(
      root: {
        Buttons {
          Button("Find") { tally.counts[0] += 1 }
          Button("Bold") { tally.counts[1] += 1 }
        }.buttonsStyle(.toolbar)
      }, size: TerminalSize(columns: 20, rows: 1))
    graph.layoutIfNeeded()

    // `▐ Find  Bold ▌`: caps at columns 0 and 13, a blank each side of each label.
    let sent = run(
      [0, 1, 6, 7, 12, 13].flatMap { click(column: $0) }, on: app, in: graph)

    #expect(sent.filter { $0 == .handled }.count == 8)
    #expect(tally.counts == [2, 2])
  }

  @Test
  func `a press on the row beside a group presses the button in its column, a cap none`()
    async throws
  {
    let app = GroupApp()
    let graph = ViewGraph(
      root: {
        app.body
          .padding(EdgeInsets(top: 1, leading: 0, bottom: 1, trailing: 0))
          .buttonPressArea(.adjacentRows)
      },
      size: TerminalSize(columns: 60, rows: 3))
    graph.layoutIfNeeded()
    let undo = try await column(of: "Undo")
    let redo = try await column(of: "Redo")
    let clear = try await column(of: "Clear")

    // The divider at `redo - 2` is part of `Redo`.
    let sent = run(
      [
        click(column: 0, row: 0), click(column: undo, row: 0),
        click(column: redo - 2, row: 2), click(column: clear, row: 2),
        click(column: clear + 1, row: 0),
      ].flatMap(\.self), on: app, in: graph)

    #expect(sent == [.ignored, .ignored] + Array(repeating: .handled, count: 8))
    #expect(app.counts == [1, 1, 2])
  }

  @Test
  func `a press on one button of a group let go on its neighbour clicks neither`()
    async throws
  {
    let app = GroupApp()
    let graph = makeGraph(for: app)
    let undo = try await column(of: "Undo")
    let redo = try await column(of: "Redo")

    // The divider at `redo - 2` is part of `Redo`.
    _ = run(
      click(column: undo, releasedAt: redo) + click(column: redo, releasedAt: undo)
        + click(column: undo, releasedAt: redo - 2), on: app, in: graph)
    #expect(app.counts == [0, 0, 0])

    _ = run(click(column: redo, releasedAt: redo - 2), on: app, in: graph)
    #expect(app.counts == [0, 1, 0])
  }

  @Test
  func `a group takes no focus and Tab reaches the app`() {
    let app = GroupApp()
    let graph = makeGraph(for: app)
    let tab = InputEvent.key(Key(code: .tab))

    let sent = run([tab], on: app, in: graph)

    #expect(graph.focusOrder.isEmpty)
    #expect(sent == [.ignored])
    #expect(app.applied == [tab])
  }

  @Test
  func
    `a disabled button declares no key and a busy one takes its key and sends nothing`()
  {
    let app = GroupApp()
    app.isRedoDisabled = true
    let graph = makeGraph(for: app)
    let sent = run([key("y")], on: app, in: graph)
    let declared = graph.keyDeclarations().map(\.declaration.label)

    let busy = GroupApp()
    busy.isRedoBusy = true
    let busyGraph = makeGraph(for: busy)
    let busySent = run([key("y")], on: busy, in: busyGraph)

    #expect(sent == [.ignored])
    #expect(app.counts == [0, 0, 0])
    #expect(app.applied == [key("y")])
    #expect(!declared.contains("redo"))
    #expect(busySent == [.handled])
    #expect(busy.counts == [0, 0, 0])
    #expect(busy.applied.isEmpty)
  }

  @Test
  func `a button the group dropped keeps its key and the legend lists it`() {
    let app = GroupApp()
    let graph = makeGraph(for: app, columns: 22)

    let sent = run([key("c"), key("u")], on: app, in: graph)
    let entries = KeyLegendEntry.entries(from: graph.keyDeclarations())

    #expect(sent == [.handled, .handled])
    #expect(app.counts == [1, 0, 1])
    #expect(entries.map(\.label) == ["redo"])
  }

  @Test
  func `a button's key presses it once though the button and its group both declare it`()
  {
    let app = GroupApp()
    let graph = makeGraph(for: app)

    let sent = run([key("c")], on: app, in: graph)

    #expect(sent == [.handled])
    #expect(app.counts == [0, 0, 1])
    #expect(app.applied.isEmpty)
  }

  @Test
  func `the group's described event reaches the button it names`() throws {
    let app = GroupApp()
    let graph = makeGraph(for: app)
    let group = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "buttons" })

    try Step.deliver(
      DescribedEvent(name: "click", value: .integer(2)), to: group.identity, graph: graph,
      isolation: MainActor.shared)

    #expect(app.counts == [0, 0, 1])
  }
}
