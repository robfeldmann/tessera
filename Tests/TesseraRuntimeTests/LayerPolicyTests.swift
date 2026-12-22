import Tessera
@_spi(Kinds) import TesseraCore
import TesseraTerminalBuffer
import TesseraTerminalInput
import Testing

/// What the page shows, and what its views were told.
private final class Told {
  var lines: [String] = []
  /// The names of the open layers.
  var open: Set<String> = []
  /// The names of the views left out of the page.
  var hidden: Set<String> = []

  /// The lines since the last call.
  func take() -> [String] {
    defer { lines = [] }
    return lines
  }
}

/// A row of cells that takes focus, presses, the wheel and a paste, and records what it is
/// told. It fills its cells with `*` while it is focused, else with `>` while the pointer rests on
/// it.
private struct Pad: DescribedView {
  let name: String
  let told: Told
  var width = 6
  var takesFocus = true
  var takesPresses = true
  /// The keys the view takes while it is offered them.
  var takes: [KeyCode] = []
  /// The keys the view declares.
  var declares: [KeyCode] = []

  var viewDescription: ViewDescription {
    ViewDescription(role: "pad", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var pointerInterest: PointerInterest {
    takesPresses ? [.presses, .hover, .wheel] : []
  }

  var declaredKeys: [KeyDeclaration] {
    declares.map { code in
      KeyDeclaration(
        KeyPattern(code), label: "\(code)",
        event: DescribedEvent(name: "\(code) declared"))
    }
  }

  var body: some View {
    EnvironmentReader { environment in
      Text(
        shown(focused: environment.isFocused, hovered: environment.hoveredPart != nil))
    }
  }

  func hoverPart(at pointer: PointerEvent) -> Int? {
    0
  }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    switch input {
    case .key(let key) where takes.contains(key.code): DescribedEvent(name: "\(key.code)")
    case .paste: DescribedEvent(name: "paste")
    default: nil
    }
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    switch pointer.kind {
    case .press: DescribedEvent(name: "press")
    case .scroll: DescribedEvent(name: "scroll")
    case .drag, .move, .release: nil
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("\(name): \(event.name)")
    return .handled
  }

  private func shown(focused: Bool, hovered: Bool) -> String {
    let fill = focused ? "*" : hovered ? ">" : "."
    return name + String(repeating: fill, count: max(0, width - name.count))
  }
}

/// One blank cell that asks for the terminal's cursor whenever it is drawn.
private struct CaretMark: LeafView {
  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: 1, rows: 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    region.requestCursor(at: TerminalPosition(column: 0, row: 0))
  }
}

/// The owner of a layer: it draws `page` and holds `layered` in a layer while `told.open`
/// has its name.
private struct Host<Page: View, Layered: View>: DescribedView {
  let name: String
  let told: Told
  let policy: LayerPolicy
  var placement = LayerPlacement.besideOwner(.below)
  @ViewBuilder var page: Page
  @ViewBuilder var layered: () -> Layered

  var viewDescription: ViewDescription {
    ViewDescription(role: "host", label: name)
  }

  var body: some View {
    page.layer(
      isOpen: told.open.contains(name), policy: policy, placement: placement,
      avoidsFocus: placement == .screen(.bottom),
      closeEvent: { DescribedEvent(name: "close \($0)") }, content: layered)
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("\(name): \(event.name)")
    told.open.remove(name)
    return .handled
  }
}

/// An app that shows `page` and records the input it applied.
private final class PageApp<Page: View>: Application {
  private(set) var applied: [InputEvent] = []
  private let page: () -> Page

  var body: some View {
    page()
  }

  init(@ViewBuilder page: @escaping () -> Page) {
    self.page = page
  }

  func apply(_ event: InputEvent) {
    applied.append(event)
  }
}

/// An app on screen, driven one step at a time.
@MainActor
private final class Stage<Page: View> {
  let app: PageApp<Page>
  let graph: ViewGraph
  private let size: TerminalSize
  private let told: Told

  /// The name of the view a paste reaches, which is the focused one.
  var focused: String? {
    let count = told.lines.count
    _ = graph.dispatch(.paste("text"))
    return told.lines.count == count + 1
      ? String(told.lines.removeLast().prefix { $0 != ":" }) : nil
  }

