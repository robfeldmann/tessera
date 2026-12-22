import CustomDump
import InlineSnapshotTesting
import SnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminal
import TesseraTerminalANSI
import TesseraTerminalCore
import TesseraTerminalIO
import TesseraTerminalInput
import TesseraTerminalTestSupport
import Testing

@testable import TesseraHarness

// MARK: Fixtures

/// A view that copies its text on `c` and two texts on `2`, and hides itself on `x` as it
/// copies.
private struct Copier: DescribedView {
  let app: CopierApp

  var isFocusable: Bool {
    true
  }

  var viewDescription: ViewDescription {
    ViewDescription(role: "copier", label: "copier")
  }

  var body: some View {
    Text("copier")
  }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard case .key(let key) = input, case .character(let character) = key.code else {
      return nil
    }
    switch character {
    case "2": return DescribedEvent(name: "copyTwice")
    case "c": return DescribedEvent(name: "copy")
    case "x": return DescribedEvent(name: "cut")
    default: return nil
    }
  }

  func receive(_ event: DescribedEvent, asking host: inout HostRequests)
    -> EventDisposition
  {
    switch event.name {
    case "copy":
      host.copy(app.text)
    case "copyTwice":
      host.copy("first")
      host.copy("second")
    case "cut":
      host.copy(app.text)
      app.isGone = true
    default:
      return .ignored
    }
    return .handled
  }
}

/// A view that says it holds a secret, around whatever is in it.
private struct Vault<Content: View>: DescribedView {
  @ViewBuilder var content: Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "vault", label: "vault", props: ["secret": .bool(true)])
  }

  var body: some View {
    content
  }
}

/// An app around a ``Copier`` that counts the keys the view leaves, so each redraws.
private final class CopierApp: Application {
  var count = 0
  var isGone = false
  let isSecret: Bool
  let text: String

  var body: some View {
    VStack(spacing: 0) {
      Text("Count: \(count)")
      if isGone {
        Text("gone")
      } else if isSecret {
        Vault { Copier(app: self) }
      } else {
        Copier(app: self)
      }
    }
  }

  init(text: String = "hello", isSecret: Bool = false) {
    self.isSecret = isSecret
    self.text = text
  }

  func apply(_ event: InputEvent) {
    if case .key = event {
      count += 1
    }
  }
}

private func key(_ character: Character) -> InputEvent {
  .key(Key(code: .character(character)))
}

@MainActor
private func registry(_ make: @escaping @MainActor () -> CopierApp = { CopierApp() })
  -> ApplicationRegistry
{
  var registry = ApplicationRegistry()
  registry.register("copier", viewports: [.desktop], make: make)
  return registry
}

/// What a driver over a session did: the clipboard writes the terminal received, in order,
/// and the driver's records.
private struct Run {
  var records: [TraceRecord] = []
  var writes: [String] = []
}

private let size = TerminalSize(columns: 20, rows: 3)

/// The clipboard writes among `bytes`, decoded by comparing them with those of `texts`.
private func writes(in bytes: [UInt8], of texts: [String]) -> [String] {
  let output = String(bytes: bytes, encoding: .utf8) ?? ""
  return output.components(separatedBy: "\u{1B}]52;").dropFirst().map { rest in
    texts.first { text in
      let sequence = ControlSequence.copyToClipboard(ClipboardWrite(text: text)).bytes
      let expected = String(bytes: sequence, encoding: .utf8) ?? ""
      return "\u{1B}]52;\(rest)".hasPrefix(expected)
    } ?? "unknown: \(rest.prefix(20))"
  }
}

/// Whether a device has refused a clipboard write.
private actor Refusal {
  private var hasRefused = false

  /// `true` for the first call and `false` for every later one.
  func isFirst() -> Bool {
    defer { hasRefused = true }
    return !hasRefused
  }
}

