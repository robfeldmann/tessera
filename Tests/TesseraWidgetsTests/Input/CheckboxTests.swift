import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A thing the program can tell a person about.
private struct Event: Equatable {
  var name: String
  var notifies: Bool
}

/// An object a program shares, whose value can change behind a constant array.
private final class SharedEvent {
  var notifies = false
}

/// Checkboxes whose states the program holds, in whatever views a test gives them.
@MainActor
private final class CheckboxApp: @MainActor Application {
  var events: [Event]
  /// The arrays written, in order.
  var written: [[Event]] = []
  /// The states `onChange` was given, in order.
  var asked: [Bool] = []
  private let root: @MainActor (CheckboxApp) -> AnyView

  var body: some View { root(self) }

  var binding: Binding<[Event]> {
    Binding(
      get: { self.events },
      set: {
        self.written.append($0)
        self.events = $0
      })
  }

  init(_ states: [Bool] = [], _ root: @escaping @MainActor (CheckboxApp) -> some View) {
    events = zip(["Failed runs", "Finished runs", "New releases"], states)
      .map { Event(name: $0, notifies: $1) }
    self.root = { AnyView(root($0)) }
  }

  func apply(_ event: InputEvent) {}

  func makeGraph(columns: Int = 40, rows: Int = 8) -> ViewGraph {
    let graph = ViewGraph(
      root: { self.body }, size: TerminalSize(columns: columns, rows: rows))
    graph.layoutIfNeeded()
    return graph
  }

  func send(_ event: InputEvent, _ graph: ViewGraph) {
    Step.run(self, graph: graph, event: event, isolation: MainActor.shared)
  }

  func click(column: Int, row: Int, releasedAt end: (Int, Int)? = nil, _ graph: ViewGraph)
  {
    let position = TerminalPosition(column: column, row: row)
    let release = end.map { TerminalPosition(column: $0.0, row: $0.1) } ?? position
    send(.mouse(MouseEvent(kind: .press(.left), position: position)), graph)
    send(.mouse(MouseEvent(kind: .release(.left), position: release)), graph)
  }
}

private let space = listKey(" ")
private let tab = listKey(.tab)
/// The style of a sign that shows the focus itself.
private let focusedSign = "fg=contrast bg=focus bold"

/// A field of three boxes under the one that stands for them.
@MainActor
private func group(_ app: CheckboxApp) -> some View {
  Field("Notify me about") {
    VStack(alignment: .leading, spacing: 0) {
      Toggle("All events", sources: app.binding, isOn: \.notifies)
        .onChange { app.asked.append($0) }
      ForEach(Array(app.events.indices), id: \.self) { index in
        Toggle(app.events[index].name, isOn: app.binding.element(index))
          .padding(EdgeInsets(top: 0, leading: 4, bottom: 0, trailing: 0))
      }
    }
  }
  .toggleStyle(.checkbox)
}

extension Binding where Value == [Event] {
  /// Whether the event at `index` notifies.
  @MainActor fileprivate func element(_ index: Int) -> Binding<Bool> {
    Binding<Bool>(
      get: { wrappedValue[index].notifies }, set: { wrappedValue[index].notifies = $0 })
  }
}

/// The group of ``group(_:)`` and a box a team decides, as the page's wireframes without
/// colour and in ASCII show them.
@MainActor
private func groupAndDisabled() -> some View {
  let app = CheckboxApp([true, false, true], group)
  return VStack(alignment: .leading, spacing: 1) {
    group(app)
    Toggle("Sync settings", isOn: true)
      .disabled(reason: "Managed by your team")
      .toggleStyle(.checkbox)
  }
}

/// The difference between what `root` draws after `keys` and `wireframe` on a screen of its
/// rows, or `nil` when they are the same cell for cell.
@MainActor
private func difference<Root: View>(
  from wireframe: Wireframe, columns: Int, profile: TerminalProfile = listProbe,
  keys: [InputEvent] = [], of root: @escaping @MainActor () -> Root
) async throws -> String? {
  let screen = try await listScreen(
    of: { ListViewApp(root) }, columns: columns, rows: wireframe.rowCount,
    profile: profile, keys: keys)
  return wireframe.difference(from: screen, column: 0, row: 0, isWholeScreen: true).map {
    "\($0)"
  }
}

