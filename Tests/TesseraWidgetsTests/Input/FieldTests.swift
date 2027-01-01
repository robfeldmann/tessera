import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

// MARK: - The page's controls

/// The cells of a control as the field's page draws it, so a screen shows the control where
/// the field puts it and at the width the field gives it: an edge cell, the value, what
/// stands at the end of the well, and an edge cell.
struct Well: KindView, Equatable {
  struct Piece: Equatable {
    var text: String
    var role: StyleRole
  }

  static var role: String { "well" }

  static var cells: KindCells { .drawn }

  static var props: [KindProp<Self>] {
    [KindProp("disabled", \.isDisabled)]
  }

  var lines: [String]
  /// The text at the end, each piece in its role.
  var tail: [Piece] = []
  var valueRole: StyleRole = .primary
  /// The cells the control is wide; `nil` takes the width it is offered.
  var width: Int?
  var isDisabled = false
  /// Whether a focused well shows the cursor after its value.
  var hasCursor = false
  /// Whether the edges show at rest, as they do with no colour.
  var isEdged = false

  var isFocusable: Bool { !isDisabled }

  var body: some View {
    EnvironmentReader { environment in
      WellLeaf(well: self, isFocused: environment.isFocused && !isDisabled)
    }
  }

  init(_ lines: String..., width: Int? = nil) {
    self.lines = lines
    self.width = width
  }

  static func select(_ value: String, width: Int? = nil, marker: String = "▾") -> Self {
    var well = Self(value, width: width)
    well.tail = [Piece(text: marker, role: .secondary)]
    return well
  }

  static func stepper(_ value: String, ascii: Bool = false) -> Self {
    var well = Self(value)
    well.tail = [
      Piece(text: ascii ? "|" : "│", role: .border),
      Piece(text: ascii ? " ^ " : " ˄ ", role: .primary),
      Piece(text: ascii ? "|" : "│", role: .border),
      Piece(text: ascii ? " v" : " ˅", role: .primary),
    ]
    return well
  }

  static func secret(_ value: String, ascii: Bool = false) -> Self {
    var well = Self(value)
    well.tail = [
      Piece(text: ascii ? "|" : "│", role: .border),
      Piece(text: " Show", role: .primary),
    ]
    return well
  }

  static func placeholder(_ text: String) -> Self {
    var well = Self(text)
    well.valueRole = .secondary
    return well
  }

  func typing() -> Self {
    var well = self
    well.hasCursor = true
    return well
  }

  func edged() -> Self {
    var well = self
    well.isEdged = true
    return well
  }

  func disabled() -> Self {
    var well = self
    well.isDisabled = true
    return well
  }
}

/// A control that says itself whether it takes focus and presses, as a text entry does.
private struct Entry: InteractiveKind, Equatable {
  static var role: String { "entry" }
  static var cells: KindCells { .drawn }
  static var props: [KindProp<Self>] { [KindProp("disabled", \.isOff)] }

  var isOff = false
  var isFocusable: Bool { !isOff }
  var pointerInterest: PointerInterest { isOff ? [] : .presses }
  var body: some View { TextRows("entry") }
}

private struct WrappedToggle: View {
  var beside: Bool

  var body: some View {
    VStack {
      TextRows("on")
      Toggle(isOn: false)
      if beside {
        Toggle(isOn: true)
      }
    }
  }
}

private struct WellLeaf: Equatable, LeafView {
  var well: Well
  var isFocused: Bool

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
  ) -> TerminalSize {
    TerminalSize(
      columns: well.width ?? proposal.width ?? 24,
      rows: min(well.lines.count, proposal.height ?? well.lines.count))
  }

  func render(
    in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
  ) {
    let roles = environment.styleRoles
    let ascii = environment.charset == .ascii
    let columns = region.bounds.size.columns
    let focused = isFocused
    let failing = environment.isFieldInvalid
    let fill = roles[.surface]
    func style(_ role: StyleRole) -> Style {
      well.isDisabled ? roles[.disabled] : fill.merging(roles[role])
    }
    var edges = (leading: " ", trailing: " ")
    var edge = style(.primary)
    if well.isDisabled {
      edges = ("[", "]")
      edge = roles[.disabled]
    } else if focused {
      edges = TextEntryLook.focusedEdges(in: environment)
      edge = style(failing ? .error : .focus)
      edge.attributes.insert(.bold)
    } else if failing || well.isEdged {
      edges = ascii ? ("|", "|") : ("│", "│")
      edge = style(failing ? .error : .primary)
    }
    let tailColumns = well.tail.reduce(0) { $0 + cellWidth(of: $1.text) }
    for (row, line) in well.lines.enumerated() {
      func write(_ text: String, _ column: Int, _ style: Style) {
        region.write(text, at: TerminalPosition(column: column, row: row), style: style)
      }
      write(String(repeating: " ", count: columns), 0, style(.primary))
      let room = columns - 2 - tailColumns
      var value = line
      if cellWidth(of: value) > room {
        let ellipsis = ascii ? "..." : "…"
        value = String(value.prefix(max(room - cellWidth(of: ellipsis), 0))) + ellipsis
      }
      write(value, 1, style(well.valueRole))
      var column = columns - 1 - tailColumns
      for piece in well.tail {
        write(piece.text, column, style(piece.role))
        column += cellWidth(of: piece.text)
      }
      write(edges.leading, 0, edge)
      write(edges.trailing, columns - 1, edge)
      if focused, well.hasCursor {
        var cursor = Style()
        cursor.attributes.insert(.reverse)
        write(" ", 1 + cellWidth(of: line), cursor)
      }
    }
  }
}

// MARK: - The page's samples

