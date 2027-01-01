import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

private let up = listKey(.up)
private let down = listKey(.down)
private let left = listKey(.left)
private let right = listKey(.right)
private let enter = listKey(.enter)
private let space = listKey(" ")
private let tab = listKey(.tab)

private let themes = ["Light", "Dark", "System"].map { Text($0).tag($0) }
/// Options of which the first, the third and the last are ruled out.
private let holed: [Choice<String>] = [
  Text("A").tag("A").disabled(), Text("B").tag("B"), Text("C").tag("C").disabled(),
  Text("D").tag("D"), Text("E").tag("E").disabled(),
]

private func segments(
  _ label: String? = nil, _ choice: String?,
  _ options: [Choice<String>] = themes
) -> Picker<String> {
  Picker(label, selection: choice) {
    for option in options {
      option
    }
  }
}

/// Segments with the label `Theme`, whose choice the program holds.
@MainActor
private func segmentsApp(
  _ choice: String?, options: [Choice<String>] = themes
) -> PickerChoiceApp {
  PickerChoiceApp(choice, style: .segmented, options: options)
}

/// Segments under an input that has the focus, so a press that takes it shows.
@MainActor
private func underInput(
  _ choice: String?, label: String? = "Theme",
  options: [Choice<String>] = themes, disabled: Bool = false
) -> PickerChoiceApp {
  PickerChoiceApp(choice, style: .segmented) { app in
    VStack(alignment: .leading, spacing: 0) {
      Input(text: "")
      Picker(label, selection: app.binding) {
        for option in options {
          option
        }
      }.disabled(disabled)
    }
  }
}

/// The first row that has `text`.
@MainActor
private func row(of text: String, in graph: ViewGraph, columns: Int = 40) -> Int {
  drawnText(of: graph, columns: columns, rows: 12).split(
    separator: "\n", omittingEmptySubsequences: false
  ).firstIndex { $0.contains(text) } ?? -1
}

// MARK: - The page's wireframes

/// A wireframe of the page and what draws it.
private struct State: Sendable, CustomTestStringConvertible {
  var wireframe: Wireframe
  var view: @MainActor @Sendable () -> AnyView

  var testDescription: String { wireframe.id ?? wireframe.path }

  init(_ id: String, view: @escaping @MainActor @Sendable () -> some View) throws {
    wireframe = try Wireframe.fence("docs/design/widgets/picker.md", id)
    self.view = { AnyView(view().pickerStyle(.segmented)) }
  }
}

private func states() throws -> [State] {
  try [
    State("segments-40") { segments("Theme", "Dark").inert() },
    State("segments-focused-40") { segments("Theme", "Dark") },
    State("segments-states-40") {
      VStack(alignment: .leading, spacing: 1) {
        segments(
          "Theme", nil,
          [
            Text("Light").tag("Light"), Text("Dark").tag("Dark"),
            Text("System").tag("System").disabled(),
          ]
        ).inert()
        segments("Theme", "Dark").disabled(reason: "Set by your team")
      }
    },
    State("segments-under-24") { segments("Theme", "Dark").inert() },
    State("segments-menu-16") { segments("Theme", "Dark").inert() },
  ]
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Segments in the wireframes of their page` {
  @Test(arguments: try states())
  fileprivate func `a state is the page's wireframe`(state: State) async throws {
    let wireframe = state.wireframe
    let screen = try await listScreen(
      of: { ListViewApp(state.view) }, columns: wireframe.columns,
      rows: wireframe.rowCount, profile: listProbe)
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `a reason in a row field ends at the right edge`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Field("Look") {
            segments(nil, "Dark").disabled(reason: "Set by your team")
          }
          .pickerStyle(.segmented)
          .fieldStyle(.row)
        }
      }, columns: 40, rows: 2)

    #expect(
      screen.textRows == [
        "Look                Light ▐Dark▌ System",
        "                        Set by your team",
      ])
  }

  /// The styles of segments with no label: chosen or not, with the focus or not.
  private func look(
    _ choice: String?, isFocused: Bool, profile: TerminalProfile = listProbe
  ) async throws -> String {
    try await listScreen(
      of: {
        ListViewApp { segments(nil, choice).inert(!isFocused).pickerStyle(.segmented) }
      }, columns: 21, rows: 1, profile: profile
    ).styledGridText()
  }

  @Test(arguments: [listProbe, listNoColour], [String?.none, "Dark"])
  func `segments with no label show the focus on the current one`(
    profile: TerminalProfile, choice: String?
  ) async throws {
    let resting = try await look(choice, isFocused: false, profile: profile)
    let focused = try await look(choice, isFocused: true, profile: profile)

    #expect(resting != focused)
    #expect(!resting.contains("underline"))
    let isFilled = choice != nil && profile == listProbe
    #expect(focused.contains("bg=focus") == isFilled, "\(focused)")
    #expect(focused.contains("underline") == !isFilled, "\(focused)")
  }
}

