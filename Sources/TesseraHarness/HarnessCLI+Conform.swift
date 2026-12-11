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
      "FENCE")`, under the pin directory; PAGE is the page's path as the command was given \
      it, FENCE its `id` or its position. A fence nothing pins is held. A page whose \
      `status` is `implemented` may hold none: the command exits 1 when one does, and when \
      a pin names a fence its page does not have. Pins are searched for under the current \
      directory unless --pins names one.

      The JSON form is {"command": "conform", "dangling": [{"file", "fence", "line", \
      "page"}], "exitCode", "pages": [PAGE...]}, a PAGE being {"fences": [{"columns", \
      "id", "index", "line", "pinnedBy": ["FILE:LINE"...], "rows"}], "held": [ID...], \
      "path", "pinned": [ID...], "status"}. Only pages with wireframe fences are listed. \
      Fields are added, never removed or renamed.
      """)

  static let singleValueOptions = ["--pins"]

  @OptionGroup var output: OutputOptions

  @Option(
    name: .customLong("pins"),
    help: ArgumentHelp(
      "The directory searched for the .scn and .swift files that pin fences.",
      valueName: "dir"))
  var pins = "."

  @Argument(
    help: ArgumentHelp("A design page, or a directory of them.", valueName: "path"),
    completion: .file(extensions: ["md"]))
  var paths: [String]

  func validate() throws {
    guard !(paths + [pins]).contains(where: \.isEmpty) else {
      throw ValidationError("an empty argument is not a path")
    }
  }

  @MainActor
  func execute(in context: HarnessCLI.Context) async -> CommandOutput {
    if let missing = (paths + [pins]).first(where: {
      !FileManager.default.fileExists(atPath: $0)
    }) {
      return HarnessCLI.usage(
        "`\(missing)` is not a file or a directory", command: "conform",
        json: context.asJSON)
    }
    let report = Conformance.report(pages: paths, pinRoots: [pins])
    return CommandOutput(
      exitCode: report.exitCode,
      stdout: context.asJSON ? HarnessCLI.encode(report) + "\n" : report.text)
  }
}
