import CustomDump
import Synchronization
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminal
import TesseraTerminalCore
import TesseraTerminalIO
import TesseraTerminalInMemory
import TesseraTerminalInput
@_spi(Kinds) import TesseraWidgets
import Testing

@testable import TesseraHarness

/// What is open over the page of the program under test.
enum PauseLayer: CaseIterable, Sendable {
  case confirm
  case dialog
  case menu
}

/// Which Ctrl-Z pauses a program that a driver runs for a host that can pause, and what the
/// program and the screen see of it.
@MainActor
struct PauseTests {
  /// A terminal whose program can be stopped, which counts the stops.
  private final class PausableTerminal: Sendable {
    let device: InMemoryTerminalDevice
    let suspends = Mutex(0)

    /// A terminal that sends `input` and then nothing more.
    init(input: String = "") {
      device = InMemoryTerminalDevice(
        size: TerminalSize(columns: 40, rows: 8), inputBytes: Array(input.utf8))
    }
  }

  private static let suspend = InputEvent.key(suspendKey())

  nonisolated private static func suspendKey(
    _ modifiers: Modifiers = .control, kind: KeyEventKind = .press
  ) -> Key {
    Key(code: .character("z"), modifiers: modifiers, kind: kind)
  }

  @Test(arguments: [
    suspendKey(), suspendKey([.control, .capsLock]), suspendKey([.control, .numLock]),
  ])
  func `a press of control z nothing takes pauses, after the program has seen it`(
    key: Key
  ) async throws {
    let app = PausedApp()
    try await withDriver(of: app) { driver, _ in
      try await driver.step(.key(key))

      #expect(driver.isPauseRequested)
      expectNoDifference(app.applied, [Self.suspendKey()])
    }
  }

  @Test(arguments: [
    suspendKey(kind: .release), suspendKey(kind: .repeat),
    suspendKey([.control, .shift]),
    suspendKey([.control, .alt]), suspendKey([]),
    Key(code: .character("c"), modifiers: .control),
  ])
  func `no other key pauses`(key: Key) async throws {
    try await withDriver(of: PausedApp()) { driver, _ in
      try await driver.step(.key(key))

      #expect(!driver.isPauseRequested)
    }
  }

  @Test(arguments: PauseLayer.allCases)
  func `control z over a layer that takes the keys pauses and leaves the layer open`(
    layer: PauseLayer
  ) async throws {
    let app = PausedApp(layer: layer)
    try await withDriver(of: app) { driver, _ in
      try await driver.step(Self.suspend)

      #expect(driver.isPauseRequested)
      expectNoDifference(app.layer, layer)
      expectNoDifference(app.applied, [])
    }
  }

  @Test(arguments: [true, false], [nil] + PauseLayer.allCases)
  func `a binding for control z keeps it, enabled or not, under a layer or not`(
    isEnabled: Bool, layer: PauseLayer?
  ) async throws {
    let app = PausedApp(layer: layer, binding: isEnabled ? .enabled : .disabled)
    try await withDriver(of: app) { driver, _ in
      try await driver.step(Self.suspend)

      #expect(!driver.isPauseRequested)
      expectNoDifference(app.taken, isEnabled && layer == nil ? 1 : 0)
    }
  }

  @Test
  func `a disabled button keeps the control z it shows`() async throws {
    let app = PausedApp(binding: .disabledButton)
    try await withDriver(of: app) { driver, _ in
      try await driver.step(Self.suspend)

      #expect(!driver.isPauseRequested)
      expectNoDifference(app.taken, 0)
    }
  }

  @Test
  func `a binding in a dialog keeps control z`() async throws {
    let app = PausedApp(layer: .dialog, binding: .disabledInDialog)
    try await withDriver(of: app) { driver, _ in
      try await driver.step(Self.suspend)

      #expect(!driver.isPauseRequested)
    }
  }