// MARK: - Size

@MainActor
@Suite
struct `Segments size` {
  @Test(
    arguments: [
      (nil, nil, 21, 1),
      (nil, 21, 21, 1),
      (nil, 40, 21, 1),
      ("Theme", 40, 40, 1),
      ("Theme", 28, 28, 1),
      ("Theme", 27, 27, 2),
      ("Theme", 24, 24, 2),
      ("Theme", 21, 21, 2),
      ("Theme", 20, 20, 1),
      (nil, 16, 16, 1),
    ] as [(String?, Int?, Int, Int)])
  func `segments go under their label, then become the menu`(
    label: String?, width: Int?, columns: Int, rows: Int
  ) {
    let size = measuredSize(
      segments(label, "Dark").pickerStyle(.segmented),
      ProposedSize(width: width, height: nil))

    #expect(size == TerminalSize(columns: columns, rows: rows))
  }

  @Test(arguments: [(nil, 2), (2, 2), (1, 1)] as [(Int?, Int)])
  func `a reason takes no row where one is offered`(height: Int?, rows: Int) {
    let size = measuredSize(
      segments(nil, "Dark").disabled(reason: "Set by your team").pickerStyle(.segmented),
      ProposedSize(width: 40, height: height))

    #expect(size == TerminalSize(columns: 21, rows: rows))
  }

  @Test(arguments: [(nil, 5, 1), (6, 6, 1), (5, 5, 1), (4, 4, 2)] as [(Int?, Int, Int)])
  func `segments with no options draw their label alone`(
    width: Int?, columns: Int, rows: Int
  ) {
    let size = measuredSize(
      segments("Theme", nil, []).pickerStyle(.segmented),
      ProposedSize(width: width, height: nil))

    #expect(size == TerminalSize(columns: columns, rows: rows))
  }
}

// MARK: - Keys

@MainActor
@Suite
struct `Segments keys` {
  @Test
  func `arrow stops at the last segment`() {
    let app = segmentsApp("Light")
    let graph = app.makeGraph()

    app.send(left, right, right, right, left, to: graph)

    #expect(app.asked == ["Dark", "System", "Dark"])
    #expect(app.applied.isEmpty)
  }

  @Test
  func `a key brings its segment into sight in a row that scrolls sideways`() {
    let options = (1...6).map { Text("Option \($0)").tag("\($0)") }
    let app = PickerChoiceApp("1", style: .segmented) { app in
      ScrollView(.horizontal) {
        Picker(selection: app.binding) {
          for option in options {
            option
          }
        }
      }
    }
    let graph = app.makeGraph(columns: 20, rows: 3)
    func expectInSight(_ option: Int) {
      let text = drawnText(of: graph, columns: 20, rows: 3)
      #expect(text.contains("Option \(option)"), "\(text)")
    }

    for option in 2...6 {
      app.send(right, to: graph)
      expectInSight(option)
    }
    app.send(listKey(.home), to: graph)
    expectInSight(1)
    app.send(listKey(.end), to: graph)
    expectInSight(6)
  }

  @Test
  func `up and down go on to the program`() {
    let app = segmentsApp("Dark")
    let graph = app.makeGraph()

    app.send(up, down, to: graph)

    #expect(app.asked.isEmpty)
    #expect(app.applied == [up, down])
  }

  @Test
  func `arrow passes a disabled segment by`() {
    let app = segmentsApp("B", options: holed)
    let graph = app.makeGraph()

    app.send(left, right, right, left, to: graph)

    #expect(app.asked == ["D", "B"])
  }

  @Test
  func `space chooses the first segment when nothing is chosen, then enter goes on`() {
    let app = segmentsApp(nil, options: holed)
    let graph = app.makeGraph()

    app.send(space, enter, to: graph)

    #expect(app.asked == ["B"])
    #expect(app.applied == [enter])
  }

  @Test
  func `tab visits the segments once`() {
    let app = PickerChoiceApp("Dark", style: .segmented) { app in
      VStack {
        Picker("Theme", selection: app.binding) {
          for option in themes {
            option
          }
        }
        Input(text: "")
      }
    }
    let graph = app.makeGraph()
    let first = graph.focusedIdentity

    app.send(tab, to: graph)
    #expect(graph.focusedIdentity != first)
    app.send(tab, to: graph)
    #expect(graph.focusedIdentity == first)
    #expect(app.asked.isEmpty)
  }

  @Test(arguments: [40, 6])
  func `segments with no enabled option take no focus, nor does their menu`(columns: Int)
  {
    let none = segmentsApp("One", options: [Text("One").tag("One").disabled()])

    #expect(none.makeGraph(columns: columns).focusedIdentity == nil)
    #expect(segmentsApp(nil, options: []).makeGraph().focusedIdentity == nil)
  }
}

