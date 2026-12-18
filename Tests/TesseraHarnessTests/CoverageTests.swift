import Foundation
import InlineSnapshotTesting
import SnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@testable import TesseraHarness

// MARK: Fixtures

/// A view that takes focus and draws brackets around its name while it holds it.
private struct CoverageField: DescribedView {
  let name: String

  var viewDescription: ViewDescription {
    ViewDescription(role: "field", label: name)
  }

  var isFocusable: Bool {
    true
  }

  var body: some View {
    EnvironmentReader { environment in
      Text(environment.isFocused ? "[\(name)]" : " \(name) ")
    }
  }
}

private final class Counter {
  var value = 0
}

/// A view that takes no focus and declares a key that changes what the app shows.
private struct CounterKey: DescribedView {
  let counter: Counter
  var pattern = KeyPattern(.character("+"))

  var viewDescription: ViewDescription {
    ViewDescription(role: "button", label: "More")
  }

  var declaredKeys: [KeyDeclaration] {
    [KeyDeclaration(pattern, label: "more", event: DescribedEvent(name: "more"))]
  }

  var body: some View {
    Text("count \(counter.value)")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "more" else {
      return .ignored
    }
    counter.value += 1
    return .handled
  }
}

private final class ThreeFieldsApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      CoverageField(name: "name")
      CoverageField(name: "email")
      CoverageField(name: "notes")
    }
  }

  func apply(_ event: InputEvent) {}
}

private final class FiveFieldsApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(["a", "b", "c", "d", "e"], id: \.self) { CoverageField(name: $0) }
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A field that asks for focus and is cut away by a zero-height frame, so Tab skips it.
private final class ClippedFieldApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      CoverageField(name: "name")
      CoverageField(name: "ghost").frame(height: 0)
      CoverageField(name: "email")
    }
  }

  func apply(_ event: InputEvent) {}
}

private final class Tabs {
  var selected = 0
}

/// A view whose declared key `2` reveals a second field.
private struct SecondTabKey: DescribedView {
  let tabs: Tabs

  var viewDescription: ViewDescription {
    ViewDescription(role: "tab", label: "Second")
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.character("2")), label: "second",
        event: DescribedEvent(name: "select"))
    ]
  }

  var body: some View {
    Text("2: second")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "select" else {
      return .ignored
    }
    tabs.selected = 1
    return .handled
  }
}

private final class TabbedApp: Application {
  let tabs = Tabs()

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SecondTabKey(tabs: tabs)
      CoverageField(name: "first")
      if tabs.selected == 1 {
        CoverageField(name: "second")
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A focusable field next to a key that changes the screen on every press, so the search
/// finds a new state for as long as it presses it.
private final class CountingApp: Application {
  let counter = Counter()

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      CoverageField(name: "only")
      CounterKey(counter: counter)
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A view declaring a key no scenario `key` statement can spell.
private final class UnspellableKeyApp: Application {
  let counter = Counter()

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      CoverageField(name: "only")
      CounterKey(
        counter: counter, pattern: KeyPattern(.character("x"), modifiers: .hyper))
    }
  }

  func apply(_ event: InputEvent) {}
}

private final class NothingFocusableApp: Application {
  var body: some View {
    Text("nothing takes focus")
  }

  func apply(_ event: InputEvent) {}
}

/// Two fields with the same label, which a label alone cannot tell apart.
private final class TwinFieldsApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      CoverageField(name: "twin")
      CoverageField(name: "twin")
      CoverageField(name: "odd one")
    }
  }

  func apply(_ event: InputEvent) {}
}

@MainActor
private func registry() -> ApplicationRegistry {
  var registry = ApplicationRegistry()
  registry.register("three", viewports: [.desktop]) { ThreeFieldsApp() }
  registry.register("five", viewports: [.desktop]) { FiveFieldsApp() }
  registry.register("clipped", viewports: [.desktop]) { ClippedFieldApp() }
  registry.register("tabbed", viewports: [.desktop]) { TabbedApp() }
  registry.register("counting", viewports: [.desktop]) { CountingApp() }
  registry.register("unspellable", viewports: [.desktop]) { UnspellableKeyApp() }
  registry.register("nothing", viewports: [.desktop]) { NothingFocusableApp() }
  registry.register("twins", viewports: [.desktop]) { TwinFieldsApp() }
  return registry
}

