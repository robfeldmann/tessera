import Foundation
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A login: a secret field alone, whose text no output may hold.
@MainActor
private final class LoginApp: @MainActor Application {
  var password = "hunter2"

  var body: some View {
    Input(text: Binding(get: { self.password }, set: { self.password = $0 })).secret()
      .suggestedText("hunter2go")
  }

  func apply(_ event: InputEvent) {}
}

/// A secret that cannot be edited, or one that can, over a plain field.
@MainActor
private final class AccountApp: @MainActor Application {
  let isReadonly: Bool
  var password = ""

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      Input(text: Binding(get: { self.password }, set: { self.password = $0 })).secret()
        .readOnly(isReadonly)
      Input(text: "name")
    }
  }

  init(isReadonly: Bool) {
    self.isReadonly = isReadonly
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
@Suite(.timeLimit(.minutes(1)))
struct `Input secrets` {
  private static let size = TerminalSize(columns: 40, rows: 2)

  /// Types, pastes and sends into a field that holds a secret, and hands the host over.
  private func login(
    _ body: @escaping @MainActor (any ScenarioHost) async throws -> Void
  ) async throws {
    var registry = ApplicationRegistry()
    registry.register("login", viewports: [.desktop]) { LoginApp() }
    try await registry.withHeadlessHost("login", at: .custom(Self.size)) { host in
      for character in "zxy" {
        try await host.send(.key(Key(code: .character(character), modifiers: [])))
        try await host.send(
          .key(Key(code: .character(character), kind: .release)))
      }
      try await host.send(.key(Key(code: .character("w"))), queued: [.paste("swordfish")])
      let node = try #require(
        host.diagnostics.nodes.first { $0.viewDescription?.role == "input" })
      try await host.deliver(
        DescribedEvent(name: "insert", value: .string("swordfish")), to: node.identity)
      try await body(host)
    }
  }

  @Test
  func `a hidden secret is dots on the screen and in every record of the session`()
    async throws
  {
    try await login { host in
      let secrets = [
        "hunter", "swordfish", "\"z\"", "\"x\"", "\"y\"", "\"w\"", "insert z",
      ]
      let trace = host.records.map(\.line).joined(separator: "\n")
      let projection = JSONText.string(for: host.projection)
      let screen = host.screenRows.joined(separator: "\n")
      let bytes = try #require(await String(bytes: host.writtenBytes(), encoding: .utf8))
      for secret in secrets {
        for (name, output) in [
          ("trace", trace), ("tree", projection), ("screen", screen), ("bytes", bytes),
        ] {
          #expect(!output.contains(secret), "\(secret) is in the \(name)")
        }
      }
      #expect(trace.contains("a key typed into a secret"))
      #expect(trace.contains("a paste into a secret"))
      #expect(host.screenRows[0].contains("••••••••••••••••••••••••••"))
      #expect(host.projection.focus.order.count == 1)
    }
  }

  @Test
  func `a revealed secret shows on the screen alone`() async throws {
    try await login { host in
      try await host.send(.key(Key(code: .character("r"), modifiers: .control)))
      let trace = host.records.map(\.line).joined(separator: "\n")
      let descriptions = host.diagnostics.nodes.compactMap(\.viewDescription)

      #expect(host.screenRows[0].contains("swordfish"))
      #expect(!trace.contains("swordfish"))
      #expect(!String(describing: descriptions).contains("swordfish"))
    }
  }

  /// The trace of `events` sent to an account whose secret has focus.
  private func trace(isReadonly: Bool, of events: [InputEvent]) async throws -> String {
    var registry = ApplicationRegistry()
    registry.register("account", viewports: [.desktop]) {
      AccountApp(isReadonly: isReadonly)
    }
    var trace = ""
    try await registry.withHeadlessHost("account", at: .custom(Self.size)) { host in
      for event in events {
        try await host.send(event)
      }
      trace = host.records.map(\.line).joined(separator: "\n")
    }
    return trace
  }

  @Test
  func `a letter let go after focus left the secret is in no record`() async throws {
    let trace = try await trace(
      isReadonly: false,
      of: [
        .key(Key(code: .character("z"))), .key(Key(code: .tab)),
        .key(Key(code: .character("z"), kind: .release)),
        .key(Key(code: .character("x"))),
        .key(Key(code: .character("x"), kind: .release)),
      ])

    #expect(!trace.contains("\"z\""))
    #expect(trace.contains("\"x\""))
  }

  @Test
  func `a number pad digit let go after focus left the secret is in no record`()
    async throws
  {
    let trace = try await trace(
      isReadonly: false,
      of: [
        .key(Key(code: .keypad(.seven), modifiers: .numLock)), .key(Key(code: .tab)),
        .key(Key(code: .keypad(.seven), modifiers: .numLock, kind: .release)),
        .key(Key(code: .keypad(.four), modifiers: .numLock)),
      ])

    #expect(!trace.contains("\"7\""))
    #expect(trace.contains("\"4\""))
  }

  @Test
  func `a paste into a secret that cannot be edited is in no record`() async throws {
    let trace = try await trace(isReadonly: true, of: [.paste("swordfish")])

    #expect(!trace.contains("swordfish"))
    #expect(trace.contains("a paste into a secret"))
  }

  @Test
  func `a described event of a secret says it is one`() {
    var entry = TextEntry("a")
    entry.isSecret = true
    let state = TextEntryState(entry)
    let inputs: [InputEvent] = [
      .key(Key(code: .character("b"))), .paste("b"),
      .key(Key(code: .character("b"), kind: .release)),
    ]

    #expect(
      inputs.map { entry.event(for: $0, state: state)?.isSecret } == [true, true, true])
    entry.isSecret = false
    #expect(entry.event(for: inputs[0], state: state)?.isSecret == false)
    #expect(entry.event(for: inputs[2], state: state) == nil)
  }
}
