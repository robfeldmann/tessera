import Tessera
import TesseraTerminal
import TesseraTerminalInMemory

/// One thing to measure. `run` does its work `iterations` times after a fixed set-up, so a
/// caller that runs it twice with different counts can subtract the set-up.
struct Benchmark: Sendable {
  /// Runs the work and returns a number that depends on it, which keeps the optimizer from
  /// removing the work.
  typealias Run = @Sendable (_ iterations: Int) async throws -> Int

  let name: String
  /// How many iterations take about a tenth of a second on a laptop.
  let iterations: Int
  let run: Run
}

/// The size the performance posture of the spec names.
private let screen = TerminalSize(columns: 200, rows: 50)

// MARK: - 🎛️ Input

private func parsing(_ name: String, _ iterations: Int, _ input: String) -> Benchmark {
  let bytes = Array(input.utf8)
  return Benchmark(name: "parse/\(name)", iterations: iterations) { iterations in
    var parser = InputParser()
    var events = 0
    for _ in 0..<iterations {
      events += parser.feed(contentsOf: bytes).count
    }
    return events
  }
}

private let parseBenchmarks = [
  parsing("typing-1k-keys", 100, String(repeating: "hello wrld", count: 100)),
  parsing(
    "mouse-1k-moves", 30,
    (0..<1_000).map { "\u{1B}[<35;\($0 % 200 + 1);\($0 % 50 + 1)M" }.joined()),
  parsing("kitty-1k-keys", 30, String(repeating: "\u{1B}[97;1:1u", count: 1_000)),
  parsing(
    "paste-100kB", 10,
    "\u{1B}[200~" + String(repeating: "pasted text\n", count: 8_533) + "\u{1B}[201~"),
]

// MARK: - 🖼️ Frames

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

/// A frame benchmark: `iterations` times changes the model, updates and lays out the graph,
/// and, unless `draws` is false, draws a frame, diffs it against the last, and encodes it.
private func frames<Root: View>(
  _ name: String, _ iterations: Int, draws: Bool = true,
  root: @escaping @Sendable (Model) -> Root,
  change: @escaping @Sendable (Model, Int) -> Void
) -> Benchmark {
  Benchmark(name: name, iterations: iterations) { iterations in
    let terminal = InMemoryTerminalSession(size: screen)
    return try await terminal.withApplicationTerminal(
      configuration: .init(
        modes: [], synchronizedOutput: .enabled, colorCapability: .force(.truecolor))
    ) { session in
      let model = Model()
      let graph = ViewGraph(root: { root(model) }, size: screen)
      graph.update()
      graph.layoutIfNeeded()
      try await session.draw { graph.render(into: $0) }
      let before = await terminal.bytes.count
      for index in 1...iterations {
        change(model, index)
        graph.update()
        graph.layoutIfNeeded()
        if draws {
          try await session.draw { graph.render(into: $0) }
        }
      }
      return await terminal.bytes.count - before
    }
  }
}

/// A notch of the wheel over a log, at sizes that show whether it costs what is in sight or
/// what the log holds.
private func scrolling(lines: Int, _ iterations: Int) -> Benchmark {
  frames(
    "frame/scroll-\(lines)-lines", iterations, root: { Log(model: $0, lines: lines) },
    change: { $0.offset = $1 % (lines - screen.rows) })
}

private let frameBenchmarks = [
  Benchmark(name: "graph/build-200-nodes", iterations: 20) { iterations in
    var nodes = 0
    for _ in 0..<iterations {
      let model = Model()
      let graph = ViewGraph(root: { Dashboard(model: model) }, size: screen)
      graph.update()
      graph.layoutIfNeeded()
      nodes += graph.statistics.measurements
    }
    return nodes
  },
  frames(
    "graph/update-nothing-changed", 50, draws: false, root: { Dashboard(model: $0) },
    change: { _, _ in }),
  frames(
    "frame/nothing-changed", 20, root: { Dashboard(model: $0) }, change: { _, _ in }),
  frames(
    "frame/one-text-changed", 20, root: { Dashboard(model: $0) },
    change: { $0.changed = $1 % 10 }),
  frames(
    "frame/every-row-changed", 20, root: { Dashboard(model: $0) },
    change: { $0.everyCell = $1 % 10 }),
  scrolling(lines: 100, 20),
  scrolling(lines: 1_000, 10),
  scrolling(lines: 10_000, 2),
]

/// Every benchmark, in the order they are reported.
let benchmarks = parseBenchmarks + frameBenchmarks
