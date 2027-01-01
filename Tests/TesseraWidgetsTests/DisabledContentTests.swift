import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A form the program locks and unlocks with `x`.
@MainActor
private final class LockedForm: @MainActor Application {
  var isLocked = true
  var asked: [String] = []

  var body: some View {
    VStack {
      Field("Sync") {
        Toggle(isOn: false).onChange { self.asked.append("switch:\($0)") }
      }
      // What a view inside says cannot unlock what a view around it locked.
      Button("Save") { self.asked.append("save") }.disabledAround(false)
    }
    .disabledAround(isLocked)
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("x") {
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

/// A slider the program locks with `x`.
@MainActor
private final class LockedSlider: @MainActor Application {
  var isLocked = false

  var body: some View {
    Slider(value: 4, in: 0...10).disabledAround(isLocked)
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("x") {
      isLocked.toggle()
    }
  }
}

/// A control the program locks with `x`, and what it asked for.
@MainActor
private final class Held: @MainActor Application {
  var isLocked = false
  var value = 4.0
  var asked: [String] = []
  private let control: @MainActor (Held) -> AnyView

  var body: some View {
    // The button stays live, so locking the control leaves the screen a view to press.
    VStack {
      control(self).disabledAround(isLocked)
      Button("Other")
    }
  }

  init(_ control: @escaping @MainActor (Held) -> some View) {
    self.control = { AnyView(control($0)) }
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("x") {
      isLocked.toggle()
    }
  }

  func send(_ event: InputEvent, _ graph: ViewGraph) {
    _ = Step.run(self, graph: graph, event: event, isolation: MainActor.shared)
    graph.layoutIfNeeded()
  }

  /// A press or a release at `column` and `row`.
  func pointer(_ kind: MouseEventKind, _ column: Int, _ row: Int, _ graph: ViewGraph) {
    let position = TerminalPosition(column: column, row: row)
    send(.mouse(MouseEvent(kind: kind, position: position)), graph)
  }

  func makeGraph() -> ViewGraph {
    let graph = ViewGraph(
      root: { self.body }, size: TerminalSize(columns: 40, rows: 12))
    graph.layoutIfNeeded()
    return graph
  }
}

/// A control a press is held on while the program locks it, and a cell of it.
private enum HeldControl: CaseIterable {
  case button
  case calendar
  case date
  case toggle

  var cell: (column: Int, row: Int) {
    switch self {
    case .button: (1, 0)
    case .date: (2, 0)
    case .toggle: (0, 0)
    case .calendar: (2, 3)
    }
  }

  @MainActor
  func view(in app: Held) -> AnyView {
    switch self {
    case .button:
      AnyView(Button("Save") { app.asked.append("save") })
    case .calendar:
      AnyView(
        CalendarView(.day("2026-03-14")).onChange { app.asked.append("\($0)") })
    case .date:
      AnyView(
        DateView(.day("2026-03-14"))
          .onChange { app.asked.append("\($0)") }
          .onToggle { app.asked.append("toggle:\($0)") })
    case .toggle:
      AnyView(Toggle(isOn: false).onChange { app.asked.append("switch:\($0)") })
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

    app.send(listKey("x"), graph)
    app.clickAll(graph)
    #expect(app.asked == ["switch:true", "switch:true", "save"])

    app.send(listKey("x"), graph)
    app.clickAll(graph)
    for key in press {
      app.send(key, graph)
    }
    #expect(app.asked.count == 3)
  }

  @Test
  func `a control in disabled content draws as its own disabled does`() async throws {
    let switched = try await screen {
      Toggle("Wrap text", isOn: true).disabledAround()
    }
    let ownSwitch = try await screen { Toggle("Wrap text", isOn: true).disabled() }
    #expect(switched.rows == ownSwitch.rows)

    let button = try await screen { Button("Save", icon: .plus).disabledAround() }
    let ownButton = try await screen { Button("Save", icon: .plus).disabled() }
    #expect(button.rows == ownButton.rows)

    let menu = try await screen {
      Menu("More", items: [MenuItem(act: "one")]).disabledAround()
    }
    let ownMenu = try await screen {
      Menu("More", items: [MenuItem(act: "one")]).disabled()
    }
    #expect(menu.rows == ownMenu.rows)

    let slider = try await screen { Slider("CPU", value: 4).disabledAround() }
    let ownSlider = try await screen { Slider("CPU", value: 4).disabled() }
    #expect(slider.rows == ownSlider.rows)

    let input = try await screen {
      Input(text: "query").clearable().prefix("/").disabledAround()
    }
    let ownInput = try await screen {
      Input(text: "query").clearable().prefix("/").disabled()
    }
    #expect(input.rows == ownInput.rows)

    let code = try await screen {
      OneTimeCodeField(text: "12", length: 6).hint("Sent to your phone").disabledAround()
    }
    let ownCode = try await screen {
      OneTimeCodeField(text: "12", length: 6).hint("Sent to your phone").disabled()
    }
    #expect(code.rows == ownCode.rows)
    let editor = try await screen {
      Editor(text: "query").mode("insert")
        .buttons([EditorButton("send", text: "Send").keyboardShortcut("enter")])
        .disabledAround()
    }
    let ownEditor = try await screen {
      Editor(text: "query").mode("insert")
        .buttons([EditorButton("send", text: "Send").keyboardShortcut("enter")])
        .disabled()
    }
    #expect(editor.rows == ownEditor.rows)

    let date = try await screen {
      DateView(.day("2026-03-14")).onChange { _ in }.disabledAround()
    }
    let ownDate = try await screen {
      DateView(.day("2026-03-14")).onChange { _ in }.disabled()
    }
    let openDate = try await screen { DateView(.day("2026-03-14")).onChange { _ in } }
    #expect(date.rows == ownDate.rows)
    #expect(date.rows != openDate.rows)

    // Unlocked content is as though nothing were around it.
    let enabled = try await screen { Toggle("Wrap text", isOn: true) }
    let unlocked = try await screen {
      Toggle("Wrap text", isOn: true).disabledAround(false)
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
      .disabledAround()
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
      keys: [.mouse(press), listKey("x")])
    let resting = try await screen(rows: 1) { Slider(value: 4, in: 0...10).disabled() }

    #expect(held.rows == resting.rows)
  }

  @Test
  func `a slider locked while held writes nothing, and follows the program after`() {
    let app = Held { app in
      Slider(value: app.value, in: 0...10, step: 1).onChange {
        app.asked.append("\($0)")
      }
    }
    let graph = app.makeGraph()

    app.pointer(.press(.left), 10, 0, graph)
    app.send(listKey("x"), graph)
    app.pointer(.release(.left), 10, 0, graph)
    app.send(listKey("x"), graph)
    #expect(app.asked.isEmpty)

    // Back on the slider, the keys step from the program's value, not from where the thumb
    // was held.
    app.send(listKey(.tab), graph)
    app.send(listKey(.right), graph)
    #expect(app.asked == ["\(SliderValue.single(5))"])
  }

  @Test(arguments: HeldControl.allCases)
  private func `a press held as a control is locked asks for nothing, then or after`(
    control: HeldControl
  ) {
    let app = Held { control.view(in: $0) }
    let graph = app.makeGraph()
    let (column, row) = control.cell

    app.pointer(.press(.left), column, row, graph)
    app.send(listKey("x"), graph)
    app.pointer(.release(.left), column, row, graph)
    app.send(listKey("x"), graph)
    // Unlocked before the release, the press is over all the same.
    app.pointer(.press(.left), column, row, graph)
    app.send(listKey("x"), graph)
    app.send(listKey("x"), graph)
    app.pointer(.release(.left), column, row, graph)
    #expect(app.asked.isEmpty)

    app.pointer(.press(.left), column, row, graph)
    app.pointer(.release(.left), column, row, graph)
    #expect(app.asked.count == 1)
  }

  @Test
  func `a row field in disabled content keeps the rule that parts it`() async throws {
    let locked = try await screen {
      VStack(spacing: .none) {
        Field("Sync") { Toggle(isOn: true) }.fieldStyle(.row)
        Field("Keep") { Toggle(isOn: true) }.disabledAround().fieldStyle(.row)
      }
    }
    let open = try await screen {
      VStack(spacing: .none) {
        Field("Sync") { Toggle(isOn: true) }.fieldStyle(.row)
        Field("Keep") { Toggle(isOn: true) }.fieldStyle(.row)
      }
    }

    #expect(locked.textRows == open.textRows)
    #expect(open.textRows[1].hasPrefix("─"))
  }
}

/// A picker and a slider whose own `disabled` is written both ways, inside and outside
/// disabled content.
@MainActor
struct DisabledOrderTests {
  @Test
  func `the last disabled on a picker or slider wins, and one around it always holds`() {
    var asked: [String] = []
    func body() -> some View {
      VStack {
        VStack {
          Picker(
            selection: 1,
            options: [PickerOption("a", value: 1), PickerOption("b", value: 2)]
          )
          .disabled(false).onChange { _ in asked.append("picker around") }
          Slider(value: 4, in: 0...10).disabled(false)
            .onChange { _ in asked.append("slider around") }
        }
        .disabled()
        .disabled(false)
        Picker(
          selection: 1,
          options: [PickerOption("a", value: 1), PickerOption("b", value: 2)]
        )
        .disabled().disabled(false)
        .onChange { _ in asked.append("picker own") }
        .pickerStyle(.segmented)
        Slider(value: 4, in: 0...10).disabled().disabled(false)
          .onChange { _ in asked.append("slider own") }
      }
    }
    let app = LockedSlider()
    let graph = ViewGraph(root: body, size: TerminalSize(columns: 40, rows: 8))
    graph.layoutIfNeeded()
    for event in [listKey(.tab), listKey(.right), listKey(.tab), listKey(.right)] {
      _ = Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
    }

    #expect(asked.sorted() == ["picker own", "slider own"])
  }
}
