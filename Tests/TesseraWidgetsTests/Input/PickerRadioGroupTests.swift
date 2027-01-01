import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

/// A picker of themes as a radio group, whose choice the program holds.
@MainActor
private func radioApp(
  _ choice: String? = nil,
  _ root: @escaping @MainActor (PickerChoiceApp) -> some View
) -> PickerChoiceApp {
  PickerChoiceApp(choice, style: .radioGroup, root)
}

/// A radio group of `options` with the label `Theme`, whose choice the program holds.
@MainActor
private func radioApp(
  _ choice: String?, options: [Choice<String>] = themes
) -> PickerChoiceApp {
  PickerChoiceApp(choice, style: .radioGroup, options: options)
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

private let themes = ["Light", "Dark", "System"].map { Text($0).tag($0) }
private let terminalThemes = [
  "Light", "Dark", "Same as the terminal",
].map { Text($0).tag($0) }
/// Options of which the first, the third and the last are ruled out.
private let holed: [Choice<String>] = [
  Text("A").tag("A").disabled(), Text("B").tag("B"), Text("C").tag("C").disabled(),
  Text("D").tag("D"), Text("E").tag("E").disabled(),
]

/// Whether a view stands over the one under test.
@MainActor
private final class Cover {
  var isShown = false
}

private func radio(
  _ label: String? = nil, _ choice: String?,
  _ options: [Choice<String>] = terminalThemes
) -> Picker<String> {
  Picker(label, selection: choice) {
    for option in options {
      option
    }
  }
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
          Text("For a week").tag("week").hint("Enough to look into a failure"),
          Text("For a month").tag("month").hint(
            "Counts towards the storage of your team"),
          Text("For ever").tag("ever").hint("Until you delete them").disabled(
            reason: "Your plan keeps logs for 30 days"),
        ]
      ).inert()
    },
    State("disabled-40") {
      radio("Theme", "Dark", [Text("Light").tag("Light"), Text("Dark").tag("Dark")])
        .disabled(reason: "Set by your team")
    },
    State("wrap-40") {
      radio(
        nil, "first",
        [
          Text("Stop at the first test that fails and show its output").tag("first"),
          Text("Run every test and list the failures at the end").tag("every"),
        ]
      ).inert()
    },
    State("field-error-40") {
      Field("Keep logs") {
        radio(
          nil, nil,
          [Text("For a week").tag("For a week"), Text("For a month").tag("For a month")])
      }
      .required().error("Choose how long to keep them").inert()
    },
    State("narrow-12") {
      radio(
        "Theme", "Same as terminal",
        [Text("Light").tag("Light"), Text("Same as terminal").tag("Same as terminal")]
      ).inert()
    },
    State("min-1") {
      radio("Theme", "Dark", [Text("Light").tag("Light"), Text("Dark").tag("Dark")])
        .inert()
    },
    State("ascii-40", profile: listProbeASCII) {
      VStack(alignment: .leading, spacing: 0) {
        radio("Theme", "Dark")
        TextRows("")
        radio(nil, "Dark", themes).axis(.horizontal)
      }.inert()
    },
    State("no-colour-40", profile: listNoColour) {
      radio(
        "Theme", "Dark",
        [
          Text("Light").tag("Light"), Text("Dark").tag("Dark"),
          Text("High contrast").tag("High").disabled(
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
    let app = radioApp("Dark", options: terminalThemes)
    let screen = try await listScreen(
      of: { app }, columns: wireframe.columns, rows: wireframe.rowCount,
      profile: listProbe, keys: [down])
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `the chosen mark stays bold in a failing field`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Field("Look") {
            radio(nil, "Dark", [Text("Light").tag("Light"), Text("Dark").tag("Dark")])
          }.error("No").inert()
            .pickerStyle(.radioGroup)
        }
      }, columns: 20, rows: 5, profile: listProbe)
    let styles = try screen.styledGridText()

    #expect(styles.contains(/fg=error[^\n]*bold/), "\(styles)")
  }

  @Test(arguments: [1, 2])
  func `marks cut to one cell in ascii stand for the whole ones`(columns: Int) {
    let group = radio(nil, "Dark", themes).pickerStyle(.radioGroup)
      .environment(\.charset, .ascii)

    #expect(drawnText(group, columns: columns, rows: 3) == "o\n*\no")
  }

  @Test(arguments: [(Charset.unicode, "OS"), (.ascii, "Zone")])
  func `a short label draws while there are no options`(charset: Charset, label: String) {
    let group = radio(label, nil, []).pickerStyle(.radioGroup)
      .environment(\.charset, charset)

    #expect(drawnText(group, columns: label.count, rows: 1) == label)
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
    let options: [Choice<String>] = [
      Text("A").tag("A"), Text("B").tag("B").hint("why"),
    ]
    let group = radio(nil, "A", options).axis(.horizontal).pickerStyle(.radioGroup)

    let size = measuredSize(group, ProposedSize(width: nil, height: nil))

    #expect(size == TerminalSize(columns: 5, rows: 3))
  }

  @Test
  func `an empty hint leaves the options in a row`() {
    let options: [Choice<String>] = [Text("A").tag("A").hint(""), Text("B").tag("B")]
    let group = radio(nil, "A", options).axis(.horizontal).pickerStyle(.radioGroup)

    let size = measuredSize(group, ProposedSize(width: nil, height: nil))

    #expect(size == TerminalSize(columns: 9, rows: 1))
  }

  @Test
  func `an option of two lines makes the group a column`() {
    let group = radio(nil, "C", [Text("A\nB").tag("A\nB"), Text("C").tag("C")]).axis(
      .horizontal
    ).pickerStyle(.radioGroup)

    let size = measuredSize(group, ProposedSize(width: nil, height: nil))

    #expect(size == TerminalSize(columns: 3, rows: 3))
  }

  @Test(arguments: ["日本", ""])
  func `an option too wide for its column, or with no text, has a row`(label: String) {
    let options: [Choice<String>] = [Text(label).tag("wide"), Text("A").tag("A")]
    let group = radio(nil, "A", options).pickerStyle(.radioGroup)

    let size = measuredSize(group, ProposedSize(width: 3, height: nil))

    #expect(size == TerminalSize(columns: 3, rows: 2))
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
    let app = radioApp("Dark") { app in
      VStack {
        Picker("Theme", selection: app.binding) {
          for option in themes {
            option
          }
        }
        Picker("Other", selection: app.binding) {
          for option in themes {
            option
          }
        }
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
      let app = radioApp("Dark") { app in
        Picker(selection: app.binding) {
          for option in themes {
            option
          }
        }.axis(axis)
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
      let app = radioApp("B", options: holed)
      app.send(key, to: app.makeGraph())
      #expect(app.asked == (expected.map { [$0] } ?? []))
      #expect(app.applied.isEmpty)
    }
  }

  @Test(arguments: [space, enter])
  func `space and enter choose the first option when nothing is chosen`(key: InputEvent) {
    // A choice that no option has is left as it is until a person makes one.
    for choice in [nil, "gone"] {
      let app = radioApp(choice, options: holed)
      let graph = app.makeGraph()
      #expect(app.choice == choice)
      app.send(key, to: graph)
      #expect(app.asked == ["B"])
      #expect(app.applied.isEmpty)
    }
  }

  @Test
  func `enter goes on to the program once there is a choice, and space does nothing`() {
    let app = radioApp("Dark")
    let graph = app.makeGraph()

    app.send(space, to: graph)
    #expect(app.applied.isEmpty)
    app.send(enter, to: graph)

    #expect(app.applied == [enter])
    #expect(app.asked.isEmpty)
  }

  @Test
  func `a choice that is ruled out leaves the focus on the first that is not`() {
    let app = radioApp("C", options: holed)
    let graph = app.makeGraph()

    app.send(space, to: graph)

    #expect(app.asked == ["B"])
  }

  @Test
  func `a group with one option keeps its arrows and asks for nothing`() {
    let app = radioApp("Only", options: [Text("Only").tag("Only")])
    let graph = app.makeGraph()

    #expect(graph.keyDeclarations().allSatisfy { !$0.declaration.isListed })
    app.send(down, up, left, right, home, end, to: graph)

    #expect(app.asked.isEmpty)
    #expect(app.applied.isEmpty)
  }

  @Test
  func `group with no enabled option takes no focus`() {
    let none = radioApp("A", options: [Text("A").tag("A").disabled()])
    let empty = radioApp("A", options: [])

    #expect(none.makeGraph().focusedIdentity == nil)
    #expect(empty.makeGraph().focusedIdentity == nil)
  }

  @Test
  func `an arrow brings the option it chooses into sight`() {
    let options = (1...9).map { Text("Option \($0)").tag("\($0)") }
    let app = radioApp("1") { app in
      ScrollView {
        Picker(selection: app.binding) {
          for option in options {
            option
          }
        }
      }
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

  @Test
  func `an arrow brings the hint of its option into sight`() {
    let options = (1...4).map {
      Text("Option \($0)").tag("\($0)").hint("hint \($0)")
    }
    let app = radioApp("1") { app in
      ScrollView {
        Picker(selection: app.binding) {
          for option in options {
            option
          }
        }
      }
    }
    let graph = app.makeGraph(columns: 20, rows: 3)

    app.send(down, down, to: graph)

    let text = drawnText(of: graph, columns: 20, rows: 3)
    #expect(text.contains("◉ Option 3") && text.contains("hint 3"), "\(text)")
  }

  @Test
  func `a key brings its option into sight in a row that scrolls sideways`() {
    let options = (1...6).map { Text("Option \($0)").tag("\($0)") }
    let app = radioApp("1") { app in
      ScrollView(.horizontal) {
        Picker(selection: app.binding) {
          for option in options {
            option
          }
        }.axis(.horizontal)
      }
    }
    let graph = app.makeGraph(columns: 20, rows: 3)
    func expectInSight(_ option: Int) {
      let text = drawnText(of: graph, columns: 20, rows: 3)
      #expect(text.contains("◉ Option \(option)"), "\(text)")
    }

    app.send(end, to: graph)
    expectInSight(6)
    for option in (1...5).reversed() {
      app.send(left, to: graph)
      expectInSight(option)
    }
    app.send(end, home, to: graph)
    expectInSight(1)
  }
}

/// The styles that keep every option in sight.
@MainActor
@Suite
struct `Radio group and segments` {
  @Test(arguments: [PickerStyle.radioGroup, .segmented])
  func `a key brings a picker the wheel took off the screen back`(style: PickerStyle) {
    let app = PickerChoiceApp("Light", style: style) { app in
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Picker(selection: app.binding) {
            for option in themes {
              option
            }
          }.axis(.horizontal)
          ForEach(0..<20, id: \.self) { Text("Line \($0)") }
        }
      }
    }
    let graph = app.makeGraph(rows: 4)
    func isInSight() -> Bool {
      drawnText(of: graph, columns: 40, rows: 4).contains("Dark")
    }
    let wheel = MouseEvent(
      kind: .scroll(.down), position: TerminalPosition(column: 1, row: 1))
    #expect(isInSight())
    app.send(.mouse(wheel), .mouse(wheel), .mouse(wheel), to: graph)
    #expect(!isInSight())

    app.send(right, to: graph)

    #expect(app.asked == ["Dark"])
    #expect(isInSight())
  }

  @Test(arguments: [PickerStyle.radioGroup, .segmented])
  func `home chooses the first option that is not disabled`(style: PickerStyle) {
    let app = PickerChoiceApp("D", style: style, options: holed)

    app.send(home, to: app.makeGraph())

    #expect(app.asked == ["B"])
  }

  @Test(arguments: [PickerStyle.radioGroup, .segmented])
  func `a release that names no button ends the click`(style: PickerStyle) {
    let app = PickerChoiceApp("Light", style: style) { app in
      Picker(selection: app.binding) {
        for option in themes {
          option
        }
      }.axis(.horizontal)
    }
    let graph = app.makeGraph()
    // Over `Dark` in both styles.
    let position = TerminalPosition(column: 11, row: 0)

    app.send(
      .mouse(MouseEvent(kind: .press(.left), position: position)),
      .mouse(MouseEvent(kind: .release(nil), position: position)), to: graph)

    #expect(app.asked == ["Dark"])
  }

  @Test(arguments: [PickerStyle.radioGroup, .segmented])
  func `a host's request to open is left to the program`(style: PickerStyle) throws {
    let app = PickerChoiceApp("Dark", style: style, options: themes)
    let graph = app.makeGraph()
    let node = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "select" })

    #expect(
      try graph.deliver(DescribedEvent(name: "open"), to: node.identity) == .ignored)
  }
}