@MainActor
private func run(_ arguments: String...) async -> CommandOutput {
  await HarnessCLI.run(
    arguments: arguments, registry: registry(), inputIsTerminal: false,
    outputIsTerminal: true, configuration: .default)
}

/// What `coverage --json` printed.
private struct Coverage {
  struct View {
    var label: String?
    var locator: String
    var route: [String]?  // swiftlint:disable:this discouraged_optional_collection
    var status: String
  }

  var exitCode: Int32
  var json: [String: Any]

  var views: [View] {
    (json["views"] as? [[String: Any]] ?? []).map {
      View(
        label: $0["label"] as? String, locator: $0["locator"] as? String ?? "",
        route: $0["route"] as? [String], status: $0["status"] as? String ?? "")
    }
  }

  func bound(_ name: String) -> (hit: Bool, limit: Int) {
    let bounds = json["bounds"] as? [String: Any] ?? [:]
    let bound = bounds[name] as? [String: Any] ?? [:]
    return (bound["hit"] as? Bool ?? false, bound["limit"] as? Int ?? -1)
  }
}

@MainActor
private func coverage(_ arguments: String...) async throws -> Coverage {
  let output = await HarnessCLI.run(
    arguments: ["coverage", "--json"] + arguments, registry: registry(),
    inputIsTerminal: false, outputIsTerminal: false, configuration: .default)
  let json = try #require(
    JSONSerialization.jsonObject(with: Data(output.stdout.utf8)) as? [String: Any])
  return Coverage(exitCode: output.exitCode, json: json)
}

@MainActor
private func play(_ source: String) async throws -> ScenarioReport {
  let scenario = try ScenarioParser.parse(
    source, file: "t.scn", knownApps: try registry().names())
  return await ScenarioPlayer.run(scenario, name: "t.scn", registry: registry())
}

// MARK: Tests

@MainActor
struct CoverageTests {
  @Test func `three fields are reached by Tab, and the last by the Shift-Tab shortcut`()
    async
  {
    let output = await run("coverage", "three", "30x8")
    assertInlineSnapshot(of: output.stdout, as: .lines) {
      """
      coverage three at 30x8: 3 focusable views, 3 reached, 0 unreachable (4 states searched)
        role=field label=name   key Tab
        role=field label=email  key Tab, key Tab
        role=field label=notes  key Shift+Tab
      PASS three

      """
    }
    #expect(output.exitCode == 0)
  }

