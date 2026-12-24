import InlineSnapshotTesting
import TesseraCore
import TesseraLayout
import TesseraRuntime
import TesseraTerminalCore
import TesseraTerminalInput
import Testing

@_spi(Kinds) @testable import TesseraHarness
@_spi(Kinds) @testable import TesseraWidgets

/// A terminal that tells every role apart, as a styled wireframe needs.
private let probe = TerminalProfile(colors: .truecolor, theme: .probe)

/// A terminal with no colour.
private let noColour = TerminalProfile(colors: .none, environment: ["NO_COLOR": "1"])

/// A terminal with ASCII glyphs and no colour.
private let ascii = TerminalProfile(colors: .none, glyphs: .ascii)

// MARK: - The page's charts

private let week = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

@MainActor
private let smallBars = Chart(
  bars: zip([3.0, 7, 5, 9, 4, 1, 2], week).map { ChartBar($0, label: $1) }
).size(.sm)

@MainActor
private let toldBars = Chart(
  bars: [
    ChartBar(6, label: "Mon"), ChartBar(8, label: "Tue", tone: .success),
    ChartBar(0, label: "Wed"), ChartBar(12, label: "Thu", tone: .error),
    ChartBar(-2, label: "Fri"),
  ]
)
.domain(max: 10)
.marks([ChartMark(8, tone: .warning, title: "target")])
.summary("jobs per day")

@MainActor
private let barCharts = [
  smallBars, toldBars,
  Chart(bars: [2, 5, 8].map { ChartBar($0) }).size(.lg).token(.info),
]

@MainActor
private let sparkCharts = [
  Chart(spark: [3, 1, 2, 4, 4, 6, 5, 6, 4, 3, 5, 7, 6, 4, 6].map { ChartBar($0) })
    .domain(max: 7).token(.success).summary("queue wait, last 15 min"),
  Chart(spark: [ChartBar(1), ChartBar(0), ChartBar(7, tone: .error)]),
]

@MainActor
private let heatmapCharts = [
  Chart(heatmap: [
    [0, 0.25, 0.5, 0.75, 1], [0.25, 0, 0.5, 0.75, 1, 0.25], [0.5, 0.5, 0, 0.25, 1, 0.5],
    [1, 0.75, 0.5, 0.25, 0, 0], [0.25, 0.5, 0.75, 1, 0.5, 0.25],
  ])
  .cols([
    ChartCol(at: 0, label: "Sep"), ChartCol(at: 2, label: "Oct"),
    ChartCol(at: 4, label: "Nov"),
  ])
  .rows(["Mon", "", "Wed", "", "Fri"])
  .token(.success)
  .summary("412 builds"),
  Chart(heatmap: [[0.25, 0.75, 1], [0, 0.5], [1, 1, 0.5]]).size(.sm),
  Chart(heatmap: [
    [1, 1, nil, 0.5, 0.5, nil, 0.25, 0.25], [0.5, 0.5, nil, 0.75, 0.75, nil, 0, 0],
    [0.75, 0.75, nil, 0.25, 0.25, nil, 1, 1],
  ])
  .size(.sm).token(.info),
]

@MainActor
private let donutCharts = [
  Chart(donut: [
    ChartSegment(552, label: "api"), ChartSegment(288, label: "web", token: .info),
    ChartSegment(216, label: "worker", token: .pending),
    ChartSegment(144, label: "cron", token: .warning),
  ])
  .unit("req").caption("requests"),
  Chart(donut: [
    ChartSegment(40, label: "apps"), ChartSegment(24, label: "cache"),
    ChartSegment(0, label: "empty"),
  ])
  .size(.sm).unit("GB").caption("used"),
  Chart(donut: [ChartSegment(882, label: "tokens")])
    .size(.lg).token(.success).caption("tokens"),
]

private enum Form: String, CaseIterable, Sendable {
  case bars
  case donut
  case heatmap
  case spark

