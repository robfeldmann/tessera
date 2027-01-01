import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The Motion page's kinds that Tessera has, in the reference's order, each prop under its
/// reference name beside the kind's.
let motionTable: [KindTableRow] = [
  KindTableRow(
    "spinner",
    Spinner.self,
    props: [
      TableProp("style", "style", .name, names: spinnerStyle),
      TableProp("label", "label", .spans),
    ],
    common: ["tone", "aria"]
  ),
  KindTableRow(
    "shimmer",
    Shimmer.self,
    props: [
      TableProp(["text", "spans"], "text", .spans),
      TableProp("mode", "mode", .name, names: spelled("classic", "kitt")),
      TableProp("palette", "palette", .record, fields: spelled("high", "low", "mid")),
    ]
  ),
  KindTableRow(
    "skeleton",
    Skeleton.self,
    props: [
      TableProp("variant", "variant", .name, names: spelled("pulse", "shimmer", "wire")),
      TableProp(
        "shape",
        "shape",
        .name,
        names: spelled("avatar", "block", "card", "rows", "text")
      ),
      TableProp("lines", "lines", .integer),
      TableProp("rows", "rows", .integer),
      TableProp("tiles", "tiles", .integer),
    ],
    common: ["tone", "aria"]
  ),
  KindTableRow(
    "elapsed",
    Elapsed.self,
    props: [
      TableProp("age", "age", .integer),
      TableProp("stopped", "stopped", .integer),
      TableProp("format", "format", .name, names: spelled("clock", "short")),
    ]
  ),
  KindTableRow(
    "rate",
    Rate.self,
    props: [
      TableProp("value", "value", .number),
      TableProp("unit", "unit", .string),
    ]
  ),
  KindTableRow(
    "progress",
    ProgressView.self,
    props: [
      TableProp("value", "value", .number),
      TableProp("label", "label", .spans),
    ],
    common: ["tone"]
  ),
  KindTableRow(
    "meter",
    Gauge.self,
    props: [
      TableProp("value", "value", .number),
      TableProp("parts", "parts", .list, fields: SharedSpellings.gaugePartFields),
      TableProp(
        "thresholds",
        "thresholds",
        .record,
        fields: SharedSpellings.thresholdsFields
      ),
      TableProp("style", "style", .name, names: spelled("bar", "blocks", "ring")),
      TableProp("size", "controlSize", .name, names: size),
      TableProp("steps", "steps", .integer),
      TableProp(
        "marks",
        "marks",
        .list,
        fields: spelled("at", "icon", "title", "tone")
      ),
      TableProp("label", "label", .spans),
      TableProp("total", "total", .spans),
    ],
    common: ["tone", "title"]
  ),
  KindTableRow(
    "chart",
    Chart.self,
    props: [
      TableProp(
        ["kind", "series", "cells"],
        "data",
        .record,
        fields: [
          "area (one series)": "area",
          "area (several)": "areas",
          "bars": "bars",
          "donut": "donut",
          "heatmap": "heatmap",
          "line (one series)": "line",
          "line (several)": "lines",
          "spark": "spark",
        ]
      ),
      TableProp("size", "controlSize", .name, names: size),
      TableProp("token", "token", .name, names: SharedSpellings.spanToken),
      TableProp("summary", "summary", .spans),
      TableProp("labels", "labels", .list),
      TableProp("unit", "unit", .string),
      TableProp("last", "last", .record, fields: ["boolean": "show", "<spans>": "text"]),
      TableProp("min", "min", .number),
      TableProp("max", "max", .number),
      TableProp("marks", "marks", .list, fields: spelled("title", "tone", "value")),
      TableProp("total", "total", .spans),
      TableProp("caption", "caption", .spans),
      TableProp("tips", "tips", .list),
      TableProp("rows", "rows", .list),
      TableProp("cols", "cols", .list, fields: spelled("at", "label")),
    ]
  ),
]

/// The reference's spellings of a spinner's indicator.
private let spinnerStyle = spelled("braille", "dots", "orbit", "starburst")

/// The reference's spellings of a gauge's or a chart's size.
private let size = SharedSpellings.controlSize

