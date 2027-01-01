import Observation
import TesseraLayout
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraCore
@testable import TesseraHarness
@_spi(Looks) @testable import TesseraWidgets

/// Rows that leave as they are acted on, and what was acted on.
@Observable
@MainActor
private final class Rows: @unchecked Sendable {
  var items = ["a", "b", "c", "d", "e"]
  var log: [String] = []
  var selection: String?
  var draft = ""
  var picked: String?
  var asked: String?
  var open: Set<String> = []

  func remove(_ item: String) {
    log.append(item)
    items.removeAll { $0 == item }
  }
}

/// A page driven through its view graph with the times of its keys and clicks.
@MainActor
struct TimedPage {
  private let graph: ViewGraph
  private var time = Duration.zero
  /// Whether the terminal reports releases and repeats, or sends each repeat as a press.
  private let reportsReleases: Bool

  /// The page as it is drawn.
  var screen: String {
    drawnText(of: graph, columns: size.columns, rows: size.rows)
  }

  /// The phases the checklist on the page shows folded.
  var folded: DescriptionValue? {
    graph.diagnostics.nodes.lazy
      .first { $0.viewDescription?.role == "checklist" }?.viewState["folded"]
  }

  private let size: TerminalSize

  init(
    columns: Int = 50, rows: Int = 16, reportsReleases: Bool = true,
    @ViewBuilder _ body: @escaping @MainActor () -> some View
  ) {
    self.reportsReleases = reportsReleases
    size = TerminalSize(columns: columns, rows: rows)
    graph = ViewGraph(root: body, size: size)
    settle()
    if graph.focusedIdentity == nil {
      _ = graph.dispatch(.key(Key(code: .tab)))
      settle()
    }
  }

  /// Sends `event` as a host that tells no times does.
  mutating func sendWithoutTime(_ event: InputEvent) {
    _ = graph.dispatch(event)
    settle()
  }

  mutating func settle() {
    graph.layoutIfNeeded()
    for _ in 0..<2 {
      graph.update()
      graph.layoutIfNeeded()
    }
  }

  mutating func send(_ event: InputEvent, after pause: Duration) {
    time += pause
    _ = graph.dispatch(event, at: time)
    settle()
  }

  mutating func key(
    _ code: KeyCode, _ modifiers: Modifiers, _ kind: KeyEventKind, after pause: Duration
  ) {
    send(.key(Key(code: code, modifiers: modifiers, kind: kind)), after: pause)
  }

  /// One deliberate press of a key.
  mutating func tap(_ code: KeyCode, _ modifiers: Modifiers = []) {
    key(code, modifiers, .press, after: .seconds(2))
    if reportsReleases {
      key(code, modifiers, .release, after: .milliseconds(20))
    }
  }

  /// A key held down, repeating after the keyboard's delay and then quickly. A terminal
  /// that reports releases tells the repeats from the press; one that does not sends them
  /// as presses.
  mutating func hold(_ code: KeyCode, _ modifiers: Modifiers = []) {
    let repeated = reportsReleases ? KeyEventKind.repeat : .press
    key(code, modifiers, .press, after: .seconds(2))
    for delay in [500, 33, 33] {
      key(code, modifiers, repeated, after: .milliseconds(delay))
    }
    if reportsReleases {
      key(code, modifiers, .release, after: .milliseconds(20))
    }
  }

  /// A click on a cell, `pause` after the input before it.
  mutating func click(column: Int = 5, row: Int, after pause: Duration = .seconds(2)) {
    let position = TerminalPosition(column: column, row: row)
    send(.mouse(MouseEvent(kind: .press(.left), position: position)), after: pause)
    send(
      .mouse(MouseEvent(kind: .release(.left), position: position)),
      after: .milliseconds(20))
  }

  /// The cell where `label` is first drawn.
  func place(of label: String) throws -> TerminalPosition {
    let lines = drawnText(of: graph, columns: size.columns, rows: size.rows)
      .split(separator: "\n", omittingEmptySubsequences: false)
    let row = try #require(lines.firstIndex { $0.contains(label) }, "\(label)")
    let start = try #require(lines[row].firstRange(of: label)).lowerBound
    return TerminalPosition(
      column: lines[row].distance(from: lines[row].startIndex, to: start), row: row)
  }
}

private struct Entry: Identifiable {
  var id: String
  var children: [Self]?  // swiftlint:disable:this discouraged_optional_collection
}

