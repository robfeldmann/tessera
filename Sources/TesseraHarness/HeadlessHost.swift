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

  /// The visible screen, one string per row, with trailing blanks trimmed.
  var screenRows: [String] { get }

  /// The visible screen as cells, for the goldens and the projection.
  var screen: ScreenGrid { get }

  /// The view graph's current diagnostics.
  var diagnostics: GraphDiagnostics { get }

  /// The graph's diagnostics and the screen, joined as of the last completed step.
  var projection: Projection { get }

  /// The record of the last step, which is the first frame until an event has been sent.
  var lastRecord: TraceRecord? { get }

  /// The record of every step so far, the first frame first.
  var records: [TraceRecord] { get }

  /// Every byte the session has written to the terminal so far, the frames' escape
  /// sequences included.
  func writtenBytes() async -> [UInt8]

  /// Delivers `event`, then each event of `queued` as though it had been waiting behind
  /// it, and returns once the one frame drawn for them is committed.
  func send(_ event: InputEvent, queued: [InputEvent]) async throws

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

  /// Presses Tab once for every view of the focus order and reports where focus was after
  /// each press, then puts focus back where it started.
  ///
  /// The presses are routed as a terminal's would be. Nothing is drawn and no step is
  /// recorded, but the views that lost or gained focus along the way are re-evaluated in the
  /// next step, and that step's cost counts it. The walk of an empty focus order takes no
  /// press and touches nothing.
  func tabWalk() -> TabWalk
}

extension ScenarioHost {
  /// Delivers one event and returns once the resulting frame is committed.
  func send(_ event: InputEvent) async throws {
    try await send(event, queued: [])
  }

  /// The violations of `rules` in the host's projection, with the Tab walk taken only when
  /// `tab-cycle-terminates` is asked for and there is a focus order to walk.
  func violations(of rules: [CheckRule]) -> [Violation] {
    let projection = projection
    let walk =
      rules.contains(.tabCycleTerminates) && !projection.focus.order.isEmpty
      ? tabWalk() : nil
    return Checker.run(rules, on: projection, tabWalk: walk)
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

  var size: TerminalSize {
    driver.size
  }

  var isFinished: Bool {
    driver.isFinished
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
    Projection(
      diagnostics: driver.graph.diagnostics, screen: screen,
      pass: driver.lastRecord?.seq ?? 0, focus: Projection.Focus(driver.graph))
  }

  var lastRecord: TraceRecord? {
    driver.lastRecord
  }

  var records: [TraceRecord] {
    log.records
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
    let configuration = TerminalApplicationConfiguration(
      modes: [],
      synchronizedOutput: .disabled,
      colorCapability: profile.colors.override
    )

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

  func send(_ event: InputEvent, queued: [InputEvent]) async throws {
    for case .resize(let newSize) in [event] + queued {
      await device.resize(to: newSize)
      try terminal.resize(newSize)
    }
    try await driver.step(event, queued: queued)
  }

  func deliver(_ event: DescribedEvent, to identity: NodeIdentity) async throws
    -> EventDisposition
  {
    try await driver.deliver(event, to: identity)
  }

  func focus(_ identity: NodeIdentity) async throws -> Bool {
    try await driver.focus(identity)
  }

  func tabWalk() -> TabWalk {
    let graph = driver.graph
    let order = graph.focusOrder
    let start = graph.focusedIdentity
    var visited: [String?] = []
    for _ in order {
      _ = graph.dispatch(.key(Key(code: .tab)))
      visited.append(graph.focusedIdentity?.description)
    }
    if !order.isEmpty {
      graph.focus(start)
    }
    return TabWalk(start: start?.description, visited: visited)
  }
}
