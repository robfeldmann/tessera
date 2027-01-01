import Dispatch
import Foundation

// tessera-benchmarks list
// tessera-benchmarks count NAME ITERATIONS    runs the work so often and prints nothing of
//                                             its own cost, for a counter outside the process
// tessera-benchmarks time [PREFIX]            one JSON line for each benchmark
@main
struct Main {
  /// Waits for the work instead of being `async`: an async main ends the main thread, and
  /// valgrind 3.22 crashes on that.
  static func main() {
    let isDone = DispatchSemaphore(value: 0)
    Task.detached {
      do {
        try await run()
      } catch {
        write("\(error)")
        exit(1)
      }
      isDone.signal()
    }
    isDone.wait()
  }

  private static func run() async throws {
    let arguments = Array(CommandLine.arguments.dropFirst())
    switch (arguments.first, arguments.count) {
    case ("list", 1):
      for benchmark in benchmarks {
        write("\(benchmark.name) \(benchmark.iterations)")
      }
    case ("count", 3):
      guard let benchmark = benchmarks.first(where: { $0.name == arguments[1] }),
        let iterations = Int(arguments[2]), iterations > 0
      else {
        usage()
      }
      write("\(try await benchmark.run(iterations))")
    case ("time", 1...2):
      let prefix = arguments.count == 2 ? arguments[1] : ""
      for benchmark in benchmarks where benchmark.name.hasPrefix(prefix) {
        try await time(benchmark)
      }
    default:
      usage()
    }
  }

  /// Times 11 samples after a warm-up and prints the median and the spread for one iteration.
  /// A sample holds its set-up too, so it runs five times the counted iterations.
  private static func time(_ benchmark: Benchmark) async throws {
    let iterations = benchmark.iterations * 5
    _ = try await benchmark.run(iterations)
    var samples: [Double] = []
    for _ in 0..<11 {
      let start = ContinuousClock.now
      _ = try await benchmark.run(iterations)
      samples.append(
        start.duration(to: .now) / .microseconds(1) / Double(iterations))
    }
    samples.sort()
    let values = [
      "\"min_us\": \(rounded(samples[0]))", "\"median_us\": \(rounded(samples[5]))",
      "\"p90_us\": \(rounded(samples[9]))",
    ]
    write("{\"name\": \"\(benchmark.name)\", \(values.joined(separator: ", "))}")
  }

  private static func rounded(_ value: Double) -> Double {
    (value * 100).rounded() / 100
  }

  private static func write(_ line: String) {
    FileHandle.standardOutput.write(Data("\(line)\n".utf8))
  }

  private static func usage() -> Never {
    write("usage: tessera-benchmarks list | count NAME ITERATIONS | time [PREFIX]")
    exit(2)
  }
}
