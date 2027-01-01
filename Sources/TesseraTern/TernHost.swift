import TernCore
import TernWire
import TesseraCore
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput

/// What one call into a ``TernHost`` gives back.
package struct TernHostOutput: Equatable {
  /// What to write to the terminal, in order, one write each.
  package var writes: [ProgramSessionWrite] = []

  /// The wire events that named a node the surface's last frame did not hold, or that the
  /// graph could not deliver to the node's view, each with why. An event the view received
  /// and ignored is not here: the view answered it.
  package var rejected: [WireEventError] = []

  /// The `error` events the terminal sent: a message or an operation it refused, with the
  /// surface and the node it names, when it names them.
  package var errors: [ErrorEvent] = []

  /// The `gone` events the terminal sent: surfaces it no longer holds. The host stops
  /// drawing its own surface when one names it.
  package var gone: [GoneEvent] = []

  /// The waits the session asks its owner to start, each with how long.
  package var waits: [ProgramSessionWait] = []

  /// Whether the user pressed Ctrl-C and nothing took it, which ends the program: the
  /// owner writes ``writes``, closes the host, and ends its process. It stays `false` when
  /// the application finished on that key.
  package var isInterrupted = false

  /// Every byte of ``writes``, in order.
  package var bytes: [UInt8] { writes.flatMap(\.bytes) }
}

