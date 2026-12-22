@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

// MARK: - Cells

/// One blank cell that asks for the cursor, for an overlay to open at.
private struct CaretMark: LeafView {
  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 1, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.requestCursor(at: TerminalPosition(column: 0, row: 0))
  }
}

private func line(_ text: String) -> TesseraCore.Text {
  TesseraCore.Text(text)
}

private var closeButton: some View {
  Button(icon: .x) {}.variant(.quiet)
}

/// The card the page asks "Remove 3 notes?" with, closed by `end`, modal unless it is
/// drawn in place.
@MainActor
private func removal(end: some View, inPlace: Bool = false) -> some View {
  Overlay("Remove 3 notes?", icon: .trash, meta: "in acme-api", size: .sm) {
    line("This can't be undone.")
  } end: {
    end
  } foot: {
    Button("Cancel") {}.variant(.quiet).keyboardShortcut("esc")
    Button("Delete") {}.variant(.danger).keyboardShortcut("enter")
  }
  .modal(!inPlace)
  .inPlace(inPlace)
}

/// The cells of `overlay` in the rows and columns of `box`, over a blank page holding a
/// view named `field` at column 14 of row 8 and, when `docked`, a rule and a prompt docked
/// to the bottom, whose caret is named `editor`.
@MainActor
private func cells<Layered: View>(
  _ overlay: Layered, rows: ClosedRange<Int>, columns: ClosedRange<Int>,
  in size: TerminalSize, docked: Bool = true, profile: PictureProfile = .unicode
) async throws -> String {
  let picture = try await drawnPicture(
    VStack(alignment: .leading, spacing: 0) {
      overlay
      if size.rows == 15, docked {
        ForEach(0..<8, id: \.self) { _ in line(" ") }
        HStack(spacing: 0) {
          line("              ")
          line("30 s").overlayAnchor("field")
        }
        Spacer()
        VStack(alignment: .leading, spacing: 0) {
          line(String(repeating: "─", count: size.columns))
          HStack(spacing: 0) {
            line("> /re")
            CaretMark().overlayAnchor("editor")
          }
        }.dock()
      }
    }, columns: size.columns, rows: size.rows, profile: profile)
  return rows.map { row in
    let drawn = row < picture.rows.count ? picture.rows[row] : ""
    var cut = drawn.dropFirst(columns.lowerBound).prefix(columns.count)
    while cut.last == " " {
      cut = cut.dropLast()
    }
    return String(cut)
  }.joined(separator: "\n")
}

private let wide = TerminalSize(columns: 80, rows: 15)
private let narrow = TerminalSize(columns: 40, rows: 15)

