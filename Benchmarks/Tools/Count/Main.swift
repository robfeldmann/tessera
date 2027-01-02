import Dispatch
import Foundation
import Workloads

/// `tessera-count NAME ROUNDS` does the work of one benchmark so often and no more, for
/// `measure.py count` to count from outside. Without arguments it lists the names.
@main
enum Main {
  /// Waits for the work instead of being `async`: an async main ends the main thread, and
  /// valgrind 3.22 crashes on that.
  static func main() {
    let arguments = CommandLine.arguments.dropFirst()
    guard let name = arguments.first else {
      let names = workloads.map { "\($0.name)\n" }.joined()
      FileHandle.standardOutput.write(Data(names.utf8))
      return
    }
    guard let workload = workloads.first(where: { $0.name == name }),
      let rounds = arguments.dropFirst().first.flatMap({ Int($0) }), rounds > 0
    else {
      fail("usage: tessera-count [NAME ROUNDS]")
    }
    let isDone = DispatchSemaphore(value: 0)
    Task.detached {
      do {
        try await workload.run(rounds, Meter())
      } catch {
        fail("\(error)")
      }
      isDone.signal()
    }
    isDone.wait()
  }

  private static func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("\(message)\n".utf8))
    exit(1)
  }
}
