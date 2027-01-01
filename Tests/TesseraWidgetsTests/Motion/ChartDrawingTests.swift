import Foundation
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
).controlSize(.sm)

@MainActor
private let grownBars = Chart(
  bars: zip([3.0, 7, 5, 9, 4, 1, 2, 6], week + ["Mon 2"]).map {
    ChartBar($0, label: $1)
  }
).controlSize(.sm)

@MainActor
private let toldBars = Chart(
  bars: [
    ChartBar(6, label: "Mon"), ChartBar(8, label: "Tue", tone: .success),
    ChartBar(0, label: "Wed"), ChartBar(12, label: "Thu", tone: .error),
    ChartBar(-2, label: "Fri"),
  ]
)
.domain(max: 10)
.marks([ChartMark(8, tone: .warning, label: "target")])
.summary("jobs per day")

@MainActor
private let barCharts = [
  smallBars, toldBars,
  Chart(bars: [2, 5, 8].map { ChartBar($0) }).controlSize(.lg).token(.info),
]

@MainActor
private let sparkCharts = [
  Chart(spark: [3, 1, 2, 4, 4, 6, 5, 6, 4, 3, 5, 7, 6, 4, 6].map { ChartBar($0) })
    .domain(max: 7).token(.success).summary("queue wait, past 15 min"),
  Chart(spark: [ChartBar(1), ChartBar(0), ChartBar(7, tone: .error)]),
]

@MainActor
private let heatmapCharts = [
  Chart(heatmap: [
    [0, 0.25, 0.5, 0.75, 1], [0.25, 0, 0.5, 0.75, 1, 0.25], [0.5, 0.5, 0, 0.25, 1, 0.5],
    [1, 0.75, 0.5, 0.25, 0, 0], [0.25, 0.5, 0.75, 1, 0.5, 0.25],
  ])
  .columns([
    ChartColumn(at: 0, label: "Sep"), ChartColumn(at: 2, label: "Oct"),
    ChartColumn(at: 4, label: "Nov"),
  ])
  .rows(["Mon", "", "Wed", "", "Fri"])
  .token(.success)
  .summary("412 builds"),
  Chart(heatmap: [[0.25, 0.75, 1], [0, 0.5], [1, 1, 0.5]]).controlSize(.sm),
  Chart(heatmap: [
    [1, 1, nil, 0.5, 0.5, nil, 0.25, 0.25], [0.5, 0.5, nil, 0.75, 0.75, nil, 0, 0],
    [0.75, 0.75, nil, 0.25, 0.25, nil, 1, 1],
  ])
  .controlSize(.sm).token(.info),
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
  .controlSize(.sm).unit("GB").caption("used"),
  Chart(donut: [ChartSegment(882, label: "tokens")])
    .controlSize(.lg).token(.success).caption("tokens"),
]

private let dayLabels = [
  "Mon", "", "", "", "Wed", "", "", "", "", "Fri", "", "", "", "Sun",
]

/// The latency line's values before it moves.
private let latencyBefore: [Double?] = [
  182, 170, 165, nil, 190, 175, 160, 150, 158, 166, 172, 180, 169, 182,
]

/// The latency line's values after it moves.
private let latencyAfter: [Double?] = [
  176, 171, 168, 172, 185, 180, 166, 158, 160, 171, 175, 184, 177, 190,
]

@MainActor
private func latency(_ values: [Double?]) -> Chart {
  Chart(line: values).unit("ms").labels(dayLabels)
}

@MainActor
private let areaCharts = [
  Chart(area: [18, 19, 20.5, 21, 22.4, 23.6, 24.8] as [Double])
    .domain(min: 0, max: 30).unit("GB")
    .labels(["Mon", "", "Wed", "", "Fri", "", "Sun"])
    .marks([ChartMark(20, tone: .warning, label: "quota")])
    .summary("disk used")
]

/// Two areas under one mark: the second, textured without colour, on the left of its row,
/// and the first, solid and in front, on the right.
@MainActor
private let markedAreas = Chart(areas: [
  ChartSeries("api", values: [2, 3, 3, 4, 5]),
  ChartSeries("web", values: [5, 7, 6, 8, 10]),
])
.controlSize(.md).domain(max: 10).marks([ChartMark(3, label: "quota")]).summary("jobs")

/// Two flat areas, each with a mark across it: the first in front, the second above it.
@MainActor
private let stackedAreas = Chart(areas: [
  ChartSeries("api", values: [3, 3, 3]), ChartSeries("web", values: [8, 8, 8]),
])
.controlSize(.md).domain(max: 10).marks([ChartMark(1), ChartMark(6)]).lastValue(false)
.summary(
  "jobs")

/// Two lines that cross in the middle of a short plot.
@MainActor
private let crossedSteps = Chart(lines: [
  ChartSeries("a", values: [0, 0, 10, 10]),
  ChartSeries("b", values: [10, 10, 0, 0]),
])
.controlSize(.sm)

@MainActor
private let lineCharts = [
  Chart(line: latencyBefore)
    .controlSize(.md).unit("ms").lastValue(true).labels(dayLabels)
    .summary("response time, last 7 days"),
  Chart(line: [
    ChartValue(58, label: "00h").help("Midnight"), ChartValue(61, label: "06h"),
    ChartValue(66, label: "12h").help("Noon peak"), ChartValue(nil, label: "18h"),
  ])
  .controlSize(.sm).token(.pending).unit("req/s")
  .lastValue(TextSpan("now", tokens: [.strong])),
  Chart(line: [40, 55, nil, 70, 78, 79] as [Double?])
    .controlSize(.lg).domain(min: 0, max: 100).unit("%").lastValue(false)
    .labels(["Jan", "Feb", "Mar", "Apr", "May", "Jun"])
    .marks([ChartMark(75, tone: .success, label: "goal")]),
]

