import CustomDump
import Synchronization
import TesseraTerminalBuffer
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraTerminalTestSupport
import Testing

@testable import TesseraTerminal
@testable import TesseraTerminalIO

/// What a session does with its writes and its input while the shell has the terminal.
struct TerminalSessionSuspendTests {
  /// A call that writes to the terminal.
  enum Writer: CaseIterable, Sendable {
    case clipboard
    case deleteImages
    case draw
    case image
    case mouseTracking
    case probe
  }

  /// A terminal whose program can be stopped, and what happens while it is.
  private final class StoppableTerminal: Sendable {
    let device = InMemoryTerminalDevice(size: TerminalSize(columns: 8, rows: 2))
    let whileStopped = Mutex<@Sendable () async -> Void> {}
    let input = AsyncStream.makeStream(of: [UInt8].self)

    var terminalDevice: TerminalDevice {
      get async {
        var terminal = await device.terminalDevice
        terminal.bytes = { self.input.stream }
        terminal.canSuspend = { true }
        terminal.suspend = { _, leaveModes in
          try await leaveModes()
          await self.whileStopped.withLock(\.self)()
        }
        return terminal
      }
    }

    /// How many rounds of queries the session has asked, each closed by one DA1.
    var queryRounds: Int {
      get async {
        await device.bytes.split(
          separator: Array("\u{1B}[c".utf8), omittingEmptySubsequences: false
        )
        .count - 1
      }
    }
  }

