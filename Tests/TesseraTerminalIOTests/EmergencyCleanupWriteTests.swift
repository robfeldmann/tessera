#if os(macOS) || os(Linux)
  import CustomDump
  import TesseraTerminalANSI
  import TesseraTerminalTestSupport
  import Testing

  @testable import TesseraTerminalIO

  /// How a program ends while its frame is half written.
  enum ProgramEnd: Codable, Sendable {
    case exit
    case terminationSignal
  }

  @Suite(.serialized, .timeLimit(.minutes(1)))
  struct EmergencyCleanupWriteTests {
    @Test(arguments: [ProgramEnd.terminationSignal, .exit])
    func `a program that ends with a frame half written writes nothing after its restore`(
      end: ProgramEnd
    ) async throws {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      let terminal = Task {
        try await playStalledTerminal(pty, ending: end, readingAgainAfter: .zero)
      }

      await #expect(
        processExitsWith: end == .exit ? .exitCode(3) : .signal(SIGTERM)
      ) { [path = pty.path as String, end = end as ProgramEnd] in
        try await drawToStalledTerminal(at: path, endingBy: end)
      }
      terminal.cancel()
      let output = try await terminal.value

      expectNoDifference(Array(output.suffix(restored.count)), restored)
      #expect(output.count < frameFill)
    }

    @Test
    func `a terminal that reads again after the restore gave up is restored once`()
      async throws
    {
      let pty = try PTYFixture()
      defer { pty.closeAll() }
      // Longer than the second without progress after which the restore gives up.
      let terminal = Task {
        try await playStalledTerminal(
          pty, ending: .terminationSignal, readingAgainAfter: .seconds(2))
      }

      await #expect(processExitsWith: .signal(SIGTERM)) { [path = pty.path as String] in
        try await drawToStalledTerminal(at: path, endingBy: .terminationSignal)
      }
      terminal.cancel()
      let output = try await terminal.value

      expectNoDifference(Array(output.suffix(restored.count)), restored)
      let leaveAlternateScreen = Array("\u{1B}[?1049l".utf8)
      #expect(output.split(separator: leaveAlternateScreen).count == 2)
    }
  }

  /// The end of the restore: leave the alternate screen, show the cursor, and end
  /// synchronized output. A frame's rest would follow it.
  private let restored = Array("\u{1B}[?1049l\u{1B}[?25h\u{1B}[?2026l".utf8)

  /// More than a terminal holds unread, so a write of it stalls part way.
  private let frameFill = 4_000_000

  /// Takes the terminal, starts a frame that the terminal does not read to its end, and
  /// ends the program while the rest still waits to be written.
  private func drawToStalledTerminal(at path: String, endingBy end: ProgramEnd)
    async throws
  {
    try PTYFixture.adopt(path: path)
    let io = try PlatformIO(handles: PlatformHandles.standard())
    try await ModeLifecycle(io: io).enter([.rawMode, .altScreen])
    await io.write(ControlSequence.enterSynchronizedOutput.bytes)
    await io.write(ControlSequence.setForeground(.indexed(1)).bytes)
    await io.write([UInt8](repeating: UInt8(ascii: "x"), count: frameFill))
    await io.write(ControlSequence.cursorVisible(false).bytes)
    await io.write(ControlSequence.exitSynchronizedOutput.bytes)
    let frame = Task { try await io.flush() }
    if end == .exit {
      for await event in io.events {
        if case .key = event {
          break
        }
      }
      await MainActor.run(resultType: Void.self) { exit(3) }
    }
    try await frame.value
    // The signal ends the program before this does.
    try await Task.sleep(for: .seconds(60))
  }

  /// Plays a terminal that stops reading inside the program's frame, has the program end,
  /// and reads again `pause` later. Returns what the program wrote once this task is
  /// cancelled.
  private func playStalledTerminal(
    _ pty: PTYFixture,
    ending end: ProgramEnd,
    readingAgainAfter pause: Duration
  ) async throws -> [UInt8] {
    let deadline = ContinuousClock.now + .seconds(30)
    let frameStart = ControlSequence.enterSynchronizedOutput.bytes
    var output: [UInt8] = []
    while !output.contains(frameStart), ContinuousClock.now < deadline {
      output += try pty.readAvailable()
      try await Task.sleep(for: .milliseconds(1))
    }
    // Long enough for the program to fill the terminal and wait on it.
    try await Task.sleep(for: .milliseconds(200))

    let group = pty.foregroundProcessGroup
    try #require(group > 1 && group != getpgrp())
    switch end {
    case .exit:
      try pty.send(Array("q".utf8))

    case .terminationSignal:
      try #require(kill(-group, SIGTERM) == 0)
    }
    try await Task.sleep(for: pause)

    while !Task.isCancelled {
      output += try pty.readAvailable()
      if ContinuousClock.now >= deadline {
        pty.endProgram()
      }
      try? await Task.sleep(for: .milliseconds(1))
    }
    return output + (try pty.readAvailable())
  }
#endif
