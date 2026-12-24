import TesseraCore
import TesseraRuntime
import TesseraTerminal
import TesseraTerminalCore
import TesseraTerminalInMemory
import TesseraTerminalInput
import TesseraTerminalSnapshotSupport

extension InMemoryTerminalDevice {
  /// The device a headless run is built over.
  ///
  /// It never finishes its input until the run closes it, and it answers a session's colour
  /// queries from `theme`, so the colours a session learns come from the scenario and never
  /// from the virtual terminal's own defaults.
  static func headless(size: TerminalSize, theme: TerminalTheme?)
    -> InMemoryTerminalDevice
  {
    let answerer = TerminalAnswerer(theme: theme)
    return InMemoryTerminalDevice(
      size: size,
      cellPixelSize: nil,
      inputBytes: [],
      keepsInputOpen: true
    ) { answerer.replies(to: $0) }
  }
}

/// What a scenario runner or a snapshot test needs from a running application, without its
/// type.
@MainActor
package protocol ScenarioHost: AnyObject {
  /// The size the application is laid out at.
  var size: TerminalSize { get }

  /// Whether the application has asked its host to stop.
  var isFinished: Bool { get }

  /// The time the views read, since the first frame: zero until ``advance(to:)`` or an event
  /// moves it on.
  var time: Duration { get }

  /// The earliest time, later than ``time``, that a view in sight asks to be drawn at, or
  /// `nil` when none does.
  var nextTick: Duration? { get }

  /// What the views in sight that ask for a time to come ask for, in document order.
  var tickRequirements: [TickRequirement] { get }

  /// The visible screen, one string per row, with trailing blanks trimmed.
  var screenRows: [String] { get }

  /// The visible screen as cells, for the goldens and the projection.
  var screen: ScreenGrid { get }

  /// The view graph's current diagnostics.
  var diagnostics: GraphDiagnostics { get }

  /// The graph's diagnostics and the screen, joined as of the last completed step, without
  /// press events.
  var projection: Projection { get }

  /// The projection with each press's event and every declared key as well, read by asking
  /// the view of every part and of every node that takes presses what a click would send,
  /// which can draw a view again per part, and routing where each key goes; the
  /// `presses-have-keys` check, a `dump`, and a one-off command's picture read it.
  var projectionWithPressEvents: Projection { get }

  /// The keys the visible views declare, in document order, each with the stage routing
  /// offers it at.
  var keyDeclarations: [DeclaredKey] { get }

  /// The record of the last step, which is the first frame until an event has been sent.
  var lastRecord: TraceRecord? { get }

  /// The record of every step so far, the first frame first.
  var records: [TraceRecord] { get }

  /// The pointer reporting the host last asked the terminal for.
  var pointerTracking: PointerTracking { get }

  /// Every byte the session has written to the terminal so far, the frames' escape
  /// sequences included.
  func writtenBytes() async -> [UInt8]

  /// The nodes a press at `position` reaches, innermost first; empty when it reaches none.
  func hitPath(at position: TerminalPosition) -> [NodeIdentity]

  /// The view a primary press at `position` presses from the blank row beside it when no
  /// other view takes the press, or `nil` when there is none.
  func nearPress(at position: TerminalPosition) -> NodeIdentity?

  /// The described event a primary click at `position` would send to the view `identity`
  /// names, its release's where the view acts on the release and otherwise its press's, or
  /// `nil` when it would send none.
  func pressEvent(at position: TerminalPosition, to identity: NodeIdentity)
    -> DescribedEvent?

  /// Delivers `event`, then each event of `queued` as though it had been waiting behind
  /// it, and returns once the one frame drawn for them is committed.
  ///
  /// With `time` and `times` the events arrive at those times on the host's input clock,
  /// which the graph counts double clicks by; with none, every press is a single click.
  /// `times` is empty or holds one time for each queued event. With `advancesClock` each
  /// event also moves the views' clock on to its time, as an event of a live session does.
  func send(
    _ event: InputEvent, at time: Duration?, queued: [InputEvent],
    queuedAt times: [Duration], advancesClock: Bool
  ) async throws

  /// Moves the views' clock on to `time` and returns once the frame of the views that were
  /// due is committed, with whether there was one. A `time` the clock has reached takes no
  /// step.
  @discardableResult
  func advance(to time: Duration) async throws -> Bool

  /// Delivers a described event to the node `identity` names and returns once the resulting
  /// frame is committed, with whether the node's view took the event.
  ///
  /// - Throws: ``EventDeliveryError`` when the graph holds no such described node; no step
  ///   is taken then.
  @discardableResult
  func deliver(_ event: DescribedEvent, to identity: NodeIdentity) async throws
    -> EventDisposition

  /// Gives focus to the focusable view `identity` names and returns once the resulting frame
  /// is committed, with whether the view took it. A view outside the focus order does not
  /// take focus: nothing happens, and no step is recorded.
  func focus(_ identity: NodeIdentity) async throws -> Bool
}