@MainActor
private func described(_ toggle: some View) throws -> ViewDescription {
  try #require(try describedRoot(toggle).viewDescription)
}

@Suite
@MainActor
struct CheckboxTests {
  // MARK: The page's wireframes

  @Test
  func `a checkbox and its hint are the page's wireframe`() async throws {
    let difference = try await difference(
      from: Wireframe.fence("docs/design/widgets/toggle.md", "anatomy"), columns: 40
    ) {
      Toggle("Send a weekly summary", isOn: true).hint("Mondays at 9:00, by email")
        .toggleStyle(.checkbox).inert()
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `checked, empty, mixed and disabled are the page's wireframe`() async throws {
    let difference = try await difference(
      from: Wireframe.fence("docs/design/widgets/toggle.md", "states-40"), columns: 40
    ) {
      VStack(alignment: .leading, spacing: 1) {
        Toggle("Show hidden files", isOn: true)
        Toggle("Follow symbolic links", isOn: false)
        Toggle("All file types", isOn: false).mixed()
        Toggle("Sync settings", isOn: true).disabled(reason: "Managed by your team")
        Toggle("Offline mode", isOn: false).disabled()
      }
      .toggleStyle(.checkbox).inert()
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `mixed is not drawn as off in any built-in style`() async throws {
    let difference = try await difference(
      from: Wireframe.fence("docs/design/widgets/toggle.md", "mixed-styles-40"),
      columns: 40
    ) {
      VStack(alignment: .leading, spacing: 1) {
        Toggle("Word wrap", isOn: false).mixed()
        Toggle("Auto-scroll", isOn: true).mixed().toggleStyle(.compactSwitch)
        Toggle("Telemetry", isOn: false).mixed().toggleStyle(.segmented)
        Field { Toggle(isOn: true).mixed() }
      }
      .inert()
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `each checkbox with focus shows it on its box`() async throws {
    let wireframe = try Wireframe.fence("docs/design/widgets/toggle.md", "focused-40")
    // The page draws the three focused together and a screen focuses one, so each box's
    // rows come from a screen where it has the focus.
    var composed: ScreenGrid?
    for (index, range) in [0..<2, 2..<5, 5..<6].enumerated() {
      let screen = try await listScreen(
        of: {
          ListViewApp {
            VStack(alignment: .leading, spacing: 1) {
              Toggle("Show hidden files", isOn: true)
              Toggle("Follow symbolic links", isOn: false).hint(
                "Slower on network drives")
              Toggle(isOn: true)
            }
            .toggleStyle(.checkbox)
          }
        }, columns: 40, rows: wireframe.rowCount,
        keys: Array(repeating: tab, count: index))
      if composed == nil {
        composed = screen
      } else {
        composed?.rows.replaceSubrange(range, with: screen.rows[range])
      }
    }
    let difference = wireframe.difference(
      from: try #require(composed), column: 0, row: 0, isWholeScreen: true)

    #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
  }

  @Test
  func `parent is mixed while its children differ, and space checks them all`()
    async throws
  {
    let mixed = try await difference(
      from: Wireframe.fence("docs/design/widgets/toggle.md", "group-mixed-40"),
      columns: 40
    ) { [app = CheckboxApp([true, false, true], group)] in app.body }
    #expect(mixed == nil, "\(mixed ?? "")")

    let checked = try await difference(
      from: Wireframe.fence("docs/design/widgets/toggle.md", "group-checked-40"),
      columns: 40, keys: [space]
    ) { [app = CheckboxApp([true, false, true], group)] in app.body }
    #expect(checked == nil, "\(checked ?? "")")
  }

  @Test
  func `wrapped label starts under its first column`() async throws {
    let long = try await difference(
      from: Wireframe.fence("docs/design/widgets/toggle.md", "wrap-40"), columns: 40
    ) {
      VStack(alignment: .leading, spacing: 1) {
        Toggle(
          "Send a weekly summary of failed runs to everyone on the team", isOn: true
        )
        .hint("People who left the team in the last week still get one")
        Toggle(
          "Include the full log of every failed step in the message", isOn: false)
      }
      .toggleStyle(.checkbox).inert()
    }
    #expect(long == nil, "\(long ?? "")")

    let narrow = try await difference(
      from: Wireframe.fence("docs/design/widgets/toggle.md", "narrow-12"), columns: 12
    ) {
      VStack(alignment: .leading, spacing: 1) {
        Toggle("Show dotfiles", isOn: true)
        Toggle("All types", isOn: false).mixed()
      }
      .toggleStyle(.checkbox).inert()
    }
    #expect(narrow == nil, "\(narrow ?? "")")
  }

  @Test
  func `box turns to the error colour in a failing field`() async throws {
    let difference = try await difference(
      from: Wireframe.fence("docs/design/widgets/toggle.md", "field-error-40"),
      columns: 40
    ) {
      Field("Terms") {
        Toggle("I have read and accept the terms of use", isOn: false)
      }
      .required()
      .error("Accept the terms to go on")
      .toggleStyle(.checkbox).inert()
    }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `sign takes the error colour in a failing field`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Field("Terms") {
            VStack(alignment: .leading, spacing: 0) {
              Toggle("Terms of use", isOn: true)
              Toggle("All of them", isOn: false).mixed()
            }
          }
          .error("Read them first")
          .toggleStyle(.checkbox).inert()
        }
      }, columns: 40, rows: 4)

    #expect(styles(of: "✓", in: screen) == ["fg=error bold"])
    #expect(styles(of: "-", in: screen) == ["fg=error bold"])
  }

  @Test
  func `box stands alone under five columns`() async throws {
    let difference = try await difference(
      from: Wireframe.fence("docs/design/widgets/toggle.md", "min-3"), columns: 3
    ) { Toggle("Show dotfiles", isOn: true).toggleStyle(.checkbox).inert() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `ASCII keeps the brackets and draws an x for the tick`() async throws {
    let difference = try await difference(
      from: Wireframe.fence("docs/design/widgets/toggle.md", "ascii-40"), columns: 40,
      profile: listProbeASCII
    ) { groupAndDisabled().inert() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test
  func `without colour the sign is bold and the brackets are plain`() async throws {
    let difference = try await difference(
      from: Wireframe.fence("docs/design/widgets/toggle.md", "no-colour-40"), columns: 40,
      profile: TerminalProfile(
        colors: .none, theme: .probe, environment: ["NO_COLOR": "1"])
    ) { groupAndDisabled() }

    #expect(difference == nil, "\(difference ?? "")")
  }

  // MARK: Narrow

  @Test(arguments: [
    (40, 17, 1), (12, 12, 2), (200, 17, 1), (5, 5, 12), (4, 3, 1), (1, 1, 1),
  ])
  func `a checkbox is as large as the page's sizing table says`(
    offered: Int, columns: Int, rows: Int
  ) throws {
    let app = CheckboxApp { _ in
      Toggle("Show dotfiles", isOn: true).toggleStyle(.checkbox)
    }
    let graph = app.makeGraph(columns: offered, rows: 20)
    let node = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.role == "switch" })

    #expect(node.measuredSize == TerminalSize(columns: columns, rows: rows))
  }

  @Test
  func `under three columns the sign stands alone`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          VStack(alignment: .leading, spacing: 0) {
            Toggle("Files", isOn: true)
            Toggle("Files", isOn: false).mixed()
            Toggle("Files", isOn: false)
          }
          .toggleStyle(.checkbox).inert()
        }
      }, columns: 2, rows: 3)

    #expect(screen.textRows == ["✓", "-", ""])
  }

  // MARK: Focus with no label drawn

  @Test(arguments: [
    (BuiltInToggleStyle.checkbox, 4), (.compactSwitch, 4), (.switch, 5),
  ])
  func `a box with no room for its label shows the focus`(
    style: BuiltInToggleStyle, columns: Int
  ) async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          VStack(alignment: .leading, spacing: 0) {
            Toggle("Files", isOn: true)
            Toggle("Files", isOn: true)
          }
          .toggleStyle(style)
        }
      }, columns: columns, rows: 2)

    let ticks = styles(of: "✓", in: screen)
    #expect(ticks.count == 2)
    #expect(ticks.first == focusedSign)
    #expect(ticks.last != focusedSign)
  }

  /// A hint gives an empty label room to draw in, and it still draws nothing.
  @Test(
    arguments: [BuiltInToggleStyle.checkbox, .compactSwitch, .segmented, .switch],
    [6, 40])
  func `a box whose label draws nothing shows the focus`(
    style: BuiltInToggleStyle, columns: Int
  ) async throws {
    func screen(_ keys: [InputEvent]) async throws -> ScreenGrid {
      try await listScreen(
        of: {
          ListViewApp {
            VStack(alignment: .leading, spacing: 0) {
              Toggle("", isOn: true).hint("Slow")
              Toggle("", isOn: true).hint("Slow")
            }
            .toggleStyle(style)
          }
        }, columns: columns, rows: 8, keys: keys)
    }

    let first = try await screen([])
    let second = try await screen([tab])

    #expect(first.textRows == second.textRows)
    #expect(first != second)
    if style != .segmented || columns == 6 {
      #expect(styles(of: "✓", in: first).first == focusedSign)
      #expect(styles(of: "✓", in: second).last == focusedSign)
    }
  }

  @Test(arguments: [1, 2])
  func `a focused checkbox under three columns draws its sign`(columns: Int) async throws
  {
    for (isMixed, sign) in [(false, "✓"), (true, "-")] as [(Bool, Character)] {
      let screen = try await listScreen(
        of: {
          ListViewApp {
            Toggle("Files", isOn: true).mixed(isMixed).toggleStyle(.checkbox)
          }
        }, columns: columns, rows: 1)

      #expect(screen.textRows == [String(sign)])
      #expect(styles(of: sign, in: screen) == [focusedSign])
    }
  }

  @Test
  func `the dash of a mixed segment with no label shows the focus`() async throws {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          VStack(alignment: .leading, spacing: 0) {
            Toggle(isOn: false).mixed()
            Toggle(isOn: false).mixed()
          }
          .toggleStyle(.segmented)
        }
      }, columns: 40, rows: 2)

    let dashes = styles(of: "-", in: screen)
    #expect(dashes.count == 2)
    #expect(dashes.first == focusedSign)
    #expect(dashes.last != focusedSign)
  }

  // MARK: Mixed

  @Test
  func `description says mixed, and a terminal is sent a switch that is off`() throws {
    let mixed = try described(Toggle("Files", isOn: true).mixed().toggleStyle(.checkbox))
    #expect(mixed.role == "switch")
    #expect(mixed.props["mixed"] == .bool(true))
    #expect(mixed.props["isOn"] == nil)
    #expect(mixed.props["variant"] == .name("compact"))

    let on = try described(Toggle("Files", isOn: true).mixed(false))
    #expect(on.props["mixed"] == nil)
    #expect(on.props["isOn"] == .bool(true))
  }

  @Test(arguments: [
    BuiltInToggleStyle.automatic, .checkbox, .compactSwitch, .segmented, .switch,
  ])
  func `mixed asks for on by key and by click in every style`(style: BuiltInToggleStyle) {
    let app = CheckboxApp { app in
      Toggle("Files", isOn: true).mixed().onChange { app.asked.append($0) }
        .toggleStyle(style)
    }
    let graph = app.makeGraph()

    app.send(space, graph)
    app.send(listKey(.enter), graph)
    app.click(column: 0, row: 0, graph)

    #expect(app.asked == [true, true, true])
  }

  @Test
  func `each side of a mixed segment asks for itself, and its dash for on`() {
    let app = CheckboxApp { app in
      Toggle("Files", isOn: true).mixed().onChange { app.asked.append($0) }
        .toggleStyle(.segmented)
    }
    let graph = app.makeGraph()

    // `Files                       Off ▐-▌ On `: the sides start at 28, 33 and 36.
    app.send(listKey(.left), graph)
    app.send(listKey(.right), graph)
    for column in [28, 32, 33, 35, 36, 39] {
      app.click(column: column, row: 0, graph)
    }

    #expect(app.asked == [false, true, false, false, true, true, true, true])
  }

  @Test
  func `a mixed segment too narrow for its sides draws the dash under its label`()
    async throws
  {
    let screen = try await listScreen(
      of: {
        ListViewApp {
          Toggle("Telemetry", isOn: false).mixed().toggleStyle(.segmented)
        }
      }, columns: 11, rows: 2)

    #expect(screen.textRows == ["Telemetry", "        ▐-▌"])
  }

  @Test(arguments: 9...11)
  func `a press on a dash that stands alone asks for on`(columns: Int) {
    let app = CheckboxApp { app in
      Toggle("Telemetry", isOn: false).mixed().onChange { app.asked.append($0) }
        .toggleStyle(.segmented)
    }
    let graph = app.makeGraph(columns: columns)

    for column in (columns - 3)..<columns {
      app.click(column: column, row: 1, graph)
    }

    #expect(app.asked == [true, true, true])
  }

  // MARK: Sources

  @Test(arguments: [
    ([Bool](), false, false),
    ([false, false], false, false),
    ([true, true], true, false),
    ([true, false], false, true),
    ([false, true], false, true),
  ])
  func `parent reads its state from its children, and is off with none`(
    states: [Bool], isOn: Bool, isMixed: Bool
  ) throws {
    let app = CheckboxApp(states) { _ in EmptyView() }
    let parent = try described(
      Toggle("All events", sources: app.binding, isOn: \.notifies))

    #expect((parent.props["isOn"] != nil) == isOn)
    #expect((parent.props["mixed"] != nil) == isMixed)
  }

  @Test
  func `a change writes every child in one write, then does the action`() {
    let app = CheckboxApp([true, false, true], group)
    let graph = app.makeGraph()

    app.send(space, graph)
    app.send(space, graph)

    #expect(
      app.written.map { $0.map(\.notifies) } == [
        [true, true, true], [false, false, false],
      ])
    #expect(app.asked == [true, false])
  }

  @Test
  func `each checkbox of a group is a stop for tab and changes itself`() {
    let app = CheckboxApp([true, false, true], group)
    let graph = app.makeGraph()

    for _ in 0..<3 {
      app.send(tab, graph)
      app.send(space, graph)
    }

    #expect(app.events.map(\.notifies) == [false, true, false])
  }

  @Test
  func `a parent over a constant array takes no focus unless its children are objects`() {
    let objects = [SharedEvent(), SharedEvent()]
    let app = CheckboxApp { app in
      VStack(alignment: .leading, spacing: 0) {
        Toggle("Fixed", sources: .constant(app.events), isOn: \.notifies)
        Toggle("Shared", sources: .constant(objects), isOn: \.notifies)
      }
      .toggleStyle(.checkbox)
    }
    let graph = app.makeGraph()

    app.send(space, graph)

    #expect(objects.map(\.notifies) == [true, true])
  }

  // MARK: Pointer

  @Test(arguments: [
    (0, 0, true), (3, 0, true), (4, 0, true), (4, 1, true), (4, 2, false), (0, 1, true),
  ])
  func `a press on a wrapped label row checks the box, and one on the hint does nothing`(
    column: Int, row: Int, checks: Bool
  ) {
    let app = CheckboxApp { app in
      Toggle("Show dotfiles", isOn: false).hint("Slow").onChange { app.asked.append($0) }
        .toggleStyle(.checkbox)
    }
    let graph = app.makeGraph(columns: 12)

    app.click(column: column, row: row, graph)

    #expect(app.asked == (checks ? [true] : []))
  }

  @Test
  func `release off the checkbox asks for nothing`() {
    let app = CheckboxApp { app in
      Toggle("Show dotfiles", isOn: false).onChange { app.asked.append($0) }
        .toggleStyle(.checkbox)
    }
    let graph = app.makeGraph()

    app.click(column: 0, row: 0, releasedAt: (30, 5), graph)

    #expect(app.asked.isEmpty)
  }

  @Test
  func `disabled checkbox takes no focus, key or press`() {
    let app = CheckboxApp { app in
      Toggle("Show dotfiles", isOn: false).mixed().disabled()
        .onChange { app.asked.append($0) }
        .toggleStyle(.checkbox)
    }
    let graph = app.makeGraph()

    app.send(space, graph)
    app.click(column: 0, row: 0, graph)

    #expect(graph.focusedIdentity == nil)
    #expect(app.asked.isEmpty)
  }
}
