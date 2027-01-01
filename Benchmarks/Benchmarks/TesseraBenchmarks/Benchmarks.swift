import Benchmark
import Workloads

/// What a frame sent to the terminal, which is work for the terminal too.
private let bytesWritten = BenchmarkMetric.custom("Bytes written")

let benchmarks: @Sendable () -> Void = {
  Benchmark.defaultConfiguration = .init(
    metrics: [.instructions, .mallocCountTotal, .wallClock],
    maxDuration: .seconds(3),
    maxIterations: 1_000,
    // How much of a rise `benchmark baseline check` lets pass, in percent. Counts repeat
    // almost exactly and time does not, so a smaller rise of time says nothing.
    thresholds: [
      .instructions: .init(relative: [.p50: 1]),
      .mallocCountTotal: .init(relative: [.p50: 0.1]),
      .wallClock: .init(relative: [.p50: 10]),
    ]
  )
  for workload in workloads {
    var configuration = Benchmark.defaultConfiguration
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
