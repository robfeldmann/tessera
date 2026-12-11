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
      // The colour round fills the session's colour report, which the style roles resolve
      // from before the first frame.
      try await session.queryActiveCapabilities()
      let colorFGBG = TerminalCapabilityDetector.currentEnvironment()["COLORFGBG"]
      let driver = Driver(
        app: app, size: try await session.size, session: session,
        colorInputs: await Driver<App>.colorInputs(of: session, colorFGBG: colorFGBG),
        colorFGBG: colorFGBG
      ) { trace?.append($0) }
      try await driver.start()
      guard !driver.isFinished else {
        return
      }
      for await event in session.events {
        try await driver.step(event)
        if driver.isFinished {
          return
        }
      }
    }
    try await TerminalSession.withApplicationTerminal(configuration: configuration) {
      try await loop($0)
    }
  }
}
