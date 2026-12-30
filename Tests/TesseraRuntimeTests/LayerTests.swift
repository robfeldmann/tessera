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
  /// The names of the owners that leave their layer open when asked to close it.
  var stubborn: Set<String> = []
  /// Whether the page leaves out the view that can be hidden, and whether it does without
  /// it.
  var isHidden = false
  var isGone = false
  var placement = LayerPlacement.besideOwner(.below)
  var scrollRow = 0
  var text = ""
  /// How many times the page was measured.
  var measured = 0
}

/// A block of cells that takes focus and presses, and records what it is told. It draws
/// itself with `*` while it is focused, and does not take a press of the right button.
private struct Pad: DescribedView {
  let name: String
  let told: Told
  var width = 6
  var height = 1
  var takesFocus = true
  var interest: PointerInterest = [.presses, .wheel]
  /// The one key the view takes.
  var takes: KeyCode?
  var takesRelease = true
  var declines = false

  var viewDescription: ViewDescription {
    ViewDescription(role: "pad", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var pointerInterest: PointerInterest {
    interest
  }

  var body: some View {
    EnvironmentReader { environment in
      TextRows(rows(filledWith: environment.isFocused ? "*" : "."))
    }
  }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    switch input {
    case .key(let key) where key.code == takes: DescribedEvent(name: "key")
    case .paste(let text): DescribedEvent(name: "paste", value: .string(text))
    default: nil
    }
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard pointer.kind != .press(.right), takesRelease || pointer.kind != .release(.left)
    else {
      return nil
    }
    let kind =
      switch pointer.kind {
      case .press: pointer.clickCount == 1 ? "press" : "press \(pointer.clickCount)"
      case .drag: "drag"
      case .release: "release"
      case .move: "move"
      case .scroll: "scroll"
      }
    let isOnView =
      if case .release = pointer.kind {
        pointer.isOnPressedView
      } else {
        pointer.isInside
      }
    return DescribedEvent(name: isOnView ? kind : kind + " outside")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("\(name): \(event.name)")
    if case .string(let text)? = event.value {
      told.text += text
    }
    return declines ? .ignored : .handled
  }

  private func rows(filledWith fill: String) -> String {
    let first = name + String(repeating: fill, count: max(0, width - name.count))
    let rest = String(repeating: fill, count: width)
    return ([first] + Array(repeating: rest, count: height - 1)).joined(separator: "\n")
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
  var policy = LayerPolicy.exclusive
  var placement = LayerPlacement.screen(.center)
  var coversAnchorWhenShort = false
  var avoidsFocus = false
  var dimsPage = false
  var takesFocus = false
  var takesPresses = false
  var declines = false
  /// The rect of the part named `part`, in the view's own cells.
  var part: Rect?
  @ViewBuilder var page: Page
  @ViewBuilder var layered: () -> Layered

  var viewDescription: ViewDescription {
    ViewDescription(role: "host", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var pointerInterest: PointerInterest {
    takesPresses ? .presses : []
  }

  var body: some View {
    page.layer(
      isOpen: told.open.contains(name), policy: policy, placement: placement,
      coversAnchorWhenShort: coversAnchorWhenShort, avoidsFocus: avoidsFocus,
      dimsPage: dimsPage,
      closeEvent: { DescribedEvent(name: "close \($0)") }, content: layered)
  }

  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart] {
    part.map { [DescribedPart(role: "part", label: "part", rect: $0)] } ?? []
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .press = pointer.kind else {
      return nil
    }
    return DescribedEvent(name: "press")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    told.lines.append("\(name): \(event.name)")
    if !told.stubborn.contains(name) {
      told.open.remove(name)
    }
    return declines ? .ignored : .handled
  }
}

/// A stack that counts how often it is measured and keeps what it holds out of the layout
/// while it is told to.
private struct Probe: Equatable, Layout {
  let told: Told
  var hides = false

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.told === rhs.told && lhs.hides == rhs.hides
  }

  func sizeThatFits(_ proposal: ProposedSize, subviews: Subviews) -> TerminalSize {
    told.measured += 1
    return hides ? TerminalSize(columns: 0, rows: 0) : subviews[0].sizeThatFits(proposal)
  }

  func placeSubviews(in bounds: Rect, proposal: ProposedSize, subviews: Subviews) {
    if !hides {
      subviews[0].place(at: bounds.origin, proposal: proposal)
    }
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
  private(set) var size: TerminalSize

  init(
    columns: Int = 40, rows: Int = 10, @ViewBuilder _ page: @escaping () -> Page
  ) {
    let app = PageApp(page: page)
    size = TerminalSize(columns: columns, rows: rows)
    self.app = app
    graph = ViewGraph(root: { app.body }, size: size)
    graph.layoutIfNeeded()
  }

  @discardableResult
  func send(_ events: InputEvent..., at time: Duration? = nil) -> [EventDisposition] {
    events.map { event in
      if case .resize(let size) = event {
        self.size = size
      }
      let disposition = Step.run(
        app, graph: graph, event: event, time: time, isolation: MainActor.shared)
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

  func buffer() -> Buffer {
    draw().buffer
  }

  /// Where the terminal's cursor is, or `nil` while it is hidden.
  func cursor() -> TerminalPosition? {
    draw().cursor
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

  /// The rows on screen, without the blank cells at their ends, up to `columns` when a
  /// scroll view draws its bar after them.
  func picture(columns: Int? = nil) -> [String] {
    let buffer = buffer()
    return (0..<size.rows).map { row in
      let cells = (0..<(columns ?? size.columns)).map { column -> String in
        if case .grapheme(let grapheme) = buffer[row, column].content {
          return grapheme
        }
        return " "
      }
      return String(cells.joined().reversed().drop { $0 == " " }.reversed())
    }
  }
}

private let backspace = InputEvent.key(Key(code: .backspace))
private let escape = InputEvent.key(Key(code: .escape))
private let interrupt = InputEvent.key(Key(code: .character("c"), modifiers: .control))
/// A style with a fill, which a dimmed page loses.
private let loud = Style(foreground: .ansi(.red), background: .ansi(.blue))
private let tab = InputEvent.key(Key(code: .tab))

private func key(_ character: Character) -> InputEvent {
  .key(Key(code: .character(character)))
}

private func mouse(_ kind: MouseEventKind, _ column: Int, _ row: Int) -> InputEvent {
  .mouse(
    MouseEvent(kind: kind, position: TerminalPosition(column: column, row: row)))
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct LayerTests {
  // MARK: Drawing

  @Test
  func `a layer is drawn over the page, which is dimmed below it when it asks for that`()
  {
    let told = Told()
    told.open = ["dialog"]
    let stage = Stage {
      Host(name: "dialog", told: told, dimsPage: true) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(0..<10, id: \.self) { row in
            TextRows("page row \(row) under the open dialog", style: loud)
          }
        }
      } layered: {
        VStack(spacing: 0) {
          Pad(name: "name", told: told, width: 12)
          Pad(name: "save", told: told, width: 12)
        }
      }
    }

    #expect(
      stage.picture() == [
        "page row 0 under the open dialog",
        "page row 1 under the open dialog",
        "page row 2 under the open dialog",
        "page row 3 under the open dialog",
        "page row 4 undname********dialog",
        "page row 5 undsave........dialog",
        "page row 6 under the open dialog",
        "page row 7 under the open dialog",
        "page row 8 under the open dialog",
        "page row 9 under the open dialog",
      ])
    let buffer = stage.buffer()
    let disabled = EnvironmentValues().styleRoles[.disabled]
    #expect(buffer[4, 0].style == disabled)
    #expect(buffer[4, 30].style == disabled)
    #expect(buffer[4, 16].style != disabled)

    stage.change { told.open = [] }
    #expect(stage.buffer()[4, 0].style == loud)
    #expect(stage.picture()[4] == "page row 4 under the open dialog")
  }

  @Test
  func `Tab in a layer draws the control it moves to as focused`() {
    let told = Told()
    told.open = ["dialog"]
    let stage = Stage(columns: 10, rows: 2) {
      Host(name: "dialog", told: told) {
        EmptyView()
      } layered: {
        VStack(spacing: 0) {
          Pad(name: "name", told: told, width: 10)
          Pad(name: "save", told: told, width: 10)
        }
      }
    }
    #expect(stage.picture() == ["name******", "save......"])

    stage.send(tab)

    #expect(stage.picture() == ["name......", "save******"])
  }

  @Test
  func `the described tree holds an open layer's views below its owner`() {
    let told = Told()
    let stage = Stage {
      Host(name: "dialog", told: told) {
        Slot(Pad(name: "open", told: told))
      } layered: {
        Slot("layer", Pad(name: "save", told: told))
      }
    }
    func below() -> [[String?]] {
      stage.graph.describedNodes().flatMap { host in
        [host.children, host.slots["layer"] ?? []].map { nodes in
          nodes.map { $0.viewDescription?.label }
        }
      }
    }
    #expect(below() == [["open"], []])

    stage.change { told.open = ["dialog"] }

    #expect(below() == [["open"], ["save"]])
  }

  @Test
  func `the page's caret shows only while the owner of the layer has the keys`() {
    /// The cursor while the layer is closed, then open.
    func cursors(
      ownerHoldsCaret: Bool, layerTakesFocus: Bool
    ) -> [TerminalPosition?] {
      let told = Told()
      let stage = Stage(columns: 12, rows: 4) {
        VStack(alignment: .leading, spacing: 0) {
          Host(
            name: "menu", told: told, placement: .besideOwner(.below), takesFocus: true
          ) {
            if ownerHoldsCaret {
              CaretMark()
            } else {
              TextRows("owner")
            }
          } layered: {
            Pad(name: "cut", told: told, takesFocus: layerTakesFocus)
          }
          if !ownerHoldsCaret {
            TextRows("row 1")
            CaretMark()
          }
        }
      }
      let closed = stage.cursor()
      stage.change { told.open = ["menu"] }
      return [closed, stage.cursor()]
    }
    let owner = TerminalPosition(column: 0, row: 0)
    let other = TerminalPosition(column: 0, row: 2)

    #expect(cursors(ownerHoldsCaret: true, layerTakesFocus: false) == [owner, owner])
    #expect(cursors(ownerHoldsCaret: true, layerTakesFocus: true) == [owner, nil])
    #expect(cursors(ownerHoldsCaret: false, layerTakesFocus: false) == [other, nil])
  }

  @Test
  func `a caret in a layer shows, and one a layer lies over does not`() {
    let told = Told()
    let stage = Stage(columns: 12, rows: 4) {
      Host(name: "hint", told: told, policy: .passive, placement: .screen(.top)) {
        Host(name: "dialog", told: told, placement: .screen(.bottom), takesFocus: true) {
          CaretMark()
        } layered: {
          CaretMark()
        }
      } layered: {
        Pad(name: "hint", told: told, width: 12, takesFocus: false)
      }
    }

    #expect(stage.cursor() == TerminalPosition(column: 0, row: 0))
    stage.change { told.open = ["hint"] }
    #expect(stage.cursor() == nil)
    stage.change { told.open = ["dialog"] }
    #expect(stage.cursor()?.row == 3)
  }

  // MARK: Keys

  @Test
  func `an open layer keeps every key but Ctrl-C from the page and the program`() {
    let told = Told()
    let stage = Stage {
      Host(name: "dialog", told: told) {
        Pad(name: "list", told: told, takes: .enter)
          .keyBinding("q", label: "quit") { told.lines.append("program: quit") }
      } layered: {
        Pad(name: "name", told: told, takes: .backspace)
      }
    }
    let enter = InputEvent.key(Key(code: .enter))
    #expect(stage.send(enter, key("q"), key("x")) == [.handled, .handled, .ignored])
    #expect(told.lines == ["list: key", "program: quit"])
    stage.change {
      told.lines = []
      told.open = ["dialog"]
    }

    let kept = stage.send(enter, key("q"), key("x"), backspace, .paste("a"))

    #expect(kept == Array(repeating: .handled, count: 5))
    #expect(told.lines == ["name: key", "name: paste"])
    #expect(stage.send(interrupt) == [.ignored])
    #expect(stage.app.applied == [key("x"), interrupt])
  }

  @Test
  func `Ctrl-C no view in a layer takes goes on to the page`() {
    let told = Told()
    let stage = Stage {
      Host(name: "dialog", told: told) {
        TextRows("page")
          .keyBinding("ctrl", "c", label: "stop") { told.lines.append("page: stop") }
      } layered: {
        if told.text.isEmpty {
          Pad(name: "name", told: told)
        } else {
          Pad(name: "name", told: told)
            .keyBinding("ctrl", "c", label: "stop") { told.lines.append("name: stop") }
        }
      }
    }
    stage.change { told.open = ["dialog"] }
    #expect(stage.send(interrupt) == [.handled])
    #expect(told.lines == ["page: stop"])
    #expect(
      stage.graph.keyOffers(for: Key(code: .character("c"), modifiers: .control))
        .map(\.stage) == [.program])

    stage.change { told.text = "takes it" }
    stage.send(interrupt)
    #expect(told.lines == ["page: stop", "name: stop"])
    #expect(stage.app.applied.isEmpty)
  }

  @Test
  func `Escape no view takes asks the owner to close the layer`() {
    let told = Told()
    told.open = ["dialog"]
    let stage = Stage {
      Host(name: "dialog", told: told) {
        Pad(name: "list", told: told, takes: .escape)
      } layered: {
        Pad(name: "name", told: told)
      }
    }
    #expect(stage.graph.keyOffers(for: Key(code: .escape)).last?.stage == .layer)

    #expect(stage.send(escape) == [.handled])

    #expect(told.lines == ["dialog: close escape"])
    #expect(stage.graph.lastDispatch?.stage == .layer)
    #expect(stage.graph.lastDispatch?.describedEvent?.name == "close escape")
    #expect(stage.app.applied.isEmpty)
    stage.send(escape)
    #expect(told.lines == ["dialog: close escape", "list: key"])
  }

  @Test
  func `Escape a view in the layer takes leaves the layer open`() {
    let told = Told()
    told.open = ["dialog"]
    let stage = Stage {
      Host(name: "dialog", told: told) {
        EmptyView()
      } layered: {
        Pad(name: "name", told: told, takes: .escape)
      }
    }

    stage.send(escape)

    #expect(told.lines == ["name: key"])
    #expect(told.open == ["dialog"])
  }

  @Test
  func `typing in a layer measures no view of the page`() {
    let told = Told()
    told.open = ["dialog"]
    let stage = Stage {
      Probe(told: told) {
        Host(name: "dialog", told: told) {
          Probe(told: told) { TextRows("page") }
        } layered: {
          VStack(spacing: 0) {
            TextRows(told.text)
            Pad(name: "name", told: told)
          }
        }
      }
    }
    let measured = told.measured

    stage.send(.paste("ab"), .paste("cd"))

    #expect(stage.picture()[4].contains("abcd"))
    #expect(measured > 0)
    #expect(told.measured == measured)
  }

  // MARK: The pointer

  /// A page of one wide pad whose owner opens a dialog of 12 by 4 cells in the middle, at
  /// column 14 and row 3, with a button on the dialog's second row.
  private func dialogStage(_ told: Told, takesPresses: Bool = false) -> Stage<some View> {
    Stage {
      VStack(alignment: .leading, spacing: 0) {
        Pad(name: "page", told: told, width: 40, height: 8)
        Host(name: "dialog", told: told, takesPresses: takesPresses) {
          TextRows("open the dialog")
        } layered: {
          VStack(alignment: .leading, spacing: 0) {
            TextRows("Are you sure")
            Pad(name: "yes", told: told)
          }
          .frame(width: 12, height: 4, alignment: .topLeading)
        }
      }
    }
  }

  @Test
  func `a press outside a layer closes it and reaches nothing else`() {
    let told = Told()
    told.open = ["dialog"]
    let stage = dialogStage(told)

    #expect(stage.send(mouse(.press(.left), 1, 1)) == [.handled])

    #expect(told.lines == ["dialog: close outsidePress"])
    #expect(stage.graph.lastDispatch?.stage == .layer)
    #expect(stage.app.applied.isEmpty)
    #expect(
      stage.send(mouse(.drag(.left), 2, 1), mouse(.release(.left), 2, 1))
        == [.handled, .handled])
    #expect(told.lines == ["dialog: close outsidePress"])
    #expect(stage.app.applied.isEmpty)
    stage.send(mouse(.press(.left), 1, 1))
    #expect(told.lines == ["dialog: close outsidePress", "page: press"])
  }

  @Test
  func `the wheel outside a layer reaches nothing and closes nothing`() {
    let told = Told()
    told.open = ["dialog"]
    let stage = dialogStage(told)

    #expect(stage.send(mouse(.scroll(.down), 1, 1)) == [.handled])

    #expect(told.lines.isEmpty)
    #expect(stage.app.applied.isEmpty)
  }

  @Test
  func `a press on a blank cell of a layer closes nothing and reaches nothing under it`()
  {
    let told = Told()
    told.open = ["dialog"]
    let stage = dialogStage(told)

    #expect(stage.send(mouse(.press(.left), 24, 6)) == [.handled])

    #expect(told.lines.isEmpty)
    #expect(told.open == ["dialog"])
    #expect(stage.app.applied.isEmpty)
  }

  @Test
  func `a button in a layer gets the press and the release on it`() {
    let told = Told()
    told.open = ["dialog"]
    let stage = dialogStage(told)

    stage.send(mouse(.press(.left), 15, 4), mouse(.release(.left), 16, 4))

    #expect(told.lines == ["yes: press", "yes: release"])
    #expect(told.open == ["dialog"])
  }

  @Test
  func `a press on the owner's own cells is the owner's, and closes when it takes none`()
  {
    let told = Told()
    let onOwner = mouse(.press(.left), 2, 8)
    var lines: [[String]] = []
    for takesPresses in [true, false] {
      told.open = ["dialog"]
      told.lines = []
      dialogStage(told, takesPresses: takesPresses).send(onOwner)
      lines.append(told.lines)
    }

    #expect(lines == [["dialog: press"], ["dialog: close outsidePress"]])
  }

  @Test
  func `a drag that leaves the layer stays with the view that took the press`() {
    let told = Told()
    told.open = ["dialog"]
    let stage = dialogStage(told)

    stage.send(
      mouse(.press(.left), 15, 4), mouse(.drag(.left), 1, 1),
      mouse(.release(.left), 1, 1))

    #expect(told.lines == ["yes: press", "yes: drag outside", "yes: release outside"])
    #expect(told.open == ["dialog"])
  }

  @Test
  func `a view scrolled out of sight or under a layer that opens keeps its press`() {
    let told = Told()
    let stage = Stage(columns: 12, rows: 4) {
      Host(name: "dialog", told: told, placement: .screen(.top)) {
        ScrollView(offset: .constant(TerminalPosition(column: 0, row: told.scrollRow))) {
          VStack(alignment: .leading, spacing: 0) {
            Pad(name: "list", told: told)
            ForEach(1..<12, id: \.self) { TextRows("row \($0)") }
          }
        }
      } layered: {
        Pad(name: "yes", told: told)
      }
    }

    stage.send(mouse(.press(.left), 1, 0))
    stage.change { told.scrollRow = 4 }
    stage.send(mouse(.drag(.left), 1, 0))
    stage.change { told.open = ["dialog"] }
    stage.send(mouse(.release(.left), 1, 0))

    #expect(told.lines == ["list: press", "list: drag outside", "list: release outside"])
    #expect(told.open == ["dialog"])
  }

  @Test
  func `a second button pressed outside while one is held closes nothing`() {
    let told = Told()
    told.open = ["dialog"]
    let stage = dialogStage(told)
    let sent = stage.send(
      mouse(.press(.left), 15, 4), mouse(.press(.right), 1, 1),
      mouse(.release(.right), 1, 1), mouse(.release(.left), 15, 4))

    #expect(sent == Array(repeating: .handled, count: 4))
    #expect(told.lines == ["yes: press", "yes: release outside", "yes: release"])
    #expect(told.open == ["dialog"])
    #expect(stage.app.applied.isEmpty)
  }

  @Test
  func `a press on the owner's cells under another layer closes and is not the owner's`()
  {
    let told = Told()
    let stage = Stage {
      Host(name: "hint", told: told, policy: .companion, placement: .screen(.top)) {
        Host(name: "dialog", told: told, takesPresses: true) {
          TextRows("open the dialog")
        } layered: {
          Pad(name: "yes", told: told)
        }
      } layered: {
        Pad(name: "hint", told: told, width: 40, takesFocus: false, interest: [])
      }
    }
    stage.change { told.open = ["hint"] }
    stage.change { told.open.insert("dialog") }
    stage.send(mouse(.press(.left), 2, 0))

    #expect(told.lines == ["dialog: close outsidePress"])
  }

  @Test
  func `a press after the one that closed a layer starts a new click`() {
    let told = Told()
    let stage = dialogStage(told)
    let press = mouse(.press(.left), 1, 1)
    let release = mouse(.release(.left), 1, 1)
    stage.send(press, release, at: .zero)
    stage.change { told.open = ["dialog"] }
    stage.send(press, release, at: .milliseconds(100))
    stage.send(press, at: .milliseconds(200))

    #expect(
      told.lines == [
        "page: press", "page: release", "dialog: close outsidePress", "page: press",
      ])
  }

  @Test
  func `a press outside closes the layer after a release that was lost`() {
    let told = Told()
    told.open = ["dialog"]
    told.stubborn = ["dialog"]
    let stage = dialogStage(told)

    stage.send(mouse(.press(.left), 15, 4), mouse(.press(.left), 1, 1))
    #expect(told.lines == ["yes: press", "dialog: close outsidePress"])

    stage.send(mouse(.release(.left), 1, 1))
    #expect(told.lines == ["yes: press", "dialog: close outsidePress"])
  }

  @Test
  func `a layer that closes during a press leaves the release to no view`() {
    let told = Told()
    told.open = ["dialog"]
    let stage = dialogStage(told)
    stage.send(mouse(.press(.left), 15, 4))

    stage.change { told.open = [] }
    stage.send(mouse(.drag(.left), 15, 4), mouse(.release(.left), 15, 4))

    #expect(told.lines == ["yes: press"])
    stage.send(mouse(.press(.left), 15, 4))
    #expect(told.lines == ["yes: press", "page: press"])
  }

  @Test(arguments: [false, true])
  func `a release the view in a layer does not take stays from the program`(
    pressCloses: Bool
  ) {
    let told = Told()
    told.open = ["dialog"]
    let stage = Stage {
      Host(name: "dialog", told: told) {
        EmptyView()
      } layered: {
        Pad(name: "yes", told: told, takesRelease: false)
      }
    }
    let (column, row) = (18, 4)
    stage.send(mouse(.press(.left), column, row))
    if pressCloses {
      stage.change { told.open = [] }
    }

    #expect(stage.send(mouse(.release(.left), column, row)) == [.handled])

    #expect(told.lines == ["yes: press"])
    #expect(stage.app.applied.isEmpty)
  }

  @Test
  func `a new press after one that closed a layer is the program's with its release`() {
    let told = Told()
    told.open = ["dialog"]
    let stage = dialogStage(told)
    let press = mouse(.press(.left), 30, 9)
    let release = mouse(.release(.left), 30, 9)
    stage.send(press)
    #expect(told.open.isEmpty)

    // The first press's release was lost.
    stage.send(press, release)

    #expect(stage.app.applied == [press, release])
  }

  @Test
  func `a release that names no button ends what follows the press that closed a layer`()
  {
    let told = Told()
    told.open = ["dialog"]
    let stage = dialogStage(told)
    let drag = mouse(.drag(.left), 30, 9)
    stage.send(mouse(.press(.left), 30, 9))

    #expect(stage.send(mouse(.release(nil), 30, 9), drag) == [.handled, .ignored])

    #expect(stage.app.applied == [drag])
  }

  @Test
  func `a layer that opens during a press puts the release outside the pressed view`() {
    let told = Told()
    let stage = dialogStage(told)
    stage.send(mouse(.press(.left), 1, 1))

    stage.change { told.open = ["dialog"] }
    stage.send(mouse(.drag(.left), 15, 4), mouse(.release(.left), 1, 1))

    #expect(told.lines == ["page: press", "page: drag", "page: release outside"])
    #expect(told.open == ["dialog"])
  }

  // MARK: A layer in a layer

  /// A dialog of 20 by 4 cells whose `more` button opens a menu of 6 by 2 beside it.
  private func nestedStage(_ told: Told) -> Stage<some View> {
    Stage {
      Host(name: "dialog", told: told) {
        Pad(name: "page", told: told, width: 40, height: 10)
      } layered: {
        VStack(alignment: .leading, spacing: 0) {
          Host(name: "menu", told: told, placement: .besideOwner(.below)) {
            Pad(name: "more", told: told)
          } layered: {
            Pad(name: "cut", told: told, height: 2)
          }
          Pad(name: "yes", told: told)
        }
        .frame(width: 20, height: 4, alignment: .topLeading)
      }
    }
  }

  @Test
  func `Escape and a press outside close the inner layer first`() {
    let told = Told()
    let stage = nestedStage(told)
    stage.change { told.open = ["dialog"] }
    stage.change { told.open.insert("menu") }
    #expect(
      stage.picture()[3...6].map { $0.dropFirst(8).prefix(16) } == [
        "..more..........", "..cut***........", "..******........", "................",
      ])

    stage.send(escape)
    #expect(told.lines == ["menu: close escape"])
    #expect(stage.picture()[3].contains("more**"))

    stage.change { told.open.insert("menu") }
    stage.send(mouse(.press(.left), 24, 4))
    #expect(told.lines == ["menu: close escape", "menu: close outsidePress"])

    stage.send(mouse(.press(.left), 1, 1))
    #expect(told.lines.last == "dialog: close outsidePress")
    #expect(told.open.isEmpty)
  }