  @Test func `a view revealed by a declared key is found with the route that reveals it`()
    async throws
  {
    let result = try await coverage("tabbed", "30x8")
    #expect(result.exitCode == 0)
    #expect(
      result.views.map {
        "\($0.label ?? ""): \(($0.route ?? []).joined(separator: ", "))"
      }
        == ["first: key Tab", "second: key 2, key Shift+Tab"])
  }

  @Test func `a focusable view clipped out of the focus order is unreachable and fails`()
    async throws
  {
    let output = await run("coverage", "clipped", "30x8")
    assertInlineSnapshot(of: output.stdout, as: .lines) {
      """
      coverage clipped at 30x8: 3 focusable views, 2 reached, 1 unreachable (3 states searched)
        role=field label=name   key Tab
        role=field label=ghost  unreachable
        role=field label=email  key Shift+Tab
      FAIL clipped: 1 unreachable

      """
    }
    #expect(output.exitCode == 1)

    let result = try await coverage("clipped", "30x8")
    #expect(result.exitCode == 1)
    let ghost = try #require(result.views.first { $0.label == "ghost" })
    #expect(ghost.status == "unreachable")
    #expect(ghost.route == nil)
    #expect(result.json["exitCode"] as? Int == 1)
  }

  @Test func `the depth bound is reported and views past it are unreachable`()
    async throws
  {
    let result = try await coverage("five", "30x8", "--depth", "2")
    #expect(result.bound("depth") == (true, 2))
    #expect(result.bound("states") == (false, 200))
    #expect(
      result.views.map {
        "\($0.label ?? ""): \(($0.route ?? ["-"]).joined(separator: ", "))"
      }
        == [
          "a: key Tab", "b: key Tab, key Tab", "c: -", "d: key Shift+Tab, key Shift+Tab",
          "e: key Shift+Tab",
        ])
    #expect(result.exitCode == 1)

    let text = await run("coverage", "five", "30x8", "--depth", "2")
    #expect(
      text.stdout.contains(
        "note: the search stopped at routes of 2 keys (--depth); a view listed unreachable "
          + "may have a longer route\n"))

    // With room for the longest route, the same app reports no bound and passes.
    let whole = try await coverage("five", "30x8")
    #expect(whole.bound("depth") == (false, 12))
    #expect(whole.exitCode == 0)
    #expect(whole.views.map { $0.route?.count } == [1, 2, 3, 2, 1])
  }

  @Test func `a key that always shows something new ends at the states bound, reported`()
    async throws
  {
    let result = try await coverage("counting", "30x8", "--states", "6")
    #expect(result.bound("states") == (true, 6))
    #expect(result.json["states"] as? Int == 6)
    // The one field is still reached, and the bound alone does not fail the command.
    #expect(result.views.map(\.status) == ["reached"])
    #expect(result.exitCode == 0)

    let text = await run("coverage", "counting", "30x8", "--states", "6")
    #expect(
      text.stdout.contains(
        "note: the search stopped after 6 states (--states); a view listed unreachable may "
          + "need more\n"))
  }

  @Test func `a key the scenario grammar cannot spell is reported and not pressed`()
    async throws
  {
    let result = try await coverage("unspellable", "30x8")
    let unspelled = try #require(result.json["unspelledKeys"] as? [String])
    #expect(unspelled.count == 1)
    #expect(unspelled.first?.contains("x") == true)
    #expect(result.views.map(\.status) == ["reached"])
  }

  @Test func `an application with nothing focusable passes with no views`() async {
    let output = await run("coverage", "nothing", "30x8")
    assertInlineSnapshot(of: output.stdout, as: .lines) {
      """
      coverage nothing at 30x8: 0 focusable views, 0 reached, 0 unreachable (1 state searched)
      PASS nothing

      """
    }
    #expect(output.exitCode == 0)
  }

  @Test func `views a label cannot tell apart are told apart by nth`() async throws {
    let result = try await coverage("twins", "30x8")
    #expect(
      result.views.map(\.locator) == [
        "role=field label=twin nth=0", "role=field label=twin nth=1",
        "role=field label=\"odd one\"",
      ])
  }

  @Test func `the printed route focuses its view when a scenario plays it`() async throws
  {
    for name in ["three", "tabbed", "twins"] {
      let result = try await coverage(name, "30x8")
      for view in result.views {
        let route = try #require(view.route).joined(separator: "\n")
        let report = try await play(
          "app \(name)\nsize 30x8\n\(route)\nexpect focused \(view.locator)\n")
        #expect(report.failures.isEmpty, "\(name) \(view.locator): \(report.failures)")
      }
    }
  }

  @Test func `a route shorter than the printed one does not focus the view`() async throws
  {
    let result = try await coverage("three", "30x8")
    let email = try #require(result.views.first { $0.label == "email" })
    let report = try await play(
      "app three\nsize 30x8\nkey Tab\nexpect focused \(email.locator)\n")
    #expect(report.failures.count == 1)
  }

  @Test func `a size the application cannot take is a usage error`() async {
    let output = await HarnessCLI.run(
      arguments: ["coverage", "greedy", "mobile"], registry: Fixtures.registry(),
      inputIsTerminal: false, outputIsTerminal: true, configuration: .default)
    #expect(output.exitCode == 2)
  }

  @Test func `the bounds must be whole numbers of at least 1`() async {
    for arguments in [["--depth", "0"], ["--states", "0"]] {
      let output = await runArguments(["coverage", "three"] + arguments)
      #expect(output.exitCode == 2)
      #expect(output.stderr.contains("at least 1"))
    }
  }

  @Test func `an unknown application is a usage error naming the registered ones`() async
  {
    let output = await run("coverage", "ghost")
    #expect(output.exitCode == 2)
    #expect(output.stderr.contains("unknown app `ghost`"))
  }
}

@MainActor
private func runArguments(_ arguments: [String]) async -> CommandOutput {
  await HarnessCLI.run(
    arguments: arguments, registry: registry(), inputIsTerminal: false,
    outputIsTerminal: true, configuration: .default)
}
