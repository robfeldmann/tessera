import Tessera
import TesseraTerminal
import TesseraTerminalInMemory

/// A piece of work to measure. `run` sets up, tells `meter` when the work starts, does it
/// `rounds` times, and tells `meter` when it ends.
public struct Workload: Sendable {
  public let name: String
  public let run: @Sendable (_ rounds: Int, _ meter: Meter) async throws -> Void
}

/// What a workload tells whoever measures it.
public struct Meter: Sendable {
  let start: @Sendable () -> Void
  let stop: @Sendable () -> Void
  let wrote: @Sendable (_ bytes: Int) -> Void

  public init(
    start: @escaping @Sendable () -> Void = {},
    stop: @escaping @Sendable () -> Void = {},
    wrote: @escaping @Sendable (_ bytes: Int) -> Void = { _ in }
  ) {
    self.start = start
    self.stop = stop
    self.wrote = wrote
  }
}

/// Every workload, in the order they are reported.
public let workloads = parsing + graphs + frames

/// The size the performance posture of the spec names.
private let screen = TerminalSize(columns: 200, rows: 50)

/// Keeps the optimizer from removing work whose result nothing else reads.
@_optimize(none)
private func keep(_ value: some Any) {}

// MARK: - ⌨️ Parsing

private let parsing = [
  parse("typing-1k-keys", String(repeating: "hello wrld", count: 100)),
  parse(
    "mouse-1k-moves",
    (0..<1_000).map { "\u{1B}[<35;\($0 % 200 + 1);\($0 % 50 + 1)M" }.joined()),
  parse("kitty-1k-keys", String(repeating: "\u{1B}[97;1:1u", count: 1_000)),
  parse(
    "paste-100kB",
    "\u{1B}[200~" + String(repeating: "pasted text\n", count: 8_533) + "\u{1B}[201~"),
]

private func parse(_ name: String, _ input: String) -> Workload {
  let bytes = Array(input.utf8)
  return Workload(name: "parse/\(name)") { rounds, meter in
    var parser = InputParser()
    meter.start()
    for _ in 0..<rounds {
      keep(parser.feed(contentsOf: bytes))
    }
    meter.stop()
  }
}

// MARK: - 🖼️ Views

/// What the views under test show, changed between frames.
private final class Model {
  var changed = 0
  var offset = 0
  var everyCell = 0
  var widened = false
}

/// 40 rows of four texts: 160 leaves in 40 rows, the 200 nodes the spec's budget is for.
private struct Dashboard: View {
  let model: Model

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ForEach(0..<40, id: \.self) { row in
        HStack(spacing: 1) {
          Text(model.widened ? "service-\(row) (degraded)" : "service-\(row)")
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

private let graphs = [
  Workload(name: "graph/build-200-nodes") { rounds, meter in
    meter.start()
    for _ in 0..<rounds {
      let model = Model()
      let graph = ViewGraph(root: { Dashboard(model: model) }, size: screen)
      graph.update()
      graph.layoutIfNeeded()
      keep(graph)
    }
    meter.stop()
  },
  Workload(name: "graph/update-nothing-changed") { rounds, meter in
    let model = Model()
    let graph = ViewGraph(root: { Dashboard(model: model) }, size: screen)
    graph.update()
    graph.layoutIfNeeded()
    meter.start()
    for _ in 0..<rounds {
      graph.update()
      graph.layoutIfNeeded()
    }
    meter.stop()
  },
]

// MARK: - 🖼️ Frames

private let frames =
  [
    frame("nothing-changed", root: { Dashboard(model: $0) }, change: { _, _ in }),
    frame(
      "one-text-changed", root: { Dashboard(model: $0) },
      change: { $0.changed = $1 % 10 }),
    frame(
      "every-row-changed", root: { Dashboard(model: $0) },
      change: { $0.everyCell = $1 % 10 }),
    // A change that moves what is beside it, which no check of its size can save.
    frame(
      "every-width-changed", root: { Dashboard(model: $0) },
      change: { $0.widened = $1 % 2 == 1 }),
    frame(
      "buttons-changed", root: { Controls(model: $0) },
      change: { $0.everyCell = $1 % 10 }),
  ]
  // A notch of the wheel, at sizes that show whether it costs what is in sight or what the
  // log holds.
  + [100, 1_000, 10_000].map { lines in
    frame(
      "scroll-\(lines)-lines", root: { Log(model: $0, lines: lines) },
      change: { $0.offset = $1 % (lines - screen.rows) })
  }

/// Draws a screen once, then measures the next frames: each time `change` the model, whose
/// first `step` is 1, update and lay out the graph, draw, diff against the last frame, and
/// encode.
private func frame<Root: View>(
  _ name: String,
  root: @escaping @Sendable (Model) -> Root,
  change: @escaping @Sendable (Model, _ step: Int) -> Void
) -> Workload {
  Workload(name: "frame/\(name)") { rounds, meter in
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
      meter.start()
      for step in 1...rounds {
        change(model, step)
        graph.update()
        graph.layoutIfNeeded()
        try await session.draw { graph.render(into: $0) }
      }
      meter.stop()
      meter.wrote(await terminal.bytes.count - before)
    }
  }
}
