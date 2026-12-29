import CustomDump
import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// The catalogue's driven states against a terminal with the Kitty keyboard protocol, which
/// reports the release of a key, also of one a view took.
@MainActor
struct KeyReleaseTests {
  private func press(_ code: KeyCode) -> InputEvent {
    .key(Key(code: code))
  }

  private func release(_ code: KeyCode) -> InputEvent {
    .key(Key(code: code, kind: .release))
  }

  /// The screen the driven state of `kind` shows after `events`.
  private func screen(of kind: String, after events: [InputEvent]) async throws
    -> [String]
  {
    let rows = ScreenRows()
    let registry = Demos.registry()
    let name = "kinds/\(kind)/driven"
    try await registry.withHeadlessHost(name, at: .mobile) { host in
      for event in events {
        try await host.send(event)
      }
      rows.value = host.screenRows
    }
    return rows.value
  }

  @Test
  func `a press and release of x remove one row of the tree`() async throws {
    let pressed = try await screen(of: "tree", after: [press(.character("x"))])
    let released = try await screen(
      of: "tree", after: [press(.character("x")), release(.character("x"))])

    expectNoDifference(released, pressed)
  }

  @Test
  func `the release of Escape does not clear the code again`() async throws {
    let typed: [InputEvent] = [press(.escape), press(.character("4"))]

    let rows = try await screen(of: "otp", after: typed + [release(.escape)])

    #expect(rows.contains { $0.contains("code: 4") })
  }

  /// The press that chooses a row closes the menu, so its release arrives with no menu to
  /// keep it from the app.
  @Test
  func `the release of the key that chose a row of a menu does not reach the app`()
    async throws
  {
    let rows = try await screen(
      of: "menu",
      after: [
        press(.character("m")), release(.character("m")), press(.character(" ")),
        release(.character(" ")),
      ])

    #expect(rows.contains { $0.contains("chosen: follow off") })
    #expect(rows.contains { $0.contains("app key: none") })
  }

  @Test
  func `the release of a menu bar row's shortcut does not reach the app`() async throws {
    let shortcut = Key(code: .character("n"), modifiers: .super)
    var released = shortcut
    released.kind = .release

    let rows = try await screen(
      of: "menubar",
      after: [press(.function(10)), .key(shortcut), .key(released)])

    #expect(rows.contains { $0.contains("chosen: new") })
    #expect(rows.contains { $0.contains("app key: none") })
  }
}

/// The rows a host's screen showed, kept past the host's closure.
@MainActor
private final class ScreenRows {
  var value: [String] = []
}