  @MainActor var charts: [Chart] {
    switch self {
    case .bars: barCharts
    case .donut: donutCharts
    case .heatmap: heatmapCharts
    case .spark: sparkCharts
    }
  }
}

// MARK: - Drawing

@MainActor
private func shot(
  _ charts: [Chart], part: Int? = nil, columns: Int, rows: Int,
  profile: TerminalProfile = probe
) async throws -> ScreenGrid {
  try await screen(
    of: {
      VStack(alignment: .leading, spacing: 1) {
        ForEach(charts.indices, id: \.self) { ChartCells(chart: charts[$0], part: part) }
      }
    }, columns: columns, rows: rows, profile: profile)
}

@MainActor
private func expect(
  _ charts: [Chart], part: Int? = nil, isWireframe id: String, columns: Int,
  profile: TerminalProfile = probe
) async throws {
  let wireframe = try Wireframe.fence("docs/design/kinds/chart.md", id)
  var drawn = try await shot(
    charts, part: part, columns: columns, rows: wireframe.rowCount, profile: profile)
  // The style of a blank cell with no fill shows nowhere, and the pages write it either
  // way, so where both sides are blank neither style is compared.
  var page = wireframe
  for (row, chars) in page.rows.enumerated() where drawn.rows.indices.contains(row) {
    for (column, character) in chars.enumerated() where character == " " {
      let cell = drawn.rows[row][column].cell
      guard cell.character == " ", cell.background == .default, !cell.reverse else {
        continue
      }
      drawn.rows[row][column].cell = .blank
      for keyPath in [\Wireframe.styled, \Wireframe.monochrome] {
        if var letters = page[keyPath: keyPath]?.rows[row].map(\.self),
          column < letters.count
        {
          letters[column] = "."
          page[keyPath: keyPath]?.rows[row] = String(letters)
        }
      }
    }
  }
  let difference = page.difference(
    from: drawn, column: 0, row: 0, isWholeScreen: true)
  #expect(difference == nil, "\(id): \(difference.map { "\($0)" } ?? "")")
}

/// The rows `chart` draws on a screen `columns` wide and `rows` tall, trailing blanks
/// trimmed.
@MainActor
private func rows(
  _ chart: Chart, part: Int? = nil, columns: Int = 40, rows: Int = 12,
  profile: PictureProfile = .unicode
) async throws -> [String] {
  var drawn = try await drawnPicture(
    ChartCells(chart: chart, part: part), columns: columns, rows: rows, profile: profile
  ).rows
  while drawn.last?.isEmpty == true {
    drawn.removeLast()
  }
  return drawn
}

/// The part with a reading under a pointer at `column` and `row` of `chart` as it lays
/// itself out in `width` columns.
private func part(
  _ chart: Chart, column: Int, row: Int, width: Int = 40, charset: Charset = .unicode
) -> Int? {
  chart.hoverPart(
    at: PointerEvent(
      kind: .move, position: TerminalPosition(column: column, row: row),
      size: ChartPlan(chart, width: width, charset: charset).size, charset: charset))
}

@MainActor
@Suite
struct `Chart drawing` {
  // MARK: The page's states

  @Test(arguments: [
    ("heatmap", [40, 80, 120]), ("bars", [40, 80, 120]), ("spark", [40, 80]),
  ])
  fileprivate func `draws a form as the page's wireframes`(
    name: String, widths: [Int]
  ) async throws {
    let charts = try #require(Form(rawValue: name)).charts
    for columns in widths {
      try await expect(charts, isWireframe: "\(name)-\(columns)", columns: columns)
    }
  }

  @Test(arguments: [80, 40])
  func `draws a donut as its total, its ring of shares and a legend`(
    columns: Int
  ) async throws {
    try await expect(donutCharts, isWireframe: "donut-\(columns)", columns: columns)
  }

