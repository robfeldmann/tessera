import CustomDump
import Foundation
import InlineSnapshotTesting
import SnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import TesseraWidgets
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
      TextRows(environment.isFocused ? "[\(name)]" : " \(name) ")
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
    TextRows("count \(counter.value)")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "more" else {
      return .ignored
    }
    counter.value += 1
    return .handled
  }
}

private final class FlagFieldApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      CoverageField(name: "name")
      CoverageField(name: "🇨🇦🇺🇸🇯🇵")
    }
  }

  func apply(_ event: InputEvent) {}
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

/// Two fields around a focusable sample shown inert, as a catalogue shows one.
private final class InertSampleApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      CoverageField(name: "name")
      VStack(spacing: 0) {
        CoverageField(name: "sample")
      }
      .inert()
      CoverageField(name: "email")
    }
  }

  func apply(_ event: InputEvent) {}
}

private final class Tabs {
  var selected = 0
}

/// A view whose declared key, `2` by default, chooses a tab, the second by default.
private struct SecondTabKey: DescribedView {
  let tabs: Tabs
  var pattern = KeyPattern(.character("2"))
  var selects = 1

  var viewDescription: ViewDescription {
    ViewDescription(role: "tab", label: "Second")
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(pattern, label: "second", event: DescribedEvent(name: "select"))
    ]
  }

  var body: some View {
    TextRows("2: second")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    guard event.name == "select" else {
      return .ignored
    }
    tabs.selected = selects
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

/// Two keys at launch that each reveal a field for good, `2` the second and `3` the third,
/// so a walk that presses one can try the other at launch only from another launch.
private final class ForkedApp: Application {
  let tabs = Tabs()

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SecondTabKey(tabs: tabs)
      SecondTabKey(tabs: tabs, pattern: KeyPattern(.character("3")), selects: 2)
      CoverageField(name: "first")
      if tabs.selected == 1 {
        CoverageField(name: "second")
      }
      if tabs.selected == 2 {
        CoverageField(name: "third")
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

/// The same reveal as ``TabbedApp``, behind the key `#`, which the scenario grammar reads as
/// the start of a comment unless it is quoted.
private final class HashKeyApp: Application {
  let tabs = Tabs()

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SecondTabKey(tabs: tabs, pattern: KeyPattern(.character("#")))
      CoverageField(name: "first")
      if tabs.selected == 1 {
        CoverageField(name: "second")
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A field with no room until key `2` reveals it next to a field of the same label placed
/// before it, so the label tells the two apart only in the state where it is focused.
private final class ShiftingTwinsApp: Application {
  let tabs = Tabs()

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      SecondTabKey(tabs: tabs)
      if tabs.selected == 1 {
        CoverageField(name: "twin")
      }
      CoverageField(name: "twin").frame(height: tabs.selected == 1 ? 1 : 0)
    }
  }

  func apply(_ event: InputEvent) {}
}

/// Many fields, which Tab alone reaches in a ring longer than any small depth.
private final class ManyFieldsApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(0..<30), id: \.self) { CoverageField(name: "f\($0)") }
    }
  }

  func apply(_ event: InputEvent) {}
}

private final class HiddenMode {
  var on = false
  var revealed = false
}

/// Two declared keys: `m` toggles a mode the screen does not show, and `n` reveals a field
/// only while that mode is on.
private struct HiddenModeKeys: DescribedView {
  let mode: HiddenMode

  var viewDescription: ViewDescription {
    ViewDescription(role: "button", label: "modes")
  }

  var declaredKeys: [KeyDeclaration] {
    [
      KeyDeclaration(
        KeyPattern(.character("m")), label: "mode", event: DescribedEvent(name: "mode")),
      KeyDeclaration(
        KeyPattern(.character("n")), label: "reveal",
        event: DescribedEvent(name: "reveal")),
    ]
  }

  var body: some View {
    TextRows("modes")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    switch event.name {
    case "mode": mode.on.toggle()
    case "reveal": mode.revealed = mode.revealed || mode.on
    default: return .ignored
    }
    return .handled
  }
}

