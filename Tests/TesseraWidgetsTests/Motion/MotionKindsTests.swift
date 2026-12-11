import InlineSnapshotTesting
import TesseraCore
import Testing

@_spi(Kinds) @testable import TesseraWidgets

/// The Motion page's kinds as the reference lists them, in its order, each prop under its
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
    Meter.self,
    props: [
      TableProp("value", "value", .number),
      TableProp("parts", "parts", .list, fields: SharedSpellings.meterPartFields),
      TableProp(
        "thresholds",
        "thresholds",
        .record,
        fields: SharedSpellings.thresholdsFields
      ),
      TableProp("style", "style", .name, names: spelled("bar", "blocks", "ring")),
      TableProp("size", "size", .name, names: size),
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
      TableProp("size", "size", .name, names: size),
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
  KindTableRow(
    "effort",
    Effort.self,
    props: [
      TableProp(
        "level",
        "level",
        .name,
        names: spelled(
          "auto", "high", "low", "max", "medium", "minimal", "off", "xhigh"
        )
      )
    ],
    common: ["aria"]
  ),
]

/// The reference's spellings of a spinner's indicator.
private let spinnerStyle = spelled("braille", "dots", "orbit", "starburst")

/// The reference's spellings of a meter's or a chart's size.
private let size = spelled("lg", "md", "sm")

/// Views that together set every prop of the page's kinds.
@MainActor
private var samples: [any View] {
  [
    Spinner("Fetching", style: .dots),
    Shimmer("Thinking…")
      .mode(.kitt)
      .palette(ShimmerPalette(low: .muted, mid: .info, high: .accent)),
    Skeleton(.rows, variant: .pulse)
      .lines(3)
      .rows(6)
      .tiles(3),
    Elapsed(age: 12_300, stopped: 90_000).format(.short),
    Rate(42.3, unit: "tok/s"),
    ProgressView(0.4, label: "Building"),
    Meter(0.84)
      .style(.blocks)
      .size(.sm)
      .steps(5)
      .thresholds(Thresholds(warn: 0.8, bad: 0.95))
      .marks([MeterMark(at: 0.9, tone: .warning, title: "quota", icon: .folder)])
      .label("84%")
      .total("512G"),
    Meter(parts: [MeterPart(0.42, token: .info, label: "used", hatch: true)], value: 0.5),
    Chart(bars: [ChartBar(3, label: "Mon", title: "Monday", tone: .success)])
      .size(.lg)
      .token(.success)
      .summary("p95 latency")
      .marks([ChartMark(4, tone: .warning, title: "target")])
      .domain(min: 0, max: 10)
      .unit("ms"),
    Chart(line: [1, 2, nil, 4] as [Double?])
      .labels(["Mon", "Tue"])
      .last(false),
    Chart(
      lines: [
        ChartSeries("p50", token: .info, values: [1, 2, 3]),
        ChartSeries(values: [ChartValue(4, label: "x", title: "y")]),
      ]
    ),
    Chart(area: [1.0, 2.0] as [Double]).last("now"),
    Chart(areas: [ChartSeries("p50", values: [1, 2])]),
    Chart(spark: [ChartBar(1), ChartBar(2)]),
    Chart(donut: [ChartSegment(552, label: "api", token: .info, title: "api · 46%")])
      .total("1.2k")
      .caption("requests"),
    Chart(heatmap: [[0, 0.5, nil], [1, 0.25, 0.75]])
      .rows(["Mon", ""])
      .cols([ChartCol(at: 0, label: "Sep")])
      .tips([["a", nil, "c"], [nil, nil, nil]]),
    Effort(.max),
  ]
}

/// A chart with a summary long enough to be cut at 40 columns.
@MainActor
private var latency: Chart {
  Chart(line: [2, 4, 3, 6, 5] as [Double])
    .summary("p95 latency over the last seven days, in milliseconds")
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
    #expect(fallbackCount(MotionKinds.kinds) == 9)
  }

  @Test
  func `a chart's summary is a prop and not its description's label`() throws {
    let description = try #require(describedRoot(latency).viewDescription)
    #expect(description.label == nil)
    #expect(
      description.props["summary"]
        == .spans(["p95 latency over the last seven days, in milliseconds"])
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
      describedRoot(Chart(heatmap: [[0.5, nil]]).tips([[nil, "b"]])).viewDescription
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

  @Test
  func `a chart's fallback box holds its name at 80 columns`() {
    assertInlineSnapshot(of: drawnText(latency, columns: 80, rows: 3), as: .lines) {
      """
      ┌╌ chart ╌┐
      └╌╌╌╌╌╌╌╌╌┘

      """
    }
  }
}
