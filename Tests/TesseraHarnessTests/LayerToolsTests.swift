import CustomDump
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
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

  var viewDescription: ViewDescription {
    ViewDescription(role: "control", label: name)
  }

  var isFocusable: Bool {
    takesFocus
  }

  var capturesInput: Bool {
    captures
  }

  var pointerInterest: PointerInterest {
    .presses
  }

  var declaredKeys: [KeyDeclaration] {
    keys.map { KeyDeclaration($0, label: "use", event: DescribedEvent(name: "use")) }
  }

  var body: some View {
    Text(name)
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
    Text("delete").layer(
      isOpen: layer.isOpen,
      policy: .exclusive,
      placement: .screen(.center),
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

/// Two texts that layout puts on one frame, with no contract to excuse it.
private struct Stacked: View {
  @ViewBuilder var body: some View {
    Text("first")
    Text("second")
  }
}

/// A trigger above rows of the page that each take a press and no key.
private final class LayerApp<Content: View>: Application {
  private let layer = Layered()
  private let takesFocus: Bool
  private let takesPresses: Bool
  private let content: () -> Content

  var body: some View {
    VStack(spacing: 0) {
      Trigger(
        layer: layer, takesFocus: takesFocus, takesPresses: takesPresses, content: content
      )
      Control(name: "page row one.....")
      Control(name: "page row two.....")
      Control(name: "page row three...")
      Control(name: "page row four....")
    }
  }

  init(
    open: Bool, takesFocus: Bool, takesPresses: Bool,
    @ViewBuilder content: @escaping () -> Content
  ) {
    layer.isOpen = open
    self.takesFocus = takesFocus
    self.takesPresses = takesPresses
    self.content = content
  }

  func apply(_ event: InputEvent) {}
}

private let size = TerminalSize(columns: 17, rows: 5)
private let openKey = InputEvent.key(Key(code: .character("o")))

/// Runs `read` on a host of the app at 17 columns by 5 rows.
@MainActor
private func hosting<Content: View>(
  open: Bool = false, takesFocus: Bool = true, takesPresses: Bool = false,
  @ViewBuilder content: @escaping @MainActor () -> Content,
  _ read: @escaping @MainActor (any ScenarioHost) async throws -> Void
) async throws {
  var registry = ApplicationRegistry()
  registry.register("app", viewports: [.desktop]) {
    LayerApp(
      open: open, takesFocus: takesFocus, takesPresses: takesPresses, content: content)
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
      Text("items")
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
}