@MainActor
private func list(_ rows: Rows) -> some View {
  List(
    selection: Binding(get: { rows.selection }, set: { rows.selection = $0 })
  ) {
    ForEach(rows.items, id: \.self) { Item($0) }
  }
  .onActivate { rows.remove($0) }
}

@MainActor
private func tree(_ rows: Rows) -> some View {
  Tree(
    rows.items.map { Entry(id: $0) }, children: \.children,
    selection: Binding(get: { rows.selection }, set: { rows.selection = $0 })
  ) { TreeItem($0.id) }
  .onActivate { rows.remove($0) }
}

/// A list whose row asks before it leaves.
@MainActor
private func confirming(_ rows: Rows) -> some View {
  VStack {
    List(selection: Binding(get: { rows.selection }, set: { rows.selection = $0 })) {
      ForEach(rows.items, id: \.self) { Item($0) }
    }
    .onActivate {
      rows.log.append("ask \($0)")
      rows.asked = $0
    }
    if let asked = rows.asked {
      Confirm("Sure?", action: "Delete") {
        rows.remove(asked)
        rows.asked = nil
      }
    }
  }
}

@MainActor
private func options(_ rows: Rows) -> [Choice<String>] {
  rows.items.map { Text($0).tag($0) }
}

@MainActor
private func picker(_ rows: Rows) -> Picker<String> {
  Picker("P", selection: Binding(get: { rows.picked }, set: { rows.picked = $0 })) {
    for option in options(rows) {
      option
    }
  }
}

/// A view with a key that acts once a press, by the name of each.
private enum Surface: String, CaseIterable {
  case breadcrumbEnter, breadcrumbSpace, closedMenuBarRowKey, closedMenuRowKey
  case closedPickerSpace, confirmKey, menuBarEnter, menuBarSpace, menuEnter, menuSpace
  case messageSpace, openMenuBarRowKey, openMenuRowKey, panelActionKey, panelActionsEnter
  case panelActionsSpace, panelAnswer, panelChipEnter, panelChipSpace, panelControlAnswer
  case panelHighlightedAnswer, pickerMenuSpace, radioSpace, treeEnter, treeSpace

  var code: KeyCode {
    switch self {
    case .confirmKey, .panelAnswer, .panelControlAnswer: .character("y")
    case .closedMenuRowKey, .openMenuRowKey, .closedMenuBarRowKey, .openMenuBarRowKey:
      .character("x")
    case .panelActionKey: .character("a")
    case .treeSpace, .radioSpace, .pickerMenuSpace, .menuSpace, .menuBarSpace,
      .closedPickerSpace,
      .breadcrumbSpace, .messageSpace, .panelActionsSpace, .panelChipSpace:
      .character(" ")
    default: .enter
    }
  }

  var modifiers: Modifiers {
    self == .panelActionKey ? .control : []
  }

  /// What one press of the key does.
  var once: String {
    switch self {
    case .treeEnter, .treeSpace: "open a"
    case .radioSpace, .closedMenuRowKey, .openMenuRowKey, .closedMenuBarRowKey,
      .openMenuBarRowKey:
      "a"
    case .pickerMenuSpace: "b"
    case .menuSpace, .menuBarSpace, .menuEnter, .menuBarEnter: "run"
    case .closedPickerSpace: "open"
    case .panelControlAnswer: "ok"
    case .breadcrumbEnter, .breadcrumbSpace: "b"
    case .messageSpace: "retry"
    case .confirmKey, .panelAnswer, .panelHighlightedAnswer: "delete"
    case .panelActionsEnter, .panelActionsSpace, .panelActionKey: "feed"
    case .panelChipEnter, .panelChipSpace: "toggle e"
    }
  }

  /// How many times a key held in a terminal that sends repeats as presses does it. The
  /// second press finds nothing left of what the first closed.
  var actsAsPresses: Int {
    switch self {
    case .pickerMenuSpace, .breadcrumbEnter, .breadcrumbSpace,
      .panelAnswer, .panelHighlightedAnswer, .panelActionsSpace:
      1
    default: 2
    }
  }

