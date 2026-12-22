import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraWidgets

private enum Page: String, CustomStringConvertible, Hashable {
  case dns
  case network
  case note
  case proxy

  var description: String {
    rawValue
  }
}

/// The path the program holds, what its page leaves out, and what its views were told.
private final class Model {
  var path: [Page] = []
  var told: [String] = []
  var hidesOpener = false
  var opensLayer = false
  /// The names of the screens' views whose layer is open, and whether they leave it open
  /// when asked to close it.
  var openLayers: Set<String> = []
  var keepsLayers = false
  var leadsDialogs = false
  var besideWidth: Int?
}

/// A view that takes focus, shows the page it opens on Enter, and answers a paste with its
/// name.
private struct Field: DescribedView {
  let name: String
  let model: Model
  var opens: Page?

  var viewDescription: ViewDescription {
    ViewDescription(role: "field", label: name)
  }

  var isFocusable: Bool {
    true
  }

  var declaredKeys: [KeyDeclaration] {
    opens == nil
      ? []
      : [
        KeyDeclaration(
          KeyPattern(.enter), label: "open", event: DescribedEvent(name: "open"))
      ]
  }

  var body: some View {
    Text(name)
  }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard case .paste = input else {
      return nil
    }
    return DescribedEvent(name: "paste")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    if event.name == "open", let opens {
      model.path.append(opens)
    } else {
      model.told.append(name)
    }
    return .handled
  }
}

/// An element that prints like every other.
private struct Item: CustomStringConvertible, Hashable {
  let id: Int

  var description: String {
    "item"
  }
}

/// A field that opens a layer of its own, and closes it when asked to unless the model
/// keeps its layers, noting why it was asked.
private struct Opener: DescribedView {
  let name: String
  let model: Model
  var opens: Page?

  var viewDescription: ViewDescription {
    ViewDescription(role: "opener", label: name)
  }

  var body: some View {
    Field(name: name, model: model, opens: opens)
      .layer(
        isOpen: model.openLayers.contains(name),
        policy: .exclusive,
        placement: .screen(.center),
        closeEvent: { reason in
          DescribedEvent(name: "close", value: .string("\(reason)"))
        },
        content: { Dialog(name: name, model: model) })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    if case .string(let reason)? = event.value {
      model.told.append("\(name): \(reason)")
    }
    if !model.keepsLayers {
      model.openLayers.remove(name)
    }
    return .handled
  }
}

/// The field in a screen's layer, which opens a menu of its own, under another field when
/// the model leads its dialogs with one.
private struct Dialog: View {
  let name: String
  let model: Model

  var body: some View {
    VStack(spacing: 0) {
      if model.leadsDialogs {
        Field(name: "\(name) title", model: model)
      }
      Field(name: "\(name) dialog", model: model)
        .layer(
          isOpen: model.openLayers.contains("\(name) menu"),
          policy: .exclusive,
          placement: .screen(.center),
          closeEvent: { _ in DescribedEvent(name: "close") },
          content: { Field(name: "\(name) menu", model: model) })
    }
  }
}

/// A control that opens a list of choices and takes no focus, so that it holds the keys
/// while the list is open.
private struct Choices: DescribedView {
  let model: Model

  var viewDescription: ViewDescription {
    ViewDescription(role: "choices")
  }

  var body: some View {
    TesseraCore.Text("choose")
      .layer(
        isOpen: model.openLayers.contains("choices"),
        policy: .exclusive,
        placement: .screen(.center),
        closeEvent: { _ in DescribedEvent(name: "close") },
        content: { TesseraCore.Text("one") })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    model.openLayers = []
    return .handled
  }
}

/// A stack under a layer of two views, the second of which opens a layer of its own.
private struct Framed: DescribedView {
  let model: Model

  var viewDescription: ViewDescription {
    ViewDescription(role: "framed")
  }

