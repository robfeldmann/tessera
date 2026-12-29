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

/// A view that copies its text on `c`, two texts on `2` and one too long to write on `l`,
/// copies its text and changes whether it is secret on `s`, and cuts itself out on `x` when
/// its text is accepted.
private struct Copier: DescribedView {
  let app: CopierApp

  var isFocusable: Bool {
    true
  }

  var viewDescription: ViewDescription {
    ViewDescription(role: "copier", label: "copier")
  }

  var body: some View {
    TextRows("copier")
  }

  func describedEvent(for input: InputEvent) -> DescribedEvent? {
    guard case .key(let key) = input, case .character(let character) = key.code else {
      return nil
    }
    switch character {
    case "2": return DescribedEvent(name: "copyTwice")
    case "c": return DescribedEvent(name: "copy")
    case "l": return DescribedEvent(name: "copyLong")
    case "s": return DescribedEvent(name: "copyAndTurn")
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
    case "copyAndTurn":
      host.copy(app.text)
      app.secrecy = app.laterSecrecy
    case "copyLong":
      host.copy(tooLong)
    case "copyTwice":
      host.copy("first")
      host.copy("second")
    case "cut":
      if host.copy(app.text) {
        app.isGone = true
      }
    default:
      return .ignored
    }
    return .handled
  }
}

/// A view that says by its props whether it holds a secret, around whatever is in it.
private struct Vault<Content: View>: DescribedView {
  let props: [String: DescriptionValue]
  @ViewBuilder var content: Content

  var viewDescription: ViewDescription {
    ViewDescription(role: "vault", label: "vault", props: props)
  }

  var body: some View {
    content
  }
}

/// The props of a view that holds a secret.
private let secret: [String: DescriptionValue] = ["secret": .bool(true)]

/// A text one byte over what the default policy lets a view copy.
private let tooLong = String(repeating: "x", count: 65_537)

/// An app around a ``Copier`` that counts the keys the view leaves, so each redraws.
private final class CopierApp: Application {
  var count = 0
  var isGone = false
  let laterSecrecy: [String: DescriptionValue]
  var secrecy: [String: DescriptionValue]
  let text: String

  var body: some View {
    VStack(spacing: 0) {
      TextRows("Count: \(count)")
      if isGone {
        TextRows("away")
      } else if secrecy.isEmpty, laterSecrecy.isEmpty {
        Copier(app: self)
      } else {
        Vault(props: secrecy) { Copier(app: self) }
      }
    }
  }