  @MainActor
  func page(_ rows: Rows, releases: Bool, then next: KeyHolder? = nil) -> TimedPage {
    // Too small for the actions' buttons, so that they are in a menu.
    let isSmall = self == .panelActionsEnter || self == .panelActionsSpace
    var page = TimedPage(
      columns: isSmall ? 40 : 50, rows: isSmall ? 8 : 16, reportsReleases: releases
    ) {
      if let next, !rows.log.isEmpty {
        next
      } else {
        view(rows)
      }
    }
    switch self {
    case .pickerMenuSpace:
      page.tap(.enter)
      page.tap(.down)
    case .openMenuBarRowKey: page.tap(.function(10))
    case .messageSpace: page.tap(.right)
    case .panelAnswer: page.tap(.character("d"), .control)
    case .panelHighlightedAnswer:
      page.tap(.enter)
      page.tap(.right)
    case .panelChipEnter, .panelChipSpace: page.tap(.tab)
    case .panelActionsEnter, .panelActionsSpace:
      page.tap(.tab)
      page.tap(.enter)
    default: break
    }
    return page
  }

  @MainActor
  @ViewBuilder
  private func view(_ rows: Rows) -> some View {
    let acts = rows.items.map { item in
      item == rows.items.first
        ? MenuItem(item) { rows.remove(item) }.keyboardShortcut("x")
        : MenuItem(item) { rows.remove(item) }
    }
    let run = [MenuItem("Run") { rows.log.append("run") }]
    switch self {
    case .confirmKey:
      // A constant binding keeps it open, so that each repeat finds it again.
      Confirm("Sure?", isPresented: .constant(true), action: "Delete") {
        rows.log.append("delete")
      }
    case .treeEnter, .treeSpace:
      Tree(
        [Entry(id: "a", children: [Entry(id: "inside")])], children: \.children,
        selection: Binding(get: { rows.selection }, set: { rows.selection = $0 })
      ) { TreeItem($0.id) }
      .expanded(
        Binding(
          get: { rows.open },
          set: {
            rows.log.append($0.isEmpty ? "close a" : "open a")
            rows.open = $0
          }))
    case .radioSpace:
      picker(rows).onChange { rows.remove($0) }.pickerStyle(.radioGroup)
    case .pickerMenuSpace:
      picker(rows).onChange { rows.log.append($0) }
    // The program keeps these menus open, so that each repeat finds the row again.
    case .menuEnter, .menuSpace:
      Menu("Acts", items: run).open(Binding(get: { true }, set: { _ in }))
    case .closedMenuRowKey:
      Menu("Acts", items: acts)
    case .openMenuRowKey:
      Menu("Acts", items: acts).open(true)
    case .closedMenuBarRowKey, .openMenuBarRowKey:
      MenuBar([MenuBarMenu("File", items: acts)])
    case .menuBarEnter, .menuBarSpace:
      MenuBar([MenuBarMenu("File", items: run)])
        .open(Binding(get: { "File" }, set: { _ in }))
    // And this picker closed.
    case .closedPickerSpace:
      picker(rows).open(false).onToggle { _ in rows.log.append("open") }
    case .panelControlAnswer:
      SearchPanelControl(items: [SearchPanelRow("ant", id: "ant")], selection: "ant")
        .confirm(SearchPanelConfirm("Remove \(rows.log.count)?"))
        .onAction { rows.log.append($0) }
    case .breadcrumbEnter, .breadcrumbSpace:
      Breadcrumb(rows.items.map { BreadcrumbItem($0, value: $0) })
        .max(2)
        .open()
        .onSelect { rows.log.append($0) }
    case .messageSpace:
      Message("a") { Text("Hi.") }
        .actions([IconAct("retry")])
        .onAction { _ in rows.log.append("retry") }
    case .panelAnswer, .panelHighlightedAnswer:
      SearchPanel(items: rows.items.map { SearchPanelItem($0, value: $0) })
        .size(.lg)
        .actions([
          SearchPanelAction(
            "Delete", role: .destructive, confirm: { "Really \($0)?" },
            action: { _ in rows.log.append("delete") }
          )
          .keyboardShortcut(self == .panelAnswer ? ["ctrl", "d"] : ["enter"])
        ])
    case .panelActionsEnter, .panelActionsSpace, .panelActionKey:
      SearchPanel(items: rows.items.map { SearchPanelItem($0, value: $0) })
        .actions([
          SearchPanelAction("Feed the animals") { _ in rows.log.append("feed") }
            .keyboardShortcut("ctrl", "a"),
          SearchPanelAction("Water the animals") { _ in rows.log.append("water") }
            .keyboardShortcut("ctrl", "w"),
        ])
        .query(Binding(get: { rows.draft }, set: { rows.draft = $0 }))
        .onActivate { rows.log.append("activate \($0)") }
    case .panelChipEnter, .panelChipSpace:
      SearchPanelControl(items: [SearchPanelRow("ant", id: "ant")], selection: "ant")
        .strip(SearchPanelStrip(items: [SearchPanelStripItem("E", id: "e")]))
        .onToggle { rows.log.append("toggle \($0)") }
        .onActivate { rows.log.append("activate \($0)") }
    }
  }
}

