import TesseraRuntime
import TesseraTerminal

/// Runs an application in the terminal this process is attached to.
///
/// The live host opens a session over the real terminal device and steps the application
/// through the same ``Driver`` as the headless host. It has no quit key: it returns when the
/// application reports `isFinished` or the terminal's input ends.
@MainActor
enum LiveHost {
  /// Builds the application, opens the terminal, and runs until the application finishes.
  ///
  /// The factory runs once, on the main actor, before the terminal changes mode. When `trace`
  /// is given, the driver writes it one record per step, so the session can be replayed.
  static func run<App: Application>(
    make: @MainActor () -> App,
    configuration: TerminalApplicationConfiguration,
    trace: TraceWriter? = nil
  ) async throws {
    let app = make()

    // The session's scope hands this function value, not the generic driver, to the main
    // actor, so the application's conformance never crosses out of it.
    let loop: @MainActor (TerminalSession) async throws -> Void = { session in
      try await drive(
        app, in: session,
        colorFGBG: TerminalCapabilityDetector.currentEnvironment()["COLORFGBG"],
        trace: trace)
    }
    try await TerminalSession.withApplicationTerminal(configuration: configuration) {
      try await loop($0)
    }
  }

  /// Steps `app` through `session`'s events until it finishes or the input ends.
  ///
  /// Each step takes one event and every event already queued behind it, and draws one
  /// frame for them all, so input that arrives faster than frames reach the terminal (a
  /// held key over a slow link) is caught up in the next frame rather than queueing a
  /// frame per event, and the screen stops when the input does.
  ///
  /// The style roles start from what the session learned when it opened: an `.active`
  /// session has probed the terminal's colours by then, and a `.passive` or `.disabled` one
  /// sends no query, so its roles resolve from the colour depth alone.
  static func drive<App: Application>(
    _ app: App,
    in session: TerminalSession,
    colorFGBG: String?,
    trace: TraceWriter? = nil
  ) async throws {
    var onRecord: (@MainActor (TraceRecord) -> Void)?
    if let trace {
      onRecord = { trace.append($0) }
    }
    let origin = ContinuousClock.now
    let driver = Driver(
      app: app, size: try await session.size, session: session,
      colorInputs: await Driver<App>.colorInputs(of: session, colorFGBG: colorFGBG),
      colorFGBG: colorFGBG, onRecord: onRecord
    )
    try await driver.start()
    guard !driver.isFinished else {
      return
    }
    // Each event carries the time the session read it, so clicks that waited behind a slow
    // step keep the interval between them.
    while let timed = await session.nextTimedEvent() {
      let queued = await session.takeQueuedEvents()
      try await driver.step(
        timed.event, at: origin.duration(to: timed.arrival), queued: queued.map(\.event),
        queuedAt: queued.map { origin.duration(to: $0.arrival) })
      if driver.isFinished {
        return
      }
    }
  }
}
