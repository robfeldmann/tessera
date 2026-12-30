import CustomDump
import InlineSnapshotTesting
import SnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraWidgets
import Testing

@testable import TesseraHarness

/// Whether the app's layer is open.
private final class Layered {
  var isOpen = false
}

/// A described view that takes a press, and takes focus and declares `keys` as told.
private struct Control: DescribedView {
  var name: String
  var takesFocus = false
  var keys: [KeyPattern] = []
  var captures = false
  var pointerInterest = PointerInterest.presses
  var hasPart = false

  var viewDescription: ViewDescription {
    ViewDescription(role: "control", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var capturesInput: Bool {
    captures
  }

  var declaredKeys: [KeyDeclaration] {
    keys.map { KeyDeclaration($0, label: "use", event: DescribedEvent(name: "use")) }
  }

  var body: some View {
    TextRows(name)
  }

  func describedParts(in size: TerminalSize, charset: Charset) -> [DescribedPart] {
    hasPart
      ? [
        DescribedPart(
          role: "item", label: name,
          rect: Rect(origin: TerminalPosition(column: 0, row: 0), size: size))
      ]
      : []
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .press = pointer.kind else {
      return nil
    }
    return DescribedEvent(name: "use")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// The owner of a layer holding `content`, which `o` or a press opens and Escape or a press
/// outside closes.
private struct Trigger<Content: View>: DescribedView {
  var layer: Layered
  var takesFocus = true
  var takesPresses = false
  var holdsCaret = false
  var policy = LayerPolicy.exclusive
  var placement = LayerPlacement.screen(.center)
  @ViewBuilder var content: () -> Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "trigger", label: "delete")
  }

  var isFocusable: Bool {
    takesFocus
  }

  var pointerInterest: PointerInterest {
    takesPresses ? .presses : []
  }

  var declaredKeys: [KeyDeclaration] {
    takesFocus
      ? [
        KeyDeclaration(
          KeyPattern(.character("o")), label: "open", event: DescribedEvent(name: "open"))
      ] : []
  }

  var body: some View {
    HStack(spacing: 0) {
      TextRows("delete")
      if holdsCaret {
        CaretMark()
      }
    }.layer(
      isOpen: layer.isOpen,
      policy: policy,
      placement: placement,
      closeEvent: { _ in DescribedEvent(name: "close") },
      content: content)
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .press = pointer.kind else {
      return nil
    }
    return DescribedEvent(name: "open")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    layer.isOpen = event.name == "open"
    return .handled
  }
}

/// The owner of a layer that stays open when it is asked to close it.
private struct Stubborn: DescribedView {
  var viewDescription: ViewDescription {
    ViewDescription(role: "trigger", label: "delete")
  }

  var body: some View {
    TextRows("delete")
      .layer(
        isOpen: true,
        policy: .exclusive,
        placement: .screen(.center),
        closeEvent: { _ in DescribedEvent(name: "close") },
        content: { TextRows("sure?") })
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// A stack whose root, which holds an open layer, is under another screen.
private final class CoveredApp: Application {
  var body: some View {
    NavigationStack(path: .constant([1])) {
      Stubborn()
    } destination: { _ in
      TextRows("top")
    }
  }

  func apply(_ event: InputEvent) {}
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

/// Two texts that layout puts on one frame, with no contract to excuse it.
private struct Stacked: View {
  @ViewBuilder var body: some View {
    TextRows("first")
    TextRows("second")
  }
}

/// A trigger, inert or not, above rows of the page that each take a press and no key.
private final class LayerApp<Content: View>: Application {
  private let layer = Layered()
  private let takesFocus: Bool
  private let takesPresses: Bool
  private let holdsCaret: Bool
  private let isInert: Bool
  private let rowInterest: PointerInterest
  private let policy: LayerPolicy
  private let placement: LayerPlacement
  private let content: () -> Content

  var body: some View {
    VStack(spacing: 0) {
      Trigger(
        layer: layer, takesFocus: takesFocus, takesPresses: takesPresses,
        holdsCaret: holdsCaret, policy: policy, placement: placement, content: content
      )
      .inert(isInert)
      Control(name: "page row one.....", pointerInterest: rowInterest)
      Control(name: "page row two.....", pointerInterest: rowInterest)
      Control(name: "page row three...", pointerInterest: rowInterest)
      Control(name: "page row four....", pointerInterest: rowInterest)
    }
  }

  init(
    open: Bool, takesFocus: Bool, takesPresses: Bool, holdsCaret: Bool, isInert: Bool,
    rowInterest: PointerInterest = .presses, policy: LayerPolicy = .exclusive,
    placement: LayerPlacement = .screen(.center),
    @ViewBuilder content: @escaping () -> Content
  ) {
    layer.isOpen = open
    self.takesFocus = takesFocus
    self.takesPresses = takesPresses
    self.holdsCaret = holdsCaret
    self.isInert = isInert
    self.rowInterest = rowInterest
    self.policy = policy
    self.placement = placement
    self.content = content
  }

  func apply(_ event: InputEvent) {}
}

/// Open layers of `policies`, each above the ones before it: a shared one is inert and at the
/// bottom of the screen, and any other at the top.
private final class StackedLayers: Application {
  private let isOpen = Layered()
  private let policies: [LayerPolicy]

  var body: some View {
    VStack(spacing: 0) {
      ForEach(policies.indices, id: \.self) { [isOpen, policies] index in
        let isShared = policies[index] == .shared
        Trigger(
          layer: isOpen, takesFocus: false, policy: policies[index],
          placement: .screen(isShared ? .bottom : .top)
        ) {
          TextRows("layer")
        }
        .inert(isShared)
      }
    }
  }

  init(policies: [LayerPolicy]) {
    isOpen.isOpen = true
    self.policies = policies
  }

  func apply(_ event: InputEvent) {}
}

private let size = TerminalSize(columns: 17, rows: 5)
private let openKey = InputEvent.key(Key(code: .character("o")))

/// Two scrolling screens of two controls each, the second below the fold, with the first
/// screen under the second.
private final class CoveredScrollApp: Application {
  var body: some View {
    NavigationStack(path: .constant([1])) {
      self.screen("under")
    } destination: { _ in
      self.screen("top")
    }
  }

  func apply(_ event: InputEvent) {}

  private func screen(_ prefix: String) -> some View {
    ScrollView {
      VStack(alignment: .leading, spacing: 0) {
        Control(name: "\(prefix)0", takesFocus: true, keys: [])
        TextRows("\n\n\n\n\n")
        Control(name: "\(prefix)1", takesFocus: true, keys: [])
      }
    }
  }
}

/// Runs `read` on a host of the app at 17 columns by 5 rows.
@MainActor
private func hosting<Content: View>(
  open: Bool = false, takesFocus: Bool = true, takesPresses: Bool = false,
  holdsCaret: Bool = false, isInert: Bool = false,
  rowInterest: PointerInterest = .presses, policy: LayerPolicy = .exclusive,
  placement: LayerPlacement = .screen(.center),
  @ViewBuilder content: @escaping @MainActor () -> Content,
  _ read: @escaping @MainActor (any ScenarioHost) async throws -> Void
) async throws {
  var registry = ApplicationRegistry()
  registry.register("app", viewports: [.desktop]) {
    LayerApp(
      open: open, takesFocus: takesFocus, takesPresses: takesPresses,
      holdsCaret: holdsCaret, isInert: isInert, rowInterest: rowInterest,
      policy: policy, placement: placement, content: content)
  }
  try await registry.withHeadlessHost("app", at: .custom(size)) { host in
    try await read(host)
  }
}

/// Two buttons of a dialog, the first of which takes focus.
@MainActor @ViewBuilder
private func buttons() -> some View {
  VStack(spacing: 0) {
    Control(name: "keep", takesFocus: true, keys: [KeyPattern(.character("k"))])
    Control(name: "drop", takesFocus: true, keys: [KeyPattern(.character("x"))])
  }
}

/// The rule and view of each violation of every rule.
@MainActor
private func violations(_ host: any ScenarioHost) -> [String] {
  host.violations(of: CheckRule.allCases).map { violation in
    let label = host.projection.node(at: violation.node)?.label ?? violation.node
    return "\(violation.severity) \(violation.rule) \(label)"
  }
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct LayerToolsTests {
  @Test
  func `the projection numbers a layer's nodes and says who holds its keys`() async throws
  {
    try await hosting(content: buttons) { host in
      expectNoDifference(host.projection.layers, [])
      try await host.send(openKey)

      let projection = host.projection
      let layer = try #require(projection.layers.first)
      let trigger = try #require(projection.nodes.first { $0.role == "trigger" })
      let inLayer = projection.nodes.filter { $0.layer == 1 }
      expectNoDifference(projection.layers.count, 1)
      expectNoDifference(
        inLayer.compactMap(\.label).filter { $0 == "keep" || $0 == "drop" },
        ["keep", "keep", "drop", "drop"])
      expectNoDifference(inLayer.first?.path, layer.root)
      expectNoDifference(
        projection.nodes.drop { $0.layer == nil }.count, inLayer.count,
        "the layer's nodes come after the page's")
      expectNoDifference(layer.policy, "exclusive")
      expectNoDifference(layer.owner, trigger.path)
      expectNoDifference(layer.returnTo, trigger.path)
      expectNoDifference(projection.node(at: layer.keyHolder ?? "")?.label, "keep")
      expectNoDifference(
        layer.frame, Projection.Box(column: 6, row: 1, columns: 4, rows: 2))
      #expect(
        ScenarioPlayer.treeLines(projection).last
          == "layer 1 exclusive owner=\(trigger.path) root=\(layer.root) frame=6,1,4x2 "
          + "keys=\(layer.keyHolder ?? "") returns=\(trigger.path)")
    }
  }

  @Test
  func `an open layer over the page breaks no rule`() async throws {
    try await hosting(content: buttons) { host in
      let closed = violations(host)
      try await host.send(openKey)

      #expect(closed.contains("warning presses-have-keys page row one....."))
      // The page's rows need no key while a press on them only closes the layer.
      expectNoDifference(violations(host), [])
    }
  }

  @Test
  func `an owner that holds its layer's keys without focus breaks no rule`() async throws
  {
    try await hosting(open: true, takesFocus: false) {
      TextRows("items")
    } _: { host in
      let projection = host.projection

      expectNoDifference(
        projection.layers.first?.keyHolder, projection.layers.first?.owner)
      expectNoDifference(violations(host), [])
    }
  }

  @Test
  func `a press on the owner of an open layer needs no key`() async throws {
    try await hosting(takesFocus: false, takesPresses: true, content: buttons) { host in
      let closed = violations(host)
      try await host.send(
        .mouse(
          MouseEvent(kind: .press(.left), position: TerminalPosition(column: 0, row: 0))))

      #expect(closed.contains("warning presses-have-keys delete"))
      expectNoDifference(host.projection.layers.count, 1)
      expectNoDifference(violations(host), [])
    }
  }

  @Test
  func `a press in a layer with no key is still reported`() async throws {
    try await hosting(open: true) {
      VStack(spacing: 0) {
        Control(name: "keep", takesFocus: true, keys: [KeyPattern(.character("k"))])
        Control(name: "bare")
      }
    } _: { host in
      expectNoDifference(violations(host), ["warning presses-have-keys bare"])
    }
  }

  @Test
  func `views that overlap inside a layer still fail siblings-disjoint`() async throws {
    try await hosting(open: true) {
      Stacked()
    } _: { host in
      let found = host.violations(of: [.siblingsDisjoint])
      let projection = host.projection

      expectNoDifference(found.count, 1)
      expectNoDifference(found.first.flatMap { projection.node(at: $0.node) }?.layer, 1)
    }
  }

  @Test
  func `a layer a capturing view leaves no Escape in fails layer-has-way-out`()
    async throws
  {
    try await hosting(open: true) {
      Control(name: "editor", takesFocus: true, captures: true)
    } _: { host in
      expectNoDifference(
        violations(host).filter { $0.contains("way-out") },
        ["error layer-has-way-out delete"])
    }
  }

  @Test
  func `a capturing view that declares Escape is a way out`() async throws {
    try await hosting(open: true) {
      Control(
        name: "editor", takesFocus: true, keys: [KeyPattern(.escape)], captures: true)
    } _: { host in
      expectNoDifference(host.violations(of: [.layerHasWayOut]), [])
    }
  }

  @Test
  func `controls on a covered screen are no stops of Tab, in sight or not`() async throws
  {
    var registry = ApplicationRegistry()
    registry.register("app", viewports: [.desktop]) { CoveredScrollApp() }
    try await registry.withHeadlessHost("app", at: .custom(size)) { host in
      let projection = host.projection

      expectNoDifference(
        projection.focus.order.map { projection.node(at: $0)?.label }, ["top0", "top1"])
      expectNoDifference(host.violations(of: [.tabCycleTerminates]), [])
    }
  }

  @Test
  func `a layer on a covered screen is listed as covered and needs no way out`()
    async throws
  {
    var registry = ApplicationRegistry()
    registry.register("app", viewports: [.desktop]) { CoveredApp() }
    try await registry.withHeadlessHost("app", at: .custom(size)) { host in
      let projection = host.projection
      let layer = try #require(projection.layers.first)

      expectNoDifference(layer.covered, true)
      expectNoDifference(layer.keyHolder, nil)
      expectNoDifference(host.violations(of: [.layerHasWayOut]), [])
      #expect(
        ScenarioPlayer.treeLines(projection).last
          == "layer 1 exclusive covered owner=\(layer.owner) root=\(layer.root) "
          + "frame=not drawn")
    }
  }

  @Test
  func `hit says which layer a cell is in`() async throws {
    try await hosting(open: true, content: buttons) { host in
      let reading = HitReading.read(at: TerminalPosition(column: 6, row: 1), in: host)

      expectNoDifference(reading.layer, 1)
      expectNoDifference(reading.reaches?.label, "keep")
      expectNoDifference(reading.closes, nil)
      expectNoDifference(reading.covers, [])
    }
  }

  @Test
  func `hit on the covered page says the press closes the layer and reaches nothing`()
    async throws
  {
    try await hosting(open: true, content: buttons) { host in
      let reading = HitReading.read(at: TerminalPosition(column: 0, row: 3), in: host)

      expectNoDifference(reading.layer, nil)
      expectNoDifference(reading.closes?.role, "trigger")
      expectNoDifference(reading.reaches, nil)
      expectNoDifference(reading.offered, [])
      expectNoDifference(reading.covers.first?.label, "page row three...")
    }
  }

  @Test
  func `hit on the owner's cells reaches an owner that takes no press as a close`()
    async throws
  {
    try await hosting(open: true, content: buttons) { host in
      let reading = HitReading.read(at: TerminalPosition(column: 0, row: 0), in: host)

      expectNoDifference(reading.closes?.role, "trigger")
      expectNoDifference(reading.reaches, nil)
    }
  }

  @Test
  func `hit on the owner's cells reaches an owner that takes the press`() async throws {
    try await hosting(open: true, takesPresses: true, content: buttons) { host in
      let reading = HitReading.read(at: TerminalPosition(column: 0, row: 0), in: host)

      expectNoDifference(reading.reaches?.role, "trigger")
      expectNoDifference(reading.closes, nil)
    }
  }

  // MARK: Nested layers and views that ask for presses outside them

  @Test
  func `under nested layers the rules and hit read the topmost`() async throws {
    let inner = Layered()
    inner.isOpen = true
    try await hosting(open: true) {
      VStack(alignment: .leading, spacing: 0) {
        ScrollView(offset: .constant(TerminalPosition(column: 0, row: 0))) {
          VStack(alignment: .leading, spacing: 0) {
            Control(name: "shown row", takesFocus: true)
            Control(name: "clipped row", takesFocus: true)
          }
        }
        .frame(width: 12, height: 1)
        Trigger(layer: inner, takesFocus: false, takesPresses: true) {
          Control(name: "ok", takesFocus: true, hasPart: true)
        }
      }
    } _: { host in
      @MainActor
      func covers(_ column: Int, _ row: Int) -> [String] {
        HitReading.read(at: TerminalPosition(column: column, row: row), in: host)
          .covers.compactMap(\.label)
      }

      // The inner trigger takes a press and has no key: its own layer has the keys.
      expectNoDifference(violations(host), [])
      expectNoDifference(host.projection.parts.map(\.layer), [2])
      expectNoDifference(covers(3, 1), ["shown row", "page row one....."])
      // The clipped row's frame holds this cell, below the row its scroll view shows.
      expectNoDifference(covers(10, 2), ["page row two....."])
    }
  }

  @Test
  func `an owner that takes focus and is not drawn focused fails exactly-one-focus`()
    async throws
  {
    try await hosting(open: true) {
      TextRows("items")
    } _: { host in
      var projection = host.projection
      expectNoDifference(Checker.run([.exactlyOneFocus], on: projection), [])

      for index in projection.nodes.indices {
        projection.nodes[index].focused = false
      }

      expectNoDifference(
        Checker.run([.exactlyOneFocus], on: projection).map(\.node),
        [projection.layers[0].owner])
    }
  }

  @Test
  func `hit offers a press to the views outside it that the layer leaves in reach`()
    async throws
  {
    let asking: PointerInterest = [.presses, .outsidePresses]
    var offered: [String] = []
    for isInert in [false, true] {
      try await hosting(open: true, isInert: isInert, rowInterest: asking) {
        VStack(spacing: 0) {
          Control(name: "keep", takesFocus: true, pointerInterest: asking)
          Control(name: "drop", takesFocus: true)
        }
      } _: { host in
        for (place, column, row) in [("drop", 6, 2), ("page", 0, 4)] {
          let reading = HitReading.read(
            at: TerminalPosition(column: column, row: row), in: host)
          let labels = reading.offered.compactMap(\.label)
          let names = labels.isEmpty ? "nothing" : labels.joined(separator: ", ")
          offered.append("\(isInert ? "inert" : "exclusive") \(place): \(names)")
        }
      }
    }

    assertInlineSnapshot(of: offered.joined(separator: "\n"), as: .lines) {
      """
      exclusive drop: keep, drop
      exclusive page: nothing
      inert drop: nothing
      inert page: page row three..., page row two....., page row one....., page row four....
      """
    }
  }

  // MARK: Inert layers

  @Test
  func `an inert layer is listed as inert and its views take no input`() async throws {
    try await hosting(open: true, isInert: true, content: buttons) { host in
      let projection = host.projection
      let layer = try #require(projection.layers.first)

      expectNoDifference(layer.inert, true)
      expectNoDifference(layer.keyHolder, nil)
      expectNoDifference(
        projection.nodes.filter { $0.layer == 1 && $0.inert != true }.map(\.path), [])
      #expect(
        ScenarioPlayer.treeLines(projection).last
          == "layer 1 exclusive inert owner=\(layer.owner) root=\(layer.root) "
          + "frame=6,1,4x2")
    }
  }

  @Test
  func `check judges the page under an inert layer, which needs no way out`() async throws
  {
    try await hosting(open: true, isInert: true, content: buttons) { host in
      // The layer lies over the middles of the first two rows and not over their ends.
      expectNoDifference(
        violations(host),
        [
          "warning presses-have-keys page row one.....",
          "warning presses-have-keys page row two.....",
          "warning presses-have-keys page row three...",
          "warning presses-have-keys page row four....",
        ])
    }
  }

  @Test
  func `hit on an inert layer reaches nothing, and beside it reaches the page`()
    async throws
  {
    try await hosting(open: true, isInert: true, content: buttons) { host in
      let onLayer = HitReading.read(at: TerminalPosition(column: 6, row: 1), in: host)
      let beside = HitReading.read(at: TerminalPosition(column: 0, row: 1), in: host)
      let owner = HitReading.read(at: TerminalPosition(column: 0, row: 0), in: host)

      expectNoDifference(onLayer.layer, 1)
      expectNoDifference(onLayer.blockedBy?.role, "trigger")
      expectNoDifference(onLayer.reaches, nil)
      expectNoDifference(onLayer.closes, nil)
      expectNoDifference(onLayer.offered, [])
      expectNoDifference(onLayer.covers.first?.label, "page row one.....")
      expectNoDifference(beside.reaches?.label, "page row one.....")
      expectNoDifference(beside.blockedBy, nil)
      expectNoDifference(beside.closes, nil)
      expectNoDifference(owner.closes, nil)
    }
  }

  @Test
  func `a click on a view of an inert layer fails naming the layer`() async throws {
    var registry = ApplicationRegistry()
    registry.register("app", viewports: [.desktop]) {
      LayerApp(
        open: true, takesFocus: true, takesPresses: false, holdsCaret: false,
        isInert: true, content: buttons)
    }
    let scenario = try ScenarioParser.parse(
      "app app\nsize 17x5\nclick role=control label=keep\n", file: "t.scn",
      knownApps: ["app"])
    let report = await ScenarioPlayer.run(scenario, name: "t.scn", registry: registry)
    let message = report.failures.first?.message ?? ""

    #expect(message.contains("lands on the inert layer of"), "\(message)")
  }

  // MARK: Carets and kept events

  @Test
  func `a dump shows the owner's caret only while the owner has the layer's keys`()
    async throws
  {
    try await hosting(open: true, takesFocus: false, holdsCaret: true) {
      TextRows("items")
    } _: { host in
      expectNoDifference(
        host.projection.screen.cursor,
        Projection.Screen.Cursor(column: 6, row: 0, visible: true))
    }
    try await hosting(open: true, holdsCaret: true, content: buttons) { host in
      expectNoDifference(host.projection.screen.cursor.visible, false)
    }
  }

  @Test
  func `the trace says a layer kept the release after the press that closed it`()
    async throws
  {
    try await hosting(open: true, content: buttons) { host in
      let page = TerminalPosition(column: 0, row: 3)
      try await host.send(.mouse(MouseEvent(kind: .press(.left), position: page)))
      expectNoDifference(host.projection.layers, [])
      try await host.send(.mouse(MouseEvent(kind: .release(.left), position: page)))

      let kept = try #require(host.lastRecord?.dispatch?.first)
      expectNoDifference(kept.disposition, "handled")
      expectNoDifference(kept.stage, "layer")
      expectNoDifference(kept.handledBy, nil)
    }
  }
  // MARK: Policies

  /// A card of a control and a row that takes no press.
  @ViewBuilder
  private func card() -> some View {
    VStack(spacing: 0) {
      Control(name: "undo", keys: [KeyPattern(.enter)])
      TextRows("done")
    }
  }

  /// What `hit` says a press at `column` and `row` does, then whether the press left the
  /// layer open.
  private func press(
    _ column: Int, _ row: Int, on host: any ScenarioHost
  ) async throws -> [String] {
    let position = TerminalPosition(column: column, row: row)
    let reading = HitReading.read(at: position, in: host)
    try await host.send(.mouse(MouseEvent(kind: .press(.left), position: position)))
    try await host.send(.mouse(MouseEvent(kind: .release(.left), position: position)))
    return [
      "reaches \(reading.reaches?.label ?? "nothing")",
      "closes \(reading.closes?.role ?? "nothing")",
      "beside \(reading.closesBeside.compactMap(\.role))",
      host.projection.layers.isEmpty ? "closed" : "open",
    ]
  }

  @Test
  func `hit agrees with a press on and beside a layer of each policy`() async throws {
    var found: [String: [String]] = [:]
    let cells = [("view", 6, 1), ("blank", 6, 2), ("beside", 0, 3)]
    for policy in [LayerPolicy.companion, .passive, .shared] {
      for (name, column, row) in cells {
        try await hosting(open: true, policy: policy, content: card) { host in
          found["\(policy) \(name)"] = try await press(column, row, on: host)
        }
      }
    }

    expectNoDifference(
      found,
      [
        "companion view": ["reaches undo", "closes nothing", "beside []", "open"],
        "companion blank": ["reaches nothing", "closes nothing", "beside []", "open"],
        "companion beside": [
          "reaches page row three...", "closes nothing", #"beside ["trigger"]"#, "closed",
        ],
        "passive view": ["reaches undo", "closes nothing", "beside []", "open"],
        "passive blank": ["reaches nothing", "closes trigger", "beside []", "closed"],
        "passive beside": [
          "reaches page row three...", "closes nothing", "beside []", "open",
        ],
        "shared view": ["reaches undo", "closes nothing", "beside []", "open"],
        "shared blank": ["reaches nothing", "closes nothing", "beside []", "open"],
        "shared beside": [
          "reaches page row three...", "closes nothing", "beside []", "open",
        ],
      ])
  }

  @Test(arguments: [
    ([LayerPolicy.companion, .shared], []), ([.shared, .companion], [1]),
    ([.shared, .companion, .companion], [2, 1]),
  ])
  func `hit on an inert layer names the companion layers above it that a press closes`(
    policies: [LayerPolicy], closed: [Int]
  ) async throws {
    var registry = ApplicationRegistry()
    registry.register("app", viewports: [.desktop]) { StackedLayers(policies: policies) }
    try await registry.withHeadlessHost("app", at: .custom(size)) { host in
      let reading = HitReading.read(at: TerminalPosition(column: 7, row: 4), in: host)
      let owners = host.projection.layers.map(\.owner)
      expectNoDifference(
        reading.blockedBy?.path, policies.firstIndex(of: .shared).map { owners[$0] })
      expectNoDifference(reading.closesBeside.map(\.path), closed.map { owners[$0] })
    }
  }

  @Test(arguments: [LayerPolicy.companion, .passive, .shared])
  func `an open layer of each policy breaks no rule and its tree line names it`(
    policy: LayerPolicy
  ) async throws {
    try await hosting(rowInterest: [], policy: policy) {
      Control(
        name: "undo", takesFocus: policy == .shared, keys: [KeyPattern(.enter)],
        pointerInterest: policy == .passive ? [] : .presses)
    } _: { host in
      try await host.send(openKey)

      expectNoDifference(violations(host), [])
      let layer = try #require(host.projection.layers.first)
      let undo = host.projection.nodes.first { $0.label == "undo" }
      expectNoDifference(layer.policy, "\(policy)")
      expectNoDifference(layer.keyHolder, policy == .shared ? undo?.path : nil)
      let line = try #require(ScenarioPlayer.treeLines(host.projection).last)
      #expect(line.hasPrefix("layer 1 \(policy) owner=\(layer.owner) "))
      #expect(line.contains(" keys=") == (policy == .shared))
    }
  }

  @Test
  func `the trace says a companion layer answered a key before the focused view`()
    async throws
  {
    try await hosting(open: true, policy: .companion, content: card) { host in
      try await host.send(.key(Key(code: .enter)))

      let taken = try #require(host.lastRecord?.dispatch?.first)
      expectNoDifference(taken.stage, "companion")
      expectNoDifference(
        host.projection.nodes.first { $0.path == taken.handledBy }?.label, "undo")
    }
  }

  @Test
  func `a layer beside a name no view has fails layer-anchor-resolves in that step`()
    async throws
  {
    try await hosting(
      rowInterest: [], placement: .beside(anchor: "region", .below), content: card
    ) { host in
      expectNoDifference(host.projection.layerAnchorProblems, nil)
      try await host.send(openKey)

      expectNoDifference(host.projection.layers, [])
      expectNoDifference(violations(host), ["warning layer-anchor-resolves delete"])
      let trigger = try #require(host.projection.nodes.first { $0.role == "trigger" })
      expectNoDifference(
        ScenarioPlayer.treeLines(host.projection).last,
        "\(trigger.path) opens a layer beside `region`, a name no view has, so the layer "
          + "closes")

      try await host.send(.key(Key(code: .tab)))
      expectNoDifference(violations(host), [])
    }
  }
}
