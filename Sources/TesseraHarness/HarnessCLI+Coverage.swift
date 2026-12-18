import ArgumentParser
import Foundation

struct CoverageCommand: HarnessCommand {
  /// `coverage`'s JSON object.
  private struct Result: Encodable {
    struct Bound: Encodable {
      var hit: Bool
      var limit: Int
    }

    struct Bounds: Encodable {
      var depth: Bound
      var states: Bound
    }

    /// One focusable view. `route` is `null` for a view no route reaches.
    struct View: Encodable {
      enum CodingKeys: String, CodingKey {
        case label, locator, path, role, route, status
      }

      var label: String?
      var locator: String
      var path: String
      var role: String?
      var route: [String]?  // swiftlint:disable:this discouraged_optional_collection

      var status: String {
        route == nil ? "unreachable" : "reached"
      }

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
      for focus. The search is breadth-first from a launch, and at each state it presses Tab, \
      Shift-Tab, and the keys the views declare there; a view that appears only after a \
      declared key, such as a tab switch, is found by that key. Every route is replayed on a \
      fresh application, so no state carries from one branch to the next. A state is who \
      holds focus and what the projection shows, so a key that changes nothing ends its \
      branch. Each view is one line: its locator as a scenario writes it after `focus` or \
      `expect focused`, and the `key` statements that focus it, one scenario statement each. \
      A view no route focuses is `unreachable`, as a focusable view clipped out of the \
      screen is, and fails the command (exit 1).

      The search stops at --depth keys in a route and --states distinct states, and says so \
      when it does: a view reported unreachable then may have a longer route. The JSON form \
      is {"app", "bounds": {"depth": {"hit", "limit"}, "states": {"hit", "limit"}}, \
      "command": "coverage", "exitCode", "size", "states", "unspelledKeys", "views": \
      [{"label", "locator", "path", "role", "route", "status"}]}, where "route" holds the \
      statements, one per entry and `null` for an unreachable view, "status" is `reached` \
      or `unreachable`, and "unspelledKeys" lists declared keys the scenario grammar cannot \
      spell, which no route presses. Errors are those of `shot`.
      """)

  static let singleValueOptions = ["--depth", "--states"]

  @OptionGroup var output: OutputOptions
  @OptionGroup var target: PictureArguments

  @Option(
    name: .customLong("depth"),
    help: ArgumentHelp("The most keys in a route the search tries.", valueName: "n"))
  var depth = 12

  @Option(
    name: .customLong("states"),
    help: ArgumentHelp("The most distinct states the search visits.", valueName: "n"))
  var states = 200

  func validate() throws {
    guard depth >= 1 else {
      throw ValidationError(
        "`--depth` needs a whole number of at least 1, got `\(depth)`")
    }
    guard states >= 1 else {
      throw ValidationError(
        "`--states` needs a whole number of at least 1, got `\(states)`")
    }
  }

  @MainActor
  func execute(in context: HarnessCLI.Context) async -> CommandOutput {
    let found: FocusCoverage.Result
    do {
      found = try await FocusCoverage.search(
        context.registry.entry(named: target.name), at: target.viewport,
        within: FocusCoverage.Bounds(depth: depth, states: states))
    } catch {
      return HarnessCLI.refusal(for: error, command: "coverage", json: context.asJSON)
    }
    let unreachable = found.views.filter { $0.route == nil }
    let code: Int32 = unreachable.isEmpty ? 0 : 1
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
              states: Result.Bound(hit: found.statesBoundHit, limit: states)),
            exitCode: code, size: size, states: found.states,
            unspelledKeys: found.unspelledKeys,
            views: found.views.map {
              Result.View(
                label: $0.label, locator: $0.locator, path: $0.path, role: $0.role,
                route: $0.route)
            })) + "\n")
    }

    let reached = found.views.count - unreachable.count
    var lines = [
      "coverage \(name) at \(size): \(found.views.count) focusable "
        + "\(found.views.count == 1 ? "view" : "views"), \(reached) reached, "
        + "\(unreachable.count) unreachable (\(found.states) "
        + "\(found.states == 1 ? "state" : "states") searched)"
    ]
    let width = found.views.map(\.locator.count).max() ?? 0
    for view in found.views {
      let route = view.route.map {
        $0.isEmpty ? "(focused at launch)" : $0.joined(separator: ", ")
      }
      lines.append(
        "  " + view.locator.padding(toLength: width, withPad: " ", startingAt: 0) + "  "
          + (route ?? "unreachable"))
    }
    if found.depthBoundHit {
      lines.append(
        "note: the search stopped at routes of \(depth) keys (--depth); a view listed "
          + "unreachable may have a longer route")
    }
    if found.statesBoundHit {
      lines.append(
        "note: the search stopped after \(states) states (--states); a view listed "
          + "unreachable may need more")
    }
    if !found.unspelledKeys.isEmpty {
      lines.append(
        "note: declared keys no scenario `key` statement can spell were not pressed: "
          + found.unspelledKeys.joined(separator: ", "))
    }
    lines.append(
      unreachable.isEmpty
        ? "PASS \(name)"
        : "FAIL \(name): \(unreachable.count) unreachable")
    return CommandOutput(exitCode: code, stdout: lines.joined(separator: "\n") + "\n")
  }
}