extension ScenarioHost {
  /// Delivers `event` and then `queued` with their times, which count clicks and leave the
  /// views' clock where it is.
  func send(
    _ event: InputEvent, at time: Duration?, queued: [InputEvent],
    queuedAt times: [Duration]
  ) async throws {
    try await send(
      event, at: time, queued: queued, queuedAt: times, advancesClock: false)
  }

  /// Delivers `event` and then `queued` with no times, and returns once the resulting frame
  /// is committed.
  package func send(_ event: InputEvent, queued: [InputEvent]) async throws {
    try await send(event, at: nil, queued: queued, queuedAt: [])
  }

  /// Delivers one event and returns once the resulting frame is committed.
  func send(_ event: InputEvent) async throws {
    try await send(event, queued: [])
  }

  /// The violations of `rules` in the host's projection, which carries press events and
  /// declared keys when a rule reads them.
  func violations(of rules: [CheckRule]) -> [Violation] {
    let readsDeclarations =
      rules.contains(.layerHasWayOut) || rules.contains(.pressesHaveKeys)
    return Checker.run(
      rules, on: readsDeclarations ? projectionWithPressEvents : projection)
  }
}

extension ScreenSnapshot {
  /// One string per row, with trailing blanks trimmed and a wide grapheme's continuation cell
  /// left out.
  var trimmedRows: [String] {
    ScreenGrid(self).textRows
  }
}

/// The records of a run, kept in step order.
@MainActor
private final class RecordLog {
  var records: [TraceRecord] = []
}

/// Runs an application on a terminal session over an in-memory device and reads the result from
/// one persistent virtual terminal.
///
/// The session is the live one: frames reach it through the same ``Driver`` and the same
/// `TerminalSession.draw` as in a real terminal, and the bytes it writes are fed to the
/// virtual terminal, so the screen the host reports is what a terminal would show.
@MainActor
final class HeadlessHost<App: Application>: ScenarioHost {
  private let driver: Driver<App>
  private let device: InMemoryTerminalDevice
  private let terminal: VirtualTerminal
  private let log: RecordLog
  private let palette: ProbePalette?
  private let drawsNoColor: Bool

  /// The projections taken since the last step, without press events and with them, kept
  /// only when the graph had nothing left to lay out or draw: taking one then changes
  /// nothing, so the next read until a step would build the same value again.
  private var projections: [Bool: Projection] = [:]

  /// The names of every reflected type a projection has named.
  private var knownTypeNames: [String: TypeName.Names] = [:]

  var size: TerminalSize {
    driver.size
  }

  var isFinished: Bool {
    driver.isFinished
  }

  var time: Duration {
    driver.graph.time
  }

  var nextTick: Duration? {
    driver.nextTick
  }

  var tickRequirements: [TickRequirement] {
    driver.graph.tickRequirements
  }

  var screenRows: [String] {
    screen.textRows
  }

  var screen: ScreenGrid {
    ScreenGrid(terminal.snapshot(), palette: palette, drawsNoColor: drawsNoColor)
  }

  var diagnostics: GraphDiagnostics {
    driver.graph.diagnostics
  }

  var projection: Projection {
    projection(pressesParts: false)
  }

  var projectionWithPressEvents: Projection {
    projection(pressesParts: true)
  }

  var keyDeclarations: [DeclaredKey] {
    driver.graph.keyDeclarations()
  }

  var lastRecord: TraceRecord? {
    driver.lastRecord
  }

  var records: [TraceRecord] {
    log.records
  }

  var pointerTracking: PointerTracking {
    driver.requestedTracking
  }

  private init(
    driver: Driver<App>,
    device: InMemoryTerminalDevice,
    terminal: VirtualTerminal,
    log: RecordLog,
    palette: ProbePalette?,
    drawsNoColor: Bool
  ) {
    self.driver = driver
    self.device = device
    self.terminal = terminal
    self.log = log
    self.palette = palette
    self.drawsNoColor = drawsNoColor
  }

