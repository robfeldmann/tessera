import TesseraCore
import TesseraLayout
import TesseraTerminalCore
import Testing

@testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// The value the program gives its rate.
private final class Model {
  var value: Double?

  init(value: Double?) {
    self.value = value
  }
}

private let columns = 20

/// A rate between two bars, in a row of `columns` cells.
private func rateGraph(
  _ rate: @escaping () -> Rate, columns: Int = columns
) -> ViewGraph {
  ViewGraph(
    root: {
      HStack(spacing: 0) {
        TextRows("|")
        rate()
        TextRows("|")
      }
    }, size: TerminalSize(columns: columns, rows: 1))
}

@MainActor
private func rateGraph(of model: Model) -> ViewGraph {
  rateGraph { Rate(model.value, unit: "row/s") }
}

@MainActor
private func line(_ graph: ViewGraph) -> String {
  drawnText(of: graph, columns: columns, rows: 1).trimmingCharacters(in: .whitespaces)
}

/// The numbers `graph`'s rate shows when the clock reads each of `instants`, in
/// milliseconds.
@MainActor
private func numbers(_ graph: ViewGraph, at instants: [Int]) -> [String] {
  instants.map { instant in
    graph.advance(to: .milliseconds(instant))
    return line(graph)
      .replacing("|", with: "")
      .replacing(" row/s", with: "")
      .trimmingCharacters(in: .whitespaces)
  }
}

/// Gives `graph`'s rate `value` at the instant its clock reads.
@MainActor
private func give(_ value: Double?, to model: Model, in graph: ViewGraph) {
  model.value = value
  graph.update()
}

private let beats = [0, 80, 160, 240, 320, 400, 480]

@Suite
@MainActor
struct RateTests {
  @Test(arguments: [
    (0, "0.0"), (7.5, "7.5"), (42.26, "42.3"), (99.94, "99.9"), (99.96, "100"),
    (104, "104"),
    (1_234, "1,234"), (12_345, "12,345"), (-1_234, "-1,234"), (999.95, "1,000"),
    (1_234_567, "1,234,567"), (-12.5, "-12.5"), (-0.04, "0.0"),
    (-99.96, "-100"),
    (1e19, "1e+19"),
  ])
  func `a number has one decimal below a hundred and none from there up`(
    value: Double, text: String
  ) {
    #expect(RateGlide.text(value) == text)
  }

