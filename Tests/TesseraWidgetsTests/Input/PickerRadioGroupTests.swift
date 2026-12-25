import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A picker of themes whose choice the program holds, in whatever views a test gives it.
@MainActor
private final class RadioApp: @MainActor Application {
  var choice: String?
  /// What the picker asked for, in order.
  var asked: [String] = []
  /// The input no view took.
  private(set) var applied: [InputEvent] = []
  private let root: @MainActor (RadioApp) -> AnyView

  var body: some View { root(self) }

  /// The binding of the choice, which notes each write.
  var binding: Binding<String?> {
    Binding(
      get: { self.choice },
      set: {
        self.asked.append($0 ?? "nil")
        self.choice = $0
      })
  }

  init(_ choice: String? = nil, _ root: @escaping @MainActor (RadioApp) -> some View) {
    self.choice = choice
    self.root = { AnyView(root($0).pickerStyle(.radioGroup)) }
  }

  /// An app of one picker of `options`, with the label `Theme`.
  convenience init(_ choice: String?, options: [PickerOption<String>] = themes) {
    self.init(choice) { app in
      Picker("Theme", selection: app.binding, options: options)
    }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }

  /// Forgets the input no view took so far.
  func forget() {
    applied = []
  }

  func makeGraph(columns: Int = 40, rows: Int = 8) -> ViewGraph {
    let graph = ViewGraph(
      root: { self.body }, size: TerminalSize(columns: columns, rows: rows))
    graph.layoutIfNeeded()
    return graph
  }

  func send(_ events: InputEvent..., to graph: ViewGraph) {
    for event in events {
      Step.run(self, graph: graph, event: event, isolation: MainActor.shared)
      graph.layoutIfNeeded()
    }
  }

  func press(column: Int, row: Int, _ graph: ViewGraph) {
    send(mouse(.press(.left), column: column, row: row), to: graph)
  }

  func release(column: Int, row: Int, _ graph: ViewGraph) {
    send(mouse(.release(.left), column: column, row: row), to: graph)
  }

  func click(column: Int, row: Int, _ graph: ViewGraph) {
    press(column: column, row: row, graph)
    release(column: column, row: row, graph)
  }
}