@MainActor
private let seriesCharts = [
  Chart(lines: [
    ChartSeries("p50", values: [12, 14, 13, 15, 12, 11, 13]),
    ChartSeries(
      "p95", token: .pending,
      values: [45, 48, nil, 52, 44, 40, ChartValue(61).help("deploy spike")]),
    ChartSeries("p99", token: .warning, values: [80, 85, 90, 88, 79, 75, 82]),
  ])
  .controlSize(.lg).unit("ms").labels(week),
  Chart(areas: [
    ChartSeries("read", token: .info, values: [12, 30, 22, 18]),
    ChartSeries("write", token: .success, values: [4, 9, 14, 6]),
  ])
  .controlSize(.sm).unit("MB/s").labels(["06h", "12h", "18h", "24h"]),
]

/// A line that crosses nothing and breaks nowhere, then two lines that cross, one of them
/// without one value.
@MainActor
private let crossingCharts = [
  latency([62, 80, 118, 104, 96, 128, 188, 112, 84, 70, 92, 130, 148, 142]),
  Chart(lines: [
    ChartSeries(
      "read", values: [40, 66, 98, 120, nil, 110, 96, 84, 70, 58, 64, 82, 96, 104]),
    ChartSeries(
      "write",
      values: [150, 132, 112, 92, 84, 78, 88, 104, 128, 140, 122, 100, 84, 72]),
  ])
  .unit("ms").labels(dayLabels),
]

/// The area of the lines read in each of the last 27 seconds, as a pane beside a log
/// holds it `seconds` after its first picture.
@MainActor
private func linesRead(after seconds: Int) -> Chart {
  let values: [Double] = [
    229, 224, 218, 224, 240, 262, 256, 246, 240, 246, 252, 246, 234, 231, 228, 240, 252,
    268, 284, 278, 268, 259, 262, 271, 274, 262, 257, 262, 284, 305,
  ]
  var labels = [String](repeating: "", count: 27)
  labels[0] = "−26 s"
  labels[13] = "−13 s"
  labels[26] = "now"
  return Chart(area: Array(values[seconds..<seconds + 27]))
    .unit("/s").labels(labels).summary("lines read")
}

private enum Form: String, CaseIterable, Sendable {
  case area
  case bars
  case donut
  case heatmap
  case line
  case series
  case spark

  @MainActor var charts: [Chart] {
    switch self {
    case .area: areaCharts
    case .bars: barCharts
    case .donut: donutCharts
    case .heatmap: heatmapCharts
    case .line: lineCharts
    case .series: seriesCharts
    case .spark: sparkCharts
    }
  }
}

// MARK: - Drawing

/// The view of `charts`, one under another with a blank row between, each with the
/// reading of `part`.
@MainActor
private func stack(_ charts: [Chart], part: Int? = nil) -> some View {
  VStack(alignment: .leading, spacing: 1) {
    ForEach(charts.indices, id: \.self) { ChartCells(chart: charts[$0], part: part) }
  }
}

/// Expects `view`, on a screen of the size of `page`, to be that wireframe.
@MainActor
private func expect(
  view: some View, is page: Wireframe, profile: TerminalProfile = probe
) async throws {
  var drawn = try await screen(
    of: { view }, columns: page.columns, rows: page.rowCount, profile: profile)
  // The style of a blank cell with no fill shows nowhere, and the pages write it either
  // way, so where both sides are blank neither style is compared.
  var wanted = page
  // The label over a soft fill is whichever of the background and the foreground reads
  // better on the shade, which under the probe colors is the foreground.
  for (letter, words) in wanted.styled?.legend ?? [:]
  where words.contains(where: { $0.hasPrefix("bg=soft(") }) {
    wanted.styled?.legend[letter] = words.subtracting(["fg=contrast"])
  }
  for (row, chars) in wanted.rows.enumerated() where drawn.rows.indices.contains(row) {
    for (column, character) in chars.enumerated() where character == " " {
      let cell = drawn.rows[row][column].cell
      guard cell.character == " ", cell.background == .default, !cell.reverse else {
        continue
      }
      drawn.rows[row][column].cell = .blank
      for keyPath in [\Wireframe.styled, \Wireframe.monochrome] {
        if var letters = wanted[keyPath: keyPath]?.rows[row].map(\.self),
          column < letters.count
        {
          letters[column] = "."
          wanted[keyPath: keyPath]?.rows[row] = String(letters)
        }
      }
    }
  }
  let difference = wanted.difference(
    from: drawn, column: 0, row: 0, isWholeScreen: true)
  #expect(difference == nil, "\(page.id ?? ""): \(difference.map { "\($0)" } ?? "")")
}

@MainActor
private func expect(
  _ charts: [Chart], part: Int? = nil, is page: Wireframe,
  profile: TerminalProfile = probe
) async throws {
  try await expect(view: stack(charts, part: part), is: page, profile: profile)
}

/// The rows `chart` draws on a screen `columns` wide and `rows` tall, trailing blanks
/// trimmed.
@MainActor
private func rows(
  _ chart: Chart, part: Int? = nil, columns: Int = 40, rows: Int = 12,
  profile: PictureProfile = .unicode, lineStyle: ChartLineStyle = .braille
) async throws -> [String] {
  var drawn = try await drawnPicture(
    ChartCells(chart: chart, part: part).chartLineStyle(lineStyle), columns: columns,
    rows: rows, profile: profile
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
      size: ChartPlan(chart, width: width, charset: charset, wording: Wording()).size,
      charset: charset))
}

@MainActor
@Suite
struct `Chart drawing` {
  // MARK: The page's states

