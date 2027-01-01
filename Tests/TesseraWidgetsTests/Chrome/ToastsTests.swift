@_spi(Kinds) import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// A row that takes focus.
private struct Field: InteractiveKind {
  static var role: String { "field-row" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] {
    []
  }

  var takesFocus: Bool { true }

  var body: some View {
    TextRows("field: a row as wide as the window is")
  }
}

/// A page with a field, the view that has the toasts and the key legend at the top, and a
/// field and a button along the bottom, where the toasts lie.
private final class NotingApp: Application {
  var toasts = Toasts()
  /// How many views have the toasts.
  var views = 1
  var isAsking = false
  var bindsUndo = false
  var pressed = 0
  /// What ended, as the toasts' closures say it.
  var log: [String] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Field()
      ForEach(Array(0..<views), id: \.self) { [toasts] _ in
        TextRows("a view with the toasts").toasts(toasts)
      }
      KeyLegend()
      Spacer()
      Field()
      Button("A button along the bottom row") { [self] in pressed += 1 }
      if isAsking {
        Overlay("Remove it?", size: .sm) { TextRows("There is no way back.") }.modal()
      }
    }
    .keyBinding("ctrl", "u", label: "page", isEnabled: bindsUndo) { [self] in
      log.append("page")
    }
  }

  func apply(_ event: InputEvent) {}

  /// Shows a toast that logs why it ended, with a button that logs its press.
  @discardableResult
  func show(
    _ text: String, id: Toasts.ID? = nil, duration: Duration? = .seconds(1),
    button: String? = nil, chord: [String] = ["ctrl", "u"], isEnabled: Bool = true
  ) -> Toasts.ID {
    toasts.show(
      text, id: id, duration: duration,
      action: button.map { button in
        { [weak self] in
          Button(button) { self?.log.append(button) }
            .keyboardShortcut(chord).disabled(!isEnabled)
        }
      }
    ) { [weak self] in self?.log.append("\(text) \($0)") }
  }

  func takeLog() -> [String] {
    defer { log = [] }
    return log
  }
}

/// The app on a window of 40 by 24, brought up to date as a host does it.
@MainActor
private final class Page {
  let app: NotingApp
  let graph: ViewGraph
  private let rows: Int

  /// The messages in sight, from the top.
  var messages: [String] {
    text.split(separator: "\n").compactMap { row in
      let mark = row.drop { $0 != "✔" }
      return mark.isEmpty ? nil : String(mark.dropFirst(2).prefix { $0 != " " })
    }
  }

  var text: String {
    drawnText(of: graph, columns: 40, rows: rows)
  }

  convenience init(_ app: NotingApp = NotingApp()) {
    self.init(app) { app.body }
  }

  /// `root` in place of the app's own page.
  init<Root: View>(
    _ app: NotingApp, rows: Int = 24, @ViewBuilder root: @escaping () -> Root
  ) {
    self.app = app
    self.rows = rows
    graph = ViewGraph(root: root, size: TerminalSize(columns: 40, rows: rows))
    settle()
  }

  /// Answers the wakes there are, and those that come of it.
  func settle() {
    graph.layoutIfNeeded()
    for _ in 0..<5 where graph.wakeSignal.isOwed {
      graph.update()
      graph.layoutIfNeeded()
    }
    #expect(!graph.wakeSignal.isOwed)
  }

  /// Changes what the page holds, which takes an update of its own.
  func change(_ change: (NotingApp) -> Void) {
    change(app)
    graph.update()
    settle()
  }

  func pass(to milliseconds: Int) {
    graph.advance(to: .milliseconds(milliseconds))
    settle()
  }

  func send(_ events: InputEvent...) {
    for event in events {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      settle()
    }
  }

  func chord(_ letter: Character) {
    send(.key(Key(code: .character(letter), modifiers: .control)))
  }