  var body: some View {
    NavigationStack(path: Binding(get: { model.path }, set: { model.path = $0 })) {
      Field(name: "general", model: model)
    } destination: { _ in
      Field(name: "address", model: model)
    }
    .layer(
      isOpen: model.opensLayer,
      policy: .exclusive,
      placement: .screen(.center),
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: {
        VStack(spacing: 0) {
          Field(name: "first", model: model)
          Opener(name: "second", model: model)
        }
      })
  }
}

/// A stack whose screens open layers of their own.
private struct Screens: View {
  let model: Model

  var body: some View {
    NavigationStack(path: Binding(get: { model.path }, set: { model.path = $0 })) {
      Field(name: "general", model: model)
      Opener(name: "network", model: model, opens: .network)
    } destination: { page in
      Opener(name: page == .network ? "address" : "server", model: model)
    }
    .topScreenBeside(width: model.besideWidth)
  }
}

/// A menu beside a stack of screens, and a layer above both that the program opens.
private struct Pages: DescribedView {
  let model: Model
  var hasMenu = true

  var viewDescription: ViewDescription {
    ViewDescription(role: "pages")
  }

  var body: some View {
    VStack(spacing: 0) {
      if hasMenu {
        Field(name: "menu", model: model)
      }
      NavigationStack(path: Binding(get: { model.path }, set: { model.path = $0 })) {
        Field(name: "general", model: model)
        if !model.hidesOpener {
          Field(name: "network", model: model, opens: .network)
        }
      } destination: { page in
        switch page {
        case .dns:
          Field(name: "server", model: model)
        case .network:
          Field(name: "address", model: model)
          Field(name: "proxy", model: model, opens: .proxy)
        case .note:
          TesseraCore.Text("a note")
        case .proxy:
          Field(name: "host", model: model)
          Button("Save") { model.told.append("saved") }
        }
      }
      .topScreenBeside(width: model.besideWidth)
    }
    .layer(
      isOpen: model.opensLayer,
      policy: .exclusive,
      placement: .screen(.center),
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: { Field(name: "dialog", model: model) })
  }
}

private let enter = InputEvent.key(Key(code: .enter))
private let escape = InputEvent.key(Key(code: .escape))
private let tab = InputEvent.key(Key(code: .tab))

@MainActor
private func laidOut<Root: View>(
  rows: Int = 8, @ViewBuilder _ root: @escaping () -> Root
) -> ViewGraph {
  let graph = ViewGraph(root: root, size: TerminalSize(columns: 30, rows: rows))
  graph.layoutIfNeeded()
  return graph
}

/// Makes `change` in a step of its own, as a host does.
@MainActor
private func step(_ graph: ViewGraph, _ change: () -> Void) {
  graph.beginStep()
  change()
  graph.update()
  graph.layoutIfNeeded()
}

/// Dispatches `events`, each in a step of its own.
@MainActor
private func send(_ events: InputEvent..., to graph: ViewGraph) {
  for event in events {
    step(graph) { _ = graph.dispatch(event) }
  }
}

/// The name of the view a paste reaches, which is the focused one, or `-`.
@MainActor
private func focused(_ graph: ViewGraph, _ model: Model) -> String {
  let count = model.told.count
  _ = graph.dispatch(.paste("text"))
  guard model.told.count == count + 1 else {
    return "-"
  }
  return model.told.removeLast()
}