private final class HiddenModeApp: Application {
  let mode = HiddenMode()

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HiddenModeKeys(mode: mode)
      CoverageField(name: "first")
      if mode.revealed {
        CoverageField(name: "secret")
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

/// A view declaring a key that it handles and that changes nothing.
private struct NoopKey: DescribedView {
  let pattern: KeyPattern

  var viewDescription: ViewDescription {
    ViewDescription(role: "button", label: "noop")
  }

  var declaredKeys: [KeyDeclaration] {
    [KeyDeclaration(pattern, label: "noop", event: DescribedEvent(name: "noop"))]
  }

  var body: some View {
    TextRows("noop")
  }

  func receive(_ event: DescribedEvent) -> EventDisposition {
    .handled
  }
}

/// Twenty fields and ten declared keys that change nothing.
private final class NoisyApp: Application {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(0..<20), id: \.self) { CoverageField(name: "f\($0)") }
      ForEach(Array("abcdefghij"), id: \.self) {
        NoopKey(pattern: KeyPattern(.character($0)))
      }
    }
  }

  func apply(_ event: InputEvent) {}
}

/// Ten fields in a column that does not scroll, which the application turns three fields on
/// with `n` and back with `p` without declaring either key, so on a screen three rows high
/// only the first three take Tab.
private final class TurnedFieldsApp: Application {
  var first = 0

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach((0..<10).map { ($0 + first) % 10 }, id: \.self) {
        CoverageField(name: "s\($0)")
      }
    }
  }

  func apply(_ event: InputEvent) {
    guard case .key(let key) = event else {
      return
    }
    switch key.code {
    case .character("n"): first = (first + 3) % 10
    case .character("p"): first = (first + 7) % 10
    default: break
    }
  }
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
    TextRows("nothing takes focus")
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
  registry.register("flags", viewports: [.desktop]) { FlagFieldApp() }
  registry.register("five", viewports: [.desktop]) { FiveFieldsApp() }
  registry.register("clipped", viewports: [.desktop]) { ClippedFieldApp() }
  registry.register("tabbed", viewports: [.desktop]) { TabbedApp() }
  registry.register("forked", viewports: [.desktop]) { ForkedApp() }
  registry.register("counting", viewports: [.desktop]) { CountingApp() }
  registry.register("unspellable", viewports: [.desktop]) { UnspellableKeyApp() }
  registry.register("nothing", viewports: [.desktop]) { NothingFocusableApp() }
  registry.register("twins", viewports: [.desktop]) { TwinFieldsApp() }
  registry.register("hash", viewports: [.desktop]) { HashKeyApp() }
  registry.register("shifting", viewports: [.desktop]) { ShiftingTwinsApp() }
  registry.register("many", viewports: [.desktop]) { ManyFieldsApp() }
  registry.register("noisy", viewports: [.desktop]) { NoisyApp() }
  registry.register("turned", viewports: [.desktop]) { TurnedFieldsApp() }
  registry.register("hidden", viewports: [.desktop]) { HiddenModeApp() }
  registry.register("inert", viewports: [.desktop]) { InertSampleApp() }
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

  func bound(_ name: String) -> (hit: Bool, limit: Int?) {
    let bounds = json["bounds"] as? [String: Any] ?? [:]
    let bound = bounds[name] as? [String: Any] ?? [:]
    return (bound["hit"] as? Bool ?? false, bound["limit"] as? Int)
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
  @Test
  func `the text report keeps a locator made of characters that take several code units`()
    async
  {
    let output = await run("coverage", "flags", "30x8")
    expectNoDifference(
      output.stdout,
      """
      coverage flags at 30x8: 2 focusable views, 2 reached, 0 unreachable \
      (2 states searched, 2 launches)
        role=field label=name  (focused at launch)
        role=field label=🇨🇦🇺🇸🇯🇵   key Tab
      PASS flags

      """)
  }

  @Test
  func
    `the first field has focus at launch, the next is reached by Tab, the last by Shift-Tab`()
    async
  {
    let output = await run("coverage", "three", "30x8")
    assertInlineSnapshot(of: output.stdout, as: .lines) {
      """
      coverage three at 30x8: 3 focusable views, 3 reached, 0 unreachable (3 states searched, 3 launches)
        role=field label=name   (focused at launch)
        role=field label=email  key Tab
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
        == ["first: ", "second: key 2, key Tab"])
  }

  @Test func `a focusable view clipped out of the focus order is unreachable and fails`()
    async throws
  {
    let output = await run("coverage", "clipped", "30x8")
    assertInlineSnapshot(of: output.stdout, as: .lines) {
      """
      coverage clipped at 30x8: 3 focusable views, 2 reached, 1 unreachable (2 states searched, 2 launches)
        role=field label=name   (focused at launch)
        role=field label=ghost  unreachable
        role=field label=email  key Tab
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

  @Test func `a focusable view inside an inert view is not counted, and focus says why`()
    async throws
  {
    let output = await run("coverage", "inert", "30x8")
    assertInlineSnapshot(of: output.stdout, as: .lines) {
      """
      coverage inert at 30x8: 2 focusable views, 2 reached, 0 unreachable (2 states searched, 2 launches)
        role=field label=name   (focused at launch)
        role=field label=email  key Tab
      PASS inert

      """
    }
    #expect(output.exitCode == 0)

    var projection: Projection?
    let size = TerminalSize(columns: 30, rows: 8)
    try await registry().withHeadlessHost("inert", at: .custom(size)) {
      projection = $0.projection
    }
    let nodes = try #require(projection).nodes
    let sample = try #require(nodes.first { $0.label == "sample" })
    #expect(nodes.filter(\.focusable).map(\.label) == ["name", "email"])
    #expect(sample.inert == true && sample.handlerKinds.isEmpty)

    let report = try await play("app inert\nsize 30x8\nfocus label=sample\n")
    #expect(
      report.failures.map(\.message) == [
        "`\(sample.path)` (CoverageField) is inert: it takes no focus and Tab does not "
          + "reach it"
      ])
  }

  @Test func `the depth bound is reported and views past it are unsearched`()
    async throws
  {
    let result = try await coverage("five", "30x8", "--depth", "1")
    #expect(result.bound("depth") == (true, 1))
    #expect(result.bound("states") == (false, 200))
    #expect(
      result.views.map {
        "\($0.label ?? ""): \(($0.route ?? ["-"]).joined(separator: ", ")) \($0.status)"
      }
        == [
          "a:  reached", "b: key Tab reached", "c: - unsearched", "d: - unsearched",
          "e: key Shift+Tab reached",
        ])
    #expect(result.exitCode == 1)

    let text = await run("coverage", "five", "30x8", "--depth", "1")
    #expect(
      text.stdout.contains(
        "note: the search stopped at routes of 1 keys (--depth); raise it to search further\n"
      ))
    #expect(text.stdout.contains("FAIL five: 2 unsearched\n"))
    #expect(!text.stdout.contains("unreachable"))

    // With no depth bound, the same app reports none and passes.
    let whole = try await coverage("five", "30x8")
    #expect(whole.bound("depth") == (false, nil))
    #expect(whole.exitCode == 0)
    #expect(whole.views.map { $0.route?.count } == [0, 1, 2, 2, 1])
  }

  @Test func `a form longer than a Tab ring of twelve is reached at the defaults`()
    async throws
  {
    let result = try await coverage("many", "30x40")
    #expect(result.exitCode == 0)
    #expect(result.views.count == 30)
    #expect(result.views.allSatisfy { $0.status == "reached" })
    #expect(result.bound("depth") == (false, nil))
    #expect(result.bound("states") == (false, 200))
    #expect(result.bound("launches") == (false, 100))
  }

  @Test func `launches are spent on branches, not on every key of every state`()
    async throws
  {
    // Twenty fields and ten keys that change nothing: a launch per state and key would be
    // 253 launches; one walk presses the keys at each state it stands in, and playing the
    // routes shares launches between a route and its prefixes.
    let result = try await coverage("noisy", "30x40")
    #expect(result.exitCode == 0)
    #expect(result.views.count == 20)
    let launches = try #require(result.json["launches"] as? Int)
    #expect(launches <= 5, "\(launches) launches")
    #expect(result.json["states"] as? Int == 20)
  }

  @Test
  func `the launches bound is reported and leaves the views it never reached unsearched`()
    async throws
  {
    let result = try await coverage("forked", "30x8", "--launches", "1")
    #expect(result.bound("launches") == (true, 1))
    #expect(result.json["launches"] as? Int == 1)
    let text = await run("coverage", "forked", "30x8", "--launches", "1")
    #expect(
      text.stdout.contains(
        "note: the search stopped after 1 launches (--launches); raise it to search further\n"
      ))

    let whole = try await coverage("forked", "30x8")
    #expect(whole.bound("launches") == (false, 100))
  }

  @Test
  func `a view behind a key the application handles without declaring is unreachable`()
    async throws
  {
    let plain = try await coverage("turned", "30x3")
    #expect(plain.exitCode == 1)
    #expect(
      plain.views.map(\.status)
        == Array(repeating: "reached", count: 3)
        + Array(repeating: "unreachable", count: 7))
    #expect(plain.bound("states") == (false, 200))

    let keyed = try await coverage("turned", "30x3", "--key", "n")
    #expect(keyed.exitCode == 0)
    #expect(keyed.views.count == 10)
    #expect(keyed.views.allSatisfy { $0.status == "reached" })
  }

  @Test func `an unknown --key is a usage error`() async {
    let output = await runArguments(["coverage", "three", "--key", "PageSideways"])
    #expect(output.exitCode == 2)
    #expect(output.stderr.contains("unknown key `PageSideways`"))
  }

  @Test func `a key given twice, or one already tried, is pressed once`() async throws {
    let once = try await coverage("turned", "30x3", "--key", "n")
    let twice = try await coverage(
      "turned", "30x3", "--key", "n", "--key", "n", "--key", "Tab")
    #expect(twice.json["states"] as? Int == once.json["states"] as? Int)
    #expect(twice.json["launches"] as? Int == once.json["launches"] as? Int)
    #expect(twice.views.map(\.route) == once.views.map(\.route))
  }

  @Test func `a route through a key the tokenizer reads as a comment is quoted`()
    async throws
  {
    let result = try await coverage("hash", "30x8")
    #expect(
      result.views.map { ($0.route ?? []).joined(separator: ", ") }
        == ["", "key \"#\", key Tab"])
  }

  @Test func `a view's locator is the one that selects it in the state it is focused in`()
    async throws
  {
    let result = try await coverage("shifting", "30x8")
    // At launch the field with no room is the only `twin`; where it is focused another
    // `twin` stands before it, and the label alone no longer selects it.
    #expect(
      result.views.map(\.locator) == [
        "role=field label=twin nth=1", "role=field label=twin nth=0",
      ])
  }

  @Test func `the JSON form names every field of the report`() async {
    let output = await HarnessCLI.run(
      arguments: ["coverage", "clipped", "30x8", "--json", "--depth", "5"],
      registry: registry(), inputIsTerminal: false, outputIsTerminal: false,
      configuration: .default)
    assertInlineSnapshot(of: output.stdout, as: .lines) {
      """
      {"app":"clipped","bounds":{"depth":{"hit":false,"limit":5},"launches":{"hit":false,"limit":100},"states":{"hit":false,"limit":200}},"command":"coverage","exitCode":1,"launches":2,"size":"30x8","states":2,"unspelledKeys":[],"views":[{"label":"name","locator":"role=field label=name","path":"root/index(0)/index(0)","role":"field","route":[],"status":"reached"},{"label":"ghost","locator":"role=field label=ghost","path":"root/index(0)/index(1)/index(0)","role":"field","route":null,"status":"unreachable"},{"label":"email","locator":"role=field label=email","path":"root/index(0)/index(2)","role":"field","route":["key Tab"],"status":"reached"}]}

      """
    }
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
        "note: the search stopped after 6 states (--states); raise it to search further\n"
      ))
  }

  @Test func `a key the scenario grammar cannot spell is reported and not pressed`()
    async throws
  {
    let result = try await coverage("unspellable", "30x8")
    let unspelled = try #require(result.json["unspelledKeys"] as? [String])
    #expect(unspelled == ["Hyper+x"])
    #expect(result.views.map(\.status) == ["reached"])
  }

  @Test func `an application with nothing focusable passes with no views`() async {
    let output = await run("coverage", "nothing", "30x8")
    assertInlineSnapshot(of: output.stdout, as: .lines) {
      """
      coverage nothing at 30x8: 0 focusable views, 0 reached, 0 unreachable (1 state searched, 1 launch)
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
    for name in ["three", "tabbed", "twins", "hash", "shifting"] {
      let result = try await coverage(name, "30x8")
      for view in result.views {
        let route = try #require(view.route).joined(separator: "\n")
        let report = try await play(
          "app \(name)\nsize 30x8\n\(route)\nexpect focused \(view.locator)\n")
        #expect(report.failures.isEmpty, "\(name) \(view.locator): \(report.failures)")
      }
    }
  }

  @Test func `no printed route fails when a scenario plays it, whatever the app hides`()
    async throws
  {
    // `m` turns on a mode the screen does not show, and `n` reveals `secret` only in it, so
    // a route that presses `n` without `m` first reaches nothing.
    let result = try await coverage("hidden", "30x8")
    let secret = try #require(result.views.first { $0.label == "secret" })
    #expect(secret.status == "unverified")
    #expect(secret.route == nil)
    #expect(result.exitCode == 1)
    let text = await run("coverage", "hidden", "30x8")
    #expect(text.exitCode == 1)
    #expect(text.stdout.contains("secret  unverified\n"))
    #expect(text.stdout.contains("depends on state the screen does not show"))
    for view in result.views {
      guard let route = view.route else {
        continue
      }
      let report = try await play(
        "app hidden\nsize 30x8\n\(route.joined(separator: "\n"))\n"
          + "expect focused \(view.locator)\n")
      #expect(report.failures.isEmpty, "\(view.locator): \(report.failures)")
    }
  }

  @Test func `a route that does not focus its view when played fails verification`()
    async throws
  {
    let entry = try registry().entry(named: "hidden")
    let views =
      try await coverage("hidden", "30x8").json["views"] as? [[String: Any]] ?? []
    func view(_ label: String) throws -> FocusCoverage.View {
      let json = try #require(views.first { $0["label"] as? String == label })
      return FocusCoverage.View(
        path: json["path"] as? String ?? "", role: "field", label: label,
        locator: "role=field label=\(label)", route: [], status: .unsearched)
    }
    let first = try view("first")
    let secret = try view("secret")

    // The route the walk could record when the mode was already on: `n` alone does nothing
    // from a launch, and Tab leaves focus on `first`, which has it at launch.
    let broken = try await FocusCoverage.verify(
      [first, secret], along: [first.path: [], secret.path: ["n", "Tab"]], of: entry,
      at: .desktop, launchesLeft: 10)
    #expect(broken.holds == [first.path])
    #expect(broken.failed == [secret.path])

    let sound = try await FocusCoverage.verify(
      [secret], along: [secret.path: ["m", "n", "Tab"]], of: entry, at: .desktop,
      launchesLeft: 10)
    #expect(sound.holds == [secret.path])
    #expect(sound.failed.isEmpty)
  }

  @Test func `a route that is a prefix of another is checked in the other's launch`()
    async throws
  {
    let entry = try registry().entry(named: "three")
    let result = try await coverage("three", "30x8")
    let views = (result.json["views"] as? [[String: Any]] ?? []).map {
      FocusCoverage.View(
        path: $0["path"] as? String ?? "", role: "field", label: $0["label"] as? String,
        locator: $0["locator"] as? String ?? "", route: [], status: .unsearched)
    }
    let routes = Dictionary(
      uniqueKeysWithValues: zip(
        views.map(\.path), [[], ["Tab"], ["Shift+Tab"]]))
    let verification = try await FocusCoverage.verify(
      views, along: routes, of: entry, at: .desktop, launchesLeft: 10)
    #expect(verification.holds.count == 3)
    #expect(verification.launches == 2)

    let short = try await FocusCoverage.verify(
      views, along: routes, of: entry, at: .desktop, launchesLeft: 1)
    #expect(short.boundHit)
    #expect(short.launches == 1)
    #expect(short.holds.count + short.failed.count < 3)
  }

  @Test func `the shallowest states are searched first when a bound ends the search`()
    async throws
  {
    let result = try await coverage("many", "30x40", "--states", "25")
    #expect(result.bound("states") == (true, 25))
    #expect(result.exitCode == 1)
    let routes = result.views.map { ($0.route ?? []).joined(separator: ", ") }
    #expect(
      routes[23] == Array(repeating: "key Shift+Tab", count: 7).joined(separator: ", "))
    #expect(routes[29] == "key Shift+Tab")
    #expect(routes[0].isEmpty)
    #expect(routes[1] == "key Tab")
    #expect(result.views.filter { $0.status == "reached" }.count >= 24)
    let text = await run("coverage", "many", "30x40", "--states", "25")
    #expect(
      text.stdout.contains("the shortest found, not necessarily the shortest there is"))
  }

  @Test func `a route shorter than the printed one does not focus the view`() async throws
  {
    let result = try await coverage("three", "30x8")
    let email = try #require(result.views.first { $0.label == "email" })
    let report = try await play(
      "app three\nsize 30x8\nexpect focused \(email.locator)\n")
    #expect(report.failures.count == 1)
  }

  @Test func `a size the application cannot take is a usage error`() async {
    let output = await HarnessCLI.run(
      arguments: ["coverage", "greedy", "mobile"], registry: Fixtures.registry(),
      inputIsTerminal: false, outputIsTerminal: true, configuration: .default)
    #expect(output.exitCode == 2)
  }

  @Test func `the bounds must be whole numbers of at least 1`() async {
    for arguments in [["--depth", "0"], ["--states", "0"], ["--launches", "0"]] {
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
