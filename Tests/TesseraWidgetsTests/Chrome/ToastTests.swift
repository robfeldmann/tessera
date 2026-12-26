import InlineSnapshotTesting
@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The toast page's settings form, its buttons in the dock, with `toast` in it.
@MainActor
private func settings(
  columns: Int, marker: String = "▾", _ toast: some View
) -> some View {
  func marked(_ text: String) -> TesseraCore.Text {
    let room = columns - text.count - 2
    return TesseraCore.Text(text + String(repeating: " ", count: max(room, 0)) + marker)
  }
  return VStack(alignment: .leading, spacing: 0) {
    TesseraCore.Text("Settings  vale-api")
    TesseraCore.Text("")
    TesseraCore.Text("        Name   vale-api")
    TesseraCore.Text("")
    marked("      Region   eu-west-1")
    TesseraCore.Text("")
    TesseraCore.Text("       Owner   platform")
    TesseraCore.Text("")
    TesseraCore.Text("     Timeout   30 s")
    TesseraCore.Text("")
    marked("      Notify   #deploys")
    TesseraCore.Text("")
    marked("   Log level   info")
    toast
    Spacer()
    HStack(spacing: 3) {
      Button("Save", role: .primary) {}.keyboardShortcut("ctrl", "s")
      Button("Discard") {}.buttonStyle(.plain)
    }
    .dock()
  }
}

/// A form of the page's last rows, with its buttons in the page and no dock.
@MainActor
private func undocked(columns: Int, _ toast: some View) -> some View {
  VStack(alignment: .leading, spacing: 0) {
    TesseraCore.Text("Settings  vale-api")
    TesseraCore.Text("")
    TesseraCore.Text("        Name   vale-api")
    TesseraCore.Text("")
    TesseraCore.Text("      Region   eu-west-1")
    TesseraCore.Text("")
    TesseraCore.Text("       Owner   platform")
    TesseraCore.Text("")
    TesseraCore.Text("     Timeout   30 s")
    TesseraCore.Text("")
    HStack(spacing: 3) {
      Button("Save", role: .primary) {}.keyboardShortcut("ctrl", "s")
      Button("Discard") {}.buttonStyle(.plain)
    }
    toast
  }
}

@MainActor
private var errorToast: Toast {
  Toast("Sync stalled", sub: "disk full: /Users/dev/vale")
}

/// The characters of `picture`, each line's trailing spaces trimmed.
private func characters(_ picture: DrawnPicture) -> String {
  picture.rows
    .map { String($0.reversed().drop { $0 == " " }.reversed()) }
    .joined(separator: "\n")
}

