import TesseraCore

/// A plot of numbers (`chart`). Which plot you get depends on the initializer: heatmap
/// cells, bars, a sparkline, one or several lines or filled areas, or the segments of a
/// donut.
///
/// A `summary` is printed below the plot, and its text without styling is what a screen
/// reader calls the chart. The chart shows the data it was last given, so changing the data
/// changes the plot.
@_spi(Kinds) public struct Chart: KindView, StyledView {
  package static var role: String { "chart" }

  package static var cells: KindCells { .drawn }

  package static var props: [KindProp<Self>] {
    [
      KindProp("data", \.data),
      KindProp("controlSize", \.controlSize),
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
  public var controlSize: ControlSize?
  /// The color of its bars, its cells, its first series and its first segment.
  public var token: SpanToken?
  /// A sentence about the data, written below the plot; assistive technology reads it as
  /// the chart's name.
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
  /// The total written above a donut's bar, in place of the sum of its values.
  public var total: Spans?
  /// A note beside a donut's total.
  public var caption: Spans?
  /// A heatmap's tooltips, indexed like its cells.
  public var tips: ChartTips?
  /// A heatmap's label for each row.
  public var rows: [String] = []
  /// A heatmap's month labels above its columns.
  public var cols: [ChartCol] = []
  /// The words of the environment the view sits in.
  var wording = Wording()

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

  /// Tiny bars, one per `spark` value, in a single line: enough to show which way a number
  /// has been going.
  public init(spark: [ChartBar]) {
    self.init(.spark(spark))
  }

  /// One series of `points` joined by a line, in order of time. The newest value is written
  /// next to the plot, and missing data interrupts the line.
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

  /// One series of `points` over time with the space below it shaded lightly, down to the
  /// bottom of the plot. The newest value is written next to it, and missing data leaves a
  /// column blank.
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

  /// One bar divided among `segments`, left to right in their order, each as wide as its
  /// value's fraction of the sum, followed by one legend row per segment.
  public init(donut segments: [ChartSegment]) {
    self.init(.donut(segments))
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }

  /// This chart at `size`.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size)
  }

  /// This chart colored `token`. That covers bars without a tone, heatmap cells, and
  /// whichever series or segment comes first, when it names no token of its own.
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

  /// This line or area with or without the newest value written next to it.
  public func last(_ show: Bool) -> Self {
    setting(\.last, .show(show))
  }

  /// This line or area with `text` beside its last point instead of the value.
  public func last(_ text: some SpansConvertible) -> Self {
    setting(\.last, .text(text.spans))
  }

  /// `labels` written below the points of this line or area. The outermost two line up with
  /// the two sides of the plot.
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

  /// This donut with `total` written above its bar instead of the sum of its values.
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
