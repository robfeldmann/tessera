import TesseraCore

/// Series data drawn as a heatmap, bars, a sparkline, a line or area over time, or a donut
/// (`chart`).
///
/// A chart is a figure: with a `summary`, its plain text names the chart and a summary line
/// appears under it. The program owns the data: new data moves the chart.
@_spi(Kinds) public struct Chart: KindView {
  package static var role: String { "chart" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("data", \.data),
      KindProp("size", \.size),
      KindProp("token", \.token),
      KindProp("summary", \.summary),
      KindProp("labels", \.labels),
      KindProp("unit", \.unit),
      KindProp("last", \.last),
      KindProp("min", \.min),
      KindProp("max", \.max),
      KindProp("marks", \.marks),
      KindProp("total", \.total),
      KindProp("caption", \.caption),
      KindProp("tips", \.tips),
      KindProp("rows", \.rows),
      KindProp("cols", \.cols),
    ]
  }

  /// What the chart draws and its data.
  public var data: ChartData
  /// The chart's size.
  public var size: MeterSize?
  /// The color of its bars, its cells, its first series and its first segment.
  public var token: SpanToken?
  /// The line under the chart, and its accessible name.
  public var summary: Spans?
  /// The x labels of a line or area, by point index.
  public var labels: [String] = []
  /// The unit written after every value the chart prints.
  public var unit: String?
  /// What a line or area of one series shows beside its last point.
  public var last: ChartLast?
  /// The least of the value domain of bars, a sparkline, a line or an area.
  public var min: Double?
  /// The greatest of the value domain.
  public var max: Double?
  /// The reference lines across a bar chart, a sparkline, a line or an area.
  public var marks: [ChartMark] = []
  /// What a donut's middle says, in place of the sum of its values.
  public var total: Spans?
  /// The line under a donut's ring.
  public var caption: Spans?
  /// A heatmap's tooltips, indexed like its cells.
  public var tips: ChartTips?
  /// A heatmap's label for each row.
  public var rows: [String] = []
  /// A heatmap's month labels above its columns.
  public var cols: [ChartCol] = []

  public var body: some View {
    EnvironmentReader { environment in
      ChartCells(chart: self, part: environment.hoveredPart)
    }
  }

  private init(_ data: ChartData) {
    self.data = data
  }

  /// A heatmap of `cells`, rows of columns of intensities from 0 to 1; a `nil` cell draws
  /// transparent.
  public init(heatmap cells: [[Double?]]) {
    self.init(.heatmap(cells))
  }

  /// A bar chart of `bars`, sharing the row's width.
  public init(bars: [ChartBar]) {
    self.init(.bars(bars))
  }

  /// A one-line row of thin `spark` bars, a trend beside a number.
  public init(spark: [ChartBar]) {
    self.init(.spark(spark))
  }

  /// A line of one series of `points` over time, with its last value beside the plot; a
  /// gap breaks the line.
  public init(line points: [ChartValue]) {
    self.init(.line(points))
  }

  /// A one-series ``init(line:)`` of the numbers `values`, in order.
  public init(line values: some Sequence<Double>) {
    self.init(.line(values.map { ChartValue($0) }))
  }

  /// A one-series ``init(line:)`` of the numbers `values`, a `nil` one a gap.
  public init(line values: some Sequence<Double?>) {
    self.init(.line(values.map { ChartValue($0) }))
  }

  /// Several lines over the same time and value domain, with a row of their names above and
  /// no last value.
  public init(lines series: [ChartSeries]) {
    self.init(.lines(series))
  }

  /// An area of one series of `points` over time, filled from the plot's lowest row in a
  /// soft shade, with its last value beside the plot; a gap leaves its column empty.
  public init(area points: [ChartValue]) {
    self.init(.area(points))
  }

  /// A one-series ``init(area:)`` of the numbers `values`, in order.
  public init(area values: some Sequence<Double>) {
    self.init(.area(values.map { ChartValue($0) }))
  }

  /// A one-series ``init(area:)`` of the numbers `values`, a `nil` one a gap.
  public init(area values: some Sequence<Double?>) {
    self.init(.area(values.map { ChartValue($0) }))
  }

  /// Several areas over the same time and value domain, each filled in its own color, the
  /// smallest value in front.
  public init(areas series: [ChartSeries]) {
    self.init(.areas(series))
  }

  /// A bar cut into `segments`, one per entry from the left, sized by its share of the
  /// total, with a row for each under it.
  public init(donut segments: [ChartSegment]) {
    self.init(.donut(segments))
  }

  /// This chart at `size`.
  public func size(_ size: MeterSize) -> Self {
    setting(\.size, size)
  }

  /// This chart filled with `token`: its bars, its cells, the first series of a line or
  /// area, the first segment of a donut.
  public func token(_ token: SpanToken) -> Self {
    setting(\.token, token)
  }

  /// This chart with `summary` under it and as its accessible name.
  public func summary(_ summary: some SpansConvertible) -> Self {
    setting(\.summary, summary.spans)
  }

  /// This chart with `unit` written after every value it prints.
  public func unit(_ unit: String) -> Self {
    setting(\.unit, unit)
  }

  /// This line or area showing, or hiding, its last value beside the plot.
  public func last(_ show: Bool) -> Self {
    setting(\.last, .show(show))
  }

  /// This line or area with `text` beside its last point instead of the value.
  public func last(_ text: some SpansConvertible) -> Self {
    setting(\.last, .text(text.spans))
  }

  /// This line or area with `labels` under its points, the first at the plot's left edge
  /// and the last at its right.
  public func labels(_ labels: [String]) -> Self {
    setting(\.labels, labels)
  }

  /// This chart with the value domain `min` to `max`, outside which values are clamped;
  /// a bound not given is left as it is.
  public func domain(min: Double? = nil, max: Double? = nil) -> Self {
    var copy = self
    if let min { copy.min = min }
    if let max { copy.max = max }
    return copy
  }

  /// This chart with reference lines `marks` across it, in value units.
  public func marks(_ marks: [ChartMark]) -> Self {
    setting(\.marks, marks)
  }

  /// This donut with `total` in its middle instead of the sum of its values.
  public func total(_ total: some SpansConvertible) -> Self {
    setting(\.total, total.spans)
  }

  /// This donut with `caption` beside its total.
  public func caption(_ caption: some SpansConvertible) -> Self {
    setting(\.caption, caption.spans)
  }

  /// This heatmap with a label per row; an empty one leaves a row unlabeled.
  public func rows(_ labels: [String]) -> Self {
    setting(\.rows, labels)
  }

  /// This heatmap with month labels above its columns.
  public func cols(_ cols: [ChartCol]) -> Self {
    setting(\.cols, cols)
  }

  /// This heatmap with a tooltip per cell, indexed like its cells; `nil` is none.
  public func tips(_ tips: [[String?]]) -> Self {
    setting(\.tips, ChartTips(tips))
  }
}
