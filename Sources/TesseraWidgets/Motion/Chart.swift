import TesseraCore

/// A picture of numbers: bars, a sparkline, lines, filled areas, a donut bar or a heatmap.
///
/// The initializer picks the form, and the chart draws the data it was last given.
///
/// ```swift
/// Chart(line: [182.0, 170, 165, 190, 175])
///   .unit("ms")
///   .summary("Response time")
/// ```
///
/// A `summary(_:)` is written below the chart, and is what a screen reader calls it. While
/// the pointer is on a column, a cell or a segment, the chart writes what it holds there.
public struct Chart: KindView, StyledView {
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
      KindProp("last", \.lastValue),
      KindProp("min", \.min),
      KindProp("max", \.max),
      KindProp("marks", \.marks),
      KindProp("total", \.total),
      KindProp("caption", \.caption),
      KindProp("tips", \.tips),
      KindProp("rows", \.rows),
      KindProp("cols", \.columns),
    ]
  }

  /// What the chart draws and its data.
  package var data: ChartData
  /// The chart's size.
  package var controlSize: ControlSize?
  /// The color of its bars, its cells, its first series and its first segment.
  package var token: SpanToken?
  /// A sentence about the data, written below the plot; assistive technology reads it as
  /// the chart's name.
  package var summary: Spans?
  /// The x labels of a line or area, by point index.
  package var labels: [String] = []
  /// The unit written after every value the chart prints.
  package var unit: String?
  /// What a line or area of one series shows beside its last point.
  package var lastValue: ChartLast?
  /// The least of the value domain of bars, a sparkline, a line or an area.
  package var min: Double?
  /// The greatest of the value domain.
  package var max: Double?
  /// The reference lines across a bar chart, a sparkline, a line or an area.
  package var marks: [ChartMark] = []
  /// The total written above a donut's bar, in place of the sum of its values.
  package var total: Spans?
  /// A note beside a donut's total.
  package var caption: Spans?
  /// A heatmap's tooltips, indexed like its cells.
  package var tips: ChartTips?
  /// A heatmap's label for each row.
  package var rows: [String] = []
  /// A heatmap's month labels above its columns.
  package var columns: [ChartColumn] = []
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

  /// A column of blocks for each of `bars`, left to right, rising from zero, with each
  /// bar's label under it and its value on it where the figures fit. A bar of zero or less
  /// is always a sliver, whatever the ``domain(_:)``: for data below zero, draw a line.
  public init(bars: [ChartBar]) {
    self.init(.bars(bars))
  }

  /// Bars of the numbers `values`, in order, without labels.
  public init(bars values: some Sequence<Double>) {
    self.init(.bars(values.map { ChartBar($0) }))
  }

  /// A sparkline: a bar one column wide and one row high for each of `bars`, to show which
  /// way a number has been going in the space of a word or two.
  public init(spark bars: [ChartBar]) {
    self.init(.spark(bars))
  }

  /// A sparkline of the numbers `values`, oldest first.
  public init(spark values: some Sequence<Double>) {
    self.init(.spark(values.map { ChartBar($0) }))
  }

  /// One series of `points` joined by a line, evenly spaced across the plot in order. The
  /// newest value is written beside it, and a gap breaks the line.
  ///
  /// Where the points outnumber the columns, each column shows the largest value of those
  /// in it, so a short dip can vanish. To show dips, pass the lowest value of each step.
  public init(line points: [ChartValue]) {
    self.init(.line(points))
  }

  /// A line through the numbers `values`, in order.
  public init(line values: some Sequence<Double>) {
    self.init(.line(values.map { ChartValue($0) }))
  }

  /// A line through the numbers `values`, in order, a `nil` one a gap.
  public init(line values: some Sequence<Double?>) {
    self.init(.line(values.map { ChartValue($0) }))
  }

  /// A line for each of `series` over the same positions and value scale, with their names
  /// in a row above. No last value is written beside several lines.
  ///
  /// Where the points outnumber the columns, each column shows the largest value of those
  /// in it, so a short dip can vanish. To show dips, pass the lowest value of each step.
  public init(lines series: [ChartSeries]) {
    self.init(.lines(series))
  }

  /// One series of `points` with the space under it filled. The newest value is written
  /// beside it, and a gap leaves its columns empty.
  ///
  /// Where the points outnumber the columns, each column shows the largest value of those
  /// in it, so a short dip can vanish. To show dips, pass the lowest value of each step.
  public init(area points: [ChartValue]) {
    self.init(.area(points))
  }

  /// An area under the numbers `values`, in order.
  public init(area values: some Sequence<Double>) {
    self.init(.area(values.map { ChartValue($0) }))
  }

  /// An area under the numbers `values`, in order, a `nil` one a gap.
  public init(area values: some Sequence<Double?>) {
    self.init(.area(values.map { ChartValue($0) }))
  }

  /// An area for each of `series` over the same positions and value scale, each in its own
  /// color with the smallest value in front, and their names in a row above.
  ///
  /// Where the points outnumber the columns, each column shows the largest value of those
  /// in it, so a short dip can vanish. To show dips, pass the lowest value of each step.
  public init(areas series: [ChartSeries]) {
    self.init(.areas(series))
  }

  /// One bar divided among `segments` from left to right, each as wide as its share of
  /// their sum. The sum is written above the bar, and a legend row for each segment below.
  public init(donut segments: [ChartSegment]) {
    self.init(.donut(segments))
  }

  /// A grid of shaded cells, one for each number of each row, from 0 for the faintest to 1
  /// for the fullest; `nil` leaves a cell empty. Where the columns do not all fit, the
  /// last ones show.
  public init(heatmap rows: [[Double?]]) {
    self.init(.heatmap(rows))
  }

  package mutating func takeStyle(from environment: EnvironmentValues) {
    wording = environment.wording
  }

  /// This chart at `size`, which is the height of bars, lines and areas, the width of a
  /// heatmap's cells, and the thickness and greatest width of a donut's bar. A sparkline is
  /// one row at every size. A chart has no extra small size, so `.xs` is the
  /// small one.
  public func controlSize(_ size: ControlSize) -> Self {
    setting(\.controlSize, size.raisedToCompact)
  }

  /// This chart in the color of `token`: bars without a tone, a sparkline, the cells of a
  /// heatmap, and the first series or segment without a token of its own. Without this the
  /// chart draws in the accent color, which `tint(_:)` changes.
  public func token(_ token: SpanToken) -> Self {
    setting(\.token, token)
  }

  /// This chart with `summary` written below it, which is also what a screen reader calls
  /// it.
  public func summary(_ summary: some SpansConvertible) -> Self {
    setting(\.summary, summary.spans)
  }

  /// This chart with `unit` after the values it writes, such as `ms` or `%`; a currency
  /// sign goes before them. A heatmap writes no values, so it does nothing there.
  public func unit(_ unit: String) -> Self {
    setting(\.unit, unit)
  }

  /// This line or area with or without the newest value beside its last point. It does
  /// nothing to several series or to the other forms.
  public func lastValue(_ show: Bool) -> Self {
    setting(\.lastValue, .show(show))
  }

  /// This line or area with `text` beside its last point in place of the value. It does
  /// nothing to several series or to the other forms.
  public func lastValue(_ text: some SpansConvertible) -> Self {
    setting(\.lastValue, .text(text.spans))
  }

  /// This line or area chart with `labels` under its points, one for each position, an
  /// empty one for none. Labels that would touch are thinned out. The other forms ignore
  /// them: a bar takes its label from ``ChartBar``, and a heatmap has ``rows(_:)`` and
  /// ``columns(_:)``.
  public func labels(_ labels: [String]) -> Self {
    setting(\.labels, labels)
  }

  /// This chart with a value scale from the start of `range` to its end, in place of one
  /// fitted to the data; values outside it are drawn at its edge. A bar of zero or less is
  /// a sliver even where the scale runs below zero. A donut and a heatmap have no scale.
  public func domain(_ range: ClosedRange<Double>) -> Self {
    domain(min: range.lowerBound, max: range.upperBound)
  }

  /// This chart with `min`, `max` or both as the ends of its value scale, the other end
  /// fitted to the data. A donut and a heatmap have no scale.
  public func domain(min: Double? = nil, max: Double? = nil) -> Self {
    var copy = self
    if let min { copy.min = min }
    if let max { copy.max = max }
    return copy
  }

  /// This chart with a line across it at each of `marks`, and its scale wide enough to
  /// reach them. A sparkline draws no line, though its scale still reaches them; a donut
  /// and a heatmap ignore them.
  public func marks(_ marks: [ChartMark]) -> Self {
    setting(\.marks, marks)
  }

  /// This donut with `total` above its bar in place of the sum of its values. Only a donut
  /// has a total.
  public func total(_ total: some SpansConvertible) -> Self {
    setting(\.total, total.spans)
  }

  /// This donut with `caption` after its total. Only a donut has a caption; the other forms
  /// take a ``summary(_:)``.
  public func caption(_ caption: some SpansConvertible) -> Self {
    setting(\.caption, caption.spans)
  }

  /// This heatmap with `labels` before its rows, an empty one for none. Only a heatmap has
  /// rows.
  public func rows(_ labels: [String]) -> Self {
    setting(\.rows, labels)
  }

  /// This heatmap with `columns` written above the columns they name. Only a heatmap takes
  /// them.
  public func columns(_ columns: [ChartColumn]) -> Self {
    setting(\.columns, columns)
  }

  /// This heatmap with a text for the pointer on each cell, by row and column as in the
  /// data, `nil` for none. It is written where the ``summary(_:)`` is, so a heatmap without
  /// a summary shows none. Only a heatmap has cells; the other forms take `help(_:)` on
  /// their values.
  public func cellHelp(_ texts: [[String?]]) -> Self {
    setting(\.tips, ChartTips(texts))
  }
}
