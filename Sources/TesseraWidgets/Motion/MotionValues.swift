import TesseraCore

/// A spinner's indicator.
package enum SpinnerVariant: NamedOption {
  /// A ten-frame braille glyph, one after another.
  case braille
  /// Three dots that light up in sequence.
  case dots
  /// One bright dot travels around a dim circle.
  case orbit
  /// A thinking glyph that cycles through a burst of stars.
  case starburst
}

/// How a shimmer's band of light moves.
package enum ShimmerVariant: NamedOption {
  /// Travels rightward and, on reaching the end, starts again from the left.
  case classic
  /// Bounces back and forth.
  case kitt
}

/// The three colors of a shimmer's sweep, each a span token that names a color; a `low`
/// left out is the theme's secondary color, and a `mid` or `high` left out its text color.
@_spi(Kinds) public struct ShimmerPalette: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["high", "low", "mid"] }

  /// The color outside the band.
  public var low: SpanToken?
  /// The color at the band's edges.
  public var mid: SpanToken?
  /// The color at the band's middle.
  public var high: SpanToken?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [:]
    fields["low"] = low?.descriptionValue
    fields["mid"] = mid?.descriptionValue
    fields["high"] = high?.descriptionValue
    return .record(fields)
  }

  /// A sweep from `low` through `mid` to `high`.
  public init(low: SpanToken? = nil, mid: SpanToken? = nil, high: SpanToken? = nil) {
    self.low = low
    self.mid = mid
    self.high = high
  }
}

/// A skeleton's look.
package enum SkeletonVariant: NamedOption {
  /// Soft blocks that turn a step brighter every other second.
  case pulse
  /// Pale blocks over which a brighter stripe keeps moving.
  case shimmer
  /// Only the shapes' borders, dashed, unfilled and still.
  case wire
}

/// What a skeleton stands for.
public enum SkeletonShape: NamedOption {
  /// A square for a portrait with two lines of text next to it, the lower one shorter.
  case avatar
  /// One block as wide as the view.
  case block
  /// Stands for a line of ``Stats`` tiles.
  case card
  /// Table-like rows.
  case rows
  /// Ragged lines of text.
  case text
}

/// How an elapsed timer reads.
public enum ElapsedFormat: NamedOption {
  /// A clock: `0:12`, `4:05`, `1:02:03`.
  case clock
  /// Tenths, minutes and hours: `12.3s`, `4m 05s`, `1h 02m`.
  case short
}

/// The shape a gauge is sent as.
package enum GaugeVariant: NamedOption {
  /// A single horizontal track with rounded ends, filled from the left.
  case bar
  /// A grid of squares, ten columns wide.
  case blocks
  /// A ring filling clockwise from twelve o'clock.
  case ring
}

/// A tick on a ``Gauge``'s bar: a limit or a point of interest.
public struct GaugeMark: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["at", "icon", "title", "tone"] }

  /// Where on the track, in the units of the gauge's range.
  package var at: Double
  /// The tick's color.
  package var tone: Tone?
  /// Its tooltip on a bar, which only a host shows.
  package var title: String?
  /// The icon drawn on the track, which breaks the track around it, on a bar.
  package var icon: IconName?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["at": .number(at)]
    fields["tone"] = tone?.descriptionValue
    fields["title"] = title.map(DescriptionValue.string)
    fields["icon"] = icon?.descriptionValue
    return .record(fields)
  }

  /// A tick at `at`, in the units of the gauge's range, colored by `tone`, drawing `icon`.
  public init(at: Double, tone: Tone? = nil, icon: IconName? = nil) {
    self.at = at
    self.tone = tone
    self.icon = icon
  }

  /// A tick with `help` as the tooltip a host shows for it.
  @_spi(Kinds) public init(
    at: Double, tone: Tone? = nil, help: String?, icon: IconName? = nil
  ) {
    self.init(at: at, tone: tone, icon: icon)
    title = help
  }
}