  @Test
  func `a binding for control shift z leaves control z to pause`() async throws {
    let app = PausedApp(binding: .shifted)
    try await withDriver(of: app) { driver, _ in
      try await driver.step(.key(Self.suspendKey([.control, .shift])))
      #expect(!driver.isPauseRequested)
      expectNoDifference(app.taken, 1)

      try await driver.step(Self.suspend)
      #expect(driver.isPauseRequested)
      expectNoDifference(app.taken, 1)
    }
  }

  /// One reply that changes no colour, and one that does.
  @Test(arguments: ["\u{1B}[?62c", "\u{1B}]11;rgb:11/22/33\u{1B}\\"])
  func `a live run pauses on a control z that arrives with a reply`(
    reply: String
  ) async throws {
    let app = PausedApp()
    let terminal = PausableTerminal(input: reply + "\u{1A}")
    let run: @MainActor (TerminalSession) async throws -> Void = { session in
      _ = try await LiveHost.drive(app, in: session, colorFGBG: nil)
    }

    try await withSession(on: terminal) { session in
      try await run(session)
    }

    expectNoDifference(app.applied, [Self.suspendKey()])
    expectNoDifference(terminal.suspends.withLock(\.self), 1)
  }

  @Test
  func `a program that finishes on control z is not paused`() async throws {
    let app = PausedApp(finishesOnKey: true)
    try await withDriver(of: app) { driver, _ in
      try await driver.step(Self.suspend)

      #expect(driver.isFinished)
      #expect(!driver.isPauseRequested)
    }
  }

  @Test
  func `a driver not told to pause takes control z as any key`() async throws {
    let app = PausedApp()
    try await withDriver(of: app, pausesOnSuspendKey: false) { driver, _ in
      try await driver.step(Self.suspend, queued: [.key(Key(code: .enter))])

      #expect(!driver.isPauseRequested)
      expectNoDifference(app.applied, [Self.suspendKey(), Key(code: .enter)])
    }
  }

  @Test
  func `the events queued behind control z are neither applied nor recorded`()
    async throws
  {
    let app = PausedApp()
    var records: [TraceRecord] = []
    let record: @MainActor (TraceRecord) -> Void = { records.append($0) }
    let letter = Key(code: .character("x"))
    try await withDriver(of: app, onRecord: record) { driver, _ in
      try await driver.step(
        .key(letter), queued: [Self.suspend, .key(Key(code: .enter))])

      #expect(driver.isPauseRequested)
      expectNoDifference(app.applied, [letter, Self.suspendKey()])
      expectNoDifference(records.count, 2)
      expectNoDifference(records.last?.queued ?? [], [TraceEvent(Self.suspend)])
    }
  }

  @Test
  func `a pause draws the whole screen again and is no step`() async throws {
    let app = PausedApp()
    var records: [TraceRecord] = []
    let record: @MainActor (TraceRecord) -> Void = { records.append($0) }
    try await withDriver(of: app, onRecord: record) { driver, terminal in
      try await driver.step(Self.suspend)
      let count = records.count
      let start = await terminal.device.bytes.count

      try await driver.pause()

      #expect(!driver.isPauseRequested)
      expectNoDifference(terminal.suspends.withLock(\.self), 1)
      let bytes = Array(await terminal.device.bytes.dropFirst(start))
      #expect(text(bytes).contains("applied 1"))
      expectNoDifference(records.count, count)

      // The bytes of the frame are no part of the next step's cost.
      try await driver.step(.key(Key(code: .function(5))))
      #expect(try #require(records.last?.cost).bytes < 40)
    }
  }

  @Test
  func `a size that changed during a pause reaches the program as a resize`()
    async throws
  {
    let app = PausedApp()
    var records: [TraceRecord] = []
    let record: @MainActor (TraceRecord) -> Void = { records.append($0) }
    try await withDriver(of: app, onRecord: record) { driver, terminal in
      try await driver.step(Self.suspend)
      let size = TerminalSize(columns: 30, rows: 6)
      await terminal.device.resize(to: size)

      try await driver.pause()

      expectNoDifference(driver.size, size)
      expectNoDifference(records.last?.event, TraceEvent(.resize(size)))
    }
  }