// MARK: The terminal

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct ClipboardWriteTests {
  private func run(
    _ app: CopierApp, writing mode: ClipboardWriteMode = .enabled(.default),
    environment: [String: String] = [:], failsOnce: Bool = false,
    _ steps: @escaping @MainActor (Driver<CopierApp>) async throws -> Void
  ) async throws -> Run {
    let device = InMemoryTerminalDevice(
      size: size, cellPixelSize: nil, inputBytes: [], keepsInputOpen: true)
    var terminal = await device.terminalDevice
    if failsOnce {
      let refusal = Refusal()
      let write = terminal.write
      terminal.write = { bytes in
        if bytes.starts(with: "\u{1B}]52;".utf8), await refusal.isFirst() {
          throw PlatformIOError.writeFailed(errno: .init(rawValue: 5))
        }
        return try await write(bytes)
      }
    }
    var configuration = TerminalApplicationConfiguration(
      modes: [], synchronizedOutput: .disabled, colorCapability: .force(.noColor))
    configuration.clipboardWriting = mode
    var records: [TraceRecord] = []
    let scope: @MainActor (TerminalSession) async throws -> Void = { session in
      let driver = Driver(app: app, size: size, session: session) { records.append($0) }
      try await driver.start()
      try await steps(driver)
    }
    try await TerminalSession.withApplicationTerminal(
      configuration: configuration, io: PlatformIO(terminalDevice: terminal),
      environment: environment
    ) { session in
      try await scope(session)
      await device.closeInput()
    }
    return Run(
      records: records,
      writes: writes(in: await device.bytes, of: [app.text, "first", "second"]))
  }

  @Test
  func `a copy is written to the terminal once, and not again by a redraw`() async throws
  {
    let app = CopierApp()

    let run = try await run(app) { driver in
      try await driver.step(key("c"))
      try await driver.step(key("a"))
      try await driver.step(.resize(TerminalSize(columns: 10, rows: 3)))
    }

    expectNoDifference(run.writes, ["hello"])
    expectNoDifference(
      run.records.map(\.copied),
      [nil, TraceRecord.Copied(text: "hello", result: "sent"), nil, nil])
    #expect(app.count == 1)
  }

  @Test
  func `the last copy of a step is the one written, of one event and of several`()
    async throws
  {
    let one = try await run(CopierApp()) { try await $0.step(key("2")) }
    expectNoDifference(one.writes, ["second"])

    let several = try await run(CopierApp()) { driver in
      try await driver.step(key("c"), queued: [key("2"), key("a")])
    }
    expectNoDifference(several.writes, ["second"])
    expectNoDifference(several.records.last?.copied?.text, "second")
  }

  @Test
  func `an event sent to the view itself copies too`() async throws {
    let run = try await run(CopierApp()) { driver in
      let node = try #require(
        driver.graph.diagnostics.nodes.first { $0.viewDescription?.role == "copier" })
      try await driver.deliver(DescribedEvent(name: "copy"), to: node.identity)
    }

    expectNoDifference(run.writes, ["hello"])
    expectNoDifference(run.records.last?.copied?.result, "sent")
  }

  @Test
  func `a denied copy writes nothing, and the application runs on`() async throws {
    let app = CopierApp()

    let disabled = try await run(app, writing: .disabled) { driver in
      try await driver.step(key("c"))
      try await driver.step(key("a"))
    }
    let nested = try await run(CopierApp(), environment: ["TMUX": "/tmp/tmux"]) {
      try await $0.step(key("c"))
    }
    let long = try await run(CopierApp(text: String(repeating: "x", count: 65_537))) {
      try await $0.step(key("c"))
    }

    #expect(app.count == 1)
    expectNoDifference([disabled, nested, long].map(\.writes), [[], [], []])
    expectNoDifference(
      [disabled.records[1], nested.records[1], long.records[1]].map(\.copied?.result),
      ["disabledByConfiguration", "nestedTerminal", "payloadTooLarge"])
  }

  @Test
  func `a copy the terminal fails to take does not stop the application`() async throws {
    let app = CopierApp()

    let run = try await run(app, failsOnce: true) { driver in
      try await driver.step(key("c"))
      try await driver.step(key("a"))
    }

    #expect(app.count == 1)
    expectNoDifference(
      run.records.map(\.copied?.result), [nil, "failed", nil])
  }

  @Test
  func `a live run writes the copy a key asked for`() async throws {
    let device = InMemoryTerminalDevice(size: size, inputBytes: Array("c".utf8))
    var configuration = TerminalApplicationConfiguration(
      modes: [], synchronizedOutput: .disabled, colorCapability: .force(.noColor))
    configuration.clipboardWriting = .enabled(.default)
    let drive: @MainActor (TerminalSession) async throws -> Void = { session in
      try await LiveHost.drive(CopierApp(), in: session, colorFGBG: nil, trace: nil)
    }

    try await InMemoryTerminalSession(device: device).withApplicationTerminal(
      configuration: configuration
    ) { session in
      try await drive(session)
    }

    let bytes = await device.bytes
    expectNoDifference(writes(in: bytes, of: ["hello"]), ["hello"])
  }

  // MARK: Records

  @Test
  func `no record holds the text of a view that is, or is in, a secret one, or is gone`()
    async throws
  {
    let secret = try await run(CopierApp(isSecret: true)) { try await $0.step(key("c")) }
    let gone = try await run(CopierApp()) { try await $0.step(key("x")) }

    expectNoDifference([secret, gone].map(\.writes), [["hello"], ["hello"]])
    for run in [secret, gone] {
      expectNoDifference(
        run.records.last?.copied, TraceRecord.Copied(text: nil, result: "sent"))
      #expect(!TraceFile.text(of: run.records).contains("hello"))
    }
  }

  @Test
  func `no record holds a value sent to a secret view inside another view`() async throws
  {
    let run = try await run(CopierApp(isSecret: true)) { driver in
      let node = try #require(
        driver.graph.diagnostics.nodes.first { $0.viewDescription?.role == "vault" })
      try await driver.deliver(
        DescribedEvent(name: "copy", value: .string("typed")), to: node.identity)
    }

    #expect(!TraceFile.text(of: run.records).contains("typed"))
  }
}

