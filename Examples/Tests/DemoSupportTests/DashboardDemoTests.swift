import Tessera
import Testing

@testable import DemoSupport
@testable import TesseraHarness

/// The deploy dashboard's model, driven by keys through a headless host and read back from
/// the screen; the scenarios `dashboard-*.scn` pin the same page cell by cell.
@MainActor
struct DashboardDemoTests {
  private static let app = "deploy-dashboard"
  private static let phone = Viewport.custom(TerminalSize(columns: 40, rows: 30))

  private func key(_ character: Character, shift: Bool = false) -> InputEvent {
    .key(Key(code: .character(character), modifiers: shift ? .shift : []))
  }

  private func screen(
    at viewport: Viewport, after events: [InputEvent]
  ) async throws -> [String] {
    let rows = ScreenRows()
    try await Demos.registry().withHeadlessHost(Self.app, at: viewport) { host in
      for event in events {
        try await host.send(event)
      }
      rows.value = host.screenRows
    }
    return rows.value
  }

  private func contains(_ rows: [String], _ text: String) -> Bool {
    rows.contains { $0.contains(text) }
  }

  @Test
  func `promoting the canary asks first and then moves it to the next step`() async throws
  {
    let asked = try await screen(at: .desktop, after: [key("p")])
    #expect(contains(asked, "canary running"))
    #expect(contains(asked, "Promote v2.14.0 to 50%?"))

    let promoted = try await screen(at: .desktop, after: [key("p"), key("y")])
    #expect(contains(promoted, "canary at 50%"))
  }

  @Test
  func `escape cancels a promotion and leaves the canary where it was`() async throws {
    let cancelled = try await screen(
      at: .desktop, after: [key("p"), .key(Key(code: .escape))])
    #expect(contains(cancelled, "canary running"))
    #expect(!contains(cancelled, "canary at 50%"))
  }

  @Test
  func `picking another deploy fills the card with that deploy`() async throws {
    let rows = try await screen(
      at: .desktop, after: [key("\t"), .key(Key(code: .down))])
    #expect(contains(rows, "v2.13.2 "))
    #expect(contains(rows, "Grace Hopper"))
    #expect(!contains(rows, "Ada Lovelace  "))
  }

  @Test
  func `rolling the canary back is confirmed and shows in the head badge`() async throws {
    let rows = try await screen(
      at: .desktop, after: [key("R", shift: true), key("y")])
    #expect(contains(rows, "rolled back"))
  }

  @Test(arguments: [("Pods", "]"), ("Activity", "]]"), ("Config", "]]]")])
  func `the view keys switch tabs and the page follows`(tab: String, presses: String)
    async throws
  {
    let rows = try await screen(
      at: .desktop, after: presses.map { key($0) })
    let marks: [String: String] = [
      "Pods": "eu-west-1a", "Activity": "events", "Config": "approvers",
    ]
    let mark = try #require(marks[tab])
    #expect(contains(rows, mark), "\(tab) draws its own page")
    #expect(!contains(rows, "deploys"))
  }

  @Test
  func `resizing to 40 columns and back keeps the selected deploy`() async throws {
    let rows = ScreenRows()
    try await Demos.registry().withHeadlessHost(Self.app, at: .desktop) { host in
      try await host.send(key("\t"))
      try await host.send(.key(Key(code: .down)))
      try await host.send(.resize(TerminalSize(columns: 40, rows: 30)))
      #expect(contains(host.screenRows, "v2.13.2"))
      try await host.send(.resize(TerminalSize(columns: 120, rows: 24)))
      rows.value = host.screenRows
    }
    #expect(contains(rows.value, "Grace Hopper"))
  }

  @Test
  func `a confirm that is open when the page turns is closed and acts on nothing`()
    async throws
  {
    // Tab moves focus from the table of deploys, which has it at launch, to the card's
    // checks, whose Page Down turns the deploys page and so selects another deploy than
    // the one `p` asked about.
    let turned = try await screen(
      at: .desktop,
      after: [
        .key(Key(code: .tab)), key("p"),
        .key(Key(code: .pageDown)),
      ])
    #expect(contains(turned, "11–20 of 48 deploys"))
    #expect(!contains(turned, "Promote v2.14.0 to 50%?"))

    let confirmed = try await screen(
      at: .desktop,
      after: [
        .key(Key(code: .tab)), .key(Key(code: .tab)), key("p"),
        .key(Key(code: .pageDown)), key("y"),
      ])
    #expect(contains(confirmed, "canary running"))
    #expect(!contains(confirmed, "canary at 50%"))
  }

  @Test
  func `the dock keeps its legend on the last row of every tab at 40 columns`()
    async throws
  {
    for presses in ["", "]", "]]", "]]]"] {
      let rows = try await screen(at: Self.phone, after: presses.map { key($0) })
      #expect(rows.count == 30)
      #expect(rows[29].contains("view"), "tab after \(presses.count) presses")
      #expect(rows.allSatisfy { $0.count <= 40 }, "tab after \(presses.count) presses")
    }
  }

  @Test
  func `q quits`() async throws {
    try await Demos.registry().withHeadlessHost(Self.app, at: .desktop) { host in
      try await host.send(key("q"))
      #expect(host.isFinished)
    }
  }
}

/// The rows a host's screen showed, kept past the host's closure.
@MainActor
private final class ScreenRows {
  var value: [String] = []
}
