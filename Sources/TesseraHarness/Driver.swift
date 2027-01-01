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
/// A step can carry the events that were already queued behind its event. The driver applies
/// each of them in order, exactly as it applies the first, laying the graph out before each
/// one that follows a change, and draws one frame for all of them, so a host that falls
/// behind its input (a held key on a slow link) catches up in one frame instead of drawing
/// every event it has missed.
///
/// After every step a driver given `onRecord` records one ``TraceRecord``: the events, who
/// each key was offered to, how focus moved, why the frame was drawn, which nodes and rows
/// changed, and what the step cost. It hands the record to `onRecord` and keeps the latest,
/// so a host decides whether to keep every record (a scenario run) or write each to a file
/// (a traced live session). A driver with no `onRecord` records nothing, so a live session
/// that keeps no trace does not pay for it.
///
/// Between events the driver moves the views' clock on: ``nextTick`` is when a view next
/// asks to be drawn, and ``advance(to:)`` takes the step that draws it. The driver reads no
/// clock and waits for nothing; its host does both, or neither.
///
/// Before every step that delivers something the driver reads the session's colour depth and
/// colour report, and when either changed it resolves the style roles again and hands them
/// to the graph, so a view draws in the roles of the terminal at hand from the step the
/// report arrives in.
///
/// After every step the driver asks the session for the mouse tracking the graph's visible
/// views need, and never less than the session was configured with: an application whose
/// views ask for no pointer input leaves the terminal's own text selection alone, and one
/// whose list asks for the wheel gets wheel events while the list is on screen.
///
/// When a view asked for text to be put on the clipboard while it took an event, the driver
/// writes it through the session once, after the frame, as the act of the user that the
/// event was. The session's policy decides whether the terminal is sent it, and the driver
/// tells the graph what that policy accepts, so a view knows as it asks. A write that is
/// denied or fails stops nothing; the step's record says what became of it.
///
/// The driver has no focus policy, and a quit key only when its host asks for one with
/// `endsOnInterrupt`: a Ctrl-C no view took. It stops being useful when the application
/// reports ``isFinished`` or the user has ended it so, and the host decides what to do about
/// that. With `pausesOnSuspendKey` it also stops a step at a Ctrl-Z that no view took or
/// owns, for the host to ``pause()``.
@MainActor
final class Driver<App: Application> {
  /// The application under test.
  let app: App

  /// The graph that lowers the application's body.
  let graph: ViewGraph

  /// The size the graph was last laid out at.
  private(set) var size: TerminalSize

  /// The record of the latest step, or `nil` before ``start()`` has drawn the first frame
  /// and in a driver that has no `onRecord`.
  private(set) var lastRecord: TraceRecord?

  /// Whether a Ctrl-C that no view took has ended the application, which stays `false` in a
  /// driver not told `endsOnInterrupt`, and when the application finished on that key.
  private(set) var isInterrupted = false

  /// Whether the user pressed a Ctrl-Z that no view took or owns, which the host answers
  /// with ``pause()``; stays `false` in a driver not told `pausesOnSuspendKey`, and when the
  /// application finished on that key.
  private(set) var isPauseRequested = false

  private let endsOnInterrupt: Bool
  private let pausesOnSuspendKey: Bool
  private let session: TerminalSession
  private let environment: EnvironmentValues
  private let colorFGBG: String?
  private var colorInputs: TerminalColorInputs
  /// Whether the session's terminal has said it draws pictures.
  private var drawsPictures = false
  private let makeRoles: (TerminalColorInputs) -> StyleRoles
  private let onRecord: (@MainActor (TraceRecord) -> Void)?
  private var steps = 0
  private var nodesBefore: [NodeDiagnostics] = []
  private var rowsBefore: [String] = []
  private var bytesBefore = 0
  private var secretKeys = SecretKeys()
  /// The tracking the session was configured with, which the driver never goes below.
  private var trackingFloor: MouseTrackingMode = .disabled
  /// The tracking the driver last asked the session for.
  private var tracking: MouseTrackingMode = .disabled

  /// The pointer reporting the driver last asked the session for, which is what the terminal
  /// is told, the configured floor included, and not what the graph asks for.
  var requestedTracking: PointerTracking {
    switch tracking {
    case .disabled: .none
    case .buttonEvents: .buttons
    case .anyEvent: .motion
    }
  }