  @Test(arguments: [
    (
      Form.area,
      try Wireframe.fence("docs/design/kinds/chart.md", "area-80")
    ),
    (
      Form.area,
      try Wireframe.fence("docs/design/kinds/chart.md", "area-40")
    ),
    (
      Form.area,
      try Wireframe.fence("docs/design/kinds/chart.md", "area-120")
    ),
    (
      Form.bars,
      try Wireframe.fence("docs/design/kinds/chart.md", "bars-80")
    ),
    (
      Form.bars,
      try Wireframe.fence("docs/design/kinds/chart.md", "bars-40")
    ),
    (
      Form.bars,
      try Wireframe.fence("docs/design/kinds/chart.md", "bars-120")
    ),
    (
      Form.donut,
      try Wireframe.fence("docs/design/kinds/chart.md", "donut-80")
    ),
    (
      Form.donut,
      try Wireframe.fence("docs/design/kinds/chart.md", "donut-40")
    ),
    (
      Form.donut,
      try Wireframe.fence("docs/design/kinds/chart.md", "donut-120")
    ),
    (
      Form.heatmap,
      try Wireframe.fence("docs/design/kinds/chart.md", "heatmap-80")
    ),
    (
      Form.heatmap,
      try Wireframe.fence("docs/design/kinds/chart.md", "heatmap-40")
    ),
    (
      Form.heatmap,
      try Wireframe.fence("docs/design/kinds/chart.md", "heatmap-120")
    ),
    (
      Form.line,
      try Wireframe.fence("docs/design/kinds/chart.md", "line-80")
    ),
    (
      Form.line,
      try Wireframe.fence("docs/design/kinds/chart.md", "line-40")
    ),
    (
      Form.line,
      try Wireframe.fence("docs/design/kinds/chart.md", "line-120")
    ),
    (
      Form.series,
      try Wireframe.fence("docs/design/kinds/chart.md", "series-80")
    ),
    (
      Form.series,
      try Wireframe.fence("docs/design/kinds/chart.md", "series-40")
    ),
    (
      Form.series,
      try Wireframe.fence("docs/design/kinds/chart.md", "series-120")
    ),
    (
      Form.spark,
      try Wireframe.fence("docs/design/kinds/chart.md", "spark-80")
    ),
    (
      Form.spark,
      try Wireframe.fence("docs/design/kinds/chart.md", "spark-40")
    ),
    (
      Form.spark,
      try Wireframe.fence("docs/design/kinds/chart.md", "spark-120")
    ),
  ])
  fileprivate func `draws a form as the page's wireframes`(
    form: Form, page: Wireframe
  ) async throws {
    try await expect(form.charts, is: page)
  }

  @Test(arguments: [
    (
      Form.area,
      try Wireframe.fence("docs/design/kinds/chart.md", "ascii-area-40")
    ),
    (
      Form.bars,
      try Wireframe.fence("docs/design/kinds/chart.md", "ascii-bars-40")
    ),
    (
      Form.donut,
      try Wireframe.fence("docs/design/kinds/chart.md", "ascii-donut-40")
    ),
    (
      Form.heatmap,
      try Wireframe.fence("docs/design/kinds/chart.md", "ascii-heatmap-40")
    ),
    (
      Form.line,
      try Wireframe.fence("docs/design/kinds/chart.md", "ascii-line-40")
    ),
    (
      Form.series,
      try Wireframe.fence("docs/design/kinds/chart.md", "ascii-series-40")
    ),
    (
      Form.spark,
      try Wireframe.fence("docs/design/kinds/chart.md", "ascii-spark-40")
    ),
  ])
  fileprivate func `draws in ASCII glyphs as the page's wireframes`(
    form: Form, page: Wireframe
  ) async throws {
    try await expect(form.charts, is: page, profile: ascii)
  }

  @Test(arguments: [
    (
      Form.area,
      try Wireframe.fence("docs/design/kinds/chart.md", "no-colour-area-40")
    ),
    (
      Form.bars,
      try Wireframe.fence("docs/design/kinds/chart.md", "no-colour-bars-40")
    ),
    (
      Form.donut,
      try Wireframe.fence("docs/design/kinds/chart.md", "no-colour-donut-40")
    ),
    (
      Form.heatmap,
      try Wireframe.fence("docs/design/kinds/chart.md", "no-colour-heatmap-40")
    ),
    (
      Form.line,
      try Wireframe.fence("docs/design/kinds/chart.md", "no-colour-line-40")
    ),
    (
      Form.series,
      try Wireframe.fence("docs/design/kinds/chart.md", "no-colour-series-40")
    ),
    (
      Form.spark,
      try Wireframe.fence("docs/design/kinds/chart.md", "no-colour-spark-40")
    ),
  ])
  fileprivate func `tells its parts apart without colour as the page's wireframes`(
    form: Form, page: Wireframe
  ) async throws {
    try await expect(form.charts, is: page, profile: noColour)
  }

  @Test(arguments: [
    try Wireframe.fence("docs/design/kinds/chart.md", "bars-grow-80"),
    try Wireframe.fence("docs/design/kinds/chart.md", "bars-grow-40"),
  ])
  func `draws the week of bars that grows`(page: Wireframe) async throws {
    try await expect([smallBars], is: page)
  }

  @Test(arguments: [
    try Wireframe.fence("docs/design/kinds/chart.md", "bars-grow-step-1-80"),
    try Wireframe.fence("docs/design/kinds/chart.md", "bars-grow-step-1-40"),
  ])
  func `draws the week of bars with one more`(page: Wireframe) async throws {
    try await expect([grownBars], is: page)
  }

  @Test(arguments: [
    try Wireframe.fence("docs/design/kinds/chart.md", "line-moving-80"),
    try Wireframe.fence("docs/design/kinds/chart.md", "line-moving-40"),
  ])
  func `draws a line before it moves`(page: Wireframe) async throws {
    try await expect([latency(latencyBefore)], is: page)
  }

  @Test(arguments: [
    try Wireframe.fence("docs/design/kinds/chart.md", "line-moving-step-1-80"),
    try Wireframe.fence("docs/design/kinds/chart.md", "line-moving-step-1-40"),
  ])
  func `draws a line after it moves`(page: Wireframe) async throws {
    try await expect([latency(latencyAfter)], is: page)
  }

  @Test(arguments: [
    try Wireframe.fence("docs/design/kinds/chart.md", "line-dots-80"),
    try Wireframe.fence("docs/design/kinds/chart.md", "line-dots-40"),
  ])
  func `draws a line through every dot column, across another and around a gap`(
    page: Wireframe
  ) async throws {
    try await expect(crossingCharts, is: page)
  }