  init(
    _ told: Told, columns: Int = 8, rows: Int = 6,
    @ViewBuilder _ page: @escaping () -> Page
  ) {
    self.told = told
    let app = PageApp(page: page)
    size = TerminalSize(columns: columns, rows: rows)
    self.app = app
    graph = ViewGraph(root: { app.body }, size: size)
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ events: InputEvent...) -> [EventDisposition] {
    events.map { event in
      let disposition = Step.run(
        app, graph: graph, event: event, time: nil, isolation: MainActor.shared)
      graph.layoutIfNeeded()
      return disposition
    }
  }

  /// Makes `change` in a step of its own, as an effect that ends does.
  func change(_ change: () -> Void) {
    graph.beginStep()
    change()
    graph.update()
    graph.layoutIfNeeded()
  }

  /// Where the terminal's cursor is, or `nil` while it is hidden.
  func cursor() -> TerminalPosition? {
    draw().cursor
  }

  /// The rows on screen, without the blank cells at their ends.
  func picture() -> [String] {
    let buffer = draw().buffer
    return (0..<size.rows).map { row in
      let cells = (0..<size.columns).map { column -> String in
        if case .grapheme(let grapheme) = buffer[row, column].content {
          return grapheme
        }
        return " "
      }
      return String(cells.joined().reversed().drop { $0 == " " }.reversed())
    }
  }