  /// Builds the application, opens a headless session at `viewport`, and runs `body` against
  /// it once the first frame is drawn.
  ///
  /// The session renders with the profile's colour level, sees the profile's environment, and
  /// gets the profile's colours when it asks for them: with a theme, the host asks once before
  /// the first frame, so the application's style roles start from the theme's colours. The
  /// factory runs once, on the main actor, so every run starts from a fresh application. The
  /// session closes when `body` returns or throws.
  static func run(
    name: String,
    viewport: Viewport,
    profile: TerminalProfile = TerminalProfile(),
    make: @MainActor () -> App,
    body: @escaping @MainActor (any ScenarioHost) async throws -> Void
  ) async throws {
    let app = make()
    let size = try viewport.size(for: app, named: name)
    let device = InMemoryTerminalDevice.headless(size: size, theme: profile.theme)
    let terminal = VirtualTerminal.ghosttyOrUnavailable(
      cols: size.columns, rows: size.rows)
    // No terminal modes and no synchronized output: a headless frame is plain cells.
    var configuration = TerminalApplicationConfiguration(
      modes: [],
      synchronizedOutput: .disabled,
      colorCapability: profile.colors.override
    )
    configuration.clipboardWriting = .enabled(.default)

    // The session's scope hands this function value, not the generic driver, to the main
    // actor, so the application's conformance never crosses out of it.
    let scope: @MainActor (TerminalSession) async throws -> Void = { session in
      let log = RecordLog()
      if profile.theme != nil {
        try await session.queryActiveCapabilities()
      }
      let colorFGBG = profile.environment["COLORFGBG"]
      let probing = profile.theme == .probe
      let makeRoles: (TerminalColorInputs) -> StyleRoles =
        probing ? { ProbePalette.roles(for: $0) } : { StyleRoles($0) }
      var environment = EnvironmentValues()
      environment.charset = profile.glyphs.charset
      let driver = Driver(
        app: app, size: size, session: session, environment: environment,
        colorInputs: await Driver<App>.colorInputs(of: session, colorFGBG: colorFGBG),
        colorFGBG: colorFGBG,
        onRecord: { log.records.append($0) },
        makeRoles: makeRoles
      )
      try await driver.start()
      try await body(
        HeadlessHost(
          driver: driver, device: device, terminal: terminal, log: log,
          palette: probing ? ProbePalette.shared : nil,
          drawsNoColor: profile.colors == .none))
    }
    do {
      try await InMemoryTerminalSession(device: device).withApplicationTerminal(
        configuration: configuration,
        environment: profile.environment
      ) { session in
        session.outputTap = { terminal.feed($0) }
        try await scope(session)
      }
    } catch {
      await device.closeInput()
      throw error
    }
    await device.closeInput()
  }

  func writtenBytes() async -> [UInt8] {
    await device.bytes
  }

  func hitPath(at position: TerminalPosition) -> [NodeIdentity] {
    driver.graph.hitPath(at: position)
  }

  func nearPress(at position: TerminalPosition) -> NodeIdentity? {
    driver.graph.nearPress(at: position)
  }

  func pressEvent(at position: TerminalPosition, to identity: NodeIdentity)
    -> DescribedEvent?
  {
    driver.graph.pressEvent(at: position, to: identity)
  }

  func send(
    _ event: InputEvent, at time: Duration?, queued: [InputEvent],
    queuedAt times: [Duration], advancesClock: Bool
  ) async throws {
    defer { projections.removeAll() }
    for case .resize(let newSize) in [event] + queued {
      await device.resize(to: newSize)
      try terminal.resize(newSize)
    }
    try await driver.step(
      event, at: time, queued: queued, queuedAt: times, advancesClock: advancesClock)
  }

  func advance(to time: Duration) async throws -> Bool {
    defer { projections.removeAll() }
    return try await driver.advance(to: time)
  }

  func deliver(_ event: DescribedEvent, to identity: NodeIdentity) async throws
    -> EventDisposition
  {
    defer { projections.removeAll() }
    return try await driver.deliver(event, to: identity)
  }

  func focus(_ identity: NodeIdentity) async throws -> Bool {
    defer { projections.removeAll() }
    return try await driver.focus(identity)
  }

  /// The projection, with each press's event and every declared key when `pressesParts`.
  ///
  /// Building one lays the graph out when layout is pending, which a later projection would
  /// show, so one is kept for the next read only when no node was left to lay out or draw.
  private func projection(pressesParts: Bool) -> Projection {
    if let kept = projections[pressesParts] {
      return kept
    }
    let projection = buildProjection(pressesParts: pressesParts)
    if projection.nodes.allSatisfy({ !$0.needsLayout && !$0.needsRender }) {
      projections[pressesParts] = projection
    }
    return projection
  }

  private func buildProjection(pressesParts: Bool) -> Projection {
    let graph = driver.graph
    return Projection(
      diagnostics: graph.diagnostics, screen: screen,
      pass: driver.lastRecord?.seq ?? 0, focus: Projection.Focus(graph),
      legend: Projection.LegendKey.listed(by: graph),
      declarations: pressesParts ? Projection.Declaration.declared(by: graph) : [],
      layers: Projection.Layer.open(in: graph),
      layerAnchorProblems: Projection.AnchorProblem.noted(by: graph),
      describedParts: graph.describedParts(),
      pressEvent: pressesParts ? { graph.pressEvent(at: $0, to: $1) } : nil,
      typeNames: typeNames(of:))
  }

  /// The names of a reflected type, which the same node reports on every step.
  private func typeNames(of reflected: String) -> TypeName.Names {
    if let known = knownTypeNames[reflected] {
      return known
    }
    let names = TypeName.Names(reflected)
    knownTypeNames[reflected] = names
    return names
  }
}