@MainActor
private func causes(_ graph: ViewGraph) -> [FocusChange.Cause] {
  graph.focusChangesThisStep.map(\.cause)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Navigation stack focus` {
  @Test
  func `back gives focus to the control that opened the screen`() {
    let model = Model()
    let graph = laidOut { Pages(model: model) }
    send(tab, tab, to: graph)
    #expect(focused(graph, model) == "network")

    send(enter, to: graph)

    #expect(focused(graph, model) == "address")
    #expect(causes(graph) == [.screenShown])

    send(escape, to: graph)

    #expect(focused(graph, model) == "network")
    #expect(causes(graph) == [.screenReturned])
  }

  @Test
  func `back twice goes to each screen's opener in turn`() {
    let model = Model()
    let graph = laidOut { Pages(model: model) }
    send(tab, tab, enter, tab, enter, to: graph)
    #expect(focused(graph, model) == "host")

    send(escape, to: graph)
    #expect(focused(graph, model) == "proxy")

    send(escape, to: graph)
    #expect(focused(graph, model) == "network")
  }

  @Test
  func `a popped screen that is pushed again has its default focus`() {
    let model = Model()
    let graph = laidOut { Pages(model: model) }
    send(tab, tab, enter, tab, to: graph)
    #expect(focused(graph, model) == "proxy")

    send(escape, enter, to: graph)

    #expect(focused(graph, model) == "address")
  }

  @Test
  func `a stack on a screen moves focus with its own screens`() {
    let model = Model()
    let inner = Model()
    let graph = laidOut {
      NavigationStack(path: Binding(get: { model.path }, set: { model.path = $0 })) {
        Field(name: "root", model: model, opens: .network)
      } destination: { _ in
        Field(name: "above", model: model)
        NavigationStack(path: Binding(get: { inner.path }, set: { inner.path = $0 })) {
          Field(name: "opener", model: inner, opens: .dns)
        } destination: { _ in
          Field(name: "server", model: inner)
        }
      }
    }

    send(enter, to: graph)
    #expect(focused(graph, model) == "above")

    send(tab, enter, to: graph)
    #expect(focused(graph, inner) == "server")

    send(escape, to: graph)
    #expect(focused(graph, inner) == "opener")

    send(escape, to: graph)
    #expect(focused(graph, model) == "root")
  }

  @Test
  func `back to a screen whose opener is gone gives its default`() {
    let model = Model()
    let graph = laidOut { Pages(model: model) }
    send(tab, tab, enter, to: graph)

    step(graph) {
      model.hidesOpener = true
      model.path = []
    }

    #expect(focused(graph, model) == "general")
    #expect(causes(graph) == [.screenReturned])
  }

  @Test
  func `a screen with nothing to focus has no focus, and back returns to the opener`() {
    let model = Model()
    let graph = laidOut { Pages(model: model, hasMenu: false) }
    send(tab, to: graph)
    #expect(focused(graph, model) == "network")

    step(graph) { model.path = [.note] }
    #expect(graph.focusedIdentity == nil)

    send(escape, to: graph)

    #expect(model.path.isEmpty)
    #expect(focused(graph, model) == "network")
    #expect(causes(graph) == [.screenReturned])
  }

  @Test
  func `a replaced path gives the screen on top its default and keeps the root's opener`()
  {
    let model = Model()
    let graph = laidOut { Pages(model: model) }
    send(tab, tab, to: graph)

    step(graph) { model.path = [.network, .proxy] }
    #expect(focused(graph, model) == "host")
    #expect(causes(graph) == [.screenShown])

    step(graph) { model.path = [.dns] }
    #expect(focused(graph, model) == "server")
    #expect(causes(graph) == [.screenShown])

    step(graph) { model.path = [] }
    #expect(focused(graph, model) == "network")
    #expect(causes(graph) == [.screenReturned])
  }

  @Test
  func `back to a screen focuses its opener though it is scrolled out of sight`() {
    let model = Model()
    let graph = laidOut(rows: 3) {
      NavigationStack(path: Binding(get: { model.path }, set: { model.path = $0 })) {
        ScrollView {
          VStack(alignment: .leading, spacing: 0) {
            ForEach(0..<9, id: \.self) { row in
              Field(name: "row\(row)", model: model)
            }
          }
        }
      } destination: { _ in
        Field(name: "server", model: model)
      }
    }
    for _ in 0..<3 {
      send(
        .mouse(
          MouseEvent(
            kind: .scroll(.down), position: TerminalPosition(column: 0, row: 0))),
        to: graph)
    }
    #expect(focused(graph, model) == "row0")

    step(graph) { model.path = [.dns] }
    #expect(focused(graph, model) == "server")
    step(graph) { model.path = [] }

    #expect(focused(graph, model) == "row0")
  }

  @Test
  func `a screen popped while a press is held gives focus back to the opener`() {
    let model = Model()
    let graph = laidOut { Pages(model: model, hasMenu: false) }
    send(tab, enter, tab, enter, to: graph)
    let onSave = TerminalPosition(column: 2, row: 1)
    send(.mouse(MouseEvent(kind: .press(.left), position: onSave)), to: graph)
    #expect(graph.pointerCaptureIdentity != nil)

    step(graph) { model.path = [.network] }

    #expect(focused(graph, model) == "proxy")
    #expect(causes(graph) == [.screenReturned])

    send(.mouse(MouseEvent(kind: .release(.left), position: onSave)), to: graph)

    #expect(focused(graph, model) == "proxy")
    #expect(!model.told.contains("saved"))
    #expect(model.path == [.network])
  }

  @Test
  func `a screen changed under an open layer takes focus once the layer closes`() {
    let model = Model()
    let graph = laidOut { Pages(model: model) }
    send(tab, tab, to: graph)
    step(graph) { model.opensLayer = true }

    step(graph) { model.path = [.dns] }
    step(graph) { model.path = [.network] }
    #expect(focused(graph, model) == "dialog")

    step(graph) { model.opensLayer = false }

    #expect(focused(graph, model) == "address")
    #expect(causes(graph) == [.screenShown])

    step(graph) { model.opensLayer = true }
    step(graph) { model.path = [] }
    #expect(focused(graph, model) == "dialog")

    step(graph) { model.opensLayer = false }

    #expect(focused(graph, model) == "network")
    #expect(causes(graph) == [.screenReturned])
  }

  @Test
  func `a screen pushed beside the one with focus leaves focus where it is`() {
    let model = Model()
    model.besideWidth = 12
    let graph = laidOut { Pages(model: model, hasMenu: false) }
    send(tab, to: graph)

    send(enter, to: graph)

    #expect(model.path == [.network])
    #expect(focused(graph, model) == "network")
    #expect(causes(graph).isEmpty)
  }

  @Test
  func `covering the screen with focus moves it to the top screen until that one goes`() {
    let model = Model()
    model.besideWidth = 12
    let graph = laidOut { Pages(model: model, hasMenu: false) }
    send(tab, enter, to: graph)
    #expect(focused(graph, model) == "network")
    send(tab, tab, tab, to: graph)
    #expect(focused(graph, model) == "general")

    step(graph) { model.besideWidth = nil }

    #expect(focused(graph, model) == "proxy")
    #expect(causes(graph) == [.screenReturned])

    step(graph) { model.besideWidth = 12 }

    #expect(focused(graph, model) == "proxy")
    #expect(causes(graph).isEmpty)

    step(graph) { model.path = [] }

    #expect(focused(graph, model) == "general")
    #expect(causes(graph) == [.screenReturned])
  }

  @Test
  func `focus on the top screen stays while the one under it is covered and shown`() {
    let model = Model()
    model.besideWidth = 12
    let graph = laidOut { Pages(model: model, hasMenu: false) }
    send(tab, enter, tab, tab, to: graph)
    #expect(focused(graph, model) == "proxy")

    step(graph) { model.besideWidth = nil }

    #expect(focused(graph, model) == "proxy")
    #expect(causes(graph).isEmpty)

    step(graph) { model.besideWidth = 12 }

    #expect(focused(graph, model) == "proxy")
    #expect(causes(graph).isEmpty)
  }

  @Test
  func `focus off the stack stays there while screens change beside each other`() {
    let model = Model()
    let graph = laidOut { Pages(model: model) }
    #expect(focused(graph, model) == "menu")

    step(graph) {
      model.besideWidth = 12
      model.path = [.network]
    }
    #expect(focused(graph, model) == "menu")

    step(graph) { model.besideWidth = nil }
    #expect(focused(graph, model) == "menu")

    step(graph) { model.besideWidth = 12 }
    #expect(focused(graph, model) == "menu")
    #expect(causes(graph).isEmpty)

    step(graph) { model.path = [.network, .proxy] }
    step(graph) { model.path = [.network] }
    #expect(focused(graph, model) == "menu")
  }

  @Test
  func `of two stacks that change at once, the one with focus moves it`() {
    let model = Model()
    let other = Model()
    let graph = laidOut {
      HStack(spacing: 2) {
        NavigationStack(path: Binding(get: { model.path }, set: { model.path = $0 })) {
          Field(name: "left", model: model)
        } destination: { _ in
          Field(name: "leftScreen", model: model)
        }
        NavigationStack(path: Binding(get: { other.path }, set: { other.path = $0 })) {
          Field(name: "right", model: model)
        } destination: { _ in
          Field(name: "rightScreen", model: model)
        }
      }
    }

    step(graph) {
      model.path = [.dns]
      other.path = [.dns]
    }
    #expect(focused(graph, model) == "leftScreen")

    step(graph) {
      model.path = []
      other.path = []
    }
    #expect(focused(graph, model) == "left")
  }

  @Test
  func `back gives the view that last had focus on a screen beside another`() {
    let model = Model()
    model.besideWidth = 12
    let graph = laidOut { Pages(model: model, hasMenu: false) }
    send(tab, to: graph)
    step(graph) { model.path = [.network] }
    send(tab, to: graph)
    #expect(focused(graph, model) == "address")

    step(graph) { model.path = [] }

    #expect(focused(graph, model) == "network")
  }

  @Test
  func `screens of an equal element at two depths keep their own focus`() {
    let model = Model()
    let graph = laidOut { Pages(model: model, hasMenu: false) }
    step(graph) { model.path = [.network] }
    send(tab, to: graph)
    #expect(focused(graph, model) == "proxy")

    step(graph) { model.path = [.network, .network] }
    #expect(focused(graph, model) == "address")
    step(graph) { model.path = [.network] }

    #expect(focused(graph, model) == "proxy")
  }

  @Test
  func `elements that print alike do not share a screen's focus`() {
    let model = Model()
    var path = [Item(id: 1)]
    let graph = laidOut {
      NavigationStack(path: Binding(get: { path }, set: { path = $0 })) {
        Field(name: "root", model: model)
      } destination: { item in
        Field(name: "\(item.id).x", model: model)
        Field(name: "\(item.id).y", model: model)
      }
    }
    send(tab, to: graph)
    #expect(focused(graph, model) == "1.y")

    step(graph) { path = [Item(id: 2)] }

    #expect(focused(graph, model) == "2.x")
  }

  @Test
  func `a screen covered under its own layer remembers where the layer gives focus back`()
  {
    let model = Model()
    model.keepsLayers = true
    let graph = laidOut { Screens(model: model) }
    send(tab, to: graph)
    step(graph) { model.openLayers = ["network"] }
    #expect(focused(graph, model) == "network dialog")
    step(graph) { model.path = [.dns] }
    step(graph) { model.openLayers = [] }
    #expect(focused(graph, model) == "server")

    step(graph) { model.path = [] }

    #expect(focused(graph, model) == "network")
  }

  @Test
  func `Esc closes a screen's layer, and only the next one goes back`() {
    let model = Model()
    let graph = laidOut { Screens(model: model) }
    send(tab, enter, to: graph)
    step(graph) { model.openLayers = ["address"] }

    send(escape, to: graph)

    #expect(model.openLayers.isEmpty)
    #expect(model.path == [.network])
    #expect(focused(graph, model) == "address")

    send(escape, to: graph)

    #expect(model.path.isEmpty)
    #expect(focused(graph, model) == "network")
  }

  @Test
  func `a push or a pop closes the layer of the screen that leaves sight`() {
    let model = Model()
    let graph = laidOut { Screens(model: model) }
    send(tab, to: graph)
    step(graph) { model.openLayers = ["network"] }

    step(graph) { model.path = [.network] }

    #expect(model.told == ["network: anchorHidden"])
    #expect(graph.openLayers.isEmpty)
    #expect(focused(graph, model) == "address")

    step(graph) { model.openLayers = ["address"] }
    step(graph) { model.path = [] }

    #expect(graph.openLayers.isEmpty)
    #expect(focused(graph, model) == "network")
  }

  @Test
  func `a covered screen's layer is not drawn and takes no input until it is shown`() {
    let model = Model()
    model.keepsLayers = true
    let graph = laidOut { Screens(model: model) }
    send(tab, enter, to: graph)

    step(graph) { model.openLayers = ["network"] }

    #expect(graph.openLayers.map(\.frame) == [nil])
    #expect(graph.openLayers.map(\.holdsKeys) == [false])
    #expect(focused(graph, model) == "address")

    send(escape, to: graph)

    #expect(model.path.isEmpty)
    #expect(graph.openLayers.map(\.holdsKeys) == [true])
    #expect(focused(graph, model) == "network dialog")

    step(graph) { model.openLayers = [] }

    #expect(focused(graph, model) == "network")
  }

  @Test
  func `a pop past a screen whose layer is shown again gives the opener back`() {
    let model = Model()
    model.keepsLayers = true
    let graph = laidOut { Screens(model: model) }
    send(tab, enter, to: graph)
    step(graph) { model.openLayers = ["address"] }
    step(graph) { model.path = [.network, .dns] }
    step(graph) { model.path = [.network] }
    #expect(focused(graph, model) == "address dialog")

    step(graph) { model.path = [] }

    #expect(focused(graph, model) == "network")
  }

  @Test
  func `a menu in a dialog gives focus back to its opener after the screen above pops`() {
    let model = Model()
    model.keepsLayers = true
    model.leadsDialogs = true
    let graph = laidOut { Screens(model: model) }
    step(graph) { model.openLayers = ["network"] }
    step(graph) { model.path = [.network] }
    step(graph) { model.path = [] }
    send(tab, to: graph)
    #expect(focused(graph, model) == "network dialog")

    step(graph) { model.openLayers.insert("network menu") }
    step(graph) { model.openLayers.remove("network menu") }

    #expect(focused(graph, model) == "network dialog")
  }

  @Test
  func `a dialog shown again under a newer one gives focus back where that one would`() {
    let model = Model()
    model.keepsLayers = true
    let graph = laidOut { Screens(model: model) }
    step(graph) { model.openLayers = ["network"] }
    step(graph) { model.path = [.network] }
    step(graph) { model.openLayers = ["network", "address"] }
    step(graph) { model.besideWidth = 12 }
    #expect(focused(graph, model) == "address dialog")

    step(graph) { model.openLayers = [] }

    #expect(focused(graph, model) == "address")
  }

  @Test
  func `a layer of either screen covers both, and focus returns where it was`() {
    let model = Model()
    model.besideWidth = 12
    let graph = laidOut { Screens(model: model) }
    send(tab, enter, to: graph)

    step(graph) { model.openLayers = ["address"] }

    #expect(graph.focusOrder.count == 1)
    #expect(focused(graph, model) == "address dialog")

    step(graph) { model.openLayers = [] }
    send(tab, to: graph)
    #expect(focused(graph, model) == "address")
    step(graph) { model.openLayers = ["network"] }

    #expect(graph.focusOrder.count == 1)
    #expect(focused(graph, model) == "network dialog")

    send(escape, to: graph)

    #expect(model.path == [.network])
    #expect(focused(graph, model) == "address")

    // The lower screen still remembers its own view, not its layer's.
    step(graph) { model.path = [] }

    #expect(focused(graph, model) == "network")
  }

  @Test
  func `back to a screen never gives focus to a view of a layer it opened`() {
    let model = Model()
    model.besideWidth = 12
    let graph = laidOut { Screens(model: model) }
    send(tab, enter, tab, to: graph)
    #expect(focused(graph, model) == "address")
    step(graph) { model.openLayers = ["network"] }
    step(graph) { model.openLayers = ["network", "network menu"] }
    #expect(focused(graph, model) == "network menu")

    step(graph) { model.besideWidth = nil }
    send(escape, to: graph)

    #expect(model.path.isEmpty)
    #expect(focused(graph, model) == "network")
  }

  @Test
  func `popping a screen under its open layer gives the screen below its opener`() {
    let model = Model()
    model.besideWidth = 12
    let graph = laidOut { Screens(model: model) }
    send(tab, enter, to: graph)
    step(graph) { model.path = [.network, .dns] }
    #expect(focused(graph, model) == "server")
    step(graph) { model.openLayers = ["address"] }

    step(graph) { model.path = [.network] }
    #expect(graph.openLayers.map(\.returnTo) == [nil])
    step(graph) { model.path = [] }

    #expect(focused(graph, model) == "network")
  }

  @Test
  func `popping twice under a layer above the stack gives the root its opener`() {
    let model = Model()
    model.besideWidth = 12
    let graph = laidOut { Pages(model: model, hasMenu: false) }
    send(tab, enter, to: graph)
    step(graph) { model.path = [.network, .dns] }
    #expect(focused(graph, model) == "server")
    step(graph) { model.opensLayer = true }

    step(graph) { model.path = [.network] }
    step(graph) { model.path = [] }
    step(graph) { model.opensLayer = false }

    #expect(focused(graph, model) == "network")
  }

  @Test
  func
    `a layer that opens as its opener's screen pops leaves no way back to that screen`()
  {
    let model = Model()
    let graph = laidOut { Pages(model: model, hasMenu: false) }
    send(tab, enter, to: graph)
    #expect(focused(graph, model) == "address")

    step(graph) {
      model.path = []
      model.opensLayer = true
    }

    #expect(focused(graph, model) == "dialog")
    #expect(graph.openLayers.map(\.returnTo) == [nil])

    step(graph) { model.opensLayer = false }

    #expect(focused(graph, model) == "network")
  }

  @Test
  func `a layer opened above a stack keeps its way back while the stack changes below`() {
    let model = Model()
    let graph = laidOut { Framed(model: model) }
    step(graph) { model.path = [.network] }
    step(graph) { model.opensLayer = true }
    send(tab, to: graph)
    step(graph) { model.path = [] }
    #expect(focused(graph, model) == "second")

    step(graph) { model.openLayers = ["second"] }
    step(graph) { model.openLayers = [] }

    #expect(focused(graph, model) == "second")
  }

  @Test
  func `back past a list of choices gives the screen the view it had focus on`() {
    let model = Model()
    let graph = laidOut {
      NavigationStack(path: Binding(get: { model.path }, set: { model.path = $0 })) {
        Field(name: "general", model: model)
        Field(name: "network", model: model)
        Choices(model: model)
      } destination: { _ in
        Field(name: "address", model: model)
      }
    }
    send(tab, to: graph)
    step(graph) { model.openLayers = ["choices"] }

    step(graph) { model.path = [.network] }
    step(graph) { model.path = [] }

    #expect(focused(graph, model) == "network")
  }

  @Test
  func `a pushed screen gives focus to the view it prefers`() {
    let model = Model()
    let graph = laidOut {
      NavigationStack(path: Binding(get: { model.path }, set: { model.path = $0 })) {
        Field(name: "general", model: model)
      } destination: { _ in
        Field(name: "address", model: model)
        Field(name: "proxy", model: model).prefersDefaultFocus()
      }
    }

    step(graph) { model.path = [.network] }

    #expect(focused(graph, model) == "proxy")
  }
}