  @Test
  func `a new value is reached from the number shown in six beats`() {
    let model = Model(value: 42.26)
    let graph = rateGraph(of: model)
    #expect(line(graph) == "|42.3 row/s|")

    give(88.5, to: model, in: graph)

    #expect(
      numbers(graph, at: beats)
        == ["42.3", "64.0", "77.5", "84.9", "87.9", "88.5", "88.5"])
  }

  @Test
  func `a longer value is glided to in the cells it needs`() {
    let model = Model(value: 88.5)
    let graph = rateGraph(of: model)
    _ = line(graph)

    give(1_234, to: model, in: graph)

    #expect(
      numbers(graph, at: beats) == [
        "88.5", "626", "962", "1,144", "1,219", "1,234", "1,234",
      ])
  }

  @Test
  func `a value that arrives mid-glide takes over from the number shown`() {
    let model = Model(value: 42.26)
    let graph = rateGraph(of: model)
    _ = line(graph)
    give(88.5, to: model, in: graph)
    #expect(numbers(graph, at: [80, 160]) == ["64.0", "77.5"])

    give(20, to: model, in: graph)

    #expect(
      numbers(graph, at: [160, 240, 320, 400, 480, 560, 640, 720])
        == ["77.5", "50.5", "33.6", "24.5", "20.8", "20.0", "20.0", "20.0"])
  }

  @Test
  func `a value that arrives between two beats starts its glide on the last one`() {
    let model = Model(value: 42.26)
    let graph = rateGraph(of: model)
    _ = line(graph)
    graph.advance(to: .milliseconds(170))

    give(88.5, to: model, in: graph)

    #expect(numbers(graph, at: [170, 239, 240]) == ["42.3", "42.3", "64.0"])
  }

  @Test
  func `the same value again leaves a glide running and starts none at rest`() {
    let model = Model(value: 42.26)
    let graph = rateGraph(of: model)
    _ = line(graph)
    give(88.5, to: model, in: graph)
    #expect(numbers(graph, at: [160]) == ["77.5"])

    give(88.5, to: model, in: graph)
    #expect(numbers(graph, at: [240, 480]) == ["84.9", "88.5"])

    give(88.5, to: model, in: graph)
    #expect(line(graph) == "|88.5 row/s|")
    #expect(graph.nextTick == nil)
  }

  @Test
  func `no value and a value after none show at once`() {
    let model = Model(value: nil)
    let graph = rateGraph(of: model)
    #expect(line(graph) == "|   – row/s|")

    give(12, to: model, in: graph)
    #expect(line(graph) == "|12.0 row/s|")
    #expect(graph.nextTick == nil)

    give(88.5, to: model, in: graph)
    #expect(numbers(graph, at: [80]) == ["47.9"])
    give(nil, to: model, in: graph)
    #expect(line(graph) == "|   – row/s|")
    #expect(graph.nextTick == nil)
  }

  @Test(arguments: [Double.nan, .infinity, -.infinity])
  func `a value that is not finite is none, drawn and described`(value: Double) throws {
    let model = Model(value: 42.26)
    let graph = rateGraph(of: model)
    _ = line(graph)

    give(value, to: model, in: graph)

    #expect(line(graph) == "|   – row/s|")
    #expect(graph.nextTick == nil)
    let described = try describedRoot(Rate(value, unit: "row/s"))
    #expect(described.viewDescription?.props == ["unit": .string("row/s")])
  }

  @Test
  func `a glide asks for every beat until it ends and evaluates no body`() {
    let model = Model(value: 42.26)
    let graph = rateGraph(of: model)
    _ = line(graph)
    #expect(graph.nextTick == nil)

    give(88.5, to: model, in: graph)

    for beat in stride(from: 80, through: 480, by: 80) {
      #expect(graph.nextTick == .milliseconds(beat))
      graph.advance(to: .milliseconds(beat))
      _ = line(graph)
      #expect(graph.statistics.bodyEvaluations == 0)
    }
    #expect(graph.nextTick == nil)
    #expect(graph.tickRequirements.allSatisfy { $0 == .none })
  }

  @Test
  func `a glide from a longer number gives up its cells when it ends`() {
    let model = Model(value: 12_345)
    let graph = rateGraph(of: model)
    #expect(line(graph) == "|12,345 row/s|")

    give(7.5, to: model, in: graph)
    graph.advance(to: .milliseconds(400))
    #expect(line(graph) == "|   8.8 row/s|")
    graph.advance(to: .milliseconds(480))

    #expect(line(graph) == "| 7.5 row/s|")
    #expect(graph.nextTick == nil)
  }

  @Test
  func `a number written with an exponent shows at once, and so does the one after it`() {
    let model = Model(value: 12)
    let graph = rateGraph(of: model)
    _ = line(graph)

    give(1e18, to: model, in: graph)
    #expect(line(graph) == "|1e+18 row/s|")
    #expect(graph.nextTick == nil)

    give(12, to: model, in: graph)
    #expect(line(graph) == "|12.0 row/s|")
    #expect(graph.nextTick == nil)
  }

  @Test
  func `a glide below zero keeps room for a number longer than both its ends`() {
    let model = Model(value: -150)
    let graph = rateGraph(of: model)
    _ = line(graph)

    give(0, to: model, in: graph)

    // At 80 ms the number is -79.6, and at no beat is it cut.
    #expect(
      numbers(graph, at: beats) == [
        "-150", "-79.6", "-35.6", "-11.8", "-2.0", "0.0", "0.0",
      ])
    #expect(RateGlide(from: -150, to: 0, start: 0).widest() == 5)
  }

  @Test
  func `a number passing between two that fit gives up its decimal, not itself`() {
    let narrow = Model(value: 150)
    let narrowGraph = rateGraph({ Rate(narrow.value) }, columns: 5)
    _ = drawnText(of: narrowGraph, columns: 5, rows: 1)
    give(5, to: narrow, in: narrowGraph)
    let frames = beats.map { instant in
      narrowGraph.advance(to: .milliseconds(instant))
      return drawnText(of: narrowGraph, columns: 5, rows: 1)
    }
    // Three cells between the bars: `81.9` and its like are written whole.
    #expect(frames == ["|150|", "| 82|", "| 39|", "| 16|", "|7.0|", "|5.0|", "|5.0|"])

    let wide = Model(value: 150)
    let wideGraph = rateGraph(of: wide)
    _ = line(wideGraph)
    give(5, to: wide, in: wideGraph)
    #expect(numbers(wideGraph, at: [80]) == ["81.9"])
  }

  @Test(arguments: [
    (
      150.0, 5.0,
      ["150 r/s", " 82 r/s", " 39 r/s", " 16 r/s", "7.0 r/s", "5.0 r/s", "5.0 r/s"]
    ),
    (
      5, 150,
      ["5.0 r/s", " 73 r/s", "116 r/s", "139 r/s", "148 r/s", "150 r/s", "150 r/s"]
    ),
  ])
  func `a glide between two that fit with the unit keeps the unit and its width`(
    from: Double, to: Double, expected: [String]
  ) {
    // Seven cells between the bars: both ends fit with the unit, `81.9 r/s` does not.
    let model = Model(value: from)
    let graph = rateGraph({ Rate(model.value, unit: "r/s") }, columns: 9)
    _ = drawnText(of: graph, columns: 9, rows: 1)
    give(to, to: model, in: graph)
    let frames = beats.map { instant in
      graph.advance(to: .milliseconds(instant))
      return drawnText(of: graph, columns: 9, rows: 1)
    }
    #expect(frames == expected.map { "|\($0)|" })
  }

  @Test
  func `a glide without room for the unit holds its width`() {
    let model = Model(value: 150)
    let graph = rateGraph({ Rate(model.value, unit: "r/s") }, columns: 6)
    _ = drawnText(of: graph, columns: 6, rows: 1)
    give(5, to: model, in: graph)
    let frames = beats.map { instant in
      graph.advance(to: .milliseconds(instant))
      return drawnText(of: graph, columns: 6, rows: 1)
    }
    // Four cells between the bars and three for the number at each end.
    #expect(frames.allSatisfy { $0.count == 5 }, "\(frames)")
  }

  @Test
  func `a glide above zero allows for a number longer than both its ends`() {
    #expect(RateGlide(from: 150, to: 5, start: 0).widest() == 4)
  }

  @Test(arguments: [true, false])
  func `where nothing moves for looks a new value shows at once`(isDescribed: Bool) {
    let model = Model(value: 42.26)
    let graph = rateGraph(of: model)
    var environment = EnvironmentValues()
    if isDescribed {
      environment.surfaceKind = .described
    } else {
      environment.reducesMotion = true
    }
    graph.setEnvironment(environment)
    graph.update()
    _ = line(graph)

    give(88.5, to: model, in: graph)

    #expect(line(graph) == "|88.5 row/s|")
    #expect(graph.nextTick == nil)
  }

  @Test
  func `motion turned off in a glide ends it`() {
    let model = Model(value: 42.26)
    let graph = rateGraph(of: model)
    _ = line(graph)
    give(88.5, to: model, in: graph)
    var environment = EnvironmentValues()
    environment.reducesMotion = true

    graph.setEnvironment(environment)
    graph.update()

    #expect(line(graph) == "|88.5 row/s|")
    #expect(graph.nextTick == nil)
  }

  @Test
  func `a narrow rate loses its blanks, then its unit, and never cuts a number`() {
    let narrow = [10, 9, 8, 3].map { room in
      drawnText(Rate(7.5, unit: "row/s"), columns: room, rows: 1)
    }
    #expect(narrow == [" 7.5 row/s", "7.5 row/s", "7.5", "7.5"])
    #expect(drawnText(Rate(7.5, unit: "row/s"), columns: 2, rows: 1) == "…")
    #expect(
      drawnText(Rate(1_234).environment(\.charset, .ascii), columns: 3, rows: 1) == "~")
    #expect(
      drawnText(Rate(unit: "row/s").environment(\.charset, .ascii), columns: 40, rows: 1)
        == "   - row/s")
  }

  @Test
  func `a narrow rate keeps or drops its unit for the whole glide`() {
    let model = Model(value: 7.5)
    // Eleven cells: the bars and nine, which hold the unit beside `7.5` and not beside
    // `88.5`.
    let graph = rateGraph({ Rate(model.value, unit: "row/s") }, columns: 11)
    _ = drawnText(of: graph, columns: 11, rows: 1)

    give(88.5, to: model, in: graph)

    let frames = [0, 480].map { instant in
      graph.advance(to: .milliseconds(instant))
      return drawnText(of: graph, columns: 11, rows: 1)
    }
    #expect(frames == ["| 7.5|", "|88.5|"])
  }

  @Test(
    arguments: [
      (nil, 42.26, "row/s", 10), (nil, 7.5, nil, 4), (nil, 12_345, "req/s", 12),
      (80, 42.26, "row/s", 10), (9, 7.5, "row/s", 9), (8, 7.5, "row/s", 3),
    ] as [(Int?, Double, String?, Int)])
  func `a rate takes the cells its page's sizing table gives`(
    width: Int?, value: Double, unit: String?, taken: Int
  ) {
    let size = measuredSize(
      Rate(value, unit: unit), ProposedSize(width: width, height: nil))

    #expect(size == TerminalSize(columns: taken, rows: 1))
  }

  @Test
  func `a stale, a still, and an unknown rate draw as the page draws them`() async throws
  {
    try await expect(
      Wireframe.fence("docs/design/kinds/rate.md", "stale-40"),
      profile: TerminalProfile(colors: .truecolor, theme: .probe),
      content: staleRates)
  }

  @Test
  func `without colour the unit and a stale number are dim`() async throws {
    try await expect(
      Wireframe.fence("docs/design/kinds/rate.md", "mono-40"),
      profile: TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"]),
      content: staleRates)
  }

  @Test
  func `units stand under each other in a column`() async throws {
    try await expect(
      Wireframe.fence("docs/design/kinds/rate.md", "column-40"),
      profile: TerminalProfile(colors: .truecolor, theme: .probe)
    ) {
      VStack(alignment: .leading, spacing: 0) {
        modelRow(8.4)
        modelRow(42.3)
        modelRow(104)
        modelRow(962)
      }
    }
  }
}