@MainActor
@Suite
struct `Toast drawing` {
  @Test
  func `a success toast rings its mark and message above the dock`() async throws {
    let picture = try await drawnPicture(
      settings(columns: 80, Toast("Saved")), columns: 80, rows: 15)

    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1                                                      ▾

             Owner   platform

           Timeout   30 s

            Notify   #deploys                                                       ▾
                                        ╭─────────╮
         Log level   info               │ ✔ Saved │                                 ▾
                                        ╰─────────╯
      ▐Save  ⌃ s▌   Discard
      ── style ──











      ..................................AAAAAAAAAAA
      ..................................A.A.BBBBB.A
      ..................................AAAAAAAAAAA
      CDDDDEEEEEC...BBBBBBB
      ── legend ──
      .  default
      A  fg=success
      B  fg=primary
      C  fg=accent
      D  fg=contrast bg=accent bold
      E  fg=contrast bg=accent

      """
    }
  }

  @Test
  func `the toast is centred in a narrow window`() async throws {
    let narrow = try await drawnPicture(
      settings(columns: 40, Toast("Saved")), columns: 40, rows: 15)
    let narrower = try await drawnPicture(
      settings(columns: 34, Toast("Saved")), columns: 34, rows: 15)

    assertInlineSnapshot(of: characters(narrow), as: .lines) {
      """
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1              ▾

             Owner   platform

           Timeout   30 s

            Notify   #deploys               ▾
                    ╭─────────╮
         Log level  │ ✔ Saved │             ▾
                    ╰─────────╯
      ▐Save  ⌃ s▌   Discard
      """
    }
    // At 34 columns the ring lies over the end of the label `Log level`.
    #expect(narrower.rows[11].prefix(22) == "           ╭─────────╮")
    #expect(narrower.rows[12].dropFirst(11).hasPrefix("│ ✔ Saved │"))
    #expect(narrower.rows[13].prefix(22) == "           ╰─────────╯")
  }

  @Test
  func `an error toast draws its detail after the message`() async throws {
    let picture = try await drawnPicture(
      settings(columns: 80, errorToast.tone(.error)), columns: 80, rows: 15)

    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1                                                      ▾

             Owner   platform

           Timeout   30 s

            Notify   #deploys                                                       ▾
                       ╭────────────────────────────────────────────╮
         Log level   in│ ✘ Sync stalled  disk full: /Users/dev/vale │               ▾
                       ╰────────────────────────────────────────────╯
      ▐Save  ⌃ s▌   Discard
      ── style ──











      .................AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .................A.A.BBBBBBBBBBBB..CCCCCCCCCCCCCCCCCCCCCCCCCC.A
      .................AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      DEEEEFFFFFD...BBBBBBB
      ── legend ──
      .  default
      A  fg=error
      B  fg=primary
      C  fg=secondary
      D  fg=accent
      E  fg=contrast bg=accent bold
      F  fg=contrast bg=accent

      """
    }
  }

  @Test
  func `a detail that does not fit beside the message goes under it`() async throws {
    let picture = try await drawnPicture(
      settings(columns: 40, errorToast.tone(.error)), columns: 40, rows: 15)

    assertInlineSnapshot(of: characters(picture), as: .lines) {
      """
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1              ▾

             Owner   platform

           Timeout   30 s

          ╭──────────────────────────────╮  ▾
          │ ✘ Sync stalled               │
         L│   disk full: /Users/dev/vale │  ▾
          ╰──────────────────────────────╯
      ▐Save  ⌃ s▌   Discard
      """
    }
  }

  @Test
  func `a detail too long for its own row is cut`() async throws {
    let toast = Toast("Sync stalled", sub: "disk full: /Users/dev/vale/api")
    let picture = try await drawnPicture(
      settings(columns: 34, toast.tone(.error)), columns: 34, rows: 15)

    assertInlineSnapshot(of: characters(picture), as: .lines) {
      """
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1        ▾

             Owner   platform

           Timeout   30 s

      ╭────────────────────────────────╮
      │ ✘ Sync stalled                 │
      │   disk full: /Users/dev/vale/… │
      ╰────────────────────────────────╯
      ▐Save  ⌃ s▌   Discard
      """
    }
  }

  @Test(
    arguments: [
      (Tone.info, "ℹ Build passed", "info"),
      (.accent, "ℹ Build passed", "accent"),
      (.warning, "⚠ Build passed", "warning"),
      (.error, "✘ Build passed", "error"),
      (.success, "✔ Build passed", "success"),
    ])
  func `the tone gives the mark and the colour of the ring`(
    tone: Tone, row: String, role: String
  ) async throws {
    let picture = try await drawnPicture(
      Toast("Build passed").tone(tone), columns: 20, rows: 4)

    #expect(picture.rows[2].contains(row))
    let styles = picture.styles.split(separator: "\n", omittingEmptySubsequences: false)
    #expect(styles.contains { $0.hasSuffix("fg=\(role)") })
  }

  @Test
  func `a bold page does not make the notice bold`() async throws {
    let plain = try await drawnPicture(Toast("Saved"), columns: 20, rows: 4)
    let bold = try await drawnPicture(
      VStack { Toast("Saved") }.bold(), columns: 20, rows: 4)

    #expect(bold.styles == plain.styles)
  }

  @Test
  func `a toast with an action draws a button with the shortcut hint`() async throws {
    let toast = Toast("Region changed").onAction("undo") {}.shortcutHint("ctrl", "z")
    let wide = try await drawnPicture(
      settings(columns: 80, toast), columns: 80, rows: 15)
    let narrow = try await drawnPicture(
      settings(columns: 40, toast), columns: 40, rows: 15)

    assertInlineSnapshot(of: wide.styles, as: .lines) {
      """
      ── chars ──
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1                                                      ▾

             Owner   platform

           Timeout   30 s

            Notify   #deploys                                                       ▾
                             ╭───────────────────────────────╮
         Log level   info    │ ✔ Region changed  ▐Undo  ⌃ z▌ │                      ▾
                             ╰───────────────────────────────╯
      ▐Save  ⌃ s▌   Discard
      ── style ──











      .......................AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .......................A.A.BBBBBBBBBBBBBB..CDDDDEEEEEC.A
      .......................AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      FGGGGHHHHHF...BBBBBBB
      ── legend ──
      .  default
      A  fg=success
      B  fg=primary
      C  fg=surface
      D  fg=primary bg=surface
      E  fg=secondary bg=surface
      F  fg=accent
      G  fg=contrast bg=accent bold
      H  fg=contrast bg=accent

      """
    }
    assertInlineSnapshot(of: characters(narrow), as: .lines) {
      """
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1              ▾

             Owner   platform

           Timeout   30 s

            Notify   #deploys               ▾
         ╭───────────────────────────────╮
         │ ✔ Region changed  ▐Undo  ⌃ z▌ │  ▾
         ╰───────────────────────────────╯
      ▐Save  ⌃ s▌   Discard
      """
    }
  }

  @Test
  func `a toast lies over buttons that are not in a dock`() async throws {
    let wide = try await drawnPicture(
      undocked(columns: 80, Toast("Settings saved")), columns: 80, rows: 11)
    let narrow = try await drawnPicture(
      undocked(columns: 40, Toast("Settings saved")), columns: 40, rows: 11)

    assertInlineSnapshot(of: characters(wide), as: .lines) {
      """
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1

             Owner   platform

           Timeout   30 s           ╭──────────────────╮
                                    │ ✔ Settings saved │
      ▐Save  ⌃ s▌   Discard         ╰──────────────────╯
      """
    }
    assertInlineSnapshot(of: characters(narrow), as: .lines) {
      """
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1

             Owner   platform

           Timeo╭──────────────────╮
                │ ✔ Settings saved │
      ▐Save  ⌃ s╰──────────────────╯
      """
    }
  }

  @Test
  func `ASCII spells the mark, the ring and the key in ASCII`() async throws {
    let wide = try await drawnPicture(
      settings(columns: 80, marker: "v", errorToast.tone(.error)),
      columns: 80, rows: 15, profile: .ascii)
    let narrow = try await drawnPicture(
      settings(columns: 40, marker: "v", errorToast.tone(.error)),
      columns: 40, rows: 15, profile: .ascii)

    assertInlineSnapshot(of: characters(wide), as: .lines) {
      """
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1                                                      v

             Owner   platform

           Timeout   30 s

            Notify   #deploys                                                       v
                     +-----------------------------------------------+
         Log level   | [!!] Sync stalled  disk full: /Users/dev/vale |              v
                     +-----------------------------------------------+
      [Save  ctrl-s]   Discard
      """
    }
    assertInlineSnapshot(of: characters(narrow), as: .lines) {
      """
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1              v

             Owner   platform

           Timeout   30 s

        +---------------------------------+ v
        | [!!] Sync stalled               |
        |      disk full: /Users/dev/vale | v
        +---------------------------------+
      [Save  ctrl-s]   Discard
      """
    }
  }

  @Test
  func `without colour the ring and the mark remain`() async throws {
    let picture = try await drawnPicture(
      settings(columns: 80, errorToast.tone(.error)), columns: 80, rows: 15,
      profile: .noColor)

    assertInlineSnapshot(of: picture.styles, as: .lines) {
      """
      ── chars ──
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1                                                      ▾

             Owner   platform

           Timeout   30 s

            Notify   #deploys                                                       ▾
                       ╭────────────────────────────────────────────╮
         Log level   in│ ✘ Sync stalled  disk full: /Users/dev/vale │               ▾
                       ╰────────────────────────────────────────────╯
      ▐Save  ⌃ s▌   Discard
      ── style ──











      .................AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .................A.................AAAAAAAAAAAAAAAAAAAAAAAAAA.A
      .................AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA
      .BBBBBBBBB
      ── legend ──
      .  default
      A  dim
      B  bold reverse

      """
    }
  }

  @Test
  func `a message wraps to three rows at most, and the detail goes under it`() {
    let toast = Toast(
      "The deploy of the vale-api service to the whole fleet failed because the build"
        + " cache was lost and zero files could be restored from the last snapshot",
      sub: "exit 1")

    assertInlineSnapshot(of: drawnText(toast, columns: 40, rows: 8), as: .lines) {
      """


      ╭──────────────────────────────────────╮
      │ ✔ The deploy of the vale-api service │
      │   to the whole fleet failed because  │
      │   the build cache was lost and zero… │
      │   exit 1                             │
      ╰──────────────────────────────────────╯
      """
    }
  }

  @Test
  func `the notice is at most 70 columns wide`() throws {
    let graph = ViewGraph(
      root: { Toast(String(repeating: "x", count: 200)) },
      size: TerminalSize(columns: 100, rows: 12))
    graph.layoutIfNeeded()

    #expect(try #require(graph.openLayers.first?.frame).size.columns == 70)
  }

  @Test
  func `with no rows for a ring the notice is its content alone`() {
    #expect(drawnText(Toast("Saved"), columns: 20, rows: 2) == "\n      ✔ Saved")
  }

  @Test
  func `only the first line of a detail is drawn`() {
    let text = drawnText(
      Toast("Failed", sub: "exit 1\nsecond line"), columns: 40, rows: 3)

    #expect(text.contains("Failed  exit 1"))
    #expect(!text.contains("second"))
  }

  @Test
  func `the notice goes to the top when the focused view is under it`() async throws {
    let picture = try await drawnPicture(
      VStack(alignment: .leading, spacing: 0) {
        TesseraCore.Text("Settings  vale-api")
        Spacer()
        Field()
        Toast("Saved")
      }, columns: 40, rows: 8)

    assertInlineSnapshot(of: characters(picture), as: .lines) {
      """
      Settings  vale-api
                    ╭─────────╮
                    │ ✔ Saved │
                    ╰─────────╯



      field: a row as wide as the window is
      """
    }
  }

  @Test
  func `an empty detail draws nothing`() {
    #expect(
      drawnText(Toast("Saved", sub: ""), columns: 40, rows: 5)
        == drawnText(Toast("Saved"), columns: 40, rows: 5))
  }

  @Test(arguments: [(rows: 4, dock: true), (rows: 3, dock: true), (rows: 3, dock: false)])
  func `in a short window the notice stands without its ring directly above the dock`(
    rows: Int, dock: Bool
  ) {
    let lines = drawnText(
      VStack(alignment: .leading, spacing: 0) {
        Spacer()
        if dock {
          TesseraCore.Text("dock").dock()
        }
        Toast("Saved")
      }, columns: 20, rows: rows
    )
    .split(separator: "\n", omittingEmptySubsequences: false)

    // The row above the dock, or the window's last.
    #expect(lines[rows - (dock ? 2 : 1)].contains("✔ Saved"))
    #expect(!lines.contains { $0.contains("╭") })
  }

  @Test
  func `a button that leaves the message too little goes under it`() async throws {
    let toast = Toast("Region changed")
      .onAction("undo", label: "Restore previous region") {}.shortcutHint("ctrl", "z")
    let picture = try await drawnPicture(
      settings(columns: 40, toast), columns: 40, rows: 15)

    assertInlineSnapshot(of: characters(picture), as: .lines) {
      """
      Settings  vale-api

              Name   vale-api

            Region   eu-west-1              ▾

             Owner   platform

           Timeout   30 s

         ╭────────────────────────────────╮ ▾
         │ ✔ Region changed               │
         │ ▐Restore previous region  ⌃ z▌ │ ▾
         ╰────────────────────────────────╯
      ▐Save  ⌃ s▌   Discard
      """
    }
  }

  @Test(arguments: [(rows: 9, free: 8), (rows: 5, free: 4)])
  func `a button beside a message that wraps stays beside it, inside the ring`(
    rows: Int, free: Int
  ) {
    let toast = Toast("Region changed to us-east-1").onAction("undo") {}

    let lines = drawnText(toast, columns: 30, rows: rows)
      .split(separator: "\n", omittingEmptySubsequences: false)

    // The notice ends on the window's last row, and takes four of the free ones.
    #expect(lines.count == rows)
    #expect(lines.suffix(4).first?.contains("╭") == true)
    #expect(lines.dropLast(2).last?.contains("▐Undo▌ │") == true)
    #expect(lines.last?.contains("╯") == true)
  }

  @Test
  func `a button wider than the whole notice is cut`() {
    let toast = Toast("Saved").onAction("undo", label: "Restore previous region") {}

    assertInlineSnapshot(
      of: drawnText(toast, columns: 24, rows: 6), as: .lines
    ) {
      """


      ╭──────────────────────╮
      │ ✔ Saved              │
      │ ▐Restore previous …▌ │
      ╰──────────────────────╯
      """
    }
  }

  @Test
  func `a toast in each of two views of which one is drawn shows`() {
    let text = drawnText(
      ViewThatFits {
        VStack(alignment: .leading, spacing: 0) {
          TesseraCore.Text("wide")
          Toast("Saved")
        }
        VStack(alignment: .leading, spacing: 0) {
          TesseraCore.Text("n")
          Toast("Saved")
        }
      }, columns: 40, rows: 8)

    #expect(text.contains("Saved"))
  }

  @Test
  func `the node takes no cells of the page`() {
    let text = drawnText(
      VStack(alignment: .leading, spacing: 0) {
        Toast("Saved")
        TesseraCore.Text("first")
      }, columns: 20, rows: 6)

    #expect(text.hasPrefix("first\n"))
  }
}

