import Tessera
import TesseraCore
import TesseraTerminalInput
import Testing

/// An object a layer's content holds, to tell whether the graph let go of it.
private final class Token {}

/// What the page shows, and what its views were told and last drew of their focus.
private final class Told {
  var lines: [String] = []
  /// Whether each field drew itself as focused, by its name.
  var focusDrawn: [String: Bool] = [:]
  /// The names of the open layers.
  var open: Set<String> = []
  /// The names of the views left out of the page.
  var hidden: Set<String> = []
  var scrollRow = 0
  /// The row a field that reveals one holds in sight.
  var revealRow: Int?
  var rebuilt = false
  var policy = LayerPolicy.exclusive
}

/// A view that may take focus, declares keys, and takes a paste while it is focused.
private struct Field: DescribedView {
  let name: String
  let told: Told
  var takesFocus = true
  var keys: [Character: String] = [:]
  var captures = false
  var revealRow: Int?
  var token: Token?

  var viewDescription: ViewDescription {
    ViewDescription(role: "field", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var capturesInput: Bool {
    captures
  }

  var revealRect: Rect? {
    revealRow.map { Rect(column: 0, row: $0, columns: 1, rows: 1) }
  }

  var declaredKeys: [KeyDeclaration] {
    keys.sorted { $0.key < $1.key }.map { key, event in
      KeyDeclaration(
        KeyPattern(.character(key)), label: event, event: DescribedEvent(name: event))
    }
  }

  var body: some View {
    EnvironmentReader { environment in
      TextRows(shown(focused: environment.isFocused))
    }
  }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard case .paste = input else {
      return nil
    }
    return DescribedEvent(name: "paste")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("\(name): \(event.name)")
    return .handled
  }

  /// The text the field shows, recording that it drew itself `focused`.
  private func shown(focused: Bool) -> String {
    told.focusDrawn[name] = focused
    return focused ? "[\(name)]" : name
  }
}

/// The owner of a layer: it draws `page`, takes no focus unless told to, and holds
/// `layered` in a layer above the page while `told.open` has its name.
private struct Owner<Page: View, Layered: View>: DescribedView {
  let name: String
  let told: Told
  var keys: [Character: String] = [:]
  @ViewBuilder var page: Page
  @ViewBuilder var layered: () -> Layered

  var viewDescription: ViewDescription {
    ViewDescription(role: "owner", label: name)
  }

  var declaredKeys: [KeyDeclaration] {
    keys.map { key, event in
      KeyDeclaration(
        KeyPattern(.character(key)), label: event, event: DescribedEvent(name: event))
    }
  }

  var body: some View {
    page.layer(
      isOpen: told.open.contains(name),
      policy: told.policy,
      placement: .screen(.center),
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: layered)
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("\(name): \(event.name)")
    return .handled
  }
}

/// A view with Escape as its only key: one that takes focus and declares it, or, `drawn`,
/// one that takes none and draws the key itself, as a button does.
private struct Escaping: DescribedView {
  var drawn: Bool

  var viewDescription: ViewDescription {
    ViewDescription(role: "escaping")
  }