  init(
    text: String = "hello", secrecy: [String: DescriptionValue] = [:],
    laterSecrecy: [String: DescriptionValue] = [:]
  ) {
    self.laterSecrecy = laterSecrecy
    self.secrecy = secrecy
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

/// What a driver over a session did: everything the terminal received, the clipboard writes
/// among it, in order, and the driver's records.
private struct Run {
  var output = ""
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
    let bytes = await device.bytes
    return Run(
      output: String(bytes: bytes, encoding: .utf8) ?? "",
      records: records,
      writes: writes(in: bytes, of: [app.text, "first", "second"]))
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
  func `a copy the session refuses leaves an accepted one of the same step standing`()
    async throws
  {
    let run = try await run(CopierApp()) { driver in
      try await driver.step(key("c"), queued: [key("l")])
    }

    expectNoDifference(run.writes, ["hello"])
    expectNoDifference(
      run.records.last?.copied, TraceRecord.Copied(text: "hello", result: "sent"))
  }

  @Test
  func `the clipboard is written after the frame that shows what the key did`()
    async throws
  {
    let run = try await run(CopierApp()) { try await $0.step(key("x")) }

    let frame = try #require(run.output.range(of: "away"))
    let write = try #require(run.output.range(of: "\u{1B}]52;"))
    #expect(frame.lowerBound < write.lowerBound)
  }

  @Test
  func `a cut deletes its text only where the session's policy accepts it`() async throws
  {
    func isGone(
      _ text: String = "hello", writing mode: ClipboardWriteMode = .enabled(.default),
      in environment: [String: String] = [:]
    ) async throws -> Bool {
      let app = CopierApp(text: text)
      _ = try await run(app, writing: mode, environment: environment) {
        try await $0.step(key("x"))
      }
      return app.isGone
    }
    let tmux = ["TMUX": "/tmp/tmux"]

    #expect(try await isGone())
    #expect(try await isGone(String(tooLong.dropLast())))
    #expect(try await !isGone(tooLong), "one byte over the limit")
    #expect(try await !isGone(writing: .disabled), "writing is off")
    #expect(try await !isGone(in: tmux), "a nested terminal the policy does not allow")
  }

  @Test
  func `launch writes the clipboard, in a nested terminal too`() async throws {
    let run = try await run(
      CopierApp(), writing: HarnessCLI.launchConfiguration.clipboardWriting,
      environment: ["TMUX": "/tmp/tmux"]
    ) { try await $0.step(key("c")) }

    expectNoDifference(run.writes, ["hello"])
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
    let long = try await run(CopierApp()) { try await $0.step(key("l")) }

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
      _ = try await LiveHost.drive(CopierApp(), in: session, colorFGBG: nil, trace: nil)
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
  func `no record holds the text of a view that is secret before or after the step`()
    async throws
  {
    let masked: [String: DescriptionValue] = ["mask": .name("dots")]
    let open: [String: DescriptionValue] = ["secret": .bool(false)]
    let runs = [
      "secret": try await run(CopierApp(secrecy: secret)) {
        try await $0.step(key("c"))
      },
      "masked": try await run(CopierApp(secrecy: masked)) {
        try await $0.step(key("c"))
      },
      "secret and gone": try await run(CopierApp(secrecy: secret)) {
        try await $0.step(key("x"))
      },
      "secret before": try await run(CopierApp(secrecy: secret, laterSecrecy: open)) {
        try await $0.step(key("s"))
      },
      "secret after": try await run(CopierApp(secrecy: open, laterSecrecy: secret)) {
        try await $0.step(key("s"))
      },
    ]

    for (name, run) in runs {
      expectNoDifference(run.writes, ["hello"], name)
      expectNoDifference(
        run.records.last?.copied, TraceRecord.Copied(text: nil, result: "sent"), name)
      #expect(!TraceFile.text(of: run.records).contains("hello"), "\(name)")
    }
  }

  @Test
  func `a record keeps the text of a view that closed as it copied`() async throws {
    let app = CopierApp()

    let run = try await run(app) { try await $0.step(key("x")) }

    #expect(app.isGone)
    expectNoDifference(
      run.records.last?.copied, TraceRecord.Copied(text: "hello", result: "sent"))
  }

  @Test
  func `no record holds a value sent to a secret view inside another view`() async throws
  {
    let run = try await run(CopierApp(secrecy: secret)) { driver in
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
    let long = try await failures("app copier\nkey l\nexpect clipboard \"x\"")
    let hidden = try await failures("app copier\nkey c\nexpect clipboard \"hello\"") {
      CopierApp(secrecy: secret)
    }

    assertInlineSnapshot(of: [plain, long, hidden].joined(separator: "\n"), as: .lines) {
      """
      2 expect clipboard: nothing was copied to the clipboard ["hello"] [""]
      4 expect clipboard: the text copied to the clipboard differs ["other"] ["hello"]
      5 expect clipboard: the text copied to the clipboard differs [""] ["hello"]
      3 expect clipboard: nothing was copied to the clipboard, and the last copy was not sent: payloadTooLarge ["x"] [""]
      3 expect clipboard: the text copied may be a secret, so no record holds it ["hello"] [(text left out)]
      """
    }
  }

  @Test
  func `a failure prints a text as a statement reads it, with no control character`()
    async throws
  {
    let controls = String(
      String.UnicodeScalarView((0..<0x20).compactMap(Unicode.Scalar.init)))
    let text = controls + "\r\n\u{7F}\u{1B}[31m \"é\" \\ 'a'"
    let make: @MainActor () -> CopierApp = { CopierApp(text: text) }

    let failure = try await failures(
      "app copier\nkey c\nexpect clipboard \"\"", make: make)

    let actual = try #require(
      failure.components(separatedBy: "[\"\"] [").last?.dropLast())
    #expect(actual.contains(#"\x0d\n\x7f\x1b[31m \"é\" \\ 'a'""#))
    #expect(
      actual.unicodeScalars.allSatisfy { $0.properties.generalCategory != .control })
    let readBack = try await failures(
      "app copier\nkey c\nexpect clipboard \(actual)", make: make)
    expectNoDifference(readBack, "")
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

    let control = await replay(text) { CopierApp(text: "\u{1B}[31m\u{9B}m") }
    expectNoDifference(control.failures.map(\.actual), [#""\x1b[31m\x9bm""#])
  }

  @Test
  func `a recording that could hold no copied text replays an application that copies`()
    async throws
  {
    var records: [TraceRecord] = []
    try await registry().withHeadlessHost("copier", at: .desktop) { host in
      try await host.send(key("c"))
      records = host.records
    }
    for index in records.indices {
      records[index].copied = nil
    }
    let current = TraceFile.text(of: records)
    let old = current.replacing(#""version":7"#, with: #""version":5"#)
    try #require(old != current)

    var failures: [[String]] = []
    for text in [current, old] {
      let report = await Replayer.replay(
        text: text, file: "run.trace.jsonl", app: "copier", registry: registry())
      failures.append(report.failures.map(\.message))
    }

    expectNoDifference(
      failures,
      [
        ["the text the step asked to put on the clipboard differs from the recording"],
        [],
      ])
  }
}