/// A row that takes focus.
private struct Field: InteractiveKind {
  static var role: String { "field-row" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] {
    []
  }

  var takesFocus: Bool { true }

  var body: some View {
    TesseraCore.Text("field: a row as wide as the window is")
  }
}

/// A page with a field and a button at the top and along the bottom, where a toast lies.
private final class NotingApp: Application {
  var message = "Saved"
  var detail: String?
  var tone: Tone?
  var label = "Undo"
  var newer: String?
  var ttl: Int?
  var shows = true
  var hasAction = false
  var pressed = 0
  var undone = 0
  var quits = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Field()
      Spacer()
      Field()
      Button("A button along the bottom row") { [self] in pressed += 1 }
      if shows {
        if hasAction {
          Toast(message, sub: detail).ttl(ttl).onAction("undo", label: label) { [self] in
            undone += 1
          }
          .tone(tone)
        } else {
          Toast(message, sub: detail).ttl(ttl).tone(tone)
        }
      }
      if let newer {
        Toast(newer).tone(.error)
      }
    }
    .keyBinding("q", label: "quit") { [self] in quits += 1 }
  }

  func apply(_ event: InputEvent) {}
}

/// A page whose toast the layout hides while `title` is wider than the window.
private final class HiddenToastApp: Application {
  var title = String(repeating: "w", count: 50)
  var message = "Saved"