/// The samples of the page's `default` state. `ascii` writes the controls' own glyphs.
@MainActor
@ViewBuilder
private func defaultSample(ascii: Bool = false) -> some View {
  let mask = String(repeating: ascii ? "*" : "•", count: 14)
  VStack(spacing: .md) {
    Field("App name") { Well("booking-api") }
      .hint("Lowercase letters, numbers and hyphens")
      .required()
      .tone(.accent)
    Field("Port") { Well("70000") }.error("Enter a valid port number")
    Field("Region") { Well.select("eu-west-1", marker: ascii ? "v" : "▾") }
      .warning("eu-west-1 is nearly at capacity")
    Field("Token") {
      // The token's well shows its edges with its placeholder.
      Well.secret("", ascii: ascii).placeholderValue("Required")
    }
    .error()
    Field("Sync") { Toggle("Sync now", isOn: true) }.warning()
    Field([TextSpan("API", tokens: [.strong]), TextSpan(" key")]) {
      Well.secret(mask, ascii: ascii)
    }
    .hint([TextSpan("Stored in "), TextSpan("~/.config/vale", tokens: [.path])])
  }
}

extension Well {
  fileprivate func placeholderValue(_ text: String) -> Well {
    var well = self
    well.lines = [text]
    well.valueRole = .secondary
    return well
  }
}

@MainActor
@ViewBuilder
private func rowSample(ascii: Bool = false) -> some View {
  VStack {
    Field("Auto-update") {
      Well.select("daily", marker: ascii ? "v" : "▾")
    }
    .hint("Looks each day, updates at boot")
    .fieldStyle(.row)
    Field("Retries") { Well.stepper("3", ascii: ascii) }.fieldStyle(.row)
    Field("Endpoint") { Well("https://ci.example.com") }
      .warning("Slow to respond, retrying")
      .fieldStyle(.row)
    Field("Open at login") { Toggle(isOn: true) }
      .hint("Start vale-api when you sign in")
      .fieldStyle(.row)
    Field("Telemetry") { Toggle(isOn: false) }
      .error("Turned off by your admin")
      .fieldStyle(.row)
  }
}

@MainActor
@ViewBuilder
private func gridSample() -> some View {
  VStack(spacing: .md) {
    Field("Name") { Well("users") }.labelWidth(.characters(14)).fieldStyle(.grid)
    Field("Region") { Well.select("eu-west-1") }
      .labelWidth(.characters(14))
      .warning("Almost at its limit")
      .fieldStyle(.grid)
    Field("Replicas") { Well("3") }
      .labelWidth(.fraction(0.3))
      .error("This region allows at most 2 replicas")
      .fieldStyle(.grid)
    Field("Public") { Toggle(isOn: false) }
      .labelWidth(.characters(14))
      .hint("Visible to anyone with the URL")
      .fieldStyle(.grid)
    Field { Toggle("Back up daily", isOn: true) }
      .labelWidth(.characters(14))
      .fieldStyle(.grid)
  }
}

@MainActor
@ViewBuilder
private func previewSample() -> some View {
  VStack(spacing: .md) {
    Field("Service name") { Well("booking-api") }
      .hint("Plain small letters, numbers, dashes")
      .required()
    Field("Port") { Well("70000") }.error("Only 1 to 65535")
    Field("Region") { Well.select("eu-west-1") }.warning("Near the limit")
    Field("Auto-update") { Well.select("Daily") }
      .hint("Look nightly, apply on close")
      .fieldStyle(.row)
    Field("Open at sign-in") { Toggle(isOn: true) }
      .hint("Start when you sign in")
      .fieldStyle(.row)
    Field("Telemetry") { Toggle(isOn: false) }
      .error("Locked by your administrator")
      .fieldStyle(.row)
    Field("Replicas") { Well("3") }.error("Your plan has 2 at most").fieldStyle(.grid)
    Field("Due") { Well.select("Oct 30, 2026", width: 24) }.fieldStyle(.grid)
  }
}

/// The five looks a field's words take. The page draws the second and the fourth focused,
/// which one screen cannot do, so a test composes them from two.
@MainActor
@ViewBuilder
private func looksSample() -> some View {
  VStack(spacing: .md) {
    Field("Service") { Well("booking-api") }.hint("Lowercase letters")
    Field("Service") { Well("booking-api").typing() }.hint("Lowercase letters")
    Field("Service") { Well("booking-api") }.error("Already taken")
    Field("Service") { Well("booking-api").typing() }.error("Already taken")
    Field("Service") { Well("booking-api").disabled() }.hint("Set by your admin")
      .disabledAround()
  }
}

@MainActor
@ViewBuilder
private func wrapSample() -> some View {
  VStack(spacing: .md) {
    Field("Escalation address for the team on call") { Well("oncall@example") }
      .required()
      .error(
        "Enter a whole address, such as oncall@example.com, or leave it empty to page "
          + "nobody")
    Field("通知の送信先") { Well("運用チーム") }
      .hint("失敗したときに知らせる相手の名前を入力します")
  }
}

@MainActor
@ViewBuilder
private func wrapBesideSample() -> some View {
  VStack(spacing: .md) {
    Field("Escalation address") { Well("oncall@example") }
      .required()
      .error("Enter a whole address, such as oncall@example.com")
      .fieldStyle(.grid)
    Field("Keep logs after a failed deploy") { Well.select("30 days") }
      .hint("Older logs are deleted at midnight and cannot be brought back")
      .fieldStyle(.row)
  }
}

/// The settings form. `notes` are the rows its editor wraps to at the width; `edged` draws
/// every well's edges, as with no colour.
@MainActor
@ViewBuilder
private func formSample(notes: [String], edged: Bool = false) -> some View {
  let wells = { (well: Well) in edged ? well.edged() : well }
  VStack(spacing: .md) {
    Field("Name") { wells(Well.placeholder("vale-api")) }
      .required()
      .error("Enter a name")
      .fieldStyle(.grid)
    Field("Email") { wells(Well("rob@example.com").typing()) }
      .hint("Where alerts go")
      .fieldStyle(.grid)
    Field("Region") { wells(Well.select("eu-west-1")) }.fieldStyle(.grid)
    Field("Retries") { wells(Well.stepper("3")) }.fieldStyle(.grid)
    Field("API token") {
      wells(Well.secret(String(repeating: "•", count: 14)))
    }.fieldStyle(.grid)
    Field("Alerts") { Toggle(isOn: true) }.fieldStyle(.grid)
    Field("Notes") { Editor(text: notes.joined(separator: " ")) }.fieldStyle(.grid)
  }
}