  @Test
  func `draws joined lines one row high, with a corner at every step`() async throws {
    try await expect(
      view: stack(crossingCharts, part: nil).chartLineStyle(.joined),
      is: try Wireframe.fence("docs/design/kinds/chart.md", "joined-80"))
  }

  @Test
  func `draws the lines read beside a log as they arrive`() async throws {
    let log = [
      ("14:02:17", "GET /v1/runs 200"), ("14:02:18", "cache hit user:812"),
      ("14:02:19", "GET /v1/runs/88 200"), ("14:02:20", "queue depth 14"),
      ("14:02:21", "POST /v1/events 202"), ("14:02:22", "retry worker-3"),
      ("14:02:23", "GET /healthz 200"), ("14:02:24", "slow query 412 ms"),
      ("14:02:25", "GET /v1/runs 200"), ("14:02:26", "cache miss org:17"),
      ("14:02:27", "POST /v1/events 202"), ("14:02:28", "lease renewed"),
      ("14:02:29", "GET /v1/logs 200"), ("14:02:30", "flush 2.1 MB"),
      ("14:02:31", "GET /v1/runs 200"), ("", ""),
    ]
    let pane = HStack(alignment: .top, spacing: 1) {
      VStack(alignment: .leading) {
        ForEach(log.indices, id: \.self) { row in
          HStack {
            TextRows([
              TextSpan(log[row].0, tokens: [.muted]), TextSpan("  " + log[row].1),
            ])
            .frame(width: 40)
            TextRows([TextSpan("│", look: .role(.border))])
          }
        }
      }
      ChartCells(chart: linesRead(after: 0)).frame(width: 38)
    }
    try await expect(
      view: pane, is: try Wireframe.fence("docs/design/kinds/chart.md", "side-pane-80"))
    let later = HStack(spacing: 3) {
      ForEach([0, 1, 3], id: \.self) {
        ChartCells(chart: linesRead(after: $0)).frame(width: 38)
      }
    }
    try await expect(
      view: later, is: try Wireframe.fence("docs/design/kinds/chart.md", "side-pane-120"))
  }

  @Test
  func `cuts a donut's labels where its legend is narrow`() async throws {
    try await expect(
      donutCharts, is: try Wireframe.fence("docs/design/kinds/chart.md", "donut-20"))
  }

  @Test
  func `shows a heatmap's newest columns where not all of them fit`() async throws {
    let strings = [
      "··░▒▓█░▒█·▒▓█░▒▓█░", "··█·▒▓█░▒▓█░▒█·▒▓█", "··▒▓█░▒█·▒▓█░▒▓█░▒",
    ]
    let levels: [Character: Double] = ["·": 0, "░": 0.25, "▒": 0.5, "▓": 0.75, "█": 1]
    let chart = Chart(heatmap: strings.map { $0.map { levels[$0] } })
      .rows(["Mon", "", "Wed"])
      .columns([ChartColumn(at: 6, label: "Oct"), ChartColumn(at: 14, label: "Nov")])
      .token(.success)
    try await expect(
      [chart], is: try Wireframe.fence("docs/design/kinds/chart.md", "heatmap-20"))
  }

  // MARK: Edges of the data

