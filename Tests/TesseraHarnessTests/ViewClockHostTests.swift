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
import Testing

@testable import TesseraHarness

/// How a live run wakes for the views that ask for a time, and how a host that keeps no
/// clock moves theirs. A live run here waits on a clock the test moves.
@MainActor
struct ViewClockHostTests {
  nonisolated private static let beat = Duration.milliseconds(100)

  @Test(.timeLimit(.minutes(1)))
  func `a live run draws a view at each of its instants with no input`() async throws {
    let app = DialApp(asks: .every(Self.beat))
    try await withLiveRun(of: app) { live in
      await live.clock.sleep(1)
      app.drawn = []
      let written = await live.device.bytes.count
      live.clock.advance(by: .milliseconds(99))
      live.clock.advance(by: .milliseconds(1))
      await live.clock.sleep(2)
      #expect(await live.device.bytes.count > written)
      live.clock.advance(by: Self.beat)
      await live.clock.sleep(3)

      expectNoDifference(app.drawn, [100, 200])
      expectNoDifference(live.clock.deadlines, [100, 200, 300])
      expectNoDifference(app.applied, "")
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func `a live run draws once for the wakes that come with no input and no instant`()
    async throws
  {
    let app = DialApp(asks: .every(Self.beat))
    try await withLiveRun(of: app) { live in
      await live.clock.sleep(1)
      app.drawn = []
      live.clock.advance(by: .milliseconds(30))
      let signal = try #require(app.wakeSignal)
      for _ in 0..<5 {
        signal.wake()
      }
      await live.clock.sleep(2)

      expectNoDifference(app.drawn, [30])
      expectNoDifference(app.applied, "")

      try await live.quit()
      app.drawn = []
      signal.wake()
      for _ in 0..<20 {
        await Task.yield()
      }
      expectNoDifference(app.drawn, [])
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func `a live run with no view that asks for a time never sleeps on the clock`()
    async throws
  {
    let app = DialApp(asks: .none)
    try await withLiveRun(of: app) { live in
      // Each key comes once the last is applied, so that the run waits between them.
      for letter in "abcdefgh" {
        await withCheckedContinuation { continuation in
          app.onApply = { continuation.resume() }
          live.type(String(letter))
        }
      }
      app.onApply = nil
      try await live.quit()

      expectNoDifference(app.applied, "abcdefghq")
      expectNoDifference(live.clock.deadlines, [])
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func `a live run that wakes late draws once and waits for the next instant`()
    async throws
  {
    let app = DialApp(asks: .every(Self.beat))
    try await withLiveRun(of: app) { live in
      await live.clock.sleep(1)
      app.drawn = []
      live.clock.advance(by: .milliseconds(1_030))
      await live.clock.sleep(2)

      expectNoDifference(app.drawn, [1_030])
      expectNoDifference(live.clock.deadlines, [100, 1_100])
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func `an instant that passes while a frame is drawn is drawn next, without a sleep`()
    async throws
  {
    let app = DialApp(asks: .every(Self.beat))
    try await withLiveRun(of: app) { live in
      await live.clock.sleep(1)
      app.drawn = []
      // The frame at 100 takes until 250.
      app.onDraw = { [clock = live.clock] in
        app.onDraw = nil
        clock.advance(by: .milliseconds(150))
      }
      live.clock.advance(by: Self.beat)
      await live.clock.sleep(2)

      expectNoDifference(app.drawn, [100, 250])
      expectNoDifference(live.clock.deadlines, [100, 300])
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func `a key moves the views' clock to the time it arrived`() async throws {
    let app = DialApp(asks: .at(.milliseconds(500)))
    try await withLiveRun(of: app) { live in
      await live.clock.sleep(1)
      app.drawn = []
      live.clock.advance(by: .milliseconds(320))
      live.type("a")
      await live.clock.sleep(2)

      expectNoDifference(app.drawn, [320])
      expectNoDifference(live.clock.deadlines, [500, 500])
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func `no key is lost or moved when an instant comes as it arrives`() async throws {
    let app = DialApp(asks: .every(Self.beat))
    let letters = (0..<1_000).map { Character(Unicode.Scalar(UInt8(97 + $0 % 16))) }
    try await withLiveRun(of: app) { live in
      await live.clock.sleep(1)
      for letter in letters {
        let started = live.clock.deadlines.count
        let clock = live.clock
        let waking = Task.detached { clock.advance(by: Self.beat) }
        live.type(String(letter))
        await waking.value
        await clock.sleep(started + 1)
      }
      try await live.quit()

      expectNoDifference(app.applied, String(letters) + "q")
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func `a live run sleeps no more than a day at a time toward a far instant`()
    async throws
  {
    let app = DialApp(asks: .at(.seconds(Int64.max)))
    try await withLiveRun(of: app) { live in
      await live.clock.sleep(1)
      app.drawn = []
      expectNoDifference(live.clock.deadlines, [86_400_000])
      live.clock.advance(by: .seconds(86_400))
      await live.clock.sleep(2)

      expectNoDifference(app.drawn, [])
      expectNoDifference(live.clock.deadlines, [86_400_000, 172_800_000])
    }
  }

  @Test(.timeLimit(.minutes(1)), arguments: [nil, TerminalSize(columns: 30, rows: 3)])
  func `the frames after a pause show the present`(resized: TerminalSize?) async throws {
    let app = DialApp(asks: .every(Self.beat))
    @Sendable func whileSuspended(
      clock: TestClock, device: InMemoryTerminalDevice
    ) async {
      clock.advance(by: .seconds(3_600))
      if let resized {
        await device.resize(to: resized)
      }
      await MainActor.run { app.framed = [] }
    }
    try await withLiveRun(of: app, whileSuspended: whileSuspended) { live in
      await live.clock.sleep(1)
      live.clock.advance(by: Self.beat)
      await live.clock.sleep(2)
      live.type("\u{1A}")
      await live.clock.sleep(3)

      expectNoDifference(app.framed, [3_600_100])
      expectNoDifference(live.clock.deadlines, [100, 200, 3_600_200])
    }
  }

  @Test(.timeLimit(.minutes(1)), arguments: [false, true])
  func `a live run tells its views whether motion is off`(reducesMotion: Bool)
    async throws
  {
    let app = DialApp(asks: .every(Self.beat))
    try await withLiveRun(of: app, reducesMotion: reducesMotion) { live in
      await live.clock.sleep(1)

      #expect(app.motionRead.last == reducesMotion)
    }
  }

  @Test(.timeLimit(.minutes(1)))
  func `cancelling a live run ends its sleep`() async throws {
    let app = DialApp(asks: .every(Self.beat))
    try await withLiveRun(of: app) { live in
      await live.clock.sleep(1)
      app.drawn = []
      live.running.cancel()
      try await live.running.value

      expectNoDifference(app.drawn, [])
      #expect(live.clock.isIdle)
    }
  }

  @Test
  func `moving the clock draws what is due and records the time either way`()
    async throws
  {
    let app = DialApp(asks: .at(.milliseconds(100)))
    try await withHeadlessHost(of: app) { host in
      app.drawn = []
      expectNoDifference(host.nextTick, .milliseconds(100))
      expectNoDifference(host.tickRequirements, [.at(.milliseconds(100))])

      var drew: [Bool] = []
      for time in [40, 100, 100] {
        drew.append(try await host.advance(to: .milliseconds(time)))
      }

      expectNoDifference(drew, [false, true, false])

      expectNoDifference(host.nextTick, nil)
      expectNoDifference(app.drawn, [100])
      expectNoDifference(host.screenRows.first, "100")
      let ticks = host.records.dropFirst()
      expectNoDifference(
        ticks.map(\.event),
        [TraceEvent(tick: .milliseconds(40)), TraceEvent(tick: .milliseconds(100))])
      expectNoDifference(ticks.map(\.drew), [false, true])
      expectNoDifference(ticks.map { $0.cost.bodies > 0 }, [false, true])
    }
  }

  @Test
  func `the clock stops at a whole nanosecond that is not before the instant`()
    async throws
  {
    let app = DialApp(asks: .at(.seconds(1) / 3))
    try await withHeadlessHost(of: app) { host in
      let drew = try await host.advance(to: .seconds(1) / 3)

      #expect(drew)

      expectNoDifference(host.time, .nanoseconds(333_333_334))
      expectNoDifference(host.lastRecord?.event.at, 333_333_334)
      expectNoDifference(host.nextTick, nil)
    }
  }

  @Test
  func `an event's time moves the views' clock only when the host says so`()
    async throws
  {
    let app = DialApp(asks: .none)
    try await withHeadlessHost(of: app) { host in
      let key = InputEvent.key(Key(code: .character("a")))
      try await host.send(
        key, at: .seconds(1), queued: [], queuedAt: [], advancesClock: false)
      expectNoDifference(host.time, .zero)
      expectNoDifference(host.lastRecord?.advancesClock, nil)

      try await host.send(
        key, at: .seconds(2), queued: [key], queuedAt: [.seconds(3)], advancesClock: true)
      expectNoDifference(host.time, .seconds(3))
      expectNoDifference(host.lastRecord?.advancesClock, true)

      try await host.send(
        key, at: .seconds(3), queued: [], queuedAt: [], advancesClock: true)
      expectNoDifference(host.lastRecord?.advancesClock, nil)
    }
  }

  @Test
  func `a key that brings the clock to an instant records the due view's work too`()
    async throws
  {
    let key = InputEvent.key(Key(code: .character("a")))
    let time = Duration.milliseconds(150)
    var records: [TraceRecord] = []
    for movesClock in [false, true] {
      try await withHeadlessHost(of: DialApp(asks: .every(Self.beat))) { host in
        if !movesClock {
          try await host.advance(to: time)
        }
        try await host.send(
          key, at: time, queued: [], queuedAt: [], advancesClock: movesClock)
        records += host.records.dropFirst()
      }
    }
    try #require(records.count == 3)
    let (tick, plain, moving) = (records[0], records[1], records[2])

    #expect(tick.cost.measures > 0)
    expectNoDifference(moving.cost.bodies, tick.cost.bodies + plain.cost.bodies)
    expectNoDifference(moving.cost.measures, tick.cost.measures + plain.cost.measures)
    expectNoDifference(
      moving.cost.placements, tick.cost.placements + plain.cost.placements)
    expectNoDifference(
      Set(tick.reasons).subtracting(moving.reasons), [])
  }

  private func withHeadlessHost(
    of app: DialApp, _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
  ) async throws {
    try await HeadlessHost.run(
      name: "dial", viewport: .desktop, make: { app }, body: body)
  }

  /// Runs `scope` beside a live run of `app`, and ends the run after it.
  private func withLiveRun(
    of app: DialApp,
    reducesMotion: Bool = false,
    whileSuspended: (@Sendable (TestClock, InMemoryTerminalDevice) async -> Void)? = nil,
    _ scope: @MainActor (LiveRun) async throws -> Void
  ) async throws {
    let clock = TestClock()
    let (bytes, input) = AsyncStream<[UInt8]>.makeStream()
    let device = InMemoryTerminalDevice(size: TerminalSize(columns: 20, rows: 2))
    var seam = await device.terminalDevice
    seam.bytes = { bytes }
    if let whileSuspended {
      seam.canSuspend = { true }
      seam.suspend = { _, leaveModes in
        try await leaveModes()
        await whileSuspended(clock, device)
      }
    }
    let io = PlatformIO(terminalDevice: seam)
    // The session's scope hands on this function value, not the application.
    let drive: @MainActor (TerminalSession) async throws -> Void = { session in
      _ = try await LiveHost.drive(
        app, in: session, colorFGBG: nil, reducesMotion: reducesMotion)
    }
    let running = Task {
      try await TerminalSession.withApplicationTerminal(
        configuration: TerminalApplicationConfiguration(modes: [.rawMode, .altScreen]),
        io: io, environment: [:], clock: clock.sessionClock
      ) { session in
        try await drive(session)
      }
    }
    defer { running.cancel() }
    try await scope(LiveRun(clock: clock, device: device, input: input, running: running))
    input.finish()
    try await running.value
  }
}

/// A live run in progress, and the two things that wake it.
@MainActor
private struct LiveRun {
  let clock: TestClock
  let device: InMemoryTerminalDevice
  let input: AsyncStream<[UInt8]>.Continuation
  let running: Task<Void, any Error>

  func type(_ text: String) {
    input.yield(Array(text.utf8))
  }

  /// Types the key the application ends on, and waits for the run to end.
  func quit() async throws {
    type("q")
    try await running.value
  }
}

/// A clock that stands still until it is moved, and keeps the instants it was asked to wake
/// a sleeper at.
private final class TestClock: Sendable {
  private struct State {
    var now: ContinuousClock.Instant
    var deadlines: [ContinuousClock.Instant] = []
    var sleepers: [Int: CheckedContinuation<Void, any Error>] = [:]
    var watchers: [(count: Int, continuation: CheckedContinuation<Void, Never>)] = []
  }

  private let origin = ContinuousClock.now
  private let state: Mutex<State>

  /// Every deadline slept for so far, in milliseconds from the clock's start.
  var deadlines: [Int] {
    state.withLock(\.deadlines).map {
      Int((origin.duration(to: $0) / .milliseconds(1)).rounded())
    }
  }

  /// Whether nothing is asleep on the clock.
  var isIdle: Bool {
    state.withLock(\.sleepers.isEmpty)
  }

  var sessionClock: TerminalSessionClock {
    TerminalSessionClock(
      now: { self.state.withLock(\.now) },
      sleep: { try await self.sleep(until: $0) })
  }

  init() {
    state = Mutex(State(now: origin))
  }

  func advance(by duration: Duration) {
    let due = state.withLock { state in
      state.now += duration
      let ids = state.sleepers.keys.filter { state.deadlines[$0] <= state.now }
      return ids.compactMap { state.sleepers.removeValue(forKey: $0) }
    }
    for sleeper in due {
      sleeper.resume()
    }
  }

  /// Returns once `count` sleeps have begun since the clock's start.
  func sleep(_ count: Int) async {
    await withCheckedContinuation { continuation in
      let hasBegun = state.withLock { state in
        guard state.deadlines.count < count else {
          return true
        }
        state.watchers.append((count, continuation))
        return false
      }
      if hasBegun {
        continuation.resume()
      }
    }
  }

  private func sleep(until deadline: ContinuousClock.Instant) async throws {
    let id = state.withLock { state in
      state.deadlines.append(deadline)
      return state.deadlines.count - 1
    }
    try await withTaskCancellationHandler {
      try await withCheckedThrowingContinuation { continuation in
        let outcome: Result<Void, any Error>? = state.withLock { state in
          if Task.isCancelled {
            return .failure(CancellationError())
          }
          if state.now >= deadline {
            return .success(())
          }
          state.sleepers[id] = continuation
          return nil
        }
        if let outcome {
          continuation.resume(with: outcome)
        }
        resumeWatchers()
      }
    } onCancel: {
      state.withLock { $0.sleepers.removeValue(forKey: id) }?
        .resume(throwing: CancellationError())
    }
  }

  private func resumeWatchers() {
    let met = state.withLock { state in
      let count = state.deadlines.count
      defer { state.watchers.removeAll { $0.count <= count } }
      return state.watchers.filter { $0.count <= count }
    }
    for watcher in met {
      watcher.continuation.resume()
    }
  }
}

/// One view that draws the time it reads, over a row that asks for no time, in an
/// application that keeps the letters it is given and ends on `q`.
@MainActor
private final class DialApp: @MainActor Application {
  private struct Dial: DescribedView {
    let app: DialApp
    let asks: TickRequirement

    var viewDescription: ViewDescription {
      ViewDescription(role: "dial", label: "dial")
    }

    var body: some View {
      EnvironmentReader { environment in
        let isStill = environment.reducesMotion
        let wakeSignal = environment.wakeSignal
        MainActor.assumeIsolated {
          app.motionRead.append(isStill)
          app.wakeSignal = wakeSignal
        }
        return text(at: environment.now)
      }
    }

    func tickRequirement(in environment: EnvironmentValues) -> TickRequirement {
      asks
    }

    private func text(at time: Duration) -> TextRows {
      TextRows("\(MainActor.assumeIsolated { app.read(time) })")
    }
  }

  /// Draws nothing, and notes the time of each frame it is painted in.
  private struct FrameStamp: _TickingLeaf {
    let app: DialApp

    func sizeThatFits(
      _ proposal: ProposedSize, state: inout Void, environment: EnvironmentValues
    ) -> TerminalSize {
      TerminalSize(columns: 1, rows: 1)
    }

    func render(
      in region: inout RenderRegion, state: inout Void, environment: EnvironmentValues
    ) {
      let time = Int(environment.now / .milliseconds(1))
      MainActor.assumeIsolated { app.framed.append(time) }
    }

    func tickRequirement(
      state: Void, size: TerminalSize, environment: EnvironmentValues
    ) -> TickRequirement {
      .none
    }
  }

  private(set) var applied = ""
  /// The times of the frames painted since the test last emptied the list, in milliseconds.
  var framed: [Int] = []
  /// The times the view read since the test last emptied the list, in milliseconds.
  var drawn: [Int] = []
  /// Whether motion was off, each time the view read its environment.
  var motionRead: [Bool] = []
  /// How code outside the views asks for the view to be drawn again.
  private(set) var wakeSignal: WakeSignal?
  var onApply: (() -> Void)?
  var onDraw: (() -> Void)?
  private let asks: TickRequirement

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Dial(app: self, asks: asks)
      FrameStamp(app: self)
    }
  }

  var isFinished: Bool {
    applied.last == "q"
  }

  init(asks: TickRequirement) {
    self.asks = asks
  }

  func apply(_ event: InputEvent) {
    if case .key(let key) = event, case .character(let character) = key.code {
      applied.append(character)
      onApply?()
    }
  }

  private func read(_ time: Duration) -> Int {
    let time = Int(time / .milliseconds(1))
    drawn.append(time)
    onDraw?()
    return time
  }
}