@MainActor
@Suite
struct `Overlay cells` {
  @Test
  func `a card is centered, its head in the top edge and its foot under a rule`()
    async throws
  {
    let drawn = try await cells(
      removal(end: closeButton), rows: 5...9, columns: 20...59, in: wide)

    #expect(
      drawn == """
        ╭─ ⌫ Remove 3 notes?  in acme-api ─ ✘ ─╮
        │ This can't be undone.                │
        ├──────────────────────────────────────┤
        │             Cancel  esc  ▐Delete  ⏎▌ │
        ╰──────────────────────────────────────╯
        """)
  }

  @Test
  func `a head too long for the card gives up its meta first`() async throws {
    let drawn = try await cells(
      removal(end: closeButton), rows: 5...9, columns: 0...33,
      in: TerminalSize(columns: 34, rows: 15))

    #expect(
      drawn == """
        ╭─ ⌫ Remove 3 notes? ──────── ✘ ─╮
        │ This can't be undone.          │
        ├────────────────────────────────┤
        │       Cancel  esc  ▐Delete  ⏎▌ │
        ╰────────────────────────────────╯
        """)
  }

  @Test
  func `an ASCII card rings in plus, minus and bar and spells its keys`() async throws {
    let drawn = try await cells(
      removal(end: Button("x") {}.variant(.quiet)), rows: 5...9, columns: 0...39,
      in: narrow, profile: .ascii)

    #expect(
      drawn == """
        +- Remove 3 notes?  in acme-api --- x -+
        | This can't be undone.                |
        +--------------------------------------+
        |         Cancel  esc  [Delete  enter] |
        +--------------------------------------+
        """)
  }

  @Test
  func `a card drawn in place takes its own room`() async throws {
    let drawn = try await cells(
      removal(end: closeButton, inPlace: true), rows: 0...4, columns: 0...39,
      in: TerminalSize(columns: 40, rows: 5))

    #expect(
      drawn == """
        ╭─ ⌫ Remove 3 notes?  in acme-api ─ ✘ ─╮
        │ This can't be undone.                │
        ├──────────────────────────────────────┤
        │             Cancel  esc  ▐Delete  ⏎▌ │
        ╰──────────────────────────────────────╯
        """)
  }

  @Test
  func `a full card covers the window`() async throws {
    let drawn = try await cells(
      Overlay("Full", size: .full) { line("a panel covering the layer") },
      rows: 0...4, columns: 0...39, in: TerminalSize(columns: 40, rows: 5))

    #expect(
      drawn == """
        ╭─ Full ───────────────────────────────╮
        │ a panel covering the layer           │
        │                                      │
        │                                      │
        ╰──────────────────────────────────────╯
        """)
  }

  @Test
  func `a card opens above and below the node it is anchored to`() async throws {
    let above = try await cells(
      Overlay(anchor: .node("field", side: .above)) { line("above the target") },
      rows: 5...7, columns: 14...53, in: wide)
    let below = try await cells(
      Overlay("Below", anchor: .node("field", side: .below)) { line("below the target") },
      rows: 9...11, columns: 14...53, in: wide)

    #expect(
      above == """
        ╭──────────────────────────────────────╮
        │ above the target                     │
        ╰──────────────────────────────────────╯
        """)
    #expect(
      below == """
        ╭─ Below ──────────────────────────────╮
        │ below the target                     │
        ╰──────────────────────────────────────╯
        """)
  }

  @Test
  func `a bottom card stands a row above the docked rows`() async throws {
    let drawn = try await cells(
      Overlay("Bottom", anchor: .bottom) { line("12 px from the bottom") },
      rows: 9...12, columns: 0...39, in: narrow)

    #expect(
      drawn == """
        ╭─ Bottom ─────────────────────────────╮
        │ 12 px from the bottom                │
        ╰──────────────────────────────────────╯

        """)
  }

  @Test
  func `a card at the caret has its rows one cell in`() async throws {
    let drawn = try await cells(
      Overlay(anchor: .caret("editor")) {
        line("▌ /review  check the working tree")
        line("  /revert  discard the last change")
        line("  /rename  retitle the session")
      }, rows: 9...13, columns: 0...39, in: narrow)

    #expect(
      drawn == """
        ╭──────────────────────────────────────╮
        │▌ /review  check the working tree     │
        │  /revert  discard the last change    │
        │  /rename  retitle the session        │
        ╰──────────────────────────────────────╯
        """)
  }

  @Test
  func `a right sheet has a head row, rules and its foot at the bottom`() async throws {
    let drawn = try await cells(
      Overlay("Inspector", side: .right, size: .lg) {
        line("service   api-gateway")
      } end: {
        closeButton
      } foot: {
        Button("Cancel") {}.variant(.quiet).keyboardShortcut("esc")
        Button("Apply") {}.variant(.primary).keyboardShortcut("enter")
      }.modal(), rows: 0...14, columns: 0...39, in: narrow)

    #expect(
      drawn == """
        │ Inspector                           ✘
        ├───────────────────────────────────────
        │ service   api-gateway
        │
        │
        │
        │
        │
        │
        │
        │
        │
        │
        ├───────────────────────────────────────
        │               Cancel  esc  ▐Apply  ⏎▌
        """)
  }

  @Test
  func `a left sheet keeps its rule on the right`() async throws {
    let drawn = try await cells(
      Overlay("Services", icon: .list, side: .left, size: .sm) {
        line("api-gateway  4")
      } end: {
        closeButton
      }, rows: 0...3, columns: 0...39, in: narrow)

    #expect(
      drawn == """
         ≡ Services                          ✘ │
        ───────────────────────────────────────┤
         api-gateway  4                        │
                                               │
        """)
  }

  @Test
  func `a drawer is as tall as the part of the window it asks for`() async throws {
    let drawn = try await cells(
      Overlay("Logs", meta: "api-gateway", side: .bottom, size: .fraction(0.55)) {
        line("GET /health  200")
      } end: {
        closeButton
      }, rows: 7...9, columns: 0...79, in: wide)

    #expect(
      drawn == """
        ── Logs  api-gateway ────────────────────────────────────────────────────── ✘ ──
         GET /health  200

        """)
  }

  @Test
  func `an inset sheet stands a cell clear of a wide window and covers a narrow one`()
    async throws
  {
    func sheet() -> some View {
      Overlay("Inset sheet", side: .right, variant: .inset, size: .fraction(0.4)) {
        line("floats off the edges")
      } foot: {
        Button("Apply") {}.variant(.primary)
      }
    }
    let clear = try await cells(sheet(), rows: 0...2, columns: 47...79, in: wide)
    let covering = try await cells(sheet(), rows: 0...1, columns: 0...39, in: narrow)

    #expect(
      clear == """

        ╭─ Inset sheet ────────────────╮
        │ floats off the edges         │
        """)
    #expect(
      covering == """
        ╭─ Inset sheet ────────────────────────╮
        │ floats off the edges                 │
        """)
  }

  @Test
  func `an inset drawer is a card as tall as what it holds`() async throws {
    let drawn = try await cells(
      Overlay("Restart acme-api?", icon: .repeat, side: .bottom, variant: .inset) {
        line("Running requests end.")
      } foot: {
        Button("Cancel") {}.variant(.quiet).keyboardShortcut("esc")
        Button("Restart") {}.variant(.primary).keyboardShortcut("enter")
      }.modal(), rows: 9...14, columns: 0...79, in: wide, docked: false)

    #expect(
      drawn == """
         ╭─ ↻ Restart acme-api? ──────────────────────────────────────────────────────╮
         │ Running requests end.                                                      │
         ├────────────────────────────────────────────────────────────────────────────┤
         │                                                  Cancel  esc  ▐Restart  ⏎▌ │
         ╰────────────────────────────────────────────────────────────────────────────╯

        """)
  }

  @Test
  func `a short window cuts the body and keeps the head and the foot`() async throws {
    let drawn = try await cells(
      Overlay("Remove 3 notes?", size: .sm) {
        line("first")
        line("second")
        line("third")
      } foot: {
        Button("Delete") {}.variant(.danger)
      }.modal(), rows: 0...3, columns: 0...39, in: TerminalSize(columns: 40, rows: 4))

    #expect(
      drawn == """
        ╭─ Remove 3 notes? ────────────────────╮
        │ first                                █
        │                             ▐Delete▌ │
        ╰──────────────────────────────────────╯
        """)
  }

  @Test
  func `a sheet too short for its head keeps a row of the body and the foot`()
    async throws
  {
    let drawn = try await cells(
      Overlay("Inspector", side: .right, size: .sm) {
        line("first")
        line("second")
      } foot: {
        Button("Apply") {}.variant(.primary)
      }, rows: 0...1, columns: 0...39, in: TerminalSize(columns: 40, rows: 2))

    #expect(
      drawn == """
        │ first                                █
        │                               ▐Apply▌
        """)
  }
}

