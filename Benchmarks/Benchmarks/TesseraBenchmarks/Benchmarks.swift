import Benchmark
import Foundation
import Workloads

/// What a frame sent to the terminal, which is work for the terminal too.
private let bytesWritten = BenchmarkMetric.custom("Bytes written")

/// Counting allocations slows each one, so a run counts them or, with this variable set,
/// which builds the library without its counter, measures time and instructions.
private let countingAllocations =
  ProcessInfo.processInfo.environment["BENCHMARK_DISABLE_MALLOC_INTERPOSER"] == nil

let benchmarks: @Sendable () -> Void = {
  Benchmark.defaultConfiguration = .init(
    metrics: countingAllocations ? [.mallocCountTotal] : [.instructions, .wallClock],
    maxDuration: .seconds(3),
    maxIterations: 1_000,
    // How much of a change `benchmark baseline check` lets pass, in percent.
    thresholds: [.mallocCountTotal: .init(relative: [.p50: 0.1])]
  )

  for workload in workloads {
    var configuration = Benchmark.defaultConfiguration
    if !countingAllocations {
      // Time is judged by the fastest run, which a busy machine moves least.
      configuration.thresholds = [
        .instructions: .init(relative: [.p50: instructionLimit(workload.name)]),
        .wallClock: .init(relative: [.p0: 20]),
      ]
    }
    if workload.name.hasPrefix("frame/") {
      configuration.metrics.append(bytesWritten)
      configuration.thresholds?[bytesWritten] = .init(relative: [.p50: 0])
    }
    Benchmark(workload.name, configuration: configuration) { benchmark in
      let meter = Meter(
        start: { benchmark.startMeasurement() },
        stop: { benchmark.stopMeasurement() },
        wrote: { benchmark.measurement(bytesWritten, $0) })
      try await workload.run(1, meter)
    }
  }
}

/// How much of a change of a benchmark's instructions passes, in percent: more than
/// unchanged code moved between runs of its own on one Mac. The system places a program's
/// memory anew in each process, and with it the work of finding things by their address,
/// which tells most in a long scroll.
private func instructionLimit(_ name: String) -> Double {
  switch name {
  case "frame/scroll-1000-lines", "frame/scroll-10000-lines": 8
  case "frame/nothing-changed", "frame/scroll-100-lines", "graph/update-nothing-changed":
    3
  default: 1
  }
}
