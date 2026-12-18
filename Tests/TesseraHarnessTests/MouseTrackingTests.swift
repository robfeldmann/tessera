import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminal
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalTestSupport
import Testing

@testable import TesseraHarness

/// A view that asks for the wheel, or for every movement.
private struct Wheel: DescribedView {
  var interest: PointerInterest = .wheel

  var viewDescription: ViewDescription {
    ViewDescription(role: "wheel", label: "wheel")
  }

  var pointerInterest: PointerInterest {
    interest
  }

  var body: some View {
    Text("wheel")
  }
}

/// An app that shows a view asking for the wheel while `w` has been pressed an odd number
/// of times, and asks for motion as well once `m` has been pressed.
private final class WheelApp: Application {
  var showsWheel = false
  var wantsMotion = false

  var body: some View {
    VStack(spacing: 0) {
      Text("wheel app")
      if showsWheel {
        Wheel(interest: wantsMotion ? [.wheel, .motion] : .wheel)
      }
    }
  }

  func apply(_ event: InputEvent) {
    switch event {
    case .key(let key) where key.code == .character("w"):
      showsWheel.toggle()
    case .key(let key) where key.code == .character("m"):
      wantsMotion = true
    default:
      break
    }
  }
}

/// A view that takes presses and records the click count of each.
private struct Clicker: DescribedView {
  let app: ClickApp

  var viewDescription: ViewDescription {
    ViewDescription(role: "clicker", label: "clicker")
  }

  var pointerInterest: PointerInterest {
    .presses
  }

  var body: some View {
    Text("clicker")
  }

  func describedEvent(for pointer: PointerEvent) -> DescribedEvent? {
    guard case .press = pointer.kind else {
      return nil
    }
    return DescribedEvent(name: "press", value: .integer(pointer.clickCount))
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard case .integer(let count) = event.value else {
      return .ignored
    }
    app.clickCounts.append(count)
    return .handled
  }
}

/// An app showing a view that records the click count of every press it takes.
private final class ClickApp: Application {
  var clickCounts: [Int] = []

  var body: some View {
    Clicker(app: self)
  }

  func apply(_ event: InputEvent) {}
}