/// A reference line across a ``Chart`` of bars, or a line or area chart, such as a limit.
public struct ChartMark: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["title", "tone", "value"] }

  package var value: Double
  package var tone: Tone?
  package var label: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["value": .number(value)]
    fields["tone"] = tone?.descriptionValue
    fields["title"] = label.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A line across the chart at `value`, in the chart's own units. `tone` colors the line,
  /// which is muted without one, and `label` is written at its right end where the chart
  /// has room for it.
  public init(_ value: Double, tone: Tone? = nil, label: String? = nil) {
    self.value = value
    self.tone = tone
    self.label = label
  }
}

/// A label above one column of a heatmap ``Chart``, such as the month that starts there.
public struct ChartColumn: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["at", "label"] }

  package var at: Int
  package var label: String

  package var descriptionValue: DescriptionValue {
    .record(["at": .integer(at), "label": .string(label)])
  }

  /// `label` written above the column at index `at`, counted from zero. A label that would
  /// touch the one before it is left out.
  public init(at: Int, label: String) {
    self.at = at
    self.label = label
  }
}

/// One bar of a bar ``Chart`` or of a sparkline.
public struct ChartBar: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["label", "title", "tone", "value"] }

  package var value: Double
  package var label: String?
  package var help: String?
  package var tone: Tone?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["value": .number(value)]
    fields["label"] = label.map(DescriptionValue.string)
    fields["title"] = help.map(DescriptionValue.string)
    fields["tone"] = tone?.descriptionValue
    return .record(fields)
  }

  /// A bar as high as `value`, with `label` under it. `tone` colors this bar in place of
  /// the chart's color. Zero, a negative number and a value that is not a number leave
  /// only a sliver.
  public init(_ value: Double, label: String? = nil, tone: Tone? = nil) {
    self.value = value
    self.label = label
    self.tone = tone
  }

  /// This bar saying `text` while the pointer is on it, in place of its label and value.
  /// A sparkline needs a ``Chart/summary(_:)`` for the row the text is written in.
  public func help(_ text: String) -> Self {
    var copy = self
    copy.help = text
    return copy
  }
}

/// One point of a line or area ``Chart``, or of one of its series. A number literal is a
/// point and `nil` is a gap, so `[3, 4, nil, 6]` writes four points.
public struct ChartValue: ExpressibleByFloatLiteral,
  ExpressibleByIntegerLiteral, ExpressibleByNilLiteral, Hashable, PropValue, Sendable
{
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["label", "title", "value"] }

  package var value: Double?
  package var label: String?
  package var help: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [:]
    fields["value"] = value.map(DescriptionValue.number)
    fields["label"] = label.map(DescriptionValue.string)
    fields["title"] = help.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A point at `value`; `nil`, or a value that is not a number, is a gap. `label` is
  /// written under the point when the chart is given no ``Chart/labels(_:)``.
  public init(_ value: Double?, label: String? = nil) {
    self.value = value
    self.label = label
  }

  /// A point of the number `value`.
  public init(floatLiteral value: Double) {
    self.init(value)
  }

  /// A point of the number `value`.
  public init(integerLiteral value: Int) {
    self.init(Double(value))
  }

  /// A gap.
  public init(nilLiteral: ()) {
    self.init(nil)
  }

  /// This point saying `text` while the pointer is on its column, in place of the values
  /// there. When several points share a column, the help of the largest one shows. The
  /// chart needs labels or a ``Chart/summary(_:)`` for the row the text is written in.
  public func help(_ text: String) -> Self {
    var copy = self
    copy.help = text
    return copy
  }
}

