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
}

/// A view that may take focus, declares keys, and takes the events its keys send, and the
/// text a paste sends while it is focused.
private struct Field: DescribedView {
  let name: String
  let told: Told
  var takesFocus = true
  var keys: [Character: String] = [:]

  var viewDescription: ViewDescription {
    ViewDescription(role: "field", label: name)
  }

  var isFocusable: Bool {
    takesFocus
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

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    if case .paste(let text) = input {
      return DescribedEvent(name: "change", value: .string(text))
    }
    guard case .key(let key) = input else {
      return nil
    }
    return declaredKeys.first { $0.key.matches(key) }?.event
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("\(name): \(event.name)")
    return .handled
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
/// within it.
private struct Unchanging: View, Equatable {
  let told: Told

  var body: some View {
    Field(name: "kept", told: told)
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

    var focused: [String] = []
    for event in [tab, tab, tab, tab, backTab, backTab] {
      #expect(graph.dispatch(event) == .handled)
      focused.append(label(graph.focusedIdentity, in: graph))
    }

    #expect(graph.focusOrder.map { label($0, in: graph) } == ["a", "b", "c"])
    #expect(focused == ["a", "b", "c", "a", "c", "b"])
    #expect(told.lines.isEmpty)
  }

  @Test
  func `a view that is not placed or has no room takes no focus`() {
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
    #expect(
      graph.focus(
        graph.diagnostics.nodes.first { $0.viewDescription?.label == "flat" }?.identity)
        == false)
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
  func
    `with nothing focused a declared key still reaches its view and paste reaches none`()
  {
    let told = Told()
    let graph = ViewGraph(
      root: {
        VStack(spacing: 0) {
          Field(name: "list", told: told, keys: ["j": "next"])
          Field(name: "save", told: told, takesFocus: false, keys: ["s": "press"])
        }
      },
      size: TerminalSize(columns: 20, rows: 6))
    graph.layoutIfNeeded()

    let table = routingTable([key("s"), key("j"), .paste("hi")], in: graph)

    #expect(
      table == [
        "s handled declared save [save]",
        "j handled declared list [list]",
        "paste(hi) ignored - - []",
      ])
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
  func `a resize and a mouse event are never routed`() {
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
  func `focus clears when the focused view is removed, and keys fall through`() {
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
    _ = graph.dispatch(tab)
    _ = graph.dispatch(tab)
    #expect(label(graph.focusedIdentity, in: graph) == "second")

    let second = graph.focusedIdentity

    told.showsSecond = false
    graph.update()
    graph.layoutIfNeeded()
    let changes = graph.recentFocusChanges
    let table = routingTable([key("j")], in: graph)

    #expect(graph.focusedIdentity == nil)
    #expect(changes.last == FocusChange(from: second, to: nil, cause: .removed))
    #expect(table == ["j ignored - - []"])
    #expect(told.lines.isEmpty)
  }

  @Test
  func `focus clears when a resize leaves the focused view unplaced`() {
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
    _ = graph.dispatch(tab)
    #expect(label(graph.focusedIdentity, in: graph) == "the wide one")
    let wide = graph.focusedIdentity

    graph.resize(to: TerminalSize(columns: 8, rows: 6))
    graph.layoutIfNeeded()

    #expect(graph.focusedIdentity == nil)
    #expect(
      graph.recentFocusChanges == [
        FocusChange(from: nil, to: wide, cause: .tab),
        FocusChange(from: wide, to: nil, cause: .removed),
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

    var seen: [String] = []
    for _ in 0..<3 {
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
}
