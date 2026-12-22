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
  private let mask: OtpMask

  var body: some View {
    Otp(Binding(get: { self.pin }, set: { self.pin = $0 })).mask(mask)
  }

  init(_ mask: OtpMask) {
    self.mask = mask
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Otp secrets` {
  /// Types, pastes and sends into a code under `mask`, and hands the host over.
  private func entry(
    _ mask: OtpMask, _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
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

  @Test(arguments: [OtpMask.dot, .character("#")])
  func `a masked code is marks on the screen and in every record of the session`(
    mask: OtpMask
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
  func `a code that shows its characters says them in its description`() async throws {
    try await entry(.none) { host in
      #expect(JSONText.string(for: host.projection).contains("kqzxwv"))
    }
  }
}
