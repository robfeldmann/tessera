import ArgumentParser
import Foundation

struct CoverageCommand: HarnessCommand {
  /// `coverage`'s JSON object.
  private struct Result: Encodable {
    struct Bound: Encodable {
      enum CodingKeys: String, CodingKey {
        case hit, limit
      }

      var hit: Bool
      var limit: Int?

      func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(hit, forKey: .hit)
        try container.encode(limit, forKey: .limit)
      }
    }

    struct Bounds: Encodable {
      var depth: Bound
      var launches: Bound
      var states: Bound
    }

    /// One focusable view. `route` is `null` for a view that is not `reached`.
    struct View: Encodable {
      enum CodingKeys: String, CodingKey {
        case label, locator, path, role, route, status
      }

      var label: String?
      var locator: String
      var path: String
      var role: String?
      var route: [String]?  // swiftlint:disable:this discouraged_optional_collection
      var status: String

      func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(label, forKey: .label)
        try container.encode(locator, forKey: .locator)
        try container.encode(path, forKey: .path)
        try container.encode(role, forKey: .role)
        try container.encode(route, forKey: .route)
        try container.encode(status, forKey: .status)
      }
    }

    var app: String
    var bounds: Bounds
    var command = "coverage"
    var exitCode: Int32
    var launches: Int
    var size: String
    var states: Int
    var unspelledKeys: [String]
    var views: [View]
  }

  static let configuration = CommandConfiguration(
    commandName: "coverage",
    abstract: "Find the key route to each focusable view.",
    discussion: """
      Searches the registered application for the shortest key route to every view that asks \
      for focus. At each state it presses Tab, Shift-Tab, the keys the views declare there, \
      and the keys given with --key, so a view that appears only after a declared key, such \
      as a tab switch, is found by that key. A state is who holds focus and what the \
      projection shows, so a key that changes nothing ends its branch. One launch of the \
      application walks as far as the keys it has seen allow before another is started. Each \
      view is one line: its locator as a scenario writes it after `focus` or `expect \
      focused`, and the `key` statements that focus it, one scenario statement each. Each \
      route is played from a fresh launch before it is printed, so `reached` means those \
      lines followed by `expect focused LOCATOR` hold; one that does not is `unverified`, \
      because the application's response to a key depends on state the screen does not show. \
      A view shown in a visited state that no route focuses is `unreachable` when the search \
      ran to its end, which proves only that no route of the keys tried reaches it: an \
      application may handle other keys, such as PageDown in a scroll view, without \
      declaring them, and a view that no visited state shows is not listed. When a bound \
      stopped the search or the playing of routes it is `unsearched`. Each of these fails \
      the command (exit 1). Under a bound, a route is the shortest found.

      The search stops at --depth keys in a route (no bound by default), --states distinct \
      states, and --launches started applications, playing the routes included, and says so \
      when it does. The JSON form is \
      {"app", "bounds": {"depth": {"hit", "limit"}, "launches": {"hit", "limit"}, "states": \
      {"hit", "limit"}}, "command": "coverage", "exitCode", "launches", "size", "states", \
      "unspelledKeys", "views": [{"label", "locator", "path", "role", "route", "status"}]}, \
      where "limit" is `null` for no bound, "route" holds the statements, one per entry and \
      `null` unless the view is `reached`, "status" is `reached`, `unreachable`, \
      `unverified`, or `unsearched`, and "unspelledKeys" lists declared keys the scenario \
      grammar cannot \
      spell, by key name, which no route presses. Errors are those of `shot`.
      """)

  static let singleValueOptions = ["--depth", "--launches", "--states"]

  @OptionGroup var output: OutputOptions
  @OptionGroup var target: PictureArguments

  @Option(
    name: .customLong("depth"),
    help: ArgumentHelp(
      "The most keys in a route the search tries; no bound when omitted.", valueName: "n")
  )
  var depth: Int?

  @Option(
    name: .customLong("states"),
    help: ArgumentHelp("The most distinct states the search visits.", valueName: "n"))
  var states = 200

  @Option(
    name: .customLong("launches"),
    help: ArgumentHelp(
      "The most times the search starts the application.", valueName: "n"))
  var launches = 100

  @Option(
    name: .customLong("key"),
    help: ArgumentHelp(
      "A key to press at every state besides Tab, Shift+Tab, and the declared ones; "
        + "may be given more than once.",
      valueName: "name"))
  var keys: [String] = []

  func validate() throws {
    for (name, value) in [("depth", depth), ("states", states), ("launches", launches)] {
      if let value, value < 1 {
        throw ValidationError(
          "`--\(name)` needs a whole number of at least 1, got `\(value)`")
      }
    }
    for name in keys {
      do {
        _ = try KeyName.parse(name)
      } catch let failure as KeyName.Failure {
        throw ValidationError("`--key`: \(failure.message)")
      }
    }
  }

  @MainActor
  func execute(in context: HarnessCLI.Context) async -> CommandOutput {
    let found: FocusCoverage.Result
    do {
      found = try await FocusCoverage.search(
        context.registry.entry(named: target.name), at: target.viewport,
        within: FocusCoverage.Bounds(depth: depth, states: states, launches: launches),
        extraKeys: keys)
    } catch {
      return HarnessCLI.refusal(for: error, command: "coverage", json: context.asJSON)
    }
    let statuses = found.views.map(\.status.rawValue)
    let unreached = statuses.filter { $0 != "reached" }.count
    let missing = ["unreachable", "unverified", "unsearched"].compactMap { name in
      let count = statuses.filter { $0 == name }.count
      return count == 0 ? nil : "\(count) \(name)"
    }
    let missingText = missing.isEmpty ? "0 unreachable" : missing.joined(separator: ", ")
    let code: Int32 = unreached == 0 ? 0 : 1
    let size = "\(found.size.columns)x\(found.size.rows)"
    let name = target.name

    if context.asJSON {
      return CommandOutput(
        exitCode: code,
        stdout: HarnessCLI.encode(
          Result(
            app: name,
            bounds: Result.Bounds(
              depth: Result.Bound(hit: found.depthBoundHit, limit: depth),
              launches: Result.Bound(
                hit: found.launchesBoundHit || found.verificationBoundHit, limit: launches
              ),
              states: Result.Bound(hit: found.statesBoundHit, limit: states)),
            exitCode: code, launches: found.launches, size: size, states: found.states,
            unspelledKeys: found.unspelledKeys,
            views: zip(found.views, statuses).map { view, status in
              Result.View(
                label: view.label, locator: view.locator, path: view.path,
                role: view.role, route: view.route, status: status)
            })) + "\n")
    }

    let count = found.views.count
    var lines = [
      "coverage \(name) at \(size): \(count) focusable \(count == 1 ? "view" : "views"), "
        + "\(count - unreached) reached, \(missingText) "
        + "(\(found.states) \(found.states == 1 ? "state" : "states") searched, "
        + "\(found.launches) \(found.launches == 1 ? "launch" : "launches"))"
    ]
    let width = found.views.map(\.locator.count).max() ?? 0
    for (view, status) in zip(found.views, statuses) {
      let route = view.route.map {
        $0.isEmpty ? "(focused at launch)" : $0.joined(separator: ", ")
      }
      lines.append(
        "  " + view.locator.padding(toLength: width, withPad: " ", startingAt: 0) + "  "
          + (route ?? status))
    }
    if found.depthBoundHit, let depth {
      lines.append(
        "note: the search stopped at routes of \(depth) keys (--depth); raise it to "
          + "search further")
    }
    if found.statesBoundHit {
      lines.append(
        "note: the search stopped after \(states) states (--states); raise it to search "
          + "further")
    }
    if found.launchesBoundHit {
      lines.append(
        "note: the search stopped after \(launches) launches (--launches); raise it to "
          + "search further")
    }
    if found.verificationBoundHit {
      lines.append(
        "note: \(launches) launches (--launches) were not enough to play every route; "
          + "raise it to verify the rest")
    }
    if !found.isExhaustive, found.views.contains(where: { $0.status == .reached }) {
      lines.append(
        "note: a bound stopped the search, so a route is the shortest found, not "
          + "necessarily the shortest there is")
    }
    if found.views.contains(where: { $0.status == .unverified }) {
      lines.append(
        "note: a route found did not focus its view when played from a fresh launch; the "
          + "application's response to a key depends on state the screen does not show")
    }
    if !found.unspelledKeys.isEmpty {
      lines.append(
        "note: declared keys no scenario `key` statement can spell were not pressed: "
          + found.unspelledKeys.joined(separator: ", "))
    }
    lines.append(
      unreached == 0
        ? "PASS \(name)"
        : "FAIL \(name): \(missing.joined(separator: ", "))")
    return CommandOutput(exitCode: code, stdout: lines.joined(separator: "\n") + "\n")
  }
}
