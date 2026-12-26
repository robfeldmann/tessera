@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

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
  Button(icon: .x) {}.buttonStyle(.plain)
}

/// The card the page asks "Remove 3 notes?" with, closed by `end`, modal unless it is
/// drawn in place.
@MainActor
private func removal(end: some View, inPlace: Bool = false) -> some View {
  Overlay("Remove 3 notes?", icon: .trash, meta: "in vale-api", size: .sm) {
    line("They can't come back.")
  } end: {
    end
  } foot: {
    Button("Cancel") {}.keyboardShortcut("esc").buttonStyle(.plain)
    Button("Delete", role: .danger) {}.keyboardShortcut("enter")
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
            CaretMark()
          }.overlayAnchor("editor")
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
        ╭─ ⌫ Remove 3 notes?  in vale-api ─ ✘ ─╮
        │ They can't come back.                │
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
        │ They can't come back.          │
        ├────────────────────────────────┤
        │       Cancel  esc  ▐Delete  ⏎▌ │
        ╰────────────────────────────────╯
        """)
  }

  @Test
  func `an ASCII card rings in plus, minus and bar and spells its keys`() async throws {
    let drawn = try await cells(
      removal(end: Button("x") {}.buttonStyle(.plain)), rows: 5...9, columns: 0...39,
      in: narrow, profile: .ascii)

    #expect(
      drawn == """
        +- Remove 3 notes?  in vale-api --- x -+
        | They can't come back.                |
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
        ╭─ ⌫ Remove 3 notes?  in vale-api ─ ✘ ─╮
        │ They can't come back.                │
        ├──────────────────────────────────────┤
        │             Cancel  esc  ▐Delete  ⏎▌ │
        ╰──────────────────────────────────────╯
        """)
  }

  @Test
  func `a titled card too narrow for its title keeps its end button`() async throws {
    let drawn = try await cells(
      removal(end: Button("Close") {}), rows: 0...8, columns: 0...13,
      in: TerminalSize(columns: 14, rows: 9))

    #expect(drawn.contains("Close"))
  }

  @Test
  func `a full card covers the window`() async throws {
    let drawn = try await cells(
      Overlay("Full", size: .full) { line("a panel covering the layer") },
      rows: 0...4, columns: 0...39, in: TerminalSize(columns: 40, rows: 5))

    #expect(
      drawn == """
        ╭─ Full ───────────────────────── esc ─╮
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
        ╭─ Below ──────────────────────── esc ─╮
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
        ╭─ Bottom ─────────────────────── esc ─╮
        │ 12 px from the bottom                │
        ╰──────────────────────────────────────╯

        """)
  }

  @Test
  func `a card at the caret has its rows one cell in`() async throws {
    let drawn = try await cells(
      Overlay(anchor: .caret("editor")) {
        line("▌ /recipe  look up a saved recipe")
        line("  /resize  shrink the chosen photo")
        line("  /remind  ping the next guest")
      }, rows: 9...13, columns: 0...39, in: narrow)

    #expect(
      drawn == """
        ╭──────────────────────────────────────╮
        │▌ /recipe  look up a saved recipe     │
        │  /resize  shrink the chosen photo    │
        │  /remind  ping the next guest        │
        ╰──────────────────────────────────────╯
        """)
  }

  @Test
  func `a right sheet has a head row, rules and its foot at the bottom`() async throws {
    let drawn = try await cells(
      Overlay("Inspector", side: .right, size: .lg) {
        line("service   booking-api")
      } end: {
        closeButton
      } foot: {
        Button("Cancel") {}.keyboardShortcut("esc").buttonStyle(.plain)
        Button("Apply", role: .primary) {}.keyboardShortcut("enter")
      }.modal(), rows: 0...14, columns: 0...39, in: narrow)

    #expect(
      drawn == """
         Inspector                            ✘
        ────────────────────────────────────────
         service   booking-api










        ────────────────────────────────────────
                        Cancel  esc  ▐Apply  ⏎▌
        """)
  }

  @Test
  func `a left sheet keeps its rule on the right`() async throws {
    let drawn = try await cells(
      Overlay("Services", icon: .list, side: .left, size: .sm) {
        line("booking-api  4")
      } end: {
        closeButton
      }, rows: 0...3, columns: 0...39, in: wide)

    #expect(
      drawn == """
         ≡ Services                          ✘ │
        ───────────────────────────────────────┤
         booking-api  4                        │
                                               │
        """)
  }

  @Test
  func `a drawer and a sheet lie over the dock`() async throws {
    let drawer = try await cells(
      Overlay("Logs", side: .bottom) { line("GET /health") }, rows: 13...14,
      columns: 0...39, in: narrow)
    let sheet = try await cells(
      Overlay("Filters", side: .right) { line("Owner") }, rows: 13...14,
      columns: 0...39, in: narrow)

    #expect(
      drawer == """
        ── Logs ───────────────────────── esc ──
         GET /health
        """)
    // The sheet covers the whole window, so it draws no rule of its own over the dock's.
    #expect(sheet == "\n")
  }

  @Test
  func `an inset drawer stands a row above the docked rows`() async throws {
    let drawn = try await cells(
      Overlay("Logs", side: .bottom) { line("GET /health") }.overlayStyle(.inset),
      rows: 11...13, columns: 0...9, in: TerminalSize(columns: 80, rows: 15))

    #expect(
      drawn == """
         ╰────────

        ──────────
        """)
  }

  @Test
  func `a drawer is as tall as the part of the window it asks for`() async throws {
    let drawn = try await cells(
      Overlay("Logs", meta: "booking-api", side: .bottom, size: .fraction(0.55)) {
        line("GET /health  200")
      } end: {
        closeButton
      }, rows: 7...9, columns: 0...79, in: wide)

    #expect(
      drawn == """
        ── Logs  booking-api ────────────────────────────────────────────────────── ✘ ──
         GET /health  200

        """)
  }

  @Test
  func `an inset sheet stands a cell clear of a wide window and covers a narrow one`()
    async throws
  {
    func sheet() -> some View {
      Overlay("Inset sheet", side: .right, size: .fraction(0.4)) {
        line("hangs clear of edges")
      } foot: {
        Button("Apply", role: .primary) {}
      }.overlayStyle(.inset)
    }
    let clear = try await cells(sheet(), rows: 0...2, columns: 47...79, in: wide)
    let covering = try await cells(sheet(), rows: 0...1, columns: 0...39, in: narrow)

    #expect(
      clear == """

        ╭─ Inset sheet ────────── esc ─╮
        │ hangs clear of edges         │
        """)
    #expect(
      covering == """
        ╭─ Inset sheet ────────────────── esc ─╮
        │ hangs clear of edges                 │
        """)
  }

  @Test
  func `an inset drawer is a card as tall as what it holds`() async throws {
    let drawn = try await cells(
      Overlay("Restart vale-api?", icon: .repeat, side: .bottom) {
        line("Running requests end.")
      } foot: {
        Button("Cancel") {}.keyboardShortcut("esc").buttonStyle(.plain)
        Button("Restart", role: .primary) {}.keyboardShortcut("enter")
      }.modal().overlayStyle(.inset), rows: 9...14, columns: 0...79, in: wide,
      docked: false)

    #expect(
      drawn == """
         ╭─ ↻ Restart vale-api? ──────────────────────────────────────────────────────╮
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
        Button("Delete", role: .danger) {}
      }.modal(), rows: 0...3, columns: 0...39, in: TerminalSize(columns: 40, rows: 4))

    #expect(
      drawn == """
        ╭─ Remove 3 notes? ────────────── esc ─╮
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
        Button("Apply", role: .primary) {}
      }, rows: 0...1, columns: 0...39, in: TerminalSize(columns: 40, rows: 2))

    #expect(
      drawn == """
         first                                 █
                                        ▐Apply▌
        """)
  }
}

// MARK: - Over the whole window

/// The rows of `content` on a screen `columns` by `rows`, without their trailing blanks.
@MainActor
private func trimmedRows(
  _ content: some View, columns: Int, rows: Int, profile: PictureProfile = .unicode
) async throws -> [String] {
  try await drawnPicture(content, columns: columns, rows: rows, profile: profile).rows
    .map { String($0.reversed().drop { $0 == " " }.reversed()) }
}

/// A sheet on the left edge over a body too long for the window.
private final class ScrolledSheetApp: Application {
  var body: some View {
    Overlay("Sheet", side: .left, size: .lg) {
      ForEach(1..<30, id: \.self) { line("replica \($0)") }
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite
struct `Overlay over the whole window` {
  private func sheet(_ side: OverlaySide, _ text: String = "body") -> some View {
    Overlay("Sheet", side: side, size: .lg) { line(text) }
  }

  /// `count` spaces.
  private func blank(_ count: Int) -> String {
    String(repeating: " ", count: count)
  }

  private func rule(_ count: Int) -> String {
    String(repeating: "─", count: count)
  }

  @Test(arguments: [OverlaySide.left, .right])
  func `a sheet over the whole width draws no rule toward the page`(
    side: OverlaySide
  ) async throws {
    let drawn = try await trimmedRows(sheet(side), columns: 60, rows: 3)

    #expect(drawn == [" Sheet" + blank(50) + "esc", rule(60), " body"])
  }

  @Test
  func `a sheet with columns of the page beside it keeps its rule`() async throws {
    let right = try await trimmedRows(sheet(.right), columns: 61, rows: 3)
    let left = try await trimmedRows(sheet(.left), columns: 61, rows: 3)

    #expect(
      right == [
        blank(4) + "│ Sheet" + blank(46) + "esc", blank(4) + "├" + rule(56),
        blank(4) + "│ body",
      ])
    #expect(
      left == [
        " Sheet" + blank(46) + "esc │", rule(56) + "┤", " body" + blank(51) + "│",
      ])
  }

  @Test(arguments: [OverlaySide.left, .right])
  func `wide text runs into the column the rule frees`(side: OverlaySide) async throws {
    let drawn = try await trimmedRows(sheet(side, "漢字漢字漢"), columns: 12, rows: 4)

    #expect(drawn == [" Sheet  esc", rule(12), " 漢字漢字漢", ""])
  }

  @Test(arguments: [PictureProfile.ascii, .noColor])
  func `the rule goes in ASCII and with no colour`(
    profile: PictureProfile
  ) async throws {
    let across = String(repeating: profile == .ascii ? "-" : "─", count: 60)

    for side in [OverlaySide.left, .right] {
      let drawn = try await trimmedRows(
        sheet(side), columns: 60, rows: 3, profile: profile)

      #expect(drawn == [" Sheet" + blank(50) + "esc", across, " body"])
    }
  }

  @Test
  func `a resize moves a sheet between its two looks, its scroll thumb at the edge`() {
    let app = ScrolledSheetApp()
    let graph = makeGraph(for: app, columns: 61, rows: 6)
    func rows(_ columns: Int) -> [[Character]] {
      let size = TerminalSize(columns: columns, rows: 6)
      graph.resize(to: size)
      return screen(graph, size).split(separator: "\n", omittingEmptySubsequences: false)
        .map(Array.init)
    }
    let beside = rows(61)
    let covering = rows(60)
    let again = rows(61)

    // Beside the page the thumb rides the sheet's rule, four columns from the window's.
    #expect(beside[0][56] == "│")
    #expect(beside[2][56] == "█")
    #expect(beside[1][56] == "┤")
    // Over the whole window it is at the window's edge, with no column kept for it.
    #expect(covering[0][59] == " ")
    #expect(covering[1][59] == "─")
    #expect(covering[2][59] == "█")
    #expect(covering[2][58] == " ")
    #expect(again == beside)
  }

  @Test
  func `a covering sheet measures no more than one beside the page`() {
    let covering = makeGraph(for: ScrolledSheetApp(), columns: 60, rows: 6)
    let beside = makeGraph(for: ScrolledSheetApp(), columns: 61, rows: 6)

    #expect(covering.statistics.measurements <= beside.statistics.measurements)
  }

  @Test
  func `a drawer with no head over the whole height draws no rule`() async throws {
    func drawer(lines: Int) -> some View {
      Overlay(side: .bottom) {
        ForEach(1..<(lines + 1), id: \.self) { line("line \($0)") }
      }
    }
    let short = try await trimmedRows(drawer(lines: 4), columns: 20, rows: 6)
    let covering = try await trimmedRows(drawer(lines: 9), columns: 20, rows: 6)

    #expect(short == ["", rule(20), " line 1", " line 2", " line 3", " line 4"])
    // Nine rows of body in six: the thumb is in the last column.
    #expect(covering.first == " line 1            █")
    #expect(covering.last?.hasPrefix(" line 6") == true)
  }

  @Test
  func `a drawer's head stays in its rule over the whole height`() async throws {
    let drawn = try await trimmedRows(
      Overlay("Logs", side: .bottom) {
        ForEach(1..<10, id: \.self) { line("line \($0)") }
      }, columns: 20, rows: 4)

    #expect(drawn.first == "── Logs ───── esc ──")
  }

  @Test
  func `a sheet drawn in the page keeps its rule at any width`() async throws {
    let drawn = try await trimmedRows(
      Overlay("Sheet", side: .right) { line("body") }.inPlace(), columns: 40, rows: 3)

    #expect(drawn.last == "│ body")
  }
}

// MARK: - The caret card

@MainActor
@Suite
struct `Overlay at a caret` {
  private var completions: some View {
    List(selection: "review") {
      Item("/recipe").id("review")
      Item("/resize").id("revert")
    }
  }

  /// A field holding `value`, its caret named, and a card at it holding `held`.
  private func picture(
    _ value: String, @ViewBuilder held: () -> some View
  ) async throws -> DrawnPicture {
    try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        Overlay(anchor: .caret("draft")) { held() }
        line("> \(value)")
          .overlayAnchor("caret line")
        HStack(spacing: 0) {
          line("> \(value)")
          CaretMark()
        }.overlayAnchor("draft")
        Spacer()
      }, columns: 60, rows: 8)
  }

  @Test
  func `it stays where it opened while a person types`() async throws {
    let short = try await picture("/re") { completions }
    let long = try await picture("/recipe the tree") { completions }

    #expect(short.rows[2].hasPrefix("╭"))
    #expect(long.rows[2].hasPrefix("╭"))
  }

  @Test
  func `its list's current row draws focused, as the keys go to it`() async throws {
    let drawn = try await picture("/re") { completions }

    #expect(drawn.styles.contains("bg=selection.fill"))
    #expect(!drawn.styles.contains("bg=selection.inactive"))
  }

  @Test
  func `a page key scrolls a long card, and is the field's when nothing in it pages`() {
    let listed = CaretCardApp()
    listed.rows = 30
    let graph = makeGraph(for: listed)
    send(press(.pageDown), to: listed, graph: graph)
    #expect(listed.pages == 0)
    #expect(!screen(graph, TerminalSize(columns: 60, rows: 12)).contains("row 1 "))

    let bare = CaretCardApp()
    send(press(.pageDown), to: bare, graph: makeGraph(for: bare))
    #expect(bare.pages == 1)
  }

  @Test
  func `an input in it does not draw focused`() async throws {
    let drawn = try await picture("/re") { Input("filter") }

    #expect(!drawn.styles.contains("fg=focus"))
  }
}

// MARK: - Narrow windows

/// A card of the default size with the foot `foot`.
@MainActor
private func footed<Foot: View>(@ViewBuilder foot: () -> Foot) -> some View {
  Overlay("Remove 3 notes?", size: .sm) {
    line("They can't come back.")
  } foot: {
    Row(spacing: .sm) { foot() }.justify(.end)
  }.modal()
}

@MainActor
private func threeButtons() -> some View {
  footed {
    Button("Don't save") {}.keyboardShortcut("d")
    Button("Cancel") {}.keyboardShortcut("esc").buttonStyle(.plain)
    Button("Save", role: .primary) {}.keyboardShortcut("enter")
  }
}

@MainActor
private func twoButtons() -> some View {
  footed {
    Button("Cancel") {}.keyboardShortcut("esc").buttonStyle(.plain)
    Button("Delete", role: .danger) {}.keyboardShortcut("enter")
  }
}

/// The rows of `overlay` that hold its card, in a window `columns` wide and `rows` tall.
@MainActor
private func card(
  _ overlay: some View, columns: Int, rows: Int = 9
) async throws -> String {
  try await cells(
    overlay, rows: 0...(rows - 1), columns: 0...(columns - 1),
    in: TerminalSize(columns: columns, rows: rows)
  ).trimmingCharacters(in: .newlines)
}

@MainActor
@Suite
struct `Overlay foot` {
  @Test
  func `a foot that does not fit drops its keys`() async throws {
    #expect(
      try await card(threeButtons(), columns: 40) == """
        ╭─ Remove 3 notes? ────────────────────╮
        │ They can't come back.                │
        ├──────────────────────────────────────┤
        │         ▐Don't save▌  Cancel  ▐Save▌ │
        ╰──────────────────────────────────────╯
        """)
  }

  @Test
  func `a foot still too wide without keys stacks its buttons`() async throws {
    #expect(
      try await card(threeButtons(), columns: 24) == """
        ╭─ Remove 3 notes? ────╮
        │ They can't come      │
        │ back.                │
        ├──────────────────────┤
        │         ▐Don't save▌ │
        │               Cancel │
        │               ▐Save▌ │
        ╰──────────────────────╯
        """)
    #expect(
      try await card(twoButtons(), columns: 18) == """
        ╭─ Remove 3 no… ─╮
        │ They can't     │
        │ come back.     │
        ├────────────────┤
        │         Cancel │
        │       ▐Delete▌ │
        ╰────────────────╯
        """)
  }

  @Test
  func `three buttons drop their keys at 34 columns`() async throws {
    #expect(
      try await card(threeButtons(), columns: 34) == """
        ╭─ Remove 3 notes? ──────────────╮
        │ They can't come back.          │
        ├────────────────────────────────┤
        │   ▐Don't save▌  Cancel  ▐Save▌ │
        ╰────────────────────────────────╯
        """)
  }

  @Test
  func `the page's two buttons drop their keys at 24 columns`() async throws {
    #expect(
      try await card(twoButtons(), columns: 24) == """
        ╭─ Remove 3 notes? ────╮
        │ They can't come      │
        │ back.                │
        ├──────────────────────┤
        │     Cancel  ▐Delete▌ │
        ╰──────────────────────╯
        """)
  }

  @Test
  func `a button wider than the card is cut to it`() async throws {
    let one = footed {
      Button("Delete every note in this project", role: .danger) {}
        .keyboardShortcut("enter")
    }

    #expect(
      try await card(one, columns: 24) == """
        ╭─ Remove 3 no… ─ esc ─╮
        │ They can't come      │
        │ back.                │
        ├──────────────────────┤
        │ ▐Delete every note i │
        ╰──────────────────────╯
        """)
  }

  @Test
  func `a stacked foot stays in sight and leaves the body a row`() async throws {
    let tall = Overlay("Remove?", size: .sm) {
      line("first")
      line("second")
    } foot: {
      Button("Don't save") {}
      Button("Cancel") {}
      Button("Save", role: .primary) {}
    }.modal()

    #expect(
      try await card(tall, columns: 16, rows: 6) == """
        ╭─ Rem… ─ esc ─╮
        │ first        █
        │ ▐Don't save▌ │
        │     ▐Cancel▌ │
        │       ▐Save▌ │
        ╰──────────────╯
        """)
    // Three rows of foot and one of the body do not fit, so the foot's first is cut.
    #expect(
      try await card(tall, columns: 16, rows: 5) == """
        ╭─ Rem… ─ esc ─╮
        │ first        █
        │     ▐Cancel▌ │
        │       ▐Save▌ │
        ╰──────────────╯
        """)
  }

  @Test(arguments: [1, 2])
  func `a card too short for its head and foot keeps the foot`(rows: Int) async throws {
    let drawn = try await card(twoButtons(), columns: 40, rows: rows)

    #expect(!drawn.contains("Remove"))
    #expect(drawn.contains("▐Delete  ⏎▌"))
  }
}

@MainActor
@Suite
struct `Overlay side sheet widths` {
  @Test(
    arguments: [
      (55, false, 55), (60, false, 60), (61, false, 57), (64, false, 60), (72, false, 68),
      (55, true, 55), (60, true, 60), (61, true, 55), (62, true, 56), (63, true, 57),
      (72, true, 66),
    ])
  func `a large sheet leaves four columns of a window wider than sixty`(
    window: Int, isInset: Bool, width: Int
  ) async throws {
    for side in [OverlaySide.left, .right] {
      let sheet = Overlay("Sheet", side: side, size: .lg) {
        line("x")
      }.overlayStyle(isInset ? .inset : .automatic)
      let drawn = try await drawnPicture(
        sheet, columns: window, rows: 6, profile: .unicode)
      let row = drawn.rows[2]
      let margin = isInset && window >= 61 ? 1 : 0
      // A sheet at its edge is measured by the rule under its head, which runs its whole
      // width, and an inset one by its ring.
      let measured =
        if !isInset {
          drawn.rows[1].trimmingCharacters(in: .whitespaces).count
        } else if side == .right {
          window - margin - row.prefix { $0 == " " }.count
        } else {
          row.lastIndex(of: "│").map {
            row.distance(from: row.startIndex, to: $0) + 1 - margin
          } ?? 0
        }
      #expect(measured == width, "\(side) at \(window), inset \(isInset)")
    }
  }

  @Test(arguments: [(72, false, 36), (72, true, 36), (120, true, 60), (122, true, 61)])
  func `a sheet's share is of the window`(
    window: Int, isInset: Bool, width: Int
  ) async throws {
    let drawn = try await drawnPicture(
      Overlay("Sheet", side: .right, size: .fraction(0.5)) {
        line("x")
      }.overlayStyle(isInset ? .inset : .automatic), columns: window, rows: 6,
      profile: .unicode)
    // The sheet's top ring, or the rule under its head, runs its whole width.
    #expect(drawn.rows[1].trimmingCharacters(in: .whitespaces).count == width)
  }

  @Test
  func `an inset drawer takes its share of the window once`() async throws {
    let drawn = try await drawnPicture(
      Overlay("Logs", side: .bottom, size: .md) { line("x") }.overlayStyle(.inset),
      columns: 80, rows: 24, profile: .unicode)

    let top = try #require(drawn.rows.firstIndex { $0.contains("Logs") })
    let bottom = try #require(drawn.rows.lastIndex { $0.contains("╰") })

    #expect(bottom - top + 1 == 12)
  }

  @Test(arguments: [55, 60])
  func `a sheet of the default size covers a window of sixty or less`(window: Int)
    async throws
  {
    let drawn = try await drawnPicture(
      Overlay("Sheet", side: .right) { line("x") },
      columns: window, rows: 6, profile: .unicode)

    #expect(drawn.rows[1] == String(repeating: "─", count: window))
  }
}

// MARK: - Interaction

/// A page of rows that take focus, under an overlay that `o` opens.
private final class PageApp: Application {
  var isOpen = false
  var isNestedOpen = false
  var hasCancel = false
  var isModal = true
  var keepsClosed = false
  var hasEnd = false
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
        } end: {
          if hasEnd {
            Button(icon: .x) { [self] in
              presses.append("end")
              isOpen = false
            }.buttonStyle(.plain)
          }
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
        .modal(isModal)
        .onClose { [self] in
          closes.append("outer")
          isOpen = keepsClosed
        }
      }
    }
    .keyBinding("o", label: "open") { [self] in isOpen = true }
  }

  func apply(_ event: InputEvent) {}
}

/// A page whose dialog, which `o` opens, holds a menubar.
private final class MenuDialogApp: Application {
  var isOpen = false
  var closes = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      line("page")
      if isOpen {
        Overlay("Settings", size: .sm) {
          Menubar([
            MenubarMenu(
              "View", id: "view", items: [MenuItem("zoom-in", label: "Zoom in")])
          ])
          line("body")
        }
        .modal()
        .onClose { [self] in
          closes += 1
          isOpen = false
        }
      }
    }
    .keyBinding("o", label: "open") { [self] in isOpen = true }
  }

  func apply(_ event: InputEvent) {}
}

/// A field with a card at its caret holding `rows` list rows, which counts the page keys
/// that reach the page behind the card.
private final class CaretCardApp: Application {
  var rows = 0
  var pages = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Overlay(anchor: .caret("draft")) {
        if rows > 0 {
          List(selection: "row 1") {
            ForEach(1...rows, id: \.self) { Item("row \($0)").id("row \($0)") }
          }
        } else {
          line("No matches.")
        }
      }
      HStack(spacing: 0) {
        line("> ")
        CaretMark()
      }.overlayAnchor("draft")
      Spacer()
    }
    .keyBinding("pagedown", label: "page") { [self] in pages += 1 }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func makeGraph(
  for app: some Application, columns: Int = 60, rows: Int = 12
) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func send(
  _ events: InputEvent..., to app: some Application, graph: ViewGraph
) {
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
  func `a card that is not modal leaves the page its presses and stays open`() {
    let app = PageApp()
    app.isModal = false
    let graph = makeGraph(for: app, columns: 80)
    send(openKey, to: app, graph: graph)

    // The "Open" button, left of the card.
    for event in click(column: 1, row: 2) {
      send(event, to: app, graph: graph)
    }

    #expect(app.presses == ["open"])
    #expect(app.closes.isEmpty)
    #expect(screen(graph, TerminalSize(columns: 80, rows: 12)).contains("Remove?"))
  }

  @Test
  func `it stays closed though the program keeps it in its tree`() {
    let app = PageApp()
    app.keepsClosed = true
    let graph = makeGraph(for: app)

    send(openKey, press(.escape), press(.escape), press(.down), to: app, graph: graph)

    #expect(app.closes == ["outer"])
    #expect(app.selection == "beta")
    #expect(!screen(graph, TerminalSize(columns: 60, rows: 12)).contains("Remove?"))
  }

  @Test
  func `a second close a driver delivers reports nothing`() throws {
    let app = PageApp()
    app.keepsClosed = true
    let graph = makeGraph(for: app)
    send(openKey, to: app, graph: graph)
    let overlay = try #require(node(role: "overlay", in: graph.describedNodes()))
    let close = DescribedEvent(name: "action", value: .string("close"))

    for _ in 1...2 {
      try Step.deliver(
        close, to: overlay.identity, graph: graph, isolation: MainActor.shared)
    }

    #expect(app.closes == ["outer"])
  }

  @Test
  func `the end control of a head presses like any button`() throws {
    let app = PageApp()
    app.hasEnd = true
    let graph = makeGraph(for: app)
    send(openKey, to: app, graph: graph)
    let drawn = screen(graph, TerminalSize(columns: 60, rows: 12))
    let row = drawn.prefix { $0 != "\n" }

    let close = try #require(row.firstIndex(of: "✘"))

    for event in click(column: row.distance(from: row.startIndex, to: close), row: 0) {
      send(event, to: app, graph: graph)
    }

    #expect(app.presses == ["end"])
    #expect(app.closes.isEmpty)
    #expect(!screen(graph, TerminalSize(columns: 60, rows: 12)).contains("Remove?"))
  }

  @Test
  func `Escape in a dialog closes a menu open inside it, then the dialog`() {
    let app = MenuDialogApp()
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 60, rows: 14))
    graph.layoutIfNeeded()
    func send(_ event: InputEvent) {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    var drawn: String { screen(graph, TerminalSize(columns: 60, rows: 14)) }

    send(openKey)
    send(press(.function(10)))
    #expect(drawn.contains("Zoom in"))

    send(press(.escape))
    #expect(!drawn.contains("Zoom in"))
    #expect(drawn.contains("Settings"))
    #expect(app.closes == 0)

    send(press(.escape))
    #expect(!drawn.contains("Settings"))
    #expect(app.closes == 1)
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

/// The row and column the first `text` of `screen` starts at.
private func position(of text: String, in screen: String) -> (column: Int, row: Int)? {
  for (row, line) in screen.split(separator: "\n", omittingEmptySubsequences: false)
    .enumerated()
  {
    if let found = line.firstRange(of: text) {
      return (line.distance(from: line.startIndex, to: found.lowerBound), row)
    }
  }
  return nil
}

private let pageSize = TerminalSize(columns: 60, rows: 12)

/// A card drawn in the page, inside a modal one.
private final class PreviewApp: Application {
  var closes: [String] = []

  var body: some View {
    Overlay("Outer", size: .lg) {
      Overlay("Preview", size: .sm) {
        line("body")
      } foot: {
        Button("Keep") {}
      }
      .inPlace()
      .onClose { [self] in closes.append("preview") }
    } end: {
      Button(icon: .x) {}.buttonStyle(.plain)
    }
    .modal()
    .onClose { [self] in closes.append("outer") }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite
struct `Overlay way out` {
  @Test
  func `a head with nothing that leaves ends in esc, on a card and on a sheet`()
    async throws
  {
    let card = try await cells(
      Overlay("Details", size: .sm) { line("body") },
      rows: 0...14, columns: 0...79, in: wide, docked: false)
    #expect(card.contains("╭─ Details ────────────────────── esc ─╮"))

    let sheet = try await cells(
      Overlay("Details", side: .right) { line("body") },
      rows: 0...1, columns: 0...39, in: narrow, docked: false)
    #expect(sheet.hasPrefix(" Details                            esc"))

    let cut = try await cells(
      Overlay("A title far too long for its own card", meta: "in vale-api", size: .sm) {
        line("body")
      },
      rows: 0...14, columns: 0...39, in: narrow, docked: false)
    #expect(cut.contains("╭─ A title far too long for it… ─ esc ─╮"))
  }

  @Test
  func `a click from a surface closes it`() throws {
    let app = PageApp()
    let graph = makeGraph(for: app)
    send(openKey, to: app, graph: graph)
    let close = try #require(node(labeled: "Close", in: graph.describedNodes()))

    #expect(
      try graph.deliver(DescribedEvent(name: "click"), to: close.identity) == .handled)

    #expect(app.closes == ["outer"])
  }

  @Test
  func `a press on esc closes it once and the focus goes back`() throws {
    let app = PageApp()
    let graph = makeGraph(for: app)
    send(openKey, to: app, graph: graph)
    let esc = try #require(position(of: "esc", in: screen(graph, pageSize)))

    for event in click(column: esc.column + 1, row: esc.row) {
      send(event, to: app, graph: graph)
    }

    #expect(app.closes == ["outer"])
    #expect(app.presses.isEmpty)
    #expect(!screen(graph, pageSize).contains("Remove?"))
    send(press(.down), to: app, graph: graph)
    #expect(app.selection == "beta")
  }

  @Test
  func `a press on esc released elsewhere leaves it open`() throws {
    let app = PageApp()
    let graph = makeGraph(for: app)
    send(openKey, to: app, graph: graph)
    let esc = try #require(position(of: "esc", in: screen(graph, pageSize)))

    send(click(column: esc.column, row: esc.row)[0], to: app, graph: graph)
    send(click(column: esc.column, row: esc.row + 2)[1], to: app, graph: graph)

    #expect(app.closes.isEmpty)
    #expect(screen(graph, pageSize).contains("Remove?"))
  }

  @Test
  func `a button that shows esc takes its place, whenever the foot holds one`() throws {
    let app = PageApp()
    app.isOpen = true
    app.hasCancel = true
    let graph = makeGraph(for: app)
    func head() throws -> Substring {
      let drawn = screen(graph, pageSize)
      let title = try #require(position(of: "Remove?", in: drawn))
      return drawn.split(separator: "\n", omittingEmptySubsequences: false)[title.row]
    }
    #expect(try !head().contains("esc"))

    app.hasCancel = false
    send(press(.down), to: app, graph: graph)
    #expect(try head().contains("esc ─╮"))

    app.hasCancel = true
    send(press(.down), to: app, graph: graph)
    #expect(try !head().contains("esc"))
  }

  @Test
  func `a button showing esc scrolled out of sight leaves the head its esc`()
    async throws
  {
    let drawn = try await cells(
      Overlay("Long", size: .sm) {
        ForEach(1..<31, id: \.self) { line("replica \($0)") }
        Button("Cancel") {}.keyboardShortcut("esc")
      },
      rows: 0...14, columns: 0...79, in: wide, docked: false)

    #expect(!drawn.contains("Cancel"))
    #expect(drawn.contains("─ esc ─╮"))
  }

  @Test
  func `a binding takes the Escape key and the head's esc still closes`() throws {
    let app = BoundApp()
    let graph = makeGraph(for: app)
    let esc = try #require(position(of: "esc", in: screen(graph, pageSize)))

    send(press(.escape), to: app, graph: graph)
    #expect(app.backs == 1)
    #expect(app.closes == 0)

    for event in click(column: esc.column, row: esc.row) {
      send(event, to: app, graph: graph)
    }
    #expect(app.backs == 1)
    #expect(app.closes == 1)
  }

  @Test
  func `a menu open inside it leaves the head its esc`() throws {
    let app = MenuDialogApp()
    let size = TerminalSize(columns: 60, rows: 14)
    let graph = makeGraph(for: app, columns: 60, rows: 14)

    send(openKey, press(.function(10)), to: app, graph: graph)

    let drawn = screen(graph, size)
    #expect(drawn.contains("Zoom in"))
    let title = try #require(position(of: "Settings", in: drawn))
    let lines = drawn.split(separator: "\n", omittingEmptySubsequences: false)
    #expect(lines[title.row].contains("esc ─╮"))
  }

  @Test
  func `what end draws takes its place, on screen and in the tree`() throws {
    let app = PageApp()
    app.hasEnd = true
    let graph = makeGraph(for: app)
    send(openKey, to: app, graph: graph)

    #expect(!screen(graph, pageSize).contains("esc"))
    let overlay = try #require(node(role: "overlay", in: graph.describedNodes()))
    #expect(overlay.slots["end"]?.map(\.viewDescription?.role) == ["button"])
    #expect(node(labeled: "Close", in: [overlay]) == nil)
  }

  @Test
  func `it is a button named Close, no focus stop, and lights under the pointer`()
    throws
  {
    let app = PageApp()
    let graph = makeGraph(for: app)
    send(openKey, to: app, graph: graph)
    let esc = try #require(position(of: "esc", in: screen(graph, pageSize)))
    let overlay = try #require(node(role: "overlay", in: graph.describedNodes()))
    #expect(overlay.slots["end"]?.map(\.viewDescription?.label) == ["Close"])

    func underline() -> Bool {
      var buffer = Buffer(size: pageSize)
      var cursorPosition: TerminalPosition?
      withUnsafeMutablePointer(to: &buffer) { bufferStorage in
        withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
          graph.render(
            into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
        }
      }
      return buffer[esc.row, esc.column].style.underlineStyle == .single
    }
    #expect(!underline())
    send(
      .mouse(
        MouseEvent(
          kind: .move,
          position: TerminalPosition(column: esc.column, row: esc.row))),
      to: app, graph: graph)
    #expect(underline())

    send(press(.tab), press(.enter), to: app, graph: graph)
    #expect(app.presses == ["delete"])
  }

  @Test
  func `a card drawn in the page keeps its esc to itself`() throws {
    let app = PreviewApp()
    let graph = makeGraph(for: app, columns: 80, rows: 15)
    let size = TerminalSize(columns: 80, rows: 15)
    let esc = try #require(position(of: "esc", in: screen(graph, size)))

    for event in click(column: esc.column, row: esc.row) {
      send(event, to: app, graph: graph)
    }

    #expect(app.closes.isEmpty)
    #expect(screen(graph, size).contains("Preview"))
  }

  @Test
  func `a card with no head draws none`() {
    let app = CaretCardApp()
    let graph = makeGraph(for: app)

    #expect(!screen(graph, pageSize).contains("esc"))
  }

  @Test
  func `a button showing esc in the card over it leaves a card its own`() throws {
    let app = StackedApp()
    let graph = makeGraph(for: app, columns: 60, rows: 24)
    let size = TerminalSize(columns: 60, rows: 24)

    let drawn = screen(graph, size)
    let lines = drawn.split(separator: "\n", omittingEmptySubsequences: false)

    #expect(lines[0].hasSuffix("─ esc ─╮"))
    let over = try #require(
      position(of: "Over", in: String(lines.dropFirst().joined(separator: "\n"))))
    #expect(!lines[over.row + 1].contains("esc"))
  }
}

/// A modal card whose body binds Escape, counting what the binding and the close run.
private final class BoundApp: Application {
  var isOpen = true
  var backs = 0
  var closes = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      line("page")
      if isOpen {
        Overlay("Bound", size: .sm) {
          line("body").keyBinding("esc", label: "back") { [self] in backs += 1 }
        }
        .modal()
        .onClose { [self] in
          closes += 1
          isOpen = false
        }
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A card with no button, and over it one whose button shows `esc`.
private final class StackedApp: Application {
  var body: some View {
    Overlay("Under", size: .lg) {
      Overlay("Over", size: .sm) {
        line("inner")
      } foot: {
        Button("Cancel") {}.keyboardShortcut("esc")
      }
      .modal()
      ForEach(1..<31, id: \.self) { index in line("replica \(index)") }
    }
    .modal()
  }

  func apply(_ event: InputEvent) {}
}

/// The first of `nodes`, or of the nodes they hold, labelled `label`.
private func node(labeled label: String, in nodes: [DescribedNode]) -> DescribedNode? {
  for found in nodes {
    if found.viewDescription?.label == label {
      return found
    }
    let held = found.children + found.slots.values.flatMap(\.self)
    if let inner = node(labeled: label, in: held) {
      return inner
    }
  }
  return nil
}

/// The first of `nodes`, or of the nodes they hold, with the role `role`.
private func node(role: String, in nodes: [DescribedNode]) -> DescribedNode? {
  for found in nodes {
    if found.viewDescription?.role == role {
      return found
    }
    let held = found.children + found.slots.values.flatMap(\.self)
    if let inner = node(role: role, in: held) {
      return inner
    }
  }
  return nil
}

/// The column of the card's left corner on the screen's first row.
private func cardColumn(_ screen: String) -> Int? {
  screen.prefix { $0 != "\n" }.enumerated().first { $0.element == "╭" }?.offset
}

// MARK: - The page behind

@MainActor
@Suite
struct `The page behind a modal card` {
  /// The rows of a page of filled shapes and a program's own half blocks, under a modal
  /// card when `isAsking`.
  private func page(isAsking: Bool, profile: PictureProfile) async throws -> [String] {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        Button("Change model") {}
        Badge("new")
        Input(Binding(get: { "web" }, set: { _ in })).frame(width: 7)
        Toggle("Mail", isOn: false).toggleStyle(.compactSwitch)
        line("▐▌ ▌▐")
        Avatar("Ada").size(.lg)
        Toggle(isOn: true).toggleStyle(.segmented)
        if isAsking {
          Overlay("Sure?", size: .sm) { line("Now?") }.modal()
        }
      }, columns: 40, rows: 24, profile: profile)
    return picture.rows.prefix(9).map { row in
      var cut = row[...]
      while cut.last == " " {
        cut = cut.dropLast()
      }
      return String(cut)
    }
  }

  @Test
  func `loses the half blocks that end its fills and keeps every cell in place`()
    async throws
  {
    let open = try await page(isAsking: false, profile: .unicode)
    let behind = try await page(isAsking: true, profile: .unicode)
    #expect(open[0] == "▐Change model▌")
    #expect(behind[0] == "[Change model]")
    #expect(open[1] == "▐new▌")
    #expect(behind[1] == " new")
    #expect(behind[5].isEmpty)
    #expect(behind[6] == "  AD")
    #expect(behind[7].isEmpty)
  }

  @Test
  func `loses the ends of a reversed chip without color and keeps brackets`()
    async throws
  {
    let open = try await page(isAsking: false, profile: .noColor)
    let behind = try await page(isAsking: true, profile: .noColor)
    #expect(open[1] == "▐new▌")
    #expect(behind[1] == " new")
    #expect(behind[0] == "[Change model]")
  }

  @Test
  func `draws a focused field without ends, since the card takes the focus`() async throws
  {
    let behind = try await page(isAsking: true, profile: .unicode)
    #expect(behind[2] == " web")
  }

  @Test
  func `keeps a box that is off as brackets`() async throws {
    let open = try await page(isAsking: false, profile: .unicode)
    let behind = try await page(isAsking: true, profile: .unicode)
    #expect(open[3].hasPrefix("▐ ▌"))
    #expect(behind[3].hasPrefix("[ ]"))
  }

  @Test(arguments: [PictureProfile.unicode, .noColor])
  func `keeps the chosen side of a segment told in brackets`(profile: PictureProfile)
    async throws
  {
    let open = try await page(isAsking: false, profile: profile)
    let behind = try await page(isAsking: true, profile: profile)
    #expect(open[8].contains("▐On▌"))
    #expect(behind[8].contains("Off"))
    #expect(behind[8].contains("[On]"))
  }

  @Test(arguments: [PictureProfile.unicode, .noColor, .light16])
  func `keeps the chosen tab, page, place and day told in brackets`(
    profile: PictureProfile
  ) async throws {
    var raised = KindLooks()
    raised.navActivePill = .neutralRaised
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        Tabs(
          [TabsItem("Files", id: "files"), TabsItem("Log", id: "log")], selection: "log"
        )
        .tabsStyle(.segmented)
        Pager(page: 2, pages: 3).pagerStyle(.pages)
        Nav([NavItem("Home", id: "home"), NavItem("Logs", id: "logs")], active: "home")
          .navStyle(.pills)
        Nav([NavItem("Docs", id: "docs"), NavItem("Keys", id: "keys")], active: "keys")
          .navStyle(.pills)
          .environment(\.kindLooks, raised)
        CalendarView(.day("2026-10-21"))
        Overlay("Sure?", size: .sm) { line("Now?") }.modal()
      }, columns: 80, rows: 30, profile: profile)
    let behind = picture.rows.joined(separator: "\n")
    #expect(behind.contains("[Log]"))
    #expect(behind.contains("[2]"))
    #expect(behind.contains("[Home]"))
    #expect(behind.contains("[Keys]"))
    #expect(behind.contains("[21]"))
  }

  @Test
  func `keeps a program's own half blocks`() async throws {
    let behind = try await page(isAsking: true, profile: .unicode)
    #expect(behind[4] == "▐▌ ▌▐")
  }

  /// The rows of `content` drawn alone, and under a modal card.
  private func openAndBehind(
    _ content: some View, columns: Int = 60, profile: PictureProfile = .unicode
  ) async throws -> (open: [String], behind: [String]) {
    let open = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) { content },
      columns: columns, rows: 20, profile: profile)
    let behind = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        content
        Overlay("Sure?", anchor: .bottom, size: .sm) { line("Now?") }.modal()
      }, columns: columns, rows: 20, profile: profile)
    return (open.rows, behind.rows)
  }

  @Test(arguments: [PictureProfile.unicode, .noColor, .light16])
  func `ends every button in brackets, whatever its look`(profile: PictureProfile)
    async throws
  {
    let (_, behind) = try await openAndBehind(
      HStack(spacing: 1) {
        Button("Go", role: .primary) {}
        Button("Std") {}
        Button("On") {}.pressed()
        Button("Rm", role: .danger) {}
        Button("Dis") {}.disabled(true)
      }, profile: profile)
    #expect(behind[0].hasPrefix("[Go] [Std] [On] [Rm] [Dis]"))

    func row(_ button: TableButton) -> TableRow {
      TableRow(button.text ?? "", cells: ["act": .button(button)])
    }
    let (_, table) = try await openAndBehind(
      Table(
        columns: [TableColumn("act", grow: 1)],
        rows: [
          row(TableButton("Go", act: "go", role: .primary)),
          row(TableButton("Std", act: "std")),
          row(TableButton("Rm", act: "rm", role: .danger)),
          row(TableButton("Dis", act: "dis").disabled()),
        ]), profile: profile)
    let cells = table.map { $0.trimmingCharacters(in: .whitespaces) }
    for label in ["[Go]", "[Std]", "[Rm]", "[Dis]"] {
      #expect(cells.contains(label))
    }
  }

  @Test(arguments: [PictureProfile.unicode, .noColor])
  func `keeps the weight of a pressed toggle, under one card or two`(
    profile: PictureProfile
  ) async throws {
    let size = TerminalSize(columns: 60, rows: 20)
    for cards in 1...2 {
      let graph = ViewGraph(
        root: {
          VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 1) {
              Button("Off") {}
              Button("On") {}.pressed()
            }
            Overlay("Sure?", anchor: .bottom, size: .sm) { line("Now?") }.modal()
            if cards == 2 {
              Overlay("Really?", anchor: .bottom, size: .sm) { line("Yes?") }.modal()
            }
          }
        }, size: size)
      graph.layoutIfNeeded()
      let buffer = frame(of: graph, size: size)
      let row = (0..<12).map { buffer[0, $0] }
      #expect(
        row.map(\.content)
          == "[Off] [On]  ".map { $0 == " " ? row[11].content : .grapheme("\($0)") })
      #expect(row[1].style.attributes.contains(.bold) == false)
      #expect(row[7].style.attributes.contains(.bold))
      #expect(row[8].style.attributes.contains(.bold))
    }
  }

  @Test
  func `writes its cut marks as text, whatever ends the text beside them`() async throws {
    let table = Table(
      columns: [TableColumn("s", head: "state", grow: 1)],
      rows: [
        TableRow("x", cells: ["s": .badge("deploying-now-for-long", tone: .success)])
      ]
    )
    let (open, behind) = try await openAndBehind(table, columns: 16)
    let cut = try #require(open.firstIndex { $0.contains("…") })
    #expect(behind[cut].contains("…"))

    let column = Row(alignment: .start, spacing: .sm) {
      Col(spacing: .none) {
        line("one")
        Badge("new")
        line("three")
      }
      .frame(maxHeight: .lines(2))
      line("beside")
    }
    let (openColumn, behindColumn) = try await openAndBehind(column)
    #expect(openColumn[1].hasPrefix("▐new…"))
    #expect(behindColumn[1].hasPrefix(" new…"))

    let spans = TesseraCore.Text(
      TextSpan("▐", style: Style(foreground: .ansi(.red)).ending(.blank)),
      TextSpan("abcdefgh")
    )
    .lineLimit(1).frame(width: 4)
    let (openText, behindText) = try await openAndBehind(spans)
    #expect(openText[0] == "▐ab…")
    #expect(behindText[0] == " ab…")
  }

  @Test(arguments: [PictureProfile.unicode, .noColor, .light16])
  func `keeps a picker's chosen tab, filters and row chips told in brackets`(
    profile: PictureProfile
  ) async throws {
    // The chips are on a row the selection is not on, whose reverse video brackets them all.
    let (_, behind) = try await openAndBehind(
      PickerSheet(
        items: [
          PickerSheetItem("bee", id: "bee"),
          PickerSheetItem("ant", id: "ant")
            .chips([PickerSheetChip("main").on(), PickerSheetChip("dev")]),
        ], selection: "bee"
      )
      .tabs([PickerSheetTab("New", id: "new"), PickerSheetTab("Star", id: "star")])
      .tab("star")
      .strip(
        PickerSheetStrip(
          label: "F",
          items: [
            PickerSheetStripItem("Err", id: "e").on(),
            PickerSheetStripItem("Off", id: "o"),
          ])),
      columns: 70, profile: profile)
    let text = behind.joined(separator: "\n")
    #expect(text.contains("New [Star]"))
    #expect(text.contains("[✔ Err]  Off"))
    #expect(text.contains("[main]  dev "))
  }

  @Test(arguments: [PictureProfile.unicode, .noColor, .ascii])
  func `takes the bars off a select the program holds open`(profile: PictureProfile)
    async throws
  {
    let (open, behind) = try await openAndBehind(
      Picker(selection: "ada", options: [PickerOption("Ada", value: "ada")]).search()
        .open(),
      columns: 20, profile: profile)
    let bars = profile == .ascii ? (">", "<") : ("▌", "▐")
    #expect(open[0].hasPrefix(bars.0))
    #expect(open[0].hasSuffix(bars.1))
    #expect(behind[0].hasPrefix(" "))
    #expect(!behind[0].contains(bars.1))
    #expect(behind[0].contains("Type to"))
  }

  @Test
  func `turns a picker's focus bars into brackets or blanks`() {
    let page = PickerSheetPage()
    let size = TerminalSize(columns: 80, rows: 24)
    let graph = ViewGraph(root: { page.body }, size: size)
    func drawn() -> String {
      graph.update()
      graph.layoutIfNeeded()
      return drawnText(of: graph, columns: size.columns, rows: size.rows)
    }
    func press(_ code: KeyCode) {
      _ = Step.run(
        page, graph: graph, event: .key(Key(code: code, modifiers: [])),
        isolation: MainActor.shared)
    }
    /// The screen with a card over the page.
    func behind() -> String {
      page.isAsking = true
      defer {
        page.isAsking = false
        _ = drawn()
      }
      return drawn()
    }
    _ = drawn()
    press(.tab)
    #expect(drawn().contains("┃Star┃"))
    #expect(behind().contains("New [Star]"))
    press(.tab)
    #expect(drawn().contains("┃✔ Err┃"))
    #expect(behind().contains("[✔ Err]"))
    press(.right)
    #expect(drawn().contains("┃Off┃"))
    let off = behind()
    #expect(off.contains("[✔ Err]  Off "))
    #expect(!off.contains("┃Off┃"))
  }

  @Test
  func `draws the page as before once the card is closed`() {
    let flag = CardFlag()
    let size = TerminalSize(columns: 60, rows: 20)
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          Badge("page")
          Toggle(isOn: true).toggleStyle(.segmented)
          Button("On") {}.pressed()
          if flag.isOpen {
            Overlay("Sure?", size: .sm) { line("Now?") }.modal()
          }
        }
      }, size: size)
    graph.layoutIfNeeded()
    let before = frame(of: graph, size: size)
    flag.isOpen = true
    graph.update()
    graph.layoutIfNeeded()
    #expect(frame(of: graph, size: size) != before)
    flag.isOpen = false
    graph.update()
    graph.layoutIfNeeded()
    #expect(frame(of: graph, size: size) == before)
  }

  @Test
  func `leaves the brackets and cut marks of an ASCII page as they are`() async throws {
    let row = Row(alignment: .start, spacing: .sm) {
      Col(spacing: .none) {
        Tabs(
          [TabsItem("Files", id: "files"), TabsItem("Log", id: "log")], selection: "log"
        )
        .tabsStyle(.segmented)
        line("three")
      }
      .frame(maxHeight: .lines(1))
      Button("Go") {}
    }
    let (open, behind) = try await openAndBehind(row, profile: .ascii)
    #expect(open[0].contains("[Log~"))
    #expect(open[0].hasSuffix("[Go]"))
    #expect(behind[0] == open[0])
  }

  private func frame(of graph: ViewGraph, size: TerminalSize) -> Buffer {
    var buffer = Buffer(size: size)
    var cursor: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { buffer in
      withUnsafeMutablePointer(to: &cursor) { cursor in
        graph.render(into: Frame(buffer: buffer, cursorPosition: cursor))
      }
    }
    return buffer
  }
}

private final class CardFlag {
  var isOpen = false
}

/// A picker with tabs and filters, under a card while `isAsking`.
private final class PickerSheetPage: Application {
  var isAsking = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      PickerSheet(items: [PickerSheetItem("ant", id: "ant")], selection: "ant")
        .tabs([PickerSheetTab("New", id: "new"), PickerSheetTab("Star", id: "star")])
        .tab("star")
        .strip(
          PickerSheetStrip(
            label: "F",
            items: [
              PickerSheetStripItem("Err", id: "e").on(),
              PickerSheetStripItem("Off", id: "o"),
            ]))
      if isAsking {
        Overlay("Sure?", anchor: .bottom, size: .sm) { line("Now?") }.modal()
      }
    }
  }

  func apply(_ event: InputEvent) {}
}
