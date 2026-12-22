import Tessera
import TesseraCore
import TesseraTerminalInput
import Testing

/// What the fixture views were told, and what each body last read of its focus.
private final class Told {
  var lines: [String] = []
  var focusSeen: [String: Bool] = [:]
  var showsSecond = true
  var wide = true
  var names: [String] = []
  var scrollRow = 0
  var capturing: Set<String> = []
  var unchangingBodies = 0
}

/// A view that may take focus, declares keys, and takes the events its keys send, and the
/// text a paste sends while it is focused, unless it is told to ignore every event.
private struct Field: DescribedView {
  let name: String
  let told: Told
  var takesFocus = true
  var keys: [Character: String] = [:]
  var takesEvents = true
  var captures = false

  var viewDescription: ViewDescription {
    ViewDescription(role: "field", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var capturesInput: Bool {
    captures
  }

  var declaredKeys: [KeyDeclaration] {
    keys.sorted { $0.key < $1.key }.map { key, event in
      KeyDeclaration(
        KeyPattern(.character(key)), label: event, event: DescribedEvent(name: event))
    }
  }

  var body: some View {
    EnvironmentReader { environment in
      Text(shown(focused: environment.isFocused))
    }
  }

  /// A paste only: the field's keys are the ones it declares.
  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard case .paste(let text) = input else {
      return nil
    }
    return DescribedEvent(name: "change", value: .string(text))
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("\(name): \(event.name)")
    return takesEvents ? .handled : .ignored
  }

  /// The text the field shows, recording that its body read `focused`.
  private func shown(focused: Bool) -> String {
    told.focusSeen[name] = focused
    return focused ? "[\(name)]" : name
  }
}

/// A focusable pane that declares keys and holds its content in a slot.
private struct Pane<Content: View>: DescribedView {
  let told: Told
  let content: Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "pane", label: "pane")
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.character("x")), label: "expand", event: .init(name: "expand"))
    ]
  }

  var body: some View {
    Slot(content)
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("pane: \(event.name)")
    return .handled
  }
}

/// A view that compares equal to every other, so the graph skips it unless focus moved
/// within it, and counts its body evaluations.
private struct Unchanging: View, Equatable {
  let told: Told

  var body: some View {
    told.unchangingBodies += 1
    return Field(name: "kept", told: told)
  }

  static func == (lhs: Self, rhs: Self) -> Bool {
    true
  }
}

private func key(_ character: Character) -> InputEvent {
  .key(Key(code: .character(character)))
}

private let tab = InputEvent.key(Key(code: .tab))
private let backTab = InputEvent.key(Key(code: .tab, modifiers: .shift))

/// An app showing the fields `told` names, the second of the first two only while
/// `told.showsSecond` holds, that hides it for `q` and records the input it applied.
private final class FieldsApp: Application {
  let told: Told
  private(set) var applied: [InputEvent] = []

  var body: some View {
    VStack(spacing: 0) {
      Field(name: "first", told: told)
      if told.showsSecond {
        Field(name: "second", told: told)
      }
      Field(name: "button", told: told, takesFocus: false, keys: ["s": "press"])
    }
  }

  init(told: Told) {
    self.told = told
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
    if event == key("q") {
      told.showsSecond = false
    }
  }
}

/// An app with a focusable `list` that declares `j` and a `menu` that takes no focus,
/// declares `j` and `m`, and captures input while `told.capturing` names it, that records
/// the input it applied.
private final class CapturingApp: Application {
  let told: Told
  private(set) var applied: [InputEvent] = []

  var body: some View {
    VStack(spacing: 0) {
      Field(name: "list", told: told, keys: ["j": "next"])
      Field(
        name: "menu", told: told, takesFocus: false, keys: ["j": "pick", "m": "pick"],
        captures: told.capturing.contains("menu"))
    }
  }