private let tab = listKey(.tab)

// MARK: - A program to press

/// The switches of a form, and each state one of them was asked for.
@MainActor
private final class FieldApp: @MainActor Application {
  var isOn = [false, false]
  var asked: [String] = []
  private let root: @MainActor (FieldApp) -> AnyView

  var body: some View {
    root(self)
  }

  init(_ root: @escaping @MainActor (FieldApp) -> some View) {
    self.root = { AnyView(root($0)) }
  }

  func apply(_ event: InputEvent) {}

  /// A switch whose state the program holds.
  func toggle(_ index: Int) -> Toggle {
    Toggle(isOn: isOn[index]).onChange {
      self.asked.append("\(index):\($0)")
      self.isOn[index] = $0
    }
  }

  /// A graph on a screen of `columns` by `rows`, laid out.
  func makeGraph(columns: Int = 40, rows: Int = 6) -> ViewGraph {
    let graph = ViewGraph(
      root: { self.body }, size: TerminalSize(columns: columns, rows: rows))
    graph.layoutIfNeeded()
    return graph
  }

  /// A click at `column` and `row`.
  func click(column: Int, row: Int, _ graph: ViewGraph) {
    let position = TerminalPosition(column: column, row: row)
    press(position, releasedAt: position, graph)
  }

  /// A press at `start`, let go at `end`.
  func press(
    _ start: TerminalPosition, releasedAt end: TerminalPosition, _ graph: ViewGraph
  ) {
    for (kind, position) in [
      (MouseEventKind.press(.left), start), (.release(.left), end),
    ] {
      let event = InputEvent.mouse(MouseEvent(kind: kind, position: position))
      _ = Step.run(self, graph: graph, event: event, isolation: MainActor.shared)
    }
    graph.layoutIfNeeded()
  }
}

/// A control under a label that keeps a caret in its text.
private enum TextControlCase: CaseIterable {
  case editor
  case input

  var role: String {
    self == .editor ? "editor" : "input"
  }

  @MainActor
  var disabled: AnyView {
    switch self {
    case .editor: AnyView(Editor(text: "abc").disabled())
    case .input: AnyView(Input(text: "abc").disabled(reason: "Locked"))
    }
  }

  @MainActor
  func view(in app: FieldApp) -> AnyView {
    let ask = { (text: String) in app.asked.append(text) }
    return switch self {
    case .editor: AnyView(Editor(text: "abc").onChange(ask))
    case .input: AnyView(Input(text: "abc").onChange(ask))
    }
  }
}

/// A control under a label, where a press there says which value or does one thing.
private enum LabelledControlCase: CaseIterable {
  case button
  case calendar
  case code
  case date
  case list
  case secretInput
  case slider

  /// What a press on the label asks the program for.
  var asked: [String] {
    self == .button ? ["save"] : []
  }

  @MainActor
  func view(in app: FieldApp) -> AnyView {
    let ask = { (what: String) in app.asked.append(what) }
    return switch self {
    case .button:
      AnyView(Button("Save") { ask("save") })
    case .calendar:
      AnyView(
        CalendarView(.day("2026-03-14"))
          .week()
          .presets([CalendarPreset("week", label: "This week")])
          .onChange { ask("\($0)") }
          .onSelect(ask))
    case .code:
      AnyView(
        OneTimeCodeField(text: "12", length: 4)
          .onChange(ask)
          .onAction { action, cell in ask("\(action) \(cell)") })
    case .date:
      AnyView(
        DateView(.day("2026-03-14"))
          .onChange { ask("\($0)") }
          .onToggle { ask("toggle \($0)") })
    case .list:
      AnyView(
        List(selection: "1") {
          Item("One").id("1")
          Item("Two").id("2")
        }
        .onSelect(ask))
    case .secretInput:
      AnyView(
        Input(text: "hunter2")
          .secret()
          .revealed()
          .onChange(ask)
          .onAction { ask("\($0)") })
    case .slider:
      AnyView(Slider(value: 4, in: 0...10).onChange { ask("\($0)") })
    }
  }
}

/// A row that takes a turn of the wheel, as a control that the wheel steps does.
private struct Dial: DescribedView {
  let isTurned: Binding<Bool>

  var viewDescription: ViewDescription { ViewDescription(role: "dial") }
  var pointerInterest: PointerInterest { .wheel }
  var body: some View { TextRows("dial") }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    DescribedEvent(name: "turn")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    isTurned.wrappedValue = true
    return .handled
  }
}

/// A field under `above` rows of a scroll view, whose value the program finds wrong on `e`.
@MainActor
private final class FailingApp: @MainActor Application {
  private let above: Int
  /// Whether the program scrolls the port to its own place as it finds the value wrong.
  private let scrollsAway: Bool
  /// Whether a row under the port takes the wheel and finds the value wrong at a turn.
  private let hasDial: Bool
  private var isFailing = false
  private var offset = TerminalPosition(column: 0, row: 0)

  var body: some View {
    let field = Field("Port") { Toggle(isOn: false) }
    let page = ScrollView(
      offset: Binding(get: { self.offset }, set: { self.offset = $0 })
    ) {
      VStack {
        ForEach(0..<above, id: \.self) { TextRows("above \($0)") }
        (isFailing ? field.error("Taken") : field).fieldStyle(.row)
        ForEach(0..<20, id: \.self) { TextRows("below \($0)") }
      }
    }
    return VStack(spacing: 0) {
      page
      if hasDial {
        Dial(isTurned: Binding(get: { self.isFailing }, set: { self.isFailing = $0 }))
      }
    }
  }

  init(above: Int, scrollsAway: Bool = false, hasDial: Bool = false) {
    self.above = above
    self.scrollsAway = scrollsAway
    self.hasDial = hasDial
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, key.code == .character("e") {
      isFailing = true
      if scrollsAway {
        offset = TerminalPosition(column: 0, row: 10)
      }
    }
  }

  func makeGraph(rows: Int) -> ViewGraph {
    let graph = ViewGraph(
      root: { self.body }, size: TerminalSize(columns: 40, rows: rows))
    graph.layoutIfNeeded()
    send(tab, graph)
    return graph
  }

