import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@testable import TesseraWidgets

/// A value that is no text.
private enum Theme: Hashable {
  case dark
  case light
}

/// A value with a text of its own.
private enum Sound: String {
  case bell
  case none
}

/// A picker of themes whose choice the program holds, in whatever views and style a test
/// gives it.
@MainActor
private final class StyleApp: @MainActor Application {
  var theme = Theme.light
  var style = PickerStyle.automatic
  /// The query of a searched picker, for a test whose program holds it.
  var query = ""
  /// What happened, in order: a write to the binding, or an action of the picker.
  var told: [String] = []
  /// The keys no view took.
  private(set) var applied: [InputEvent] = []
  private let root: @MainActor (StyleApp) -> AnyView

  var body: some View { root(self) }

  var binding: Binding<Theme> {
    Binding(
      get: { self.theme },
      set: {
        self.told.append("wrote \($0)")
        self.theme = $0
      })
  }

  init(_ root: @escaping @MainActor (StyleApp) -> some View) {
    self.root = { AnyView(root($0)) }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }

  func makeGraph(columns: Int = 40) -> ViewGraph {
    let graph = ViewGraph(
      root: { self.body }, size: TerminalSize(columns: columns, rows: 8))
    graph.layoutIfNeeded()
    return graph
  }

  @discardableResult
  func send(_ event: InputEvent, _ graph: ViewGraph) -> EventDisposition {
    Step.run(self, graph: graph, event: event, isolation: MainActor.shared)
  }

  func click(column: Int, row: Int, _ graph: ViewGraph) {
    let position = TerminalPosition(column: column, row: row)
    send(.mouse(MouseEvent(kind: .press(.left), position: position)), graph)
    send(.mouse(MouseEvent(kind: .release(.left), position: position)), graph)
  }
}

private let themes = [
  Text("Light").tag(Theme.light),
  Text("Dark").tag(Theme.dark),
]
private let menuStyles = [PickerStyle.automatic, .menu, .quietMenu]
/// The styles that keep every option in sight.
private let optionStyles = [PickerStyle.radioGroup, .segmented]
private let enter = listKey(.enter)

/// How the menu that segments become closes, which has no query to report.
private enum NarrowClosing: CaseIterable {
  case escape
  /// The segments fit again.
  case fits
  /// A person closes it, and opens and closes it once more.
  case twice
}

/// The described `select` of each picker in `graph`, from the top.
@MainActor
private func selects(_ graph: ViewGraph) -> [ViewDescription] {
  graph.diagnostics.nodes.compactMap(\.viewDescription).filter { $0.role == "select" }
}

/// The accessibility label of each described `select` in `graph`, from the top.
@MainActor
private func names(in graph: ViewGraph) -> [DescriptionValue?] {
  func names(under node: DescribedNode) -> [DescriptionValue?] {
    let own =
      node.viewDescription?.role == "select"
      ? [node.nodeProps["accessibilityLabel"]] : []
    return own + (node.children + node.slots.values.joined()).flatMap(names)
  }
  return graph.describedNodes().flatMap(names)
}

@Suite
@MainActor
struct `Picker styles` {
  // MARK: Which style draws