  init(told: Told) {
    self.told = told
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// The events the input decoder reads from `bytes`.
private func decoded(_ bytes: String) -> [InputEvent] {
  var parser = InputParser()
  return parser.feed(contentsOf: Array(bytes.utf8))
}

/// The label of the described view at `identity`, or its identity when it has none.
@MainActor
private func label(_ identity: NodeIdentity?, in graph: ViewGraph) -> String {
  guard let identity else {
    return "-"
  }
  let node = graph.diagnostics.nodes.first { $0.identity == identity }
  return node?.viewDescription?.label ?? node?.viewDescription?.role ?? "\(identity)"
}

/// One line per dispatched event: the key, the disposition, the stage, the handler, and
/// every view offered the event.
@MainActor
private func routingTable(_ events: [InputEvent], in graph: ViewGraph) -> [String] {
  events.map { event in
    let disposition = graph.dispatch(event)
    let record = graph.lastDispatch
    let stage = record?.stage.map { "\($0)" } ?? "-"
    let path = (record?.path ?? []).map { label($0, in: graph) }.joined(separator: ",")
    return "\(name(of: event)) \(disposition) \(stage) "
      + "\(label(record?.handler, in: graph)) [\(path)]"
  }
}

private func name(of event: InputEvent) -> String {
  switch event {
  case .key(let key) where key.code == .tab:
    key.modifiers.contains(.shift) ? "S-tab" : "tab"
  case .key(let key):
    if case .character(let character) = key.code {
      String(character)
    } else {
      "\(key.code)"
    }
  case .paste(let text):
    "paste(\(text))"
  default:
    "\(event)"
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct FocusRoutingTests {
  @Test
  func `tab and shift-tab move focus through the focusable views in order and wrap`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "a", told: told)
          Field(name: "button", told: told, takesFocus: false)
          Field(name: "b", told: told)
          Field(name: "c", told: told)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    var focused = [label(graph.focusedIdentity, in: graph)]
    for event in [tab, tab, tab, backTab, backTab] {
      #expect(graph.dispatch(event) == .handled)
      focused.append(label(graph.focusedIdentity, in: graph))
    }

    #expect(graph.focusOrder.map { label($0, in: graph) } == ["a", "b", "c"])
    #expect(focused == ["a", "b", "c", "a", "c", "b"])
    #expect(told.lines.isEmpty)
  }

  @Test
  func `a view that is not placed or has no room takes no focus`() throws {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "shown", told: told)
          Field(name: "flat", told: told).frame(height: 0)
          ViewThatFits {
            Field(name: "too wide for the viewport", told: told)
            Field(name: "fits", told: told)
          }
        }
      },
      size: TerminalSize(columns: 12, rows: 6))
    graph.layoutIfNeeded()

    #expect(graph.focusOrder.map { label($0, in: graph) } == ["shown", "fits"])
    let flat = try #require(
      graph.diagnostics.nodes.first { $0.viewDescription?.label == "flat" }?.identity)
    #expect(graph.focus(flat) == false)
  }

  @Test
  func `a key goes to the focused view, its ancestors, a declaring view, then the app`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Pane(told: told, content: Field(name: "list", told: told, keys: ["j": "next"]))
          Field(
            name: "save", told: told, takesFocus: false,
            keys: ["s": "press", "j": "other"])
          Field(name: "also", told: told, takesFocus: false, keys: ["s": "press"])
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    _ = graph.dispatch(tab)

    let table = routingTable([key("j"), key("x"), key("s"), key("z")], in: graph)

    #expect(
      table == [
        "j handled focused list [list]",
        "x handled ancestor pane [list,pane]",
        "s handled declared save [list,pane,col,save]",
        "z ignored - - [list,pane,col]",
      ])
    #expect(told.lines == ["list: next", "pane: expand", "save: press"])
  }

  @Test
  func `at launch the first view that takes focus has it and takes its keys and a paste`()
  {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "save", told: told, takesFocus: false, keys: ["s": "press"])
          Field(name: "list", told: told, keys: ["j": "next"])
          Field(name: "other", told: told, keys: ["j": "next"])
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    let launch = graph.focusChangesThisStep
    let list = graph.focusedIdentity
    let table = routingTable([key("s"), key("j"), .paste("hi")], in: graph)

    #expect(label(list, in: graph) == "list")
    #expect(launch == [FocusChange(from: nil, to: list, cause: .defaultFocus)])
    #expect(
      table == [
        "s handled declared save [list,col,save]",
        "j handled focused list [list]",
        "paste(hi) handled focused list [list]",
      ])
  }

  @Test
  func `a view that prefers default focus has it at launch over the first in the order`()
  {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "first", told: told)
          VStack(spacing: 0) {
            Field(name: "unmarked", told: told).prefersDefaultFocus(false)
            Field(name: "marked", told: told)
            Field(name: "also marked", told: told)
          }
          .prefersDefaultFocus()
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    #expect(label(graph.focusedIdentity, in: graph) == "marked")
    #expect(
      graph.focusChangesThisStep == [
        FocusChange(from: nil, to: graph.focusedIdentity, cause: .defaultFocus)
      ])
    _ = graph.dispatch(backTab)
    _ = graph.dispatch(backTab)
    #expect(label(graph.focusedIdentity, in: graph) == "first")
  }

  @Test
  func `with no view that takes focus a key reaches the views that take none`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "save", told: told, takesFocus: false, keys: ["s": "press"])
          Field(name: "gone", told: told, keys: ["j": "next"]).frame(height: 0)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    let table = routingTable([key("s"), key("j"), tab], in: graph)

    #expect(graph.focusedIdentity == nil)
    #expect(graph.focusChangesThisStep.isEmpty)
    #expect(
      table == [
        "s handled declared save [save]",
        "j ignored - - []",
        "tab ignored - - []",
      ])
    #expect(told.lines == ["save: press"])
  }

  @Test
  func `a paste goes to the focused view as a described event`() {
    let told = Told()
    let graph = ViewGraph(
      root: { Field(name: "field", told: told) },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    _ = graph.dispatch(tab)

    let table = routingTable([.paste("hi")], in: graph)

    #expect(table == ["paste(hi) handled focused field [field]"])
    #expect(
      graph.lastDispatch?.describedEvent
        == DescribedEvent(name: "change", value: .string("hi")))
  }

  @Test
  func `a resize is never routed, nor a mouse event no view asks for`() {
    let told = Told()
    let graph = ViewGraph(
      root: { Field(name: "field", told: told, keys: ["j": "next"]) },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    _ = graph.dispatch(tab)

    let press = MouseEvent(
      kind: .press(.left), position: TerminalPosition(column: 0, row: 0))
    let events: [InputEvent] = [
      .resize(TerminalSize(columns: 10, rows: 3)), .mouse(press),
    ]
    let dispositions = events.map { graph.dispatch($0) }

    #expect(dispositions == [.ignored, .ignored])
    #expect(graph.lastDispatch?.path.isEmpty == true)
    #expect(told.lines.isEmpty)
  }

  @Test
  func `an inert view and the views in it take no focus, key, capture or click`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          VStack(spacing: 0) {
            Field(name: "sample", told: told, keys: ["j": "next"])
            Field(
              name: "menu", told: told, takesFocus: false, keys: ["j": "x"],
              captures: true
            )
            .inert(false)
          }
          .inert()
          Field(name: "page", told: told, takesFocus: false, keys: ["j": "scroll"])
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    let press = MouseEvent(
      kind: .press(.left), position: TerminalPosition(column: 0, row: 0))
    let table = routingTable([key("j"), tab], in: graph)
    let clicked = graph.dispatch(.mouse(press))

    #expect(graph.focusOrder.isEmpty)
    #expect(graph.focusedIdentity == nil)
    #expect(
      table == [
        "j handled declared page [page]",
        "tab ignored - - []",
      ])
    #expect(clicked == .ignored)
    #expect(graph.hitPath(at: press.position).map { label($0, in: graph) } == ["col"])
    #expect(told.lines == ["page: scroll"])
  }

  @Test
  func `focus goes to the first view again when the focused view is removed`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "first", told: told)
          if told.showsSecond {
            Field(name: "second", told: told, keys: ["j": "next"])
          }
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let first = graph.focusedIdentity
    _ = graph.dispatch(tab)
    #expect(label(graph.focusedIdentity, in: graph) == "second")

    let second = graph.focusedIdentity

    told.showsSecond = false
    graph.update()
    graph.layoutIfNeeded()
    let changes = graph.focusChangesThisStep
    let table = routingTable([key("j")], in: graph)

    #expect(label(graph.focusedIdentity, in: graph) == "first")
    #expect(changes.last == FocusChange(from: second, to: first, cause: .removed))
    #expect(table == ["j ignored - - [first,col]"])
    #expect(told.lines.isEmpty)
  }

  @Test
  func `content that replaces the focused view gives focus to the view it prefers`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "bar", told: told)
          if told.showsSecond {
            Field(name: "old", told: told)
          } else {
            VStack(spacing: 0) {
              Field(name: "filter", told: told)
              Field(name: "table", told: told).prefersDefaultFocus()
            }
          }
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    #expect(label(graph.focusedIdentity, in: graph) == "bar")
    _ = graph.dispatch(tab)
    let old = graph.focusedIdentity
    #expect(label(old, in: graph) == "old")

    told.showsSecond = false
    graph.update()
    graph.layoutIfNeeded()

    #expect(label(graph.focusedIdentity, in: graph) == "table")
    #expect(
      graph.focusChangesThisStep.last
        == FocusChange(from: old, to: graph.focusedIdentity, cause: .removed))
  }

  @Test
  func `focus moves on when a resize leaves the focused view unplaced`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        ViewThatFits {
          Field(name: "the wide one", told: told)
          Field(name: "narrow", told: told)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    #expect(label(graph.focusedIdentity, in: graph) == "the wide one")
    let wide = graph.focusedIdentity

    graph.resize(to: TerminalSize(columns: 8, rows: 6))
    graph.layoutIfNeeded()
    let narrow = graph.focusedIdentity

    #expect(label(narrow, in: graph) == "narrow")
    #expect(
      graph.focusChangesThisStep == [
        FocusChange(from: nil, to: wide, cause: .defaultFocus),
        FocusChange(from: wide, to: narrow, cause: .removed),
      ])
    #expect(graph.focusOrder.map { label($0, in: graph) } == ["narrow"])
  }

  @Test
  func `a focused view reads its focus in its body, even under a view the graph skips`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "a", told: told)
          Unchanging(told: told)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    var seen = [
      "a=\(told.focusSeen["a"] ?? false) kept=\(told.focusSeen["kept"] ?? false)"
    ]
    for _ in 0..<2 {
      _ = graph.dispatch(tab)
      graph.update()
      graph.layoutIfNeeded()
      seen.append(
        "a=\(told.focusSeen["a"] ?? false) kept=\(told.focusSeen["kept"] ?? false)")
    }

    #expect(seen == ["a=true kept=false", "a=false kept=true", "a=true kept=false"])
    #expect(graph.statistics.focusChanges == 1)
    #expect(
      graph.diagnostics.nodes.filter(\.isFocused).map { $0.viewDescription?.label } == [
        "a"
      ])
  }

  @Test
  func `the graph lists the keys visible views declare and where routing offers them`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Pane(told: told, content: Field(name: "list", told: told, keys: ["j": "next"]))
          Field(name: "save", told: told, takesFocus: false, keys: ["s": "press"])
          Field(name: "gone", told: told, takesFocus: false, keys: ["g": "go"])
            .frame(height: 0)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    _ = graph.dispatch(tab)

    let declared = graph.keyDeclarations().map {
      "\(label($0.node, in: graph)) \($0.declaration.label) \($0.stage)"
    }
    let handlers = graph.diagnostics.nodes.filter { !$0.handlerKinds.isEmpty }.map {
      "\(label($0.identity, in: graph)) \($0.handlerKinds)"
    }

    #expect(
      declared == ["pane expand ancestor", "list next focused", "save press declared"])
    #expect(
      handlers == [
        #"pane ["key"]"#, #"list ["focus", "key"]"#, #"save ["key"]"#, #"gone ["key"]"#,
      ])
  }

  @Test
  func `the views a key is offered to, in order, are the views dispatch asks`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Pane(
            told: told,
            content: Field(
              name: "list", told: told, keys: ["j": "next"], takesEvents: false)
          )
          Field(
            name: "save", told: told, takesFocus: false,
            keys: ["s": "press", "j": "jump"],
            takesEvents: false)
          Field(
            name: "other", told: told, takesFocus: false, keys: ["j": "again"],
            takesEvents: false)
          Field(
            name: "gone", told: told, takesFocus: false, keys: ["j": "never"],
            takesEvents: false
          )
          .frame(height: 0)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    _ = graph.dispatch(tab)

    // Every view declines, so dispatch asks each view that is offered the key, in order.
    for character: Character in ["j", "s", "z"] {
      let offered = graph.keyOffers(for: Key(code: .character(character))).map {
        label($0.node, in: graph)
      }
      told.lines = []
      _ = graph.dispatch(key(character))
      let asked = told.lines.map { String($0.prefix { $0 != ":" }) }
      #expect(offered == asked, "key \(character)")
    }
    #expect(
      graph.keyOffers(for: Key(code: .character("j"))).map { label($0.node, in: graph) }
        == ["list", "save", "other"])
  }

  @Test
  func `a view that captures input takes every key and paste and focus stays`() {
    let told = Told()
    let app = CapturingApp(told: told)
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    func press(_ event: InputEvent) {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    }
    press(tab)
    let list = graph.focusedIdentity
    #expect(label(list, in: graph) == "list")
    told.capturing = ["menu"]
    graph.update()

    let table = routingTable(
      [key("j"), key("m"), key("z"), tab, backTab, .paste("hi")], in: graph)

    #expect(
      table == [
        "j handled inputCapture menu [menu]",
        "m handled inputCapture menu [menu]",
        "z handled inputCapture menu [menu]",
        "tab handled inputCapture menu [menu]",
        "S-tab handled inputCapture menu [menu]",
        "paste(hi) handled inputCapture menu [menu]",
      ])
    #expect(told.lines == ["menu: pick", "menu: pick", "menu: change"])
    #expect(graph.focusedIdentity == list)
    #expect(
      graph.keyOffers(for: Key(code: .character("j"))).map(\.stage) == [.inputCapture])
    #expect(
      graph.keyOffers(for: Key(code: .character("z"))).map { label($0.node, in: graph) }
        == ["menu"])
    #expect(graph.keyOffers(for: Key(code: .tab)).map(\.stage) == [.inputCapture])

    // The step hands the app nothing while the capture holds, so `q` does not quit.
    for event in [key("q"), key("z")] {
      press(event)
    }
    #expect(app.applied.isEmpty)

    // Ctrl-C is not captured: it falls through to the app, which can quit on it.
    press(.key(Key(code: .character("c"), modifiers: .control)))
    #expect(app.applied == [.key(Key(code: .character("c"), modifiers: .control))])

    told.capturing = []
    graph.update()
    told.lines = []
    let after = routingTable([key("j"), key("q")], in: graph)

    #expect(after == ["j handled focused list [list]", "q ignored - - [list,col]"])
    #expect(told.lines == ["list: next"])
    #expect(graph.focusedIdentity == list)
  }

  @Test
  func `while a view captures input the focused view draws unfocused and keeps focus`() {
    let told = Told()
    let app = CapturingApp(told: told)
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let list = graph.focusedIdentity
    func step() -> String {
      graph.update()
      graph.layoutIfNeeded()
      let marked = graph.diagnostics.nodes.filter(\.isFocused).map {
        $0.viewDescription?.label ?? "-"
      }
      return "draws=\(told.focusSeen["list"] ?? false) focused=\(marked) "
        + "changes=\(graph.statistics.focusChanges)"
    }

    var seen = [step()]
    told.capturing = ["menu"]
    seen.append(step())
    told.capturing = []
    seen.append(step())

    #expect(
      seen == [
        "draws=true focused=[\"list\"] changes=0",
        "draws=false focused=[\"list\"] changes=0",
        "draws=true focused=[\"list\"] changes=0",
      ])
    #expect(graph.focusedIdentity == list)
  }

  @Test
  func `a focused view that captures input draws focused`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "other", told: told, takesFocus: false)
          Field(name: "list", told: told, captures: told.capturing.contains("list"))
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    told.capturing = ["list"]
    graph.update()
    graph.layoutIfNeeded()

    #expect(told.focusSeen["list"] == true)
    #expect(label(graph.focusedIdentity, in: graph) == "list")
  }

  @Test
  func `a capture that starts runs no body around the focused view on later updates`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Unchanging(told: told)
          Field(
            name: "menu", told: told, takesFocus: false,
            captures: told.capturing.contains("menu"))
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    told.capturing = ["menu"]
    graph.update()
    graph.layoutIfNeeded()
    let bodies = told.unchangingBodies
    graph.update()
    graph.layoutIfNeeded()

    #expect(told.focusSeen["kept"] == false)
    #expect(told.unchangingBodies == bodies)
  }

  @Test
  func `of two views that capture input the later in document order takes the input`() {
    let told = Told()
    told.capturing = ["menu", "popover"]
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "list", told: told, keys: ["j": "next"])
          Field(
            name: "menu", told: told, takesFocus: false, keys: ["j": "pick"],
            captures: told.capturing.contains("menu"))
          Field(
            name: "popover", told: told, takesFocus: false, keys: ["j": "dismiss"],
            captures: told.capturing.contains("popover"))
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    let table = routingTable([key("j"), key("z")], in: graph)

    #expect(
      table == [
        "j handled inputCapture popover [popover]",
        "z handled inputCapture popover [popover]",
      ])
    #expect(told.lines == ["popover: dismiss"])
  }

  @Test
  func `of two focusable views declaring one key only the focused one is offered it`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "first", told: told, keys: ["j": "next"])
          Field(name: "second", told: told, keys: ["j": "next"])
          Field(
            name: "button", told: told, takesFocus: false,
            keys: ["j": "press", "s": "save"])
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    func offers(_ character: Character) -> [String] {
      graph.keyOffers(for: Key(code: .character(character))).map {
        "\(label($0.node, in: graph)) \($0.stage)"
      }
    }

    #expect(offers("j") == ["first focused", "button declared"])
    _ = graph.dispatch(key("j"))
    #expect(told.lines == ["first: next"])

    _ = graph.dispatch(tab)
    told.lines = []
    #expect(offers("j") == ["second focused", "button declared"])
    _ = graph.dispatch(key("j"))
    #expect(told.lines == ["second: next"])

    // A view that takes no focus still gets its declared key, whoever is focused.
    #expect(offers("s") == ["button declared"])
    _ = graph.dispatch(key("s"))
    #expect(told.lines == ["second: next", "button: save"])
  }

  @Test
  func `a view that takes focus is never offered a key while another has focus`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "first", told: told)
          Field(name: "second", told: told, keys: ["j": "next"])
          Field(name: "button", told: told, takesFocus: false, keys: ["s": "save"])
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    func offers(_ character: Character) -> [String] {
      graph.keyOffers(for: Key(code: .character(character))).map {
        "\(label($0.node, in: graph)) \($0.stage)"
      }
    }

    #expect(label(graph.focusedIdentity, in: graph) == "first")
    #expect(offers("j").isEmpty)
    #expect(graph.dispatch(key("j")) == .ignored)
    #expect(offers("s") == ["button declared"])

    _ = graph.dispatch(tab)
    #expect(offers("j") == ["second focused"])
    _ = graph.dispatch(key("j"))
    _ = graph.dispatch(key("s"))
    #expect(told.lines == ["second: next", "button: save"])
  }

  @Test
  func `control-c is left to the app whether it decodes as c or as C`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "list", told: told, keys: ["c": "copy", "C": "copy"])
          Field(
            name: "menu", told: told, takesFocus: false,
            keys: ["c": "copy", "C": "copy"], captures: true)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    _ = graph.dispatch(tab)

    let events = decoded("\u{03}")
    #expect(events.count == 1)
    guard case .key(let control) = events[0] else {
      Issue.record("byte 0x03 did not decode to a key")
      return
    }
    #expect(control.modifiers.contains(.control))

    #expect(graph.keyOffers(for: control).isEmpty)
    #expect(graph.dispatch(events[0]) == .ignored)
    let lowercase = Key(code: .character("c"), modifiers: .control)
    #expect(graph.keyOffers(for: lowercase).isEmpty)
    #expect(graph.dispatch(.key(lowercase)) == .ignored)
    let capital = Key(code: .character("C"), modifiers: .control)
    #expect(graph.keyOffers(for: capital).isEmpty)
    #expect(graph.dispatch(.key(capital)) == .ignored)
    #expect(graph.dispatch(key("c")) == .handled)
    #expect(told.lines == ["menu: copy"])
  }

  @Test
  func `a key a view declares is offered below a wrapper whose clip is empty`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "top", told: told)
          ForEach(["p", "q"], id: \.self) { name in
            Field(name: name, told: told, takesFocus: false, keys: ["k": "kick"])
          }
          .frame(height: 0)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    _ = graph.dispatch(tab)

    let table = routingTable([key("k")], in: graph)

    #expect(table == ["k handled declared p [top,col,p]"])
    #expect(told.lines == ["p: kick"])
  }

  @Test
  func `a key the focused view handles visits no node to look for a capturing view`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "list", told: told, keys: ["j": "next"])
          Field(name: "menu", told: told, takesFocus: false, keys: ["m": "pick"])
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    _ = graph.dispatch(tab)
    let before = graph.inputWalkVisits

    for _ in 0..<5 {
      #expect(graph.dispatch(key("j")) == .handled)
    }

    #expect(graph.inputWalkVisits == before)
  }

  @Test
  func `a view scrolled out of sight keeps focus and its keys, and Tab moves on from it`()
  {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "top", told: told)
          ScrollView(offset: .constant(TerminalPosition(column: 0, row: told.scrollRow)))
          {
            VStack(spacing: 0) {
              Field(name: "r0", told: told, takesFocus: false)
              Field(name: "r1", told: told, takesFocus: false)
              Field(name: "r2", told: told, takesFocus: false)
              Field(name: "away", told: told, keys: ["d": "delete"])
            }
          }
          .frame(height: 2)
          Field(name: "below", told: told)
          Field(name: "visible", told: told, takesFocus: false, keys: ["d": "delete"])
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let shiftTab = InputEvent.key(Key(code: .tab, modifiers: .shift))
    told.scrollRow = 3
    graph.update()
    _ = graph.dispatch(tab)
    let away = graph.focusedIdentity
    let focusedWhenShown = label(away, in: graph)
    graph.beginStep()
    told.scrollRow = 0
    graph.update()

    let order = graph.focusOrder.map { label($0, in: graph) }
    let changes = graph.focusChangesThisStep
    let kept = label(graph.focusedIdentity, in: graph)
    let declared = graph.keyDeclarations().filter { $0.declaration.label != "scroll" }
      .map { label($0.node, in: graph) }
    let table = routingTable([key("d")], in: graph)
    _ = graph.dispatch(tab)
    let forward = label(graph.focusedIdentity, in: graph)
    _ = away.map { graph.focus($0) }
    told.scrollRow = 3
    graph.update()
    _ = away.map { graph.focus($0) }
    told.scrollRow = 0
    graph.update()
    _ = graph.dispatch(shiftTab)
    let backward = label(graph.focusedIdentity, in: graph)

    #expect(focusedWhenShown == "away")
    #expect(order == ["top", "away", "below"])
    #expect(changes.isEmpty)
    #expect(kept == "away")
    #expect(declared == ["away", "visible"])
    #expect(table == ["d handled focused away [away]"])
    #expect(told.lines == ["away: delete"])
    #expect(forward == "below")
    #expect(backward == "top")
  }

  @Test
  func `the keys of views holding a focused view out of sight are listed and offered`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "top", told: told)
          ScrollView(offset: .constant(TerminalPosition(column: 0, row: told.scrollRow)))
          {
            VStack(spacing: 0) {
              Field(name: "r0", told: told, takesFocus: false)
              Field(name: "r1", told: told, takesFocus: false)
              Field(name: "r2", told: told, takesFocus: false)
              Pane(told: told, content: Field(name: "away", told: told))
                .keyBinding("y", label: "yank", when: .focused) {
                  told.lines.append("program: yank")
                }
            }
          }
          .frame(height: 2)
        }
      },
      size: TerminalSize(columns: 20, rows: 3))
    graph.layoutIfNeeded()
    told.scrollRow = 3
    graph.update()
    _ = graph.dispatch(tab)
    told.scrollRow = 0
    graph.update()

    let focused = label(graph.focusedIdentity, in: graph)
    let declared = graph.keyDeclarations().filter { $0.declaration.label != "scroll" }
      .map { "\($0.declaration.label) \($0.stage)" }
    let offered = ["x", "y"].map { character in
      graph.keyOffers(for: Key(code: .character(character))).map { "\($0.stage)" }
    }
    _ = graph.dispatch(key("x"))
    _ = graph.dispatch(key("y"))

    #expect(focused == "away")
    #expect(declared == ["expand ancestor", "yank program"])
    #expect(offered == [["ancestor"], ["program"]])
    #expect(told.lines == ["pane: expand", "program: yank"])
  }

  @Test
  func `every reader of a step sees its focus changes, the removal its layout found too`()
  {
    let told = Told()
    let app = FieldsApp(told: told)
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    let first = graph.focusedIdentity

    Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    let afterFirstTab = graph.focusChangesThisStep.map(\.cause)
    let second = graph.focusedIdentity
    Step.run(app, graph: graph, event: key("q"), isolation: MainActor.shared)
    // The layout a render runs after the step finds the removed field.
    graph.layoutIfNeeded()
    let firstRead = graph.focusChangesThisStep
    let secondRead = graph.focusChangesThisStep

    #expect(afterFirstTab == [.tab])
    #expect(second != first)
    #expect(firstRead == [FocusChange(from: second, to: first, cause: .removed)])
    #expect(secondRead == firstRead)
    #expect(graph.focusedIdentity == first)
  }

  @Test
  func `a step forgets the focus changes of the steps before it`() {
    let told = Told()
    let app = FieldsApp(told: told)
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    for _ in 0..<1_000 {
      Step.run(app, graph: graph, event: tab, isolation: MainActor.shared)
    }

    #expect(graph.focusChangesThisStep.map(\.cause) == [.tab])
  }

  @Test
  func `views drawn below a wrapper with an empty clip take focus and keys`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "top", told: told)
          ForEach(["p", "q"], id: \.self) { name in
            Field(name: name, told: told, keys: ["k": "kick"])
          }
          .frame(height: 0)
          Field(name: "bottom", told: told)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    let order = graph.focusOrder.map { label($0, in: graph) }
    let table = routingTable([tab, key("k")], in: graph)

    #expect(order == ["top", "p", "q", "bottom"])
    #expect(table == ["tab handled focusMove - []", "k handled focused p [p]"])
  }

  @Test
  func `a view that adds paste to its keys keeps its declared keys while focused`() {
    let told = Told()
    let graph = ViewGraph(
      root: { Field(name: "field", told: told, keys: ["s": "submit"]) },
      size: TerminalSize(columns: 20, rows: 2))
    graph.layoutIfNeeded()

    let table = routingTable([key("s"), .paste("hi")], in: graph)

    #expect(
      table == [
        "s handled focused field [field]",
        "paste(hi) handled focused field [field]",
      ])
    #expect(told.lines == ["field: submit", "field: change"])
  }

  @Test
  func `views sharing an identity are focused once, as the first of them`() {
    let told = Told()
    told.names = ["x", "dup", "dup", "y"]
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          ForEach(told.names, id: \.self) { name in
            Field(name: name, told: told)
          }
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    var walk = [label(graph.focusedIdentity, in: graph)]
    var focusedNodes = [graph.diagnostics.nodes.filter(\.isFocused).count]
    for _ in 0..<3 {
      _ = graph.dispatch(tab)
      graph.update()
      walk.append(label(graph.focusedIdentity, in: graph))
      focusedNodes.append(graph.diagnostics.nodes.filter(\.isFocused).count)
    }

    #expect(walk == ["x", "dup", "y", "x"])
    #expect(focusedNodes == [1, 1, 1, 1])
  }

  @Test
  func `the first view that declares a key and ignores it passes it to the next`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(
            name: "first", told: told, takesFocus: false, keys: ["s": "press"],
            takesEvents: false)
          Field(name: "second", told: told, takesFocus: false, keys: ["s": "press"])
          Field(name: "flat", told: told, takesFocus: false, keys: ["g": "go"])
            .frame(height: 0)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    let table = routingTable([key("s"), key("g")], in: graph)

    #expect(
      table == [
        "s handled declared second [first,second]",
        "g ignored - - []",
      ])
    #expect(told.lines == ["first: press", "second: press"])
  }

  @Test
  func `tab and shift-tab reach the app when nothing is focusable`() {
    let told = Told()
    let app = FieldsApp(told: told)
    let graph = ViewGraph(
      root: { Field(name: "button", told: told, takesFocus: false) },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    let dispositions = [tab, backTab].map {
      Step.run(app, graph: graph, event: $0, isolation: MainActor.shared)
    }

    #expect(dispositions == [.ignored, .ignored])
    #expect(app.applied == [tab, backTab])
    #expect(graph.focusedIdentity == nil)
  }

  @Test
  func `a graph that routes no input answers every event ignored and moves no focus`() {
    let told = Told()
    let app = FieldsApp(told: told)
    let graph = ViewGraph(root: { app.body }, size: TerminalSize(columns: 20, rows: 6))
    graph.routesInput = false
    graph.layoutIfNeeded()

    let dispositions = [tab, key("s"), backTab, .paste("text")].map {
      Step.run(app, graph: graph, event: $0, isolation: MainActor.shared)
    }

    #expect(dispositions == [.ignored, .ignored, .ignored, .ignored])
    #expect(app.applied == [tab, key("s"), backTab, .paste("text")])
    #expect(told.lines.isEmpty)
    #expect(graph.focusedIdentity == nil)
    #expect(graph.keyDeclarations().isEmpty)
  }

  @Test
  func `shift-tab and its release arrive from the decoder in every encoding`() {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "a", told: told)
          Field(name: "b", told: told)
          Field(name: "c", told: told)
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    // Kitty Shift-Tab, its release, then legacy Shift-Tab.
    let events = decoded("\u{1B}[9;2u\u{1B}[9;2:3u\u{1B}[Z")
    var steps: [String] = []
    for event in events {
      let disposition = graph.dispatch(event)
      steps.append("\(disposition) \(label(graph.focusedIdentity, in: graph))")
    }

    #expect(steps == ["handled c", "ignored c", "handled b"])
  }

  @Test
  func `a shifted character matches under the kitty and the legacy encodings`() {
    let shiftedA = KeyPattern(.character("A"), modifiers: .alt)
    let plainA = KeyPattern(.character("a"), modifiers: .alt)
    // Kitty with alternate keys: base `a`, shifted `A`, Alt and Shift; then legacy `ESC A`.
    let keys = decoded("\u{1B}[97:65;4u\u{1B}A").compactMap { event -> Key? in
      guard case .key(let key) = event else {
        return nil
      }
      return key
    }

    #expect(keys.count == 2)
    #expect(keys.map { shiftedA.matches($0) } == [true, true])
    #expect(keys.map { plainA.matches($0) } == [false, false])
  }

  @Test
  func `focus stays on a keyed view when its siblings reorder`() {
    let told = Told()
    told.names = ["x", "y", "z"]
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          ForEach(told.names, id: \.self) { name in
            Field(name: name, told: told)
          }
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()
    _ = graph.dispatch(tab)
    graph.beginStep()

    told.names = ["z", "y", "x"]
    graph.update()
    let kept = label(graph.focusedIdentity, in: graph)
    let changes = graph.focusChangesThisStep
    _ = graph.dispatch(tab)

    #expect(kept == "y")
    #expect(changes.isEmpty)
    #expect(label(graph.focusedIdentity, in: graph) == "x")
  }
}