  @Test(arguments: Form.allCases)
  fileprivate func `draws in ASCII glyphs as the page's wireframes`(
    form: Form
  ) async throws {
    try await expect(
      form.charts, isWireframe: "ascii-\(form.rawValue)-40", columns: 40, profile: ascii)
  }

  @Test(arguments: Form.allCases)
  fileprivate func `tells its parts apart without colour as the page's wireframes`(
    form: Form
  ) async throws {
    try await expect(
      form.charts, isWireframe: "no-colour-\(form.rawValue)-40", columns: 40,
      profile: noColour)
  }

  @Test
  func `cuts a donut's labels where its legend is narrow`() async throws {
    try await expect(donutCharts, isWireframe: "donut-20", columns: 20)
  }

  @Test
  func `shows a heatmap's newest columns where not all of them fit`() async throws {
    let strings = [
      "··░▒▓█░▒█·▒▓█░▒▓█░", "··█·▒▓█░▒▓█░▒█·▒▓█", "··▒▓█░▒█·▒▓█░▒▓█░▒",
    ]
    let levels: [Character: Double] = ["·": 0, "░": 0.25, "▒": 0.5, "▓": 0.75, "█": 1]
    let chart = Chart(heatmap: strings.map { $0.map { levels[$0] } })
      .rows(["Mon", "", "Wed"])
      .cols([ChartCol(at: 6, label: "Oct"), ChartCol(at: 14, label: "Nov")])
      .token(.success)
    try await expect([chart], isWireframe: "heatmap-20", columns: 20)
  }

  // MARK: Edges of the data

  @Test
  func `stands a grid with no numbers where bars, shares or points are missing`()
    async throws
  {
    try await expect(
      [Chart(bars: []).summary("runs per day")], isWireframe: "no-bars-40", columns: 40)
    try await expect(
      [Chart(donut: []).caption("requests")], isWireframe: "no-shares-40", columns: 40)
    try await expect(
      [Chart(line: [] as [Double])], isWireframe: "no-values-40", columns: 40)
    try await expect(
      [Chart(line: [] as [Double]).domain(min: 0, max: 100).unit("%")],
      isWireframe: "no-values-domain-40", columns: 40)
  }

