import TesseraCore
import TesseraRuntime
import TesseraTerminal
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput

/// Runs one application on the main actor, one input event at a time, and draws every
/// change through a terminal session.
///
/// A driver is a thin host over ``Step``: it owns the application, the ``ViewGraph`` that
/// lowers its body, and the session it presents through. The headless host and the live host
/// both drive an application through this type, so what a scenario renders is what a terminal
/// shows. The session is an actor that receives finished frames; the frame itself is drawn
/// here, in the main actor's isolation, because the graph lives here.
///
/// After every step the driver records one ``TraceRecord``: the event, why the frame was drawn,
/// which nodes and rows changed, and what the step cost. It hands the record to `onRecord` and
/// keeps the latest, so a host decides whether to keep every record (a scenario run), write
/// each to a file (a live session), or drop them.
///
/// Before every step the driver reads the session's colour depth and colour report, and when
/// either changed it resolves the style roles again and hands them to the graph, so a view
/// draws in the roles of the terminal at hand from the step the report arrives in.
///
/// The driver has no quit key and no focus policy. It stops being useful when the application
/// reports ``isFinished``, and the host decides what to do about that.
@MainActor
final class Driver<App: Application> {
  /// The application under test.
  let app: App

  /// The graph that lowers the application's body.
  let graph: ViewGraph

  /// The size the graph was last laid out at.
  private(set) var size: TerminalSize

  /// The record of the latest step, or `nil` before ``start()`` has drawn the first frame.
  private(set) var lastRecord: TraceRecord?

  private let session: TerminalSession
  private let environment: EnvironmentValues
  private let colorFGBG: String?
  private var colorInputs: TerminalColorInputs
  private let makeRoles: (TerminalColorInputs) -> StyleRoles
  private let onRecord: (@MainActor (TraceRecord) -> Void)?
  private var steps = 0
  private var nodesBefore: [NodeDiagnostics] = []
  private var rowsBefore: [String] = []
  private var bytesBefore = 0

  /// Whether the application has asked its host to stop.
  var isFinished: Bool {
    app.isFinished
  }

  /// Creates a driver whose graph starts at `size` and draws through `session`.
  ///
  /// - Parameters:
  ///   - colorInputs: The terminal colours the style roles start from; a host reads them
  ///     with ``colorInputs(of:colorFGBG:)`` so the first frame draws in them.
  ///   - colorFGBG: The `COLORFGBG` variable the application started with, which names the
  ///     colour scheme while the terminal has not reported its background.
  ///   - onRecord: Called with each step's record, on the main actor, before the step
  ///     returns.
  init(
    app: App,
    size: TerminalSize,
    session: TerminalSession,
    environment: EnvironmentValues = EnvironmentValues(),
    colorInputs: TerminalColorInputs = TerminalColorInputs(),
    colorFGBG: String? = nil,
    onRecord: (@MainActor (TraceRecord) -> Void)? = nil,
    makeRoles: @escaping (TerminalColorInputs) -> StyleRoles = { StyleRoles($0) }
  ) {
    self.app = app
    self.size = size
    self.session = session
    self.environment = environment
    self.colorInputs = colorInputs
    self.colorFGBG = colorFGBG
    self.makeRoles = makeRoles
    self.onRecord = onRecord
    var rolesEnvironment = environment
    rolesEnvironment.styleRoles = makeRoles(colorInputs)
    graph = ViewGraph(root: { app.body }, size: size, environment: rolesEnvironment)
  }

  /// The colours `session` knows now: its colour depth and whatever it has learned of the
  /// terminal's palette.
  static func colorInputs(
    of session: TerminalSession, colorFGBG: String?
  ) async -> TerminalColorInputs {
    let report = await session.capabilities.colorReport
    return TerminalColorInputs(
      depth: await session.effectiveColorCapability,
      foreground: report.foreground,
      background: report.background,
      slots: report.slots,
      colorFGBG: colorFGBG
    )
  }

  /// Tells the application its starting size and draws the first frame.
  ///
  /// The size reaches the application as a resize event, through the same step as every
  /// later event, because an application has no other way to learn the size it starts at.
  func start() async throws {
    let event = InputEvent.resize(size)
    await refreshColors()
    Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    try await present()
    await record(TraceEvent(event), drew: true)
  }

  /// Delivers one event, then draws a frame if anything changed.
  ///
  /// When this returns, the application has applied the event, the graph is updated, and the
  /// frame is committed to the session.
  @discardableResult
  func step(_ event: InputEvent) async throws -> EventDisposition {
    if case .resize(let newSize) = event {
      size = newSize
    }
    await refreshColors()
    let disposition = Step.run(
      app, graph: graph, event: event, isolation: MainActor.shared)
    let drew = graph.needsRender
    if drew {
      try await present()
    }
    await record(TraceEvent(event), drew: drew)
    return disposition
  }

  /// Delivers one described event to the node at `identity`, then draws a frame if anything
  /// changed.
  ///
  /// The step is recorded as an `event` naming the node. An event for a node the graph does
  /// not hold throws ``EventDeliveryError`` before any step is taken or recorded. A node
  /// whose view did not take the event is not an error here: the caller reads it from the
  /// returned disposition, and the step still happens because the delivery ran.
  @discardableResult
  func deliver(_ event: DescribedEvent, to identity: NodeIdentity) async throws
    -> EventDisposition
  {
    await refreshColors()
    let disposition = try Step.deliver(
      event, to: identity, graph: graph, isolation: MainActor.shared)
    let drew = graph.needsRender
    if drew {
      try await present()
    }
    await record(TraceEvent(event, node: identity), drew: drew)
    return disposition
  }

  private func present() async throws {
    let graph = graph
    try await session.draw { frame in
      graph.render(into: frame)
    }
  }

  /// Resolves the style roles again when the session's colour depth or report changed.
  private func refreshColors() async {
    let inputs = await Self.colorInputs(of: session, colorFGBG: colorFGBG)
    guard inputs != colorInputs else {
      return
    }
    colorInputs = inputs
    var environment = environment
    environment.styleRoles = makeRoles(inputs)
    graph.setEnvironment(environment)
  }

  /// Records the step that has just finished: its statistics are the pass's, since the graph
  /// resets them at every update.
  private func record(_ event: TraceEvent, drew: Bool) async {
    let nodes = graph.diagnostics.nodes
    var rows = rowsBefore
    if drew, let frame = await session.lastDrawn {
      rows = frame.buffer.textRows
    }
    let bytesDrawn = await session.bytesDrawn
    let record = TraceRecord(
      seq: steps,
      event: event,
      drew: drew,
      statistics: graph.statistics,
      bytes: bytesDrawn - bytesBefore,
      nodes: TraceRecord.NodeChanges(from: nodesBefore, to: nodes),
      rowsBefore: rowsBefore,
      rowsAfter: rows)
    nodesBefore = nodes
    rowsBefore = rows
    bytesBefore = bytesDrawn
    steps += 1
    lastRecord = record
    onRecord?(record)
  }
}

extension Buffer {
  /// The text of every row, as the cells hold it: a continuation cell adds nothing, a cell
  /// with no text adds a space, and a row loses its trailing spaces.
  fileprivate var textRows: [String] {
    (0..<size.rows).map { row in
      var text = ""
      for column in 0..<size.columns {
        switch self[row, column].content {
        case .blank, .raw: text.append(" ")
        case .continuation: continue
        case .grapheme(let grapheme): text += grapheme
        }
      }
      while text.last == " " {
        text.removeLast()
      }
      return text
    }
  }
}
