import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private enum Page: String, CustomStringConvertible, Hashable {
  case about
  case network
  case proxy

  var description: String {
    rawValue
  }
}

/// A named count the view holds itself: `+` adds to it while it has focus, and, when
/// `usesEscape` is set, so does Esc.
private struct Counter: InteractiveKind, StatefulView {
  static var role: String { "counter" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] {
    [KindProp("name", \.name)]
  }

  let name: String
  var usesEscape = false
  var viewState = 0

  var takesFocus: Bool {
    true
  }

  var keyBindings: [KeyDeclaration] {
    var keys = [
      KeyDeclaration(KeyPattern(.character("+")), label: "add", event: .init(name: "add"))
    ]
    if usesEscape {
      keys.append(
        KeyDeclaration(KeyPattern(.escape), label: "count", event: .init(name: "add")))
    }
    return keys
  }

  var body: some View {
    TesseraCore.Text("\(name) \(viewState)")
  }

  func receive(_ event: DescribedEvent, state: inout Int) -> EventDisposition {
    guard event.name == "add" else {
      return .ignored
    }
    state += 1
    return .handled
  }
}

/// A root with a counter and a button, a screen with a counter for every page, and the key
/// legend under the stack.
@MainActor
private final class SettingsApp: @MainActor Application {
  var path: [Page] = []
  var saves = 0
  var cancels = 0
  var screenUsesEscape = false
  var screenBindsEscape = false
  var besideWidth: Int?
  private(set) var applied: [InputEvent] = []

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      NavigationStack(path: Binding(get: { self.path }, set: { self.path = $0 })) {
        Counter(name: "root")
        Button("Save") { self.saves += 1 }.keyboardShortcut("s")
      } destination: { page in
        Counter(name: page.rawValue, usesEscape: self.screenUsesEscape)
          .keyBinding(
            "esc", label: "cancel", priority: 1, isEnabled: self.screenBindsEscape
          ) { self.cancels += 1 }
      }
      .topScreenBeside(width: besideWidth)
      KeyLegend()
    }
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

private let columns = 30
private let rows = 6

