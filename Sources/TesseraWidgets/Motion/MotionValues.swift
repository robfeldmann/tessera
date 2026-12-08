import TesseraCore

/// A spinner's indicator.
@_spi(Kinds) public enum SpinnerStyle: NamedOption {
  /// A ten-frame braille glyph, one after another.
  case braille
  /// Three dots pulsing one after another.
  case dots
  /// A dot circling a faint ring.
  case orbit
  /// A thinking glyph that cycles through a burst of stars.
  case starburst
}

/// How a shimmer's band of light moves.
@_spi(Kinds) public enum ShimmerMode: NamedOption {
  /// Sweeps left to right and restarts.
  case classic
  /// Bounces back and forth.
  case kitt
}

/// The three colors of a shimmer's sweep, each a span token that names a color; a color
/// left out is the theme's text color.
@_spi(Kinds) public struct ShimmerPalette: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["high", "low", "mid"] }

  /// The color at the band's edges and outside it.
  public var low: SpanToken?
  /// The color between the edge and the middle.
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
@_spi(Kinds) public enum SkeletonVariant: NamedOption {
  /// Soft blocks breathing slowly.
  case pulse
  /// Soft blocks with a band of light sweeping across them.
  case shimmer
  /// Dashed outlines with no fill and no motion.
  case wire
}

/// What a skeleton stands for.
@_spi(Kinds) public enum SkeletonShape: NamedOption {
  /// A disc beside a name line and a shorter line.
  case avatar
  /// One rounded rectangle filling the view.
  case block
  /// Stat tiles side by side.
  case card
  /// Table-like rows.
  case rows
  /// Ragged lines of text.
  case text
}

/// How an elapsed timer reads.
@_spi(Kinds) public enum ElapsedFormat: NamedOption {
  /// A clock: `0:12`, `4:05`, `1:02:03`.
  case clock
  /// Tenths, minutes and hours: `12.3s`, `4m 05s`, `1h 02m`.
  case short
}

/// The rung an effort glyph shows.
@_spi(Kinds) public enum EffortLevel: NamedOption {
  /// Not resolved yet: a dashed empty ring.
  case auto
  /// Four sixths, in the warning color.
  case high
  /// Two sixths, in the info color.
  case low
  /// A full ring on fire.
  case max
  /// Three sixths, in the accent color.
  case medium
  /// One sixth, muted.
  case minimal
  /// No arc.
  case off
  /// Five sixths, in the error color.
  case xhigh
}

/// A meter's shape.
@_spi(Kinds) public enum MeterStyle: NamedOption {
  /// A rounded track that grows along its width.
  case bar
  /// A grid of squares, ten columns wide.
  case blocks
  /// A ring filling clockwise from twelve o'clock.
  case ring
}

/// A meter's or a chart's size.
@_spi(Kinds) public enum MeterSize: NamedOption {
  /// Large.
  case lg
  /// Medium.
  case md
  /// Small.
  case sm
}

/// A tick on a meter's track: a limit or a point of interest.
@_spi(Kinds) public struct MeterMark: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["at", "icon", "title", "tone"] }

  /// Where on the track, from 0 to 1.
  public var at: Double
  /// The tick's color.
  public var tone: Tone?
  /// Its tooltip, on a bar.
  public var title: String?
  /// The icon drawn on the track, which breaks the track around it, on a bar.
  public var icon: IconName?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["at": .number(at)]
    fields["tone"] = tone?.descriptionValue
    fields["title"] = title.map(DescriptionValue.string)
    fields["icon"] = icon?.descriptionValue
    return .record(fields)
  }

  /// A tick at `at`, in `tone`, with the tooltip `title`, drawing `icon`.
  public init(
    at: Double,
    tone: Tone? = nil,
    title: String? = nil,
    icon: IconName? = nil
  ) {
    self.at = at
    self.tone = tone
    self.title = title
    self.icon = icon
  }
}

/// A horizontal reference line on a chart.
@_spi(Kinds) public struct ChartMark: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["title", "tone", "value"] }

  /// Where, in the chart's value units.
  public var value: Double
  /// The line's color; the muted foreground without one.
  public var tone: Tone?
  /// Its tooltip.
  public var title: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["value": .number(value)]
    fields["tone"] = tone?.descriptionValue
    fields["title"] = title.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A line at `value`, colored by `tone`, with the tooltip `title`.
  public init(_ value: Double, tone: Tone? = nil, title: String? = nil) {
    self.value = value
    self.tone = tone
    self.title = title
  }
}

/// A month label above a heatmap's column.
@_spi(Kinds) public struct ChartCol: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["at", "label"] }

  /// The 0-based column it sits above.
  public var at: Int
  /// The label.
  public var label: String

  package var descriptionValue: DescriptionValue {
    .record(["at": .integer(at), "label": .string(label)])
  }

  /// A label `label` above column `at`.
  public init(at: Int, label: String) {
    self.at = at
    self.label = label
  }
}

