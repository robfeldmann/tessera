#if os(Windows)

  import CustomDump
  import Foundation
  import TesseraTerminalCore
  import TesseraTerminalInput
  import Testing

  @testable import TesseraTerminalIO

  // Not serialized: the stubs ride the task-local `WindowsConsoleSystem.override`, the
  // handles are fake, and `PlatformIO(terminalDevice:)` injects `.disabled` cleanup, so no
  // test reaches the `tessera_cleanup_*` shim or a real console.
  @Suite
  struct WindowsInputLoopTests {
    @Test
    func `windows input loop yields bytes carried by queued key record`() async {
      let bytes = Array("é".utf8)
      let state = WindowsInputState(
        waitResults: [WindowsWaitStatus.object],
        peekResults: [.success([.key(0xE9)])],
        readConsoleResults: [.success([.key(0xE9)])]
      )
      let loop = WindowsInputLoop(
        inputHandle: 0x10, outputHandle: 0x20, system: state.system)
      var iterator = loop.bytes().makeAsyncIterator()

      let chunk = await iterator.next()

      expectNoDifference(chunk, bytes)
      expectNoDifference(state.readConsoleCounts, [1])
      expectNoDifference(state.readFileCallCount, 0)
    }

    @Test
    func `windows input loop joins a surrogate pair split across reads`() async {
      let state = WindowsInputState(
        waitResults: [
          WindowsWaitStatus.object, WindowsWaitStatus.object, WindowsWaitStatus.failed,
        ],
        peekResults: [.success([.key(0xD83D), .other]), .success([.key(0xDE00)])],
        readConsoleResults: [.success([.key(0xD83D), .other]), .success([.key(0xDE00)])]
      )
      let loop = WindowsInputLoop(
        inputHandle: 0x10, outputHandle: 0x20, system: state.system)
      var iterator = loop.bytes().makeAsyncIterator()

      let chunk = await iterator.next()
      let end = await iterator.next()

      expectNoDifference(chunk, Array("😀".utf8))
      expectNoDifference(end, nil)
    }

    @Test
    func `windows input loop says once that the input went idle and then waits long`()
      async
    {
      let state = WindowsInputState(
        waitResults: [
          WindowsWaitStatus.timeout, WindowsWaitStatus.object, WindowsWaitStatus.timeout,
          WindowsWaitStatus.timeout, WindowsWaitStatus.failed,
        ],
        peekResults: [.success([.key(0x1B)])],
        readConsoleResults: [.success([.key(0x1B)])]
      )
      let loop = WindowsInputLoop(
        inputHandle: 0x10, outputHandle: 0x20, system: state.system)
      var iterator = loop.bytes().makeAsyncIterator()

      let chunk = await iterator.next()
      let idle = await iterator.next()
      let end = await iterator.next()

      expectNoDifference(chunk, [0x1B])
      expectNoDifference(idle, [])
      expectNoDifference(end, nil)
      expectNoDifference(state.waitTimeouts, [1_000, 1_000, 25, 1_000, 1_000])
    }

    @Test
    func `windows input loop waits long once an unfinished paste counts as over`()
      async
    {
      let paste = Array("\u{1B}[200~cut".utf8)
      let pasteRecords = paste.map { WindowsInputRecord.key(UInt16($0)) }
      let keyRecords = [WindowsInputRecord.key(0x03)]
      let timeouts = Array(repeating: WindowsWaitStatus.timeout, count: 40)
      let state = WindowsInputState(
        waitResults: [WindowsWaitStatus.object] + timeouts
          + [
            WindowsWaitStatus.object, WindowsWaitStatus.timeout, WindowsWaitStatus.failed,
          ],
        peekResults: [.success(pasteRecords), .success(keyRecords)],
        readConsoleResults: [.success(pasteRecords), .success(keyRecords)]
      )
      let loop = WindowsInputLoop(
        inputHandle: 0x10, outputHandle: 0x20, system: state.system)

      // The empty chunks the loop sends are enough for the parser to let Ctrl-C through.
      var events: [InputEvent] = []
      var parser = InputParser()
      for await chunk in loop.bytes() {
        events +=
          chunk.isEmpty ? parser.flushPendingEscape() : parser.feed(contentsOf: chunk)
      }

      expectNoDifference(
        events,
        [.unknown(paste), .key(Key(code: .character("c"), modifiers: .control))])
      expectNoDifference(
        state.waitTimeouts,
        [1_000] + Array(repeating: 25, count: 40) + [1_000, 25, 1_000])
    }

    @Test
    func `windows input loop reports the window size for a resize record`() async {
      let size = TerminalSize(columns: 100, rows: 40)
      let state = WindowsInputState(
        waitResults: [WindowsWaitStatus.object, WindowsWaitStatus.failed],
        peekResults: [.success([.resize])],
        readConsoleResults: [.success([.resize])],
        windowSize: size
      )
      let loop = WindowsInputLoop(
        inputHandle: 0x10, outputHandle: 0x20, system: state.system)
      var iterator = loop.sizeChanges().makeAsyncIterator()

      let event = await iterator.next()
      let end = await iterator.next()

      expectNoDifference(event, size)
      expectNoDifference(end, nil)
    }

    @Test
    func `windows input loop drains non key records without reading bytes`() async {
      let size = TerminalSize(columns: 120, rows: 30)
      let state = WindowsInputState(
        waitResults: [WindowsWaitStatus.object, WindowsWaitStatus.failed],
        peekResults: [.success([.other, .resize])],
        readConsoleResults: [.success([.other, .resize])],
        windowSize: size
      )
      let loop = WindowsInputLoop(
        inputHandle: 0x10, outputHandle: 0x20, system: state.system)
      var iterator = loop.bytes().makeAsyncIterator()

      let end = await iterator.next()

      expectNoDifference(end, nil)
      expectNoDifference(state.readConsoleCounts, [2])
      expectNoDifference(state.readFileCallCount, 0)
    }

    @Test
    func `windows input loop delivers resize before key bytes in same batch`() async {
      let size = TerminalSize(columns: 90, rows: 24)
      let bytes = Array("q".utf8)
      let state = WindowsInputState(
        waitResults: [WindowsWaitStatus.object],
        peekResults: [.success([.resize, .key(0x71)])],
        readConsoleResults: [.success([.resize, .key(0x71)])],
        windowSize: size
      )
      let loop = WindowsInputLoop(
        inputHandle: 0x10, outputHandle: 0x20, system: state.system)
      let byteStream = loop.bytes()
      let sizeStream = loop.sizeChanges()

      async let observedResize = firstSize(from: sizeStream)
      async let observedChunk = firstBytes(from: byteStream)

      let resize = await observedResize
      let chunk = await observedChunk

      expectNoDifference(resize, size)
      expectNoDifference(chunk, bytes)
      expectNoDifference(state.readConsoleCounts, [2])
      expectNoDifference(state.readFileCallCount, 0)
    }

    @Test
    func `windows input loop finishes when peek fails`() async {
      let state = WindowsInputState(
        waitResults: [WindowsWaitStatus.object],
        peekResults: [
          .failure(.consoleOperationFailed(operation: .peekConsoleInput, errorCode: 123))
        ]
      )
      let loop = WindowsInputLoop(
        inputHandle: 0x10, outputHandle: 0x20, system: state.system)
      var iterator = loop.bytes().makeAsyncIterator()

      let end = await iterator.next()

      expectNoDifference(end, nil)
    }

    @Test
    func `windows input loop finishes when read console input fails`() async {
      let state = WindowsInputState(
        waitResults: [WindowsWaitStatus.object],
        peekResults: [.success([.key(0x61)])],
        readConsoleResults: [
          .failure(.consoleOperationFailed(operation: .readConsoleInput, errorCode: 995))
        ]
      )
      let loop = WindowsInputLoop(
        inputHandle: 0x10, outputHandle: 0x20, system: state.system)
      var iterator = loop.bytes().makeAsyncIterator()

      let end = await iterator.next()

      expectNoDifference(end, nil)
      expectNoDifference(state.readFileCallCount, 0)
    }

    @Test
    func
      `windows input loop serves a stream registered after the previous run was cancelled`()
      async
    {
      let bytes = Array("a".utf8)
      let state = IdleInputState()
      let loop = WindowsInputLoop(
        inputHandle: 0x10, outputHandle: 0x20, system: state.system)

      // The first consumer parks its run inside the next wait, then goes away, so the run is
      // cancelled while the new consumer has not registered yet. The consumer stays
      // registered until the wait has parked: releasing it earlier lets the cancellation
      // reach the run before its next wait, and the run would exit without parking.
      state.queueKey([0x62])
      let first = Task {
        var iterator = loop.bytes().makeAsyncIterator()
        let chunk = await iterator.next()
        state.holdNextWait()
        let parked = await state.waitUntilHeld()
        return (chunk, parked)
      }
      let (chunk, parked) = await first.value
      expectNoDifference(chunk, [0x62])
      #expect(parked)
      // The last consumer is unregistered, so the run has been cancelled.
      let unregistered = await loop.waitForRegisteredStreamCount(0)
      #expect(unregistered)

      // Register before the parked run resumes, so the old run exits while the new stream
      // is live.
      let stream = loop.bytes()
      let registered = await loop.waitForRegisteredStreamCount(1)
      #expect(registered)
      state.queueKey(bytes)
      async let pending = nextNonEmptyChunk(from: stream)
      state.releaseHeldWait()
      let received = await pending

      expectNoDifference(received, bytes)
    }

    @Test
    func `platform io drains windows resize before the shared input loop closes`() async {
      let size = TerminalSize(columns: 80, rows: 25)
      let state = WindowsInputState(
        waitResults: [
          WindowsWaitStatus.object,
          WindowsWaitStatus.failed,
        ],
        peekResults: [.success([.resize])],
        readConsoleResults: [.success([.resize])],
        windowSize: size
      )
      let io = WindowsConsoleSystem.$override.withValue(state.system) {
        PlatformIO(
          terminalDevice: .live(
            handles: PlatformHandles(inputHandle: 0x10, outputHandle: 0x20)
          )
        )
      }
      var iterator = io.events.makeAsyncIterator()

      let event = await iterator.next()
      let end = await iterator.next()

      #expect(event == .resize(size))
      #expect(end == nil)
    }

    @Test
    func `platform io parses a color reply and DA1 delivered one key record per byte`()
      async
    {
      // The console delivers a VT reply as one key record per character, so the parser
      // sees ESC, `]`, the digits, and BEL as separate one-byte chunks.
      let reply =
        Array("\u{1B}]11;rgb:1010/1212/1818".utf8) + [0x07] + Array("\u{1B}[?1;2c".utf8)
      let records = reply.map { WindowsInputRecord.key(UInt16($0)) }
      let state = WindowsInputState(
        waitResults: [WindowsWaitStatus.object, WindowsWaitStatus.failed],
        peekResults: [.success(records)],
        readConsoleResults: [.success(records)]
      )

      let io = WindowsConsoleSystem.$override.withValue(state.system) {
        PlatformIO(
          terminalDevice: .live(
            handles: PlatformHandles(inputHandle: 0x10, outputHandle: 0x20)
          )
        )
      }
      var iterator = io.events.makeAsyncIterator()

      let color = await iterator.next()
      let sentinel = await iterator.next()
      let end = await iterator.next()

      #expect(
        color
          == .colorReport(
            TerminalColorReply(
              role: .background,
              color: TerminalRGBColor(red: 16, green: 18, blue: 24)
            )
          )
      )
      #expect(sentinel == .primaryDeviceAttributes([1, 2]))
      #expect(end == nil)
    }
  }

  private func firstBytes(from stream: AsyncStream<[UInt8]>) async -> [UInt8] {
    var iterator = stream.makeAsyncIterator()
    return await iterator.next() ?? []
  }

  private func firstSize(from stream: AsyncStream<TerminalSize>) async -> TerminalSize? {
    var iterator = stream.makeAsyncIterator()
    return await iterator.next()
  }

  extension WindowsInputLoop {
    fileprivate func waitForRegisteredStreamCount(_ count: Int) async -> Bool {
      let deadline = ContinuousClock.now + .seconds(5)
      while ContinuousClock.now < deadline {
        if registeredStreamCount == count {
          return true
        }
        try? await Task.sleep(for: .milliseconds(5))
      }
      return false
    }
  }

  /// The first non-empty chunk, or an empty array if none arrives within five seconds.
  private func nextNonEmptyChunk(from stream: AsyncStream<[UInt8]>) async -> [UInt8] {
    await withTaskGroup(of: [UInt8].self) { group in
      group.addTask {
        for await chunk in stream where chunk.isEmpty == false {
          return chunk
        }
        return []
      }
      group.addTask {
        try? await Task.sleep(for: .seconds(5))
        return []
      }
      let result = await group.next() ?? []
      group.cancelAll()
      return result
    }
  }

  /// A console stub that reports timeouts until a key record is queued.
  ///
  /// Test-owned: the stubs run on the input loop's single reader thread one call at a
  /// time, and every field is read or written under `lock`, so the vouch is sound.
  private final class IdleInputState: @unchecked Sendable {
    private let lock = NSLock()
    private var pending: [UInt8] = []
    private let held = DispatchSemaphore(value: 0)
    private var holdRequested = false
    private var isHeld = false
    var system: WindowsConsoleSystem {
      .stub(
        waitForSingleObject: { _, _ in self.wait() },
        peekConsoleInput: { _, _ in self.peek() },
        readConsoleInput: { _, _ in self.drain() },
        readFile: { _, _, _ in nil }
      )
    }

    func queueKey(_ bytes: [UInt8]) {
      lock.withLock { pending = bytes }
    }

    /// Makes the next wait block until `releaseHeldWait()`, then report a timeout.
    func holdNextWait() {
      lock.withLock { holdRequested = true }
    }

    /// Returns `false` if no wait was parked within five seconds.
    func waitUntilHeld() async -> Bool {
      let deadline = ContinuousClock.now + .seconds(5)
      while ContinuousClock.now < deadline {
        if lock.withLock({ isHeld }) {
          return true
        }
        try? await Task.sleep(for: .milliseconds(5))
      }
      return false
    }

    func releaseHeldWait() {
      held.signal()
    }

    private func wait() -> UInt32 {
      if holdIfRequested() {
        return WindowsWaitStatus.timeout
      }
      let ready = lock.withLock { !pending.isEmpty }
      if ready {
        return WindowsWaitStatus.object
      }
      Thread.sleep(forTimeInterval: 0.005)
      // A request that arrives while this call sleeps parks it here, so the parked wait
      // is the one in flight when the consumer goes away.
      _ = holdIfRequested()
      return WindowsWaitStatus.timeout
    }

    /// Parks the caller until `releaseHeldWait()` when a hold was requested.
    private func holdIfRequested() -> Bool {
      let shouldHold = lock.withLock {
        let shouldHold = holdRequested
        if shouldHold {
          holdRequested = false
          isHeld = true
        }
        return shouldHold
      }
      if shouldHold {
        held.wait()
      }
      return shouldHold
    }

    private func peek() -> [WindowsInputRecord] {
      lock.withLock { pending.map { .key(UInt16($0)) } }
    }

    private func drain() -> [WindowsInputRecord] {
      lock.withLock {
        defer { pending = [] }
        return pending.map { .key(UInt16($0)) }
      }
    }
  }

  // Each test owns its instance: the input loop's single wait task calls the stubs one at
  // a time, and the test reads the counters only after the stream yields or finishes.
  private final class WindowsInputState: @unchecked Sendable {
    private var peekResults: [Result<[WindowsInputRecord], PlatformIOError>]
    private var readConsoleResults: [Result<[WindowsInputRecord], PlatformIOError>]
    private var waitResults: [UInt32]
    private let windowSize: TerminalSize?
    private(set) var readConsoleCounts: [UInt32] = []
    private(set) var readFileCallCount = 0
    private(set) var waitTimeouts: [UInt32] = []

    var system: WindowsConsoleSystem {
      .stub(
        terminalSize: { handle in handle == 0x20 ? self.windowSize : nil },
        waitForSingleObject: { _, timeout in self.wait(timeout) },
        peekConsoleInput: { _, _ in try self.peek() },
        readConsoleInput: { _, count in try self.readConsoleInput(count: count) },
        readFile: { _, buffer, count in self.readFile(buffer: buffer, count: count) }
      )
    }

    init(
      waitResults: [UInt32],
      peekResults: [Result<[WindowsInputRecord], PlatformIOError>] = [],
      readConsoleResults: [Result<[WindowsInputRecord], PlatformIOError>] = [],
      windowSize: TerminalSize? = nil
    ) {
      self.waitResults = waitResults
      self.peekResults = peekResults
      self.readConsoleResults = readConsoleResults
      self.windowSize = windowSize
    }

    private func wait(_ timeout: UInt32) -> UInt32 {
      waitTimeouts.append(timeout)
      guard waitResults.isEmpty == false else {
        return WindowsWaitStatus.failed
      }
      return waitResults.removeFirst()
    }

    private func peek() throws -> [WindowsInputRecord] {
      guard peekResults.isEmpty == false else {
        return []
      }
      return try peekResults.removeFirst().get()
    }

    private func readConsoleInput(count: UInt32) throws -> [WindowsInputRecord] {
      readConsoleCounts.append(count)
      guard readConsoleResults.isEmpty == false else {
        return []
      }
      return try readConsoleResults.removeFirst().get()
    }

    private func readFile(buffer: UnsafeMutableRawPointer?, count: UInt32) -> Int? {
      readFileCallCount += 1
      return nil
    }
  }

#endif