// MARK: - Interaction

/// A page of rows that take focus, under an overlay that `o` opens.
private final class PageApp: Application {
  var isOpen = false
  var isNestedOpen = false
  var hasCancel = false
  var selection = "alpha"
  var presses: [String] = []
  var closes: [String] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SelectableRows(rows: ["alpha", "beta"], selection: selection) { [self] id in
        selection = id
      }
      Button("Open") { [self] in presses.append("open") }
      if isOpen {
        Overlay("Remove?", size: .sm) {
          if isNestedOpen {
            Overlay("Sure?", size: .sm) {
              line("inner")
            }
            .modal()
            .onClose { [self] in
              closes.append("inner")
              isNestedOpen = false
            }
          }
          ForEach(1..<31, id: \.self) { index in line("replica \(index)") }
        } foot: {
          if hasCancel {
            Button("Cancel") { [self] in presses.append("cancel") }
              .keyboardShortcut("esc")
          }
          Button("Delete") { [self] in
            presses.append("delete")
            isOpen = false
          }
          .keyboardShortcut("enter")
        }
        .modal()
        .onClose { [self] in
          closes.append("outer")
          isOpen = false
        }
      }
    }
    .keyBinding("o", label: "open") { [self] in isOpen = true }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func makeGraph(
  for app: PageApp, columns: Int = 60, rows: Int = 12
) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func send(_ events: InputEvent..., to app: PageApp, graph: ViewGraph) {
  for event in events {
    Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
  }
}

