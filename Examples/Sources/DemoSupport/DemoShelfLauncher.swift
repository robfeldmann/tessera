import Foundation

/// Why a demo did not open, in a sentence to show.
struct DemoLaunchFailure: Error, Equatable {
  let reason: String
}

/// Opens a demo beside the browser.
///
/// The browser knows nothing of where: a launcher takes the demo's name and the handle an
/// earlier launch returned, and calls `done` with the new handle, if there is one to close
/// later, or with the reason nothing opened.
typealias DemoLauncher =
  @MainActor (
    _ name: String, _ previous: String?,
    _ done: @escaping @MainActor (Result<String?, DemoLaunchFailure>) -> Void
  ) -> Void

enum DemoLaunch {
  /// The launcher that runs the script named by `TESSERA_DEMO_LAUNCHER`, which the
  /// `dev:demos` task sets. Without it nothing can be opened, and the launcher says which
  /// command does. A test or a check of the browser therefore opens nothing.
  static func launcher(environment: [String: String]) -> DemoLauncher {
    guard let script = environment["TESSERA_DEMO_LAUNCHER"], !script.isEmpty else {
      return { name, _, done in
        done(
          .failure(DemoLaunchFailure(reason: "To open it: mise run dev:launch \(name)")))
      }
    }
    return run(script)
  }

  /// Runs `script NAME [HANDLE]` and reads the new handle from its output, or the reason
  /// from its error output when it fails. It does not wait: `done` is called when the script
  /// ends, and a script still running after `timeout` seconds is stopped.
  static func run(_ script: String, timeout: Int = 10) -> DemoLauncher {
    { name, previous, done in
      let files = FileManager.default
      let base = files.temporaryDirectory.appendingPathComponent(
        "tessera-launch-\(UUID())")
      let output = base.appendingPathExtension("out")
      let errors = base.appendingPathExtension("err")
      let process = Process()
      process.executableURL = URL(fileURLWithPath: script)
      process.arguments = [name] + (previous.map { [$0] } ?? [])
      process.standardInput = FileHandle.nullDevice
      do {
        try Data().write(to: output)
        try Data().write(to: errors)
        process.standardOutput = try FileHandle(forWritingTo: output)
        process.standardError = try FileHandle(forWritingTo: errors)
        process.terminationHandler = { process in
          let status = process.terminationStatus
          let line = { (url: URL) -> String? in
            let text = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
            return text.split(whereSeparator: \.isNewline).first.map(String.init)
          }
          let result: Result<String?, DemoLaunchFailure> =
            status == 0
            ? .success(line(output))
            : .failure(
              DemoLaunchFailure(
                reason: line(errors) ?? "The launcher failed (\(status))."))
          try? FileManager.default.removeItem(at: output)
          try? FileManager.default.removeItem(at: errors)
          Task { @MainActor in done(result) }
        }
        try process.run()
      } catch {
        try? files.removeItem(at: output)
        try? files.removeItem(at: errors)
        done(.failure(DemoLaunchFailure(reason: "Cannot run \(script)")))
        return
      }
      Task {
        try? await Task.sleep(for: .seconds(timeout))
        if process.isRunning {
          process.terminate()
        }
      }
    }
  }
}