  var body: some View {
    ViewThatFits {
      VStack(alignment: .leading, spacing: 0) {
        TesseraCore.Text(title)
        Toast(message)
      }
      TesseraCore.Text("narrow")
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A page with an error toast and, once `saved`, a success toast that only a window wider
/// than 50 columns has in sight.
private final class WideToastApp: Application {
  var saved = false

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Toast("Sync stalled").tone(.error)
      if saved {
        ViewThatFits {
          VStack(alignment: .leading, spacing: 0) {
            TesseraCore.Text(String(repeating: "w", count: 50))
            Toast("Saved")
          }
          TesseraCore.Text("narrow")
        }
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

private let windowSize = TerminalSize(columns: 40, rows: 10)

@MainActor
private func makeGraph(for app: NotingApp) -> ViewGraph {
  let graph = ViewGraph(root: { app.body }, size: windowSize)
  graph.layoutIfNeeded()
  return graph
}

@MainActor
private func send(_ events: InputEvent..., to app: NotingApp, graph: ViewGraph) {
  for event in events {
    Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    graph.layoutIfNeeded()
  }
}

private func press(_ code: KeyCode) -> InputEvent {
  .key(Key(code: code, modifiers: []))
}

/// A press and a release of the left button on one cell.
@MainActor
private func click(column: Int, row: Int, in app: NotingApp, graph: ViewGraph) {
  let position = TerminalPosition(column: column, row: row)
  send(
    .mouse(MouseEvent(kind: .press(.left), position: position)),
    .mouse(MouseEvent(kind: .release(.left), position: position)),
    to: app, graph: graph)
}

/// The row each open notice starts on.
@MainActor
private func noticeRows(_ graph: ViewGraph) -> [Int] {
  graph.openLayers.compactMap(\.frame?.origin.row)
}

@MainActor
@Suite
struct `Toast behaviour` {
  @Test
  func `a press on the notice takes it down and does not reach the page`() {
    let app = NotingApp()
    let graph = makeGraph(for: app)

    click(column: 20, row: 9, in: app, graph: graph)
    let afterFirst = (noticeRows(graph), app.pressed)
    click(column: 20, row: 9, in: app, graph: graph)

    #expect(afterFirst.0.isEmpty)
    #expect(afterFirst.1 == 0)
    #expect(app.pressed == 1)
  }

  @Test
  func `a press beside the notice reaches the page and leaves the notice`() {
    let app = NotingApp()
    let graph = makeGraph(for: app)

    click(column: 2, row: 9, in: app, graph: graph)

    #expect(app.pressed == 1)
    #expect(noticeRows(graph) == [7])
  }

  @Test
  func `a press on the button runs the action once and takes the notice down`() throws {
    let app = NotingApp()
    app.hasAction = true
    let graph = makeGraph(for: app)
    let button = try #require(
      graph.diagnostics.nodes.first {
        $0.viewDescription?.props["title"] == .string("Undo")
      })

    click(
      column: button.frame.origin.column + 1, row: button.frame.origin.row, in: app,
      graph: graph)

    #expect(app.undone == 1)
    #expect(app.pressed == 0)
    #expect(noticeRows(graph).isEmpty)
  }

  @Test
  func `keys go to the page while the notice shows, Escape among them`() {
    let app = NotingApp()
    let graph = makeGraph(for: app)

    send(press(.escape), press(.character("q")), to: app, graph: graph)

    #expect(app.quits == 1)
    #expect(noticeRows(graph) == [7])
  }

  @Test
  func `a notice taken down returns when what it shows changes`() {
    let app = NotingApp()
    let graph = makeGraph(for: app)
    click(column: 20, row: 8, in: app, graph: graph)

    send(press(.character("x")), to: app, graph: graph)
    let unchanged = noticeRows(graph)
    app.message = "Saved again"
    send(press(.character("x")), to: app, graph: graph)

    #expect(unchanged.isEmpty)
    #expect(noticeRows(graph) == [7])
  }

  @Test
  func `a notice taken down returns when its node is added again`() {
    let app = NotingApp()
    let graph = makeGraph(for: app)
    click(column: 20, row: 8, in: app, graph: graph)

    app.shows = false
    send(press(.character("x")), to: app, graph: graph)
    app.shows = true
    send(press(.character("x")), to: app, graph: graph)

    #expect(noticeRows(graph) == [7])
  }

  @Test
  func `a notice taken down returns when its detail, tone, label or time limit changes`()
  {
    let app = NotingApp()
    app.hasAction = true
    let graph = makeGraph(for: app)

    let changes = [
      { app.detail = "exit 1" }, { app.tone = .error }, { app.label = "Revert" },
      { app.ttl = 500 },
    ]
    for (index, change) in changes.enumerated() {
      for row in noticeRows(graph) {
        click(column: 20, row: row, in: app, graph: graph)
      }
      #expect(noticeRows(graph).isEmpty, "change \(index)")
      change()
      send(press(.character("x")), to: app, graph: graph)
      #expect(!noticeRows(graph).isEmpty, "change \(index)")
    }
  }

  @Test
  func `a toast that opens out of sight shows when it comes into sight`() {
    let app = HiddenToastApp()
    let graph = ViewGraph(root: { app.body }, size: windowSize)
    graph.layoutIfNeeded()
    #expect(noticeRows(graph).isEmpty)

    app.title = "w"
    _ = Step.run(
      app, graph: graph, event: press(.character("x")), isolation: MainActor.shared)
    graph.layoutIfNeeded()
    #expect(noticeRows(graph).count == 1)
  }

  @Test
  func `a toast that changes while it shows is as new as one that returns with it`()
    throws
  {
    let app = NotingApp()
    let graph = makeGraph(for: app)
    app.newer = "Sync stalled"
    send(press(.character("x")), to: app, graph: graph)

    // The first toast returns as the second changes: the later in reading order stays.
    app.message = "Saved again"
    app.newer = "Sync resumed"
    send(press(.character("x")), to: app, graph: graph)

    let notice = try #require(graph.openLayers.compactMap(\.frame).first)
    #expect(graph.openLayers.compactMap(\.frame).count == 1)
    #expect(notice.size.columns == "Sync resumed".count + 6)
  }

  @Test
  func `a toast that changes is placed afresh`() {
    let app = NotingApp()
    let graph = makeGraph(for: app)
    // On to the field under the notice, and back to the one at the top.
    send(press(.tab), press(.tab), to: app, graph: graph)
    let kept = noticeRows(graph)

    app.message = "Saved again"
    send(press(.character("x")), to: app, graph: graph)

    #expect(kept == [1])
    #expect(noticeRows(graph) == [7])
  }

  @Test
  func `a newer toast takes the place of the one that shows`() throws {
    let app = NotingApp()
    let graph = makeGraph(for: app)

    app.newer = "Sync stalled"
    send(press(.character("x")), to: app, graph: graph)

    let notice = try #require(graph.openLayers.first?.frame)
    #expect(graph.openLayers.count == 1)
    // The mark, a blank, the message, and two columns of ring and blank a side.
    #expect(notice.size.columns == "Sync stalled".count + 6)
  }

  @Test
  func `the notice goes to the second row when focus moves under it, and stays`() {
    let app = NotingApp()
    let graph = makeGraph(for: app)
    let atFirst = noticeRows(graph)

    send(press(.tab), to: app, graph: graph)
    let underFocus = noticeRows(graph)
    send(press(.tab), to: app, graph: graph)

    #expect(atFirst == [7])
    #expect(underFocus == [1])
    #expect(noticeRows(graph) == [1])
  }
}

/// Moves `graph`'s time on to `milliseconds` and lays out what that changes.
@MainActor
private func pass(to milliseconds: Int, _ graph: ViewGraph) {
  graph.advance(to: .milliseconds(milliseconds))
  graph.layoutIfNeeded()
}

@MainActor
@Suite
struct `Toast time` {
  @Test(
    arguments: [
      (nil, nil, 2_200), (.error, nil, 5_200), (.warning, nil, 5_200),
      (.success, 60_000, 2_200),
      (.success, 500, 500), (.error, 3_000, 3_000),
    ] as [(Tone?, Int?, Int)])
  func `a toast leaves when its tone's time or its shorter time limit is up`(
    tone: Tone?, ttl: Int?, life: Int
  ) {
    let app = NotingApp()
    app.tone = tone
    app.ttl = ttl
    let graph = makeGraph(for: app)
    #expect(graph.nextTick == .milliseconds(life))

    pass(to: life - 1, graph)
    #expect(noticeRows(graph) == [7])
    pass(to: life, graph)
    #expect(noticeRows(graph).isEmpty)
    #expect(graph.nextTick == nil)

    // Where the notice was, a press reaches the page.
    click(column: 20, row: 9, in: app, graph: graph)
    #expect(app.pressed == 1)
  }

  @Test
  func `a press takes the notice down and leaves no tick asked for`() {
    let app = NotingApp()
    let graph = makeGraph(for: app)

    click(column: 20, row: 8, in: app, graph: graph)

    #expect(noticeRows(graph).isEmpty)
    #expect(graph.nextTick == nil)
  }

  @Test
  func `a press on the button just before the toast leaves runs the action`() throws {
    let app = NotingApp()
    app.tone = .success
    app.hasAction = true
    let graph = makeGraph(for: app)
    pass(to: 2_199, graph)
    let button = try #require(
      graph.diagnostics.nodes.first {
        $0.viewDescription?.props["title"] == .string("Undo")
      })

    click(
      column: button.frame.origin.column + 1, row: button.frame.origin.row, in: app,
      graph: graph)

    #expect(app.undone == 1)
    #expect(noticeRows(graph).isEmpty)
    #expect(graph.nextTick == nil)
  }

  @Test
  func `a newer toast takes the older one's place and starts its own time`() {
    let app = NotingApp()
    app.tone = .success
    let graph = makeGraph(for: app)
    pass(to: 1_000, graph)

    app.newer = "Sync stalled"
    send(press(.character("x")), to: app, graph: graph)
    #expect(noticeRows(graph) == [7])
    #expect(graph.nextTick == .milliseconds(6_200))

    // The older one's time passes without a change, and it does not return.
    pass(to: 2_200, graph)
    #expect(noticeRows(graph) == [7])
    pass(to: 6_199, graph)
    #expect(noticeRows(graph) == [7])
    pass(to: 6_200, graph)
    #expect(noticeRows(graph).isEmpty)
    #expect(graph.nextTick == nil)
  }

  @Test
  func `a toast that left is shown again for its whole time`() {
    let app = NotingApp()
    app.tone = .success
    let graph = makeGraph(for: app)
    pass(to: 3_000, graph)
    send(press(.character("x")), to: app, graph: graph)
    #expect(noticeRows(graph).isEmpty)

    app.message = "Saved again"
    send(press(.character("x")), to: app, graph: graph)
    #expect(noticeRows(graph) == [7])
    #expect(graph.nextTick == .milliseconds(5_200))

    pass(to: 5_200, graph)
    app.shows = false
    send(press(.character("x")), to: app, graph: graph)
    app.shows = true
    send(press(.character("x")), to: app, graph: graph)
    #expect(noticeRows(graph) == [7])
    #expect(graph.nextTick == .milliseconds(7_400))
  }

  @Test
  func `a toast's time starts when it is first in sight`() {
    let app = HiddenToastApp()
    let graph = ViewGraph(root: { app.body }, size: windowSize)
    graph.layoutIfNeeded()
    #expect(graph.nextTick == nil)

    pass(to: 6_000, graph)
    app.title = "w"
    _ = Step.run(
      app, graph: graph, event: press(.character("x")), isolation: MainActor.shared)
    graph.layoutIfNeeded()
    #expect(noticeRows(graph).count == 1)
    #expect(graph.nextTick == .milliseconds(8_200))

    pass(to: 8_199, graph)
    #expect(noticeRows(graph).count == 1)
    pass(to: 8_200, graph)
    #expect(noticeRows(graph).isEmpty)
    #expect(graph.nextTick == nil)
  }

  @Test(arguments: [(back: 1_000, shows: true), (back: 3_000, shows: false)])
  func `a time that has started runs on while the toast is out of sight`(
    back: Int, shows: Bool
  ) {
    let app = HiddenToastApp()
    app.title = "w"
    let graph = ViewGraph(root: { app.body }, size: windowSize)
    graph.layoutIfNeeded()

    app.title = String(repeating: "w", count: 50)
    _ = Step.run(
      app, graph: graph, event: press(.character("x")), isolation: MainActor.shared)
    graph.layoutIfNeeded()
    pass(to: back, graph)
    app.title = "w"
    _ = Step.run(
      app, graph: graph, event: press(.character("x")), isolation: MainActor.shared)
    graph.layoutIfNeeded()

    #expect(noticeRows(graph).count == (shows ? 1 : 0))
    #expect(graph.nextTick == (shows ? .milliseconds(2_200) : nil))
  }

  @Test
  func `a toast that changes out of sight has its whole time once in sight`() {
    let app = HiddenToastApp()
    app.title = "w"
    let graph = ViewGraph(root: { app.body }, size: windowSize)
    graph.layoutIfNeeded()

    app.title = String(repeating: "w", count: 50)
    app.message = "Saved again"
    _ = Step.run(
      app, graph: graph, event: press(.character("x")), isolation: MainActor.shared)
    graph.layoutIfNeeded()
    pass(to: 6_000, graph)
    app.title = "w"
    _ = Step.run(
      app, graph: graph, event: press(.character("x")), isolation: MainActor.shared)
    graph.layoutIfNeeded()

    #expect(noticeRows(graph).count == 1)
    #expect(graph.nextTick == .milliseconds(8_200))
  }

  @Test
  func `a newer toast a resize brings into sight takes the place with its own time`()
    throws
  {
    let app = WideToastApp()
    let graph = ViewGraph(root: { app.body }, size: windowSize)
    graph.layoutIfNeeded()
    pass(to: 100, graph)
    app.saved = true
    _ = Step.run(
      app, graph: graph, event: press(.character("x")), isolation: MainActor.shared)
    graph.layoutIfNeeded()
    #expect(graph.nextTick == .milliseconds(5_200))

    pass(to: 3_100, graph)
    graph.resize(to: TerminalSize(columns: 60, rows: 10))
    graph.layoutIfNeeded()

    let notices = graph.openLayers.compactMap(\.frame)
    #expect(notices.map(\.size.columns) == ["Saved".count + 6])
    #expect(graph.nextTick == .milliseconds(5_300))
  }

  @Test
  func `a toast with no time never shows`() {
    let app = NotingApp()
    app.ttl = 0
    let graph = makeGraph(for: app)

    #expect(noticeRows(graph).isEmpty)
    #expect(graph.nextTick == nil)
  }

  @Test
  func `a described surface is asked for no tick`() {
    let app = NotingApp()
    let graph = makeGraph(for: app)
    var environment = EnvironmentValues()
    environment.surfaceKind = .described
    graph.setEnvironment(environment)
    graph.update()

    #expect(graph.nextTick == nil)
  }
}