/// What reached a `KeyHolder`.
@Observable
private final class Held: @unchecked Sendable {
  var names: [String] = []
}

/// A view that holds Enter: while it `captures`, or without the focus, as a key that acts
/// once; or, when it `makesEvent`, makes its own event of the key until it has had one.
private struct KeyHolder: DescribedView {
  var held: Held
  var code = KeyCode.enter
  var captures = false
  /// Whether it takes Enter at every repeat.
  var isPlain = false
  var makesEvent = false

  private var hasActed: Bool {
    makesEvent && !held.names.isEmpty
  }

  var isFocusable: Bool {
    captures || isPlain || makesEvent && !hasActed
  }

  var capturesInput: Bool {
    captures
  }

  var viewDescription: ViewDescription {
    ViewDescription(role: "holder")
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(code), label: "hold", event: DescribedEvent(name: "held"),
        actsOnce: !isPlain && !hasActed)
    ]
  }

  var body: some View {
    TextRows("holder")
  }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard makesEvent, !hasActed, case .key = input else {
      return nil
    }
    return DescribedEvent(name: "event")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    held.names.append(event.name)
    return .handled
  }
}

@MainActor
@Suite
struct ActsOnceTests {
  /// Repeats a terminal sends as presses act again after the keyboard's delay.
  @Test(arguments: Surface.allCases, [true, false])
  private func `a held key acts once a press`(surface: Surface, releases: Bool) {
    let rows = Rows()
    var page = surface.page(rows, releases: releases)

    page.hold(surface.code, surface.modifiers)
    #expect(rows.log.first == surface.once)
    #expect(rows.log.count == (releases ? 1 : surface.actsAsPresses), "\(rows.log)")
    // A repeat of a key that chose a row is typed nowhere.
    if releases {
      #expect(rows.draft.isEmpty)
    }
  }