private func press(_ code: KeyCode) -> InputEvent {
  .key(Key(code: code))
}

private func click(column: Int, row: Int) -> [InputEvent] {
  let position = TerminalPosition(column: column, row: row)
  return [
    .mouse(MouseEvent(kind: .press(.left), position: position)),
    .mouse(MouseEvent(kind: .release(.left), position: position)),
  ]
}

@MainActor
private func screen(_ graph: ViewGraph, _ size: TerminalSize) -> String {
  var buffer = Buffer(size: size)
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  return (0..<size.rows).map { row in
    (0..<size.columns).map { column -> String in
      switch buffer[row, column].content {
      case .grapheme(let grapheme): grapheme
      case .continuation: ""
      default: " "
      }
    }.joined()
  }.joined(separator: "\n")
}

private let openKey = InputEvent.key(Key(code: .character("o")))

@MainActor
@Suite
struct `Overlay closing` {
  @Test
  func `Escape closes it once and the focus goes back where it was`() {
    let app = PageApp()
    let graph = makeGraph(for: app)

    send(openKey, press(.down), press(.escape), press(.escape), to: app, graph: graph)
    #expect(app.closes == ["outer"])
    #expect(app.selection == "alpha")

    send(press(.down), to: app, graph: graph)
    #expect(app.selection == "beta")
  }

  @Test
  func `a press outside closes it once and reaches nothing under it`() {
    let app = PageApp()
    let graph = makeGraph(for: app)
    send(openKey, to: app, graph: graph)

    for event in click(column: 1, row: 1) {
      send(event, to: app, graph: graph)
    }

    #expect(app.closes == ["outer"])
    #expect(app.presses.isEmpty)
  }

  @Test
  func `a button showing esc takes Escape for its own action`() {
    let app = PageApp()
    app.hasCancel = true
    let graph = makeGraph(for: app)

    send(openKey, press(.escape), to: app, graph: graph)

    #expect(app.presses == ["cancel"])
    #expect(app.closes.isEmpty)
  }

  @Test
  func `closing it from the program reports nothing and gives the focus back`() {
    let app = PageApp()
    let graph = makeGraph(for: app)

    send(openKey, press(.enter), press(.down), to: app, graph: graph)

    #expect(app.presses == ["delete"])
    #expect(app.closes.isEmpty)
    #expect(app.selection == "beta")
  }

  @Test
  func `the overlay over another closes first`() {
    let app = PageApp()
    app.isNestedOpen = true
    let graph = makeGraph(for: app)

    send(openKey, press(.escape), to: app, graph: graph)
    #expect(app.closes == ["inner"])

    send(press(.escape), to: app, graph: graph)
    #expect(app.closes == ["inner", "outer"])
  }

  @Test
  func `the body scrolls under a head and a foot that stay`() {
    let app = PageApp()
    let graph = makeGraph(for: app)

    send(openKey, press(.end), to: app, graph: graph)

    let drawn = screen(graph, TerminalSize(columns: 60, rows: 12))
    #expect(drawn.contains("replica 30"))
    #expect(!drawn.contains("replica 1 "))
    #expect(drawn.contains("Remove?"))
    #expect(drawn.contains("Delete"))
  }

  @Test
  func `a resize places the card anew`() {
    let app = PageApp()
    let graph = makeGraph(for: app, columns: 80)
    send(openKey, to: app, graph: graph)
    let before = screen(graph, TerminalSize(columns: 80, rows: 12))
    #expect(cardColumn(before) == 20)

    graph.resize(to: TerminalSize(columns: 50, rows: 12))

    let after = screen(graph, TerminalSize(columns: 50, rows: 12))
    #expect(cardColumn(after) == 5)
  }
}

/// The column of the card's left corner on the screen's first row.
private func cardColumn(_ screen: String) -> Int? {
  screen.prefix { $0 != "\n" }.enumerated().first { $0.element == "╭" }?.offset
}
