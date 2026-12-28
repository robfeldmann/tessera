import Foundation
import TesseraCore
import TesseraHarness
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
@_spi(Kinds) import TesseraWidgets
import Testing

/// What the screens under test show, and what their views took.
private final class Model {
  var disabled: Set<String> = []
  var hidden: Set<String> = []
  var isOpen = false
  var offset = TerminalPosition(column: 0, row: 0)
  var text = ""
  /// How many more times a view uses a key it declares, by its name.
  var uses: [String: Int] = [:]
  var took: [String] = []
}

/// A view that takes focus, `rows` tall, whose rows read `name0`, `name1` and so on.
private struct Item: DescribedView {
  let name: String
  let model: Model
  var keys: [KeyPattern] = []
  var rows = 1

  var viewDescription: ViewDescription {
    ViewDescription(role: "item", label: name)
  }

  var isFocusable: Bool {
    !model.disabled.contains(name)
  }

  var declaredKeys: [KeyDeclaration] {
    keys.map { KeyDeclaration($0, label: "use", event: DescribedEvent(name: "use")) }
  }

  var body: some View {
    TesseraCore.Text(
      rows == 1 ? name : (0..<rows).map { "\(name)\($0)" }.joined(separator: "\n"))
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard let left = model.uses[name], left > 0 else {
      return .ignored
    }
    model.uses[name] = left - 1
    model.took.append(name)
    return .handled
  }
}

/// A view around `content` that takes no focus and declares `keys`.
private struct Around<Content: View>: DescribedView {
  let model: Model
  let keys: [KeyPattern]
  @ViewBuilder let content: Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "around", label: "around")
  }

  var declaredKeys: [KeyDeclaration] {
    keys.map {
      KeyDeclaration($0, label: "around", event: DescribedEvent(name: "around"))
    }
  }

  var body: some View {
    content
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    model.took.append("around")
    return .handled
  }
}

/// The owner of a modal layer, which holds `layered` while the model says it is open.
private struct Modal<Page: View, Layered: View>: DescribedView {
  let model: Model
  @ViewBuilder let page: Page
  @ViewBuilder let layered: () -> Layered

  var viewDescription: ViewDescription {
    ViewDescription(role: "owner")
  }

  var body: some View {
    page.layer(
      isOpen: model.isOpen, policy: .exclusive, placement: .screen(.center),
      closeEvent: { _ in DescribedEvent(name: "close") }, content: layered)
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .ignored
  }
}

/// A column of the views `names` names that the model does not hide.
private struct Column: View {
  let model: Model
  let names: [String]

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(names.filter { !model.hidden.contains($0) }, id: \.self) { name in
        Item(name: name, model: model)
      }
    }
  }
}

/// `before`, a group of `a`, `b` and `c`, and `after`, one below the other.
private struct Page: View {
  let model: Model

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Item(name: "before", model: model)
      Column(model: model, names: ["a", "b", "c"]).focusGroup()
      Item(name: "after", model: model)
    }
  }
}

@MainActor
private final class RootApp<Root: View>: @MainActor Application {
  private let root: @MainActor () -> Root

  var body: some View { root() }