/// A bar of a bar chart or a sparkline.
@_spi(Kinds) public struct ChartBar: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["label", "title", "tone", "value"] }

  /// The bar's value; a zero, negative or missing one draws a stub.
  public var value: Double
  /// Its x label.
  public var label: String?
  /// Its tooltip, else the label.
  public var title: String?
  /// Fills this bar instead of the chart's token.
  public var tone: Tone?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["value": .number(value)]
    fields["label"] = label.map(DescriptionValue.string)
    fields["title"] = title.map(DescriptionValue.string)
    fields["tone"] = tone?.descriptionValue
    return .record(fields)
  }

  /// A bar of `value`, labeled `label`, with the tooltip `title`, filled in `tone`.
  public init(
    _ value: Double,
    label: String? = nil,
    title: String? = nil,
    tone: Tone? = nil
  ) {
    self.value = value
    self.label = label
    self.title = title
    self.tone = tone
  }
}

/// One point of a line or area chart, or of one of its series.
@_spi(Kinds)
public struct ChartValue: ExpressibleByFloatLiteral,
  ExpressibleByIntegerLiteral, ExpressibleByNilLiteral, Hashable, PropValue, Sendable
{
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["label", "title", "value"] }

  /// The point's value; none is a gap, where the line breaks.
  public var value: Double?
  /// Its x label, when the chart has no labels.
  public var label: String?
  /// Its tooltip.
  public var title: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = [:]
    fields["value"] = value.map(DescriptionValue.number)
    fields["label"] = label.map(DescriptionValue.string)
    fields["title"] = title.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A point of `value`, a gap when it is `nil`, labeled `label`, with the tooltip `title`.
  public init(_ value: Double?, label: String? = nil, title: String? = nil) {
    self.value = value
    self.label = label
    self.title = title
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
}

/// One of several series of a line or area chart.
@_spi(Kinds) public struct ChartSeries: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["label", "token", "values"] }

  /// Its legend chip and its part of the tooltip.
  public var label: String?
  /// Its color.
  public var token: SpanToken?
  /// Its points, sharing x positions by index with the other series'.
  public var values: [ChartValue]

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["values": values.descriptionValue]
    fields["label"] = label.map(DescriptionValue.string)
    fields["token"] = token?.descriptionValue
    return .record(fields)
  }

  /// A series named `label`, drawn in `token`, of `values`.
  public init(_ label: String? = nil, token: SpanToken? = nil, values: [ChartValue]) {
    self.label = label
    self.token = token
    self.values = values
  }
}

/// One segment of a donut chart.
@_spi(Kinds) public struct ChartSegment: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .record }

  package static var fields: Set<String> { ["label", "title", "token", "value"] }

  /// Its size; a zero, negative or missing one draws no segment but keeps its legend row.
  public var value: Double
  /// Its legend row.
  public var label: String?
  /// Its color.
  public var token: SpanToken?
  /// The tooltip it shares with its legend row.
  public var title: String?

  package var descriptionValue: DescriptionValue {
    var fields: [String: DescriptionValue] = ["value": .number(value)]
    fields["label"] = label.map(DescriptionValue.string)
    fields["token"] = token?.descriptionValue
    fields["title"] = title.map(DescriptionValue.string)
    return .record(fields)
  }

  /// A segment of `value`, named `label`, drawn in `token`, with the tooltip `title`.
  public init(
    _ value: Double,
    label: String? = nil,
    token: SpanToken? = nil,
    title: String? = nil
  ) {
    self.value = value
    self.label = label
    self.token = token
    self.title = title
  }
}

/// What a chart draws, with the data of its shape.
@_spi(Kinds) public enum ChartData: Hashable, PropValue, Sendable {
  /// A line's fuller fill under one series.
  case area([ChartValue])
  /// A line's fuller fill under every one of several series.
  case areas([ChartSeries])
  /// One bar per entry.
  case bars([ChartBar])
  /// A ring of segments with a legend beside it.
  case donut([ChartSegment])
  /// Rows of columns of intensities from 0 to 1, a missing cell drawn transparent.
  case heatmap([[Double?]])
  /// A line of one series over time.
  case line([ChartValue])
  /// Several lines over the same time and value domain.
  case lines([ChartSeries])
  /// A one-line row of thin bars.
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
@_spi(Kinds) public enum ChartLast: Equatable, PropValue, Sendable {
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
@_spi(Kinds) public struct ChartTips: Hashable, PropValue, Sendable {
  package static var propKinds: PropKinds { .list }

  /// The tooltips, indexed like the heatmap's cells; `nil` is none.
  public var rows: [[String?]]

  package var descriptionValue: DescriptionValue {
    .list(
      rows.map { row in
        .list(row.map { $0.map(DescriptionValue.string) ?? .name("none") })
      }
    )
  }

  /// The tooltips `rows`.
  public init(_ rows: [[String?]]) {
    self.rows = rows
  }
}