/// The mouse tracking requests among `bytes`, in order.
private func trackingRequests(in bytes: [UInt8]) -> [String] {
  let text = String(bytes: bytes, encoding: .utf8) ?? ""
  let modes = ["?1000", "?1002", "?1003", "?1006"]
  var found: [String] = []
  var rest = Substring(text)
  while let escape = rest.firstRange(of: "\u{1B}[?") {
    rest = rest[escape.upperBound...]
    let digits = rest.prefix { $0.isNumber || $0 == ";" }
    let tail = rest.dropFirst(digits.count).first
    if let tail, tail == "h" || tail == "l", modes.contains("?\(digits)") {
      found.append("?\(digits)\(tail)")
    }
  }
  return found
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct MouseTrackingTests {
  private static let size = TerminalSize(columns: 20, rows: 3)

  /// Runs `WheelApp` over an in-memory terminal configured with `tracking` and sends
  /// `keys`, and answers the tracking requests the terminal received while the session
  /// opened and the driver started, then during each key's step, then as it closed.
  private func requests(
    configured tracking: MouseTrackingMode, keys: [Character]
  ) async throws -> [[String]] {
    let device = InMemoryTerminalDevice(
      size: Self.size, cellPixelSize: nil, inputBytes: [], keepsInputOpen: true)
    let configuration = TerminalApplicationConfiguration(
      enableBracketedPaste: false, enableFocusEvents: false, mouseTracking: tracking,
      synchronizedOutput: .disabled, colorCapability: .force(.noColor))
    var steps: [[String]] = []
    var seen = 0
    let take: @MainActor () async -> Void = {
      let bytes = await device.bytes
      steps.append(trackingRequests(in: Array(bytes[seen...])))
      seen = bytes.count
    }
    let scope: @MainActor (TerminalSession) async throws -> Void = { session in
      let driver = Driver(app: WheelApp(), size: Self.size, session: session)
      try await driver.start()
      await take()
      for key in keys {
        try await driver.step(.key(Key(code: .character(key))))
        await take()
      }
    }
    try await InMemoryTerminalSession(device: device).withApplicationTerminal(
      configuration: configuration
    ) { session in
      try await scope(session)
      await device.closeInput()
    }
    await take()
    return steps
  }

  @Test
  func `tracking turns on when a view asks for the pointer and off when it goes`()
    async throws
  {
    let requests = try await requests(configured: .disabled, keys: ["x", "w", "x", "w"])

    #expect(
      requests == [
        [], [], ["?1002h", "?1006h"], [], ["?1003l", "?1002l", "?1006l"], [],
      ])
  }

  @Test
  func `a view that asks for motion gets every movement until it goes`() async throws {
    let requests = try await requests(configured: .disabled, keys: ["w", "m", "w"])

    #expect(
      requests == [
        [], ["?1002h", "?1006h"],
        ["?1003l", "?1002l", "?1006l", "?1003h", "?1006h"],
        ["?1003l", "?1002l", "?1006l"], [],
      ])
  }

  @Test
  func `an app that asks for no pointer input keeps the tracking it was configured with`()
    async throws
  {
    let requests = try await requests(configured: .buttonEvents, keys: ["w", "w"])

    #expect(
      requests == [["?1002h", "?1006h"], [], [], ["?1003l", "?1002l", "?1006l"]])
  }

  @Test
  func `presses on one cell count up only with the times the host gives them`()
    async throws
  {
    let device = InMemoryTerminalDevice(
      size: Self.size, cellPixelSize: nil, inputBytes: [], keepsInputOpen: true)
    let configuration = TerminalApplicationConfiguration(
      synchronizedOutput: .disabled, colorCapability: .force(.noColor))
    let app = ClickApp()
    let press = InputEvent.mouse(
      MouseEvent(kind: .press(.left), position: TerminalPosition(column: 1, row: 0)))
    let release = InputEvent.mouse(
      MouseEvent(kind: .release(.left), position: TerminalPosition(column: 1, row: 0)))
    let scope: @MainActor (TerminalSession) async throws -> Void = { session in
      let driver = Driver(app: app, size: Self.size, session: session)
      try await driver.start()
      try await driver.step(press, queued: [release, press, release, press])
      try await driver.step(
        press, at: .seconds(10), queued: [release, press, release, press],
        queuedAt: [
          .seconds(10), .milliseconds(10_100), .milliseconds(10_100), .seconds(11),
        ])
    }
    try await InMemoryTerminalSession(device: device).withApplicationTerminal(
      configuration: configuration
    ) { session in
      try await scope(session)
      await device.closeInput()
    }

    #expect(app.clickCounts == [1, 1, 1, 1, 2, 1])
  }

  @Test
  func `a pointer step's trace record says which view took the press, and how`()
    async throws
  {
    let device = InMemoryTerminalDevice(
      size: Self.size, cellPixelSize: nil, inputBytes: [], keepsInputOpen: true)
    let configuration = TerminalApplicationConfiguration(
      synchronizedOutput: .disabled, colorCapability: .force(.noColor))
    var records: [TraceRecord] = []
    let scope: @MainActor (TerminalSession) async throws -> Void = { session in
      let driver = Driver(app: ClickApp(), size: Self.size, session: session) {
        records.append($0)
      }
      try await driver.start()
      try await driver.step(
        .mouse(
          MouseEvent(kind: .press(.left), position: TerminalPosition(column: 1, row: 0))),
        queued: [
          .mouse(
            MouseEvent(kind: .press(.left), position: TerminalPosition(column: 1, row: 2))
          )
        ])
    }
    try await InMemoryTerminalSession(device: device).withApplicationTerminal(
      configuration: configuration
    ) { session in
      try await scope(session)
      await device.closeInput()
    }

    let dispatches = records.last?.dispatch ?? []
    #expect(
      dispatches.map(\.event) == [
        "mouse press left 1,0 (not replayable)", "mouse press left 1,2 (not replayable)",
      ])
    #expect(dispatches.map(\.stage) == ["hit", nil])
    #expect(dispatches.map(\.handledBy) == ["root/index(0)", nil])
    #expect(dispatches.map(\.described) == ["press 1", nil])
  }
}