  @Test(.timeLimit(.minutes(1)), arguments: Writer.allCases)
  func `a write asked for while the program is stopped waits until it is back`(
    writer: Writer
  ) async throws {
    let terminal = StoppableTerminal()
    try await withSession(on: terminal) { session in
      let writing = Mutex<Task<Void, any Error>?>(nil)
      terminal.whileStopped.withLock {
        $0 = {
          let before = await terminal.device.bytes
          writing.withLock { $0 = Task { try await writer.write(to: session) } }
          await waitUntil("the write waits") {
            let modes = await session.queuedModeSetterCount
            let rounds = await session.queuedProbeRoundCount
            return await modes + rounds + session.queuedDrawCount == 1
          }
          let after = await terminal.device.bytes
          expectNoDifference(after, before)
        }
      }

      #expect(try await session.suspend())

      let write = writing.withLock(\.self)
      try await #require(write).value
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func `the draw after a suspend repaints the whole screen`() async throws {
    let terminal = StoppableTerminal()
    try await withSession(on: terminal) { session in
      try await session.draw {
        $0.write("hello", at: TerminalPosition(column: 0, row: 0))
      }

      #expect(try await session.suspend())
      let start = await terminal.device.bytes.count
      try await session.draw {
        $0.write("hello", at: TerminalPosition(column: 0, row: 0))
      }

      let bytes = await Array(terminal.device.bytes.dropFirst(start))
      #expect(String(bytes: bytes, encoding: .utf8)?.contains("hello") == true)
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func `the input from before a suspend's end is dropped`() async throws {
    let terminal = StoppableTerminal()
    try await withSession(on: terminal) { session in
      // The report after the key shows that the session has read both.
      terminal.whileStopped.withLock {
        $0 = {
          terminal.input.continuation.yield(Array("x\u{1B}]11;rgb:11/22/33\u{1B}\\".utf8))
          await waitUntil("the input is read") {
            await session.capabilities.colorReport.background != nil
          }
        }
      }

      #expect(try await session.suspend())
      terminal.input.continuation.yield(Array("y".utf8))

      let event = try await session.nextEvent()
      expectNoDifference(event, .key(Key(code: .character("y"))))
    }
  }

  /// The shell would read the replies, and the rounds after `fg` would wait for them.
  @Test(.timeLimit(.minutes(1)))
  func `a suspend waits for the replies to the queries already asked`() async throws {
    let terminal = StoppableTerminal()
    // Longer than the test may take, so that only replies end a round.
    try await withSession(on: terminal, activeProbeTimeout: .seconds(600)) { session in
      let answered = Mutex(0)
      let answer: @Sendable () async -> Void = {
        let count = answered.withLock(\.self)
        await waitUntil("round \(count + 1) is asked") {
          await terminal.queryRounds == count + 1
        }
        answered.withLock { $0 += 1 }
        terminal.input.continuation.yield(Array("\u{1B}[?62c".utf8))
      }
      terminal.whileStopped.withLock {
        $0 = {
          let asked = await terminal.queryRounds
          expectNoDifference(asked, answered.withLock(\.self))
        }
      }

      async let probe = session.queryPrivateModeStatuses()
      await waitUntil("the first round is asked") { await terminal.queryRounds == 1 }
      async let suspended = session.suspend()
      await waitUntil("the suspend waits") { await session.queuedProbeRoundCount == 1 }
      for _ in 0..<4 {
        await answer()
      }
      _ = try await probe
      #expect(try await suspended)

      async let colors: Void = session.resumeAfterSuspend()
      await answer()
      try await colors
    }
  }

  @Test
  func `a terminal that cannot stop its program is left alone`() async throws {
    let device = InMemoryTerminalDevice(size: TerminalSize(columns: 8, rows: 2))
    let io = PlatformIO(terminalDevice: await device.terminalDevice)
    try await TerminalSession.withApplicationTerminal(
      configuration: .default, io: io, environment: [:]
    ) { session in
      let before = await device.events

      let isSuspended = try await session.suspend()
      #expect(!isSuspended)

      let after = await device.events
      expectNoDifference(after, before)
    }
  }

  /// A terminal answers a query after all it sent before, so what it sent for keys under
  /// the Kitty protocol has arrived once the answer to a query behind the pop has.
  @Test(.timeLimit(.minutes(1)), arguments: [true, false])
  func `input is dropped at a suspend and at the end if the terminal has answered`(
    answersQueries: Bool
  ) async throws {
    let device = InMemoryTerminalDevice(
      size: TerminalSize(columns: 8, rows: 2), cellPixelSize: nil, inputBytes: [],
      keepsInputOpen: true
    ) { bytes in
      let asksAttributes = bytes.suffix(3).elementsEqual("\u{1B}[c".utf8)
      return answersQueries && asksAttributes ? Array("\u{1B}[?62c".utf8) : []
    }
    let drops = Mutex<[Int]>([])
    let stops = Mutex<[Int?]>([])
    var terminal = await device.terminalDevice
    terminal.canSuspend = { true }
    terminal.dropInput = { answers, ask in
      let events = await device.events
      #expect(!events.contains(.exitRawMode))
      try await ask()
      drops.withLock { $0.append(answers) }
    }
    terminal.suspend = { answers, leaveModes in
      try await leaveModes()
      stops.withLock { $0.append(answers) }
    }

    try await TerminalSession.withApplicationTerminal(
      configuration: TerminalApplicationConfiguration(
        activeProbeTimeout: answersQueries ? .seconds(30) : .milliseconds(20),
        capabilityDetection: .active, keyboardProtocol: .kittyRequired),
      io: PlatformIO(terminalDevice: terminal), environment: [:]
    ) { session in
      let suspended = try await session.suspend()
      #expect(suspended)
    }

    let written = await device.bytes
    let output = try #require(String(bytes: written, encoding: .utf8))
    // What follows each pop of the Kitty flags: one at the suspend, one at the end.
    let afterPops = output.components(separatedBy: "\u{1B}[<u").dropFirst()
    expectNoDifference(
      afterPops.map { $0.contains("\u{1B}[c") }, [answersQueries, answersQueries])
    expectNoDifference(drops.withLock(\.self), answersQueries ? [1] : [])
    expectNoDifference(stops.withLock(\.self), [answersQueries ? 1 : nil])
  }

  @Test
  func `a stop that fails ends the scope with its error and the modes off`() async throws
  {
    let device = InMemoryTerminalDevice(size: TerminalSize(columns: 8, rows: 2))
    var terminal = await device.terminalDevice
    terminal.canSuspend = { true }
    terminal.suspend = { _, _ in throw StopFailure() }

    await #expect(throws: StopFailure.self) {
      try await TerminalSession.withApplicationTerminal(
        configuration: .default, io: PlatformIO(terminalDevice: terminal),
        environment: [:]
      ) { session in
        _ = try await session.suspend()
      }
    }

    let events = await device.events
    expectNoDifference(events.filter { $0 == .exitRawMode }.count, 1)
    expectNoDifference(events.filter { $0 == .enterRawMode }.count, 1)
  }

  private func withSession(
    on terminal: StoppableTerminal,
    activeProbeTimeout: Duration = .seconds(1),
    _ body: @escaping @Sendable (TerminalSession) async throws -> Void
  ) async throws {
    try await TerminalSession.withApplicationTerminal(
      configuration: TerminalApplicationConfiguration(
        activeProbeTimeout: activeProbeTimeout, clipboardWriting: .enabled(.default)),
      io: PlatformIO(terminalDevice: await terminal.terminalDevice), environment: [:]
    ) { session in
      try await body(session)
    }
  }
}

private struct StopFailure: Error {}

extension TerminalSessionSuspendTests.Writer {
  fileprivate func write(to session: TerminalSession) async throws {
    let image = KittyImageID(rawValue: 7)
    switch self {
    case .clipboard:
      _ = try await session.copyToClipboard("text", intent: .userInitiated)
    case .deleteImages:
      try await session.deleteImages(.image(image))
    case .draw:
      try await session.draw { $0.write("x", at: TerminalPosition(column: 0, row: 0)) }
    case .image:
      try await session.transmitImage(
        KittyGraphicsTransmission(id: image, format: .png, data: [0x48]))
    case .mouseTracking:
      try await session.setMouseTracking(.anyEvent)
    case .probe:
      _ = try await session.queryPrivateModeStatuses()
    }
  }
}