  var isFocusable: Bool {
    !drawn
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.escape), label: "cancel", event: DescribedEvent(name: "cancel"),
        isDrawn: drawn)
    ]
  }

  var body: some View {
    TextRows("cancel")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A view that compares equal to every other, so an update passes it over.
private struct Unchanging<Content: View>: View, Equatable {
  let content: Content

  var body: some View {
    content
  }

  static func == (_: Self, _: Self) -> Bool {
    true
  }
}

private let tab = InputEvent.key(Key(code: .tab))
private let backTab = InputEvent.key(Key(code: .tab, modifiers: .shift))

private func key(_ character: Character) -> InputEvent {
  .key(Key(code: .character(character)))
}

@MainActor
private func laidOut<Root: View>(
  rows: Int = 8, @ViewBuilder _ root: @escaping () -> Root
) -> ViewGraph {
  let graph = ViewGraph(root: root, size: TerminalSize(columns: 20, rows: rows))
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

/// The name of the view a paste reaches, which is the focused one, or `-`.
@MainActor
private func focused(_ graph: ViewGraph, _ told: Told) -> String {
  let count = told.lines.count
  _ = graph.dispatch(.paste("text"))
  guard told.lines.count == count + 1 else {
    return "-"
  }
  return String(told.lines.removeLast().prefix { $0 != ":" })
}

@MainActor
private func causes(_ graph: ViewGraph) -> [FocusChange.Cause] {
  graph.focusChangesThisStep.map(\.cause)
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct LayerFocusTests {
  @Test
  func `focus moves into a layer that opens and back to its opener when it closes`() {
    let told = Told()
    let graph = laidOut {
      VStack(spacing: 0) {
        Field(name: "first", told: told)
        Owner(name: "menu", told: told) {
          Field(name: "opener", told: told)
        } layered: {
          Field(name: "plain", told: told)
          Field(name: "preferred", told: told).prefersDefaultFocus()
        }
      }
    }
    _ = graph.dispatch(tab)
    step(graph) { told.open = ["menu"] }

    #expect(focused(graph, told) == "preferred")
    #expect(causes(graph) == [.layerOpened])
    #expect(
      told.focusDrawn == [
        "first": false, "opener": false, "plain": false,
        "preferred": true,
      ])

    step(graph) { told.open = [] }

    #expect(focused(graph, told) == "opener")
    #expect(causes(graph) == [.layerClosed])
    #expect(told.focusDrawn["opener"] == true)
  }

  @Test
  func `a layer whose opener is gone gives focus to the default of the page`() {
    let told = Told()
    let graph = laidOut {
      VStack(spacing: 0) {
        Field(name: "first", told: told)
        if !told.hidden.contains("opener") {
          Field(name: "opener", told: told)
        }
        Field(name: "default", told: told).prefersDefaultFocus()
        Owner(name: "menu", told: told) {
          TextRows("menu")
        } layered: {
          Field(name: "item", told: told)
        }
      }
    }
    _ = graph.dispatch(backTab)
    #expect(focused(graph, told) == "opener")
    step(graph) { told.open = ["menu"] }
    step(graph) { told.hidden = ["opener"] }
    #expect(focused(graph, told) == "item")

    step(graph) { told.open = [] }

    #expect(focused(graph, told) == "default")
    #expect(causes(graph) == [.layerClosed])
  }

  @Test
  func `an opener scrolled away has focus again and is in sight once its layer closes`() {
    let told = Told()
    let offset = Binding(
      get: { TerminalPosition(column: 0, row: told.scrollRow) },
      set: { told.scrollRow = $0.row })
    let graph = laidOut {
      VStack(spacing: 0) {
        Field(name: "first", told: told)
        ScrollView(offset: offset) {
          VStack(spacing: 0) {
            TextRows("r0")
            TextRows("r1")
            TextRows("r2")
            Field(name: "opener", told: told)
          }
        }
        .frame(height: 2)
        Owner(name: "menu", told: told) {
          TextRows("menu")
        } layered: {
          Field(name: "item", told: told)
        }
      }
    }
    step(graph) { told.scrollRow = 2 }
    _ = graph.dispatch(tab)
    let opener = graph.focusedIdentity
    #expect(focused(graph, told) == "opener")
    step(graph) { told.open = ["menu"] }
    step(graph) { told.scrollRow = 0 }
    #expect(focused(graph, told) == "item")

    step(graph) { told.open = [] }

    #expect(focused(graph, told) == "opener")
    #expect(graph.focusOrder.contains { $0 == opener })
    #expect(told.scrollRow == 2)
  }

  @Test
  func
    `a layer whose owner holds the keys closes without scrolling to the view under it`()
  {
    let told = Told()
    let offset = Binding(
      get: { TerminalPosition(column: 0, row: told.scrollRow) },
      set: { told.scrollRow = $0.row })
    let graph = laidOut {
      VStack(spacing: 0) {
        ScrollView(offset: offset) {
          VStack(spacing: 0) {
            TextRows("r0")
            TextRows("r1")
            Field(name: "a\nb\nc", told: told)
            TextRows("r5")
            TextRows("r6")
            TextRows("r7")
          }
        }
        .frame(height: 4)
        Owner(name: "menu", told: told) {
          TextRows("menu")
        } layered: {
          TextRows("rows")
        }
      }
    }
    _ = graph.dispatch(tab)
    // The program leaves the focused view partly in sight.
    step(graph) { told.scrollRow = 3 }
    step(graph) { told.open = ["menu"] }
    step(graph) { told.open = [] }

    #expect(causes(graph) == [.layerClosed])
    #expect(told.focusDrawn["a\nb\nc"] == true)
    #expect(told.scrollRow == 3)
  }

  @Test
  func
    `the reveal rectangle that moves as a layer's owner hands focus back keeps a scroll`()
  {
    let told = Told()
    told.revealRow = 0
    let offset = Binding(
      get: { TerminalPosition(column: 0, row: told.scrollRow) },
      set: { told.scrollRow = $0.row })
    let graph = laidOut {
      VStack(spacing: 0) {
        ScrollView(offset: offset) {
          VStack(spacing: 0) {
            Field(name: "a\nb\nc", told: told, revealRow: told.revealRow)
            TextRows("r3")
            TextRows("r4")
            TextRows("r5")
            TextRows("r6")
            TextRows("r7")
          }
        }
        .frame(height: 4)
        Owner(name: "menu", told: told, keys: ["s": "select"]) {
          TextRows("menu")
        } layered: {
          TextRows("rows")
        }
      }
    }
    _ = graph.dispatch(tab)
    step(graph) { told.open = ["menu"] }
    // What a row of the menu made of the page, which its owner's event then closes.
    step(graph) { told.scrollRow = 4 }
    step(graph) {
      _ = graph.dispatch(key("s"))
      told.revealRow = 1
      told.open = []
    }

    #expect(told.lines == ["menu: select"])
    #expect(told.scrollRow == 4)
  }

  @Test
  func `a middle layer that closes passes its opener on to the layer above it`() {
    let told = Told()
    let graph = laidOut { threeLayers(told) }
    _ = graph.dispatch(tab)
    step(graph) { told.open = ["a"] }
    _ = graph.dispatch(tab)
    step(graph) { told.open = ["a", "b"] }
    step(graph) { told.open = ["a", "b", "c"] }

    step(graph) { told.open = ["a", "c"] }

    #expect(focused(graph, told) == "c1")
    #expect(causes(graph).isEmpty)

    step(graph) { told.open = ["a"] }

    #expect(focused(graph, told) == "a2")

    step(graph) { told.open = [] }

    #expect(focused(graph, told) == "p2")
  }

  @Test
  func `several layers closed at once give focus back to the opener of the lowest`() {
    let told = Told()
    let graph = laidOut { threeLayers(told) }
    _ = graph.dispatch(tab)
    for open: Set in [["a"], ["a", "b"], ["a", "b", "c"]] {
      step(graph) { told.open = open }
      _ = graph.dispatch(tab)
    }

    step(graph) { told.open = [] }

    #expect(focused(graph, told) == "p2")
    #expect(causes(graph) == [.layerClosed])
  }

  @Test
  func `a layer that replaces another in one update gives focus back to its opener`() {
    let told = Told()
    let graph = laidOut { threeLayers(told) }
    _ = graph.dispatch(tab)
    step(graph) { told.open = ["a"] }

    step(graph) { told.open = ["b"] }

    #expect(focused(graph, told) == "b1")
    #expect(causes(graph) == [.layerOpened])

    step(graph) { told.open = [] }

    #expect(focused(graph, told) == "p2")
    #expect(causes(graph) == [.layerClosed])
  }

  @Test
  func `a layer open in the first frame has focus and gives it to the page's default`() {
    let told = Told()
    told.open = ["a"]
    let graph = laidOut { threeLayers(told) }

    #expect(focused(graph, told) == "a1")
    #expect(causes(graph) == [.layerOpened])
    #expect(told.focusDrawn["p1"] == false)

    step(graph) { told.open = [] }

    #expect(focused(graph, told) == "p1")
    #expect(causes(graph) == [.layerClosed])
  }

  @Test
  func `an owner that takes no focus has the keys of a layer without a focusable view`() {
    let told = Told()
    let graph = laidOut {
      Owner(name: "around", told: told, keys: ["x": "expand"]) {
        VStack(spacing: 0) {
          Field(name: "page", told: told)
          Owner(name: "menu", told: told, keys: ["j": "next"]) {
            TextRows("menu")
          } layered: {
            Field(name: "item", told: told, takesFocus: told.rebuilt)
          }
        }
      } layered: {
        EmptyView()
      }
    }
    step(graph) { told.open = ["menu"] }

    #expect(causes(graph) == [.layerOpened])
    let offers = graph.keyOffers(for: Key(code: .character("j")))
    #expect(offers.map(\.node) == [graph.focusedIdentity])
    #expect(offers.map(\.stage) == [.focused])
    #expect(graph.keyDeclarations().map(\.declaration.label) == ["next", "close"])
    #expect(graph.dispatch(key("j")) == .handled)
    #expect(graph.dispatch(key("x")) == .handled)
    #expect(told.lines == ["menu: next"])
    #expect(graph.focusOrder.isEmpty)

    step(graph) { told.rebuilt = true }

    #expect(focused(graph, told) == "item")
    #expect(causes(graph) == [.defaultFocus])

    step(graph) { told.open = [] }

    #expect(focused(graph, told) == "page")
  }

  @Test
  func `tab and shift-tab stay inside a layer`() {
    let told = Told()
    let graph = laidOut { threeLayers(told) }
    step(graph) { told.open = ["a"] }

    let reached = [tab, tab, backTab, backTab].map { event in
      _ = graph.dispatch(event)
      return focused(graph, told)
    }

    #expect(reached == ["a2", "a1", "a2", "a1"])
  }

  @Test
  func `no key reaches the page while a layer is open`() {
    let told = Told()
    let graph = laidOut {
      Owner(name: "menu", told: told) {
        VStack(spacing: 0) {
          Field(name: "list", told: told, keys: ["j": "next"])
          Field(name: "save", told: told, takesFocus: false, keys: ["s": "press"])
        }
        .keyBinding("y", label: "yank") { told.lines.append("program: yank") }
      } layered: {
        Field(name: "item", told: told, keys: ["i": "pick"])
      }
    }
    let onPage = [key("j"), key("s"), key("y")]
    #expect(onPage.map { graph.dispatch($0) } == [.handled, .handled, .handled])
    told.lines = []
    step(graph) { told.open = ["menu"] }

    #expect(onPage.map { graph.dispatch($0) } == [.handled, .handled, .handled])
    #expect(told.lines.isEmpty)
    #expect(
      ["j", "s", "y"].flatMap { graph.keyOffers(for: Key(code: .character($0))) }.isEmpty)
    #expect(graph.keyDeclarations().map(\.declaration.label) == ["pick", "close"])
    #expect(graph.dispatch(key("i")) == .handled)
  }

  @Test
  func `the legend lists close for the topmost layer alone while one is open`() {
    let told = Told()
    let graph = laidOut {
      Owner(name: "outer", told: told) {
        Field(name: "page", told: told, keys: ["j": "next"])
      } layered: {
        Owner(name: "inner", told: told) {
          Field(name: "list", told: told, keys: ["i": "pick"])
        } layered: {
          Field(name: "item", told: told, keys: ["x": "drop"])
        }
      }
    }
    func legend() -> [String] {
      DeclaredKey.legendKeys(from: graph.keyDeclarations()).map(\.declaration.label)
    }

    #expect(legend() == ["next"])
    #expect(graph.openLayers.isEmpty)
    let onPage = graph.focusedIdentity

    step(graph) { told.open = ["outer"] }

    #expect(legend() == ["pick", "close"])
    #expect(graph.openLayers.map(\.holdsKeys) == [true])
    let inOuter = graph.focusedIdentity

    step(graph) { told.open = ["outer", "inner"] }

    #expect(legend() == ["drop", "close"])
    let nested = graph.openLayers
    #expect(nested.map(\.holdsKeys) == [false, true])
    #expect(nested.map(\.returnTo) == [onPage, inOuter])
    #expect(nested[0].root.isPrefix(of: nested[1].owner))
    #expect(nested[1].owner.isPrefix(of: nested[1].root))
    let closes = graph.keyDeclarations().filter { $0.declaration.label == "close" }
    #expect(closes.map(\.node) == [nested[1].owner])

    step(graph) { told.open = [] }

    #expect(legend() == ["next"])
    #expect(graph.openLayers.isEmpty)
  }

  @Test(arguments: [(false, ["cancel"]), (true, [])])
  func `an escape a view in the layer declares or draws stands in for close`(
    drawn: Bool, listed: [String]
  ) {
    let told = Told()
    let graph = laidOut {
      Owner(name: "menu", told: told) {
        Field(name: "page", told: told)
      } layered: {
        Escaping(drawn: drawn)
      }
    }

    step(graph) { told.open = ["menu"] }

    #expect(
      DeclaredKey.legendKeys(from: graph.keyDeclarations()).map(\.declaration.label)
        == listed)
  }

  @Test
  func `a view that captures input leaves no close key though it declares no key`() {
    let told = Told()
    let graph = laidOut {
      Owner(name: "menu", told: told) {
        Field(name: "page", told: told)
      } layered: {
        Field(name: "editor", told: told, captures: true)
      }
    }

    step(graph) { told.open = ["menu"] }

    #expect(graph.keyDeclarations().isEmpty)
  }

  @Test
  func `an owner removed with its open layer gives focus back to the page`() {
    let told = Told()
    let graph = laidOut {
      VStack(spacing: 0) {
        Field(name: "p1", told: told)
        Field(name: "p2", told: told)
        if !told.hidden.contains("menu") {
          Owner(name: "menu", told: told) {
            TextRows("menu")
          } layered: {
            Field(name: "item", told: told)
          }
        }
      }
    }
    _ = graph.dispatch(tab)
    step(graph) { told.open = ["menu"] }

    step(graph) { told.hidden = ["menu"] }

    #expect(focused(graph, told) == "p2")
    #expect(causes(graph) == [.layerClosed])
    #expect(graph.focusOrder.count == 2)
  }

  @Test
  func `a closed layer leaves none of its views alive`() {
    let told = Told()
    weak var kept: Token?
    var token: Token? = Token()
    kept = token
    let graph = laidOut {
      Owner(name: "menu", told: told) {
        Field(name: "page", told: told)
      } layered: {
        Field(name: "i1", told: told, token: token)
        Field(name: "i2", told: told, token: token)
      }
    }
    step(graph) { told.open = ["menu"] }
    _ = graph.dispatch(tab)
    #expect(kept != nil)

    step(graph) {
      told.open = []
      token = nil
    }

    #expect(kept == nil)
  }

  @Test
  func `a move of focus in a layer is drawn though its owner did not change`() {
    let told = Told()
    told.open = ["a"]
    let graph = laidOut { Unchanging(content: threeLayers(told)) }

    _ = graph.dispatch(tab)
    graph.update()

    #expect(told.focusDrawn["a1"] == false)
    #expect(told.focusDrawn["a2"] == true)
  }

  @Test
  func `a layer built again with the same identity is a new layer`() {
    let told = Told()
    let graph = laidOut {
      VStack(spacing: 0) {
        Field(name: "p1", told: told)
        Field(name: "p2", told: told)
        if told.open.isEmpty {
          TextRows("closed")
        } else {
          rebuildable(told)
        }
      }
    }
    _ = graph.dispatch(tab)
    step(graph) { told.open = ["menu"] }
    _ = graph.dispatch(tab)
    #expect(focused(graph, told) == "i2")
    let order = graph.focusOrder

    step(graph) { told.rebuilt = true }

    #expect(graph.focusOrder == order)
    #expect(focused(graph, told) == "i1")
    #expect(causes(graph) == [.layerOpened])
    #expect(told.focusDrawn["i2"] == false)

    step(graph) { told.open = [] }

    #expect(focused(graph, told) == "p2")
  }

  @Test
  func `a layer opened inside a layer is above it and closes with it`() {
    let told = Told()
    told.open = ["outer", "inner"]
    let graph = laidOut {
      Owner(name: "outer", told: told) {
        Field(name: "page", told: told)
      } layered: {
        Owner(name: "inner", told: told) {
          Field(name: "dialog", told: told)
        } layered: {
          Field(name: "choice", told: told)
        }
      }
    }
    #expect(focused(graph, told) == "choice")

    step(graph) { told.open = ["outer"] }
    #expect(focused(graph, told) == "dialog")

    step(graph) { told.open = ["outer", "inner"] }
    #expect(focused(graph, told) == "choice")

    step(graph) { told.open = ["inner"] }
    #expect(focused(graph, told) == "page")
    #expect(causes(graph) == [.layerClosed])
  }

  @Test
  func `an open layer is laid out again over a surface that changed size`() {
    let told = Told()
    told.open = ["a"]
    let graph = laidOut(rows: 1) { threeLayers(told) }
    #expect(graph.focusOrder.count == 1)

    graph.resize(to: TerminalSize(columns: 20, rows: 8))

    #expect(graph.needsLayout)
    #expect(graph.focusOrder.count == 2)
    #expect(!graph.needsLayout)
  }

  @Test
  func `a layer gives focus back when its policy no longer takes it`() {
    let told = Told()
    let graph = laidOut { threeLayers(told) }
    step(graph) {
      told.policy = .passive
      told.open = ["a"]
    }
    #expect(focused(graph, told) == "p1")
    #expect(graph.focusOrder.count == 2)

    step(graph) { told.policy = .exclusive }
    #expect(focused(graph, told) == "a1")

    step(graph) { told.policy = .passive }
    #expect(focused(graph, told) == "p1")
  }
}