@MainActor
private func makeGraph(for app: SettingsApp) -> ViewGraph {
  let graph = ViewGraph(
    root: { app.body }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

/// Shows `path`, as a program that changes it does.
@MainActor
private func show(_ path: [Page], of app: SettingsApp, in graph: ViewGraph) {
  app.path = path
  graph.update()
  graph.layoutIfNeeded()
}

@MainActor
@discardableResult
private func send(_ event: InputEvent, to app: SettingsApp, in graph: ViewGraph)
  -> EventDisposition
{
  let disposition = Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
  graph.layoutIfNeeded()
  return disposition
}

private func key(_ code: KeyCode) -> InputEvent {
  .key(Key(code: code))
}

private let add = key(.character("+"))
private let escape = key(.escape)

/// `count` rows of `text`, one under the other.
@MainActor
private func lines(_ text: String, _ count: Int) -> some View {
  ForEach(0..<count, id: \.self) { _ in
    TesseraCore.Text(text)
  }
}

/// What a stack offered no size draws, a mark after it on each axis.
@MainActor
private func natural(under: Int, over: Int, beside: Int?) -> [String] {
  let graph = ViewGraph(
    root: {
      ScrollView([.horizontal, .vertical]) {
        VStack(alignment: .leading, spacing: 0) {
          HStack(alignment: .top, spacing: 0) {
            NavigationStack(path: .constant([Page.about])) {
              lines("uuu", under)
            } destination: { _ in
              lines("ttt", over)
            }
            .topScreenBeside(width: beside)
            TesseraCore.Text("|")
          }
          TesseraCore.Text("end")
        }
      }
    }, size: TerminalSize(columns: columns, rows: rows))
  graph.layoutIfNeeded()
  return screen(of: graph)
}

/// The rows the graph draws, without trailing blanks and without the empty rows at the
/// end.
@MainActor
private func screen(of graph: ViewGraph) -> [String] {
  var buffer = Buffer(size: TerminalSize(columns: columns, rows: rows))
  var cursorPosition: TerminalPosition?
  withUnsafeMutablePointer(to: &buffer) { bufferStorage in
    withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
      graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
    }
  }
  var lines = (0..<rows).map { row in
    var line = (0..<columns)
      .map { column in
        if case .grapheme(let grapheme) = buffer[row, column].content {
          return grapheme
        }
        return " "
      }
      .joined()
    while line.last == " " {
      line.removeLast()
    }
    return line
  }
  while lines.last?.isEmpty == true {
    lines.removeLast()
  }
  return lines
}

/// The row the screen on show starts with.
@MainActor
private func head(of graph: ViewGraph) -> String {
  screen(of: graph).first ?? ""
}

@MainActor
private func legend(of graph: ViewGraph) -> [String] {
  KeyLegendEntry.entries(from: graph.keyDeclarations()).map(\.label)
}

/// A view that draws `>` before its name while the pointer rests on it.
private struct Lamp: DescribedView {
  let name: String

  var viewDescription: ViewDescription {
    ViewDescription(role: "lamp", label: name)
  }

  var pointerInterest: PointerInterest {
    .hover
  }

  var body: some View {
    EnvironmentReader { environment in
      TesseraCore.Text((environment.hoveredPart == nil ? " " : ">") + name)
    }
  }

  func hoverPart(at pointer: PointerEvent) -> Int? {
    0
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Navigation stack` {
  @Test
  func `hover follows the screen on show under a still pointer`() {
    var path: [Page] = []
    let graph = ViewGraph(
      root: {
        NavigationStack(path: Binding(get: { path }, set: { path = $0 })) {
          Lamp(name: "root")
        } destination: { _ in
          Lamp(name: "top")
        }
      }, size: TerminalSize(columns: columns, rows: rows))
    graph.layoutIfNeeded()
    func move(to row: Int) {
      _ = graph.dispatch(
        .mouse(
          MouseEvent(kind: .move, position: TerminalPosition(column: 1, row: row))))
      graph.update()
      graph.layoutIfNeeded()
    }
    func set(_ next: [Page]) {
      path = next
      graph.update()
      graph.layoutIfNeeded()
    }
    move(to: 0)
    #expect(head(of: graph) == ">root")

    set([.about])
    #expect(head(of: graph) == ">top")

    set([])
    #expect(head(of: graph) == ">root")

    set([.about])
    move(to: 3)
    set([])
    #expect(head(of: graph) == " root")
  }

  @Test
  func `the root's views stack top to bottom while the path is empty`() {
    let graph = makeGraph(for: SettingsApp())

    #expect(screen(of: graph).prefix(2) == ["root 0", "▐Save  s▌"])
  }

  @Test
  func `a pushed screen is drawn alone and the stack keeps its room`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)
    let before = screen(of: graph)

    show([.network], of: app, in: graph)
    let after = screen(of: graph)

    #expect(after.first == "network 0")
    #expect(after.count == before.count)
    #expect(after.dropFirst().dropLast() == ["", "", "", ""])
  }

  @Test
  func `Esc goes back one screen at a time through the binding`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)
    show([.network, .proxy], of: app, in: graph)

    send(escape, to: app, in: graph)

    #expect(app.path == [.network])
    #expect(head(of: graph) == "network 0")

    send(escape, to: app, in: graph)

    #expect(app.path.isEmpty)
    #expect(head(of: graph) == "root 0")
    #expect(app.applied.isEmpty)
  }

  @Test
  func `a replaced path shows its last screen and Esc goes to the one under it`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)
    show([.network, .proxy], of: app, in: graph)

    show([.about, .network, .about], of: app, in: graph)

    #expect(head(of: graph) == "about 0")

    send(escape, to: app, in: graph)

    #expect(head(of: graph) == "network 0")
  }

  @Test
  func `equal elements at different depths are different screens`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)
    show([.network], of: app, in: graph)
    send(add, to: app, in: graph)

    show([.network, .network], of: app, in: graph)

    #expect(head(of: graph) == "network 0")

    send(add, to: app, in: graph)
    send(add, to: app, in: graph)

    #expect(head(of: graph) == "network 2")

    send(escape, to: app, in: graph)

    #expect(head(of: graph) == "network 1")
  }

  @Test
  func `an element that moves to another depth is a new screen`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)
    show([.network], of: app, in: graph)
    send(add, to: app, in: graph)

    show([.about, .network], of: app, in: graph)

    #expect(head(of: graph) == "network 0")
  }

  @Test
  func `a covered screen and the root keep their state`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)
    send(add, to: app, in: graph)
    show([.network], of: app, in: graph)
    send(add, to: app, in: graph)
    send(add, to: app, in: graph)
    show([.network, .proxy], of: app, in: graph)

    send(escape, to: app, in: graph)

    #expect(head(of: graph) == "network 2")

    send(escape, to: app, in: graph)

    #expect(head(of: graph) == "root 1")
  }

  @Test
  func `a popped screen starts afresh when it is pushed again`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)
    show([.network], of: app, in: graph)
    send(add, to: app, in: graph)

    send(escape, to: app, in: graph)
    show([.network], of: app, in: graph)

    #expect(head(of: graph) == "network 0")
  }

  @Test
  func `changing the last element makes a new screen and leaves those under it`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)
    show([.network], of: app, in: graph)
    send(add, to: app, in: graph)
    show([.network, .proxy], of: app, in: graph)
    send(add, to: app, in: graph)

    show([.network, .about], of: app, in: graph)

    #expect(head(of: graph) == "about 0")

    send(escape, to: app, in: graph)

    #expect(head(of: graph) == "network 1")
  }

  @Test
  func `no key reaches a covered screen`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)
    show([.network], of: app, in: graph)

    send(key(.character("s")), to: app, in: graph)
    send(key(.tab), to: app, in: graph)
    send(add, to: app, in: graph)

    #expect(app.saves == 0)
    #expect(head(of: graph) == "network 1")
    #expect(!legend(of: graph).contains("Save"))

    send(escape, to: app, in: graph)

    #expect(head(of: graph) == "root 0")
  }

  @Test
  func `no press reaches a covered screen`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)
    let onSave = TerminalPosition(column: 2, row: 1)
    func pressSave() {
      for kind in [MouseEventKind.press(.left), .release(.left)] {
        send(.mouse(MouseEvent(kind: kind, position: onSave)), to: app, in: graph)
      }
    }
    pressSave()
    show([.network], of: app, in: graph)

    pressSave()

    #expect(app.saves == 1)
  }

  @Test
  func `an empty path has no back in the legend and lets Esc through`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)

    #expect(!legend(of: graph).contains("back"))
    #expect(send(escape, to: app, in: graph) == .ignored)
    #expect(app.applied == [escape])

    show([.network], of: app, in: graph)

    #expect(legend(of: graph).contains("back"))

    send(escape, to: app, in: graph)

    #expect(!legend(of: graph).contains("back"))
  }

  @Test
  func `a kind on the screen that uses Esc gets it first`() {
    let app = SettingsApp()
    app.screenUsesEscape = true
    let graph = makeGraph(for: app)
    show([.network], of: app, in: graph)

    send(escape, to: app, in: graph)

    #expect(app.path == [.network])
    #expect(head(of: graph) == "network 1")
    #expect(!legend(of: graph).contains("back"))
  }

  @Test
  func `a screen beside takes the trailing columns, two apart from the one under it`() {
    let graph = ViewGraph(
      root: {
        NavigationStack(path: .constant([Page.about])) {
          TesseraCore.Text(String(repeating: "r", count: 20))
        } destination: { _ in
          TesseraCore.Text(String(repeating: "t", count: 20))
        }
        .topScreenBeside(width: 12)
      }, size: TerminalSize(columns: columns, rows: rows))
    graph.layoutIfNeeded()

    #expect(
      screen(of: graph) == [
        "rrrrrrrrrrrrrrrr  tttttttttttt", "rrrr              tttttttt",
      ])
  }

  @Test
  func `the screens beside each other keep their state when one is shown alone`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)
    send(add, to: app, in: graph)
    app.besideWidth = 12

    show([.network], of: app, in: graph)

    #expect(head(of: graph) == "root 1            network 0")

    send(key(.tab), to: app, in: graph)
    send(add, to: app, in: graph)
    app.besideWidth = nil
    show([.network], of: app, in: graph)

    #expect(head(of: graph) == "network 1")

    app.besideWidth = 12
    show([.network], of: app, in: graph)

    #expect(head(of: graph) == "root 1            network 1")
  }

  @Test
  func `back covers only the screens under the two beside each other`() {
    let app = SettingsApp()
    app.besideWidth = 12
    let graph = makeGraph(for: app)
    show([.network], of: app, in: graph)

    #expect(!legend(of: graph).contains("back"))
    #expect(send(escape, to: app, in: graph) == .ignored)
    #expect(app.path == [.network])

    show([.network, .proxy], of: app, in: graph)

    #expect(head(of: graph) == "network 0         proxy 0")
    #expect(legend(of: graph).contains("back"))

    send(escape, to: app, in: graph)

    #expect(app.path == [.network])
    #expect(head(of: graph) == "root 0            network 0")
  }

  @Test
  func `a program key for Esc on the screen comes before back`() {
    let app = SettingsApp()
    app.screenBindsEscape = true
    let graph = makeGraph(for: app)
    show([.network], of: app, in: graph)

    #expect(legend(of: graph).contains("cancel"))
    #expect(!legend(of: graph).contains("back"))

    send(escape, to: app, in: graph)

    #expect(app.cancels == 1)
    #expect(app.path == [.network])
  }

  @Test
  func `a stack as large as what it shows takes its screens' rows and the gap`() {
    #expect(
      natural(under: 1, over: 3, beside: 5) == [
        "uuu  ttt  |", "     ttt", "     ttt", "end",
      ])
    #expect(
      natural(under: 3, over: 1, beside: 5) == ["uuu  ttt  |", "uuu", "uuu", "end"])
    #expect(natural(under: 1, over: 3, beside: nil) == ["ttt|", "ttt", "ttt", "end"])
    // A screen under that asks for no column still has one, so the two stay beside.
    #expect(
      natural(under: 0, over: 3, beside: 5) == [
        "   ttt  |", "   ttt", "   ttt", "end",
      ])
  }

  @Test
  func `the screen beside is as tall as its content, up to the stack's height`() {
    func drawn<Top: View>(@ViewBuilder _ top: @escaping () -> Top) -> [String] {
      let graph = ViewGraph(
        root: {
          NavigationStack(path: .constant([Page.about])) {
            TesseraCore.Text("under")
          } destination: { _ in
            top()
          }
          .topScreenBeside(width: 5)
        }, size: TerminalSize(columns: columns, rows: rows))
      graph.layoutIfNeeded()
      return screen(of: graph)
    }

    #expect(
      drawn {
        VStack(spacing: 0) {
          TesseraCore.Text("t")
          Spacer()
          TesseraCore.Text("z")
        }
      } == ["under                    t", "                         z"])
    #expect(
      drawn { ScrollView { VStack(spacing: 0) { lines("t", 9) } } } == [
        "under                    t   █",
        "                         t   █",
        "                         t   █",
        "                         t   █",
        "                         t   │",
        "                         t   │",
      ])
  }

  @Test
  func `a stack too narrow for two screens shows the top one, which Esc leaves`() {
    let app = SettingsApp()
    let graph = makeGraph(for: app)
    app.besideWidth = columns - 3
    show([.network], of: app, in: graph)

    #expect(head(of: graph) == "r  network 0")
    #expect(!legend(of: graph).contains("back"))

    app.besideWidth = columns - 2
    show([.network], of: app, in: graph)

    #expect(head(of: graph) == "network 0")
    #expect(legend(of: graph).contains("back"))

    send(add, to: app, in: graph)

    #expect(head(of: graph) == "network 1")

    send(escape, to: app, in: graph)

    #expect(app.path.isEmpty)
  }

  @Test
  func `a width of zero shows one screen`() {
    let app = SettingsApp()
    app.besideWidth = 0
    let graph = makeGraph(for: app)

    show([.network], of: app, in: graph)

    #expect(head(of: graph) == "network 0")
    #expect(legend(of: graph).contains("back"))
  }

  @Test
  func `back stays in a narrow legend before keys of a lower priority`() {
    let graph = ViewGraph(
      root: {
        VStack(alignment: .leading, spacing: 0) {
          NavigationStack(path: .constant([Page.about])) {
            TesseraCore.Text("root")
          } destination: { _ in
            TesseraCore.Text("top")
              .keyBinding("a", label: "approve everything", priority: 4) {}
              .keyBinding("b", label: "bless", priority: 5) {}
          }
          KeyLegend()
        }
      }, size: TerminalSize(columns: columns, rows: rows))
    graph.layoutIfNeeded()

    #expect(screen(of: graph).last == "b bless · esc back")
  }
}