  private func text(_ bytes: [UInt8]) -> String {
    // swiftlint:disable:next optional_data_string_conversion
    String(decoding: bytes, as: UTF8.self)
  }

  /// Runs `scope` over a started driver of `app`.
  private func withDriver(
    of app: PausedApp, pausesOnSuspendKey: Bool = true,
    onRecord: (@MainActor (TraceRecord) -> Void)? = nil,
    _ scope:
      @escaping @MainActor (Driver<PausedApp>, PausableTerminal) async throws -> Void
  ) async throws {
    let terminal = PausableTerminal()
    // A session's scope hands on this function value, not the application.
    let run: @MainActor (TerminalSession) async throws -> Void = { session in
      let driver = Driver(
        app: app, size: try await session.size, session: session,
        pausesOnSuspendKey: pausesOnSuspendKey, onRecord: onRecord)
      try await driver.start()
      try await scope(driver, terminal)
    }
    try await withSession(on: terminal) { session in
      try await run(session)
    }
  }

  private func withSession(
    on terminal: PausableTerminal,
    _ scope: @escaping @Sendable (TerminalSession) async throws -> Void
  ) async throws {
    var device = await terminal.device.terminalDevice
    device.canSuspend = { true }
    device.suspend = { _, leaveModes in
      try await leaveModes()
      terminal.suspends.withLock { $0 += 1 }
    }
    try await TerminalSession.withApplicationTerminal(
      configuration: TerminalApplicationConfiguration(modes: [.rawMode, .altScreen]),
      io: PlatformIO(terminalDevice: device), environment: [:]
    ) { session in
      try await scope(session)
    }
  }
}

/// A line that counts the keys that reached the program, maybe with a binding for Ctrl-Z
/// and maybe under a layer that takes the keys.
@MainActor
private final class PausedApp: @MainActor Application {
  enum Binding {
    case disabled
    case disabledButton
    case disabledInDialog
    case enabled
    case none
    case shifted
  }

  private(set) var applied: [Key] = []
  private(set) var isFinished = false
  private(set) var layer: PauseLayer?
  private(set) var taken = 0
  private let finishesOnKey: Bool
  private let binding: Binding

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      if binding == .enabled || binding == .disabled {
        line.keyBinding("ctrl", "z", label: "count", isEnabled: binding == .enabled) {
          self.taken += 1
        }
      } else if binding == .shifted {
        line.keyBinding("ctrl", "shift", "z", label: "count") { self.taken += 1 }
      } else if binding == .disabledButton {
        line
        Button("Undo") { self.taken += 1 }.keyboardShortcut("ctrl", "z").disabled()
      } else {
        line
      }
      switch layer {
      case .confirm:
        Confirm("Delete it?", action: "Delete") {}.onCancel { self.layer = nil }
      case .menu:
        Menu("More", items: [MenuItem(act: "one"), MenuItem(act: "two")]).open().onToggle
        { _ in self.layer = nil }
      case .dialog, nil:
        EmptyView()
      }
    }
    .overlay {
      if layer == .dialog {
        Overlay("Rename") {
          if binding == .disabledInDialog {
            TextRows("Rename it?")
              .keyBinding("ctrl", "z", label: "count", isEnabled: false) {}
          } else {
            TextRows("Rename it?")
          }
        } end: {
        } foot: {
        }
        .modal()
        .onDismiss { self.layer = nil }
      }
    }
  }

  private var line: some View {
    TextRows("applied \(applied.count)")
  }

  init(layer: PauseLayer? = nil, binding: Binding = .none, finishesOnKey: Bool = false) {
    self.layer = layer
    self.binding = binding
    self.finishesOnKey = finishesOnKey
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event {
      applied.append(key)
      isFinished = finishesOnKey
    }
  }
}
