import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A form the program locks and unlocks with `l`.
@MainActor
private final class LockedForm: @MainActor Application {
  var isLocked = true
  var asked: [String] = []

  var body: some View {
    Col {
      Field("Sync") {
        Switch(isOn: false).onChange { self.asked.append("switch:\($0)") }
      }
      // What a view inside says cannot unlock what a view around it locked.
      Button("Save") { self.asked.append("save") }.disabledContent(false)
    }
    .disabledContent(isLocked)
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("l") {
      isLocked.toggle()
    }
  }

  func send(_ event: InputEvent, _ graph: ViewGraph) {
    _ = Step.run(self, graph: graph, event: event, isolation: MainActor.shared)
    graph.layoutIfNeeded()
  }

  /// A click on each of the label, the switch and the button.
  func clickAll(_ graph: ViewGraph) {
    for position in [(0, 0), (0, 1), (2, 2)] {
      for kind in [MouseEventKind.press(.left), .release(.left)] {
        let at = TerminalPosition(column: position.0, row: position.1)
        send(.mouse(MouseEvent(kind: kind, position: at)), graph)
      }
    }
  }
}

/// A slider the program locks with `l`.
@MainActor
private final class LockedSlider: @MainActor Application {
  var isLocked = false

  var body: some View {
    Slider(value: 4, in: 0...10).disabledContent(isLocked)
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("l") {
      isLocked.toggle()
    }
  }
}

@MainActor
private func screen<Root: View>(
  rows: Int = 4, of root: @escaping @MainActor () -> Root
) async throws -> ScreenGrid {
  try await listScreen(of: { ListViewApp(root) }, columns: 40, rows: rows)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Disabled content` {
  @Test
  func `a locked form takes no press, key or focus until it is unlocked`() {
    let app = LockedForm()
    let graph = ViewGraph(
      root: { app.body }, size: TerminalSize(columns: 40, rows: 4))
    graph.layoutIfNeeded()
    let press: [InputEvent] = [listKey(.tab), listKey(" "), listKey(.enter)]

    app.clickAll(graph)
    for key in press {
      app.send(key, graph)
    }
    #expect(app.asked.isEmpty)

    app.send(listKey("l"), graph)
    app.clickAll(graph)
    #expect(app.asked == ["switch:true", "switch:true", "save"])

    app.send(listKey("l"), graph)
    app.clickAll(graph)
    for key in press {
      app.send(key, graph)
    }
    #expect(app.asked.count == 3)
  }

  @Test
  func `a control in disabled content draws as its own disabled does`() async throws {
    let switched = try await screen {
      Switch("Wrap text", isOn: true).disabledContent()
    }
    let ownSwitch = try await screen { Switch("Wrap text", isOn: true).disabled() }
    #expect(switched.rows == ownSwitch.rows)

    let button = try await screen { Button("Save", icon: .plus).disabledContent() }
    let ownButton = try await screen { Button("Save", icon: .plus).disabled() }
    #expect(button.rows == ownButton.rows)

    let slider = try await screen { Slider("CPU", value: 4).disabledContent() }
    let ownSlider = try await screen { Slider("CPU", value: 4).disabled() }
    #expect(slider.rows == ownSlider.rows)

    // Unlocked content is as though nothing were around it.
    let enabled = try await screen { Switch("Wrap text", isOn: true) }
    let unlocked = try await screen {
      Switch("Wrap text", isOn: true).disabledContent(false)
    }
    #expect(unlocked.rows == enabled.rows)
    #expect(switched.rows != enabled.rows)
  }

  @Test
  func `the ends of a button group are dimmed with its buttons`() async throws {
    let group = try await screen(rows: 1) {
      Buttons {
        Button("One")
        Button("Two")
      }
      .disabledContent()
    }
    let alone = try await screen(rows: 1) { Button("One").disabled() }

    let end = group.rows[0][0].cell
    #expect(end.foreground == alone.rows[0][1].cell.foreground)
  }

  @Test
  func `a thumb held as the slider is disabled is drawn let go`() async throws {
    let press = MouseEvent(
      kind: .press(.left), position: TerminalPosition(column: 10, row: 0))
    let held = try await listScreen(
      of: { LockedSlider() }, columns: 40, rows: 1,
      keys: [.mouse(press), listKey("l")])
    let resting = try await screen(rows: 1) { Slider(value: 4, in: 0...10).disabled() }

    #expect(held.rows == resting.rows)
  }

  @Test
  func `a row field in disabled content keeps the rule that parts it`() async throws {
    let locked = try await screen {
      Col(spacing: .none) {
        Field("Sync", variant: .row) { Switch(isOn: true) }
        Field("Keep", variant: .row) { Switch(isOn: true) }.disabledContent()
      }
    }
    let open = try await screen {
      Col(spacing: .none) {
        Field("Sync", variant: .row) { Switch(isOn: true) }
        Field("Keep", variant: .row) { Switch(isOn: true) }
      }
    }

    #expect(locked.textRows == open.textRows)
    #expect(open.textRows[1].hasPrefix("─"))
  }
}