/// A page with the fields `p1` and `p2` and the owners `a`, `b` and `c`, each with two
/// fields in its layer.
@MainActor
private func threeLayers(_ told: Told) -> some View {
  VStack(spacing: 0) {
    Field(name: "p1", told: told)
    Field(name: "p2", told: told)
    ForEach(["a", "b", "c"], id: \.self) { name in
      Owner(name: name, told: told) {
        TextRows(name)
      } layered: {
        VStack(spacing: 0) {
          Field(name: "\(name)1", told: told)
          Field(name: "\(name)2", told: told)
        }
      }
    }
  }
}

/// The owner `menu`, of another type once `told.rebuilt`, so the graph builds it and its
/// layer again with the identities they had.
@MainActor
private func rebuildable(_ told: Told) -> AnyView {
  if told.rebuilt {
    AnyView(
      Owner(name: "menu", told: told) {
        TextRows("menu")
      } layered: {
        HStack(spacing: 1) {
          Field(name: "i1", told: told)
          Field(name: "i2", told: told)
        }
      })
  } else {
    AnyView(
      Owner(name: "menu", told: told) {
        TextRows("menu")
      } layered: {
        VStack(spacing: 0) {
          Field(name: "i1", told: told)
          Field(name: "i2", told: told)
        }
      })
  }
}