// MARK: - Pointer

@MainActor
@Suite
struct `Segments pointer` {
  @Test(arguments: [(19, "Light"), (25, "Light"), (33, "System"), (39, "System")])
  func `a click on a segment or its blank chooses`(column: Int, asked: String) {
    let app = underInput("Dark")
    let graph = app.makeGraph(rows: 12)
    let before = graph.focusedIdentity

    app.click(column: column, row: row(of: "Theme", in: graph), graph)

    #expect(app.asked == [asked])
    #expect(graph.focusedIdentity != before)
  }

  @Test(arguments: [2, 28])
  func `a click on the label or the chosen segment only takes the focus`(column: Int) {
    let app = underInput("Dark")
    let graph = app.makeGraph(rows: 12)
    let before = graph.focusedIdentity

    app.click(column: column, row: row(of: "Theme", in: graph), graph)

    #expect(app.asked.isEmpty)
    #expect(graph.focusedIdentity != before)
  }

  @Test(arguments: [(12, false), (36, false), (28, true)])
  func `a click between, on a disabled segment or on disabled segments goes on`(
    column: Int, isDisabled: Bool
  ) {
    let options = [
      Text("Light").tag("Light"), Text("Dark").tag("Dark"),
      Text("System").tag("System").disabled(),
    ]
    let app = underInput("Light", options: options, disabled: isDisabled)
    let graph = app.makeGraph(rows: 12)
    let before = graph.focusedIdentity

    app.press(column: column, row: row(of: "Theme", in: graph), graph)

    #expect(app.applied.count == 1)
    #expect(app.asked.isEmpty)
    #expect(graph.focusedIdentity == before)
  }

  @Test
  func `release off the segment asks for nothing`() {
    let app = underInput("Dark")
    let graph = app.makeGraph(rows: 12)
    let row = row(of: "Theme", in: graph)

    app.press(column: 20, row: row, graph)
    app.release(column: 35, row: row, graph)

    #expect(app.asked.isEmpty)
  }

  @Test
  func `a click on a segment under its label chooses`() {
    let app = underInput("Dark")
    let graph = app.makeGraph(columns: 24, rows: 12)

    app.click(column: 5, row: row(of: "Light", in: graph, columns: 24), graph)

    #expect(app.asked == ["Light"])
  }

  @Test
  func `a press on the field's label takes the focus and chooses nothing`() {
    let app = PickerChoiceApp(nil, style: .segmented) { app in
      VStack {
        Input(text: "")
        Field("Look") {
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

    app.click(column: 0, row: row(of: "Look", in: graph), graph)

    #expect(app.asked.isEmpty)
    #expect(graph.focusedIdentity != before)
  }
}

// MARK: - Segments that do not fit

@MainActor
@Suite
struct `Segments drawn as the menu` {
  @Test
  func `the menu's keys open the list and choose from it`() {
    let app = segmentsApp("Light")
    let graph = app.makeGraph(columns: 16)

    app.send(right, to: graph)
    #expect(app.asked.isEmpty)
    app.send(enter, down, enter, to: graph)

    #expect(app.asked == ["Dark"])
  }

  @Test
  func `a click opens the list and another chooses from it`() {
    let app = segmentsApp("Light")
    let graph = app.makeGraph(columns: 16)

    app.click(column: 8, row: 0, graph)
    let system = row(of: "System", in: graph, columns: 16)
    app.click(column: 5, row: system, graph)

    #expect(app.asked == ["System"])
  }

  @Test
  func `a press on the field's label opens the list`() {
    let app = PickerChoiceApp("Light", style: .segmented) { app in
      Field("Look") {
        Picker(selection: app.binding) {
          for option in themes {
            option
          }
        }
      }
    }
    let graph = app.makeGraph(columns: 16)

    app.click(column: 0, row: 0, graph)

    #expect(row(of: "System", in: graph, columns: 16) >= 0)
  }

  @Test
  func `an open list closes when the segments fit again, and stays closed`() {
    let app = segmentsApp("Light")
    let graph = app.makeGraph(columns: 16)
    let focused = graph.focusedIdentity
    app.send(enter, to: graph)
    #expect(row(of: "System", in: graph, columns: 16) >= 0)

    graph.resize(to: TerminalSize(columns: 40, rows: 8))
    graph.layoutIfNeeded()
    app.send(right, to: graph)
    #expect(app.asked == ["Dark"])
    #expect(graph.focusedIdentity == focused)

    graph.resize(to: TerminalSize(columns: 16, rows: 8))
    graph.layoutIfNeeded()
    #expect(row(of: "System", in: graph, columns: 16) == -1)
  }
}