  init(_ root: @escaping @MainActor () -> Root) {
    self.root = root
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private final class Reports {
  var texts: [String] = []
}

/// What `tessera check` says of the keys the legend lists on the screen `root` draws,
/// after each of `presses`.
@MainActor
private func unhandledLegendKeys(
  after presses: [KeyCode] = [], _ root: @escaping @MainActor () -> some View
) async throws -> [String] {
  let seen = Reports()
  var registry = ApplicationRegistry()
  registry.register("group", viewports: [.desktop]) { RootApp(root) }
  try await registry.withHeadlessHost(
    "group", at: .custom(TerminalSize(columns: 10, rows: 4))
  ) { host in
    seen.texts = Checker.run([.legendKeysHandled], on: host.projection).map(\.text)
    for code in presses {
      try await host.send(.key(Key(code: code)), queued: [])
      seen.texts += Checker.run([.legendKeysHandled], on: host.projection).map(\.text)
    }
  }
  return seen.texts
}

@MainActor
private struct Screen {
  let graph: ViewGraph
  let size: TerminalSize

  /// The name of the focused view.
  var focused: String {
    graph.diagnostics.nodes.first { $0.identity == graph.focusedIdentity }?
      .viewDescription?.label ?? "-"
  }

  /// The entries of the key legend, each with how many keys it has: `2 move`.
  var legend: [String] {
    KeyLegendEntry.entries(from: graph.keyDeclarations()).map { entry in
      "\(entry.keys.count) \(entry.label)"
    }
  }

  /// The rows of text on the screen.
  var drawn: [String] {
    var buffer = Buffer(size: size)
    var cursorPosition: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { bufferStorage in
      withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
        graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
      }
    }
    return (0..<size.rows).map { row in
      (0..<size.columns).map { column in
        if case .grapheme(let grapheme) = buffer[row, column].content {
          grapheme
        } else {
          " "
        }
      }
      .joined()
      .trimmingCharacters(in: .whitespaces)
    }
  }

  /// The first word of each row, without the scroll view's indicator.
  var firstWords: [String] {
    drawn.map { row in String(row.prefix { $0 != " " }) }
  }

  init<Root: View>(
    columns: Int = 20, rows: Int = 8, @ViewBuilder _ root: @escaping () -> Root
  ) {
    size = TerminalSize(columns: columns, rows: rows)
    graph = ViewGraph(root: root, size: size)
    graph.layoutIfNeeded()
  }

  func identity(_ name: String) throws -> NodeIdentity {
    try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.label == name }?.identity)
  }

  /// Makes `change` in a step of its own, as a host does.
  func step(_ change: () -> Void) {
    graph.beginStep()
    change()
    graph.update()
    graph.layoutIfNeeded()
  }

  /// Sends `event` in a step of its own and answers the name of the view focused then.
  @discardableResult
  func send(_ event: InputEvent) -> String {
    step { _ = graph.dispatch(event) }
    return focused
  }

  @discardableResult
  func press(_ code: KeyCode, _ modifiers: Modifiers = []) -> String {
    send(.key(Key(code: code, modifiers: modifiers)))
  }

  /// The views focused after each of `codes`, pressed one after the other.
  @discardableResult
  func press(each codes: [KeyCode]) -> [String] {
    codes.map { press($0) }
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct FocusGroupTests {
  // MARK: - Tab

  @Test
  func `a group is one Tab stop, entered at the end Tab comes from`() {
    let forward = Screen { Page(model: Model()) }
    #expect(forward.press(each: [.tab, .tab, .tab]) == ["a", "after", "before"])

    let back = Screen { Page(model: Model()) }
    #expect(back.press(.tab, .shift) == "after")
    #expect(back.press(.tab, .shift) == "c")
    #expect(back.press(.tab, .shift) == "before")
  }

  @Test
  func `Tab and Shift-Tab come back to the view last focused in the group`() {
    let screen = Screen { Page(model: Model()) }
    #expect(screen.press(each: [.tab, .down, .tab]) == ["a", "b", "after"])
    #expect(screen.press(.tab, .shift) == "b")
    #expect(screen.press(.tab, .shift) == "before")
    #expect(screen.press(.tab) == "b")
  }

  @Test
  func `a view focused by a click or by the program is remembered`() throws {
    let clicked = Screen { Page(model: Model()) }
    let onC = TerminalPosition(column: 0, row: 3)
    #expect(clicked.send(.mouse(MouseEvent(kind: .press(.left), position: onC))) == "c")
    #expect(clicked.press(each: [.tab, .tab, .tab]) == ["after", "before", "c"])

    let program = Screen { Page(model: Model()) }
    let b = try program.identity("b")
    program.step { _ = program.graph.focus(b) }
    #expect(program.press(each: [.tab, .tab, .tab]) == ["after", "before", "b"])
  }

  @Test
  func `a group with nothing that takes focus is no stop`() {
    let model = Model()
    model.disabled = ["a", "b", "c"]
    let screen = Screen { Page(model: model) }
    #expect(screen.press(each: [.tab, .tab]) == ["after", "before"])
  }

  @Test
  func `a group alone on the screen keeps focus where Tab finds it`() {
    let model = Model()
    let screen = Screen { Column(model: model, names: ["a", "b"]).focusGroup() }
    #expect(screen.press(each: [.down, .tab]) == ["b", "b"])
  }

  // MARK: - Arrows

  @Test
  func `the arrows along a column or a row move, and those across it go on`() {
    let model = Model()
    let across: [KeyPattern] = [KeyPattern(.left), KeyPattern(.right)]
    let column = Screen {
      Around(model: model, keys: across) {
        Column(model: model, names: ["a", "b"]).focusGroup()
      }
    }
    #expect(column.press(each: [.right, .down, .left, .up]) == ["a", "b", "b", "a"])
    #expect(model.took == ["around", "around"])

    let row = Screen {
      HStack(spacing: 1) {
        Item(name: "a", model: model)
        Item(name: "b", model: model)
      }
      .focusGroup()
    }
    #expect(row.press(each: [.down, .right, .up, .left]) == ["a", "b", "b", "a"])
  }

  @Test
  func `in several rows and columns all four arrows follow the order of Tab`() {
    let model = Model()
    let screen = Screen {
      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 1) {
          Item(name: "a", model: model)
          Item(name: "b", model: model)
        }
        HStack(spacing: 1) {
          Item(name: "c", model: model)
          Item(name: "d", model: model)
        }
      }
      .focusGroup()
    }
    #expect(screen.press(each: [.right, .right, .down]) == ["b", "c", "d"])
    #expect(screen.press(each: [.left, .up, .left]) == ["c", "b", "a"])
  }

  @Test
  func `the focused view and the views in the group come before the group`() {
    let model = Model()
    model.uses = ["a": 2]
    let screen = Screen {
      VStack(spacing: 0) {
        Item(name: "a", model: model, keys: [KeyPattern(.down)])
        Item(name: "b", model: model)
      }
      .focusGroup()
    }
    #expect(screen.press(each: [.down, .down, .down]) == ["a", "a", "b"])
    #expect(model.took == ["a", "a"])
  }

  @Test
  func `an arrow at an end of the group goes on to the views around it`() {
    let model = Model()
    let screen = Screen {
      Around(model: model, keys: [KeyPattern(.up), KeyPattern(.down)]) {
        Column(model: model, names: ["a", "b"]).focusGroup()
      }
    }
    #expect(screen.press(.up) == "a")
    #expect(model.took == ["around"])
    #expect(screen.press(.down) == "b")
    #expect(model.took == ["around"])
    #expect(screen.press(.down) == "b")
    #expect(model.took == ["around", "around"])
  }

  @Test
  func `the letters follow the arrows, after every view that declares them`() {
    let model = Model()
    let screen = Screen {
      Column(model: model, names: ["a", "b"]).focusGroup()
    }
    #expect(screen.press(each: [.character("j"), .character("k")]) == ["b", "a"])
    #expect(screen.press(each: [.character("l"), .character("h")]) == ["a", "a"])

    let declared = Screen {
      VStack(spacing: 0) {
        Column(model: model, names: ["a", "b"]).focusGroup()
        Around(model: model, keys: [KeyPattern(.character("j"))]) {
          TesseraCore.Text("legend")
        }
      }
    }
    #expect(declared.press(.character("j")) == "a")
    #expect(model.took == ["around"])
  }

  @Test
  func `a letter in a text field stays in it and an arrow it has no use for leaves`() {
    let model = Model()
    let screen = Screen {
      VStack(spacing: 0) {
        Input("text")
        Item(name: "b", model: model)
      }
      .focusGroup()
    }
    let field = screen.focused
    #expect(screen.press(each: [.character("j"), .left]) == [field, field])
    #expect(screen.press(.down) == "b")
    #expect(screen.press(.character("k")) == field)
  }

  @Test
  func `an arrow that moved focus is told apart from Tab`() {
    let screen = Screen { Page(model: Model()) }
    screen.press(.tab)
    screen.press(.down)
    #expect(screen.graph.focusChangesThisStep.map(\.cause) == [.arrow])
  }

  @Test
  func `without a group no arrow or letter moves focus`() {
    let model = Model()
    let screen = Screen { Column(model: model, names: ["a", "b"]) }
    #expect(screen.press(each: [.down, .right, .character("j")]) == ["a", "a", "a"])
  }

  // MARK: - Views that come and go

  @Test
  func `the nearest neighbor stands in for a remembered view that is gone or disabled`() {
    for change in [\Model.hidden, \Model.disabled] {
      let model = Model()
      let screen = Screen { Page(model: model) }
      #expect(screen.press(each: [.tab, .down, .tab]) == ["a", "b", "after"])
      screen.step { model[keyPath: change] = ["b"] }
      #expect(screen.press(.tab, .shift) == "c")
      screen.press(.tab)
      screen.step { model[keyPath: change] = ["b", "c"] }
      #expect(screen.press(.tab, .shift) == "a")
    }
  }

  @Test
  func `the first view is entered when every view the group knew is gone`() {
    let model = Model()
    model.hidden = ["x", "y"]
    let screen = Screen {
      VStack(spacing: 0) {
        Item(name: "before", model: model)
        Column(model: model, names: ["a", "b", "x", "y"]).focusGroup()
      }
    }
    #expect(screen.press(each: [.tab, .down, .tab]) == ["a", "b", "before"])
    screen.step { model.hidden = ["a", "b"] }
    #expect(screen.press(.tab) == "x")
  }

  @Test
  func `focus stays in the group when its view is removed and with it on an insertion`() {
    let model = Model()
    model.hidden = ["a"]
    let screen = Screen { Page(model: model) }
    #expect(screen.press(.tab) == "b")
    screen.step { model.hidden = [] }
    #expect(screen.focused == "b")
    #expect(screen.press(.up) == "a")
    #expect(screen.press(.down) == "b")
    screen.step { model.hidden = ["b"] }
    #expect(screen.focused == "c")
    screen.step { model.hidden = ["b", "c"] }
    #expect(screen.focused == "a")
  }

  // MARK: - Scrolling

  @Test
  func `a view an arrow reaches is brought into sight in its scroll view`() {
    let model = Model()
    let names = (0..<9).map { "m\($0)" }
    let screen = Screen(rows: 3) {
      ScrollView { Column(model: model, names: names).focusGroup() }
    }
    for name in names.dropFirst() {
      #expect(screen.press(.down) == name)
      #expect(screen.drawn.contains { $0.hasPrefix(name) })
    }
    for name in names.dropLast().reversed() {
      #expect(screen.press(.up) == name)
      #expect(screen.drawn.contains { $0.hasPrefix(name) })
    }
  }

  @Test
  func `every row of a view taller than the scroll view shows before focus leaves it`() {
    let model = Model()
    let screen = Screen(rows: 4) {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Item(name: "a", model: model)
          Item(name: "t", model: model, rows: 9)
          Item(name: "z", model: model)
        }
        .focusGroup()
      }
    }
    let rows = (0..<9).map { "t\($0)" }
    func read(_ code: KeyCode) -> Set<String> {
      var seen: Set<String> = []
      for _ in 0..<20 where screen.focused == "t" {
        seen.formUnion(screen.drawn.map { String($0.prefix(2)) })
        screen.press(code)
      }
      return seen
    }

    #expect(screen.press(.down) == "t")
    #expect(screen.drawn.first?.hasPrefix("t0") == true)
    #expect(read(.down).isSuperset(of: rows))
    #expect(screen.focused == "z")

    #expect(screen.press(.up) == "t")
    #expect(screen.drawn.contains { $0.hasPrefix("t8") })
    #expect(!screen.drawn.contains { $0.hasPrefix("t0") })
    #expect(read(.up).isSuperset(of: rows))
    #expect(screen.focused == "a")
  }

  @Test
  func `every row between two views shows before focus goes on to the next`() {
    let model = Model()
    let screen = Screen(rows: 10) {
      ScrollView {
        VStack(alignment: .leading, spacing: 0) {
          Item(name: "a", model: model)
          TesseraCore.Text((0..<30).map { "text\($0)." }.joined(separator: "\n"))
          Item(name: "z", model: model)
        }
        .focusGroup()
      }
    }
    let rows = (0..<30).map { "text\($0)." }
    func read(_ code: KeyCode, from name: String) -> Set<String> {
      var seen = Set(screen.firstWords)
      for _ in 0..<40 where screen.focused == name {
        screen.press(code)
        seen.formUnion(screen.firstWords)
      }
      return seen
    }

    #expect(read(.down, from: "a").isSuperset(of: rows))
    #expect(screen.focused == "z")
    #expect(read(.up, from: "z").isSuperset(of: rows))
    #expect(screen.focused == "a")
  }

  @Test
  func `from a view scrolled out of sight an arrow goes to what is in sight`() {
    let model = Model()
    let names = (0..<40).map { "m\($0)." }
    let screen = Screen(rows: 6) {
      ScrollView { Column(model: model, names: names).focusGroup() }
    }
    screen.press(each: [.pageDown, .pageDown])
    #expect(screen.focused == "m0.")
    let seen = screen.firstWords
    #expect(!seen.contains("m0."))

    #expect(screen.press(.down) == seen.first)
    #expect(screen.firstWords == seen)

    screen.press(.home)
    #expect(screen.focused == seen.first)
    let top = screen.firstWords
    #expect(screen.press(.up) == top.last)
    #expect(screen.firstWords == top)
  }

  @Test
  func `Tab into a group it does not know keeps a scrolled view where it stands`() {
    for (modifiers, expected) in [(Modifiers(), "m2."), (.shift, "m4.")] {
      let model = Model()
      model.offset = TerminalPosition(column: 0, row: 2)
      let names = (0..<9).map { "m\($0)." }
      let screen = Screen(rows: 4) {
        VStack(alignment: .leading, spacing: 0) {
          ScrollView(
            offset: Binding(get: { model.offset }, set: { model.offset = $0 })
          ) {
            Column(model: model, names: names).focusGroup()
          }
          .frame(height: 3)
          Item(name: "composer", model: model).prefersDefaultFocus()
        }
      }
      let seen = screen.firstWords
      #expect(screen.focused == "composer")
      #expect(screen.press(.tab, modifiers) == expected)
      #expect(screen.firstWords == seen)
    }
  }

  @Test
  func `a tall view in part in sight stays as it stands when focus comes from afar`() {
    let model = Model()
    model.offset = TerminalPosition(column: 0, row: 8)
    let screen = Screen(rows: 5) {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(
          offset: Binding(get: { model.offset }, set: { model.offset = $0 })
        ) {
          VStack(alignment: .leading, spacing: 0) {
            Item(name: "a", model: model)
            Item(name: "t", model: model, rows: 9)
            TesseraCore.Text("one\ntwo")
          }
          .focusGroup()
        }
        .frame(height: 4)
        Item(name: "composer", model: model).prefersDefaultFocus()
      }
    }
    #expect(screen.press(.tab) == "t")
    #expect(model.offset.row == 8)

    screen.press(.home)
    screen.press(each: [.up, .up, .up, .up])
    #expect(screen.focused == "a")
    screen.step { model.offset = TerminalPosition(column: 0, row: 8) }
    #expect(screen.press(.down) == "t")
    #expect(model.offset.row == 8)
  }

  @Test(arguments: [0, 9])
  func `j and k do in a scrolled conversation what the arrows do`(plainRows: Int) {
    func conversation(_ model: Model) -> Screen {
      model.offset = TerminalPosition(column: 0, row: 0)
      return Screen(rows: 6) {
        ScrollView(
          offset: Binding(get: { model.offset }, set: { model.offset = $0 })
        ) {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(0..<plainRows), id: \.self) { TesseraCore.Text("before\($0)") }
            Column(model: model, names: (0..<12).map { "m\($0)" }).focusGroup()
            ForEach(Array(0..<plainRows), id: \.self) { TesseraCore.Text("after\($0)") }
          }
        }
      }
    }
    let byArrow = Model()
    let byLetter = Model()
    let arrows = conversation(byArrow)
    let letters = conversation(byLetter)
    #expect(arrows.focused == (plainRows == 0 ? "m0" : "-"))
    var rows: Set<Int> = []
    let keys: [(KeyCode, KeyCode)] = [
      (.down, .character("j")), (.up, .character("k")),
    ]
    for (arrow, letter) in keys {
      for press in 0..<40 {
        arrows.press(arrow)
        letters.press(letter)
        rows.insert(byArrow.offset.row)
        #expect(letters.focused == arrows.focused, "\(letter) \(press)")
        #expect(byLetter.offset == byArrow.offset, "\(letter) \(press)")
      }
    }
    #expect(rows == Set(0...(plainRows * 2 + 12 - 6)))
  }

  @Test
  func `a letter the program binds is the program's before a group or scroll view`() {
    let model = Model()
    let screen = Screen(rows: 3) {
      ScrollView {
        Column(model: model, names: ["a", "b", "c", "d", "e"]).focusGroup()
      }
      .keyBinding("j", label: "join") { model.took.append("join") }
    }
    #expect(screen.press(.character("j")) == "a")
    #expect(model.took == ["join"])
  }

  // MARK: - Held keys

  @Test
  func `the repeats of a letter that moved focus are not typed into a field`() {
    let model = Model()
    let screen = Screen {
      VStack(alignment: .leading, spacing: 0) {
        Item(name: "a", model: model)
        Input(Binding(get: { model.text }, set: { model.text = $0 }))
      }
      .focusGroup()
    }
    let j = KeyCode.character("j")
    screen.press(j)
    screen.send(.key(Key(code: j, kind: .repeat)))
    #expect(model.text.isEmpty)

    screen.send(.key(Key(code: j, kind: .release)))
    screen.press(j)
    screen.send(.key(Key(code: j, kind: .repeat)))
    #expect(model.text == "jj")
  }

  @Test
  func `a held letter that comes as text again is not typed into a field`() {
    let model = Model()
    let screen = Screen {
      VStack(alignment: .leading, spacing: 0) {
        Item(name: "a", model: model)
        Input(Binding(get: { model.text }, set: { model.text = $0 }))
      }
      .focusGroup()
    }
    let j = KeyCode.character("j")
    screen.send(.key(Key(code: .enter, kind: .release)))
    screen.press(each: [j, j, j])
    #expect(model.text.isEmpty)
  }

  @Test
  func `a letter that comes as text after a pause is typed though its release was lost`()
    async throws
  {
    let model = Model()
    var registry = ApplicationRegistry()
    registry.register("group", viewports: [.desktop]) {
      RootApp {
        VStack(alignment: .leading, spacing: 0) {
          Item(name: "a", model: model)
          Input(Binding(get: { model.text }, set: { model.text = $0 }))
        }
        .focusGroup()
      }
    }
    try await registry.withHeadlessHost("group", at: .desktop) { host in
      try await host.send(.key(Key(code: .enter, kind: .release)), queued: [])
      let presses = [
        (100, ""), (1_100, ""), (1_130, ""), (1_330, ""), (1_531, "j"), (1_731, "jj"),
      ]
      for (time, text) in presses {
        try await host.send(
          .key(Key(code: .character("j"))), at: .milliseconds(time), queued: [],
          queuedAt: [], advancesClock: true)
        #expect(model.text == text, "at \(time) ms")
      }
    }
  }

  @Test
  func `a held arrow goes on through a field`() {
    let model = Model()
    let screen = Screen {
      VStack(alignment: .leading, spacing: 0) {
        Item(name: "a", model: model)
        Input("text")
        Item(name: "b", model: model)
      }
      .focusGroup()
    }
    screen.press(.down)
    #expect(screen.send(.key(Key(code: .down, kind: .repeat))) == "b")
  }

  // MARK: - Key legend

  @Test
  func `the legend lists the arrows that move focus after the focused view's keys`() {
    let model = Model()
    let screen = Screen {
      Around(model: model, keys: [KeyPattern(.enter)]) {
        VStack(alignment: .leading, spacing: 0) {
          Item(name: "a", model: model, keys: [KeyPattern(.character("x"))])
          Item(name: "b", model: model)
          Item(name: "c", model: model)
        }
        .focusGroup()
      }
    }
    #expect(screen.legend == ["1 use", "1 move", "1 around"])
    screen.press(.down)
    #expect(screen.legend == ["2 move", "1 around"])
  }

  @Test
  func `the legend lists no arrow for a view that does not get it`() async throws {
    let model = Model()
    let row = try await unhandledLegendKeys(after: [.right, .right, .right]) {
      ScrollView(.horizontal) {
        HStack(spacing: 1) {
          ForEach(["one", "two", "three", "four"], id: \.self) { name in
            Item(name: name, model: model)
          }
        }
        .focusGroup()
      }
    }
    #expect(row.isEmpty)

    let around = try await unhandledLegendKeys(after: [.down, .up]) {
      Around(model: model, keys: [KeyPattern(.up), KeyPattern(.down)]) {
        Column(model: model, names: ["a", "b"]).focusGroup()
      }
    }
    #expect(around.isEmpty)

    let program = try await unhandledLegendKeys(after: [.down, .up]) {
      Column(model: model, names: ["a", "b"]).focusGroup()
        .keyBinding("down", label: "lower") {}
    }
    #expect(program.isEmpty)
  }

  @Test
  func `each arrow the legend lists for a group moves focus or scrolls`() {
    var listed: [KeyCode] = []
    for path in [[], [.down], [.down, .down], [.right, .down, .down]] as [[KeyCode]] {
      for arrow in [KeyCode.up, .down, .left, .right] {
        let model = Model()
        model.offset = TerminalPosition(column: 0, row: 0)
        let screen = Screen(rows: 4) {
          ScrollView(
            offset: Binding(get: { model.offset }, set: { model.offset = $0 })
          ) {
            HStack(spacing: 1) {
              VStack(alignment: .leading, spacing: 0) {
                Item(name: "a", model: model)
                TesseraCore.Text("one\ntwo\nthree\nfour\nfive")
                Item(name: "b", model: model)
              }
              .focusGroup()
              Column(model: model, names: ["x", "y"]).focusGroup()
            }
            .focusGroup()
          }
        }
        screen.press(each: path)
        let isListed = screen.graph.keyDeclarations().contains {
          $0.stage == .focusMove && $0.declaration.key == KeyPattern(arrow)
        }
        guard isListed else {
          continue
        }
        listed.append(arrow)
        let focused = screen.focused
        let offset = model.offset
        screen.press(arrow)
        #expect(
          screen.focused != focused || model.offset != offset, "\(arrow) after \(path)")
      }
    }
    #expect([.up, .down, .left, .right].allSatisfy(listed.contains))
  }

  @Test
  func `a narrow legend gives up the arrows before Tab and the way out`() {
    let model = Model()
    func legend(columns: Int) -> String {
      Screen(columns: columns) {
        VStack(alignment: .leading, spacing: 0) {
          KeyLegend()
          Column(model: model, names: ["a", "b"]).focusGroup()
          Item(name: "after", model: model).tabStopName("after")
        }
        .keyBinding("q", label: "quit") {}
      }
      .drawn[0]
    }
    #expect(legend(columns: 40) == "↓ move · ⇥ after · q quit")
    #expect(!legend(columns: 20).contains("move"))
    #expect(legend(columns: 20).contains("⇥ after"))
    #expect(legend(columns: 20).contains("q quit"))
  }

  @Test
  func `the last view of a group lists the arrow that scrolls the rest of it`() {
    let model = Model()
    let screen = Screen(rows: 2) {
      ScrollView(offset: Binding(get: { model.offset }, set: { model.offset = $0 })) {
        VStack(alignment: .leading, spacing: 0) {
          Item(name: "a", model: model)
          Item(name: "b", model: model, rows: 3)
          TesseraCore.Text("end")
        }
        .focusGroup()
      }
    }
    screen.press(.down)

    #expect(screen.focused == "b")
    #expect(screen.legend.contains("2 move"), "\(screen.legend)")

    let offset = model.offset
    screen.press(.down)

    #expect(model.offset.row > offset.row)
    #expect(screen.focused == "b")
    // All of it shows: Down would only scroll past it, to what is below.
    #expect(screen.legend.contains("1 move"), "\(screen.legend)")
  }

  // MARK: - Nested groups and layers

  @Test
  func `a group in a group is one of its views, and one stop with it`() {
    let model = Model()
    let screen = Screen {
      VStack(alignment: .leading, spacing: 0) {
        VStack(alignment: .leading, spacing: 0) {
          Item(name: "a", model: model)
          HStack(spacing: 1) {
            Item(name: "x", model: model)
            Item(name: "y", model: model)
          }
          .focusGroup()
          Item(name: "b", model: model)
        }
        .focusGroup()
        Item(name: "after", model: model)
      }
    }
    #expect(screen.press(each: [.down, .right, .right]) == ["x", "y", "y"])
    #expect(screen.press(each: [.down, .up]) == ["b", "y"])
    #expect(screen.press(each: [.up, .down]) == ["a", "y"])
    #expect(screen.press(each: [.tab, .tab]) == ["after", "y"])
  }

  @Test
  func `a group in a group along the same axis is passed view by view`() {
    let model = Model()
    let screen = Screen {
      VStack(spacing: 0) {
        Item(name: "a", model: model)
        Column(model: model, names: ["x", "y"]).focusGroup()
        Item(name: "b", model: model)
      }
      .focusGroup()
    }
    #expect(screen.press(each: [.down, .down, .down]) == ["x", "y", "b"])
    #expect(screen.press(each: [.up, .up, .up]) == ["y", "x", "a"])
  }

  @Test
  func `a modal opened in a group keeps its keys and gives focus back to its view`() {
    let model = Model()
    let screen = Screen {
      VStack(spacing: 0) {
        Item(name: "before", model: model)
        VStack(spacing: 0) {
          Item(name: "a", model: model)
          Modal(model: model) {
            Item(name: "b", model: model)
          } layered: {
            Column(model: model, names: ["yes", "no"])
          }
        }
        .focusGroup()
      }
    }
    #expect(screen.press(each: [.tab, .down]) == ["a", "b"])
    screen.step { model.isOpen = true }
    #expect(screen.press(each: [.down, .tab, .tab]) == ["yes", "no", "yes"])
    screen.step { model.isOpen = false }
    #expect(screen.focused == "b")
    #expect(screen.press(each: [.tab, .tab]) == ["before", "b"])
  }

  @Test
  func `a group in a modal over a group has the arrows to itself`() {
    let model = Model()
    let screen = Screen {
      Modal(model: model) {
        Column(model: model, names: ["a", "b"]).focusGroup()
      } layered: {
        Column(model: model, names: ["yes", "no"]).focusGroup()
      }
    }
    #expect(screen.press(.down) == "b")
    screen.step { model.isOpen = true }
    #expect(screen.press(each: [.down, .down, .up]) == ["no", "no", "yes"])
    screen.step { model.isOpen = false }
    #expect(screen.focused == "b")
    #expect(screen.press(.up) == "a")
  }

  @Test
  func `an open popover keeps the arrows and h j k l from moving the group`() {
    let model = Model()
    let screen = Screen(columns: 40, rows: 12) {
      VStack(alignment: .leading, spacing: 0) {
        TesseraCore.Text("\n\n\n\n\n")
        HStack(spacing: 1) {
          Item(name: "a", model: model)
          Checklist(
            mode: .hud,
            phases: [
              ChecklistPhase(
                "p", items: [ChecklistItem("one", id: "one", status: .active)])
            ])
        }
        Item(name: "b", model: model)
      }
      .focusGroup()
    }
    let capsule = screen.press(.right)
    let keys: [KeyCode] = [.down, .up, .left, .right]
    let letters: [KeyCode] = "jkhl".map { KeyCode.character($0) }

    screen.press(.enter)
    #expect(screen.drawn.contains { $0.contains("one") && $0.contains("│") })
    #expect(screen.press(each: keys + letters) == Array(repeating: capsule, count: 8))

    screen.press(.escape)
    #expect(
      screen.press(each: [.down, .up, .right, .left])
        == ["b", capsule, "b", capsule])
    #expect(screen.press(each: [letters[0], letters[1]]) == ["b", capsule])
    #expect(screen.press(each: [letters[3], letters[2]]) == ["b", capsule])
  }

  @Test
  func `a neighbor in the group has focus when its view is gone as a modal closes`() {
    let model = Model()
    let screen = Screen {
      Modal(model: model) {
        Page(model: model)
      } layered: {
        Item(name: "yes", model: model)
      }
    }
    #expect(screen.press(each: [.tab, .down]) == ["a", "b"])
    screen.step { model.isOpen = true }
    screen.step { model.hidden = ["b"] }
    #expect(screen.focused == "yes")
    screen.step { model.isOpen = false }
    #expect(screen.focused == "c")
  }
}
