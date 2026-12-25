import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The items the capsule's popover reported.
@MainActor
private final class Reports {
  var items: [String] = []
}

private func phase(
  _ id: String, title: String? = nil, _ statuses: ChecklistItemStatus?...
) -> ChecklistPhase {
  ChecklistPhase(
    id, title: title ?? id,
    items: statuses.enumerated().map {
      ChecklistItem("\(id) \($0.offset)", id: "\($0.offset)", status: $0.element)
    })
}

/// The rows `screen` shows, without the blanks that end them.
private func lines(of screen: ScreenGrid) -> [String] {
  screen.rows.map { row in
    var line = String(row.filter { !$0.isContinuation }.map(\.cell.character))
    while line.last == " " {
      line.removeLast()
    }
    return line
  }
}

/// What `root` draws at `columns` by `rows`.
@MainActor
private func drawn<Root: View>(
  columns: Int, rows: Int, keys: [InputEvent] = [],
  @ViewBuilder _ root: @escaping @MainActor () -> Root
) async throws -> [String] {
  try await lines(
    of: listScreen(
      of: { ListViewApp { VStack(alignment: .leading, spacing: 0) { root() } } },
      columns: columns, rows: rows, keys: keys))
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Checklist kind` {
  @Test
  func `a capsule names the first step under way, then waiting, then blocked`()
    async throws
  {
    let shown = try await drawn(columns: 30, rows: 4) {
      Checklist(mode: .hud, phases: [phase("a", .pending, .done, .active)])
      Checklist(mode: .hud, phases: [phase("b", .blocked, .pending, .done)])
      Checklist(mode: .hud, phases: [phase("c", .done, .blocked)])
      Checklist(mode: .hud, phases: [phase("d", .done, .dropped)])
    }

    #expect(
      shown.map { $0.trimmingCharacters(in: .whitespaces) } == [
        "▐◐ a 2  1/3▌",
        "▐○ b 1  1/3▌",
        "▐⚠ c 1  1/2▌",
        "▐✔ All done  2/2▌",
      ])
  }

  @Test
  func `a capsule with no steps says so, and the other modes draw nothing`()
    async throws
  {
    let shown = try await drawn(columns: 20, rows: 4) {
      Checklist(phases: [phase("a")].map { ChecklistPhase($0.id, items: []) })
      Checklist(mode: .reminder, phases: [phase("b", .done, .dropped)])
      Checklist(mode: .hud, phases: [])
      Text("after")
    }

    #expect(shown[0].trimmingCharacters(in: .whitespaces) == "▐No steps▌")
    #expect(shown[1] == "after")
  }

  @Test
  func `a capsule wider than its place cuts the step and keeps the count`()
    async throws
  {
    let shown = try await drawn(columns: 18, rows: 1) {
      Checklist(
        mode: .hud,
        phases: [
          ChecklistPhase(
            "a",
            items: [
              ChecklistItem("Comment on the report", id: "1", status: .active),
              ChecklistItem("Send it", id: "2"),
            ])
        ])
    }

    #expect(shown == ["▐◐ Comment …  0/2▌"])
  }

  @Test
  func `a popover shorter than its list keeps the cursor's phase in sight`()
    async throws
  {
    let phases = (1...4).map { phase("p\($0)", .pending, .pending) }
    let screen = { @MainActor (keys: [InputEvent]) in
      try await drawn(columns: 30, rows: 8, keys: keys) {
        ForEach(Array(0..<7), id: \.self) { _ in Text(" ") }
        Checklist(mode: .hud, phases: phases)
      }
    }

    let first = try await screen([listKey(.enter)])
    let last = try await screen(
      [listKey(.enter)] + Array(repeating: listKey(.down), count: 3))

    #expect(first.contains { $0.contains("▾ p1") })
    #expect(!first.contains { $0.contains("▾ p4") })
    #expect(last.contains { $0.contains("▾ p4") })
  }

  @Test
  func `a popover closes when the focus leaves its capsule`() {
    let reports = Reports()
    let list = Checklist(mode: .hud, phases: [phase("a", .active)])
      .onActivate { reports.items.append($0) }
    var state = ChecklistState()
    list.reconcile(&state, isFocused: true)
    _ = state.press()

    list.reconcile(&state, isFocused: true)
    #expect(state.isCapsuleOpen)

    list.reconcile(&state, isFocused: false)
    #expect(!state.isCapsuleOpen)
  }

  @Test
  func `a disabled list strikes its finished steps and takes no focus`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Checklist(phases: [phase("a", .done, .pending)])
            .environment(\.isEnabled, false)
        }
      }, columns: 20, rows: 3)

    let struck = screen.rows.map { row in
      row.contains(where: \.cell.strikethrough)
    }
    #expect(struck == [false, true, false])
    #expect(styles(of: "a", in: screen).allSatisfy { !$0.contains("underline") })
  }

  @Test
  func `a dropped step is named after its text and before its note`() async throws {
    let shown = try await drawn(columns: 20, rows: 6) {
      Checklist(phases: [
        ChecklistPhase(
          "a",
          items: [
            ChecklistItem("Ring the printers", id: "1", status: .dropped),
            ChecklistItem("Post it", id: "2", status: .dropped, note: "no stamps"),
          ])
      ])
    }

    #expect(
      Array(shown.prefix(5)) == [
        "⊘ Ring the printers",
        "  dropped",
        "⊘ Post it  dropped",
        "  no stamps",
        "",
      ])
  }

  @Test
  func `a tool reads each step as a part of its own rows`() {
    let list = Checklist(phases: [
      ChecklistPhase(
        "a",
        items: [
          ChecklistItem("Ring the printers", id: "1", status: .dropped),
          ChecklistItem("Post it", id: "2", note: "no stamps"),
        ])
    ])

    let parts = list.describedParts(
      in: TerminalSize(columns: 20, rows: 6), charset: .unicode
    ).filter { $0.role == "checklistStep" }

    #expect(parts.map(\.label) == ["Ring the printers, dropped", "Post it"])
    #expect(parts.map(\.rect.origin.row) == [0, 2])
    #expect(parts.map(\.rect.size.rows) == [2, 2])
    #expect(parts.allSatisfy { $0.pressCell == nil })
  }

  @Test
  func `a tool that activates the capsule is heard only where there is a capsule`() {
    let reports = Reports()
    let activate = DescribedEvent(name: "activate", value: .string("hud"))
    let phases = [phase("a", .active)]

    let handled = [ChecklistMode.full, .hud, .reminder].map { mode in
      Checklist(mode: mode, phases: phases)
        .onActivate { reports.items.append($0) }
        .receive(activate)
    }

    #expect(handled == [.ignored, .handled, .ignored])
    #expect(reports.items == ["hud"])
  }
}