  func send(_ event: InputEvent, _ graph: ViewGraph) {
    _ = Step.run(self, graph: graph, event: event, isolation: MainActor.shared)
    graph.layoutIfNeeded()
  }

  /// The row of the screen the field's first row is on.
  func fieldRow(_ graph: ViewGraph) -> Int? {
    graph.diagnostics.nodes.first { $0.viewDescription?.role == "field" }?.frame.origin
      .row
  }
}

/// What `root` shows on a screen of `columns` by `rows`.
@MainActor
private func shown<Root: View>(
  columns: Int = 40, rows: Int, of root: @escaping @MainActor () -> Root
) async throws -> ScreenGrid {
  try await listScreen(of: { ListViewApp(root) }, columns: columns, rows: rows)
}

/// The lines `root` shows, without the blanks at their ends.
@MainActor
private func lines<Root: View>(
  columns: Int = 40, rows: Int, of root: @escaping @MainActor () -> Root
) async throws -> [String] {
  try await shown(columns: columns, rows: rows, of: root).textRows.map {
    var line = $0
    while line.hasSuffix(" ") {
      line.removeLast()
    }
    return line
  }
}

/// The accessible names of the switches in `graph`, `-` for one with none.
@MainActor
private func switchNames(in graph: ViewGraph) -> [String] {
  names(of: "switch", in: graph)
}

/// The accessibility label of each described view with `role`, `-` where it has none.
@MainActor
private func names(of role: String, in graph: ViewGraph) -> [String] {
  var names: [String] = []
  func visit(_ node: DescribedNode) {
    if node.viewDescription?.role == role {
      names.append(node.nodeProps["accessibilityLabel"].map { "\($0)" } ?? "-")
    }
    node.children.forEach(visit)
    node.slots.values.joined().forEach(visit)
  }
  graph.describedNodes().forEach(visit)
  return names
}

/// The difference between what `root` draws after `keys` and `wireframe`, or `nil` when they
/// are the same cell for cell.
@MainActor
private func difference<Root: View>(
  from wireframe: Wireframe, columns: Int, profile: TerminalProfile = listProbe,
  keys: [InputEvent] = [], of root: @escaping @MainActor () -> Root
) async throws -> String? {
  let screen = try await listScreen(
    of: { ListViewApp(root) }, columns: columns, rows: wireframe.rowCount,
    profile: profile,
    keys: keys)
  return wireframe.difference(from: screen, column: 0, row: 0, isWholeScreen: true).map {
    "\($0)"
  }
}