  @Test
  func `stands a grid for a sparkline without data and draws nothing for a heatmap`()
    async throws
  {
    #expect(try await rows(Chart(spark: [])) == [String(repeating: "┈", count: 40)])
    #expect(try await rows(Chart(heatmap: [])).isEmpty)
    #expect(
      try await rows(Chart(heatmap: [[], []]).summary("none")) == ["", "", "none"])
  }

  @Test
  func `draws one value`() async throws {
    try await expect(
      [Chart(bars: [ChartBar(3, label: "Mon")])], isWireframe: "one-bar-40", columns: 40)
    try await expect(
      [Chart(line: [3.0]).unit("ms")], isWireframe: "one-value-40", columns: 40)
    #expect(try await rows(Chart(spark: [ChartBar(3)])) == ["█"])
    #expect(try await rows(Chart(heatmap: [[0.5]])) == ["▒▒"])
  }

  @Test
  func `fills bars of equal values and stubs zeros and negative values`() async throws {
    try await expect(
      [
        Chart(bars: zip([5.0, 5, 5], week).map { ChartBar($0, label: $1) }).size(.sm)
      ], isWireframe: "equal-bars-40", columns: 40)
    #expect(try await rows(Chart(spark: [ChartBar(0), ChartBar(0)])) == ["▁▁"])
    #expect(try await rows(Chart(spark: [ChartBar(-3), ChartBar(-1)])) == ["▁▁"])
    #expect(try await rows(Chart(donut: [ChartSegment(0, label: "a")])).first == "0")
  }

  @Test
  func `reads a value that is not finite as a missing one`() async throws {
    try await expect(
      [
        Chart(
          bars: zip([4.0, -3, .nan, 0, 8], week).map { ChartBar($0, label: $1) })
      ], isWireframe: "missing-bars-40", columns: 40)
    #expect(
      try await rows(
        Chart(spark: [ChartBar(.infinity), ChartBar(2), ChartBar(-.infinity)]))
        == ["▁█▁"])
    #expect(try await rows(Chart(heatmap: [[.nan, .infinity, 1]]).size(.sm)) == ["  █"])
    let donut = try await rows(
      Chart(donut: [
        ChartSegment(.nan, label: "a"), ChartSegment(.infinity, label: "b"),
        ChartSegment(1, label: "c"),
      ]).size(.sm))
    #expect(donut.first == "1")
    #expect(donut[1] == String(repeating: "█", count: 24))
    #expect(donut.dropFirst(2).map { String($0.suffix(4)) } == ["  0%", "  0%", "100%"])
    let line = try await rows(Chart(line: [1, .nan, .infinity] as [Double]), rows: 8)
    // The mark stands at the one finite point, and its value right of the plot.
    #expect(line.first?.hasPrefix("  1 ●") == true, "\(line)")
    #expect(line.first?.hasSuffix("┈ 1") == true, "\(line)")
  }

  @Test
  func `shares a donut of the largest numbers without overflowing`() async throws {
    let donut = try await rows(
      Chart(donut: [
        ChartSegment(1e308, label: "a"), ChartSegment(1e308, label: "b"),
      ]).size(.sm), profile: .noColor)
    #expect(
      donut[1] == String(repeating: "█", count: 12) + String(repeating: "░", count: 12))
    #expect(donut[0] == "2e308")
  }

  @Test
  func `draws the largest of the values that share a column`() async throws {
    let spike = Chart(bars: (0..<80).map { ChartBar($0 == 41 ? 8 : 1) }).size(.sm)
    let before = String(repeating: "▃", count: 20)
    let after = String(repeating: "▃", count: 19)
    #expect(
      try await rows(spike) == [
        String(repeating: " ", count: 20) + "█", before + "█" + after,
      ])
  }

  @Test
  func `narrows bars and drops their labels' overlaps to fit the width`() async throws {
    let narrow = try await rows(smallBars, columns: 20)
    #expect(narrow.last == "Mon   Wed   Fri  Sun")
    #expect(try await rows(smallBars, columns: 13).last == "Mon   Thu Sun")
    #expect(try await rows(smallBars, columns: 5).allSatisfy { $0.count <= 5 })
  }

  @Test(arguments: [(1, 1), (2, 3), (3, 2), (5, 1), (9, 4), (17, 40)])
  func `draws every form on a screen too narrow or too short for it`(
    columns: Int, height: Int
  ) async throws {
    let line = Chart(lines: [
      ChartSeries("p50", values: [1, 2, 3]), ChartSeries("p99", values: [4, 8, 9]),
    ])
    .labels(["a", "b", "c"]).marks([ChartMark(2, title: "goal")]).summary("s")
    let charts = barCharts + donutCharts + heatmapCharts + sparkCharts + [line]
    for chart in charts {
      for row in [0, 1, 3] {
        _ = part(chart, column: 0, row: row, width: columns)
      }
      for reading in [nil, 0, 2, 50] {
        _ = try await rows(chart, part: reading, columns: columns, rows: height)
      }
    }
    _ = ChartPlan(line, width: 0, charset: .unicode)
    _ = ChartPlan(line, width: -4, charset: .unicode)
  }

  // MARK: Plausible data

  @Test
  func `places a line's point in the column that holds its dot`() async throws {
    let drawn = try await rows(
      Chart(lines: [
        ChartSeries("p50", values: [12, 14, 13, 15, 12, 11, 13]),
        ChartSeries("p95", values: [45, 48, 50, 52, 44, 40, 61]),
        ChartSeries("p99", values: [80, 85, 90, 88, 79, 75, 82]),
      ])
      .size(.lg).unit("ms").labels(week), columns: 120, rows: 16)
    let labels = try #require(drawn.last)
    let saturday = try #require(labels.range(of: "Sat")).lowerBound
    #expect(labels.distance(from: labels.startIndex, to: saturday) == 100, "\(labels)")
  }

  @Test
  func `reads under the pointer the point whose dot the column holds`() async throws {
    // 21 points on 20 columns: point 5 is in dot column 10, so in column 5.
    let chart = Chart(line: (0...20).map(Double.init)).last(false).summary("s")
    let reading = try await rows(chart, part: 5, columns: 20).last
    #expect(reading?.drop { $0 == " " } == "5", "\(reading ?? "")")
  }

  @Test
  func `ends an area in its fill, with no mark`() async throws {
    let one = try await rows(Chart(area: [1.0, 2, 3]).size(.sm))
    #expect(!one.joined().contains("●"), "\(one)")
    let two = try await rows(
      Chart(areas: [
        ChartSeries("a", values: [1, 2]), ChartSeries("b", values: [3, 4]),
      ])
      .size(.sm))
    #expect(!two.dropFirst().joined().contains("■"), "\(two)")
  }

  @Test(arguments: [(-1.0, 90.0, "100", "−1"), (-90.0, 1.0, "1", "−100")])
  func `drops the middle of a scale that would cover one of its ends`(
    low: Double, high: Double, top: String, bottom: String
  ) async throws {
    let drawn = try await rows(Chart(line: [low, high]))
    #expect(drawn[0].drop { $0 == " " }.hasPrefix(top + " "), "\(drawn)")
    #expect(drawn[6].drop { $0 == " " }.hasPrefix(bottom + " "), "\(drawn)")
    #expect(drawn.count { $0.contains("┈") } == 2, "\(drawn)")
  }

  @Test
  func `starts a value one column wider than its bar at the bar's left edge`()
    async throws
  {
    let chart = Chart(bars: [100, 100, 80].map { ChartBar($0) }).size(.sm).unit("%")
    #expect(try await rows(chart).first == "100%100%80%")
  }

  @Test
  func `draws a heatmap value past every level as the top level`() async throws {
    #expect(try await rows(Chart(heatmap: [[1e19]])) == ["██"])
  }

  @Test
  func `wraps the names of series before it cuts one, under a wide scale`() async throws {
    let drawn = try await rows(
      Chart(lines: [
        ChartSeries("checkout", values: [10_000]), ChartSeries("payments", values: [1]),
        ChartSeries("search", values: [2]),
      ])
      .size(.sm).unit("req/s"))
    #expect(drawn[0] == "          ● checkout   ■ payments", "\(drawn)")
    #expect(drawn[1] == "          ▲ search", "\(drawn)")
  }

  @Test(arguments: [true, false])
  func `writes the first title on a row that marks share`(isLine: Bool) async throws {
    let chart =
      isLine
      ? Chart(line: [0, 10] as [Double])
      : Chart(bars: (1...5).map { ChartBar(Double($0)) })
    let drawn = try await rows(
      chart.marks([ChartMark(5, title: "target"), ChartMark(5, title: "p50")]))
    #expect(drawn.count { $0.hasSuffix(" target") } == 1, "\(drawn)")
    #expect(!drawn.joined().contains("p50"), "\(drawn)")
  }

  @Test
  func `leaves the row of the dash for no value to the dash`() async throws {
    let drawn = try await rows(
      Chart(line: [] as [Double]).domain(min: 0, max: 100)
        .marks([ChartMark(0, title: "goal")]))
    #expect(drawn.last?.hasSuffix("╌ –") == true, "\(drawn)")
  }

  // MARK: The plot's frame

  @Test(arguments: [(30, true), (20, false)])
  func `gives up a plot's scale and then its last value as it narrows`(
    columns: Int, showsLast: Bool
  ) async throws {
    let chart = Chart(line: [
      190, 170, 150, 120, 100, 110, 130, 150, 160, 165, 170, 175, 180, 182,
    ])
    .labels(["Mon", "", "", "", "Wed", "", "", "", "", "Fri", "", "", "", "Sun"])
    .unit("ms")
    let drawn = try await rows(chart, columns: columns, rows: 8)
    let wireframe = try Wireframe.fence("docs/design/kinds/chart.md", "line-\(columns)")
    #expect(drawn.count == wireframe.rowCount)
    #expect(drawn.first?.hasSuffix("● 182 ms") == showsLast, "\(drawn)")
    #expect(drawn.first?.hasSuffix("●") == !showsLast, "\(drawn)")
    #expect(!drawn.joined().contains("200"), "\(drawn)")
    #expect(
      drawn.last == (columns == 30 ? "Mon   Wed     Fri   Sun" : "Mon  Wed    Fri  Sun"))
  }

  @Test
  func `scales a plot with negative values from a round number below zero`() async throws
  {
    let drawn = try await rows(Chart(line: [-3.0, 7]), rows: 8)
    #expect(drawn[0].hasPrefix(" 8 "), "\(drawn)")
    #expect(drawn[6].hasPrefix("−3 "), "\(drawn)")
  }

  @Test
  func `draws the names of several series, their marks and a mark line`() async throws {
    let drawn = try await rows(
      Chart(lines: [
        ChartSeries("p50", values: [1, 2]), ChartSeries("p99", values: [8, 9]),
      ])
      .size(.sm).marks([ChartMark(5, title: "goal")]), rows: 6)
    assertInlineSnapshot(of: drawn.joined(separator: "\n"), as: .lines) {
      """
         ● p50   ■ p99
      10 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈■
         ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ goal
       0 ┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈┈●
      """
    }
  }

  // MARK: Readings

  @Test
  func `reads the bar under the pointer in the place of the labels`() async throws {
    let read = part(smallBars, column: 5, row: 1)
    #expect(read == 1)
    try await expect(
      [smallBars], part: read, isWireframe: "reading-bars-40", columns: 40)
  }

  @Test
  func `has no reading between bars, beside them or without a row for it`() {
    #expect(part(smallBars, column: 3, row: 1) == nil)
    #expect(part(smallBars, column: 30, row: 1) == nil)
    #expect(part(barCharts[2], column: 0, row: 1) == nil)
    #expect(part(sparkCharts[1], column: 0, row: 0) == nil)
    #expect(part(Chart(bars: []), column: 0, row: 0) == nil)
  }

  @Test
  func `writes a tip on the summary's row of a sparkline and a heatmap`() async throws {
    let spark = Chart(spark: [ChartBar(1, title: "one"), ChartBar(2, label: "b")])
      .summary("rate")
    #expect(part(spark, column: 0, row: 0) == 0)
    #expect(try await rows(spark, part: 0) == ["▅█", "one"])
    #expect(try await rows(spark, part: 1) == ["▅█", "b · 2"])

    let heatmap = Chart(heatmap: [[0, 1]]).tips([["no builds", nil]]).summary("builds")
    #expect(part(heatmap, column: 1, row: 0) == 0)
    #expect(part(heatmap, column: 2, row: 0) == nil)
    #expect(try await rows(heatmap, part: 0) == ["··██", "no builds"])
    #expect(try await rows(heatmap) == ["··██", "builds"])
    #expect(part(Chart(heatmap: [[1]]).tips([["x"]]), column: 0, row: 0) == nil)
  }

  @Test
  func `writes the part being read as the page's wireframe`() async throws {
    try await expect(
      [donutCharts[0]], part: 1, isWireframe: "reading-donut-40", columns: 40)
  }

  @Test
  func `reads a donut's share under the pointer, on the ring or in the legend`()
    async throws
  {
    let donut = donutCharts[0]
    #expect(part(donut, column: 0, row: 1) == 0)
    #expect(part(donut, column: 20, row: 1) == 1)
    #expect(part(donut, column: 39, row: 1) == 3)
    #expect(part(donut, column: 4, row: 4) == 2)
    #expect(part(donut, column: 0, row: 0) == nil)
    let drawn = try await drawnPicture(
      ChartCells(chart: donut, part: 1), columns: 40, rows: 6, profile: .roles)
    assertInlineSnapshot(of: drawn.text + "\n" + drawn.styles, as: .lines) {
      """
      1.2k req  requests
      ████████████████████████████████████████
      ■ api                      552 req   46%
      ■ web                      288 req   24%
      ■ worker                   216 req   18%
      ■ cron                     144 req   12%
      ── chars ──
      1.2k req  requests
      ████████████████████████████████████████
      ■ api                      552 req   46%
      ■ web                      288 req   24%
      ■ worker                   216 req   18%
      ■ cron                     144 req   12%
      ── style ──
      AAAAAAAA..BBBBBBBB
      CCCCCCCCCCCCCCCCCCDDDDDDDDDDEEEEEEEFFFFF
      C.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      D.AAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAGGG
      E.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      F.BBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBBB
      ── legend ──
      .  default
      A  fg=primary bold
      B  fg=secondary
      C  fg=accent
      D  fg=info
      E  fg=pending
      F  fg=warning
      G  fg=secondary bold

      """
    }
  }

  @Test
  func `writes a segment's title in the place of its row`() async throws {
    let donut = Chart(donut: [
      ChartSegment(3, label: "api", title: "api: three requests"), ChartSegment(1),
    ]).size(.sm)
    let drawn = try await rows(donut, part: 0)
    #expect(drawn[2] == "■ api: three requests")
    #expect(try await rows(donut, part: 9)[2].hasSuffix("75%"))
  }

  @Test
  func `draws a hairline and the reading of a plot's point`() async throws {
    let chart = Chart(line: [
      190, 170, 150, 120, 100, 110, 130, 150, 160, 165, 170, 175, 180, 182,
    ])
    .labels(["Mon", "", "", "", "Wed", "", "", "", "", "Fri", "", "", "", "Sun"])
    .unit("ms")
    let read = part(chart, column: 19, row: 3)
    #expect(read == 15)
    let drawn = try await rows(chart, part: read, rows: 8)
    #expect(drawn.last == "                150 ms", "\(drawn)")
    #expect(drawn.dropLast().allSatisfy { $0.count > 19 }, "\(drawn)")
    #expect(drawn[2].dropFirst(19).first == "│", "\(drawn)")
  }

  // MARK: Numbers and scales

  @Test(
    arguments: [
      (0, nil, "0"), (12.3, nil, "12.3"), (999.6, nil, "1k"), (1_200, "req", "1.2k req"),
      (-2, nil, "−2"), (1_500_000, "$", "$1.5M"), (46, "%", "46%"), (182, "ms", "182 ms"),
      (.nan, "ms", "–"),
      (999e9, nil, "999B"), (999.7e9, nil, "1e12"), (1.5e12, nil, "1.5e12"),
      (-2.04e300, "req", "−2.04e300 req"),
    ] as [(Double, String?, String)])
  func `writes a number in three digits with its unit`(
    value: Double, unit: String?, text: String
  ) {
    #expect(ChartNumber.text(value, unit: unit) == text)
  }

  @Test
  func `writes a share under one percent as less than one`() {
    #expect(ChartNumber.share(1, of: 1_000) == "<1%")
    #expect(ChartNumber.share(1, of: 3) == "33%")
  }

  @Test(
    arguments: [
      ([190.0], 0.0, 200.0), ([-3, 7], -3, 8), ([], 0, 0), ([0.011], 0, 0.012),
      ([.nan, 41], 0, 50),
    ] as [([Double], Double, Double)])
  func `rounds a plot's domain out to round numbers`(
    values: [Double], low: Double, high: Double
  ) {
    let scale = ChartScale.plot(values, marks: [], min: nil, max: nil)
    #expect(scale.min == low)
    #expect(scale.max == high)
  }
}