  @Test
  func `a style reaches every picker under it, and the nearest one wins`() {
    let app = StyleApp { _ in
      VStack {
        Picker(selection: "main") {
          Text("main").tag("main")
        }
        VStack {
          Picker(selection: "main") {
            Text("main").tag("main")
          }
        }
        Picker(selection: "main") {
          Text("main").tag("main")
        }.pickerStyle(.menu)
        Picker(selection: "main") {
          Text("main").tag("main")
        }.pickerStyle(.automatic)
      }
      .pickerStyle(.quietMenu)
    }

    #expect(
      selects(app.makeGraph()).map { $0.props["variant"] } == [
        .name("quiet"), .name("quiet"), nil, nil,
      ])
  }

  @Test(arguments: menuStyles + optionStyles, menuStyles + optionStyles)
  func `a change of style keeps the focus`(from: PickerStyle, to style: PickerStyle) {
    let app = StyleApp { app in
      VStack {
        Picker(selection: Theme.light) {
          for option in themes {
            option
          }
        }
        Picker(selection: app.binding) {
          for option in themes {
            option
          }
        }
        Picker(selection: Theme.light) {
          for option in themes {
            option
          }
        }
      }
      .pickerStyle(app.style)
    }
    app.style = from
    let graph = app.makeGraph()
    // From the first picker, which has it at the start, to the second.
    app.send(listKey(.tab), graph)
    let focused = graph.focusedIdentity

    app.style = style
    app.send(listKey("x"), graph)
    graph.layoutIfNeeded()

    #expect(focused != nil)
    #expect(graph.focusedIdentity == focused)
    let isMenu = menuStyles.contains { $0.look == style.look }
    for key in isMenu ? [enter, listKey(.down), enter] : [listKey(.right)] {
      app.send(key, graph)
      graph.layoutIfNeeded()
    }
    #expect(app.told == ["wrote dark"])
  }

  @Test(arguments: optionStyles)
  func `an open menu closes with its style, and stays closed`(style: PickerStyle) {
    let app = StyleApp { app in
      Picker(selection: app.binding) {
        for option in themes {
          option
        }
      }.pickerStyle(app.style)
    }
    let graph = app.makeGraph()
    /// The options but the chosen one show only in the open menu.
    func isOpen() -> Bool {
      graph.layoutIfNeeded()
      return drawnText(of: graph, columns: 40, rows: 8).contains("Dark")
    }
    #expect(!isOpen())
    app.send(enter, graph)
    #expect(isOpen())

    app.style = style
    app.send(listKey("x"), graph)
    graph.layoutIfNeeded()
    app.style = .menu
    app.send(listKey("x"), graph)

    #expect(!isOpen())
  }

  /// A searched picker whose program holds the query, in the style `app` has.
  private func searched(_ app: StyleApp) -> some View {
    Picker(selection: app.binding) {
      for option in themes {
        option
      }
    }
    .searchable().query(app.query)
    .onToggle { app.told.append("open \($0)") }
    .onEdit { query, _ in
      app.told.append("edit '\(query)'")
      app.query = query
    }
    .pickerStyle(app.style)
  }

  /// Gives the picker of `app` another style.
  private func restyle(_ app: StyleApp, _ style: PickerStyle, _ graph: ViewGraph) {
    app.style = style
    app.send(listKey(.function(5)), graph)
    graph.layoutIfNeeded()
  }

  /// Opens the menu of `app` on a query, does `change`, and opens it again as a menu.
  private func reopen(columns: Int, _ change: (StyleApp, ViewGraph) -> Void) {
    let app = StyleApp { searched($0) }
    app.style = .menu
    let graph = app.makeGraph(columns: columns)
    for key in [enter, listKey("d")] {
      app.send(key, graph)
      graph.layoutIfNeeded()
    }
    #expect(app.told == ["open true", "edit 'd'"])

    change(app, graph)
    #expect(app.told == ["open true", "edit 'd'"])
    restyle(app, .menu, graph)
    app.send(enter, graph)

    #expect(app.told == ["open true", "edit 'd'", "edit ''", "open true"])
    #expect(app.query.isEmpty)
  }

  @Test(arguments: optionStyles)
  func `a query that closed with its style is reported gone at the next opening`(
    style: PickerStyle
  ) {
    reopen(columns: 40) { app, graph in
      restyle(app, style, graph)
    }
  }

  @Test(arguments: NarrowClosing.allCases)
  private func `a query is reported gone after the menu of segments closed on it`(
    closing: NarrowClosing
  ) {
    reopen(columns: 12) { app, graph in
      restyle(app, .segmented, graph)
      switch closing {
      case .fits:
        graph.resize(to: TerminalSize(columns: 40, rows: 8))
        graph.layoutIfNeeded()
      case .escape:
        app.send(listKey(.escape), graph)
      case .twice:
        for key in [listKey(.escape), enter, listKey(.escape)] {
          app.send(key, graph)
          graph.layoutIfNeeded()
        }
      }
    }
  }

  @Test
  func `a menu with no search reports no query gone`() {
    let app = StyleApp { app in
      Picker(selection: app.binding) {
        for option in themes {
          option
        }
      }.query("d")
        .onToggle { app.told.append("open \($0)") }
        .onEdit { query, _ in app.told.append("edit '\(query)'") }
    }
    let graph = app.makeGraph()

    for key in [enter, listKey(.escape)] {
      app.send(key, graph)
      graph.layoutIfNeeded()
    }

    #expect(app.told == ["open true", "open false"])
  }

  // MARK: The text of an option

  @Test
  func `an option is sent as the text of its value`() {
    #expect(OfferedChoice(Text("Main").tag("main")).text == "main")
    #expect(OfferedChoice(Text("Bell").tag(Sound.bell)).text == "bell")
  }

  @Test
  func `an option whose value has no text is sent as its label`() {
    #expect(OfferedChoice(Text("Dark").tag(Theme.dark)).text == "Dark")
    #expect(OfferedChoice(Text("Three").tag(3)).text == "Three")
  }

  @Test
  func `a reason stands in place of an option's hint`() throws {
    let dark = Text("Dark").tag("dark").hint("At night")
    let dim = Text("Dim").tag("dim").hint("At night")
    let described = try describedRoot(
      Picker(selection: "light") {
        for option in [dark.disabled(reason: "Not yet"), dim.disabled(reason: "")] {
          option
        }
      })

    func record(_ label: String, _ detail: String) -> DescriptionValue {
      .record([
        "value": .string(label.lowercased()), "label": .string(label),
        "detail": .string(detail),
        "disabled": .bool(true),
      ])
    }
    #expect(
      described.viewDescription?.props["options"]
        == .list([record("Dark", "Not yet"), record("Dim", "At night")]))
  }

  @Test
  func `a host is sent each option's text, and its answer comes back as the value`()
    throws
  {
    let app = StyleApp { app in
      Picker("Theme", selection: app.binding) {
        Text("Light").tag(.light)
        Text("Dark").tag(.dark)
      }
    }
    let graph = app.makeGraph()
    let description = try #require(selects(graph).first)

    #expect(description.props["selection"] == .string("Light"))
    #expect(
      description.props["options"]
        == .list([
          .record(["value": .string("Light")]),
          .record(["value": .string("Dark")]),
        ]))

    let picker = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "select" })
    let answer = DescribedEvent(name: "change", value: .string("Dark"))
    #expect(try graph.deliver(answer, to: picker.identity) == .handled)
    #expect(app.told == ["wrote dark"])
  }

  @Test
  func `a choice no option has shows as text, or as nothing chosen`() throws {
    let text = try describedRoot(
      Picker(selection: "gone") {
        Text("main").tag("main")
      })
    let value = try describedRoot(
      Picker(selection: Theme.dark) {
        for option in [themes[0]] {
          option
        }
      })

    #expect(text.viewDescription?.props["selection"] == .string("gone"))
    #expect(value.viewDescription?.props["selection"] == nil)
  }

  // MARK: The value

  @Test(arguments: menuStyles)
  func `a choice writes the binding, then does the action`(style: PickerStyle) {
    let app = StyleApp { app in
      Picker("Theme", selection: app.binding) {
        for option in themes {
          option
        }
      }
      .onChange { app.told.append("told \($0), holds \(app.theme)") }
      .pickerStyle(style)
    }
    let graph = app.makeGraph()

    for key in [enter, listKey(.down), enter] {
      app.send(key, graph)
    }

    #expect(app.told == ["wrote dark", "told dark, holds dark"])
  }

  @Test(arguments: menuStyles + optionStyles)
  func `a constant binding takes no focus, key or click`(style: PickerStyle) throws {
    let app = StyleApp { app in
      Field("Theme") {
        Picker(selection: .constant(Theme.light)) {
          for option in themes {
            option
          }
        }
        .onChange { app.told.append("told \($0)") }
        .onToggle { app.told.append("open \($0)") }
      }
      .pickerStyle(style)
    }
    let graph = app.makeGraph()

    app.send(listKey(.tab), graph)
    app.send(enter, graph)
    app.click(column: 0, row: 0, graph)
    app.click(column: 1, row: 1, graph)

    #expect(graph.focusedIdentity == nil)
    #expect(app.applied.contains(enter))
    #expect(app.told.isEmpty)
    #expect(selects(graph).first?.props["selection"] == .string("Light"))
  }

  @Test
  func `a constant binding refuses a host's answer, and its menu stays shut`() throws {
    let app = StyleApp { app in
      Picker(selection: .constant(Theme.light)) {
        for option in themes {
          option
        }
      }
      .onChange { app.told.append("told \($0)") }
      .open()
    }
    let graph = app.makeGraph()
    let picker = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "select" })

    let answer = DescribedEvent(name: "change", value: .string("Dark"))
    #expect(try graph.deliver(answer, to: picker.identity) == .ignored)
    #expect(app.told.isEmpty)
    #expect(selects(graph).first?.props["open"] != .bool(true))
    #expect(!drawnText(of: graph, columns: 40, rows: 8).contains("Dark"))
  }

  // MARK: A field's label

  @Test(arguments: menuStyles)
  func `a press on a field's label opens the menu`(style: PickerStyle) {
    let app = StyleApp { app in
      Field("Theme") {
        Picker(selection: app.binding) {
          for option in themes {
            option
          }
        }
        .onToggle { app.told.append("open \($0)") }
      }
      .pickerStyle(style)
    }
    let graph = app.makeGraph()

    app.click(column: 0, row: 0, graph)

    #expect(app.told == ["open true"])
  }

  @Test(arguments: menuStyles + optionStyles)
  func `a picker over a constant stays its field's control`(style: PickerStyle) {
    let app = StyleApp { app in
      Field("Theme") {
        Picker(selection: .constant(Theme.light)) {
          for option in themes {
            option
          }
        }
        Toggle(isOn: false).onChange { app.told.append("flipped \($0)") }
      }
      .pickerStyle(style)
    }
    let graph = app.makeGraph()

    app.click(column: 0, row: 0, graph)

    #expect(app.told.isEmpty)
    #expect(names(in: graph) == [nil])
  }

  @Test(arguments: menuStyles + optionStyles)
  func `a picker over a constant takes its field's name`(style: PickerStyle) {
    let app = StyleApp { _ in
      Field("Theme") {
        Picker(selection: .constant(Theme.light)) {
          for option in themes {
            option
          }
        }
      }
      .pickerStyle(style)
    }

    #expect(names(in: app.makeGraph()) == [.string("Theme")])
  }
}