private func mouse(_ kind: MouseEventKind, column: Int, row: Int) -> InputEvent {
  .mouse(MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

private let up = listKey(.up)
private let down = listKey(.down)
private let left = listKey(.left)
private let right = listKey(.right)
private let home = listKey(.home)
private let end = listKey(.end)
private let enter = listKey(.enter)
private let space = listKey(" ")
private let tab = listKey(.tab)

private let themes: [PickerOption<String>] = ["Light", "Dark", "System"]
private let terminalThemes: [PickerOption<String>] = [
  "Light", "Dark", "Same as the terminal",
]
/// Options of which the first, the third and the last are ruled out.
private let holed: [PickerOption<String>] = [
  PickerOption("A", value: "A").disabled(), "B", PickerOption("C", value: "C").disabled(),
  "D", PickerOption("E", value: "E").disabled(),
]

private func radio(
  _ label: String? = nil, _ choice: String?,
  _ options: [PickerOption<String>] = terminalThemes
) -> Picker<String> {
  Picker(label, selection: choice, options: options)
}

// MARK: - The page's wireframes

/// A wireframe of the page, what draws it and what brings it there.
private struct State: Sendable, CustomTestStringConvertible {
  var wireframe: Wireframe
  var keys: [InputEvent] = []
  var profile = listProbe
  var view: @MainActor @Sendable () -> AnyView

  var testDescription: String { wireframe.id ?? wireframe.path }

  init(
    _ id: String, keys: [InputEvent] = [], profile: TerminalProfile = listProbe,
    view: @escaping @MainActor @Sendable () -> some View
  ) throws {
    wireframe = try Wireframe.fence("docs/design/widgets/picker.md", id)
    self.keys = keys
    self.profile = profile
    self.view = { AnyView(view().pickerStyle(.radioGroup)) }
  }
}

private func states() throws -> [State] {
  try [
    State("anatomy") { radio("Theme", "Dark").inert() },
    State("row-40") { radio("Theme", "Dark", themes).axis(.horizontal).inert() },
    State("row-narrow-24") { radio("Theme", "Dark", themes).axis(.horizontal).inert() },
    State("focused-40") { radio("Theme", "Dark") },
    State("no-choice-40") { radio("Theme", nil) },
    State("hints-40") {
      radio(
        "Keep logs", "week",
        [
          PickerOption("For a week", value: "week").hint("Enough to look into a failure"),
          PickerOption("For a month", value: "month")
            .hint("Counts towards the storage of your team"),
          PickerOption("For ever", value: "ever").hint("Until you delete them")
            .disabled(reason: "Your plan keeps logs for 30 days"),
        ]
      ).inert()
    },
    State("disabled-40") {
      radio("Theme", "Dark", ["Light", "Dark"]).disabled(reason: "Set by your team")
    },
    State("wrap-40") {
      radio(
        nil, "first",
        [
          PickerOption(
            "Stop at the first test that fails and show its output", value: "first"),
          PickerOption("Run every test and list the failures at the end", value: "every"),
        ]
      ).inert()
    },
    State("field-error-40") {
      Field("Keep logs") {
        radio(nil, nil, ["For a week", "For a month"])
      }
      .required().error("Choose how long to keep them").inert()
    },
    State("narrow-12") {
      radio("Theme", "Same as terminal", ["Light", "Same as terminal"]).inert()
    },
    State("min-1") { radio("Theme", "Dark", ["Light", "Dark"]).inert() },
    State("ascii-40", profile: listProbeASCII) {
      VStack(alignment: .leading, spacing: 0) {
        radio("Theme", "Dark")
        TesseraCore.Text("")
        radio(nil, "Dark", themes).axis(.horizontal)
      }.inert()
    },
    State("no-colour-40", profile: listNoColour) {
      radio(
        "Theme", "Dark",
        [
          "Light", "Dark",
          PickerOption("High contrast", value: "High").disabled(
            reason: "Needs 256 colours"),
        ])
    },
  ]
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Radio group in the wireframes of its page` {
  @Test(arguments: try states())
  fileprivate func `a state is the page's wireframe`(state: State) async throws {
    let wireframe = state.wireframe
    let screen = try await listScreen(
      of: { ListViewApp(state.view) }, columns: wireframe.columns,
      rows: wireframe.rowCount, profile: state.profile, keys: state.keys)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `an arrow moves the focus and the choice together`() async throws {
    let wireframe = try Wireframe.fence(
      "docs/design/widgets/picker.md", "focused-down-40")
    let app = RadioApp("Dark", options: terminalThemes)
    let screen = try await listScreen(
      of: { app }, columns: wireframe.columns, rows: wireframe.rowCount,
      profile: listProbe, keys: [down])
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }
}

// MARK: - Size

@MainActor
@Suite
struct `Radio group size` {
  @Test(
    arguments: [
      (nil, .vertical, .unicode, 8, 3),
      (nil, .horizontal, .unicode, 27, 1),
      (27, .horizontal, .unicode, 27, 1),
      (26, .horizontal, .unicode, 8, 3),
      (200, .vertical, .unicode, 8, 3),
      (2, .vertical, .unicode, 1, 3),
      (0, .vertical, .unicode, 0, 3),
      (nil, .vertical, .ascii, 10, 3),
      (4, .vertical, .ascii, 3, 3),
    ] as [(Int?, Axis, Charset, Int, Int)])
  func `a group is as wide as its options`(
    width: Int?, axis: Axis, charset: Charset, columns: Int, rows: Int
  ) {
    let group = radio(nil, "Dark", themes).axis(axis).pickerStyle(.radioGroup)
      .environment(\.charset, charset)

    let size = measuredSize(group, ProposedSize(width: width, height: nil))

    #expect(size == TerminalSize(columns: columns, rows: rows))
  }

  @Test
  func `option with a hint makes the group a column`() {
    let options: [PickerOption<String>] = [
      "A", PickerOption("B", value: "B").hint("why"),
    ]
    let group = radio(nil, "A", options).axis(.horizontal).pickerStyle(.radioGroup)

    let size = measuredSize(group, ProposedSize(width: nil, height: nil))

    #expect(size == TerminalSize(columns: 5, rows: 3))
  }

  @Test
  func `a group with no options draws its label alone`() {
    let group = radio("Theme", "Dark", []).axis(.horizontal).pickerStyle(.radioGroup)

    let size = measuredSize(group, ProposedSize(width: nil, height: nil))

    #expect(size == TerminalSize(columns: 5, rows: 1))
  }
}

// MARK: - Keys

@MainActor
@Suite
struct `Radio group keys` {
  @Test
  func `tab visits the group once`() {
    let app = RadioApp("Dark") { app in
      Col {
        Picker("Theme", selection: app.binding, options: themes)
        Picker("Other", selection: app.binding, options: themes)
      }
    }
    let graph = app.makeGraph(rows: 10)
    let first = graph.focusedIdentity

    app.send(tab, to: graph)
    let second = graph.focusedIdentity
    app.send(tab, to: graph)

    #expect(first != nil && second != nil && first != second)
    #expect(graph.focusedIdentity == first)
    #expect(app.asked.isEmpty)
  }

  @Test(arguments: [Axis.vertical, .horizontal])
  func `every arrow chooses, round the ends`(axis: Axis) {
    for (keys, expected) in [
      ([down, down, down], ["System", "Light", "Dark"]),
      ([right, right, right], ["System", "Light", "Dark"]),
      ([up, up, up], ["Light", "System", "Dark"]),
      ([left, left, left], ["Light", "System", "Dark"]),
      ([home, end], ["Light", "System"]),
    ] {
      let app = RadioApp("Dark") { app in
        Picker(selection: app.binding, options: themes).axis(axis)
      }
      let graph = app.makeGraph()
      for key in keys {
        app.send(key, to: graph)
      }
      #expect(app.asked == expected)
      #expect(app.applied.isEmpty)
    }
  }

  @Test
  func `keys pass a disabled option by`() {
    for (key, expected) in [(down, "D"), (up, "D"), (home, nil), (end, "D")] {
      let app = RadioApp("B", options: holed)
      app.send(key, to: app.makeGraph())
      #expect(app.asked == (expected.map { [$0] } ?? []))
      #expect(app.applied.isEmpty)
    }
  }

  @Test(arguments: [space, enter])
  func `space and enter choose the first option when nothing is chosen`(key: InputEvent) {
    // A choice that no option has is left as it is until a person makes one.
    for choice in [nil, "gone"] {
      let app = RadioApp(choice, options: holed)
      let graph = app.makeGraph()
      #expect(app.choice == choice)
      app.send(key, to: graph)
      #expect(app.asked == ["B"])
      #expect(app.applied.isEmpty)
    }
  }

  @Test
  func `enter goes on to the program once there is a choice, and space does nothing`() {
    let app = RadioApp("Dark")
    let graph = app.makeGraph()

    app.send(space, to: graph)
    #expect(app.applied.isEmpty)
    app.send(enter, to: graph)

    #expect(app.applied == [enter])
    #expect(app.asked.isEmpty)
  }

  @Test
  func `a choice that is ruled out leaves the focus on the first that is not`() {
    let app = RadioApp("C", options: holed)
    let graph = app.makeGraph()

    app.send(space, to: graph)

    #expect(app.asked == ["B"])
  }

  @Test
  func `a group with one option keeps its arrows and asks for nothing`() {
    let app = RadioApp("Only", options: ["Only"])
    let graph = app.makeGraph()

    app.send(down, up, left, right, home, end, to: graph)

    #expect(app.asked.isEmpty)
    #expect(app.applied.isEmpty)
  }

  @Test
  func `group with no enabled option takes no focus`() {
    let none = RadioApp("A", options: [PickerOption("A", value: "A").disabled()])
    let empty = RadioApp("A", options: [])

    #expect(none.makeGraph().focusedIdentity == nil)
    #expect(empty.makeGraph().focusedIdentity == nil)
  }

  @Test
  func `an arrow brings the option it chooses into sight`() {
    let options = (1...9).map { PickerOption("Option \($0)", value: "\($0)") }
    let app = RadioApp("1") { app in
      ScrollView { Picker(selection: app.binding, options: options) }
    }
    let graph = app.makeGraph(columns: 20, rows: 3)
    #expect(!drawnText(of: graph, columns: 20, rows: 3).contains("Option 4"))

    app.send(down, down, down, to: graph)
    #expect(drawnText(of: graph, columns: 20, rows: 3).contains("◉ Option 4"))
    app.send(end, to: graph)
    #expect(drawnText(of: graph, columns: 20, rows: 3).contains("◉ Option 9"))
    app.send(down, to: graph)
    #expect(drawnText(of: graph, columns: 20, rows: 3).contains("◉ Option 1"))
  }
}

// MARK: - Pointer

@MainActor
@Suite
struct `Radio group pointer` {
  /// A group under an input that has the focus, so a press that takes it shows.
  private func app(
    _ choice: String? = nil, _ options: [PickerOption<String>], axis: Axis = .vertical,
    disabled: Bool = false
  ) -> RadioApp {
    RadioApp(choice) { app in
      VStack(alignment: .leading, spacing: 0) {
        Input("")
        Picker("Theme", selection: app.binding, options: options).axis(axis)
          .disabled(disabled)
      }
    }
  }

  /// The row of the group's label, under the input.
  private func top(_ graph: ViewGraph) -> Int {
    drawnText(of: graph, columns: 40, rows: 12).split(
      separator: "\n", omittingEmptySubsequences: false
    ).firstIndex { $0.contains("Theme") } ?? -1
  }

  @Test(arguments: [0, 1, 2, 5])
  func `a click on a mark, its blank or a label chooses`(column: Int) {
    let app = app("Light", themes)
    let graph = app.makeGraph(rows: 12)
    let before = graph.focusedIdentity

    app.click(column: column, row: top(graph) + 2, graph)

    #expect(app.asked == ["Dark"])
    #expect(graph.focusedIdentity != before)
  }

  @Test
  func `a click on the chosen option takes the focus and asks nothing`() {
    let app = app("Dark", themes)
    let graph = app.makeGraph(rows: 12)
    let before = graph.focusedIdentity

    app.click(column: 0, row: top(graph) + 2, graph)

    #expect(app.asked.isEmpty)
    #expect(graph.focusedIdentity != before)
  }

  @Test
  func `press on a wrapped label row chooses its option`() {
    let app = RadioApp("a") { app in
      Picker(
        selection: app.binding,
        options: ["a", PickerOption("one two three four", value: "b")])
    }
    let graph = app.makeGraph(columns: 10)

    app.click(column: 3, row: 2, graph)

    #expect(app.asked == ["b"])
  }

  @Test
  func `a click in a row chooses the option under it, and the gap nothing`() {
    let app = app("Dark", themes, axis: .horizontal)
    let graph = app.makeGraph(rows: 12)
    let before = graph.focusedIdentity
    let row = top(graph) + 1

    for gap in [7, 8, 9] {
      app.click(column: gap, row: row, graph)
    }
    #expect(app.asked.isEmpty)
    #expect(graph.focusedIdentity == before)
    app.click(column: 26, row: row, graph)
    app.click(column: 6, row: row, graph)

    #expect(app.asked == ["System", "Light"])
  }

  @Test
  func `press on the group label chooses nothing`() {
    let app = app(nil, themes)
    let graph = app.makeGraph(rows: 12)
    let before = graph.focusedIdentity

    app.click(column: 2, row: top(graph), graph)

    #expect(app.asked.isEmpty)
    #expect(graph.focusedIdentity != before)
  }

  @Test
  func `a click on a hint, a disabled option or a disabled group goes on`() {
    let options = [
      PickerOption("A", value: "A").hint("a hint"),
      PickerOption("B", value: "B").disabled(),
    ]
    for (disabled, rows) in [(false, [2, 3]), (true, [0, 1, 2, 3])] {
      let app = app("A", options, disabled: disabled)
      let graph = app.makeGraph(rows: 12)
      let before = graph.focusedIdentity
      for row in rows {
        app.press(column: 2, row: top(graph) + row, graph)
        #expect(app.applied.count == 1, "row \(row)")
        app.release(column: 2, row: top(graph) + row, graph)
        app.forget()
      }
      #expect(app.asked.isEmpty)
      #expect(graph.focusedIdentity == before)
    }
  }

  @Test
  func `release off the option asks for nothing`() {
    let app = app("Light", themes)
    let graph = app.makeGraph(rows: 12)
    let row = top(graph) + 2

    app.press(column: 0, row: row, graph)
    app.release(column: 0, row: row + 1, graph)
    app.press(column: 0, row: row, graph)
    app.release(column: 30, row: row + 5, graph)

    #expect(app.asked.isEmpty)
  }
}

// MARK: - Fields, bindings and hosts

@MainActor
@Suite
struct `Radio group in its field` {
  @Test
  func `a press on the field's label takes the focus and chooses nothing`() {
    let app = RadioApp { app in
      Col {
        Input("")
        Field("Keep logs") { Picker(selection: app.binding, options: themes) }
      }
    }
    let graph = app.makeGraph(rows: 12)
    let before = graph.focusedIdentity
    let row = drawnText(of: graph, columns: 40, rows: 12).split(
      separator: "\n", omittingEmptySubsequences: false
    ).firstIndex { $0.contains("Keep logs") }

    app.click(column: 0, row: row ?? -1, graph)

    #expect(app.asked.isEmpty)
    #expect(graph.focusedIdentity != before)
  }

  @Test
  func `a host is sent a select with no look, and its answer chooses`() throws {
    let app = RadioApp("Dark") { app in
      Picker("Theme", selection: app.binding, options: themes)
        .placeholder("Pick one").search().open()
    }
    let graph = app.makeGraph()
    let node = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "select" })
    let props = try #require(node.viewDescription?.props)

    #expect(props["selection"] == .string("Dark"))
    #expect(props["placeholder"] == .string("Pick one"))
    for menu in ["variant", "search", "open", "query"] {
      #expect(props[menu] == nil, "\(menu)")
    }
    let answer = DescribedEvent(name: "change", value: .string("Light"))
    let late = DescribedEvent(name: "change", value: .string("gone"))
    #expect(try graph.deliver(late, to: node.identity) == .handled)
    #expect(try graph.deliver(answer, to: node.identity) == .handled)
    #expect(app.asked == ["Light"])
  }
}
