import Benchmark
@_spi(Kinds) import Tessera
import TesseraTerminal
import TesseraTerminalInMemory

/// The size the performance posture of the spec names.
private let screen = TerminalSize(columns: 200, rows: 50)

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
  parseBenchmarks()
  graphBenchmarks()
  frameBenchmarks()
}

// MARK: - 🎛️ Input

private func parseBenchmarks() {
  parsing("typing-1k-keys", String(repeating: "hello wrld", count: 100))
  parsing(
    "mouse-1k-moves",
    (0..<1_000).map { "\u{1B}[<35;\($0 % 200 + 1);\($0 % 50 + 1)M" }.joined())
  parsing("kitty-1k-keys", String(repeating: "\u{1B}[97;1:1u", count: 1_000))
  parsing(
    "paste-100kB",
    "\u{1B}[200~" + String(repeating: "pasted text\n", count: 8_533) + "\u{1B}[201~")
}

private func parsing(_ name: String, _ input: String) {
  let bytes = Array(input.utf8)
  Benchmark("parse/\(name)") { benchmark in
    var parser = InputParser()
    benchmark.startMeasurement()
    blackHole(parser.feed(contentsOf: bytes))
    benchmark.stopMeasurement()
  }
}

// MARK: - 🖼️ Views

/// What the views under test show, changed between frames.
private final class Model {
  var changed = 0
  var offset = 0
  var everyCell = 0
}

/// 40 rows of four texts: 160 leaves in 40 rows, the 200 nodes the spec's budget is for.
private struct Dashboard: View {
  let model: Model

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(0..<40, id: \.self) { row in
        HStack(spacing: 1) {
          Text("service-\(row)")
          Text(row == 20 ? "restarts \(model.changed)" : "restarts 0")
          Text("cpu \((row * 7 + model.everyCell) % 100)%")
          Text("the quick brown fox jumps over the lazy dog \(model.everyCell)")
        }
      }
    }
  }
}

/// 40 rows of two buttons and a text, whose labels all change: what a page of controls costs.
private struct Controls: View {
  let model: Model

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(0..<40, id: \.self) { row in
        HStack(spacing: 1) {
          Button("Restart service-\(row) again, \(model.everyCell)")
          Button("Show the log of service-\(row)").keyboardShortcut("l")
          Text("exit \(model.everyCell)")
        }
      }
    }
  }
}

/// A log of which the screen shows 50 lines, whatever it holds.
private struct Log: View {
  let model: Model
  let lines: Int

  var body: some View {
    ScrollView(
      offset: Binding(
        get: { TerminalPosition(column: 0, row: model.offset) },
        set: { model.offset = $0.row })
    ) {
      VStack(alignment: .leading, spacing: 0) {
        ForEach(0..<lines, id: \.self) { line in
          Text("12:00:\(line % 60) INFO request \(line) finished in 12 ms")
        }
      }
    }
  }
}

// MARK: - 🌳 View graph

private func graphBenchmarks() {
  Benchmark("graph/build-200-nodes") { _ in
    let model = Model()
    let graph = ViewGraph(root: { Dashboard(model: model) }, size: screen)
    graph.update()
    graph.layoutIfNeeded()
    blackHole(graph)
  }

  Benchmark("graph/update-nothing-changed") { benchmark in
    let model = Model()
    let graph = ViewGraph(root: { Dashboard(model: model) }, size: screen)
    graph.update()
    graph.layoutIfNeeded()
    benchmark.startMeasurement()
    graph.update()
    graph.layoutIfNeeded()
    benchmark.stopMeasurement()
    blackHole(graph)
  }
}

// MARK: - 🖼️ Frames

private func frameBenchmarks() {
  frame("nothing-changed", root: { Dashboard(model: $0) }, change: { _ in })
  frame("one-text-changed", root: { Dashboard(model: $0) }, change: { $0.changed = 1 })
  frame("every-row-changed", root: { Dashboard(model: $0) }, change: { $0.everyCell = 1 })
  // A change that moves what is beside it, which no check of its size can save.
  frame(
    "every-width-changed", root: { Dashboard(model: $0) },
    change: { $0.everyCell = 1_000 })
  frame("buttons-changed", root: { Controls(model: $0) }, change: { $0.everyCell = 1 })
  // A notch of the wheel, at sizes that show whether it costs what is in sight or what the
  // log holds.
  for lines in [100, 1_000, 10_000] {
    frame(
      "scroll-\(lines)-lines", root: { Log(model: $0, lines: lines) },
      change: { $0.offset = 1 })
  }
}

/// Measures the second frame of a screen: `change` the model, update and lay out the graph,
/// draw, diff against the first frame, and encode.
private func frame<Root: View>(
  _ name: String,
  root: @escaping @Sendable (Model) -> Root,
  change: @escaping @Sendable (Model) -> Void
) {
  var configuration = Benchmark.defaultConfiguration
  configuration.metrics.append(bytesWritten)
  configuration.thresholds?[bytesWritten] = .init(relative: [.p50: 0])
  Benchmark("frame/\(name)", configuration: configuration) { benchmark in
    let terminal = InMemoryTerminalSession(size: screen)
    try await terminal.withApplicationTerminal(
      configuration: .init(
        modes: [], synchronizedOutput: .enabled, colorCapability: .force(.truecolor))
    ) { session in
      let model = Model()
      let graph = ViewGraph(root: { root(model) }, size: screen)
      graph.update()
      graph.layoutIfNeeded()
      try await session.draw { graph.render(into: $0) }
      let before = await terminal.bytes.count
      benchmark.startMeasurement()
      change(model)
      graph.update()
      graph.layoutIfNeeded()
      try await session.draw { graph.render(into: $0) }
      benchmark.stopMeasurement()
      benchmark.measurement(bytesWritten, await terminal.bytes.count - before)
    }
  }
}