  /// The time a host is next to call ``advance(to:)`` with, since the first frame: when the
  /// earliest view in sight asks to be drawn, or `nil` when none does.
  var nextTick: Duration? {
    graph.nextTick
  }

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
  ///   - endsOnInterrupt: Whether a press of Ctrl-C that no view took ends the application,
  ///     which has the key first, in its `apply(_:)`.
  ///   - pausesOnSuspendKey: Whether a press of Ctrl-Z that no view took, and no visible view
  ///     owns, asks the host to pause; the application still has the key first.
  ///   - onRecord: Called with each step's record, on the main actor, before the step
  ///     returns.
  init(
    app: App,
    size: TerminalSize,
    session: TerminalSession,
    environment: EnvironmentValues = EnvironmentValues(),
    colorInputs: TerminalColorInputs = TerminalColorInputs(),
    colorFGBG: String? = nil,
    endsOnInterrupt: Bool = false,
    pausesOnSuspendKey: Bool = false,
    onRecord: (@MainActor (TraceRecord) -> Void)? = nil,
    makeRoles: @escaping (TerminalColorInputs) -> StyleRoles = { StyleRoles($0) }
  ) {
    self.app = app
    self.size = size
    self.session = session
    self.environment = environment
    self.colorInputs = colorInputs
    self.colorFGBG = colorFGBG
    self.endsOnInterrupt = endsOnInterrupt
    self.pausesOnSuspendKey = pausesOnSuspendKey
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

  /// The terminal mode that reports `request`, or `floor` when that reports more.
  private static func mouseTracking(
    for request: PointerTracking, floor: MouseTrackingMode
  ) -> MouseTrackingMode {
    let requested: MouseTrackingMode =
      switch request {
      case .none: .disabled
      case .buttons: .buttonEvents
      case .motion: .anyEvent
      }
    let rank: (MouseTrackingMode) -> Int = { mode in
      switch mode {
      case .disabled: 0
      case .buttonEvents: 1
      case .anyEvent: 2
      }
    }
    return rank(requested) >= rank(floor) ? requested : floor
  }

  /// Whether the node at `identity`, or one of `nodes` that holds it, describes itself as
  /// holding a secret, as a field marked `secret` or a code with a `mask` does, so that a
  /// value sent to it or copied from it may be one.
  private static func holdsSecret(_ identity: NodeIdentity, in nodes: [NodeDiagnostics])
    -> Bool
  {
    nodes.contains {
      guard let props = $0.viewDescription?.props, $0.identity.isPrefix(of: identity)
      else {
        return false
      }
      return props["secret"] == .bool(true)
        || (props["mask"] ?? .name("none")) != .name("none")
    }
  }

  /// Tells the application its starting size and draws the first frame.
  ///
  /// The size reaches the application as a resize event, through the same step as every
  /// later event, because an application has no other way to learn the size it starts at.
  func start() async throws {
    let event = InputEvent.resize(size)
    trackingFloor = await session.mouseTracking
    graph.programReadsMoves = trackingFloor == .anyEvent
    tracking = trackingFloor
    graph.clipboardLimit = await session.clipboardWriteLimit
    await refreshCapabilities()
    Step.run(app, graph: graph, event: event, isolation: MainActor.shared)
    try await present()
    try await syncMouseTracking()
    await record(
      TraceEvent(event), statistics: graph.statistics, drew: true,
      focus: focusChanges())
  }

  /// Delivers `event` and then each event in `queued`, in order, then draws one frame if
  /// anything changed.
  ///
  /// Every event takes a whole ``Step``, and before each queued event the graph lays out
  /// whatever the previous one changed, so the application and its layouts see each event as
  /// they would alone: a layout that records what it measured has recorded it before the
  /// next event reads it. Only the render and the frame are shared. Once the application
  /// reports ``isFinished``, is ``isInterrupted``, or is to be paused, the rest of `queued` is
  /// not delivered.
  /// When this returns, the application has applied the events, the graph is updated, and the
  /// frame is committed to the session.
  ///
  /// The step's record counts the work of every event's update and layout and of the one
  /// render, and holds the reasons of all of them.
  ///
  /// - Parameters:
  ///   - time: When `event` arrived on the host's input clock, a duration from any origin
  ///     the host keeps fixed, which the graph counts double clicks by; `nil` makes every
  ///     press a single click.
  ///   - times: When each event in `queued` arrived, in order, on the same clock; empty when
  ///     they carry no time.
  ///   - advancesClock: Whether the times are also times since the first frame, so that each
  ///     event moves the views' clock on to its own before it is delivered, as those of a
  ///     live session do.
  /// - Returns: How the graph disposed of `event`.
  @discardableResult
  func step(
    _ event: InputEvent, at time: Duration? = nil, queued: [InputEvent] = [],
    queuedAt times: [Duration] = [], advancesClock: Bool = false
  ) async throws -> EventDisposition {
    precondition(
      times.isEmpty || times.count == queued.count, "Every queued event needs its time.")
    await refreshCapabilities()
    let start = graph.time
    var dispatches: [TracedDispatch] = []
    var moves: [FocusChange] = []
    // The graph resets its statistics at every update, so the batch keeps its own sum.
    var statistics = GraphStatistics()
    let disposition = apply(
      event, at: time, advancesClock: advancesClock, noting: &dispatches,
      counting: &statistics)
    var copy = graph.takeCopyRequest()
    let first = traced(event, at: time, by: dispatches.last)
    var rest: [TraceEvent] = []
    for (index, event) in queued.enumerated()
    where !isFinished && !isInterrupted && !isPauseRequested {
      graph.layoutIfNeeded()
      statistics.add(graph.statistics)
      // The next event's step forgets the focus changes of this one, so they are read first,
      // after the layout that can make some of them.
      moves += focusChanges()
      let time = times.isEmpty ? nil : times[index]
      apply(
        event, at: time, advancesClock: advancesClock, noting: &dispatches,
        counting: &statistics)
      copy = graph.takeCopyRequest()?.replacing(copy) ?? copy
      rest.append(traced(event, at: time, by: dispatches.last))
    }
    let drew = graph.needsRender
    if drew {
      try await present()
    }
    try await syncMouseTracking()
    let copied = await write(copy)
    statistics.add(graph.statistics)
    moves += focusChanges()
    await record(
      first, queued: rest, statistics: statistics, drew: drew, dispatch: dispatches,
      focus: moves, copied: copied, movedClock: graph.time > start)
    return disposition
  }

  /// Moves the views' clock on to `time`, a duration since the first frame, then draws a
  /// frame if a view was due, and answers whether it drew one.
  ///
  /// Only the views that are due are brought up to date, once however many of their instants
  /// have passed: the root is not evaluated and the application is told nothing. The step is
  /// recorded as a `tick` even when no view was due, because what a later step draws can
  /// depend on the time the clock was left at. A `time` the clock has reached takes no step.
  ///
  /// The clock stops at whole nanoseconds, the next one when `time` lies between two, so
  /// that a trace holds the very time the views read.
  @discardableResult
  func advance(to time: Duration) async throws -> Bool {
    let time = PointerName.roundedUp(time)
    guard time > graph.time else {
      return false
    }
    graph.beginStep()
    graph.advance(to: time)
    let drew = graph.needsRender
    if drew {
      try await present()
    }
    try await syncMouseTracking()
    // The graph's statistics are those of the step before until something is due.
    await record(
      TraceEvent(tick: time), statistics: drew ? graph.statistics : GraphStatistics(),
      drew: drew, focus: focusChanges())
    return drew
  }

  /// Evaluates the root at `time` when code outside the views asked for it with the graph's
  /// ``WakeSignal`` and nothing has since, draws a frame if that changed one, and answers
  /// whether it was asked.
  ///
  /// The step is recorded as a `tick`. What the views read then is no part of a trace, so
  /// one that holds such a step replays without the change.
  @discardableResult
  func answerWake(at time: Duration) async throws -> Bool {
    guard graph.wakeSignal.isOwed else {
      return false
    }
    let time = max(PointerName.roundedUp(time), graph.time)
    graph.beginStep()
    graph.advance(to: time)
    graph.update()
    let drew = graph.needsRender
    if drew {
      try await present()
    }
    try await syncMouseTracking()
    await record(
      TraceEvent(tick: time), statistics: graph.statistics, drew: drew,
      focus: focusChanges())
    return true
  }

  /// The record of `event`, which leaves out what was typed when `dispatch`, the last one of
  /// the step, says that this event carried a secret.
  private func traced(
    _ event: InputEvent, at time: Duration?, by dispatch: TracedDispatch?
  ) -> TraceEvent {
    let isSecret = dispatch?.record.event == event && dispatch?.isSecret == true
    return TraceEvent(event, at: time, isSecret: isSecret)
  }

  /// Applies `event`, sees whether it ends the application, and, when it is a key, a paste,
  /// or a mouse event, which the graph routes to its views, notes how the graph routed it.
  /// The work of bringing a due view up to date before the event is added to `statistics`.
  @discardableResult
  private func apply(
    _ event: InputEvent, at time: Duration?, advancesClock: Bool,
    noting dispatches: inout [TracedDispatch], counting statistics: inout GraphStatistics
  ) -> EventDisposition {
    if case .resize(let newSize) = event {
      size = newSize
    }
    let disposition = Step.run(
      app, graph: graph, event: event, time: time, viewTime: advancesClock ? time : nil,
      isolation: MainActor.shared
    ) { statistics.add($0) }
    if endsOnInterrupt, !isFinished, graph.lastDispatch?.isUntakenInterrupt == true {
      isInterrupted = true
    }
    if pausesOnSuspendKey, !isFinished, case .key(let key) = event,
      graph.lastDispatch?.isUntakenPause == true, !graph.ownsKey(key)
    {
      isPauseRequested = true
    }
    if onRecord != nil, let routed = graph.lastDispatch {
      switch event {
      case .key, .mouse, .paste:
        dispatches.append(
          TracedDispatch(record: routed, isSecret: secretKeys.isSecret(routed)))
      default: break
      }
    }
    return disposition
  }

  /// The focus changes of the step that just ran, or none when no one records them.
  private func focusChanges() -> [FocusChange] {
    onRecord == nil ? [] : graph.focusChangesThisStep
  }

  /// Gives focus to the focusable view at `identity`, then draws a frame if anything
  /// changed, and answers whether the view took it.
  ///
  /// The step is recorded as a `focus` naming the node, with the focus change it made. A view
  /// that is not in the focus order does not take focus: nothing happens, no step is taken
  /// or recorded, and the answer is `false`.
  func focus(_ identity: NodeIdentity) async throws -> Bool {
    await refreshCapabilities()
    graph.beginStep()
    guard graph.focus(identity) else {
      return false
    }
    graph.update()
    let drew = graph.needsRender
    if drew {
      try await present()
    }
    await record(
      TraceEvent(focus: identity), statistics: graph.statistics, drew: drew,
      focus: focusChanges())
    return true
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
    await refreshCapabilities()
    var traced = event
    if onRecord != nil {
      traced.isSecret =
        traced.isSecret || Self.holdsSecret(identity, in: graph.diagnostics.nodes)
    }
    let disposition = try Step.deliver(
      event, to: identity, graph: graph, isolation: MainActor.shared)
    let copy = graph.takeCopyRequest()
    let drew = graph.needsRender
    if drew {
      try await present()
    }
    try await syncMouseTracking()
    let copied = await write(copy)
    await record(
      TraceEvent(traced, node: identity), statistics: graph.statistics, drew: drew,
      focus: focusChanges(), copied: copied)
    return disposition
  }

  /// Asks the session to put the text of `request` on the terminal's clipboard, as the act
  /// of the user that made the step, and answers what became of it, or `nil` when there is
  /// no request.
  private func write(_ request: CopyRequest?) async -> TracedCopy? {
    guard let request else {
      return nil
    }
    let result = try? await session.copyToClipboard(request.text, intent: .userInitiated)
    return TracedCopy(request: request, result: result)
  }

  /// Asks the session for the mouse tracking the graph needs, at least the configured
  /// floor, when that differs from what it last asked for.
  private func syncMouseTracking() async throws {
    let wanted = Self.mouseTracking(for: graph.pointerTracking, floor: trackingFloor)
    guard wanted != tracking else {
      return
    }
    tracking = wanted
    try await session.setMouseTracking(wanted)
  }

  /// Pauses the program as the user asked, and draws the whole screen again once it is back
  /// in the foreground.
  ///
  /// `now` reports the present on the views' clock, which runs on while the program is
  /// stopped, so the screen shows the program as it is on return. With no `now`, the clock
  /// stays where it was.
  ///
  /// A size that changed meanwhile reaches the application as a step of its own. Otherwise
  /// the frame is at most the `tick` that brings the clock to the present, so a trace holds
  /// no more than that and the key that paused the program.
  func pause(now: (@MainActor () -> Duration)? = nil) async throws {
    isPauseRequested = false
    guard try await session.suspend() else {
      return
    }
    let newSize = try await session.size
    let time = now?()
    if newSize == size {
      var drew = false
      if let time {
        drew = try await advance(to: time)
      }
      // The terminal lost the screen, so it is drawn whether or not a view was due.
      if !drew {
        try await present()
        bytesBefore = await session.bytesDrawn
      }
    } else {
      try await step(.resize(newSize), at: time, advancesClock: time != nil)
    }
    // The terminal's colours may have changed; its replies arrive as events.
    Task { [session] in
      try? await session.resumeAfterSuspend()
    }
  }

  private func present() async throws {
    let graph = graph
    try await session.draw { frame in
      graph.render(into: frame)
    }
  }

  /// Whether the views already draw for the colour depth, the colour report and the
  /// picture support the session has now.
  func hasCurrentCapabilities() async -> Bool {
    let inputs = await Self.colorInputs(of: session, colorFGBG: colorFGBG)
    let supported = await session.capabilities.kittyGraphics == .supported
    return inputs == colorInputs && supported == drawsPictures
  }

  /// Gives the views the session's colour and picture support again when either changed.
  private func refreshCapabilities() async {
    let inputs = await Self.colorInputs(of: session, colorFGBG: colorFGBG)
    let supported = await session.capabilities.kittyGraphics == .supported
    guard inputs != colorInputs || supported != drawsPictures else {
      return
    }
    colorInputs = inputs
    drawsPictures = supported
    var environment = environment
    environment.styleRoles = makeRoles(inputs)
    environment.drawsPictures = supported
    graph.setEnvironment(environment)
  }

  /// Records the step that has just finished, whose work is `statistics`.
  private func record(
    _ event: TraceEvent, queued: [TraceEvent] = [], statistics: GraphStatistics,
    drew: Bool, dispatch: [TracedDispatch] = [], focus: [FocusChange] = [],
    copied: TracedCopy? = nil, movedClock: Bool = false
  ) async {
    guard let onRecord else {
      return
    }
    let nodes = graph.diagnostics.nodes
    var rows = rowsBefore
    if drew, let frame = await session.lastDrawn {
      rows = frame.buffer.textRows
    }
    let bytesDrawn = await session.bytesDrawn
    var record = TraceRecord(
      seq: steps,
      event: event,
      drew: drew,
      statistics: statistics,
      bytes: bytesDrawn - bytesBefore,
      nodes: TraceRecord.NodeChanges(from: nodesBefore, to: nodes),
      rowsBefore: rowsBefore,
      rowsAfter: rows,
      dispatch: dispatch.map {
        TraceRecord.Dispatch($0.record, isSecret: $0.isSecret)
      },
      focus: focus.map(TraceRecord.FocusMove.init),
      state: TraceRecord.StateChange.changes(from: nodesBefore, to: nodes))
    record.queued = queued.isEmpty ? nil : queued
    record.advancesClock = movedClock ? true : nil
    record.copied = copied.map { copied in
      // The step may have closed the view, or changed whether it holds a secret, and a view
      // that is in neither tree cannot say.
      let node = copied.request.node
      let trees = [nodesBefore, nodes]
      let isClear =
        trees.contains { $0.contains { $0.identity == node } }
        && !trees.contains { Self.holdsSecret(node, in: $0) }
      return TraceRecord.Copied(
        text: isClear ? copied.request.text : nil, result: copied.result)
    }
    nodesBefore = nodes
    rowsBefore = rows
    bytesBefore = bytesDrawn
    steps += 1
    lastRecord = record
    onRecord(record)
  }
}

/// A dispatch and whether its event says something of a secret.
private struct TracedDispatch {
  var record: DispatchRecord
  var isSecret: Bool
}

/// What a view asked to put on the clipboard and what the session answered, `nil` when the
/// write failed.
private struct TracedCopy {
  var request: CopyRequest
  var result: ClipboardWriteResult?
}

/// The keys whose release would say what was typed into a secret.
///
/// A letter's release goes to the view that has focus then, which after a Tab is not the
/// secret its press was typed into.
private struct SecretKeys {
  private var hasTypedSecret = false
  /// The letters held down whose press the trace has.
  private var clear: Set<Character> = []

  /// Whether `dispatch`, the next one, says something of a secret: it is one itself, or the
  /// release of a letter whose press the trace does not have, once a secret was typed.
  mutating func isSecret(_ dispatch: DispatchRecord) -> Bool {
    let isSecret = dispatch.describedEvent?.isSecret == true
    guard case .key(let key) = dispatch.event,
      case .character(let letter) = key.standard.code
    else {
      return isSecret
    }
    if key.kind == .release {
      return clear.remove(letter) == nil && hasTypedSecret || isSecret
    }
    if isSecret {
      hasTypedSecret = true
      clear.remove(letter)
    } else {
      clear.insert(letter)
    }
    return isSecret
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