  @Test
  func `stands a grid with no numbers where bars, shares or points are missing`()
    async throws
  {
    try await expect(
      [Chart(bars: []).summary("jobs per day")],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "no-bars-40"))
    try await expect(
      [Chart(donut: []).caption("requests")],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "no-shares-40"))
    try await expect(
      [Chart(line: [] as [Double])],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "no-values-40"))
    try await expect(
      [Chart(line: [] as [Double]).domain(min: 0, max: 100).unit("%")],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "no-values-domain-40"))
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
      [Chart(bars: [ChartBar(3, label: "Mon")])],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "one-bar-40"))
    try await expect(
      [Chart(line: [3.0]).unit("ms")],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "one-value-40"))
    #expect(try await rows(Chart(spark: [ChartBar(3)])) == ["█"])
    #expect(try await rows(Chart(heatmap: [[0.5]])) == ["▒▒"])
  }

  @Test
  func `fills bars of equal values and stubs zeros and negative values`() async throws {
    try await expect(
      [
        Chart(bars: zip([5.0, 5, 5], week).map { ChartBar($0, label: $1) }).controlSize(
          .sm)
      ],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "equal-bars-40"))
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
      ],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "missing-bars-40"))
    #expect(
      try await rows(
        Chart(spark: [ChartBar(.infinity), ChartBar(2), ChartBar(-.infinity)]))
        == ["▁█▁"])
    #expect(
      try await rows(Chart(heatmap: [[.nan, .infinity, 1]]).controlSize(.sm)) == ["  █"])
    let donut = try await rows(
      Chart(donut: [
        ChartSegment(.nan, label: "a"), ChartSegment(.infinity, label: "b"),
        ChartSegment(1, label: "c"),
      ]).controlSize(.sm))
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
      ]).controlSize(.sm), profile: .noColor)
    #expect(
      donut[1] == String(repeating: "█", count: 12) + String(repeating: "░", count: 12))
    #expect(donut[0] == "2e308")
  }

  @Test
  func `draws the largest of the values that share a column`() async throws {
    let spike = Chart(bars: (0..<80).map { ChartBar($0 == 41 ? 8 : 1) }).controlSize(.sm)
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
    .labels(["a", "b", "c"]).marks([ChartMark(2, label: "goal")]).summary("s")
    let charts = barCharts + donutCharts + heatmapCharts + sparkCharts + [line]
    for chart in charts {
      for row in [0, 1, 3] {
        _ = part(chart, column: 0, row: row, width: columns)
      }
      for reading in [nil, 0, 2, 50] {
        _ = try await rows(chart, part: reading, columns: columns, rows: height)
      }
    }
    _ = ChartPlan(line, width: 0, charset: .unicode, wording: Wording())
    _ = ChartPlan(line, width: -4, charset: .unicode, wording: Wording())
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
      .controlSize(.lg).unit("ms").labels(week), columns: 120, rows: 16)
    let labels = try #require(drawn.last)
    let saturday = try #require(labels.range(of: "Sat")).lowerBound
    #expect(labels.distance(from: labels.startIndex, to: saturday) == 100, "\(labels)")
  }

  @Test
  func `reads under the pointer the point whose dot the column holds`() async throws {
    // 21 points on 20 columns: point 5 is in dot column 10, so in column 5.
    let chart = Chart(line: (0...20).map(Double.init)).lastValue(false).summary("s")
    let reading = try await rows(chart, part: 5, columns: 20).last
    #expect(reading?.drop { $0 == " " } == "5", "\(reading ?? "")")
  }

  @Test
  func `reads under the pointer the point a joined line has in the column`() async throws
  {
    // 5 points on 11 columns: joined, column 1 is nearest point 0, and in braille point 1.
    let chart = Chart(line: [10.0, 20, 30, 40, 50]).lastValue(false).summary("s")
    let read = try #require(part(chart, column: 1, row: 0, width: 11))
    let reading = try await rows(
      chart, part: read, columns: 11, lineStyle: .joined
    ).last
    #expect(reading?.filter { $0 != " " } == "10", "\(reading ?? "")")
  }

  @Test
  func `ends an area in its fill, with no mark`() async throws {
    let one = try await rows(Chart(area: [1.0, 2, 3]).controlSize(.sm))
    #expect(!one.joined().contains("●"), "\(one)")
    let two = try await rows(
      Chart(areas: [
        ChartSeries("a", values: [1, 2]), ChartSeries("b", values: [3, 4]),
      ])
      .controlSize(.sm))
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

  @Test(arguments: [
    ([120.0, 130, 90, 140, 150], "$", ["$120 $130 $90  $140 $150"]),
    ([12.5, 12.7, 12.9, 3.25], "", ["12.5 12.7 12.9", "███  ███  ███  3.25"]),
    ([100, 100, 80], "%", ["100% 100% 80%"]),
  ])
  func `parts four-cell bar values with two blanks and writes the last one whole`(
    values: [Double], unit: String, expected: [String]
  ) async throws {
    let chart = Chart(bars: values.map { ChartBar($0) }).controlSize(.sm).unit(unit)
    let drawn = try await rows(chart)
    #expect(Array(drawn.prefix(expected.count)) == expected, "\(drawn)")
  }

  @Test
  func `drops every second bar value where two blanks do not fit, keeping the last`()
    async throws
  {
    let values = [1_100.0, 1_200, 1_300, 1_400, 1_500, 1_600, 1_700, 1_800, 1_900, 2_100]
    let drawn = try await rows(Chart(bars: values.map { ChartBar($0) }).controlSize(.sm))
    #expect(drawn.first == "    1.2k    1.4k    1.6k    1.8k    2.1k", "\(drawn)")
  }

  @Test
  func `counts only the bars that have a value when it drops every second one`()
    async throws
  {
    let chart = Chart(bars: [100, .nan, 100, 9].map { ChartBar($0) }).controlSize(.sm)
      .unit("%")
    let drawn = try await rows(chart, columns: 15)
    // The first bar and the last keep their values, each on top of its own bar.
    #expect(drawn == ["100%", "███     ███ 9%", "███ ▁▁▁ ███ ▂▂▂"], "\(drawn)")
  }

  @Test
  func `moves a last value that would pass the width left, clear of its neighbours`()
    async throws
  {
    let chart = Chart(bars: [80.0, 100, 100].map { ChartBar($0) }).controlSize(.sm).unit(
      "%")
    let drawn = try await rows(chart, columns: 11)
    #expect(drawn.first == "80%    100%", "\(drawn)")
  }

  @Test
  func `runs a mark line through the place of a value that was dropped`() async throws {
    let values = [12.5] + [Double](repeating: 99.9, count: 9)
    let chart = Chart(bars: values.map { ChartBar($0) }).marks([ChartMark(40)])
    let drawn = try await rows(chart)
    #expect(drawn.dropFirst(3).first?.hasPrefix("╌╌╌╌") == true, "\(drawn)")
  }

  @Test
  func `writes a mark's title a blank after a value that runs past the last bar`()
    async throws
  {
    let values = [99.9, 99.9, 99.9, 99.9, 12.5]
    let chart = Chart(bars: values.map { ChartBar($0) })
      .marks([ChartMark(40, label: "goal")])
    let drawn = try await rows(chart)
    #expect(drawn.dropFirst(3).first?.hasSuffix("12.5 goal") == true, "\(drawn)")
  }

  @Test(arguments: [false, true])
  func `draws an ASCII plot as wide as the numbers like any other`(isArea: Bool)
    async throws
  {
    func plot(_ bound: Double) async throws -> [String] {
      let chart =
        isArea ? Chart(area: [-bound, bound]) : Chart(line: [-bound, bound])
      return try await rows(chart.lastValue(false), columns: 20, profile: .ascii)
    }
    let huge = try await plot(1e308)
    let small = try await plot(100)
    #expect(huge == small, "\(huge) \(small)")
  }

  @Test
  func `fills an area in the normal slot of its hue on sixteen colors`() async throws {
    let chart = Chart(area: [1.0, 2, 3]).controlSize(.sm).token(.error).lastValue(false)
    let drawn = try await screen(
      of: { ChartCells(chart: chart, part: nil) }, columns: 20, rows: 3,
      profile: TerminalProfile(colors: .ansi16))
    let fill = drawn.rows[2][19].cell
    #expect(fill.character == "█")
    #expect(fill.foreground == .indexed(1))
  }

  @Test(arguments: [
    (1, ["●", "", "┈"]),
    (2, ["─╮", " │", "┈●"]),
    (3, ["┈╭╮", " ││", "─╯●"]),
    (4, ["┈┈╭╮", " ╭╯│", "─╯┈●"]),
    (5, ["┈┈╭╮┈", " ╭╯╰╮", "─╯┈┈●"]),
  ])
  func `draws a joined line on the narrowest plots`(
    columns: Int, expected: [String]
  ) async throws {
    let drawn = try await rows(
      Chart(line: [0.0, 10, 0]).controlSize(.sm).lastValue(false), columns: columns,
      lineStyle: .joined)
    #expect(drawn == expected)
  }

  @Test
  func `turns a steep jump in one column, with the rows between upright`() async throws {
    let drawn = try await rows(
      Chart(line: [0.0, 0, 0, 0, 10, 10, 10, 10]).lastValue(false), columns: 8,
      lineStyle: .joined)
    #expect(
      drawn == [
        "┈┈┈┈╭──●", "    │", "    │", "┈┈┈┈│┈┈┈", "    │", "    │", "────╯┈┈┈",
      ])
  }

  @Test
  func `breaks a joined line at a gap and marks a value with none beside it`()
    async throws
  {
    let drawn = try await rows(
      Chart(line: [10.0, 10, nil, 4, nil, 0, 0]).controlSize(.sm).lastValue(false),
      columns: 13,
      lineStyle: .joined)
    #expect(drawn == ["───┈┈┈┈┈┈┈┈┈┈", "      ●", "┈┈┈┈┈┈┈┈┈┈──●"])
  }

  @Test
  func `covers the cell of an earlier joined line with a later one`() async throws {
    let drawn = try await rows(crossedSteps, columns: 10, lineStyle: .joined)
    #expect(drawn == ["● a   ■ b", "────╮┈╭──●", "    ╰─╮", "────╯┈╰──■"])
  }

  @Test
  func `keeps each joined line in its own colour on sixteen colors`() async throws {
    let chart = crossedSteps
    let drawn = try await screen(
      of: { ChartCells(chart: chart, part: nil).chartLineStyle(.joined) }, columns: 10,
      rows: 4, profile: TerminalProfile(colors: .ansi16))
    let (first, second) = (drawn.rows[0][0].cell, drawn.rows[0][6].cell)
    #expect(drawn.rows[3][4].cell.character == "╯")
    #expect(drawn.rows[3][4].cell.foreground == first.foreground)
    #expect(drawn.rows[3][6].cell.character == "╰")
    #expect(drawn.rows[3][6].cell.foreground == second.foreground)
    #expect(first.foreground != second.foreground)
  }

  @Test
  func `draws joined lines in ASCII as it draws every line there`() async throws {
    for chart in [crossedSteps, latency(latencyBefore)] {
      let joined = try await rows(chart, profile: .ascii, lineStyle: .joined)
      let braille = try await rows(chart, profile: .ascii)
      #expect(joined == braille)
    }
  }

  @Test
  func `draws an area the same in both line styles`() async throws {
    let area = Chart(area: [0.0, 7, 13, 30])
      .domain(min: 0, max: 30).unit("GB").marks([ChartMark(3, label: "quota")])
    let joined = try await rows(area, lineStyle: .joined)
    let braille = try await rows(area)
    #expect(joined == braille)
  }

  @Test
  func `says nothing of the line style in a chart's description`() throws {
    let joined = try describedRoot(Chart(line: [1.0, 2]).chartLineStyle(.joined))
    let plain = try describedRoot(Chart(line: [1.0, 2]))
    #expect(joined.viewDescription != nil)
    #expect(joined.viewDescription == plain.viewDescription)
    #expect(joined.nodeProps == plain.nodeProps)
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
      .controlSize(.sm).unit("req/s"))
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
      chart.marks([ChartMark(5, label: "target"), ChartMark(5, label: "p50")]))
    #expect(drawn.count { $0.hasSuffix(" target") } == 1, "\(drawn)")
    #expect(!drawn.joined().contains("p50"), "\(drawn)")
  }

  @Test
  func `leaves the row of the dash for no value to the dash`() async throws {
    let drawn = try await rows(
      Chart(line: [] as [Double]).domain(min: 0, max: 100)
        .marks([ChartMark(0, label: "goal")]))
    #expect(drawn.last?.hasSuffix("╌ –") == true, "\(drawn)")
  }

  // MARK: The plot's frame

  @Test(arguments: [
    try Wireframe.fence("docs/design/kinds/chart.md", "line-30"),
    try Wireframe.fence("docs/design/kinds/chart.md", "line-20"),
    try Wireframe.fence("docs/design/kinds/chart.md", "line-12"),
  ])
  func `gives up a plot's scale and then its last value as it narrows`(
    page: Wireframe
  ) async throws {
    try await expect([latency(latencyBefore)], is: page)
  }

  @Test
  func `fills equal values from their own level and zeros at the floor`() async throws {
    try await expect(
      [Chart(line: [5.0, 5, 5])],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "all-equal-40"))
    try await expect(
      [Chart(line: [0.0, 0, 0])],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "all-zero-40"))
  }

  @Test
  func `draws a scale below zero with its middle grid line at zero`() async throws {
    let values: [Double] = [4, -3, 2, -6, 8]
    try await expect(
      [Chart(area: values)],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "negative-area-40"))
    try await expect(
      [Chart(line: values)],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "negative-line-40"))
  }

  @Test
  func `draws more values than a plot has columns`() async throws {
    // Typed step by step: in one expression this is too slow to compile on Linux.
    let line = (0..<600).map { (index: Int) -> Double in
      let place = Double(index)
      let slow: Double = 30 * sin(place / 18)
      let fast: Double = 12 * sin(place / 4)
      return (60 + slow + fast).rounded()
    }
    try await expect(
      [Chart(line: line).unit("ms")],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "many-points-40"))
    let bars = (0..<200).map { (index: Int) -> ChartBar in
      let wave: Double = 30 * sin(Double(index) / 18)
      return ChartBar((60 + wave).rounded())
    }
    try await expect(
      [Chart(bars: bars)],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "many-bars-40"))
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
      .controlSize(.sm).marks([ChartMark(5, label: "goal")]), rows: 6)
    assertInlineSnapshot(of: drawn.joined(separator: "\n"), as: .lines) {
      """
         ● p50   ■ p99
      10 ⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠔⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒■
         ╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌ goal
       0 ⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠤⠔⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒⠒●
      """
    }
  }

  // MARK: Readings

  @Test
  func `reads the bar under the pointer in the place of the labels`() async throws {
    let read = part(smallBars, column: 5, row: 1)
    #expect(read == 1)
    try await expect(
      [smallBars], part: read,
      is: try Wireframe.fence("docs/design/kinds/chart.md", "reading-bars-40"))
  }

  @Test
  func `draws a hairline, the marks and the reading of a plot's point`() async throws {
    let chart = latency(latencyBefore)
    let line = part(chart, column: 19, row: 3)
    #expect(line == 15)
    try await expect(
      [chart], part: line,
      is: try Wireframe.fence("docs/design/kinds/chart.md", "reading-line-40"))
    let series = seriesCharts[0]
    try await expect(
      [series], part: part(series, column: 55, row: 1, width: 80),
      is: try Wireframe.fence("docs/design/kinds/chart.md", "reading-series-80"))
  }

  @Test(arguments: [true, false])
  func `keeps an area's fill behind the hairline of a reading`(
    isColoured: Bool
  ) async throws {
    let chart = Chart(area: [1.0, 2, 3]).labels(["a", "b", "c"]).controlSize(.sm)
      .lastValue(false)
    let read = part(chart, column: 19, row: 1, width: 20)
    let drawn = try await screen(
      of: { ChartCells(chart: chart, part: read) }, columns: 20, rows: 4,
      profile: isColoured ? probe : noColour)
    try #require(read != nil)
    // The mark of the point takes the top cell; the fill reaches the two under it.
    for row in 1...2 {
      let cell = drawn.rows[row][19].cell
      #expect(cell.character == "│")
      #expect(isColoured ? cell.background != .default : cell.reverse)
    }
  }

  @Test
  func `keeps each area's hue behind a mark across several`() async throws {
    let drawn = try await screen(
      of: { ChartCells(chart: stackedAreas) }, columns: 40, rows: 9, profile: probe)
    let cells = drawn.rows.map { $0[10].cell }
    let marked = cells.indices.filter { cells[$0].character == "╌" }
    try #require(marked.count == 2)
    // The row above each mark shows the fill of the area the mark crosses.
    for row in marked {
      #expect(cells[row].background == cells[row - 1].foreground)
    }
    #expect(cells[marked[0]].background != cells[marked[1]].background)
  }

  @Test
  func `keeps each area's texture under a mark without colour`() async throws {
    try await expect(
      [markedAreas],
      is: try Wireframe.fence("docs/design/kinds/chart.md", "no-colour-areas-40"),
      profile: noColour)
  }

  @Test(arguments: [
    (false, Character("╌"), Character("░"), Character("│")),
    (true, Character("="), Character(":"), Character("|")),
  ])
  func `takes every second cell of a textured fill for a mark and a hairline`(
    isASCII: Bool, mark: Character, texture: Character, hairline: Character
  ) async throws {
    let profile = isASCII ? ascii : noColour
    let drawn = try await screen(
      of: { ChartCells(chart: stackedAreas) }, columns: 40, rows: 9, profile: profile)
    let marked = drawn.rows.indices.filter { drawn.rows[$0][3].cell.character == mark }
    try #require(marked.count == 2)
    let textured = drawn.rows[marked[0]][3..<9].map(\.cell)
    #expect(textured.map(\.character) == [mark, texture, mark, texture, mark, texture])
    #expect(textured.allSatisfy { !$0.reverse })
    let solid = drawn.rows[marked[1]][3..<9].map(\.cell)
    #expect(solid.allSatisfy { $0.character == mark && $0.reverse })

    let charset: Charset = isASCII ? .ascii : .unicode
    let read = part(stackedAreas, column: 20, row: 2, charset: charset)
    try #require(read != nil)
    let reading = try await screen(
      of: { ChartCells(chart: stackedAreas, part: read) }, columns: 40, rows: 9,
      profile: profile)
    let column = try #require(
      reading.rows[1].indices.first { reading.rows[1][$0].cell.character == hairline })
    #expect(
      (1...4).map { reading.rows[$0][column].cell.character }
        == [hairline, texture, hairline, texture])
  }

  @Test(arguments: [true, false])
  func `keeps a short bar in ASCII behind a mark on the lowest row`(
    isColoured: Bool
  ) async throws {
    let chart = Chart(bars: [0.5, 10].map { ChartBar($0) })
      .controlSize(.md).domain(max: 10).marks([ChartMark(0.2)])
    let drawn = try await screen(
      of: { ChartCells(chart: chart) }, columns: 20, rows: 8,
      profile: isColoured
        ? TerminalProfile(colors: .truecolor, glyphs: .ascii, theme: .probe) : ascii)
    let row = try #require(drawn.rows.last { $0.contains { $0.cell.character == "=" } })
    let cell = try #require(row.first { $0.cell.character == "=" }).cell
    #expect(isColoured ? cell.background != .default : cell.reverse)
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
    let spark = Chart(spark: [ChartBar(1).help("one"), ChartBar(2, label: "b")])
      .summary("rate")
    #expect(part(spark, column: 0, row: 0) == 0)
    #expect(try await rows(spark, part: 0) == ["▅█", "one"])
    #expect(try await rows(spark, part: 1) == ["▅█", "b · 2"])

    let heatmap = Chart(heatmap: [[0, 1]]).cellHelp([["no builds", nil]]).summary(
      "builds")
    #expect(part(heatmap, column: 1, row: 0) == 0)
    #expect(part(heatmap, column: 2, row: 0) == nil)
    #expect(try await rows(heatmap, part: 0) == ["··██", "no builds"])
    #expect(try await rows(heatmap) == ["··██", "builds"])
    #expect(part(Chart(heatmap: [[1]]).cellHelp([["x"]]), column: 0, row: 0) == nil)
  }

  @Test
  func `writes the part being read as the page's wireframe`() async throws {
    try await expect(
      [donutCharts[0]], part: 1,
      is: try Wireframe.fence("docs/design/kinds/chart.md", "reading-donut-40"))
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
    try await expect(
      [donut], part: 1,
      is: try Wireframe.fence("docs/design/kinds/chart.md", "reading-donut-40"))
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
      ChartSegment(3, label: "api").help("api: three requests"), ChartSegment(1),
    ]).controlSize(.sm)
    let drawn = try await rows(donut, part: 0)
    #expect(drawn[2] == "■ api: three requests")
    #expect(try await rows(donut, part: 9)[2].hasSuffix("75%"))
  }

  // MARK: Numbers and scales

  @Test
  func `tells close steps of a scale apart and writes the last value alike`() async throws
  {
    let chart = Chart(line: [1_012.0, 1_014, 1_016, 1_019.4321]).domain(1_010...1_020)
      .unit(
        "hPa")
    let drawn = try await rows(chart, columns: 60).joined(separator: "\n")
    #expect(drawn.contains("1.02k ┈"))
    #expect(drawn.contains("1.015k ┈"))
    #expect(drawn.contains("1.01k ┈"))
    #expect(drawn.contains("1.019k hPa"))
  }

  @Test(
    arguments: [
      (999.5, 1_000.5, ["999.5", "1k", "1.0005k"]),
      (1_000_000, 1_000_300, ["1M", "1.00015M", "1.0003M"]),
      (99_950, 100_050, ["99.95k", "100k", "100.05k"]),
      (1_014, 1_026, ["1.014k", "1.02k", "1.026k"]),
      (1e9, 1e9 + 0.001, ["1B", "1.0000000000005B", "1.000000000001B"]),
    ] as [(Double, Double, [String])])
  func `names each step of a scale close to its value`(
    low: Double, high: Double, labels: [String]
  ) async throws {
    let chart = Chart(line: [low, high]).domain(low...high)
    let drawn = try await rows(chart, columns: 60).joined(separator: "\n")
    for label in labels {
      #expect(drawn.contains("\(label) "), "\(drawn)")
    }
    #expect(drawn.contains("● \(labels[2])"), "\(drawn)")
  }

  @Test(arguments: [1_010.0, 1_000_000])
  func `keeps the end of a plot in place while its values change`(low: Double)
    async throws
  {
    var ends: Set<Int> = []
    for step in [1.0, 2, 4, 5, 6, 7, 9, 3] {
      let chart = Chart(line: [low, low + step]).domain(low...(low + 10))
      let drawn = try await rows(chart, columns: 60)
      for row in drawn {
        if let end = row.firstIndex(of: "●") {
          ends.insert(row.distance(from: row.startIndex, to: end))
        }
      }
    }
    #expect(ends.count == 1, "\(ends)")
  }

  @Test
  func `tells the steps of a scale of tiny numbers apart`() async throws {
    let chart = Chart(line: [1e-9, 2.5e-9, 3e-9])
    let drawn = try await rows(chart).joined(separator: "\n")
    #expect(drawn.contains("3e-9 ┈"))
    #expect(drawn.contains("1.5e-9 ┈"))
    #expect(drawn.contains("● 3e-9"))
  }

  @Test(
    arguments: [
      0, 7, 46, 999, 1_000, 12.3, 1.23, 99.96, 456.7, 999.6, 0.001234, 0.5, 123_456,
      999_999_999, 123_456.5, 1.5e12,
    ] as [Double])
  func `never takes a number for narrower than it is written`(value: Double) {
    var wide = Wording()
    wide.decimalSeparator = "．"
    for (wording, mark) in [(Wording(), 0), (wide, 1)] {
      for signed in [value, -value] {
        if let bound = ChartNumber.widthBound(signed, mark: mark) {
          let text = ChartNumber.text(signed, in: .unicode, wording: wording)
          #expect(bound >= cellWidth(of: text), "\(text)")
        }
      }
    }
  }

  @Test
  func `takes plain numbers as the values they are`() {
    let numbers: [Double] = [1, 2]
    #expect(Chart(bars: numbers).data == Chart(bars: [ChartBar(1), ChartBar(2)]).data)
    #expect(
      Chart(spark: numbers).data == Chart(spark: [ChartBar(1), ChartBar(2)]).data)
    let points = [ChartValue(1), ChartValue(2)]
    #expect(Chart(line: numbers).data == Chart(line: points).data)
    #expect(Chart(area: numbers).data == Chart(area: points).data)
    let gapped: [Double?] = [1, nil]
    let gap = [ChartValue(1), ChartValue(nil)]
    #expect(Chart(line: gapped).data == Chart(line: gap).data)
    #expect(Chart(area: gapped).data == Chart(area: gap).data)
    #expect(
      ChartSeries("api", token: .info, values: numbers)
        == ChartSeries("api", token: .info, values: points))
    #expect(
      ChartSeries("api", token: .info, values: gapped)
        == ChartSeries("api", token: .info, values: gap))
  }

  @Test
  func `ends the scale where a domain does`() async throws {
    let drawn = try await rows(Chart(line: [15.0]).domain(10...40))
      .joined(separator: "\n")
    #expect(drawn.contains("40 ┈"))
    #expect(drawn.contains("10 ┈"))
  }

  @Test
  func `writes a point's help while the pointer is on its column`() async throws {
    let line = Chart(line: [ChartValue(1), ChartValue(2).help("deploy day")])
      .summary("builds")
    let first = try await rows(line, part: 0).joined(separator: "\n")
    let last = try await rows(line, part: 33).joined(separator: "\n")
    #expect(!first.contains("deploy day"))
    #expect(last.contains("deploy day"))
  }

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
    #expect(ChartNumber.text(value, unit: unit, in: .unicode, wording: Wording()) == text)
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
