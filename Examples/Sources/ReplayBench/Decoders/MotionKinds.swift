import Tessera
@_spi(Kinds) import TesseraWidgets

/// What a `chart` sends as `last`: whether to show the value, or the text in its place.
private enum ChartLastValue: WireDecodable {
  case show(Bool)
  case text(Spans)

  init(wire: WireValue) throws(WireFault) {
    if case .bool(let show) = wire {
      self = .show(show)
    } else {
      self = .text(try Spans(wire: wire))
    }
  }
}

extension KindDecoders {
  static func spinner() -> KindDecoder {
    KindDecoder("spinner") { r in
      var v = Spinner()
      let style: SpinnerStyle
      let variant: SpinnerVariant? = r.take("style")
      switch variant {
      case .braille: style = .braille
      case .dots: style = .dots
      case .orbit: style = .orbit
      case .starburst: style = .starburst
      case nil: style = .automatic
      }
      r.set(&v, "label", \.label)
      return AnyView(v.spinnerStyle(style))
    }
  }

  static func shimmer() -> KindDecoder {
    KindDecoder("shimmer") { r in
      let text: Spans? = r.take("text")
      var v = Shimmer(r.take("spans") ?? text ?? Spans(""))
      let style: ShimmerStyle
      let variant: ShimmerVariant? = r.take("mode")
      switch variant {
      case .classic: style = .classic
      case .kitt: style = .kitt
      case nil: style = .automatic
      }
      r.apply(&v, "palette") { $0.palette($1) }
      return AnyView(v.shimmerStyle(style))
    }
  }

  static func skeleton() -> KindDecoder {
    KindDecoder("skeleton") { r in
      var v = Skeleton(r.take("shape"))
      let style: SkeletonStyle
      let variant: SkeletonVariant? = r.take("variant")
      switch variant {
      case .pulse: style = .pulse
      case .shimmer: style = .shimmer
      case .wire: style = .wire
      case nil: style = .automatic
      }
      r.apply(&v, "lines") { $0.lines($1) }
      r.apply(&v, "rows") { $0.rows($1) }
      r.apply(&v, "tiles") { $0.tiles($1) }
      return AnyView(v.skeletonStyle(style))
    }
  }

  static func elapsed() -> KindDecoder {
    KindDecoder("elapsed") { r in
      var v = Elapsed(age: r.take("age"), stopped: r.take("stopped"))
      r.apply(&v, "format") { $0.format($1) }
      return AnyView(v)
    }
  }

  static func rate() -> KindDecoder {
    KindDecoder("rate") { r in
      let v = Rate(r.take("value"), unit: r.take("unit"))
      return AnyView(v)
    }
  }

  static func progress() -> KindDecoder {
    KindDecoder("progress") { r in
      let value: Double? = r.take("value")
      let label: Spans? = r.take("label")
      let v = label.map { ProgressView($0, value: value) } ?? ProgressView(value: value)
      return AnyView(v)
    }
  }

  static func meter() -> KindDecoder {
    KindDecoder("meter") { r in
      let parts: [GaugePart] = r.take("parts") ?? []
      var v = Gauge(parts: parts, value: r.take("value"))
      if let thresholds: Thresholds = r.take("thresholds") {
        v = v.thresholds(thresholds)
      }
      let style: GaugeStyle
      let variant: GaugeVariant? = r.take("style")
      switch variant {
      case .bar: style = .bar
      case .blocks: style = .blocks
      case .ring: style = .ring
      case nil: style = .automatic
      }
      if let size: ControlSize = r.take("size") { v = v.controlSize(size) }
      if let steps: Int = r.take("steps") { v = v.steps(steps) }
      if let marks: [GaugeMark] = r.take("marks") { v = v.marks(marks) }
      if let label: Spans = r.take("label") { v = v.currentValueLabel(label) }
      if let total: Spans = r.take("total") { v = v.total(total) }
      return AnyView(v.gaugeStyle(style))
    }
  }

  static func chart() -> KindDecoder {
    KindDecoder("chart") { r in
      var v = Self.chartData(r) ?? Chart(bars: [ChartBar]())
      if let size: ControlSize = r.take("size") { v = v.controlSize(size) }
      if let token: SpanToken = r.take("token") { v = v.token(token) }
      if let summary: Spans = r.take("summary") { v = v.summary(summary) }
      if let labels: [String] = r.take("labels") { v = v.labels(labels) }
      if let unit: String = r.take("unit") { v = v.unit(unit) }
      switch r.take("last") as ChartLastValue? {
      case .show(let show): v = v.lastValue(show)
      case .text(let text): v = v.lastValue(text)
      case nil: break
      }
      v = v.domain(min: r.take("min"), max: r.take("max"))
      if let marks: [ChartMark] = r.take("marks") { v = v.marks(marks) }
      if let total: Spans = r.take("total") { v = v.total(total) }
      if let caption: Spans = r.take("caption") { v = v.caption(caption) }
      if let tips: [[String?]] = r.take("tips") { v = v.cellHelp(tips) }
      if let rows: [String] = r.take("rows") { v = v.rows(rows) }
      if let columns: [ChartColumn] = r.take("cols") { v = v.columns(columns) }
      return AnyView(v)
    }
  }

  static func motionDecoders() -> [KindDecoder] {
    [
      spinner(), shimmer(), skeleton(), elapsed(), rate(), progress(), meter(), chart(),
    ]
  }
}

extension KindDecoders {
  /// The `chart` of the data, which the wire spells as its `kind` and the `series` or `cells`
  /// that kind draws; the other is left unread, so a recording that sends both is
  /// reported for it.
  @MainActor
  fileprivate static func chartData(_ r: NodeReader) -> Chart? {
    let kind: String? = r.take("kind")
    guard let kind else {
      r.report(prop: "kind", .badValue("a chart has no `kind`"))
      return nil
    }
    let dataProp = kind == "heatmap" ? "cells" : "series"
    let data = r.raw(dataProp)
    do {
      switch kind {
      case "heatmap":
        return Chart(heatmap: try [[Double?]](wire: data ?? .array([])))
      case "bars":
        return Chart(bars: try [ChartBar](wire: data ?? .array([])))
      case "spark":
        return Chart(spark: try [ChartBar](wire: data ?? .array([])))
      case "donut":
        return Chart(donut: try [ChartSegment](wire: data ?? .array([])))
      case "line", "area":
        let wire = data ?? .array([])
        var several = false
        if case .array(let items) = wire, case .object(let fields)? = items.first {
          several = fields["values"] != nil
        }
        if several {
          let lines = try [ChartSeries](wire: wire)
          return kind == "line" ? Chart(lines: lines) : Chart(areas: lines)
        }
        let points = try [ChartValue](wire: wire)
        return kind == "line" ? Chart(line: points) : Chart(area: points)
      default:
        r.report(
          prop: "kind",
          .badValue(
            "`\(kind)` is none of `area`, `bars`, `donut`, `heatmap`, `line`, `spark`"))
        return nil
      }
    } catch {
      r.report(prop: dataProp, .badValue(error.detail))
      return nil
    }
  }
}