  @Test(arguments: [true, false])
  func `Enter held on a list's row activates that row alone`(releases: Bool) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) { list(rows) }

    page.hold(.enter)
    let held = releases ? ["a"] : ["a", "b"]
    #expect(rows.log == held)
    page.tap(.enter)
    #expect(rows.log == held + [releases ? "b" : "c"])
  }

  @Test(arguments: [true, false])
  func `Enter held on a tree's leaf activates that leaf alone`(releases: Bool) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) { tree(rows) }

    page.hold(.enter)
    let held = releases ? ["a"] : ["a", "b"]
    #expect(rows.log == held)
    page.tap(.enter)
    #expect(rows.log == held + [releases ? "b" : "c"])
  }

  @Test(arguments: [RowActivation.firstPress, .secondPress])
  func `the rest of a double click on a list's row leaves the row in its place alone`(
    activation: RowActivation
  ) {
    let rows = Rows()
    var page = TimedPage { list(rows).rowActivates(on: activation) }

    page.click(row: 0)
    page.click(row: 0, after: .milliseconds(80))
    // The hand slips a cell, which starts the terminal's count of clicks again.
    page.click(column: 6, row: 0, after: .milliseconds(80))
    page.click(column: 6, row: 0, after: .milliseconds(80))
    #expect(rows.log == ["a"])

    page.click(row: 0)
    page.click(row: 0, after: .milliseconds(80))
    #expect(rows.log == ["a", "b"])
  }

  @Test(arguments: [RowActivation.firstPress, .secondPress])
  func `the rest of a double click on a tree's row leaves the row in its place alone`(
    activation: RowActivation
  ) {
    let rows = Rows()
    var page = TimedPage { tree(rows).rowActivates(on: activation) }

    page.click(row: 0)
    page.click(row: 0, after: .milliseconds(80))
    // The hand slips a cell, which starts the terminal's count of clicks again.
    page.click(column: 6, row: 0, after: .milliseconds(80))
    page.click(column: 6, row: 0, after: .milliseconds(80))
    #expect(rows.log == ["a"])

    page.click(row: 0)
    page.click(row: 0, after: .milliseconds(80))
    #expect(rows.log == ["a", "b"])
  }

  @Test
  func `quick clicks on two rows that stay are two clicks`() {
    let rows = Rows()
    var page = TimedPage {
      List(selection: Binding(get: { rows.selection }, set: { rows.selection = $0 })) {
        ForEach(rows.items, id: \.self) { Item($0) }
      }
    }

    page.click(row: 0)
    page.click(row: 1, after: .milliseconds(80))
    #expect(rows.selection == "b")
  }

  @Test(arguments: [true, false])
  func `Enter held on a picker's option chooses it and leaves the picker closed`(
    releases: Bool
  ) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) {
      picker(rows).onToggle { rows.log.append($0 ? "open" : "closed") }
    }

    page.tap(.enter)
    page.tap(.down)
    page.hold(.enter)
    #expect(rows.log == (releases ? ["open", "closed"] : ["open", "closed", "open"]))
    #expect(rows.picked == "b")
  }

  @Test(arguments: [true, false])
  func `Enter or Space held on a closed picker only opens it`(releases: Bool) {
    for code in [KeyCode.enter, .character(" ")] {
      let rows = Rows()
      var page = TimedPage(reportsReleases: releases) {
        picker(rows).onToggle { rows.log.append($0 ? "open" : "closed") }
      }

      page.hold(code)
      #expect(rows.log == (releases ? ["open"] : ["open", "closed"]))
      #expect(rows.picked == (releases ? nil : "a"))
    }
  }

  @Test(arguments: [true, false])
  func `Enter held on a radio group chooses one option`(releases: Bool) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) {
      picker(rows).onChange { rows.remove($0) }.pickerStyle(.radioGroup)
    }

    page.hold(.enter)
    let held = releases ? ["a"] : ["a", "b"]
    #expect(rows.log == held)
    page.tap(.enter)
    #expect(rows.log == held + [releases ? "b" : "c"])
  }

  @Test(arguments: [true, false])
  func `Enter held on a menu's row reaches nothing behind the menu`(releases: Bool) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) {
      VStack {
        list(rows)
        Menu("Acts", items: [MenuItem("Run") { rows.log.append("run") }])
          .open(true)
      }
    }

    page.hold(.enter)
    // The menu has closed, so a second press is the list's.
    #expect(rows.log == (releases ? ["run"] : ["run", "a"]))
  }

  @Test(arguments: [true, false])
  func `Enter held on a menu bar's row reaches nothing behind the menu`(releases: Bool) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) {
      VStack {
        MenuBar([MenuBarMenu("File", items: [MenuItem("Run") { rows.log.append("run") }])]
        )
        list(rows)
      }
    }

    page.tap(.function(10))
    page.hold(.enter)
    // The menu has closed, so a second press is the list's.
    #expect(rows.log == (releases ? ["run"] : ["run", "a"]))
  }

  @Test(arguments: [true, false])
  func `Enter held on a row of More's menu reaches nothing behind it`(releases: Bool) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) {
      VStack {
        TabBar(selection: "general") {
          for name in [
            "general", "environments", "hooks", "secrets", "access", "billing",
          ] {
            Text(name).tag(name)
          }
        }
        .keys(.digits)
        .onSelect { rows.log.append($0) }
        list(rows)
      }
    }

    page.tap(.character("0"))
    page.hold(.enter)
    #expect(rows.log.count == (releases ? 1 : 2))
    #expect(rows.items.count == (releases ? 5 : 4))
  }

  @Test
  func `a key held on a row of More's menu is no key to the view that had the focus`() {
    let held = Held()
    var page = TimedPage {
      VStack {
        KeyHolder(held: held, isPlain: true)
        TabBar(selection: "general") {
          for name in [
            "general", "environments", "hooks", "secrets", "access", "billing",
          ] {
            Text(name).tag(name)
          }
        }
        .keys(.digits)
        .onSelect { _ in }
      }
    }

    page.tap(.character("0"))
    page.hold(.enter)
    #expect(held.names.isEmpty)
    page.tap(.enter)
    #expect(held.names == ["held"])
  }

  @Test(arguments: [true, false])
  func `Enter held on a breadcrumb walks back one place`(releases: Bool) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) {
      Breadcrumb(rows.items.map { BreadcrumbItem($0, value: $0) })
        .onSelect { item in
          rows.log.append(item)
          rows.items = Array(rows.items.prefix { $0 != item } + [item])
        }
    }

    page.tap(.left)
    page.hold(.enter)
    let held = releases ? ["c"] : ["c", "b"]
    #expect(rows.log == held)
    page.tap(.left)
    page.tap(.enter)
    #expect(rows.log == held + ["a"])
  }

  @Test(arguments: [true, false])
  func `Enter or Space held on a checklist folds its phase once`(releases: Bool) {
    for code in [KeyCode.enter, .character(" ")] {
      var page = TimedPage(reportsReleases: releases) {
        ChecklistControl(phases: [
          ChecklistControlPhase(
            "p", title: "Phase", items: [ChecklistControlStep("inside", id: "i")]
          )
          .collapsed(false)
        ])
      }

      page.hold(code)
      let folded = DescriptionValue.list([.string("p")])
      #expect(page.folded == (releases ? folded : .list([])))
      page.tap(code)
      #expect(page.folded == (releases ? .list([]) : folded))
    }
  }

  @Test(arguments: [true, false])
  func `Enter held on a message's action takes it once`(releases: Bool) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) {
      Message("a") { Text("Hi.") }
        .actions([IconAct("retry")])
        .onAction { _ in rows.log.append("retry") }
    }

    page.tap(.right)
    page.hold(.enter)
    let held = releases ? 1 : 2
    #expect(rows.log == Array(repeating: "retry", count: held))
    page.tap(.enter)
    #expect(rows.log == Array(repeating: "retry", count: held + 1))
  }

  @Test(arguments: [KeyCode.enter, .delete], [true, false])
  func `a key held on an attachment's button removes one attachment`(
    code: KeyCode, releases: Bool
  ) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) {
      VStack {
        ForEach(rows.items, id: \.self) { item in
          Attachment(item).removable().onAction { _ in rows.remove(item) }
        }
      }
    }

    if code == .enter {
      page.tap(.right)
    }
    page.hold(code)
    // Enter's button is gone with its attachment, and the next one's is not focused.
    #expect(rows.log == (releases || code == .enter ? ["a"] : ["a", "b"]))
  }

  @Test(arguments: [true, false])
  func `Enter held on a search panel's row activates that row alone`(releases: Bool) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) {
      SearchPanel(
        items: rows.items.map { SearchPanelItem($0, value: $0) },
        selection: Binding(get: { rows.selection }, set: { rows.selection = $0 })
      )
      .onActivate { rows.remove($0) }
    }

    page.hold(.enter)
    let held = releases ? ["a"] : ["a", "b"]
    #expect(rows.log == held)
    page.tap(.enter)
    #expect(rows.log == held + [releases ? "b" : "c"])
  }

  @Test(arguments: [true, false])
  func `Enter held on a confirmation's answer reaches nothing behind it`(releases: Bool) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) { confirming(rows) }

    page.tap(.enter)
    page.hold(.enter)
    // The second press finds the list again.
    #expect(rows.log == (releases ? ["ask a", "a"] : ["ask a", "a", "ask b"]))
  }

  @Test(arguments: [true, false])
  func `Enter held on the row that asks does not answer the confirmation`(releases: Bool)
  {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) { confirming(rows) }

    page.hold(.enter)
    #expect(rows.log == ["ask a"])
  }

  @Test(arguments: [true, false])
  func `Enter held in a table inside a popover activates one row`(releases: Bool) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) {
      VStack(alignment: .leading, spacing: 0) {
        Overlay {
          Table(rows.items.map { Entry(id: $0) }) {
            TableColumn("Name", value: \Entry.id)
          }
          .onActivate { rows.remove($0) }
        }
        .anchored(at: .caret("draft"))
        Input(text: Binding(get: { rows.draft }, set: { rows.draft = $0 }))
          .overlayAnchor("draft")
        Spacer()
      }
    }

    page.hold(.enter)
    let held = releases ? ["a"] : ["a", "b"]
    #expect(rows.log == held)
    page.tap(.enter)
    #expect(rows.log == held + [releases ? "b" : "c"])
  }

  @Test
  func `a branch of a search panel folded and opened by two quick clicks is two clicks`()
    throws
  {
    let rows = Rows()
    var page = TimedPage {
      SearchPanel(items: [
        SearchPanelItem("fruit", value: "fruit")
          .children([SearchPanelItem("apple", value: "apple")])
      ])
      .expanded(Binding(get: { rows.open }, set: { rows.open = $0 }))
    }
    let fruit = try page.place(of: "fruit")
    let chevron = fruit.column - 2
    page.click(column: chevron, row: fruit.row)
    let apple = try page.place(of: "apple")
    page.click(column: apple.column, row: apple.row)

    page.click(column: chevron, row: fruit.row)
    #expect(rows.open.isEmpty)
    page.click(column: chevron, row: fruit.row, after: .milliseconds(150))
    #expect(rows.open == ["fruit"])
  }

  /// What a picker with a search does with its key is open: it has nothing to log.
  @Test
  func `a held Space opens a closed picker with a search once`() {
    let rows = Rows()
    func page() -> TimedPage {
      TimedPage { picker(rows).searchable() }
    }
    var tapped = page()
    let closed = tapped.screen
    tapped.tap(.character(" "))
    var held = page()
    held.hold(.character(" "))

    #expect(tapped.screen != closed)
    #expect(held.screen == tapped.screen)
  }

  @Test(arguments: [
    Surface.breadcrumbEnter, .breadcrumbSpace, .panelHighlightedAnswer,
    .panelActionsEnter,
    .panelActionsSpace,
  ])
  private func `a held key reaches no view that takes the place of what it acted on`(
    surface: Surface
  ) {
    let rows = Rows()
    let held = Held()
    let next = KeyHolder(held: held, code: surface.code, captures: true, isPlain: true)
    var page = surface.page(rows, releases: true, then: next)
    page.hold(surface.code)
    #expect(rows.log == [surface.once])
    #expect(held.names.isEmpty)
    page.tap(surface.code)
    #expect(held.names == ["held"])
  }

  @Test(arguments: [RowActivation.firstPress, .secondPress])
  func `the rest of a double click on a search panel's row leaves the next row alone`(
    activation: RowActivation
  ) throws {
    let rows = Rows()
    var page = TimedPage {
      SearchPanel(items: rows.items.map { SearchPanelItem("row \($0)", value: $0) })
        .onActivate { rows.remove($0) }
        .rowActivates(on: activation)
    }
    let place = try page.place(of: "row a")

    page.click(column: place.column, row: place.row)
    page.click(column: place.column, row: place.row, after: .milliseconds(80))
    page.click(column: place.column, row: place.row, after: .milliseconds(80))
    #expect(rows.log == ["a"])

    page.click(column: place.column, row: place.row)
    page.click(column: place.column, row: place.row, after: .milliseconds(80))
    #expect(rows.log == ["a", "b"])
  }

  @Test
  func `the rest of a double click on an attachment's button removes no other`() throws {
    let rows = Rows()
    var page = TimedPage {
      VStack {
        ForEach(rows.items, id: \.self) { item in
          Attachment(item).removable().onAction { _ in rows.remove(item) }
        }
      }
    }
    let place = try page.place(of: "×")

    page.click(column: place.column, row: place.row)
    page.click(column: place.column, row: place.row, after: .milliseconds(80))
    #expect(rows.log == ["a"])
    page.click(column: place.column, row: place.row)
    #expect(rows.log == ["a", "b"])
  }

  @Test
  func `the rest of a double click on a radio option chooses no other`() throws {
    let rows = Rows()
    var page = TimedPage {
      picker(rows).onChange { rows.remove($0) }.pickerStyle(.radioGroup)
    }
    let place = try page.place(of: "a")

    page.click(column: place.column, row: place.row)
    page.click(column: place.column, row: place.row, after: .milliseconds(80))
    #expect(rows.log == ["a"])
    page.click(column: place.column, row: place.row)
    #expect(rows.log == ["a", "b"])
  }

  @Test(arguments: [true, false])
  func `Enter held on a question answers no further than the next`(releases: Bool) {
    let rows = Rows()
    var page = TimedPage(reportsReleases: releases) {
      QuestionsControl(items: [
        QuestionsControlItem(id: "q1", prompt: "First?", choices: ["a", "b"]),
        QuestionsControlItem(id: "q2", prompt: "Second?", choices: ["a", "b"]),
        QuestionsControlItem(id: "q3", prompt: "Third?", choices: ["a", "b"]),
      ])
      .onChange { id, _ in rows.log.append("change \(id)") }
      .onAction { rows.log.append("\($0.name) \($1)") }
      .onSubmit { _ in rows.log.append("submit") }
    }

    page.hold(.enter)
    // The press picks, and a second one goes on to the next question.
    #expect(rows.log == (releases ? ["change q1"] : ["change q1", "next q1"]))
  }

  @Test
  func `a key held on a button reaches no view its press gave the keys to`() {
    let rows = Rows()
    let held = Held()
    var page = TimedPage {
      VStack {
        Button("Go") { rows.asked = "keys" }.keyboardShortcut("enter")
        if rows.asked != nil {
          KeyHolder(held: held, captures: true)
        }
      }
    }

    page.hold(.enter)
    #expect(held.names.isEmpty)
    page.tap(.enter)
    #expect(held.names == ["held"])
  }

  @Test
  func `a key held for a view without the focus reaches it once`() {
    let held = Held()
    var page = TimedPage {
      VStack {
        Button("Go") {}
        KeyHolder(held: held)
      }
    }

    page.hold(.enter)
    #expect(held.names == ["held"])
  }

  /// The view makes its own event of the key, and once it has acted leaves the focus and
  /// takes the key at every repeat.
  @Test
  func `a key that acts once stays taken when its view makes the event itself`() {
    let held = Held()
    var page = TimedPage { KeyHolder(held: held, makesEvent: true) }

    page.hold(.enter)
    #expect(held.names == ["event"])
  }
}