// MARK: Scenarios

@MainActor
struct ClipboardStatementTests {
  private func failures(
    _ source: String, make: @escaping @MainActor () -> CopierApp = { CopierApp() }
  ) async throws -> String {
    let scenario = try ScenarioParser.parse(
      source, file: "t.scn", knownApps: ["copier"])
    let report = await ScenarioPlayer.run(
      scenario, name: "t.scn", registry: registry(make))
    return report.failures.map {
      "\($0.line) \($0.verb): \($0.message) [\($0.expected ?? "")] [\($0.actual ?? "")]"
    }.joined(separator: "\n")
  }

  @Test
  func `expect clipboard holds for the last text copied, and for none`() async throws {
    let failures = try await failures(
      """
      app copier
      expect clipboard ""
      key c
      expect clipboard "hello"
      key a
      expect clipboard "hello"
      key 2
      expect clipboard "second"
      """)

    expectNoDifference(failures, "")
  }

  @Test
  func `expect clipboard fails with what was copied, or why nothing was`() async throws {
    let plain = try await failures(
      """
      app copier
      expect clipboard "hello"
      key c
      expect clipboard "other"
      expect clipboard ""
      """)
    let long = try await failures("app copier\nkey c\nexpect clipboard \"x\"") {
      CopierApp(text: String(repeating: "x", count: 65_537))
    }
    let secret = try await failures("app copier\nkey c\nexpect clipboard \"hello\"") {
      CopierApp(isSecret: true)
    }

    assertInlineSnapshot(of: [plain, long, secret].joined(separator: "\n"), as: .lines) {
      """
      2 expect clipboard: nothing was copied to the clipboard [hello] []
      4 expect clipboard: the text copied to the clipboard differs [other] [hello]
      5 expect clipboard: the text copied to the clipboard differs [] [hello]
      3 expect clipboard: nothing was copied to the clipboard, and the last copy was not sent: payloadTooLarge [x] []
      3 expect clipboard: the text copied may be a secret, so no record holds it [hello] [(text left out)]
      """
    }
  }

  @Test
  func `expect clipboard takes one text`() {
    let error = #expect(throws: ScenarioParseError.self) {
      try ScenarioParser.parse(
        "app copier\nexpect clipboard", file: "t.scn", knownApps: ["copier"])
    }
    #expect(error?.message == "usage: expect clipboard \"…\"")
  }

  // MARK: Replay

  @Test
  func `a replay copies the same text, and one that copies another is a failure`()
    async throws
  {
    var records: [TraceRecord] = []
    try await registry().withHeadlessHost("copier", at: .desktop) { host in
      try await host.send(key("c"))
      try await host.send(key("a"))
      records = host.records
    }
    let text = TraceFile.text(of: records)
    func replay(_ text: String, _ make: @escaping @MainActor () -> CopierApp) async
      -> ScenarioReport
    {
      await Replayer.replay(
        text: text, file: "run.trace.jsonl", app: "copier", registry: registry(make))
    }

    let same = await replay(text) { CopierApp() }
    expectNoDifference(same.failures, [])
    expectNoDifference(same.trace.map(\.copied?.text), [nil, "hello", nil])

    let other = await replay(text) { CopierApp(text: "other") }
    expectNoDifference(
      other.failures.map(\.message),
      ["the text the step asked to put on the clipboard differs from the recording"])
    expectNoDifference(other.failures.map(\.actual), ["\"other\""])
  }
}