/// As ``difference(from:columns:profile:keys:of:)``, with nothing focused.
@MainActor
private func unfocused<Root: View>(
  from wireframe: Wireframe, columns: Int, profile: TerminalProfile = listProbe,
  of root: @escaping @MainActor () -> Root
) async throws -> String? {
  try await difference(from: wireframe, columns: columns, profile: profile) {
    root().inert()
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Field kind` {

  // MARK: The page's wireframes

  @Test(
    arguments: try [
      (Wireframe.fence("docs/design/kinds/field.md", "default-80"), 80),
      (Wireframe.fence("docs/design/kinds/field.md", "default-40"), 40),
    ])
  func `stacked fields are the page's wireframe`(wireframe: Wireframe, columns: Int)
    async throws
  {
    let difference = try await unfocused(from: wireframe, columns: columns) {
      defaultSample()
    }
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(
    arguments: try [
      (Wireframe.fence("docs/design/kinds/field.md", "row-80"), 80),
      (Wireframe.fence("docs/design/kinds/field.md", "row-40"), 40),
    ])
  func `rows are parted by hairlines`(wireframe: Wireframe, columns: Int) async throws {
    let difference = try await unfocused(from: wireframe, columns: columns) {
      rowSample()
    }
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(
    arguments: try [
      (Wireframe.fence("docs/design/kinds/field.md", "grid-80"), 80),
      (Wireframe.fence("docs/design/kinds/field.md", "grid-40"), 40),
    ])
  func `labels of a grid line its controls up`(wireframe: Wireframe, columns: Int)
    async throws
  {
    let difference = try await unfocused(from: wireframe, columns: columns) {
      gridSample()
    }
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(
    arguments: try [
      (Wireframe.fence("docs/design/kinds/field.md", "preview-80"), 80),
      (Wireframe.fence("docs/design/kinds/field.md", "preview-40"), 40),
    ])
  func `the preview is the page's wireframe`(wireframe: Wireframe, columns: Int)
    async throws
  {
    let difference = try await unfocused(from: wireframe, columns: columns) {
      previewSample()
    }
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(
    arguments: try [
      (Wireframe.fence("docs/design/kinds/field.md", "validate-80"), 80),
      (Wireframe.fence("docs/design/kinds/field.md", "validate-40"), 40),
    ])
  func `a failing value shows its error`(wireframe: Wireframe, columns: Int) async throws
  {
    let difference = try await unfocused(from: wireframe, columns: columns) {
      Field("Port") { Well("70000") }.error("Enter a valid port number")
    }
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(
    arguments: try [
      (Wireframe.fence("docs/design/kinds/field.md", "looks-80"), 80),
      (Wireframe.fence("docs/design/kinds/field.md", "looks-40"), 40),
      (Wireframe.fence("docs/design/kinds/field.md", "looks-16"), 16),
    ])
  func `the label follows its field's state`(wireframe: Wireframe, columns: Int)
    async throws
  {
    // Focus starts on the first control: one Tab reaches the second, three the fourth.
    var screen = try await listScreen(
      of: { ListViewApp { looksSample() } }, columns: columns, rows: wireframe.rowCount,
      keys: [tab])
    let other = try await listScreen(
      of: { ListViewApp { looksSample() } }, columns: columns, rows: wireframe.rowCount,
      keys: [tab, tab, tab])
    let block = columns < 40 ? 13..<18 : 12..<15
    screen.rows.replaceSubrange(block, with: other.rows[block])
    let difference = wireframe.difference(
      from: screen, column: 0, row: 0, isWholeScreen: true)
    #expect(difference == nil, "\(String(describing: difference))")
  }

  @Test(
    arguments: try [
      (Wireframe.fence("docs/design/kinds/field.md", "wrap-80"), 80),
      (Wireframe.fence("docs/design/kinds/field.md", "wrap-40"), 40),
      (Wireframe.fence("docs/design/kinds/field.md", "wrap-16"), 16),
    ])
  func `labels and notes wrap, and are never cut`(wireframe: Wireframe, columns: Int)
    async throws
  {
    let difference = try await unfocused(from: wireframe, columns: columns) {
      wrapSample()
    }
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(
    arguments: try [
      (Wireframe.fence("docs/design/kinds/field.md", "wrap-beside-80"), 80),
      (Wireframe.fence("docs/design/kinds/field.md", "wrap-beside-40"), 40),
    ])
  func `a long label wraps beside its control`(wireframe: Wireframe, columns: Int)
    async throws
  {
    let difference = try await unfocused(from: wireframe, columns: columns) {
      wrapBesideSample()
    }
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test(
    arguments: try [
      (
        Wireframe.fence("docs/design/kinds/field.md", "form-80"), 80,
        ["Page the on-call only for a failed deploy."]
      ),
      (
        Wireframe.fence("docs/design/kinds/field.md", "form-40"), 40,
        ["Page the on-call only", "for a failed deploy."]
      ),
      (
        Wireframe.fence("docs/design/kinds/field.md", "form-34"), 34,
        ["Page the on-call", "only for a failed", "deploy."]
      ),
      (
        Wireframe.fence("docs/design/kinds/field.md", "form-24"), 24,
        ["Page the on-call only", "for a failed deploy."]
      ),
    ])
  func `a settings form is the page's wireframe`(
    wireframe: Wireframe, columns: Int, notes: [String]
  ) async throws {
    // Focus starts on the first control; the page draws the second focused.
    let difference = try await difference(from: wireframe, columns: columns, keys: [tab])
    {
      formSample(notes: notes)
    }
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test func `without colour no column moves`() async throws {
    let difference = try await difference(
      from: Wireframe.fence("docs/design/kinds/field.md", "form-no-colour-40"),
      columns: 40, profile: listNoColour, keys: [tab]
    ) {
      formSample(notes: ["Page the on-call only", "for a failed deploy."], edged: true)
    }
    #expect(difference == nil, "\(difference ?? "")")
  }

  @Test func `ASCII spells the marks of a note and the hairline`() async throws {
    let stacked = try await unfocused(
      from: Wireframe.fence("docs/design/kinds/field.md", "default-ascii-40"),
      columns: 40, profile: listProbeASCII
    ) { defaultSample(ascii: true) }
    let rows = try await unfocused(
      from: Wireframe.fence("docs/design/kinds/field.md", "row-ascii-40"),
      columns: 40, profile: listProbeASCII
    ) { rowSample(ascii: true) }
    #expect(stacked == nil, "\(stacked ?? "")")
    #expect(rows == nil, "\(rows ?? "")")
  }

  @Test(
    arguments: try [
      (
        Wireframe.fence("docs/design/kinds/field.md", "validate-step-1-80"),
        Wireframe.fence("docs/design/kinds/field.md", "validate-step-2-80"),
        80
      ),
      (
        Wireframe.fence("docs/design/kinds/field.md", "validate-step-1-40"),
        Wireframe.fence("docs/design/kinds/field.md", "validate-step-2-40"),
        40
      ),
    ])
  func `a field gives back the row of a dropped error`(
    fixedPage: Wireframe, flaggedPage: Wireframe, columns: Int
  ) async throws {
    let fixed = try await unfocused(from: fixedPage, columns: columns) {
      Field("Port") { Well("8080") }
    }
    let flagged = try await unfocused(from: flaggedPage, columns: columns) {
      Field("Port") { Well("") }.error()
    }
    #expect(fixed == nil, "\(fixed ?? "")")
    #expect(flagged == nil, "\(flagged ?? "")")
  }

  @Test
  func `a message of nil is no message`() async throws {
    func note(error: String?, warning: String?, hint: String?) async throws -> String {
      let screen = try await listScreen(
        of: {
          ListViewApp {
            Field("Port") { Well("8080") }
              .error("Old").error(error)
              .warning("Old").warning(warning)
              .hint("Old").hint(hint)
          }
        }, columns: 30, rows: 4, keys: []
      )
      return screen.text(ofRow: 2)
    }
    let taken = try await note(error: "Taken", warning: "Low", hint: "A number")
    let low = try await note(error: nil, warning: "Low", hint: "A number")
    let fine = try await note(error: nil, warning: nil, hint: "A number")
    let bare = try await note(error: nil, warning: nil, hint: nil)
    #expect(taken.contains("Taken"))
    #expect(low.contains("Low"))
    #expect(fine.hasPrefix("A number"))
    #expect(bare.allSatisfy { $0 == " " })
  }

  // MARK: The anatomy

  @Test
  func `a label stands beside the control, and the note under its words`() async throws {
    let difference = try await unfocused(
      from: Wireframe.fence("docs/design/kinds/field.md", "anatomy"), columns: 44
    ) {
      Field("Port") { Well("70000") }
        .labelWidth(.characters(12))
        .required()
        .error("Enter a port between 1 and 65535")
        .fieldStyle(.grid)
    }
    #expect(difference == nil, "\(difference ?? "")")
  }

  // MARK: Presses

  @Test
  func `a press on the label asks the first control alone`() {
    let app = FieldApp { app in
      Field("Sync") {
        app.toggle(0)
        app.toggle(1)
      }
      .hint("Every hour")
    }
    let graph = app.makeGraph()

    app.click(column: 0, row: 0, graph)
    #expect(app.asked == ["0:true"])
  }

  @Test(arguments: [false, true])
  func `a press on the label let go on the note asks nothing`(isButton: Bool) {
    let app = FieldApp { app in
      Field("Sync") {
        if isButton {
          AnyView(Button("Save") { app.asked.append("save") })
        } else {
          AnyView(app.toggle(0))
        }
      }
      .hint("Every hour")
    }
    let graph = app.makeGraph()

    app.press(
      TerminalPosition(column: 0, row: 0),
      releasedAt: TerminalPosition(column: 0, row: 2),
      graph)

    #expect(app.asked.isEmpty)
  }

  @Test
  func `a press on a grid label let go on its blank cells asks nothing`() {
    let app = FieldApp { app in
      Field("Sync") { app.toggle(0) }.fieldStyle(.grid)
    }
    let graph = app.makeGraph()

    // The label is right-aligned in its column, so column 0 is blank and inside its frame.
    app.press(
      TerminalPosition(column: 10, row: 0),
      releasedAt: TerminalPosition(column: 0, row: 0),
      graph)

    #expect(app.asked.isEmpty)
  }

  @Test(arguments: ["hint", "error", "warning"])
  func `a press on a note asks nothing and moves no focus`(note: String) {
    func alerts(_ app: FieldApp) -> AnyView {
      switch note {
      case "error": AnyView(Field("Alerts") { app.toggle(1) }.error("Not sent"))
      case "warning": AnyView(Field("Alerts") { app.toggle(1) }.warning("Near"))
      default: AnyView(Field("Alerts") { app.toggle(1) }.hint("Every hour"))
      }
    }
    let app = FieldApp { app in
      VStack {
        Field("Sync") { app.toggle(0) }
        alerts(app)
      }
    }
    let graph = app.makeGraph(rows: 6)
    let before = graph.focusedIdentity

    app.click(column: 0, row: 4, graph)

    #expect(app.asked.isEmpty)
    #expect(graph.focusedIdentity == before)
  }

  @Test(arguments: [false, true])
  func `a press on the label stays with a first control that states its own input`(
    isOff: Bool
  ) {
    let app = FieldApp { app in
      Field("Sync") {
        Entry(isOff: isOff)
        app.toggle(0)
      }
    }
    let graph = app.makeGraph()

    app.click(column: 0, row: 0, graph)

    #expect(app.asked.isEmpty)
  }

  @Test
  func `a field that is not enabled writes its words disabled and takes no press`()
    async throws
  {
    let app = FieldApp { app in
      Field("Sync") { app.toggle(0) }.hint("Every hour").disabledAround()
    }
    let graph = app.makeGraph()

    app.click(column: 0, row: 0, graph)
    #expect(app.asked.isEmpty)

    let enabled = try await shown(rows: 3) {
      Field("Sync") { Toggle(isOn: false) }.required().hint("Every hour").inert()
    }
    let disabled = try await shown(rows: 3) {
      Field("Sync") { Toggle(isOn: false) }.required().hint("Every hour")
        .disabledAround()
    }
    #expect(disabled.textRows.first == enabled.textRows.first)
    #expect(disabled.rows[0] != enabled.rows[0])
    #expect(disabled.rows[2] != enabled.rows[2])
    // The required mark is disabled like the label, not the colour of an error.
    #expect(disabled.rows[0][5].cell.foreground == disabled.rows[0][0].cell.foreground)

    // What the controls say of themselves does not disable the field's words.
    let off = try await shown(rows: 3) {
      Field("Sync") { Toggle(isOn: false).disabled() }.required().hint("Every hour")
    }
    #expect(off.rows[0] == enabled.rows[0])
    #expect(off.rows[2] == enabled.rows[2])
  }

  // MARK: Controls

  @Test
  func `one control takes the field's name, and several keep their own`() {
    let graph = ViewGraph(
      root: {
        VStack {
          Field("One") { Toggle(isOn: false) }
          Field("Two") {
            Toggle(isOn: false)
            Toggle(isOn: false)
          }
          Field("Three") { Toggle(isOn: false).accessibilityLabel("own") }
          Field("Four") { Toggle(isOn: .constant(true)) }
        }
      }, size: TerminalSize(columns: 40, rows: 8))
    graph.layoutIfNeeded()

    #expect(
      switchNames(in: graph) == [
        #"string("One")"#, "-", "-", #"string("own")"#, #"string("Four")"#,
      ])
  }

  @Test(arguments: TextControlCase.allCases)
  private func `a disabled text control stays its field's control`(
    control: TextControlCase
  ) {
    let app = FieldApp { app in
      Field("Name") {
        control.disabled
        app.toggle(0)
      }
    }
    let graph = app.makeGraph(rows: 8)
    let before = graph.focusedIdentity

    app.click(column: 0, row: 0, graph)

    #expect(app.asked.isEmpty)
    #expect(graph.focusedIdentity == before)
    #expect(switchNames(in: graph) == ["-"])
  }

  @Test(arguments: TextControlCase.allCases)
  private func `a disabled text control alone takes the field's name`(
    control: TextControlCase
  ) {
    let graph = ViewGraph(
      root: { Field("Name") { control.disabled } },
      size: TerminalSize(columns: 40, rows: 8))
    graph.layoutIfNeeded()

    #expect(names(of: control.role, in: graph) == [#"string("Name")"#])
  }

  @Test func `the only control takes the field's name through views of the program`() {
    let graph = ViewGraph(
      root: {
        VStack {
          Field("Wrapped") { WrappedToggle(beside: false) }
          Field("Pair") { WrappedToggle(beside: true) }
          Field("Outer") { Field("Inner") { WrappedToggle(beside: false) } }
          Field("Around") { Field { WrappedToggle(beside: false) } }
        }
      }, size: TerminalSize(columns: 40, rows: 12))
    graph.layoutIfNeeded()

    #expect(
      switchNames(in: graph) == [
        #"string("Wrapped")"#, "-", "-", #"string("Inner")"#, #"string("Around")"#,
      ])
  }

  @Test func `a layer opened in a field reads nothing of the field`() async throws {
    let screen = try await shown(rows: 8) {
      Field("Branch") {
        TextRows("open").layer(
          isOpen: true, policy: .exclusive, placement: .screen(.center),
          closeEvent: { _ in DescribedEvent(name: "close") },
          content: {
            EnvironmentReader { environment in
              TextRows(
                "\(environment.isInField) \(environment.isFieldInvalid) "
                  + "\(environment.charset)")
            }
          })
      }
      .error(true)
      .environment(\.charset, .ascii)
    }

    #expect(screen.textRows.contains { $0.contains("false false ascii") })
  }

  @Test
  func `text beside the only control leaves it the field's name`() {
    let graph = ViewGraph(
      root: {
        Field("Size") {
          Toggle(isOn: false)
          TextRows("GB")
        }
      }, size: TerminalSize(columns: 40, rows: 8))
    graph.layoutIfNeeded()

    #expect(switchNames(in: graph) == [#"string("Size")"#])
  }

  // MARK: Widths

  @Test
  func `a row or grid field offered no width measures as it is drawn`() async throws {
    let screen = try await shown(rows: 6) {
      ScrollView(.horizontal) {
        VStack(alignment: .leading, spacing: 0) {
          Field("On") { Toggle(isOn: false) }.hint("first").fieldStyle(.row)
          Field("Go") { Toggle(isOn: false) }.hint("second").fieldStyle(.grid)
          TextRows("after")
        }
      }
    }
    let rows = screen.textRows.map { $0.trimmingCharacters(in: .whitespaces) }

    #expect(rows[1] == "first")
    #expect(rows[3] == "second")
    #expect(rows[4] == "after")
  }

  // MARK: Presses on words

  @Test
  func `the blank cells left of a grid label do nothing`() {
    let app = FieldApp { app in
      Field("On") { app.toggle(0) }.fieldStyle(.grid)
    }
    let graph = app.makeGraph()

    app.click(column: 0, row: 0, graph)
    app.click(column: 9, row: 0, graph)
    #expect(app.asked.isEmpty)

    app.click(column: 10, row: 0, graph)
    #expect(app.asked == ["0:true"])
  }

  @Test(arguments: LabelledControlCase.allCases)
  private func `a press on a label sets no value that its place would choose`(
    control: LabelledControlCase
  ) {
    // Focus starts on the switch, so the press has it to move.
    let app = FieldApp { app in
      VStack {
        app.toggle(0)
        Field("Label") { control.view(in: app) }
      }
    }
    let graph = app.makeGraph(rows: 14)
    let before = graph.focusedIdentity

    app.click(column: 0, row: 1, graph)

    #expect(app.asked == control.asked)
    // A button takes no focus from a press.
    #expect((graph.focusedIdentity != before) == (control != .button))
  }

  @Test(arguments: TextControlCase.allCases)
  private func `a press on a label leaves a text control's caret where it was`(
    control: TextControlCase
  ) {
    let app = FieldApp { app in
      Field("Name") { control.view(in: app) }
    }
    let graph = app.makeGraph()

    app.click(column: 0, row: 0, graph)
    _ = Step.run(app, graph: graph, event: listKey("x"), isolation: MainActor.shared)

    #expect(app.asked == ["abcx"])
  }

  // MARK: A message that appears

  @Test(
    arguments: [
      // The whole field comes in where the port has room for it.
      (3, 4, 3, 2),
      // Else the control is what stays, with the message below the port.
      (0, 1, 0, 0),
    ])
  func `an error that appears under a focused control is brought into sight`(
    above: Int, port: Int, before: Int, after: Int
  ) {
    let app = FailingApp(above: above)
    let graph = app.makeGraph(rows: port)
    #expect(app.fieldRow(graph) == before)

    app.send(listKey(.character("e")), graph)

    #expect(app.fieldRow(graph) == after)
  }

  @Test
  func `a page scrolled away from its control stays put when an error appears`() throws {
    let app = FailingApp(above: 3)
    let graph = app.makeGraph(rows: 4)
    let wheel = MouseEvent(
      kind: .scroll(.down), position: TerminalPosition(column: 0, row: 0))
    for _ in 0..<5 {
      app.send(.mouse(wheel), graph)
    }
    let row = try #require(app.fieldRow(graph))
    #expect(row < 0)

    app.send(listKey(.character("e")), graph)

    #expect(app.fieldRow(graph) == row)
  }

  @Test
  func `an error a turn of the wheel brings leaves the page where it is`() {
    let app = FailingApp(above: 3, hasDial: true)
    let graph = app.makeGraph(rows: 5)
    #expect(app.fieldRow(graph) == 3)

    let turn = MouseEvent(
      kind: .scroll(.down), position: TerminalPosition(column: 0, row: 4))
    app.send(.mouse(turn), graph)

    #expect(app.fieldRow(graph) == 3)
  }

  @Test
  func `a port the program scrolls as an error appears stays where it put it`() {
    let app = FailingApp(above: 3, scrollsAway: true)
    let graph = app.makeGraph(rows: 4)

    app.send(listKey(.character("e")), graph)

    #expect(app.fieldRow(graph) == -7)
  }

  @Test
  func `a column inside a field in a row lays out as a column of its own`() async throws {
    // A column that took itself to be in the row would mark what is cut off under it.
    let shown = try await lines(columns: 12, rows: 2) {
      HStack(alignment: .top) {
        Field("Steps") {
          VStack {
            Text("one")
            Text("two")
          }
          .frame(height: 1)
        }
      }
    }

    #expect(shown == ["Steps", "one"])
  }

  @Test
  func `controls stand a cell apart and wrap whole`() async throws {
    let shown = try await lines(columns: 12, rows: 3) {
      Field("Tags") {
        Well("a", width: 5).edged()
        Well("b", width: 5).edged()
        Well("c", width: 5).edged()
      }
      .inert()
    }

    #expect(shown == ["Tags", "│a  │ │b  │", "│c  │"])
  }

  @Test
  func `a field inside a field shows its own error and not the one around it`()
    async throws
  {
    let alone = try await shown(rows: 3) {
      Field("Outer") { Field("Inner") { Well("1") } }.inert()
    }
    let inError = try await shown(rows: 3) {
      Field("Outer") { Field("Inner") { Well("1") } }.error().inert()
    }

    #expect(inError.rows[2] == alone.rows[2])
  }

  // MARK: Notes

  @Test
  func `a field's error draws in the edge of an editor`() async throws {
    let sound = try await shown(rows: 3) { Field("Note") { Editor(text: "abc") } }
    let failing = try await shown(rows: 3) {
      Field("Note") { Editor(text: "abc") }.error("Too short")
    }
    let input = try await shown(rows: 3) {
      Field("Note") { Input(text: "abc") }.error("Too short")
    }

    #expect(failing.rows[1][0].cell.foreground == input.rows[1][0].cell.foreground)
    #expect(failing.rows[1][0].cell.foreground != sound.rows[1][0].cell.foreground)
  }

  @Test
  func `an error takes the place of a warning, and a message the place of the hint`()
    async throws
  {
    let both = try await lines(rows: 4) {
      Field("Port") { Well("1") }.hint("Help").warning("Near").error("Bad")
    }
    #expect(both.dropFirst(2) == ["✘ Bad", ""])

    let warned = try await lines(rows: 4) {
      Field("Port") { Well("1") }.hint("Help").warning("Near")
    }
    #expect(warned.dropFirst(2) == ["⚠ Near", ""])

    let flagged = try await lines(rows: 4) {
      Field("Port") { Well("1") }.hint("Help").error()
    }
    #expect(flagged[0] == "Port ✘")
    #expect(flagged.dropFirst(2) == ["Help", ""])

    let empty = try await lines(rows: 4) {
      Field("Port") { Well("1") }.hint("Help").error("")
    }
    #expect(empty[0] == "Port ✘")
    #expect(empty.dropFirst(2) == ["", ""])

    let cleared = try await lines(rows: 4) {
      Field("Port") { Well("1") }.hint("Help").error(false).warning(false)
    }
    #expect(cleared[0] == "Port")
    #expect(cleared.dropFirst(2) == ["Help", ""])
  }

  @Test
  func `with no room for it the note goes first`() async throws {
    let shown = try await lines(rows: 3) {
      VStack {
        Field("Port") { Well("1") }.error("Bad").frame(maxHeight: .lines(2))
        Text("below")
      }
    }

    #expect(shown[0] == "Port")
    #expect(shown[2] == "below")
  }

  // MARK: Widths

  @Test
  func `a row offered no width holds back 16 cells for a short label`() async throws {
    let rows = try await lines(rows: 2) {
      ScrollView(.horizontal) {
        Field("On") { TextRows("abcdefghijklmnopqrstuvwx") }.fieldStyle(.row)
      }
    }

    // 16 cells of label and the 2 between it and the control, of which 40 columns show.
    #expect(
      rows.first == "On" + String(repeating: " ", count: 16) + "abcdefghijklmnopqrstuv")
  }

  @Test(arguments: [(33, 0), (34, 16), (36, 18), (60, 24)])
  func `a row offers its control 16 to 24 cells, and stacks under 34`(
    columns: Int, beside: Int
  ) async throws {
    let shown = try await lines(columns: columns, rows: 2) {
      Field("Name") { Well("x").edged() }.inert().fieldStyle(.row)
    }
    if beside == 0 {
      #expect(shown[0] == "Name")
      #expect(shown[1].count == columns)
    } else {
      #expect(shown[0].count == columns)
      #expect(shown[0].drop { $0 != "│" }.count == beside)
      #expect(shown[1].isEmpty)
    }
  }

  @Test(arguments: [(33, false), (34, true)])
  func `a grid stacks where its control would have fewer than 20 cells`(
    columns: Int, isBeside: Bool
  ) async throws {
    let shown = try await lines(columns: columns, rows: 2) {
      Field("Name") { Well("x").edged() }.inert().fieldStyle(.grid)
    }

    #expect(shown[1].isEmpty == isBeside)
    #expect(shown[0].hasSuffix("│") == isBeside)
  }

  @Test
  func `hairlines part only the row fields that touch`() async throws {
    let row = { (name: String) in
      Field(name) { Toggle(isOn: false) }.fieldStyle(.row)
    }
    let rule = String(repeating: "─", count: 40)

    let touching = try await lines(rows: 4) {
      VStack {
        row("a")
        row("b").help("a modifier is no wall")
      }
    }
    #expect(touching[1] == rule)

    let spaced = try await lines(rows: 4) {
      VStack(spacing: .md) {
        row("a")
        row("b")
      }
    }
    #expect(!spaced.contains(rule))

    // Rows a condition and a `ForEach` make stand in the column like any others.
    let listed = try await lines(rows: 9) {
      VStack {
        row("a")
        if Bool(true) {
          row("b")
        }
        ForEach(["c", "d"], id: \.self) { row($0) }
        row("e")
      }
    }
    #expect([1, 3, 5, 7].allSatisfy { listed[$0] == rule })

    let parted = try await lines(rows: 4) {
      VStack {
        row("a")
        Field("c") { Toggle(isOn: false) }
        row("b")
      }
    }
    #expect(!parted.contains(rule))

    // A field inside a ruled field is not parted from anything.
    let nested = try await lines(rows: 6) {
      VStack {
        row("a")
        Field("b") { row("c") }.fieldStyle(.row)
      }
    }
    #expect(nested.filter { $0.contains("─") }.count == 1)

    let hidden = try await lines(rows: 5) {
      VStack {
        row("a")
        Field("c") { Toggle(isOn: false) }.hidden()
        row("b")
      }
    }
    #expect(hidden.filter { $0 == rule }.count == 1)
  }

  // MARK: Scrolling

  @Test
  func `focus reaching a control brings its whole field into sight`() {
    let graph = ViewGraph(
      root: {
        ScrollView {
          VStack {
            Field("First") { Toggle(isOn: false) }.hint("one")
            Field("Second") { Toggle(isOn: false) }.hint("two")
          }
        }
      }, size: TerminalSize(columns: 40, rows: 5))
    graph.layoutIfNeeded()

    _ = graph.dispatch(tab)
    graph.update()
    graph.layoutIfNeeded()

    // The second field's hint, a row under the port, comes in with its control.
    let fields = graph.diagnostics.nodes.filter { $0.viewDescription?.role == "field" }
    #expect(fields.map(\.frame.origin.row) == [-1, 2])
  }
}
