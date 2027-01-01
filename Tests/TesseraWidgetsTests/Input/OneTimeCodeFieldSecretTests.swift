import Foundation
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A masked code, or one that shows its characters.
@MainActor
private final class PinApp: @MainActor Application {
  var pin = ""
  private let mask: OneTimeCodeFieldMask

  var body: some View {
    OneTimeCodeField(text: Binding(get: { self.pin }, set: { self.pin = $0 })).mask(mask)
  }

  init(_ mask: OneTimeCodeFieldMask) {
    self.mask = mask
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `OneTimeCodeField secrets` {
  /// Types, pastes and sends into a code under `mask`, and hands the host over.
  private func entry(
    _ mask: OneTimeCodeFieldMask,
    _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
  ) async throws {
    var registry = ApplicationRegistry()
    registry.register("pin", viewports: [.desktop]) { PinApp(mask) }
    let size = TerminalSize(columns: 40, rows: 3)
    try await registry.withHeadlessHost("pin", at: .custom(size)) { host in
      for character in "zq" {
        try await host.send(.key(Key(code: .character(character))), queued: [])
        try await host.send(
          .key(Key(code: .character(character), kind: .release)), queued: [])
      }
      try await host.send(.key(Key(code: .character("j"))), queued: [.paste("xkvwzq")])
      let node = try #require(
        host.diagnostics.nodes.first { $0.viewDescription?.role == "otp" })
      try await host.deliver(
        DescribedEvent(name: "paste", value: .string("vwzqxk")), to: node.identity)
      try await host.deliver(
        DescribedEvent(name: "change", value: .string("kq-zxwv jj")), to: node.identity)
      try await body(host)
    }
  }

  @Test(arguments: [OneTimeCodeFieldMask.dot, .character("#")])
  func `a masked code is marks on the screen and in every record of the session`(
    mask: OneTimeCodeFieldMask
  ) async throws {
    try await entry(mask) { host in
      let trace = host.records.map(\.line).joined(separator: "\n")
      let projection = JSONText.string(for: host.projection)
      let screen = host.screenRows.joined(separator: "\n")
      let bytes = try #require(await String(bytes: host.writtenBytes(), encoding: .utf8))

      let secrets = [
        "xkvwzq", "vwzqxk", "kq-zxwv", "kqzxwv", "\"z\"", "\"q\"", "\"j\"", "insert z",
      ]
      let outputs = [
        ("trace", trace), ("tree", projection), ("screen", screen), ("bytes", bytes),
      ]
      let leaks = secrets.flatMap { secret in
        outputs.filter { $0.1.contains(secret) }.map { "\(secret) is in the \($0.0)" }
      }
      #expect(leaks.isEmpty)
      #expect(trace.contains("a key typed into a secret"))
      #expect(trace.contains("a paste into a secret"))
      #expect(projection.contains("••••••"))
      let mark = mask == .dot ? "•" : "#"
      #expect(
        host.screenRows[1] == "│\(mark)││\(mark)││\(mark)│ – │\(mark)││\(mark)│┃\(mark)┃")
    }
  }

  @Test
  func `a scenario's report and trace, and a replay of it, hold no masked code`()
    async throws
  {
    var registry = ApplicationRegistry()
    registry.register("pin", viewports: [.desktop]) { PinApp(.dot) }
    let directory = FileManager.default.temporaryDirectory
      .appendingPathComponent("otp-secret-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: directory) }
    try FileManager.default.createDirectory(
      at: directory, withIntermediateDirectories: true)
    let scenario = directory.appendingPathComponent("pin.scn").path
    let source = """
      app pin
      size 40x3
      type "zq"
      paste "xkvwzq"
      dump
      tree
      check
      expect text "no such text"
      """
    try source.write(toFile: scenario, atomically: true, encoding: .utf8)
    var runner = ScenarioRunner(registry: registry)
    runner.traceDirectory = directory.appendingPathComponent("traces").path

    let report = try #require(await runner.run(scenario).first)
    let file = TraceFile.path(
      forScenario: scenario, in: try #require(runner.traceDirectory))
    let trace = try String(contentsOfFile: file, encoding: .utf8)
    let replay = await Replayer.replay(
      text: trace, file: file, app: "pin", registry: registry)

    #expect(report.failures.map(\.verb) == ["expect text"])
    #expect(trace.contains("a paste into a secret"))
    #expect(replay.failures.map(\.verb) == ["usage"])
    let outputs = [
      report.json, report.description, trace, replay.json, replay.description,
    ]
    let secrets = ["xkvwzq", "\"z\"", "\"q\"", "insert z"]
    let leaked = secrets.filter { secret in outputs.contains { $0.contains(secret) } }
    #expect(leaked.isEmpty, "\(leaked) show")
  }

  @Test
  func `a code that shows its characters says them in its description`() async throws {
    try await entry(.visible) { host in
      #expect(JSONText.string(for: host.projection).contains("kqzxwv"))
    }
  }
}