  /// A press and a release on the first cell of the last row that shows `text`.
  func click(on text: String) throws {
    let rows = self.text.split(separator: "\n", omittingEmptySubsequences: false)
    let row = try #require(rows.lastIndex { $0.contains(text) })
    let range = try #require(rows[row].firstRange(of: text))
    let position = TerminalPosition(
      column: rows[row].distance(from: rows[row].startIndex, to: range.lowerBound),
      row: row)
    send(
      .mouse(MouseEvent(kind: .press(.left), position: position)),
      .mouse(MouseEvent(kind: .release(.left), position: position)))
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ToastsTests {
  private let page = Page()

  private var app: NotingApp { page.app }

  // MARK: Places

  @Test
  func `three toasts stack, the newest at the bottom, and the rest wait in order`() {
    for name in ["a", "b", "c", "d", "e"] {
      app.show(name)
    }
    page.settle()

    #expect(page.messages == ["a", "b", "c"])
    #expect(app.toasts.current.map(\.text) == ["a", "b", "c"])
    #expect(app.toasts.waiting.map(\.text) == ["d", "e"])
  }

  @Test
  func `a waiting toast takes the place of one that leaves, with its whole time`() {
    app.show("a", duration: .milliseconds(500))
    app.show("b", duration: nil)
    app.show("c", duration: nil)
    app.show("d", duration: .milliseconds(700))
    page.settle()

    page.pass(to: 500)
    #expect(page.messages == ["b", "c", "d"])
    page.pass(to: 1_199)
    #expect(page.messages == ["b", "c", "d"])
    page.pass(to: 1_200)
    #expect(page.messages == ["b", "c"])
    #expect(app.log == ["a expired", "d expired"])
    #expect(page.graph.nextTick == nil)
  }

  @Test
  func `toasts that never leave hold their places until one is closed`() {
    let first = app.show("a", duration: nil)
    app.show("b", duration: nil)
    app.show("c", duration: nil)
    app.show("d")
    page.settle()
    page.pass(to: 60_000)
    #expect(page.messages == ["a", "b", "c"])
    #expect(page.graph.nextTick == nil)

    app.toasts.close(first)
    page.settle()

    #expect(page.messages == ["b", "c", "d"])
  }

  // MARK: Time

  @Test(
    arguments: [
      (.success, false, 2_200), (.info, false, 5_200), (.error, false, 5_200),
      (.success, true, 10_000), (.error, true, 10_000),
    ] as [(Tone, Bool, Int)])
  func `a toast without a duration stays as long as its tone and button give it`(
    tone: Tone, hasButton: Bool, life: Int
  ) {
    app.toasts.show("a", tone: tone, action: hasButton ? { Button("Undo") {} } : nil)
    page.settle()

    #expect(app.toasts.current.first?.duration == .milliseconds(life))
    #expect(page.graph.nextTick == .milliseconds(life))
    page.pass(to: life - 1)
    #expect(app.toasts.current.count == 1)
    page.pass(to: life)
    #expect(app.toasts.current.isEmpty)
    #expect(page.graph.openLayers.isEmpty)
    #expect(page.graph.nextTick == nil)
  }

  @Test(arguments: [100, 60_000])
  func `a toast stays for exactly the duration it is given`(milliseconds: Int) {
    app.show("a", duration: .milliseconds(milliseconds), button: "Undo")
    page.settle()

    page.pass(to: milliseconds - 1)
    #expect(app.toasts.current.count == 1)
    page.pass(to: milliseconds)

    #expect(app.toasts.current.isEmpty)
  }

  @Test(arguments: [0, -5])
  func `a toast with no time is in one frame and expires on a page at rest`(
    milliseconds: Int
  ) throws {
    app.show("a", duration: .milliseconds(milliseconds))
    page.settle()
    #expect(page.messages == ["a"])

    let due = try #require(page.graph.nextTick)
    page.graph.advance(to: due)
    page.settle()

    #expect(page.messages.isEmpty)
    #expect(app.log == ["a expired"])
    #expect(page.graph.nextTick == nil)
  }

  @Test
  func `a toast there was no room for keeps its whole time`() {
    let app = NotingApp()
    let page = Page(app, rows: 5) { TextRows("page").toasts(app.toasts) }
    for name in ["a", "b", "c"] {
      app.show(name)
    }
    page.settle()
    #expect(!page.text.contains("✔ a"))

    page.pass(to: 1_000)
    #expect(app.takeLog() == ["b expired", "c expired"])
    #expect(page.text.contains("✔ a"))
    page.pass(to: 1_999)
    #expect(app.log.isEmpty)
    page.pass(to: 2_000)

    #expect(app.log == ["a expired"])
  }

  // MARK: How a toast ends

  @Test
  func `each way of ending tells the toast once, and names itself`() throws {
    app.show("time", duration: .milliseconds(100))
    page.settle()
    page.pass(to: 100)
    #expect(app.takeLog() == ["time expired"])

    app.show("press")
    page.settle()
    try page.click(on: "press")
    #expect(app.takeLog() == ["press closed"])

    app.show("program", id: "program")
    page.settle()
    app.toasts.close("program")
    app.toasts.close("program")
    page.settle()
    #expect(app.takeLog() == ["program closed"])

    app.show("button", button: "Undo")
    page.settle()
    try page.click(on: "Undo")
    #expect(app.takeLog() == ["Undo", "button action"])

    app.show("old", id: "one")
    app.show("new", id: "one")
    page.settle()
    #expect(app.takeLog() == ["old replaced"])

    page.pass(to: 60_000)
    #expect(app.takeLog() == ["new expired"])
    #expect(app.pressed == 0)
  }

  @Test
  func `closeAll ends the toasts on the screen and those that wait`() {
    for name in ["a", "b", "c", "d"] {
      app.show(name)
    }
    page.settle()

    app.toasts.closeAll()
    page.settle()

    #expect(app.log == ["a closed", "b closed", "c closed", "d closed"])
    #expect(app.toasts.current.isEmpty && app.toasts.waiting.isEmpty)
    #expect(page.graph.openLayers.isEmpty)
  }

  @Test
  func `a toast of the same identity takes the place of the other with its whole time`() {
    app.show("a", id: "a", duration: .milliseconds(500))
    app.show("b", duration: nil)
    page.settle()
    page.pass(to: 400)

    app.show("again", id: "a", duration: .milliseconds(500))
    page.settle()

    #expect(page.messages == ["again", "b"])
    page.pass(to: 899)
    #expect(page.messages == ["again", "b"])
    page.pass(to: 900)
    #expect(page.messages == ["b"])
  }

  @Test
  func `closures may show and close toasts`() throws {
    app.toasts.show("a", id: "a", duration: nil) { [app] in
      Button("Next") {
        app.toasts.closeAll()
        app.show("b", id: "b", duration: nil)
      }
    } onDismiss: { [app] _ in
      app.toasts.close("b")
      app.show("c", id: "a", duration: nil)
    }
    app.show("x", duration: nil)
    page.settle()

    try page.click(on: "Next")

    #expect(page.messages == ["c"])
    #expect(app.log == ["x closed", "b closed"])
  }

  @Test
  func `a toast's closures are let go once it has ended`() {
    final class Held {}
    var held: Held? = Held()
    weak let watched = held
    app.toasts.show("a", id: "a") { [held] in
      Button("Undo") { _ = held }
    } onDismiss: { [held] _ in
      _ = held
    }
    held = nil
    page.settle()
    #expect(watched != nil)

    app.toasts.close("a")
    page.settle()

    #expect(watched == nil)
  }

  // MARK: The button's key

  @Test
  func `the key of a toast's button works from the page and is in the legend`() {
    app.show("a", button: "Undo")
    page.settle()
    #expect(page.text.contains("⌃u undo"))

    page.chord("u")

    #expect(app.log == ["Undo", "a action"])
    #expect(page.messages.isEmpty)
    #expect(!page.text.contains("Undo"))
  }

  @Test
  func `of toasts with one key the newest takes it`() {
    app.show("a", button: "First")
    app.show("b", button: "Second")
    page.settle()

    page.chord("u")
    page.pass(to: 500)
    page.chord("u")

    #expect(app.log == ["Second", "b action", "First", "a action"])
  }

  @Test
  func `a key that is held acts on one toast`() {
    app.show("a", button: "First")
    app.show("b", button: "Second")
    page.settle()

    page.chord("u")
    for instant in stride(from: 30, through: 300, by: 30) {
      page.pass(to: instant)
      page.send(.key(Key(code: .character("u"), modifiers: .control, kind: .repeat)))
    }

    #expect(app.log == ["Second", "b action"])
    #expect(page.messages == ["a"])
  }

  @Test
  func `a page's own key binding acts again as its key repeats`() {
    page.change { $0.bindsUndo = true }

    page.chord("u")
    page.send(.key(Key(code: .character("u"), modifiers: .control, kind: .repeat)))

    #expect(app.log == ["page", "page"])
  }

  @Test
  func `of two spellings of one key the newest toast takes it`() {
    app.show("a", button: "First", chord: ["ctrl", "shift", "z"])
    app.show("b", button: "Second", chord: ["shift", "ctrl", "z"])
    page.settle()

    page.send(.key(Key(code: .character("z"), modifiers: [.control, .shift])))

    #expect(app.log == ["Second", "b action"])
  }

  @Test
  func `a button that is disabled leaves its key to the toast under it`() {
    app.show("a", button: "First")
    app.show("b", button: "Second", isEnabled: false)
    page.settle()

    page.chord("u")

    #expect(app.log == ["First", "a action"])
  }

  @Test
  func `a key the page binds stays the page's`() {
    page.change { $0.bindsUndo = true }
    app.show("a", button: "Undo")
    page.settle()

    page.chord("u")

    #expect(app.log == ["page"])
    #expect(page.messages == ["a"])
  }

  @Test
  func `under a dialog the key is off and out of the legend, and a click works`() throws {
    app.show("a", button: "Undo")
    page.change { $0.isAsking = true }
    #expect(!page.text.contains("⌃u undo"))

    page.chord("u")
    #expect(app.log.isEmpty)
    try page.click(on: "Undo")

    #expect(app.log == ["Undo", "a action"])
  }

  // MARK: Where the toasts are drawn

  @Test
  func `toasts shown before a view has them wait for it with their whole time`() {
    page.change { $0.views = 0 }
    app.show("a", duration: .milliseconds(500))
    app.toasts.sender.show("sent", duration: .milliseconds(500))
    page.settle()
    page.pass(to: 5_000)
    #expect(app.log.isEmpty)

    page.change { $0.views = 1 }

    #expect(page.messages == ["a", "sent"])
    page.pass(to: 5_499)
    #expect(page.messages == ["a", "sent"])
    page.pass(to: 5_500)
    #expect(page.messages.isEmpty)
  }

  @Test
  func `of two views with the same toasts one draws them, and the other takes over`() {
    page.change { $0.views = 2 }
    app.show("a", button: "Undo")
    page.settle()
    #expect(page.messages == ["a"])

    page.change { app in app.views = 1 }
    #expect(page.messages == ["a"])
    page.chord("u")

    #expect(app.log == ["Undo", "a action"])
  }

  @Test
  func `a view given other toasts draws those`() {
    app.show("old")
    page.settle()
    let old = app.toasts

    page.change { $0.toasts = Toasts() }
    #expect(page.messages.isEmpty)
    app.show("new")
    page.settle()

    #expect(page.messages == ["new"])
    #expect(old.current.map(\.text) == ["old"])
  }

  @Test
  func `toasts over the focused view are at the top`() {
    page.send(.key(Key(code: .tab, modifiers: [])))

    app.show("a")
    app.show("b")
    page.settle()

    #expect(page.graph.openLayers.compactMap(\.frame?.origin.row).sorted() == [1, 4])
  }

  @Test
  func `of a stack's screens with the same toasts the one in sight draws them`() {
    let app = NotingApp()
    var path: [Int] = []
    let page = Page(app) {
      NavigationStack(path: Binding(get: { path }, set: { path = $0 })) {
        TextRows("root").toasts(app.toasts)
      } destination: { _ in
        TextRows("detail").toasts(app.toasts)
      }
    }
    app.show("a", button: "Undo")
    page.settle()
    page.pass(to: 600)

    for (instant, screens) in [(700, [1]), (800, []), (900, [1])] {
      page.pass(to: instant)
      path = screens
      page.graph.update()
      // The frame that changes the screen has the toast.
      #expect(page.messages == ["a"], "at \(instant)")
      page.settle()
    }
    page.pass(to: 999)
    #expect(page.messages == ["a"])
    page.pass(to: 1_000)

    #expect(page.messages.isEmpty)
    #expect(app.log == ["a expired"])
  }

  @Test
  func `the time of a toast stands still under a screen without the toasts`() {
    let app = NotingApp()
    var path: [Int] = []
    let page = Page(app) {
      NavigationStack(path: Binding(get: { path }, set: { path = $0 })) {
        TextRows("root").toasts(app.toasts)
      } destination: { _ in
        TextRows("detail")
      }
    }
    app.show("a", button: "Undo")
    page.settle()
    page.pass(to: 400)

    path = [1]
    page.graph.update()
    page.settle()
    page.pass(to: 5_000)
    #expect(page.messages.isEmpty)
    #expect(app.log.isEmpty)

    path = []
    page.graph.update()
    page.settle()
    #expect(page.messages == ["a"])
    page.pass(to: 5_599)
    #expect(page.messages == ["a"])
    page.pass(to: 5_600)

    #expect(page.messages.isEmpty)
    #expect(app.log == ["a expired"])
    #expect(app.toasts.current.isEmpty)
  }

  @Test(arguments: [[], [1]])
  func `a toast expires when its time is up in the update that changes the screen`(
    screens: [Int]
  ) {
    let app = NotingApp()
    var path = screens
    let page = Page(app) {
      NavigationStack(path: Binding(get: { path }, set: { path = $0 })) {
        TextRows("root").toasts(app.toasts)
      } destination: { _ in
        TextRows("detail").toasts(app.toasts)
      }
    }
    app.show("a", button: "Undo")
    page.settle()

    page.graph.advance(to: .seconds(1))
    path = screens.isEmpty ? [1] : []
    page.graph.update()
    page.settle()

    #expect(page.messages.isEmpty)
    #expect(app.log == ["a expired"])
    #expect(app.toasts.current.isEmpty)
  }

  @Test
  func `a covered screen's toast has its key in the screen over it`() {
    let app = NotingApp()
    let page = Page(app) {
      NavigationStack(path: .constant([1])) {
        TextRows("root").toasts(app.toasts)
      } destination: { _ in
        TextRows("detail").toasts(app.toasts)
      }
    }
    app.show("a", button: "Undo")
    page.settle()
    #expect(page.messages == ["a"])

    page.chord("u")

    #expect(app.log == ["Undo", "a action"])
  }

  @Test
  func `the candidate that fits draws the toasts`() {
    let app = NotingApp()
    let page = Page(app) {
      ViewThatFits(in: .horizontal) {
        TextRows(String(repeating: "x", count: 60)).toasts(app.toasts)
        TextRows("narrow").toasts(app.toasts)
      }
    }
    app.show("a", button: "Undo")
    page.settle()
    #expect(page.messages == ["a"])

    page.chord("u")

    #expect(app.log == ["Undo", "a action"])
  }

  @Test
  func `a view given other toasts starts their time anew`() {
    app.show("old")
    page.settle()
    page.pass(to: 900)
    app.toasts = Toasts()
    app.show("new")
    page.change { _ in }

    page.pass(to: 1_899)
    #expect(page.messages == ["new"])
    page.pass(to: 1_900)

    #expect(app.log == ["new expired"])
  }

  @Test
  func `a toast that passes to another window keeps the time it has had`() {
    app.show("a")
    page.settle()
    page.pass(to: 5_000)
    _ = app.takeLog()
    app.show("b")
    page.settle()
    page.pass(to: 5_600)
    let other = Page(app) { TextRows("other").toasts(app.toasts) }
    #expect(other.messages.isEmpty)

    page.change { $0.views = 0 }
    other.settle()
    #expect(other.messages == ["b"])
    other.pass(to: 399)
    #expect(other.messages == ["b"])
    other.pass(to: 400)

    #expect(app.log == ["b expired"])
  }

  // MARK: Senders

  @Test
  func `a call on the toasts comes after what a sender was asked before it`() {
    let sender = app.toasts.sender
    sender.show("Uploading", id: "u", duration: nil)
    app.toasts.show("Uploaded", id: "u", duration: nil)
    page.settle()
    #expect(page.messages == ["Uploaded"])

    let sent = sender.show("x", duration: nil)
    app.toasts.close(sent)
    page.settle()
    #expect(page.messages == ["Uploaded"])

    sender.show("y", duration: nil)
    app.toasts.closeAll()
    page.settle()
    #expect(page.messages.isEmpty)
  }

  @Test
  func `a sender in another task shows, replaces and closes toasts in order`() async {
    let sender = app.toasts.sender
    let id = await Task.detached {
      let id = sender.show("a")
      sender.show("b", id: "b")
      sender.show("again", id: "b")
      sender.show("c")
      return id
    }.value
    page.settle()
    #expect(page.messages == ["a", "again", "c"])

    await Task.detached { sender.close(id) }.value
    page.settle()

    #expect(page.messages == ["again", "c"])
  }

  @Test
  func `a sender that outlives its toasts does nothing`() {
    var toasts: Toasts? = Toasts()
    let sender = toasts?.sender
    weak let watched = toasts
    toasts = nil
    #expect(watched == nil)

    final class Held: Sendable {}
    var held: Held? = Held()
    weak let released = held
    sender?.show("late", action: nil) { [held] _ in _ = held }
    held = nil

    #expect(released == nil)
  }

  // MARK: Cost

  @Test
  func `an idle page with toasts asks for no wake and no tick`() {
    #expect(!page.graph.wakeSignal.isOwed)
    #expect(page.graph.nextTick == nil)
    #expect(page.graph.openLayers.isEmpty)
  }
}
