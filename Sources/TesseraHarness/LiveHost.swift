import TesseraCore
import TesseraRuntime
import TesseraTerminal

/// Runs an application in the terminal this process is attached to.
///
/// The live host opens a session over the real terminal device and steps the application
/// through the same ``Driver`` as the headless host. It returns when the application reports
/// `isFinished`, when the terminal's input ends, or when the user presses Ctrl-C and no view
/// takes it.
///
/// Ctrl-C and Ctrl-Z reach the application as keys, so a view can take either, as selected
/// text takes Ctrl-C to copy. A Ctrl-Z that no view takes or owns pauses the program, as
/// it does one that leaves the key to its terminal: the shell has the terminal, and `fg`
/// brings the program back with its whole screen. It does nothing on Windows, or when no
/// shell watches the program, as when a terminal runs it in place of one. Ctrl-\ ends an
/// application that has stopped reading its input, whether the terminal device raises
/// `SIGQUIT` for it or the terminal sends it as a key.
@MainActor
enum LiveHost {
  /// Why an application stopped.
  enum Ending: Equatable, Sendable {
    /// The application reported `isFinished`, or the terminal's input ended.
    case finished
    /// The user pressed Ctrl-C, and no view took it.
    case interrupted
  }

  /// The longest one wait for input lasts, however far off the instant a view asks for.
  private static var longestSleep: Duration { .seconds(86_400) }

  /// Builds the application, opens the terminal, and runs until the application finishes.
  ///
  /// The factory runs once, on the main actor, before the terminal changes mode. When `trace`
  /// is given, the driver writes it one record per step, so the session can be replayed.
  /// When this returns, the terminal is as it was; ending the process as `.interrupted` says
  /// is the caller's part.
  static func run<App: Application>(
    make: @MainActor () -> App,
    configuration: TerminalApplicationConfiguration,
    trace: TraceWriter? = nil
  ) async throws -> Ending {
    let app = make()
    var configuration = configuration
    configuration.readsInterruptKeys = true

    // The session's scope hands this function value, not the generic driver, to the main
    // actor, so the application's conformance never crosses out of it.
    let loop: @MainActor (TerminalSession) async throws -> Ending = { session in
      let variables = TerminalCapabilityDetector.currentEnvironment()
      return try await drive(
        app, in: session,
        colorFGBG: variables["COLORFGBG"],
        reducesMotion: EnvironmentValues.reducesMotion(variables: variables),
        trace: trace)
    }
    return try await TerminalSession.withApplicationTerminal(configuration: configuration)
    {
      try await loop($0)
    }
  }

  /// Steps `app` through `session`'s events until it finishes, the input ends, or a Ctrl-C
  /// that no view took interrupts it, and returns which. A Ctrl-Z that no view took or
  /// declares pauses it, where the session can suspend.
  ///
  /// Each step takes one event and every event already queued behind it, and draws one
  /// frame for them all, so input that arrives faster than frames reach the terminal (a
  /// held key over a slow link) is caught up in the next frame rather than queueing a
  /// frame per event, and the screen stops when the input does.
  ///
  /// Between events it sleeps until the time a view in sight asks to be drawn at, and with
  /// no such view until the next event, so a screen on which nothing moves wakes for nothing.
  /// A wake that comes late draws once, at the present, and input that is waiting comes
  /// before a time that has passed. Code outside the views wakes it through the graph's
  /// ``WakeSignal``, from any thread, until this returns.
  ///
  /// The style roles start from what the session learned when it opened: an `.active`
  /// session has probed the terminal's colours by then, and a `.passive` or `.disabled` one
  /// sends no query, so its roles resolve from the colour depth alone.
  static func drive<App: Application>(
    _ app: App,
    in session: TerminalSession,
    colorFGBG: String?,
    reducesMotion: Bool = false,
    trace: TraceWriter? = nil
  ) async throws -> Ending {
    var onRecord: (@MainActor (TraceRecord) -> Void)?
    if let trace {
      onRecord = { trace.append($0) }
    }
    let clock = session.clock
    let origin = clock.now()
    var environment = EnvironmentValues()
    environment.reducesMotion = reducesMotion
    let driver = Driver(
      app: app, size: try await session.size, session: session, environment: environment,
      colorInputs: await Driver<App>.colorInputs(of: session, colorFGBG: colorFGBG),
      colorFGBG: colorFGBG, endsOnInterrupt: true,
      pausesOnSuspendKey: session.canSuspend, onRecord: onRecord
    )
    try await driver.start()
    guard !driver.isFinished else {
      return .finished
    }
    driver.graph.wakeSignal.setHandler {
      Task { await session.wake() }
    }
    defer { driver.graph.wakeSignal.setHandler(nil) }
    // Each event carries the time the session read it, so clicks that waited behind a slow
    // step keep the interval between them.
    while true {
      let tick = driver.nextTick
      // A view may ask for an instant past any a clock can sleep until.
      let wake = tick.map { tick in
        origin.advanced(by: min(tick, origin.duration(to: clock.now()) + longestSleep))
      }
      let next: TimedInputEvent
      switch await session.nextTimedEvent(until: wake) {
      case .element(let event):
        next = event
      case .finished:
        return .finished
      case .timedOut:
        // A sleep that stopped short of the instant leaves the views' clock where it is.
        let now = origin.duration(to: clock.now())
        guard let tick, now >= tick else {
          continue
        }
        try await driver.advance(to: now)
        if driver.isFinished {
          return .finished
        }
        continue
      case .woken:
        // An event since may have brought the views up to date already.
        if try await driver.answerWake(at: origin.duration(to: clock.now())),
          driver.isFinished
        {
          return .finished
        }
        continue
      }
      var batch = await session.takeQueuedEvents()
      batch.insert(next, at: 0)
      // A reply that brings no new colour or picture support would step the application for
      // nothing, and a trace that holds a reply cannot be replayed.
      if await driver.hasCurrentCapabilities() {
        batch.removeAll { $0.event.isTerminalReply }
      }
      guard let timed = batch.first else {
        continue
      }
      let queued = batch.dropFirst()
      try await driver.step(
        timed.event, at: origin.duration(to: timed.arrival), queued: queued.map(\.event),
        queuedAt: queued.map { origin.duration(to: $0.arrival) }, advancesClock: true)
      if driver.isPauseRequested {
        try await driver.pause { origin.duration(to: clock.now()) }
      }
      if driver.isInterrupted {
        return .interrupted
      }
      if driver.isFinished {
        return .finished
      }
    }
  }
}
