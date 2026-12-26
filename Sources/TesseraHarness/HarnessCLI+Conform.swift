import ArgumentParser
import Foundation

struct ConformCommand: HarnessCommand {
  static let configuration = CommandConfiguration(
    commandName: "conform",
    abstract: "Report which wireframe fences of design pages a scenario or test pins.",
    discussion: """
      Reads the design pages under each path (a .md file, or a directory of them) and lists \
      every wireframe fence as pinned or held. A fence is pinned when a scenario has \
      `expect wireframe PAGE FENCE`, or a Swift source calls `Wireframe.fence("PAGE", \
      "FENCE")` in code (a call in a comment or a string literal pins nothing), under a \
      pin directory; PAGE is the page's path from the repository root, FENCE its `id` or \
      its position, and a page is matched by the file the path resolves to. A fence \
      nothing pins is held. A page whose `status` is `implemented` may hold none, except \
      a fence whose header says `waits=KIND`, which is reported as waiting on KIND while \
      the page KIND.md beside it does not say `cells: drawn`. The command exits 1 when \
      an `implemented` page holds a fence that waits on nothing, when a hold names no \
      kind, a kind with no page, a kind that draws, or a fence that is pinned, when a \
      pin names a fence its page does not have, when a scenario under a pin \
      directory does not parse, and when a page or a file searched for pins cannot be \
      read as UTF-8 text. Pins are searched for \
      under the current directory unless --pins names directories, and it may repeat. \
      --scenarios names the directory of the scenarios the runner runs; the .scn files \
      under it count, and those under the pin directories do not.

      The JSON form is {"command": "conform", "dangling": [{"file", "fence", "line", \
      "page"}], "exitCode", "pages": [PAGE...], "unreadable": [{"file", "line", \
      "message"}]}, a PAGE being {"fences": [{"columns", "id" (null without one), "index", \
      "line", "pinnedBy": ["FILE:LINE"...], "rows", "waitsOn" (null without a hold)}], \
      "held": [ID...], "invalid": [{"id", "message"}], "path", "pinned": [ID...], \
      "status" (null without one), "waiting": [{"id", "kind"}]}. Only pages with wireframe fences are listed. \
      Fields are added, never removed or renamed.
      """)

  static let singleValueOptions = ["--scenarios"]

  @OptionGroup var output: OutputOptions

  @Option(
    name: .customLong("pins"),
    help: ArgumentHelp(
      "A directory searched for the .swift files, and the .scn files unless --scenarios names a corpus, that pin fences.",
      valueName: "dir"))
  var pins = ["."]

  @Option(
    name: .customLong("scenarios"),
    help: ArgumentHelp(
      "The directory whose .scn files pin fences instead of those under the pin directory.",
      valueName: "dir"))
  var scenarios: String?

  @Argument(
    help: ArgumentHelp("A design page, or a directory of them.", valueName: "path"),
    completion: .file(extensions: ["md"]))
  var paths: [String]

  func validate() throws {
    guard !(paths + pins + (scenarios.map { [$0] } ?? [])).contains(where: \.isEmpty)
    else {
      throw ValidationError("an empty argument is not a path")
    }
  }

  @MainActor
  func execute(in context: HarnessCLI.Context) async -> CommandOutput {
    if let missing = (paths + pins + (scenarios.map { [$0] } ?? [])).first(where: {
      !FileManager.default.fileExists(atPath: $0)
    }) {
      return HarnessCLI.usage(
        "`\(missing)` is not a file or a directory", command: "conform",
        json: context.asJSON)
    }
    let apps: [String]
    do {
      apps = try context.registry.names()
    } catch {
      return HarnessCLI.registryFailure(error, command: "conform", json: context.asJSON)
    }
    let report = Conformance.report(
      pages: paths, pins: pins, scenarios: scenarios, knownApps: apps)
    return CommandOutput(
      exitCode: report.exitCode,
      stdout: context.asJSON ? HarnessCLI.encode(report) + "\n" : report.text)
  }
}
