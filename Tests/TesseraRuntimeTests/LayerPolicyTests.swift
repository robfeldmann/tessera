import Tessera
import TesseraCore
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
  /// Whether the layers that have another policy or place to change to have changed.
  var isChanged = false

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
  /// Whether the view asks for the presses outside it too, and takes them.
  var asksOutside = false
  /// The keys the view takes while it is offered them.
  var takes: [KeyCode] = []
  /// The keys the view declares.
  var declares: [KeyCode] = []
  /// Whether the view declines every event but a paste, which names the focused view.
  var declines = false
  /// Whether the view asks for motion too, and names a move and a release.
  var takesMotion = false

  var viewDescription: ViewDescription {
    ViewDescription(role: "pad", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var pointerInterest: PointerInterest {
    var inside: PointerInterest = takesPresses ? [.presses, .hover, .wheel] : []
    if takesMotion {
      inside.insert(.motion)
    }
    return asksOutside ? inside.union(.outsidePresses) : inside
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
      TextRows(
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
    case .move: takesMotion ? DescribedEvent(name: "move") : nil
    case .release: takesMotion ? DescribedEvent(name: "release") : nil
    case .drag: nil
    }
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("\(name): \(event.name)")
    return declines && event.name != "paste" ? .ignored : .handled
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

/// The margin a toast gives its layer, which also stays off the first row.
private let belowTheFirstRow = EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0)

/// Blank cells over all the room it is offered.
private struct Fill: LeafView {
  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(columns: proposal.width ?? 1, rows: proposal.height ?? 1)
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {}
}

/// The owner of a layer: it draws `page` and holds `layered` in a layer while `told.open`
/// has its name.
private struct Host<Page: View, Layered: View>: DescribedView {
  let name: String
  let told: Told
  let policy: LayerPolicy
  var placement = LayerPlacement.besideOwner(.below)
  var margin = EdgeInsets.zero
  var clearsSafeArea = false
  var marginMinimumColumns = 0
  var marginMinimumRows = 0
  var avoidsFocus = true
  var takesFocus = false
  /// Whether the view declines the event that asks it to close its layer, which it closes
  /// all the same.
  var declines = false
  /// Whether what the view declines of a layer's events goes on to its own layer's owner.
  var handsDownDeclinedEvents = false
  /// Whether the view leaves its layer open whatever it is told.
  var staysOpen = false
  /// The keys the view declares.
  var declares: [KeyCode] = []
  @ViewBuilder var page: Page
  @ViewBuilder var layered: () -> Layered

  var viewDescription: ViewDescription {
    ViewDescription(role: "host", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var declaredKeys: [KeyDeclaration] {
    declares.map { code in
      KeyDeclaration(
        KeyPattern(code), label: "\(code)", event: DescribedEvent(name: "\(code) owned"))
    }
  }

  var body: some View {
    page.layer(
      isOpen: told.open.contains(name), policy: policy, placement: placement,
      avoidsFocus: avoidsFocus && placement == .screen(.bottom), margin: margin,
      marginMinimumColumns: marginMinimumColumns, marginMinimumRows: marginMinimumRows,
      clearsSafeArea: clearsSafeArea,
      closeEvent: { DescribedEvent(name: "close \($0)") }, content: layered)
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("\(name): \(event.name)")
    if !staysOpen {
      told.open.remove(name)
    }
    return declines ? .ignored : .handled
  }
}

/// The owner of a passive layer of `group` on the edge `edge`, which says `name` while
/// `told.open` has it. It keeps the layer while it is out of sight or has no room.
private struct Notice: DescribedView {
  let name: String
  let told: Told
  var edge = LayerPlacement.screen(.bottom)
  var group = "notice"

  var viewDescription: ViewDescription {
    ViewDescription(role: "notice", label: name)
  }

  var body: some View {
    EmptyView().layer(
      isOpen: told.open.contains(name), policy: .passive, placement: edge, group: group,
      closeEvent: { DescribedEvent(name: "close \($0)") },
      content: { TextRows(name) })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("\(name): \(event.name)")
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
  private var size: TerminalSize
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

  func resize(rows: Int) {
    size = TerminalSize(columns: size.columns, rows: rows)
    graph.resize(to: size)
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

/// What the view in the inner of two layers is sent, named as ``Pad`` names it.
private enum Nested: String, CaseIterable, CustomStringConvertible {
  case key = "character(\"x\")"
  case move
  case press
  case scroll

  var description: String {
    rawValue
  }

  var event: InputEvent {
    switch self {
    case .key: x
    case .move: mouse(.move, 1, 2)
    case .press: mouse(.press(.left), 1, 2)
    case .scroll: mouse(.scroll(.down), 1, 2)
    }
  }
}

/// What the middle of three views makes of what its layer declines.
private enum Middle {
  case declines
  case handsOn
  case takes
}

/// Two layers, one in the other: `outer` owns the first, `middle`, in it, owns the second,
/// and `a`, in the second, declines every event.
@MainActor
private func nested(
  _ told: Told, middle: Middle, policy: LayerPolicy = .shared, isInert: Bool = false
) -> Stage<some View> {
  told.open = ["outer", "middle"]
  let stage = Stage(told, columns: 12) {
    Host(
      name: "outer", told: told, policy: .shared, staysOpen: true,
      declares: [.character("z")]
    ) {
      TextRows("owner")
    } layered: {
      Host(
        name: "middle", told: told, policy: policy, declines: middle != .takes,
        handsDownDeclinedEvents: middle == .handsOn, staysOpen: true,
        declares: [.character("z")]
      ) {
        TextRows("owner")
      } layered: {
        Pad(
          name: "a", told: told, takes: [.character("x")], declines: true,
          takesMotion: true)
      }
    }
    .inert(isInert)
  }
  if !isInert, policy == .shared {
    while stage.focused != "a" {
      stage.send(tab)
    }
  }
  _ = told.take()
  return stage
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
          TextRows("      ")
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
  // MARK: Layers in layers

  @Test(arguments: Nested.allCases)
  private func `an owner that hands on what it declines asks its own layer's owner`(
    _ input: Nested
  ) {
    let told = Told()
    let stage = nested(told, middle: .handsOn)

    #expect(stage.send(input.event) == [.handled])

    #expect(told.take() == ["a: \(input)", "middle: \(input)", "outer: \(input)"])
    let record = stage.graph.lastDispatch
    #expect(record?.stage == .layer)
    #expect(record?.path.count == 3)
    #expect(record?.handler == record?.path.last)
  }

  @Test(arguments: Nested.allCases)
  private func `an owner that does not hand on what it declines is the last asked`(
    _ input: Nested
  ) {
    let told = Told()
    let stage = nested(told, middle: .declines)

    _ = stage.send(input.event)

    #expect(told.take() == ["a: \(input)", "middle: \(input)"])
    #expect(stage.graph.lastDispatch?.path.count == 2)
  }

  @Test(arguments: Nested.allCases)
  private func `an owner that takes what its layer declined keeps it`(_ input: Nested) {
    let told = Told()
    let stage = nested(told, middle: .takes)

    #expect(stage.send(input.event) == [.handled])

    #expect(told.take() == ["a: \(input)", "middle: \(input)"])
    #expect(stage.graph.lastDispatch?.stage == .layer)
  }

  @Test
  func `a press handed on leaves the release with the view that declined it`() {
    let told = Told()
    let stage = nested(told, middle: .handsOn)
    stage.send(Nested.press.event)
    _ = told.take()

    stage.send(mouse(.release(.left), 1, 2))

    #expect(told.take() == ["a: release", "middle: release", "outer: release"])
  }

  @Test(arguments: [false, true])
  func `the close event of a layer goes on from an owner that hands it on`(
    handsOn: Bool
  ) {
    let told = Told()
    let stage = nested(told, middle: handsOn ? .handsOn : .declines, policy: .companion)

    stage.send(mouse(.press(.left), 11, 5))

    let asked = handsOn ? ["middle", "outer"] : ["middle"]
    #expect(told.take() == asked.map { "\($0): close outsidePress" })
  }

  @Test(arguments: Nested.allCases)
  private func `no owner is asked about layers in an inert view`(_ input: Nested) {
    let told = Told()
    let stage = nested(told, middle: .handsOn, isInert: true)

    _ = stage.send(input.event)

    #expect(told.take().isEmpty)
  }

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

  @Test(arguments: [false, true])
  func `Tab from a shared layer that has no view to focus goes on from its control`(
    takesFocus: Bool
  ) {
    let told = Told()
    let stage = Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Pad(name: "p1", told: told)
        Host(name: "card", told: told, policy: .shared) {
          Pad(name: "p2", told: told, takesFocus: takesFocus)
        } layered: {
          TextRows("a note")
        }
        Pad(name: "p3", told: told)
        Pad(name: "p4", told: told)
      }
    }
    var focused: [String?] = []
    for key in [tab, backTab] {
      stage.change { told.open = ["card"] }
      stage.send(key)
      focused.append(stage.focused)
      stage.change { told.open = [] }
    }

    #expect(focused == ["p3", takesFocus ? "p2" : "p1"])
  }

  @Test
  func `a shared layer beside a control that takes no focus is where the control is`() {
    let told = Told()
    let stage = Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Pad(name: "p1", told: told)
        Host(name: "card", told: told, policy: .shared) {
          TextRows("label")
        } layered: {
          Pad(name: "a", told: told)
        }
        Pad(name: "p3", told: told)
      }
    }
    stage.change { told.open = ["card"] }
    var focused = [stage.focused]
    for key in [tab, tab, tab, backTab] {
      stage.send(key)
      focused.append(stage.focused)
    }

    #expect(focused == ["a", "p3", "p1", "a", "p1"])
  }

  @Test
  func `a shared layer beside the last text of another stands before the page goes on`() {
    let told = Told()
    let stage = Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Host(name: "outer", told: told, policy: .shared) {
          Pad(name: "p1", told: told)
        } layered: {
          VStack(spacing: 0) {
            Pad(name: "a", told: told)
            Host(name: "inner", told: told, policy: .shared) {
              TextRows("label")
            } layered: {
              Pad(name: "b", told: told)
            }
          }
        }
        Pad(name: "p2", told: told)
      }
    }
    stage.change { told.open = ["outer"] }
    stage.change { told.open = ["outer", "inner"] }
    var focused = [stage.focused]
    for key in [tab, tab, tab] {
      stage.send(key)
      focused.append(stage.focused)
    }

    #expect(focused == ["b", "p2", "p1", "a"])
  }

  @Test
  func `shared layers beside two controls stand in the order of the controls`() {
    let told = Told()
    let stage = Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Host(name: "first", told: told, policy: .shared) {
          Pad(name: "p1", told: told)
        } layered: {
          Pad(name: "a", told: told)
        }
        Host(name: "second", told: told, policy: .shared) {
          TextRows("label")
        } layered: {
          Pad(name: "b", told: told)
        }
        Pad(name: "p2", told: told)
      }
    }
    stage.change { told.open = ["first"] }
    stage.change { told.open = ["first", "second"] }
    var focused = [stage.focused]
    for key in [tab, tab, tab] {
      stage.send(key)
      focused.append(stage.focused)
    }

    #expect(focused == ["b", "p2", "p1", "a"])
  }

  @Test
  func `a shared layer with no view to focus keeps its place as another opens before it`()
  {
    let told = Told()
    let stage = Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Host(name: "card", told: told, policy: .shared) {
          Pad(name: "p1", told: told)
        } layered: {
          Pad(name: "a", told: told)
        }
        Host(name: "note", told: told, policy: .shared) {
          TextRows("label")
        } layered: {
          TextRows("a note")
        }
        Pad(name: "p2", told: told)
        Host(
          name: "dialog", told: told, policy: .exclusive, placement: .screen(.bottom)
        ) {
          TextRows("")
        } layered: {
          Pad(name: "d", told: told)
        }
      }
    }
    stage.change { told.open = ["note"] }
    stage.change { told.open = ["note", "dialog"] }
    stage.change { told.open = ["note", "dialog", "card"] }
    stage.send(tab)
    #expect(stage.focused == "d")

    // The dialog gives focus back to the note, while the card opened since stays.
    stage.change { told.open = ["note", "card"] }
    stage.send(tab)
    #expect(stage.focused == "p2")
  }

  @Test
  func
    `an exclusive layer that closes leaves focus on the owner of a shared layer above it`()
  {
    let told = Told()
    let stage = Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Pad(name: "p1", told: told)
        Host(
          name: "dialog", told: told, policy: .exclusive, placement: .screen(.bottom)
        ) {
          TextRows("")
        } layered: {
          Pad(name: "d", told: told)
        }
        Host(name: "card", told: told, policy: .shared, takesFocus: true) {
          TextRows("owner")
        } layered: {
          TextRows("a note")
        }
      }
    }
    stage.change { told.open = ["dialog"] }
    stage.change { told.open = ["dialog", "card"] }
    stage.change { told.open = ["card"] }

    #expect(stage.graph.focusedIdentity == stage.graph.focusOrder.last)
  }

  @Test
  func `an exclusive layer below another closes and leaves focus where it is`() {
    let told = Told()
    let stage = Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Pad(name: "p1", told: told)
        ForEach(["lower", "upper"], id: \.self) { name in
          Host(name: name, told: told, policy: .exclusive) {
            TextRows("owner")
          } layered: {
            HStack(spacing: 0) {
              Pad(name: "a", told: told)
              Pad(name: "b", told: told)
            }
          }
        }
      }
    }
    stage.change { told.open = ["lower"] }
    stage.change { told.open = ["lower", "upper"] }
    stage.send(tab)
    stage.change { told.open = ["upper"] }
    #expect(stage.focused == "b")
    stage.change { told.open = [] }
    #expect(stage.focused == "p1")
  }

  @Test
  func `the keys a shared layer declares count while another has focus`() {
    let told = Told()
    let stage = Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Host(name: "first", told: told, policy: .shared) {
          TextRows("owner")
        } layered: {
          Pad(name: "a", told: told, takesFocus: false, declares: [.character("x")])
        }
        Host(name: "second", told: told, policy: .shared, placement: .screen(.bottom)) {
          TextRows("owner")
        } layered: {
          Pad(name: "b", told: told)
        }
      }
    }
    stage.change { told.open = ["first"] }
    stage.change { told.open = ["first", "second"] }
    #expect(stage.focused == "b")

    stage.send(x)
    #expect(told.take() == ["a: character(\"x\") declared"])
  }

  @Test
  func `a view of the page is offered Control-C once while a shared layer has focus`() {
    let told = Told()
    let control = Key(code: .character("c"), modifiers: .control)
    let stage = Stage(told, columns: 12) {
      Host(name: "card", told: told, policy: .shared) {
        TextRows("owner")
      } layered: {
        Pad(name: "a", told: told)
      }
      .keyBinding("ctrl", "c", label: "quit") {}
    }
    stage.change { told.open = ["card"] }
    #expect(stage.focused == "a")

    #expect(stage.graph.keyOffers(for: control).count { $0.stage == .program } == 1)
  }

  /// A page with the field `p1` that opens an exclusive layer, `dialog`, with the field `d`,
  /// and a shared layer, `card`, with the field `a`, opened by the page or by the dialog.
  private func dialogAndCard(
    _ told: Told, inDialog: Bool
  ) -> Stage<some View> {
    func card() -> some View {
      Host(name: "card", told: told, policy: .shared) {
        TextRows("owner")
      } layered: {
        Pad(name: "a", told: told)
      }
    }
    return Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Pad(name: "p0", told: told)
        Pad(name: "p1", told: told)
        Host(
          name: "dialog", told: told, policy: .exclusive, placement: .screen(.bottom)
        ) {
          TextRows("")
        } layered: {
          VStack(spacing: 0) {
            Pad(name: "d", told: told)
            if inDialog {
              card()
            }
          }
        }
        if !inDialog {
          card()
        }
      }
    }
  }

  @Test(arguments: [false, true])
  func
    `an exclusive layer that closes leaves focus in a shared layer that stays above it`(
      inDialog: Bool
    )
  {
    let told = Told()
    let stage = dialogAndCard(told, inDialog: inDialog)
    stage.send(tab)
    stage.change { told.open = ["dialog"] }
    stage.change { told.open = ["dialog", "card"] }
    #expect(stage.focused == "a")

    // A layer the dialog's own view opened closes with it.
    stage.change { told.open = ["card"] }
    #expect(stage.focused == (inDialog ? "p1" : "a"))
    stage.change { told.open = [] }
    #expect(stage.focused == "p1")
  }

  @Test(arguments: [LayerPolicy.companion, .passive, .shared])
  func `an open card that takes focus has the keys once the page has no view to focus`(
    policy: LayerPolicy
  ) {
    let told = Told()
    told.open = ["card"]
    let stage = Stage(told) {
      VStack(alignment: .leading, spacing: 0) {
        Host(name: "card", told: told, policy: policy) {
          TextRows("page")
        } layered: {
          TextRows("card")
        }
        if !told.hidden.contains("p1") {
          TextRows("")
          Pad(name: "p1", told: told)
        }
      }
    }
    if policy == .shared {
      stage.send(tab)
    }
    #expect(stage.focused == "p1")

    stage.change { told.hidden = ["p1"] }

    #expect((stage.graph.focusedIdentity != nil) == (policy == .shared))
    let closes = policy != .passive
    #expect(stage.send(escape) == [closes ? .handled : .ignored])
    #expect(told.take() == (closes ? ["card: close escape"] : []))
    #expect(stage.graph.focusedIdentity == nil)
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

  @Test(arguments: [false, true])
  func `a companion layer answers keys before a shared one only when it is above it`(
    isAbove: Bool
  ) {
    let told = Told()
    let stage = Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Host(name: "hints", told: told, policy: .companion) {
          TextRows("owner")
        } layered: {
          Pad(name: "a", told: told, takes: [.enter])
        }
        Host(name: "card", told: told, policy: .shared, placement: .screen(.bottom)) {
          TextRows("owner")
        } layered: {
          Pad(name: "b", told: told, takes: [.enter])
        }
      }
    }
    stage.change { told.open = [isAbove ? "card" : "hints"] }
    stage.change { told.open = ["card", "hints"] }
    stage.send(enter, escape)

    #expect(
      told.take()
        == (isAbove
          ? ["a: enter", "hints: close escape"] : ["b: enter", "card: close escape"]))
  }

  @Test
  func `a companion layer with nothing to show leaves Escape to the program`() {
    let told = Told()
    told.open = ["card"]
    let stage = Stage(told) {
      Host(name: "card", told: told, policy: .companion) {
        Pad(name: "p1", told: told)
      } layered: {
        EmptyView()
      }
    }

    #expect(stage.send(escape) == [.ignored])
    #expect(told.take().isEmpty)
  }

  @Test
  func `a press while another button is held closes no companion layer`() {
    let told = Told()
    told.open = ["card"]
    let stage = cardStage(told, .companion)
    stage.send(mouse(.press(.left), 4, 2), mouse(.press(.right), 1, 0))

    #expect(!told.lines.contains { $0.contains("close") })
    #expect(told.open == ["card"])
  }

  @Test
  func `a press beside companion layers closes the topmost first and is not theirs`() {
    let told = Told()
    let stage = Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Pad(name: "p1", told: told)
        ForEach(["lower", "upper"], id: \.self) { name in
          Host(name: name, told: told, policy: .companion, placement: .screen(.bottom)) {
            TextRows("owner")
          } layered: {
            Pad(name: "a", told: told, asksOutside: true)
          }
        }
      }
    }
    stage.change { told.open = ["lower"] }
    stage.change { told.open = ["lower", "upper"] }
    stage.send(mouse(.press(.left), 1, 0))

    #expect(
      told.take()
        == ["upper: close outsidePress", "lower: close outsidePress", "p1: press"])
  }

  @Test(arguments: [false, true])
  func `a press on an inert layer closes only the companion layers above it`(
    isCompanionAbove: Bool
  ) {
    let told = Told()
    let stage = Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Host(name: "hint", told: told, policy: .companion) {
          Pad(name: "p1", told: told)
        } layered: {
          TextRows("hint")
        }
        Host(name: "cover", told: told, policy: .shared, placement: .screen(.bottom)) {
          TextRows("owner")
        } layered: {
          TextRows("cover")
        }
        .inert()
      }
    }
    let first = isCompanionAbove ? "cover" : "hint"
    stage.change { told.open = [first] }
    stage.change { told.open = ["cover", "hint"] }

    stage.send(mouse(.press(.left), 4, 5))
    #expect(told.take() == (isCompanionAbove ? ["hint: close outsidePress"] : []))
  }

  @Test
  func `a companion layer goes out of the way when focus above it moves in layout`() {
    let told = Told()
    let stage = Stage(told, rows: 4) {
      Host(name: "hint", told: told, policy: .companion, placement: .screen(.bottom)) {
        Host(name: "dialog", told: told, policy: .exclusive) {
          Pad(name: "p1", told: told)
        } layered: {
          VStack(alignment: .leading, spacing: 0) {
            TextRows(told.isChanged ? "one\ntwo" : "one")
            Pad(name: "a", told: told, width: 3)
          }
        }
      } layered: {
        Pad(name: "hint", told: told, width: 8, takesFocus: false)
      }
    }
    stage.change { told.open = ["hint"] }
    stage.change { told.open.insert("dialog") }
    #expect(stage.picture() == ["p1....", "one", "a**", "hint...."])

    stage.change { told.isChanged = true }

    #expect(!stage.graph.needsLayout)
    #expect(stage.picture() == ["hint....", "one", "two", "a**"])
  }

  /// A focused field over the owner of a layer of `policy`, whose view `row` declines what
  /// it is told, and under the layer a view of the page that declares `x`.
  private func declining(_ told: Told, _ policy: LayerPolicy) -> Stage<some View> {
    told.open = ["card"]
    return Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Pad(name: "p1", told: told, takes: [.enter])
        Host(name: "card", told: told, policy: policy, takesFocus: true) {
          TextRows("owner")
        } layered: {
          Pad(name: "row", told: told, takes: [.character("x"), .enter], declines: true)
        }
        Pad(name: "p2", told: told, takesFocus: false, declares: [.character("x")])
      }
    }
  }

  @Test(arguments: [LayerPolicy.companion, .passive, .shared])
  func `a press a view in a layer declines goes to the owner of the layer`(
    policy: LayerPolicy
  ) {
    let told = Told()
    let stage = declining(told, policy)

    #expect(stage.send(mouse(.press(.left), 1, 2)) == [.handled])

    #expect(told.take() == ["row: press", "card: press"])
    #expect(stage.graph.lastDispatch?.stage == .layer)
  }

  @Test
  func `a key a shared layer declines goes to its owner before the page`() {
    let told = Told()
    let stage = declining(told, .shared)
    stage.send(tab, tab, tab)
    #expect(stage.focused == "row")

    #expect(stage.send(x) == [.handled])

    #expect(told.take() == ["row: character(\"x\")", "card: character(\"x\")"])
    #expect(stage.graph.lastDispatch?.stage == .layer)
  }

  @Test
  func `a key a companion layer declines goes to its owner before the focused view`() {
    let told = Told()
    let stage = declining(told, .companion)

    #expect(stage.send(enter) == [.handled])

    #expect(told.take() == ["row: enter", "card: enter"])
    #expect(stage.graph.lastDispatch?.stage == .layer)
    #expect(stage.focused == "p1")
  }

  @Test
  func `what an owner in a layer makes of an inner layer's close event is not handed on`()
  {
    let told = Told()
    told.open = ["outer", "inner"]
    let stage = Stage(told, columns: 12) {
      Host(
        name: "outer", told: told, policy: .exclusive, takesFocus: true, declines: true
      ) {
        TextRows("owner")
      } layered: {
        Host(name: "inner", told: told, policy: .shared, declines: true) {
          TextRows("owner")
        } layered: {
          Pad(name: "a", told: told)
        }
      }
    }
    while stage.focused != "a" {
      stage.send(tab)
    }

    stage.send(escape)

    // The outer layer is asked to close once, for the key no view took, and is not handed
    // the inner one's close event as well.
    #expect(told.take() == ["inner: close escape", "outer: close escape"])
  }

  @Test
  func `a focused owner of a companion layer is told a key it declares once`() {
    let told = Told()
    told.open = ["card"]
    let stage = Stage(told, columns: 12) {
      Host(
        name: "card", told: told, policy: .companion, takesFocus: true, declines: true,
        staysOpen: true, declares: [.character("x")]
      ) {
        TextRows("owner")
      } layered: {
        Pad(name: "row", told: told, takesFocus: false)
      }
    }
    let focused = stage.graph.diagnostics.nodes.first {
      $0.identity == stage.graph.focusedIdentity
    }
    #expect(focused?.viewDescription?.label == "card")

    stage.send(x)

    #expect(told.take() == ["card: character(\"x\") owned"])
    let declarations = stage.graph.keyDeclarations()
    #expect(declarations.count { $0.declaration.label == "character(\"x\")" } == 1)
  }

  @Test
  func
    `an owner that declines the key it is offered for its layer still gets what the layer declines`()
  {
    let told = Told()
    told.open = ["card"]
    let stage = Stage(told, columns: 12) {
      VStack(alignment: .leading, spacing: 0) {
        Pad(name: "p1", told: told, takes: [.enter])
        Host(
          name: "card", told: told, policy: .companion, declines: true, declares: [.enter]
        ) {
          TextRows("owner")
        } layered: {
          Pad(
            name: "row", told: told, takesFocus: false, declares: [.enter], declines: true
          )
        }
      }
    }

    stage.send(enter)

    #expect(
      told.take() == [
        "card: enter owned", "row: enter declared", "card: enter declared", "p1: enter",
      ])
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

  @Test
  func
    `a view of a passive layer is hovered though a view asks for the presses beside it`()
  {
    let told = Told()
    told.open = ["toast"]
    let stage = Stage(told, rows: 3) {
      Host(name: "toast", told: told, policy: .passive, placement: .screen(.bottom)) {
        Pad(name: "menu", told: told, asksOutside: true)
      } layered: {
        Pad(name: "undo", told: told)
      }
    }
    stage.send(mouse(.move, 2, 2), mouse(.press(.left), 2, 2))

    #expect(stage.picture()[2].contains("undo>>"))
    #expect(told.take() == ["undo: press"])
  }

  @Test
  func
    `a layer that becomes passive goes above the others, and below when it no longer is`()
  {
    let told = Told()
    let stage = Stage(told, rows: 2) {
      VStack(spacing: 0) {
        ForEach(["card", "toast"], id: \.self) { name in
          Host(
            name: name, told: told,
            policy: name == "toast" || told.isChanged ? .passive : .companion,
            placement: .screen(.bottom)
          ) {
            TextRows("")
          } layered: {
            TextRows(name == "card" ? "card." : "toast")
          }
        }
      }
    }
    stage.change { told.open = ["toast", "card"] }
    var shown = [stage.picture()[1]]
    for isChanged in [true, false] {
      stage.change { told.isChanged = isChanged }
      shown.append(stage.picture()[1])
    }

    #expect(shown.map { $0.filter { $0 != " " } } == ["toast", "card.", "toast"])
  }

  // MARK: Safe area

  /// The row of a layer on the bottom edge, one row high, over a page of `rows` rows. The
  /// last `footerRows` of them hold a view that is an inset or not.
  private func layerRow(
    rows: Int, isInset: Bool, footerRows: Int = 1, policy: LayerPolicy = .passive,
    margin: EdgeInsets = belowTheFirstRow, clearsSafeArea: Bool = true
  ) -> Int? {
    let told = Told()
    told.open = ["toast"]
    let stage = Stage(told, rows: rows) {
      Host(
        name: "toast", told: told, policy: policy, placement: .screen(.bottom),
        margin: margin, clearsSafeArea: clearsSafeArea, avoidsFocus: policy == .passive
      ) {
        let page = TextRows(
          Array(repeating: "page", count: rows - footerRows).joined(separator: "\n"))
        let footer = TextRows(
          Array(repeating: "foot", count: footerRows).joined(separator: "\n"))
        if isInset {
          page.safeAreaInset(edge: .bottom, alignment: .leading) { footer }
        } else {
          VStack(alignment: .leading, spacing: 0) {
            page
            footer
          }
        }
      } layered: {
        TextRows("saved")
      }
    }
    return stage.picture().firstIndex { $0.contains("saved") }
  }

  @Test
  func `a layer that clears the insets is on the row above them, else on the last`() {
    #expect(layerRow(rows: 6, isInset: true) == 4)
    #expect(layerRow(rows: 6, isInset: true, footerRows: 3) == 2)
    #expect(layerRow(rows: 6, isInset: false) == 5)
  }

  @Test
  func
    `an inset is cleared where it leaves a row free, and covered where it leaves none`()
  {
    #expect(layerRow(rows: 3, isInset: true, footerRows: 2) == 0)
    #expect(layerRow(rows: 3, isInset: true, footerRows: 3) == 2)
  }

  @Test
  func `a layer covers the insets unless it clears them, whatever its policy`() {
    #expect(layerRow(rows: 6, isInset: true, clearsSafeArea: false) == 5)
    #expect(layerRow(rows: 6, isInset: true, policy: .exclusive) == 4)
    #expect(
      layerRow(rows: 6, isInset: true, policy: .exclusive, clearsSafeArea: false) == 5)
  }

  @Test
  func `the bottom margin counts from the inset a layer clears, else from the edge`() {
    let margin = EdgeInsets(top: 0, leading: 0, bottom: 1, trailing: 0)
    #expect(layerRow(rows: 6, isInset: true, margin: margin) == 3)
    #expect(layerRow(rows: 6, isInset: true, margin: margin, clearsSafeArea: false) == 4)
    #expect(layerRow(rows: 6, isInset: false, margin: margin) == 4)
  }

  @Test
  func `a margin applies from its least width up, and a resize across it places anew`() {
    let told = Told()
    told.open = ["sheet"]
    let stage = Stage(told, columns: 61, rows: 4) {
      Host(
        name: "sheet", told: told, policy: .exclusive, placement: .screen(.bottom),
        margin: EdgeInsets(1), clearsSafeArea: true, marginMinimumColumns: 61
      ) {
        TextRows("page\npage\npage")
          .safeAreaInset(edge: .bottom) { TextRows("foot") }
      } layered: {
        TextRows("saved")
      }
    }
    var row: Int? { stage.graph.openLayers.first?.frame?.origin.row }
    func resize(to columns: Int) {
      stage.graph.resize(to: TerminalSize(columns: columns, rows: 4))
      stage.graph.layoutIfNeeded()
    }

    #expect(row == 1)
    resize(to: 60)
    #expect(row == 2)
    resize(to: 61)
    #expect(row == 1)
  }

  @Test
  func `a margin applies from its least height up`() {
    let told = Told()
    told.open = ["sheet"]
    let stage = Stage(told, columns: 20, rows: 6) {
      Host(
        name: "sheet", told: told, policy: .exclusive, placement: .screen(.top),
        margin: EdgeInsets(1), marginMinimumRows: 6
      ) {
        TextRows("page")
      } layered: {
        TextRows("saved")
      }
    }
    var row: Int? { stage.graph.openLayers.first?.frame?.origin.row }

    #expect(row == 1)
    stage.graph.resize(to: TerminalSize(columns: 20, rows: 5))
    stage.graph.layoutIfNeeded()
    #expect(row == 0)
  }

  /// The frame of an exclusive layer that takes all the room it is offered, on the edge
  /// of a surface of 8 columns and `rows` rows, with `margin` on every edge.
  private func filledFrame(rows: Int, margin: Int, edge: LayerEdge = .bottom) -> Rect? {
    let told = Told()
    told.open = ["sheet"]
    let stage = Stage(told, columns: 8, rows: rows) {
      Host(
        name: "sheet", told: told, policy: .exclusive, placement: .screen(edge),
        margin: EdgeInsets(margin)
      ) {
        TextRows("page")
      } layered: {
        Fill()
      }
    }
    return stage.graph.openLayers.first?.frame
  }

  @Test
  func `the margin keeps a layer on the screen off each edge`() {
    #expect(
      filledFrame(rows: 6, margin: 1) == Rect(column: 1, row: 1, columns: 6, rows: 4))
    #expect(
      filledFrame(rows: 6, margin: 1, edge: .top)
        == Rect(column: 1, row: 1, columns: 6, rows: 4))
  }

  @Test
  func `the margins give way before the layer loses its last row or column`() {
    #expect(
      filledFrame(rows: 3, margin: 1) == Rect(column: 1, row: 1, columns: 6, rows: 1))
    // The bottom margin goes first, and then the top one.
    #expect(
      filledFrame(rows: 2, margin: 1) == Rect(column: 1, row: 1, columns: 6, rows: 1))
    #expect(
      filledFrame(rows: 1, margin: 1) == Rect(column: 1, row: 0, columns: 6, rows: 1))
    #expect(
      filledFrame(rows: 3, margin: 9) == Rect(column: 7, row: 2, columns: 1, rows: 1))
  }

  @Test
  func `a press on a cell of the margin is a press outside the layer`() {
    let told = Told()
    told.open = ["sheet"]
    let stage = Stage(told, rows: 5) {
      Host(
        name: "sheet", told: told, policy: .exclusive, placement: .screen(.bottom),
        margin: EdgeInsets(top: 0, leading: 0, bottom: 1, trailing: 0)
      ) {
        TextRows("page")
      } layered: {
        Pad(name: "ok", told: told)
      }
    }
    stage.send(mouse(.press(.left), 4, 4), mouse(.release(.left), 4, 4))

    #expect(told.take() == ["sheet: close outsidePress"])
  }

  @Test
  func `a layer beside a control has no margin and no inset to clear`() {
    let told = Told()
    told.open = ["menu"]
    let stage = Stage(told, rows: 2) {
      VStack(alignment: .leading, spacing: 0) {
        Host(
          name: "menu", told: told, policy: .shared, margin: EdgeInsets(1),
          clearsSafeArea: true
        ) {
          TextRows("page")
        } layered: {
          TextRows("item")
        }
      }
      .safeAreaInset(edge: .bottom) { TextRows("foot") }
    }
    #expect(
      stage.graph.openLayers.first?.frame == Rect(column: 0, row: 1, columns: 4, rows: 1))
  }

  @Test
  func `a passive layer that holds an inset does not stay clear of it`() {
    let told = Told()
    let stage = Stage(told, rows: 4) {
      Host(
        name: "toast", told: told, policy: .passive, placement: .screen(.bottom),
        clearsSafeArea: true
      ) {
        TextRows("page")
      } layered: {
        EmptyView().safeAreaInset(edge: .bottom) {
          TextRows(told.isChanged ? "later" : "saved")
        }
      }
    }
    stage.change { told.open = ["toast"] }
    stage.change { told.isChanged = true }

    #expect(stage.picture()[3].contains("later"))
  }

  @Test
  func `a bottom inset is cleared only while it is on the last row`() {
    let told = Told()
    told.open = ["toast"]
    let stage = Stage(told, rows: 5) {
      Host(
        name: "toast", told: told, policy: .passive, placement: .screen(.bottom),
        margin: belowTheFirstRow, clearsSafeArea: true
      ) {
        VStack(alignment: .leading, spacing: 0) {
          TextRows("page")
          if !told.hidden.contains("rows") {
            TextRows("2\n3\n4")
          }
        }
        .safeAreaInset(edge: .bottom, alignment: .leading) { TextRows("foot") }
      } layered: {
        TextRows("saved")
      }
    }
    #expect(stage.picture() == ["page", "2", "3", "4saved", "foot"])

    stage.change { told.hidden = ["rows"] }
    #expect(stage.picture() == ["page", "foot", "", "", " saved"])
  }

  @Test
  func `a passive layer over the focused view goes to the second row and stays there`() {
    let told = Told()
    let stage = Stage(told, rows: 6) {
      Host(
        name: "toast", told: told, policy: .passive, placement: .screen(.bottom),
        margin: belowTheFirstRow, clearsSafeArea: true
      ) {
        VStack(alignment: .leading, spacing: 0) {
          Pad(name: "p1", told: told, width: 8)
          Pad(name: "p2", told: told, width: 8)
          TextRows("3\n4")
          Pad(name: "p5", told: told, width: 8)
        }
        .safeAreaInset(edge: .bottom, alignment: .leading) { TextRows("foot") }
      } layered: {
        TextRows("saved in")
      }
    }
    stage.change { told.open = ["toast"] }
    #expect(stage.picture() == ["p1******", "p2......", "3", "4", "saved in", "foot"])

    stage.send(backTab)
    #expect(stage.focused == "p5")
    #expect(stage.picture() == ["p1......", "saved in", "3", "4", "p5******", "foot"])

    stage.send(backTab)
    #expect(stage.focused == "p2")
    #expect(stage.picture() == ["p1......", "saved in", "3", "4", "p5......", "foot"])
  }

  @Test
  func `a passive layer that went to the second row goes where its new placement says`() {
    let told = Told()
    let stage = Stage(told, rows: 5) {
      Host(
        name: "toast", told: told, policy: .passive,
        placement: .screen(told.isChanged ? .center : .bottom),
        margin: belowTheFirstRow, clearsSafeArea: true
      ) {
        VStack(alignment: .leading, spacing: 0) {
          TextRows("1\n2\n3\n4")
          Pad(name: "p5", told: told, width: 8)
        }
      } layered: {
        TextRows("saved")
      }
    }
    func row() -> Int? {
      stage.picture().firstIndex { $0.contains("saved") }
    }
    stage.change { told.open = ["toast"] }
    #expect(row() == 1)
    stage.change { told.isChanged = true }
    #expect(row() == 2)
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
                TextRows("\(name) ")
                CaretMark()
              }
              .overlayAnchor("here")
            } else {
              TextRows(name)
            }
          }
        }
      } layered: {
        Pad(name: "a", told: told, width: 3)
      }
    }
  }

  @Test
  func `a layer opens beside the view with its name, or on the row of the caret there`() {
    let told = Told()
    told.open = ["card"]
    let beside = namedStage(told, ["p2"], placement: .beside(anchor: "here", .below))
    #expect(beside.picture() == ["p1", "p2", "a**", "p4", "", ""])
    #expect(beside.graph.layerAnchorProblems.isEmpty)

    let atCaret = namedStage(told, ["p2"], placement: .atCaret(anchor: "here", .above))
    // The caret gives the row, and the view it is named by the column.
    #expect(atCaret.picture() == ["a**", "p2", "p3", "p4", "", ""])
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

  @Test
  func `a layer does not open beside a name only its own view has`() {
    let told = Told()
    let stage = Stage(told) {
      Host(
        name: "card", told: told, policy: .exclusive,
        placement: .beside(anchor: "here", .below)
      ) {
        TextRows("page")
      } layered: {
        TextRows("a").overlayAnchor("here")
      }
    }
    stage.change { told.open = ["card"] }

    #expect(stage.graph.layerAnchorProblems.map(\.kind) == [.missing])
    #expect(told.take() == ["card: close anchorHidden"])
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

  // MARK: Bottom edge

  @Test(arguments: [5, 4, 3])
  func `a bottom layer that takes fewer rows than its frame keeps its last row`(
    rows: Int
  ) throws {
    let told = Told()
    told.open = ["toast"]
    let stage = Stage(told, rows: rows) {
      Host(
        name: "toast", told: told, policy: .passive, placement: .screen(.bottom),
        margin: belowTheFirstRow
      ) {
        TextRows("page")
      } layered: {
        ViewThatFits(in: .vertical) {
          TextRows(Array(repeating: "tall", count: rows).joined(separator: "\n"))
          TextRows("z")
        }
      }
    }

    let frame = try #require(stage.graph.openLayers.first?.frame)
    #expect([frame.origin.row, frame.size.rows] == [rows - 1, 1])
    #expect(stage.picture().last?.contains("z") == true)
  }

  @Test
  func `a bottom layer that takes its whole frame has all of it`() {
    #expect(
      filledFrame(rows: 5, margin: 1)
        == Rect(column: 1, row: 1, columns: 6, rows: 3))
  }

  @Test
  func `a short bottom layer moved off the focused view leaves it its presses`() throws {
    let told = Told()
    told.open = ["toast"]
    let stage = Stage(told, rows: 3) {
      Host(
        name: "toast", told: told, policy: .passive, placement: .screen(.bottom),
        margin: belowTheFirstRow
      ) {
        VStack(alignment: .leading, spacing: 0) {
          Pad(name: "title", told: told)
          Spacer()
          Pad(name: "field", told: told)
        }
      } layered: {
        ViewThatFits(in: .vertical) {
          TextRows("a\nb\nc")
          TextRows("z")
        }
      }
    }
    stage.send(backTab)
    #expect(stage.focused == "field")

    let column = try #require(stage.graph.openLayers.first?.frame).origin.column
    #expect(stage.picture()[1].contains("z"))
    stage.send(mouse(.press(.left), column, 2))
    #expect(told.take() == ["field: press"])

    // It went to the top, so it stays there once focus is elsewhere.
    stage.send(tab)
    #expect(stage.focused == "title")
    #expect(stage.picture()[1].contains("z"))
  }

  @Test
  func
    `a layer at the top that takes fewer rows in a shorter window frees those under it`()
    throws
  {
    let told = Told()
    told.open = ["toast"]
    let stage = Stage(told, rows: 6) {
      Host(
        name: "toast", told: told, policy: .passive, placement: .screen(.bottom),
        margin: belowTheFirstRow
      ) {
        VStack(alignment: .leading, spacing: 0) {
          Spacer()
          Pad(name: "field", told: told)
        }
      } layered: {
        ViewThatFits(in: .vertical) {
          TextRows("a\nb\nc")
          TextRows("z")
        }
      }
    }
    #expect(stage.picture()[1].contains("a"))

    stage.resize(rows: 3)
    let column = try #require(stage.graph.openLayers.first?.frame).origin.column
    #expect(stage.picture()[1].contains("z"))
    stage.send(mouse(.press(.left), column, 2))
    #expect(told.take() == ["field: press"])
  }

  @Test
  func `a bottom layer that moved to the top keeps its first row however short`() {
    let told = Told()
    told.open = ["toast"]
    let stage = Stage(told, rows: 6) {
      Host(
        name: "toast", told: told, policy: .passive, placement: .screen(.bottom),
        margin: EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 0)
      ) {
        VStack(alignment: .leading, spacing: 0) {
          Spacer()
          Host(name: "field", told: told, policy: .passive, takesFocus: true) {
            TextRows("field")
          } layered: {
            EmptyView()
          }
        }
      } layered: {
        // Two rows with the whole surface's columns, one with the margin's less.
        ViewThatFits {
          TextRows("12345678\n12345678")
          TextRows("z")
        }
      }
    }

    #expect(stage.picture()[0].contains("z"))
  }

  // MARK: Groups

  @Test
  func `the layers of a group stack, the last opened nearest the bottom`() {
    let told = Told()
    let stage = Stage(told, rows: 4) {
      VStack(alignment: .leading, spacing: 0) {
        Notice(name: "a", told: told)
        Notice(name: "b", told: told)
        Notice(name: "c", told: told)
      }
    }
    for name in ["b", "c", "a"] {
      stage.change { told.open.insert(name) }
    }

    #expect(stage.picture().map(\.trimmed) == ["", "b", "c", "a"])
    #expect(told.take().isEmpty)
  }

  @Test
  func `the layers of a group at the top stack down from it`() {
    let told = Told()
    let stage = Stage(told, rows: 4) {
      VStack(alignment: .leading, spacing: 0) {
        Notice(name: "a", told: told, edge: .screen(.top))
        Notice(name: "b", told: told, edge: .screen(.top))
      }
    }
    stage.change { told.open.insert("a") }
    stage.change { told.open.insert("b") }

    #expect(stage.picture().map(\.trimmed) == ["b", "a", "", ""])
  }

  @Test
  func `a layer that closes leaves its rows to the others of its group`() {
    let told = Told()
    let stage = Stage(told, rows: 3) {
      VStack(alignment: .leading, spacing: 0) {
        Notice(name: "a", told: told)
        Notice(name: "b", told: told)
      }
    }
    stage.change { told.open.insert("a") }
    stage.change { told.open.insert("b") }

    stage.change { told.open.remove("b") }

    #expect(stage.picture().map(\.trimmed) == ["", "", "a"])
  }

  @Test
  func `a layer the others leave no row is drawn once there is one`() {
    let told = Told()
    let stage = Stage(told, rows: 2) {
      VStack(alignment: .leading, spacing: 0) {
        Notice(name: "a", told: told)
        Notice(name: "b", told: told)
        Notice(name: "c", told: told)
      }
    }
    for name in ["a", "b", "c"] {
      stage.change { told.open.insert(name) }
    }
    stage.change {}
    #expect(stage.picture().map(\.trimmed) == ["b", "c"])
    #expect(told.take() == ["a: close anchorHidden"])

    stage.change { told.open.remove("c") }

    #expect(stage.picture().map(\.trimmed) == ["a", "b"])
  }

  @Test
  func `a layer of a group out of sight takes no rows from the others`() {
    let told = Told()
    told.open = ["shown", "other"]
    let stage = Stage(told, rows: 3) {
      VStack(alignment: .leading, spacing: 0) {
        Notice(name: "shown", told: told)
        ViewThatFits {
          VStack(alignment: .leading, spacing: 0) {
            TextRows(told.isChanged ? "much too wide" : "fits")
            Notice(name: "other", told: told)
          }
          TextRows("narrow")
        }
      }
    }
    #expect(stage.picture().suffix(2).map(\.trimmed) == ["shown", "other"])

    stage.change { told.isChanged = true }

    #expect(stage.picture().last?.trimmed == "shown")
  }

  @Test
  func `a layer takes no rows from a layer of another group`() {
    let told = Told()
    let stage = Stage(told, rows: 3) {
      VStack(alignment: .leading, spacing: 0) {
        Notice(name: "a", told: told)
        Notice(name: "b", told: told, group: "other")
      }
    }
    stage.change { told.open.insert("a") }
    stage.change { told.open.insert("b") }

    #expect(stage.graph.openLayers.compactMap(\.frame?.origin.row) == [2, 2])
  }
}

extension String {
  /// The text without the blanks around it.
  fileprivate var trimmed: String {
    String(drop { $0 == " " }.reversed().drop { $0 == " " }.reversed())
  }
}