/// A rate that is fresh, the same one stale, one of nothing arriving, and one not known.
@MainActor
private func staleRates() -> some View {
  VStack(alignment: .leading, spacing: 0) {
    Rate(42.26, unit: "row/s")
    Rate(42.26, unit: "row/s").tone(.muted)
    Rate(0, unit: "row/s")
    Rate(unit: "row/s")
  }
}

/// How fast one model answers, between the words around its rate.
@MainActor
private func modelRow(_ value: Double) -> some View {
  HStack(spacing: 0) {
    Text([TextSpan("in", tokens: [.muted])])
    TextRows(" ")
    Rate(value, unit: "row/s")
    TextRows("  ")
    Text([TextSpan("gpt-5", tokens: [.muted])])
  }
}

/// Expects the screen `content` draws at 40 columns to be `wireframe`, cell for cell.
@MainActor
private func expect(
  _ wireframe: Wireframe, profile: TerminalProfile,
  @ViewBuilder content: @escaping @MainActor () -> some View
) async throws {
  let screen = try await screen(
    of: content, columns: 40, rows: wireframe.rowCount, profile: profile)
  let difference = wireframe.difference(
    from: screen, column: 0, row: 0, isWholeScreen: true)

  #expect(difference == nil, "\(difference.map { "\($0)" } ?? "")")
}