  @Test
  func `an outer layer that closes takes the inner one with it`() {
    let told = Told()
    let stage = nestedStage(told)
    stage.change { told.open = ["dialog"] }
    stage.change { told.open.insert("menu") }

    stage.change { told.open.remove("dialog") }

    #expect(
      stage.picture() == ["page" + String(repeating: "*", count: 36)]
        + Array(repeating: String(repeating: "*", count: 40), count: 9))
    #expect(told.lines.isEmpty)
    stage.send(escape)
    #expect(stage.app.applied == [escape])
  }

  // MARK: Place

  @Test
  func `a resize places an open layer again and gives it no more than the screen`() {
    let told = Told()
    told.open = ["dialog"]
    let stage = Stage {
      Host(name: "dialog", told: told) {
        EmptyView()
      } layered: {
        ScrollView(offset: .constant(TerminalPosition(column: 0, row: told.scrollRow))) {
          Pad(name: "body", told: told, width: 30, height: 20)
        }
        .frame(width: 30)
      }
    }
    func frame() -> String? {
      stage.graph.dump().split(separator: "\n").first { $0.hasPrefix("layer ") }?
        .split(separator: "=").last.map(String.init)
    }
    var frames = [frame()]

    stage.send(.resize(TerminalSize(columns: 50, rows: 30)))
    frames.append(frame())
    stage.send(.resize(TerminalSize(columns: 20, rows: 5)))
    frames.append(frame())

    #expect(frames == ["(5,0,30x10)", "(10,0,30x30)", "(0,0,20x5)"])
    #expect(stage.send(mouse(.press(.left), 0, 0)) == [.handled])
    #expect(told.lines == ["body: press"])
  }

  @Test
  func `a layer beside its owner follows it, on the side that has the rows`() {
    let told = Told()
    told.open = ["menu"]
    let stage = Stage(columns: 12, rows: 6) {
      ScrollView(offset: .constant(TerminalPosition(column: 0, row: told.scrollRow))) {
        VStack(alignment: .leading, spacing: 0) {
          ForEach(0..<4, id: \.self) { TextRows("row \($0)") }
          Host(name: "menu", told: told, placement: .besideOwner(.below)) {
            TextRows("owner")
          } layered: {
            Pad(name: "cut", told: told, width: 3, height: 2)
          }
          ForEach(5..<12, id: \.self) { TextRows("row \($0)") }
        }
      }
    }
    #expect(
      stage.picture(columns: 11)
        == ["row 0", "row 1", "cut 2", "*** 3", "owner", "row 5"])

    stage.change { told.scrollRow = 2 }

    #expect(
      stage.picture(columns: 11)
        == ["row 2", "row 3", "owner", "cut 5", "*** 6", "row 7"])
  }

  @Test
  func `a layer beside a part of its owner lies next to that part`() {
    let told = Told()
    told.open = ["bar"]
    let stage = Stage(columns: 12, rows: 3) {
      Host(
        name: "bar", told: told, placement: .besideOwner(part: "part", .below),
        part: Rect(column: 5, row: 0, columns: 4, rows: 1)
      ) {
        TextRows("File Edit")
      } layered: {
        Pad(name: "cut", told: told, width: 4)
      }
    }

    #expect(stage.picture() == ["File Edit", "     cut*", ""])
  }

  @Test
  func `a layer that stays clear of the focused view goes to the other edge`() {
    let told = Told()
    told.open = ["sheet"]
    let stage = Stage(columns: 8, rows: 4) {
      Host(
        name: "sheet", told: told, policy: .companion, placement: .screen(.bottom),
        avoidsFocus: true
      ) {
        VStack(alignment: .leading, spacing: 0) {
          Pad(name: "top", told: told, width: 8)
          TextRows("two\nthree")
          Pad(name: "last", told: told, width: 8)
        }
      } layered: {
        Pad(name: "sheet", told: told, width: 8, takesFocus: false)
      }
    }
    #expect(stage.picture() == ["top*****", "two", "three", "sheet..."])

    stage.send(tab)

    #expect(stage.picture() == ["sheet...", "two", "three", "last****"])
  }

  @Test
  func `focus in a layer opened inside one that stays clear of it moves neither`() {
    let told = Told()
    told.open = ["sheet"]
    let stage = Stage(columns: 8, rows: 4) {
      Host(
        name: "sheet", told: told, policy: .companion, placement: .screen(.bottom),
        avoidsFocus: true
      ) {
        Pad(name: "top", told: told, width: 8)
      } layered: {
        Host(name: "menu", told: told, placement: .screen(.bottom)) {
          Pad(name: "sheet", told: told, width: 8, takesFocus: false)
        } layered: {
          Pad(name: "cut", told: told, width: 4)
        }
      }
    }
    stage.change { told.open.insert("menu") }

    #expect(stage.picture() == ["top.....", "", "", "shcut*.."])
  }

  @Test
  func `a layer that covers its owner when short keeps its rows`() {
    let told = Told()
    told.open = ["menu"]
    let stage = Stage(columns: 8, rows: 5) {
      VStack(alignment: .leading, spacing: 0) {
        TextRows("one\ntwo")
        Host(
          name: "menu", told: told, placement: .besideOwner(.below),
          coversAnchorWhenShort: true
        ) {
          TextRows("owner")
        } layered: {
          TextRows("a\nb\nc\nd")
        }
      }
    }

    #expect(stage.picture() == ["one", "awo", "bwner", "c", "d"])
  }

  @Test
  func `a layer with less room than it asks for is laid out again in that room`() {
    let told = Told()
    told.open = ["menu"]
    let stage = Stage(columns: 8, rows: 4) {
      VStack(alignment: .leading, spacing: 0) {
        Host(name: "menu", told: told, placement: .besideOwner(.below)) {
          TextRows("owner")
        } layered: {
          VStack(alignment: .leading, spacing: 0) {
            ScrollView(offset: .constant(TerminalPosition(column: 0, row: 0))) {
              TextRows((0..<9).map { "row \($0)" }.joined(separator: "\n"))
            }
            TextRows("foot")
          }
        }
      }
    }

    #expect(stage.picture(columns: 5) == ["owner", "row 0", "row 1", "foot"])
  }

  // MARK: Nowhere to be drawn

  /// The owner of an open menu among scrolled rows, which `told` can hide or leave out.
  private func scrolledStage(_ told: Told) -> Stage<some View> {
    Stage(columns: 12, rows: 4) {
      ScrollView(offset: .constant(TerminalPosition(column: 0, row: told.scrollRow))) {
        VStack(alignment: .leading, spacing: 0) {
          if !told.isGone {
            Probe(told: told, hides: told.isHidden) {
              Host(name: "menu", told: told, placement: told.placement) {
                TextRows("owner")
              } layered: {
                Pad(name: "cut" + told.text, told: told, width: 3)
              }
            }
          }
          Pad(name: "one", told: told)
          ForEach(2..<12, id: \.self) { TextRows("row \($0)") }
        }
      }
    }
  }

  @Test
  func `an owner whose control goes out of sight is asked once to close its layer`() {
    let told = Told()
    told.open = ["menu"]
    told.stubborn = ["menu"]
    let stage = scrolledStage(told)
    #expect(stage.picture(columns: 11)[1] == "cut...")

    stage.change { told.scrollRow = 3 }
    stage.change { told.scrollRow = 4 }
    stage.change { told.text = "!" }
    stage.send(key("x"))

    #expect(told.lines == ["menu: close anchorHidden"])
    #expect(!stage.picture().joined().contains("cut"))

    stage.change { told.scrollRow = 0 }
    #expect(stage.picture()[1].hasPrefix("cut"))
    stage.change { told.scrollRow = 3 }
    #expect(told.lines == ["menu: close anchorHidden", "menu: close anchorHidden"])
  }

  @Test
  func
    `a layer in one whose control goes out of sight keeps the keys and is asked to close`()
  {
    let told = Told()
    told.stubborn = ["menu", "sub"]
    let stage = Stage(columns: 12, rows: 4) {
      ScrollView(offset: .constant(TerminalPosition(column: 0, row: told.scrollRow))) {
        VStack(alignment: .leading, spacing: 0) {
          Host(name: "menu", told: told, placement: .besideOwner(.below)) {
            TextRows("owner")
          } layered: {
            Host(name: "sub", told: told) {
              Pad(name: "cut", told: told, width: 3)
            } layered: {
              Pad(name: "deep", told: told)
            }
          }
          ForEach(1..<12, id: \.self) { TextRows("row \($0)") }
        }
      }
    }
    stage.change { told.open = ["menu"] }
    stage.change { told.open.insert("sub") }

    stage.change { told.scrollRow = 3 }

    #expect(stage.graph.openLayers.map(\.holdsKeys) == [false, true])
    #expect(
      told.lines.sorted() == ["menu: close anchorHidden", "sub: close anchorHidden"])
  }

  @Test(arguments: [LayerPlacement.besideOwner(.below), .screen(.center)])
  func `a hidden owner is asked to close its layer, which is not drawn`(
    placement: LayerPlacement
  ) {
    let told = Told()
    told.placement = placement
    told.open = ["menu"]
    let stage = scrolledStage(told)

    stage.change { told.isHidden = true }

    #expect(told.lines == ["menu: close anchorHidden"])
    #expect(told.open.isEmpty)
    #expect(stage.picture(columns: 11) == ["one***", "row 2", "row 3", "row 4"])
  }

  // MARK: Inert

  @Test
  func `a layer in an inert view is drawn and takes no part in input`() {
    let told = Told()
    told.open = ["dialog"]
    told.stubborn = ["dialog"]
    told.isHidden = true
    let stage = Stage(columns: 12, rows: 4) {
      ScrollView(offset: .constant(TerminalPosition(column: 0, row: told.scrollRow))) {
        VStack(alignment: .leading, spacing: 0) {
          Host(name: "dialog", told: told, placement: .besideOwner(.below)) {
            TextRows("owner")
          } layered: {
            Pad(name: "yes", told: told, takes: .escape)
          }
          .inert(told.isHidden)
          TextRows("row 1")
          Pad(name: "list", told: told, takes: .enter)
          ForEach(3..<12, id: \.self) { TextRows("row \($0)") }
        }
      }
    }
    let enter = InputEvent.key(Key(code: .enter))
    let onLayer = mouse(.press(.left), 1, 1)

    #expect(stage.picture(columns: 11) == ["owner", "yes...", "list**", "row 3"])
    #expect(stage.send(enter, escape, onLayer) == [.handled, .ignored, .ignored])
    stage.send(mouse(.press(.left), 1, 2))
    stage.change { told.scrollRow = 2 }
    #expect(told.lines == ["list: key", "list: press"])
    #expect(stage.app.applied == [escape, onLayer])

    stage.change { told.scrollRow = 0 }
    stage.change { told.isHidden = false }
    #expect(stage.picture(columns: 11) == ["owner", "yes***", "list..", "row 3"])
    stage.send(escape)
    #expect(told.lines.last == "yes: key")
  }

  @Test
  func `a layer goes with its owner, which is told nothing`() {
    let told = Told()
    told.open = ["menu"]
    let stage = scrolledStage(told)

    stage.change { told.isGone = true }

    #expect(told.lines.isEmpty)
    #expect(stage.picture(columns: 11) == ["one***", "row 2", "row 3", "row 4"])
    stage.send(key("x"))
    #expect(stage.app.applied == [key("x")])
  }

  /// A page under the layer of `menu`, which holds the view `row`; both take what they are
  /// told unless they decline it, and the menu stays open.
  private func menuStage(
    _ told: Told, rowDeclines: Bool = true, menuDeclines: Bool = false,
    menuTakesPresses: Bool = true, rowTakes: KeyCode? = nil
  ) -> Stage<some View> {
    told.open = ["menu"]
    told.stubborn = ["menu"]
    return Stage {
      Host(
        name: "menu", told: told, takesPresses: menuTakesPresses, declines: menuDeclines
      ) {
        TextRows("page")
      } layered: {
        Pad(name: "row", told: told, takes: rowTakes, declines: rowDeclines)
      }
    }
  }

  @Test
  func `an event no view in a layer takes goes to the owner of the layer alone`() {
    let told = Told()
    let stage = menuStage(told)

    #expect(stage.send(mouse(.press(.left), 18, 4)) == [.handled])
    #expect(stage.graph.lastDispatch?.stage == .layer)
    #expect(stage.graph.lastDispatch?.handler == stage.graph.lastDispatch?.path.last)
    #expect(told.lines == ["row: press", "menu: press"])
    #expect(stage.send(mouse(.release(.left), 18, 4)) == [.handled])
    #expect(told.lines == ["row: press", "menu: press", "row: release", "menu: release"])
    #expect(stage.app.applied.isEmpty)
  }

  @Test
  func `a key and a turn of the wheel a layer declines go to its owner`() {
    let told = Told()
    let stage = menuStage(told, rowTakes: .enter)

    #expect(stage.send(.key(Key(code: .enter))) == [.handled])
    #expect(stage.graph.lastDispatch?.stage == .layer)
    #expect(stage.send(mouse(.scroll(.down), 18, 4)) == [.handled])
    #expect(stage.graph.lastDispatch?.stage == .layer)
    #expect(told.lines == ["row: key", "menu: key", "row: scroll", "menu: scroll"])
    #expect(stage.app.applied.isEmpty)
  }

  @Test
  func `a press held in a layer ends when its owner is made inert`() {
    let told = Told()
    told.open = ["menu"]
    told.stubborn = ["menu"]
    let stage = Stage {
      VStack(alignment: .leading, spacing: 0) {
        Pad(name: "page", told: told, takesFocus: false)
        Host(name: "menu", told: told, takesPresses: true) {
          TextRows("owner")
        } layered: {
          Pad(name: "row", told: told, declines: true)
        }
        .inert(told.isHidden)
      }
    }
    stage.send(mouse(.press(.left), 18, 4))
    stage.change { told.isHidden = true }
    stage.send(mouse(.release(.left), 18, 4))

    #expect(told.lines == ["row: press", "menu: press"])
  }

  @Test
  func `an event neither a layer nor its owner takes reaches nothing else`() {
    let told = Told()
    let stage = menuStage(told, menuDeclines: true)

    #expect(stage.send(mouse(.press(.left), 18, 4)) == [.handled])
    #expect(told.lines == ["row: press", "menu: press"])
    #expect(stage.app.applied.isEmpty)
  }

  @Test
  func `an event a view in a layer takes is not handed to the owner`() {
    let told = Told()
    let stage = menuStage(told, rowDeclines: false)
    stage.send(mouse(.press(.left), 18, 4))

    #expect(told.lines == ["row: press"])
  }

  @Test
  func `an owner that takes no input is handed nothing by its layer`() {
    let told = Told()
    let stage = menuStage(told, menuTakesPresses: false)
    stage.send(mouse(.press(.left), 18, 4))

    #expect(told.lines == ["row: press"])
  }

  @Test
  func `a layer opened by a view in a layer hands to that view, not to the outer owner`()
  {
    let told = Told()
    told.open = ["menu", "sub"]
    told.stubborn = ["menu", "sub"]
    let stage = Stage {
      Host(name: "menu", told: told, takesPresses: true) {
        TextRows("page")
      } layered: {
        Host(
          name: "sub", told: told, placement: .screen(.top), takesPresses: true,
          declines: true
        ) {
          TextRows("inner")
        } layered: {
          Pad(name: "row", told: told, declines: true)
        }
      }
    }
    stage.send(mouse(.press(.left), 18, 0))

    #expect(told.lines == ["row: press", "sub: press"])
  }
}