/// Runs one application on one described surface of a Tern Surface Protocol session.
///
/// The host keeps the application, its view graph, and the session's state, and does no I/O
/// and keeps no clock: its owner writes each output's ``TernHostOutput/writes`` to the
/// terminal, hands every byte it reads from the terminal to ``read(_:at:)``, calls
/// ``timeOut(_:at:)`` when a wait it was given runs out, and calls ``advance(to:)`` when
/// ``nextTick`` comes with nothing to read. It reads ``nextTick`` again after every call.
/// It sets ``onWake`` to hear of a change that comes with neither, and calls
/// ``answerWake(at:)`` for it.
///
/// The times are counted from the owner's call of ``start()``, and are what the views read.
/// The graph is told its surface is described, so a view whose motion the terminal draws
/// itself asks for no time, and a page of such views leaves the owner nothing to wake for.
///
/// Once the terminal answers `hello`, the host opens its surface at the width the reply
/// reports and renders the application's first frame. After that, every wire event for a
/// node goes through ``Step/deliver(_:to:graph:isolation:)`` to the view that sent the node,
/// and every byte the protocol does not own is parsed as input and goes through
/// ``Step/run(_:graph:event:time:viewTime:isolation:dueViews:)`` to the application: the
/// terminal owns focus on a described surface, so the host turns the graph's routing off, and the
/// graph moves no focus and routes no key to a view, Tab included. A `resize` sets the
/// surface's width.
/// After the step in which the application finishes, no more input reaches it or its views,
/// not even what the same read held behind that step.
/// After each read the host renders the surface again, and the session sends only what
/// changed since the last frame.
///
/// A graph that routes no input tells no view where it was laid out. A breadcrumb needs
/// that to know which crumbs its width folded, so a fold the program opens shows in the
/// described tree, which keeps the breadcrumb's `open`, and not in the cells the graph
/// draws (owner to weigh).
@MainActor
package final class TernHost<App: Application> {
  /// The width a surface is drawn at when the terminal's `hello` reply names none.
  package static var defaultColumns: Int { 80 }

  private let app: App
  private let graph: ViewGraph
  private let options: ProgramSession.SurfaceOptions
  private var session: ProgramSession?
  private var parser = InputParser()
  private var surface: ProgramSession.SurfaceID?
  /// The surface as the last frame drew it.
  package private(set) var frame = SurfaceView()

  /// The width the surface is drawn at.
  package private(set) var columns = TernHost.defaultColumns

  /// Whether the application has finished, the session ended without Tern, or the host
  /// closed it.
  package var isFinished: Bool { app.isFinished || hasEnded }

  /// The time a view next asks to be drawn at, when the owner calls ``advance(to:)``, or
  /// `nil` when none does or there is no surface to draw on.
  package var nextTick: Duration? {
    surface == nil || isFinished ? nil : graph.nextTick
  }

  /// Told, wherever the change was made, that code outside the views changed what they read:
  /// the owner calls ``answerWake(at:)`` in its own time. It must not wait. The host lets go
  /// of it when it closes.
  package var onWake: (@Sendable () -> Void)? {
    didSet {
      graph.wakeSignal.setHandler(onWake)
    }
  }

  private var hasEnded = false

  /// A host for `app` whose session says `hello` and opens a surface as `options` say.
  package init(
    app: App,
    hello: HelloQuery,
    surface options: ProgramSession.SurfaceOptions = ProgramSession.SurfaceOptions()
  ) {
    self.app = app
    self.options = options
    var environment = EnvironmentValues()
    environment.surfaceKind = .described
    graph = ViewGraph(
      root: { app.body },
      size: TerminalSize(columns: Self.defaultColumns, rows: 1),
      environment: environment)
    graph.routesInput = false
    session = ProgramSession(ProgramSession.Configuration(hello: hello))
  }

  /// Sends the `hello` query.
  package func start() throws(ProgramSessionError) -> TernHostOutput {
    try handle(withSession { session in session.start() }, at: .zero)
  }

  /// Reads bytes the terminal wrote by `time`: its replies, its events, and its other input.
  package func read(
    _ bytes: [UInt8], at time: Duration
  ) throws(ProgramSessionError) -> TernHostOutput {
    try handle(withSession { session in session.read(bytes) }, at: time)
  }

  /// The wait for `reason` ran out at `time`.
  package func timeOut(
    _ reason: ProgramSessionWait.Reason, at time: Duration
  ) throws(ProgramSessionError) -> TernHostOutput {
    try handle(
      withSession { session in session.timeOut(reason) }, at: time,
      flushingEscape: reason == .undecidedInput)
  }

  /// Moves the views' time on to `time` and draws the views that were due, once however many
  /// of their instants have passed. A time the views have reached changes nothing.
  package func advance(
    to time: Duration
  ) throws(ProgramSessionError) -> TernHostOutput {
    try withSession { _ in }
    var output = TernHostOutput()
    if graph.advance(to: time) {
      try render(into: &output)
    }
    return output
  }

  /// Evaluates the application's body at `time` and draws it, when code outside the views
  /// asked for that and nothing has since; otherwise it changes nothing.
  package func answerWake(
    at time: Duration
  ) throws(ProgramSessionError) -> TernHostOutput {
    try withSession { _ in }
    var output = TernHostOutput()
    if graph.wakeSignal.isOwed, !isFinished {
      graph.advance(to: time)
      graph.update()
      try render(into: &output)
    }
    return output
  }

  /// Ends the session: closes the surface, keeping it as its options say. Every later call
  /// throws ``ProgramSessionError/notRunning(_:)``.
  package func close() -> TernHostOutput {
    hasEnded = true
    onWake = nil
    guard let session = session.take() else {
      return TernHostOutput()
    }
    let response = session.close()
    return TernHostOutput(writes: response.writes, waits: response.waits)
  }

  /// Runs `body` on the session, which is there until ``close()``.
  private func withSession<Result>(
    _ body: (inout ProgramSession) throws(ProgramSessionError) -> Result
  ) throws(ProgramSessionError) -> Result {
    guard var running = session.take() else {
      throw .notRunning(.unstarted)
    }
    let result: Result
    do {
      result = try body(&running)
    } catch {
      session = consume running
      throw error
    }
    session = consume running
    return result
  }

  /// Answers one call of the session and draws the surface once, when that changed it.
  /// `flushingEscape` gives up waiting for more input after an Escape the parser holds, and
  /// runs the application on what that leaves.
  private func handle(
    _ response: ProgramSessionResponse, at time: Duration, flushingEscape: Bool = false
  ) throws(ProgramSessionError) -> TernHostOutput {
    var output = TernHostOutput(writes: response.writes, waits: response.waits)
    // A view that is due is drawn with whatever else the call changes.
    var changed = graph.advance(to: time)
    for input in response.inputs where !output.isInterrupted {
      switch input {
      case .handshake(.answered), .handshake(.assumed):
        guard surface == nil else {
          continue
        }
        columns =
          try withSession { session in session.capabilities?.columns }
          ?? Self.defaultColumns
        let options = options
        let (opened, opening) = try withSession { session throws(ProgramSessionError) in
          try session.openSurface(options)
        }
        surface = opened
        output.append(opening)
        changed = true
      case .handshake(.notTern):
        hasEnded = true
      case .handshake:
        continue
      case .event(let routed):
        changed = take(routed, into: &output) || changed
      case .bytes(let bytes):
        let events = parser.feed(contentsOf: bytes)
        run(events, into: &output)
        changed = changed || !events.isEmpty
      case .surfaceGone(let gone):
        if gone == surface {
          surface = nil
        }
      case .blobs, .capabilities, .deviceAttributes, .failure:
        continue
      }
    }
    if flushingEscape {
      let events = parser.flushPendingEscape()
      run(events, into: &output)
      changed = changed || !events.isEmpty
    }
    if changed {
      try render(into: &output)
    }
    return output
  }

  /// Runs the application on input the protocol does not own, up to a Ctrl-C that ends it.
  private func run(_ events: [InputEvent], into output: inout TernHostOutput) {
    for event in events where !app.isFinished {
      Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
      if !app.isFinished, graph.lastDispatch?.isUntakenInterrupt == true {
        output.isInterrupted = true
        return
      }
    }
  }

  /// Takes one routed event: an `error` or a `gone` goes to the host's owner, a `resize` of
  /// the surface sets its width, and an event for a node is delivered to the view that
  /// sent it. Answers whether the surface needs drawing.
  private func take(_ routed: RoutedEvent, into output: inout TernHostOutput) -> Bool {
    switch routed.event {
    case .error(let error):
      output.errors.append(error)
      return false
    case .gone(let gone):
      output.gone.append(gone)
      return false
    default:
      break
    }
    guard let surface else {
      return false
    }
    if case .resize(let resize) = routed.event {
      // A resize without `sf` is the terminal's; one with it must name this surface.
      guard resize.surface == nil || routed.surface == surface,
        resize.columns != columns
      else {
        return false
      }
      columns = resize.columns
      return true
    }
    guard !app.isFinished, routed.surface == surface, let node = routed.node else {
      return false
    }
    do {
      try frame.deliver(routed.event, to: node, graph: graph, isolation: MainActor.shared)
      return true
    } catch {
      output.rejected.append(error)
      return false
    }
  }

  private func render(into output: inout TernHostOutput) throws(ProgramSessionError) {
    guard let surface else {
      return
    }
    frame = SurfaceRenderer(columns: columns).frame(of: graph)
    let regions = frame.regions
    output.append(
      try withSession { session throws(ProgramSessionError) in
        try session.render(regions, on: surface)
      })
  }
}

extension TernHostOutput {
  fileprivate mutating func append(_ response: ProgramSessionResponse) {
    writes += response.writes
    waits += response.waits
  }
}