  private func draw() -> (buffer: Buffer, cursor: TerminalPosition?) {
    var buffer = Buffer(size: size)
    var cursorPosition: TerminalPosition?
    withUnsafeMutablePointer(to: &buffer) { bufferStorage in
      withUnsafeMutablePointer(to: &cursorPosition) { cursorStorage in
        graph.render(into: Frame(buffer: bufferStorage, cursorPosition: cursorStorage))
      }
    }
    return (buffer, cursorPosition)
  }
}

private let backTab = InputEvent.key(Key(code: .tab, modifiers: .shift))
private let down = InputEvent.key(Key(code: .down))
private let enter = InputEvent.key(Key(code: .enter))
private let escape = InputEvent.key(Key(code: .escape))
private let tab = InputEvent.key(Key(code: .tab))
private let x = InputEvent.key(Key(code: .character("x")))

private func mouse(_ kind: MouseEventKind, _ column: Int, _ row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

/// Three fields on three rows, the second of which owns the layer `card`, below it and so
/// over the third. The layer holds `a` and `b` side by side on its first row and a blank
/// row.
@MainActor
private func cardStage(
  _ told: Told, _ policy: LayerPolicy, takes: [KeyCode] = [], declares: [KeyCode] = []
) -> Stage<some View> {
  Stage(told, columns: 12) {
    VStack(alignment: .leading, spacing: 0) {
      Pad(name: "p1", told: told, takes: [.character("x"), .down, .enter])
      Host(name: "card", told: told, policy: policy) {
        Pad(name: "p2", told: told)
      } layered: {
        VStack(alignment: .leading, spacing: 0) {
          HStack(spacing: 0) {
            Pad(name: "a", told: told, width: 3, takes: takes, declares: declares)
            Pad(name: "b", told: told, width: 3)
          }
          Text("      ")
        }
      }
      Pad(name: "p3", told: told, width: 12)
    }
    .keyBinding("q", label: "quit") { told.lines.append("program: quit") }
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct LayerPolicyTests {
  // MARK: Shared

  @Test
  func
    `a shared layer takes focus, and Tab goes through it after the control it follows`()
  {
    let told = Told()
    let stage = cardStage(told, .shared)
    stage.change { told.open = ["card"] }
    #expect(stage.picture() == ["p1....", "p2....", "a**b........", "", "", ""])

    var focused: [String?] = []
    for key in [tab, tab, tab, tab, tab, backTab, backTab] {
      stage.send(key)
      focused.append(stage.focused)
    }

    #expect(focused == ["b", "p3", "p1", "p2", "a", "p2", "p1"])
    #expect(told.lines.isEmpty)
    #expect(told.open == ["card"])
  }

  @Test
  func `Escape closes a shared layer while it has focus, after a view that declares it`()
  {
    let told = Told()
    told.open = ["card"]
    let stage = cardStage(told, .shared)
    #expect(stage.send(escape) == [.handled])
    #expect(told.take() == ["card: close escape"])
    #expect(stage.focused == "p1")

    told.open = ["card"]
    let declaring = cardStage(told, .shared, declares: [.escape])
    #expect(declaring.send(escape) == [.handled])
    #expect(told.take() == ["a: escape declared"])

    let withoutFocus = cardStage(told, .shared)
    withoutFocus.send(tab, tab)
    #expect(withoutFocus.focused == "p3")
    #expect(withoutFocus.send(escape) == [.ignored])
    #expect(told.take().isEmpty)
    #expect(withoutFocus.app.applied == [escape])
    #expect(told.open == ["card"])
  }

  @Test
  func `a shared layer leaves the page its declared keys, presses and wheel`() {
    let told = Told()
    told.open = ["card"]
    let stage = cardStage(told, .shared)
    #expect(stage.focused == "a")

    stage.send(.key(Key(code: .character("q"))))
    stage.send(mouse(.scroll(.down), 1, 0), mouse(.press(.left), 1, 0))

    #expect(told.take() == ["program: quit", "p1: scroll", "p1: press"])
    #expect(stage.focused == "p1")
    #expect(told.open == ["card"])

    stage.send(mouse(.release(.left), 1, 0), mouse(.press(.left), 4, 2))
    #expect(told.take() == ["b: press"])
    #expect(stage.focused == "b")
  }

  // MARK: Companion

  @Test
  func
    `a companion layer answers its keys before Tab and the field, which gets the rest`()
  {
    let told = Told()
    told.open = ["card"]
    let taking = cardStage(
      told, .companion, takes: [.down, .enter, .tab, .character("x")])
    #expect(taking.focused == "p1")
    taking.send(down, enter, tab, x)
    #expect(
      told.take() == ["a: down", "a: enter", "a: tab", "p1: character(\"x\")"])
    #expect(taking.focused == "p1")

    // What the layer takes no key for goes on to the field, and to Tab.
    let refusing = cardStage(told, .companion)
    refusing.send(down, tab)
    #expect(told.take() == ["p1: down"])
    #expect(refusing.focused == "p2")
    #expect(told.open == ["card"])
  }

  @Test
  func `Escape closes a companion layer and leaves focus in the field`() {
    let told = Told()
    told.open = ["card"]
    let stage = cardStage(told, .companion)

    #expect(stage.send(escape) == [.handled])

    #expect(told.take() == ["card: close escape"])
    #expect(stage.focused == "p1")
    #expect(stage.app.applied.isEmpty)
    #expect(stage.send(escape) == [.ignored])
  }

  @Test
  func
    `a press beside a companion layer closes it and goes on, and the wheel only goes on`()
  {
    let told = Told()
    told.open = ["card"]
    let stage = cardStage(told, .companion)

    stage.send(mouse(.scroll(.down), 1, 1))
    #expect(told.take() == ["p2: scroll"])
    #expect(told.open == ["card"])

    stage.send(mouse(.press(.left), 1, 1))
    #expect(told.take() == ["card: close outsidePress", "p2: press"])
    #expect(stage.focused == "p2")
    #expect(told.open.isEmpty)
  }

  @Test
  func `a press on a companion layer reaches its view and leaves focus in the field`() {
    let told = Told()
    told.open = ["card"]
    let stage = cardStage(told, .companion)

    stage.send(mouse(.move, 4, 2))
    #expect(stage.picture()[2] == "a..b>>......")
    #expect(
      stage.send(
        mouse(.press(.left), 4, 2), mouse(.release(.left), 4, 2),
        mouse(.press(.left), 4, 3)) == [.handled, .handled, .handled])

    #expect(told.take() == ["b: press"])
    #expect(stage.focused == "p1")
    #expect(told.open == ["card"])
    #expect(stage.app.applied.isEmpty)
  }

  // MARK: Passive

  @Test
  func `a passive layer takes no key and no focus, and its views take presses`() {
    let told = Told()
    told.open = ["card"]
    let stage = cardStage(
      told, .passive, takes: [.character("x"), .down], declares: [.enter])
    #expect(stage.focused == "p1")

    #expect(stage.send(escape) == [.ignored])
    stage.send(x, down, enter)
    #expect(told.take() == ["p1: character(\"x\")", "p1: down", "p1: enter"])

    stage.send(mouse(.move, 4, 2))
    #expect(stage.picture()[2] == "a..b>>......")
    stage.send(mouse(.press(.left), 4, 2), mouse(.release(.left), 4, 2))
    #expect(told.take() == ["b: press"])
    #expect(stage.focused == "p1")
    #expect(told.open == ["card"])

    stage.send(tab, tab, tab)
    #expect(stage.focused == "p1")
  }

  @Test
  func
    `a press on a passive layer no view takes closes it, and what is beside is the page's`()
  {
    let told = Told()
    told.open = ["card"]
    let stage = cardStage(told, .passive)

    // The wheel goes through the layer to the field under it.
    stage.send(mouse(.scroll(.down), 1, 2), mouse(.press(.left), 1, 0))
    #expect(told.take() == ["p3: scroll", "p1: press"])
    #expect(told.open == ["card"])

    let release = mouse(.release(.left), 1, 0)
    stage.send(release)
    #expect(
      stage.send(mouse(.press(.left), 1, 3), mouse(.release(.left), 1, 3))
        == [.handled, .handled])
    #expect(told.take() == ["card: close press"])
    #expect(stage.focused == "p1")
    // The program got the release the field left it, and nothing of the closing press.
    #expect(stage.app.applied == [release])
  }

  @Test
  func
    `a passive layer stays above an exclusive one that opens later, which has the keys`()
  {
    let told = Told()
    told.open = ["toast"]
    let stage = Stage(told, rows: 4) {
      Host(name: "toast", told: told, policy: .passive, placement: .screen(.bottom)) {
        Host(name: "dialog", told: told, policy: .exclusive, placement: .screen(.bottom))
        {
          Pad(name: "page", told: told)
        } layered: {
          VStack(spacing: 0) {
            Pad(name: "yes", told: told, takes: [.enter])
            Pad(name: "no", told: told)
          }
        }
      } layered: {
        Pad(name: "undo", told: told, width: 8, takes: [.enter], declares: [.escape])
      }
    }
    stage.change { told.open.insert("dialog") }
    #expect(stage.picture() == ["page..", "", " yes***", "undo...."])

    // A press on the layer above is not one outside the dialog.
    stage.send(
      mouse(.move, 0, 3), mouse(.press(.left), 0, 3), mouse(.release(.left), 0, 3))
    #expect(stage.picture()[3] == "undo>>>>")
    #expect(told.take() == ["undo: press"])
    stage.send(enter, escape)
    #expect(told.take() == ["yes: enter", "dialog: close escape"])
    #expect(told.open == ["toast"])
    #expect(stage.focused == "page")
  }

  // MARK: Dock

  /// The row of a layer on the bottom edge, one row high, over a page of `rows` rows. The
  /// last `dockHeight` of them hold a view that is `docked` or not.
  private func toastRow(rows: Int, docked: Bool, dockHeight: Int = 1) -> Int? {
    let told = Told()
    told.open = ["toast"]
    let stage = Stage(told, rows: rows) {
      Host(name: "toast", told: told, policy: .passive, placement: .screen(.bottom)) {
        VStack(alignment: .leading, spacing: 0) {
          Text(Array(repeating: "page", count: rows - dockHeight).joined(separator: "\n"))
          let strip = Text(
            Array(repeating: "dock", count: dockHeight).joined(separator: "\n"))
          if docked {
            strip.dock()
          } else {
            strip
          }
        }
      } layered: {
        Text("saved")
      }
    }
    return stage.picture().firstIndex { $0.contains("saved") }
  }

  @Test
  func `a passive layer is on the row above the dock, else on the last`() {
    #expect(toastRow(rows: 6, docked: true) == 4)
    #expect(toastRow(rows: 6, docked: true, dockHeight: 3) == 2)
    #expect(toastRow(rows: 6, docked: false) == 5)
  }

  @Test
  func `a view marked as a dock is one only on the last row`() {
    let told = Told()
    told.open = ["toast"]
    let stage = Stage(told, rows: 5) {
      Host(name: "toast", told: told, policy: .passive, placement: .screen(.bottom)) {
        VStack(alignment: .leading, spacing: 0) {
          Text("page")
          if !told.hidden.contains("rows") {
            Text("2\n3\n4")
          }
          Text("dock").dock()
        }
      } layered: {
        Text("saved")
      }
    }
    #expect(stage.picture() == ["page", "2", "3", "4saved", "dock"])

    stage.change { told.hidden = ["rows"] }
    #expect(stage.picture() == ["page", "dock", "", "", " saved"])
  }

  @Test
  func `a passive layer over the focused view goes to the second row and stays there`() {
    let told = Told()
    let stage = Stage(told, rows: 6) {
      Host(name: "toast", told: told, policy: .passive, placement: .screen(.bottom)) {
        VStack(alignment: .leading, spacing: 0) {
          Pad(name: "p1", told: told, width: 8)
          Pad(name: "p2", told: told, width: 8)
          Text("3\n4")
          Pad(name: "p5", told: told, width: 8)
          Text("dock").dock()
        }
      } layered: {
        Text("saved in")
      }
    }
    stage.change { told.open = ["toast"] }
    #expect(stage.picture() == ["p1******", "p2......", "3", "4", "saved in", "dock"])

    stage.send(backTab)
    #expect(stage.focused == "p5")
    #expect(stage.picture() == ["p1......", "saved in", "3", "4", "p5******", "dock"])

    stage.send(backTab)
    #expect(stage.focused == "p2")
    #expect(stage.picture() == ["p1......", "saved in", "3", "4", "p5......", "dock"])
  }

  // MARK: Named views

  /// Fields on five rows, `named` of which have the name the layer opens beside.
  private func namedStage(
    _ told: Told, _ named: Set<String>, placement: LayerPlacement
  ) -> Stage<some View> {
    Stage(told, rows: 6) {
      Host(name: "card", told: told, policy: .exclusive, placement: placement) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(["p1", "p2", "p3", "p4"], id: \.self) { name in
            if named.contains(name), !told.hidden.contains(name) {
              HStack(spacing: 0) {
                Text("\(name) ")
                CaretMark()
              }
              .overlayAnchor("here")
            } else {
              Text(name)
            }
          }
        }
      } layered: {
        Pad(name: "a", told: told, width: 3)
      }
    }
  }

  @Test
  func `a layer opens beside the view with its name, or at the caret there`() {
    let told = Told()
    told.open = ["card"]
    let beside = namedStage(told, ["p2"], placement: .beside(anchor: "here", .below))
    #expect(beside.picture() == ["p1", "p2", "a**", "p4", "", ""])
    #expect(beside.graph.layerAnchorProblems.isEmpty)

    let atCaret = namedStage(told, ["p2"], placement: .atCaret(anchor: "here", .above))
    #expect(atCaret.picture() == ["p1 a**", "p2", "p3", "p4", "", ""])
    #expect(atCaret.graph.layerAnchorProblems.isEmpty)
  }

  @Test
  func `a layer beside a name two views have opens beside the first and is reported`() {
    let told = Told()
    told.open = ["card"]
    let stage = namedStage(
      told, ["p2", "p3"], placement: .beside(anchor: "here", .below))

    #expect(stage.picture() == ["p1", "p2", "a**", "p4", "", ""])
    let problems = stage.graph.layerAnchorProblems
    #expect(problems.map(\.kind) == [.shared])
    #expect(problems.map(\.name) == ["here"])

    // The one that is left has the name alone.
    stage.change { told.hidden = ["p2"] }
    #expect(stage.picture() == ["p1", "p2", "p3", "a**", "", ""])
    stage.graph.beginStep()
    #expect(stage.graph.layerAnchorProblems.isEmpty)
  }

  @Test
  func `a layer beside a name no view has is not drawn, closes and is reported`() {
    let told = Told()
    told.open = ["card"]
    let stage = namedStage(told, [], placement: .beside(anchor: "here", .below))

    #expect(told.take() == ["card: close anchorHidden"])
    #expect(stage.picture() == ["p1", "p2", "p3", "p4", "", ""])
    #expect(stage.graph.layerAnchorProblems.map(\.kind) == [.missing])

    stage.graph.beginStep()
    #expect(stage.graph.layerAnchorProblems.isEmpty)
  }

  // MARK: Caret

  @Test(arguments: [LayerPolicy.companion, .exclusive, .passive, .shared])
  func `the caret shown is the one of the surface that has the keys`(policy: LayerPolicy)
  {
    let told = Told()
    told.open = ["card"]
    let stage = Stage(told, rows: 4) {
      Host(name: "card", told: told, policy: policy, placement: .screen(.bottom)) {
        VStack(alignment: .leading, spacing: 0) {
          Pad(name: "p1", told: told)
          CaretMark()
        }
      } layered: {
        HStack(spacing: 0) {
          Pad(name: "a", told: told, width: 3)
          CaretMark()
        }
      }
    }
    let onPage = TerminalPosition(column: 0, row: 1)
    let inLayer = TerminalPosition(column: 5, row: 3)
    let takesKeys = policy == .exclusive || policy == .shared
    #expect(stage.cursor() == (takesKeys ? inLayer : onPage))

    if policy == .shared {
      stage.send(tab)
      #expect(stage.focused == "p1")
      #expect(stage.cursor() == onPage)
    }
  }
}