/// Views that together set every prop of the page's kinds.
@MainActor
private var samples: [any View] {
  [
    Spinner("Fetching").spinnerStyle(.dots),
    Shimmer("Thinking…")
      .palette(ShimmerPalette(low: .muted, mid: .info, high: .accent))
      .shimmerStyle(.kitt),
    Skeleton(.rows)
      .lines(3)
      .rows(6)
      .tiles(3)
      .skeletonStyle(.pulse),
    Elapsed(age: 12_300, stopped: 90_000).format(.short),
    Rate(42.3, unit: "row/s"),
    ProgressView("Building", value: 0.4),
    Gauge(value: 0.84)
      .controlSize(.sm)
      .steps(5)
      .thresholds(Thresholds(warn: 0.8, bad: 0.95))
      .marks([GaugeMark(at: 0.9, tone: .warning, help: "quota", icon: .folder)])
      .currentValueLabel("84%")
      .total("512G")
      .gaugeStyle(.blocks),
    Gauge(parts: [GaugePart(0.42, token: .info, label: "used", hatch: true)], value: 0.5),
    Chart(bars: [ChartBar(3, label: "Mon", tone: .success).help("Monday")])
      .controlSize(.lg)
      .token(.success)
      .summary("median wait")
      .marks([ChartMark(4, tone: .warning, label: "target")])
      .domain(min: 0, max: 10)
      .unit("ms"),
    Chart(line: [1, 2, nil, 4] as [Double?])
      .labels(["Mon", "Tue"])
      .lastValue(false),
    Chart(
      lines: [
        ChartSeries("p50", token: .info, values: [1, 2, 3]),
        ChartSeries(values: [ChartValue(4, label: "x").help("y")]),
      ]
    ),
    Chart(area: [1.0, 2.0] as [Double]).lastValue("now"),
    Chart(areas: [ChartSeries("p50", values: [1, 2])]),
    Chart(spark: [ChartBar(1), ChartBar(2)]),
    Chart(donut: [ChartSegment(552, label: "api", token: .info).help("api · 46%")])
      .total("1.2k")
      .caption("requests"),
    Chart(heatmap: [[0, 0.5, nil], [1, 0.25, 0.75]])
      .rows(["Mon", ""])
      .columns([ChartColumn(at: 0, label: "Sep")])
      .cellHelp([["a", nil, "c"], [nil, nil, nil]]),
  ]
}

/// A chart with a summary long enough to be cut at 40 columns.
@MainActor
private var latency: Chart {
  Chart(line: [2, 4, 3, 6, 5] as [Double])
    .summary("median wait over the last seven days, in milliseconds")
}

@MainActor
@Suite
struct `Motion kinds` {
  @Test
  func `every Motion kind states and describes the props its page lists`() throws {
    try checkTable(motionTable, page: .motion, samples: samples)
  }

  @Test
  func `the Motion page's fallback count is the kinds that do not draw`() {
    #expect(fallbackCount(MotionKinds.kinds) == 0)
  }

  @Test
  func `a chart's summary is a prop and not its description's label`() throws {
    let description = try #require(describedRoot(latency).viewDescription)
    #expect(description.label == nil)
    #expect(
      description.props["summary"]
        == .spans(["median wait over the last seven days, in milliseconds"])
    )
  }

  @Test
  func `a chart describes the shape it was built as, with its points`() throws {
    let description = try #require(
      describedRoot(Chart(line: [1, nil] as [Double?])).viewDescription
    )
    #expect(
      description.props["data"]
        == .record(["line": .list([.record(["value": .number(1)]), .record([:])])])
    )
  }

  @Test
  func `a line or an area takes a bare list of numbers`() throws {
    let points: DescriptionValue = .list([
      .record(["value": .number(1)]), .record(["value": .number(2)]),
    ])
    let line = try #require(describedRoot(Chart(line: [1, 2])).viewDescription)
    #expect(line.props["data"] == .record(["line": points]))
    let area = try #require(describedRoot(Chart(area: [1, 2])).viewDescription)
    #expect(area.props["data"] == .record(["area": points]))
  }

  @Test
  func `a heatmap describes a missing cell as none`() throws {
    let description = try #require(
      describedRoot(Chart(heatmap: [[0.5, nil]]).cellHelp([[nil, "b"]])).viewDescription
    )
    #expect(
      description.props["data"]
        == .record(["heatmap": .list([.list([.number(0.5), .name("none")])])])
    )
    #expect(
      description.props["tips"] == .list([.list([.name("none"), .string("b")])])
    )
  }

  @Test
  func `a domain sets only the bounds it is given`() throws {
    let chart = Chart(bars: [ChartBar(1)]).domain(min: 0, max: 5).domain(max: 8)
    #expect(chart.min == 0)
    #expect(chart.max == 8)
  }
}