/// A row that asks before it goes, on the key `opener` and by a press on its button.
@MainActor private func asking(
  _ rows: Rows, confirmKey: String, opener: String = "d"
) -> some View {
  VStack {
    Button("Ask", role: .destructive) { rows.asked = "a" }.keyboardShortcut(opener)
    if let asked = rows.asked {
      Confirm("Sure?", action: "Delete", role: .destructive) {
        rows.remove(asked)
        rows.asked = nil
      }
      .keyboardShortcut(confirmKey)
      .onCancel {
        rows.log.append("cancel")
        rows.asked = nil
      }
    }
  }
}

@Suite struct `A question opened by a key or a click` {
  @Test(arguments: ["d", "y"]) @MainActor
  func `is not answered while the key that opened it is held`(_ key: String) {
    for reportsReleases in [true, false] {
      let rows = Rows()
      var page = TimedPage(reportsReleases: reportsReleases) {
        asking(rows, confirmKey: key, opener: key)
      }

      page.hold(.character(Character(key)))

      #expect(rows.log.isEmpty, "releases reported: \(reportsReleases)")
      #expect(rows.asked == "a")
    }
  }

  @Test @MainActor
  func `waits for a pause before a destructive key, where releases go unreported`() {
    let rows = Rows()
    var page = TimedPage(reportsReleases: false) { asking(rows, confirmKey: "d") }
    page.tap(.character("d"))

    // As the keyboard repeats a held key, first after its delay.
    page.key(.character("d"), [], .press, after: .milliseconds(500))
    #expect(rows.log.isEmpty)

    page.tap(.character("d"))
    #expect(rows.log == ["a"])
  }