/// One of the series of a ``Chart`` of several lines or areas.
public struct ChartSeries: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["label", "token", "values"] }

  package var label: String?
  package var token: SpanToken?
  package var values: [ChartValue]

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["values": values.descriptionValue]
    fields["label"] = label.map(DescriptionValue.string)
    fields["token"] = token?.descriptionValue
    return .record(fields)
  }

  /// A series of `values`, named `label` in the row above the plot and drawn in the color
  /// of `token`, or else in a color by its place, of six, so a seventh series repeats
  /// one. The series of a chart share their positions across it by index.
  public init(_ label: String? = nil, token: SpanToken? = nil, values: [ChartValue]) {
    self.label = label
    self.token = token
    self.values = values
  }

  /// A series of the numbers `values`, in order.
  public init(
    _ label: String? = nil, token: SpanToken? = nil, values: some Sequence<Double>
  ) {
    self.init(label, token: token, values: values.map { ChartValue($0) })
  }

  /// A series of the numbers `values`, in order, a `nil` one a gap.
  public init(
    _ label: String? = nil, token: SpanToken? = nil, values: some Sequence<Double?>
  ) {
    self.init(label, token: token, values: values.map { ChartValue($0) })
  }
}

/// One share of the total of a donut ``Chart``.
public struct ChartSegment: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["label", "title", "token", "value"] }

  package var value: Double
  package var label: String?
  package var token: SpanToken?
  package var help: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["value": .number(value)]
    fields["label"] = label.map(DescriptionValue.string)
    fields["token"] = token?.descriptionValue
    fields["title"] = help.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A share of `value`, named `label` in the legend and drawn in the color of `token`, or
  /// else in one of its own. Zero, a negative number and a value that is not a number take
  /// no part of the bar, and the segment is still listed.
  public init(_ value: Double, label: String? = nil, token: SpanToken? = nil) {
    self.value = value
    self.label = label
    self.token = token
  }

  /// This segment with `text` in its legend row while the pointer is on the row or on its
  /// part of the bar.
  public func help(_ text: String) -> Self {
    var copy = self
    copy.help = text
    return copy
  }
}

/// What a chart draws, with the data of its shape.
package enum ChartData: Hashable, PropValue, Sendable {
  /// A line's fuller fill under one series.
  case area([ChartValue])
  /// A line's fuller fill under every one of several series.
  case areas([ChartSeries])
  /// One bar per entry.
  case bars([ChartBar])
  /// Shares of a total, drawn as one bar cut into parts, with a legend row for each below.
  case donut([ChartSegment])
  /// Rows of columns of intensities from 0 to 1, a missing cell drawn transparent.
  case heatmap([[Double?]])
  /// A line of one series over time.
  case line([ChartValue])
  /// Several lines over the same time and value domain.
  case lines([ChartSeries])
  /// Several narrow bars in a single line of text.
  case spark([ChartBar])

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> {
    ["area", "areas", "bars", "donut", "heatmap", "line", "lines", "spark"]
  }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .area(let values): .record(["area": values.descriptionValue])
    case .areas(let series): .record(["areas": series.descriptionValue])
    case .bars(let bars): .record(["bars": bars.descriptionValue])
    case .donut(let segments): .record(["donut": segments.descriptionValue])
    case .heatmap(let rows):
      .record([
        "heatmap": .list(
          rows.map { row in
            .list(row.map { $0.map(DescriptionValue.number) ?? .name("none") })
          }
        )
      ])
    case .line(let values): .record(["line": values.descriptionValue])
    case .lines(let series): .record(["lines": series.descriptionValue])
    case .spark(let bars): .record(["spark": bars.descriptionValue])
    }
  }
}

/// What a line or area chart shows beside its last point.
package enum ChartLast: Equatable, PropValue, Sendable {
  /// Shows the last value, or hides it.
  case show(Bool)
  /// Shows this text in place of the value.
  case text(Spans)

  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["show", "text"] }

  package var descriptionValue: DescriptionValue {
    switch self {
    case .show(let show): .record(["show": .bool(show)])
    case .text(let text): .record(["text": text.descriptionValue])
    }
  }
}

/// A heatmap's tooltips, a row of columns, each cell's one or none.
package struct ChartTips: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .list }

  /// The tooltips, indexed like the heatmap's cells; `nil` is none.
  package var rows: [[String?]]

  package var descriptionValue: DescriptionValue {
    .list(
      rows.map { row in
        .list(row.map { $0.map(DescriptionValue.string) ?? .name("none") })
      }
    )
  }

  /// The tooltips `rows`.
  package init(_ rows: [[String?]]) {
    self.rows = rows
  }
}