// MARK: - Pointer

@MainActor
@Suite
struct `Radio group pointer` {
  /// A group under an input that has the focus, so a press that takes it shows.
  private func app(
    _ choice: String? = nil, _ options: [Choice<String>], axis: Axis = .vertical,
    disabled: Bool = false
  ) -> PickerChoiceApp {
    radioApp(choice) { app in
      VStack(alignment: .leading, spacing: 0) {
        Input(text: "")
        Picker("Theme", selection: app.binding) {
          for option in options {
            option
          }
        }.axis(axis)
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
    let app = radioApp("a") { app in
      Picker(selection: app.binding) {
        Text("a").tag("a")
        Text("one two three four").tag("b")
      }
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
  func `a click right of a short option in a column goes on`() {
    let app = app("Light", themes)
    let graph = app.makeGraph(rows: 12)

    app.press(column: 7, row: top(graph) + 2, graph)
    app.release(column: 7, row: top(graph) + 2, graph)

    #expect(app.asked.isEmpty)
    #expect(app.applied.count == 2)
  }

  @Test
  func `a release under a view that came over the group asks for nothing`() {
    let cover = Cover()
    let app = radioApp("Dark") { app in
      ZStack {
        Picker(selection: app.binding) {
          for option in themes {
            option
          }
        }
        if cover.isShown {
          Button("Over the group")
        }
      }
    }
    let graph = app.makeGraph()
    func drawn() -> String { drawnText(of: graph, columns: 40, rows: 8) }
    #expect(drawn().contains("Light"))

    app.press(column: 3, row: 0, graph)
    cover.isShown = true
    app.send(listKey("x"), to: graph)
    #expect(drawn().contains("Over the group") && !drawn().contains("Light"))
    app.release(column: 3, row: 0, graph)

    #expect(app.asked.isEmpty)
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
      Text("A").tag("A").hint("a hint"),
      Text("B").tag("B").disabled(),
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
    let app = radioApp { app in
      VStack {
        Input(text: "")
        Field("Keep logs") {
          Picker(selection: app.binding) {
            for option in themes {
              option
            }
          }
        }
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
    // Once the group has the focus, a press there has nothing left to do.
    app.forget()
    app.press(column: 0, row: row ?? -1, graph)
    #expect(app.applied.count == 1)
  }

  @Test
  func `a host's answer for a disabled option chooses nothing`() throws {
    let app = radioApp("B", options: holed)
    let graph = app.makeGraph()
    let node = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "select" })

    _ = try graph.deliver(
      DescribedEvent(name: "change", value: .string("C")), to: node.identity)

    #expect(app.asked.isEmpty)
    #expect(app.choice == "B")
  }

  @Test
  func `a host is sent a select with no look, and its answer chooses`() throws {
    let app = radioApp("Dark") { app in
      Picker("Theme", selection: app.binding) {
        for option in themes {
          option
        }
      }
      .placeholder("Pick one").searchable().open()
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