  @Test(arguments: ["Delete", "Cancel", nil]) @MainActor
  func `takes no answer from the rest of a double click`(_ target: String?) throws {
    let rows = Rows()
    var page = TimedPage { asking(rows, confirmKey: "y") }
    page.click(row: try page.place(of: "Ask").row)
    let place =
      try target.map { try page.place(of: $0) } ?? TerminalPosition(column: 40, row: 3)

    page.click(column: place.column, row: place.row, after: .milliseconds(100))

    #expect(rows.log.isEmpty)
    #expect(rows.asked == "a")
    page.click(column: place.column, row: place.row)
    #expect(rows.log == [target == "Delete" ? "a" : "cancel"])
  }

  @Test(arguments: ["Delete", "Cancel"]) @MainActor
  func `answers steady clicks once the wait has passed since the opening click`(
    _ target: String
  ) throws {
    let rows = Rows()
    var page = TimedPage { asking(rows, confirmKey: "y") }
    page.click(row: try page.place(of: "Ask").row)
    let place = try page.place(of: target)

    // Each release takes 20 ms, so the presses are 300 ms apart.
    page.click(column: place.column, row: place.row, after: .milliseconds(280))
    #expect(rows.log.isEmpty)
    #expect(rows.asked == "a")
    page.click(column: place.column, row: place.row, after: .milliseconds(280))

    #expect(rows.log == [target == "Delete" ? "a" : "cancel"])
  }

  @Test @MainActor
  func `takes no answer from the rest of a triple click`() throws {
    let rows = Rows()
    var page = TimedPage { asking(rows, confirmKey: "y") }
    page.click(row: try page.place(of: "Ask").row)
    let place = try page.place(of: "Delete")

    for _ in 0..<2 {
      page.click(column: place.column, row: place.row, after: .milliseconds(100))
    }

    #expect(rows.log.isEmpty)
    #expect(rows.asked == "a")
  }
}
