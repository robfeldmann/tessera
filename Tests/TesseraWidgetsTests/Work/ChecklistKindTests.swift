@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @_spi(Looks) @testable import TesseraWidgets

/// The items the capsule's popover reported.
@MainActor
private final class Reports {
  var items: [String] = []
}

/// The text of a field.
@MainActor
private final class Draft {
  var text = ""
}

private func phase(
  _ id: String, title: String? = nil, _ statuses: WorkStatus?...
) -> ChecklistControlPhase {
  ChecklistControlPhase(
    id, title: title ?? id,
    items: statuses.enumerated().map {
      ChecklistControlStep("\(id) \($0.offset)", id: "\($0.offset)", status: $0.element)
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

/// A list of `phases` in a capsule on the last row of a screen, driven one event at a time,
/// with what the screen shows as the popover opens and after each event.
@MainActor
private func popover(
  _ phases: [ChecklistControlPhase], columns: Int = 30, rows: Int = 8,
  events: [InputEvent]
) async throws -> [[String]] {
  var registry = ApplicationRegistry()
  registry.register("view", viewports: [.desktop]) {
    ListViewApp {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(Array(0..<rows - 1), id: \.self) { row in Text("page \(row)") }
          ChecklistControl(mode: .hud, phases: phases)
          ForEach(Array(0..<rows), id: \.self) { row in Text("below \(row)") }
        }
      }
    }
  }
  let shots = Shots()
  try await registry.withHeadlessHost(
    "view", at: .custom(TerminalSize(columns: columns, rows: rows)), terminal: listProbe
  ) { host in
    for event in [listKey(.enter)] + events {
      try await host.send(event, queued: [])
      shots.screens.append(lines(of: host.screen))
    }
  }
  return shots.screens
}

@MainActor
private final class Shots {
  var screens: [[String]] = []
}

private func mouse(_ kind: MouseEventKind, row: Int, column: Int = 4) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

private func click(row: Int, column: Int = 4) -> [InputEvent] {
  [
    mouse(.press(.left), row: row, column: column),
    mouse(.release(.left), row: row, column: column),
  ]
}

/// The steps and phase titles a popover shows in `screen`, top first.
private func rows(of screen: [String]) -> [String] {
  screen.compactMap { line in
    guard line.hasPrefix("│") else {
      return nil
    }
    let words = line.dropFirst().split(separator: " ").filter { $0 != "│" && $0 != "█" }
    return words.dropFirst().joined(separator: " ")
  }
}

/// Phases named `p1` and on, with as many steps each as `counts` says.
private func numbered(_ counts: Int...) -> [ChecklistControlPhase] {
  counts.enumerated().map { place, count in
    ChecklistControlPhase(
      "p\(place + 1)", title: "p\(place + 1)",
      items: (0..<count).map { ChecklistControlStep("p\(place + 1).\($0)", id: "\($0)") })
  }
}

/// One phase without a title, of `count` steps.
private func untitled(_ count: Int) -> [ChecklistControlPhase] {
  [
    ChecklistControlPhase(
      "a", items: (0..<count).map { ChecklistControlStep("s.\($0)", id: "\($0)") })
  ]
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Checklist kind` {
  @Test
  func `a capsule names the first step under way, then waiting, then asking`()
    async throws
  {
    let shown = try await drawn(columns: 30, rows: 4) {
      ChecklistControl(mode: .hud, phases: [phase("a", .pending, .done, .running)])
      ChecklistControl(mode: .hud, phases: [phase("b", .ask, .pending, .done)])
      ChecklistControl(mode: .hud, phases: [phase("c", .done, .ask)])
      ChecklistControl(mode: .hud, phases: [phase("d", .done, .cancelled)])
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
  func `a checklist with no steps draws nothing in every mode`()
    async throws
  {
    let shown = try await drawn(columns: 20, rows: 4) {
      ChecklistControl(
        phases: [phase("a")].map { ChecklistControlPhase($0.id, items: []) })
      ChecklistControl(mode: .reminder, phases: [phase("b", .done, .cancelled)])
      ChecklistControl(mode: .hud, phases: [])
      Text("after")
    }

    #expect(shown[0] == "after")
  }

  @Test
  func `a capsule wider than its place cuts the step and keeps the count`()
    async throws
  {
    let shown = try await drawn(columns: 18, rows: 1) {
      ChecklistControl(
        mode: .hud,
        phases: [
          ChecklistControlPhase(
            "a",
            items: [
              ChecklistControlStep("Comment on the report", id: "1", status: .running),
              ChecklistControlStep("Send it", id: "2"),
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
        ChecklistControl(mode: .hud, phases: phases)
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
    let list = ChecklistControl(mode: .hud, phases: [phase("a", .running)])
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
          ChecklistControl(phases: [phase("a", .done, .pending)])
            .disabled()
        }
      }, columns: 20, rows: 3)

    let struck = screen.rows.map { row in
      row.contains(where: \.cell.strikethrough)
    }
    #expect(struck == [false, true, false])
    #expect(styles(of: "a", in: screen).allSatisfy { !$0.contains("underline") })
    #expect(
      screen.rows.joined().allSatisfy {
        $0.cell.background == .default && !$0.cell.reverse
      })
  }

  @Test
  func `a step that failed says so, is named by the capsule, and counts as open`()
    async throws
  {
    let phases = [
      ChecklistControlPhase(
        "a", title: "Ship",
        items: [
          ChecklistControlStep("Publish", id: "1", status: .failed, note: "no access"),
          ChecklistControlStep("Announce", id: "2"),
        ])
    ]
    let list = try await drawn(columns: 30, rows: 4) { ChecklistControl(phases: phases) }
    #expect(
      list == ["▾ Ship  0/2", "  ✘ Publish  failed", "    no access", "  ○ Announce"])
    let capsule = try await drawn(columns: 30, rows: 1) {
      ChecklistControl(mode: .hud, phases: phases)
    }
    #expect(capsule.first?.contains("✘ Publish") == true)
    let reminder = try await drawn(columns: 30, rows: 1) {
      ChecklistControl(mode: .reminder, phases: phases)
    }
    #expect(reminder.first?.contains("2 steps still open") == true)
  }

  @Test
  func `a cancelled step is named after its text and before its note`() async throws {
    let shown = try await drawn(columns: 20, rows: 6) {
      ChecklistControl(phases: [
        ChecklistControlPhase(
          "a",
          items: [
            ChecklistControlStep("Ring the printers", id: "1", status: .cancelled),
            ChecklistControlStep(
              "Post it", id: "2", status: .cancelled, note: "no stamps"),
          ])
      ])
    }

    #expect(
      Array(shown.prefix(5)) == [
        "⊘ Ring the printers",
        "  cancelled",
        "⊘ Post it  cancelled",
        "  no stamps",
        "",
      ])
  }

  @Test
  func `a tool reads each step as a part of its own rows`() {
    let list = ChecklistControl(phases: [
      ChecklistControlPhase(
        "a",
        items: [
          ChecklistControlStep("Ring the printers", id: "1", status: .cancelled),
          ChecklistControlStep("Post it", id: "2", note: "no stamps"),
        ])
    ])

    let parts = list.describedParts(
      in: TerminalSize(columns: 20, rows: 6), charset: .unicode
    ).filter { $0.role == "checklistStep" }

    #expect(parts.map(\.label) == ["Ring the printers, cancelled", "Post it"])
    #expect(parts.map(\.rect.origin.row) == [0, 2])
    #expect(parts.map(\.rect.size.rows) == [2, 2])
    #expect(parts.allSatisfy { $0.pressCell == nil })
  }

  @Test
  func `Enter on the capsule reports once, as it opens the list`() async throws {
    let reports = Reports()
    _ = try await listScreen(
      of: {
        ListViewApp {
          ChecklistControl(mode: .hud, phases: [phase("a", .running)])
            .onActivate { reports.items.append($0) }
        }
      }, columns: 20, rows: 6, keys: [listKey(.enter)])

    #expect(reports.items == ["hud"])
  }

  @Test
  func `a tool that activates the capsule is heard only where there is a capsule`() {
    let reports = Reports()
    let activate = DescribedEvent(name: "activate", value: .string("hud"))
    let phases = [phase("a", .running)]

    let handled = [ChecklistMode.full, .hud, .reminder].map { mode in
      ChecklistControl(mode: mode, phases: phases)
        .onActivate { reports.items.append($0) }
        .receive(activate)
    }

    #expect(handled == [.ignored, .handled, .ignored])
    #expect(reports.items == ["hud"])
  }

  @Test
  func `a popover opens with the step the capsule names in sight`() async throws {
    var phases = numbered(6, 6, 3)
    phases[1].items[3].status = .running

    let screens = try await popover(phases, events: [])

    #expect(rows(of: screens[0]).first?.hasPrefix("p2 ") == true)
    #expect(rows(of: screens[0]).last == "p2.3")
  }

  @Test(arguments: [numbered(6, 1, 9), untitled(14)])
  func `the arrows read every step of a popover, down and back up`(
    phases: [ChecklistControlPhase]
  ) async throws {
    let steps = Set(
      phases.flatMap {
        $0.items.map { "\($0.text.drawnText(in: .unicode, wording: Wording()))" }
      })

    let screens = try await popover(
      phases,
      events: Array(repeating: listKey(.down), count: 24)
        + Array(repeating: listKey(.up), count: 24))
    let down = screens[..<25]
    let back = screens[24...]

    #expect(steps.isSubset(of: Set(down.flatMap(rows(of:)))))
    #expect(steps.isSubset(of: Set(back.flatMap(rows(of:)))))
    #expect(rows(of: screens[screens.count - 1]) == rows(of: screens[0]))
  }

  @Test
  func `the page keys move a popover by the rows in sight`() async throws {
    let screens = try await popover(
      untitled(14), events: [listKey(.pageDown), listKey(.pageDown), listKey(.pageUp)])

    #expect(screens.map { rows(of: $0).first } == ["s.0", "s.5", "s.9", "s.4"])
  }

  @Test(arguments: [numbered(6, 6), untitled(14)])
  func `the wheel reads a popover to its last step and never scrolls the page`(
    phases: [ChecklistControlPhase]
  ) async throws {
    let screens = try await popover(
      phases, events: Array(repeating: mouse(.scroll(.down), row: 3), count: 8))
    let last = screens[screens.count - 1]

    #expect(
      rows(of: last).last
        == phases.last?.items.last?.text.drawnText(in: .unicode, wording: Wording()))
    #expect(screens.allSatisfy { $0[7] == screens[0][7] })
  }

  @Test
  func `a press folds the phase under it, in a popover scrolled or not`() async throws {
    let short = try await popover(numbered(1, 1), rows: 12, events: [])
    let row = try #require(short[0].firstIndex { $0.contains("▾ p2") })
    let pressed = try await popover(numbered(1, 1), rows: 12, events: click(row: row))
    let scrolled = try await popover(
      numbered(4, 2, 4), events: [mouse(.scroll(.down), row: 3)] + click(row: 3))

    #expect(pressed.last?.contains { $0.contains("▸ p2") } == true)
    #expect(pressed.last?.contains { $0.contains("▾ p1") } == true)
    #expect(scrolled[1][3].contains("▾ p2"))
    #expect(scrolled.last?[3].contains("▸ p2") == true)
  }

  @Test
  func `a phase in sight stays where it is, and two presses on it fold and unfold it`()
    async throws
  {
    let phases = numbered(4, 2, 2, 2, 2)
    let moves = [listKey(.down), listKey(.down)]

    let screens = try await popover(phases, events: moves + [listKey(.up)])
    let row = try #require(screens[2].firstIndex { $0.contains("▾ p2") })
    let pressed = try await popover(
      phases, events: moves + click(row: row) + click(row: row))

    // The move back to a phase in sight scrolls nothing.
    #expect(rows(of: screens[3]) == rows(of: screens[2]))
    #expect(pressed[4][row].contains("▸ p2"))
    #expect(pressed[6][row].contains("▾ p2"))
  }

  @Test
  func `a key on a phase the wheel took out of sight brings it back`() async throws {
    let screens = try await popover(
      numbered(2, 9),
      events: Array(repeating: mouse(.scroll(.down), row: 3), count: 4) + [listKey(.left)]
    )

    #expect(!screens[4].contains { $0.contains("▾ p1") })
    #expect(screens.last?.contains { $0.contains("▸ p1") } == true)
  }

  @Test
  func `the right button closes a popover from beside it, not from inside`() async throws
  {
    let phases = numbered(1, 1)
    let short = try await popover(phases, rows: 12, events: [])
    let row = try #require(short[0].firstIndex { $0.contains("▾ p2") })

    let inside = try await popover(
      phases, rows: 12, events: [mouse(.press(.right), row: row)])
    let beside = try await popover(
      phases, rows: 12, events: [mouse(.press(.right), row: 0)])

    #expect(inside.last?[row].contains("▾ p2") == true)
    #expect(beside.last?.contains { $0.contains("╭") } == false)
  }

  @Test
  func `Tab in an open popover closes it and gives the next view the focus`() async throws
  {
    var registry = ApplicationRegistry()
    registry.register("view", viewports: [.desktop]) {
      ListViewApp {
        VStack(alignment: .leading, spacing: 0) {
          ChecklistControl(mode: .hud, phases: numbered(2))
          ChecklistControl(phases: numbered(2))
        }
      }
    }
    let shots = Shots()
    try await registry.withHeadlessHost(
      "view", at: .custom(TerminalSize(columns: 40, rows: 12)), terminal: listProbe
    ) { host in
      for key in [KeyCode.enter, .tab, .enter] {
        try await host.send(listKey(key), queued: [])
        shots.screens.append(lines(of: host.screen))
      }
    }
    func isOpen(_ screen: [String]) -> Bool {
      screen.contains { $0.contains("esc close") }
    }

    #expect(isOpen(shots.screens[0]))
    #expect(!isOpen(shots.screens[1]))
    // Enter goes to the full list, whose phase it folds or unfolds, and not to the capsule.
    #expect(!isOpen(shots.screens[2]))
    #expect(shots.screens[2] != shots.screens[1])
  }

  @Test
  func `a press beside an open popover closes it and reaches nothing`() async throws {
    let phases = numbered(2, 2)
    var registry = ApplicationRegistry()
    registry.register("view", viewports: [.desktop]) {
      ListViewApp {
        VStack(alignment: .leading, spacing: 0) {
          ChecklistControl(phases: phases)
          ForEach(Array(0..<6), id: \.self) { _ in Text(" ") }
          ChecklistControl(mode: .hud, phases: phases)
        }
      }
    }
    let shots = Shots()
    try await registry.withHeadlessHost(
      "view", at: .custom(TerminalSize(columns: 60, rows: 14)), terminal: listProbe
    ) { host in
      // The capsule is at the right end of its row, the full list's titles at the left.
      for event in click(row: 12, column: 55) + click(row: 0, column: 2) {
        try await host.send(event, queued: [])
        shots.screens.append(lines(of: host.screen))
      }
    }

    #expect(shots.screens[1].contains { $0.contains("╭") })
    #expect(!shots.screens[3].contains { $0.contains("╭") })
    #expect(shots.screens[3][0].hasPrefix("▾ p1"))
  }

  @Test(arguments: [listProbe, listNoColour])
  func `the capsule with the focus is one chip, plain without colour too, open or closed`(
    profile: TerminalProfile
  ) async throws {
    for keys in [[], [listKey(.enter)]] {
      let screen = try await listScreen(
        of: {
          ListViewApp {
            VStack(alignment: .leading, spacing: 0) {
              ForEach(Array(0..<6), id: \.self) { row in Text("page \(row)") }
              ChecklistControl(mode: .hud, phases: [phase("a", .pending)])
              ChecklistControl(mode: .hud, phases: [phase("b", .pending)])
            }
          }
        }, columns: 20, rows: 8, profile: profile, keys: keys)
      let capsules = screen.rows.suffix(2).map { row in
        Array(row.map(\.cell).drop { $0.character == " " })
      }
      // The caps tell it apart where nothing else does.
      #expect(capsules[0].first?.character == "▐")
      #expect(capsules[0] != capsules[1])
      let inside = capsules[0].dropFirst().dropLast()
      let looks = inside.map { ScreenGrid.style(of: $0, palette: screen.palette) }
      #expect(Set(looks).count == 1)
      if profile == listNoColour {
        let isReversed = inside.allSatisfy(\.reverse)
        #expect(isReversed)
        #expect(capsules[1].first?.character == "[")
      }
    }
  }

  @Test(
    arguments: [ChecklistMode.full, .reminder], [listProbe, listNoColour])
  func `the row with the focus is filled from end to end, and only that row`(
    mode: ChecklistMode, profile: TerminalProfile
  ) async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          ChecklistControl(
            mode: mode, phases: [phase("a", .pending), phase("b", .pending)])
        }
      }, columns: 30, rows: 4, profile: profile)
    let filled = screen.rows.map { row in
      row.filter { $0.cell.background != .default || $0.cell.reverse }.count
    }
    #expect(filled == [30, 0, 0, 0])
  }

  @Test
  func `a popover says which key closes it, where its border has the room`()
    async throws
  {
    let phases = [phase("a", .pending)]
    let wide = try await popover(phases, columns: 30, events: [])
    #expect(wide[0].contains { $0.hasSuffix("─ esc close ─╯") })
    let narrow = try await popover(phases, columns: 14, events: [])
    #expect(narrow[0].contains("╰────────────╯"))
  }

  @Test
  func `in a popover h j k l do what the arrows do`() async throws {
    let phases = numbered(6, 1, 9)
    func events(_ codes: [KeyCode]) -> [InputEvent] {
      codes.map { listKey($0) }
    }
    let arrows =
      Array(repeating: KeyCode.down, count: 12) + Array(repeating: .up, count: 5)
      + [.left, .right]
    let letters =
      Array(repeating: Character("j"), count: 12) + Array(repeating: "k", count: 5)
      + ["h", "l"]
    let byArrow = try await popover(phases, events: events(arrows))
    let byLetter = try await popover(phases, events: letters.map { listKey($0) })
    #expect(byLetter == byArrow)
    #expect(byArrow.last != byArrow.first)
  }

  @Test
  func `a field with the focus keeps its letters while a popover at its caret is open`()
    async throws
  {
    let draft = Draft()
    let screen = try await listScreen(
      of: {
        ListViewApp {
          VStack(alignment: .leading, spacing: 0) {
            Overlay {
              ChecklistControl(mode: .hud, phases: [phase("a", .pending)])
            }
            .anchored(at: .caret("draft"))
            Input(text: Binding(get: { draft.text }, set: { draft.text = $0 }))
              .overlayAnchor("draft")
            Spacer()
          }
        }
      }, columns: 30, rows: 12, keys: [listKey(.enter)] + "hjkl".map { listKey($0) })
    #expect(lines(of: screen).contains { $0.contains("esc close") })
    #expect(draft.text == "hjkl")
  }
}
