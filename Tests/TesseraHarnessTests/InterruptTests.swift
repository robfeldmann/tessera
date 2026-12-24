import CustomDump
import TesseraCore
import TesseraRuntime
import TesseraTerminal
import TesseraTerminalCore
import TesseraTerminalInMemory
import TesseraTerminalInput
@_spi(Kinds) import TesseraWidgets
import Testing

@testable import TesseraHarness

/// Which Ctrl-C ends a program that a driver runs to an end on it.
@MainActor
struct InterruptTests {
  private static let controlC = Key(code: .character("c"), modifiers: .control)
  private static let interrupt = InputEvent.key(controlC)
  /// Selects the first letter of the focused field.
  private static let selectFirst: [InputEvent] = [
    .key(Key(code: .home)), .key(Key(code: .right, modifiers: .shift)),
  ]

  @Test
  func `a queued control c nothing takes ends the program and the keys behind it stop`()
    async throws
  {
    let app = FieldApp()
    try await withDriver(of: app) { driver in
      try await driver.step(Self.selectFirst[0], queued: [Self.selectFirst[1]])
      // The first copies; typing then replaces the selection, so the second is untaken.
      try await driver.step(
        Self.interrupt,
        queued: [.key(Key(code: .character("x"))), Self.interrupt, .key(Key(code: .end))])

      #expect(driver.isInterrupted)
      expectNoDifference(app.text, "xbc")
      expectNoDifference(app.applied, [Self.interrupt])
    }
  }

  @Test
  func `a control c a view takes goes on whatever stands behind it`() async throws {
    let app = FieldApp()
    try await withDriver(of: app) { driver in
      try await driver.step(Self.selectFirst[0], queued: [Self.selectFirst[1]])
      try await driver.step(
        Self.interrupt, queued: [Self.interrupt, .key(Key(code: .character("x")))])

      #expect(!driver.isInterrupted)
      expectNoDifference(app.text, "xbc")
    }
  }

  @Test(arguments: [
    Key(code: .character("c"), modifiers: .control, kind: .release),
    Key(code: .character("c"), modifiers: .control, kind: .repeat),
    Key(code: .character("c"), modifiers: [.control, .shift]),
    Key(code: .character("z"), modifiers: .control),
  ])
  func `only a press of control c ends the program`(key: Key) async throws {
    let app = FieldApp()
    try await withDriver(of: app) { driver in
      try await driver.step(.key(key))
      #expect(!driver.isInterrupted)
    }
  }

  @Test
  func `a control c ends the program under caps lock`() async throws {
    try await withDriver(of: FieldApp()) { driver in
      try await driver.step(
        .key(Key(code: .character("c"), modifiers: [.control, .capsLock])))
      #expect(driver.isInterrupted)
    }
  }

  @Test
  func `a program that finishes on control c is not interrupted`() async throws {
    let app = FieldApp(finishesOnInterrupt: true)
    try await withDriver(of: app) { driver in
      try await driver.step(Self.interrupt)
      #expect(driver.isFinished)
      #expect(!driver.isInterrupted)
    }
  }

  @Test
  func `a driver not told to end on control c goes on`() async throws {
    let app = FieldApp()
    try await withDriver(of: app, endsOnInterrupt: false) { driver in
      try await driver.step(Self.interrupt, queued: [.key(Key(code: .character("x")))])
      #expect(!driver.isInterrupted)
      expectNoDifference(app.text, "abcx")
    }
  }

  @Test
  func `a control c ends the program over an open dialog, which keeps other keys`()
    async throws
  {
    let app = FieldApp(opensDialog: true)
    try await withDriver(of: app) { driver in
      try await driver.step(.key(Key(code: .character("z"), modifiers: .control)))
      #expect(!driver.isInterrupted)
      expectNoDifference(app.applied, [])
      try await driver.step(Self.interrupt)
      #expect(driver.isInterrupted)
      expectNoDifference(app.applied, [Self.interrupt])
    }
  }

  /// Runs `scope` over a started driver of `app`.
  private func withDriver(
    of app: FieldApp, endsOnInterrupt: Bool = true,
    _ scope: @escaping @MainActor (Driver<FieldApp>) async throws -> Void
  ) async throws {
    let size = TerminalSize(columns: 20, rows: 3)
    let device = InMemoryTerminalDevice(size: size)
    // The session's scope hands on this function value, not the application.
    let run: @MainActor (TerminalSession) async throws -> Void = { session in
      let driver = Driver(
        app: app, size: size, session: session, endsOnInterrupt: endsOnInterrupt)
      try await driver.start()
      try await scope(driver)
    }
    try await InMemoryTerminalSession(device: device).withApplicationTerminal(
      configuration: TerminalApplicationConfiguration(modes: [.rawMode, .altScreen])
    ) { session in
      try await run(session)
    }
  }
}

/// A field that holds `abc`, maybe under a dialog, and the events that reached the program.
@MainActor
private final class FieldApp: @MainActor Application {
  private(set) var applied: [InputEvent] = []
  private(set) var isFinished = false
  private(set) var text = "abc"
  private let finishesOnInterrupt: Bool
  private let opensDialog: Bool

  var body: some View {
    Input(Binding(get: { self.text }, set: { self.text = $0 }))
      .overlay {
        if opensDialog {
          Overlay("Rename") {
            TesseraCore.Text("Rename it?")
          } end: {
          } foot: {
          }
          .modal()
          .onClose {}
        }
      }
  }

  init(finishesOnInterrupt: Bool = false, opensDialog: Bool = false) {
    self.finishesOnInterrupt = finishesOnInterrupt
    self.opensDialog = opensDialog
  }

  func apply(_ event: InputEvent) {
    if case .key = event {
      applied.append(event)
      isFinished = finishesOnInterrupt
    }
  }
}
