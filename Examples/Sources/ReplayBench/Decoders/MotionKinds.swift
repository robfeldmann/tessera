import Tessera
@_spi(Kinds) import TesseraWidgets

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
      var v = Shimmer("")
      r.set(&v, "text", \.text)
      r.set(&v, "spans", \.text)
      let style: ShimmerStyle
      let variant: ShimmerVariant? = r.take("mode")
      switch variant {
      case .classic: style = .classic
      case .kitt: style = .kitt
      case nil: style = .automatic
      }
      r.set(&v, "palette", \.palette)
      return AnyView(v.shimmerStyle(style))
    }
  }

  static func skeleton() -> KindDecoder {
    KindDecoder("skeleton") { r in
      var v = Skeleton()
      let style: SkeletonStyle
      let variant: SkeletonVariant? = r.take("variant")
      switch variant {
      case .pulse: style = .pulse
      case .shimmer: style = .shimmer
      case .wire: style = .wire
      case nil: style = .automatic
      }
      r.set(&v, "shape", \.shape)
      r.set(&v, "lines", \.lines)
      r.set(&v, "rows", \.rows)
      r.set(&v, "tiles", \.tiles)
      return AnyView(v.skeletonStyle(style))
    }
  }

  static func elapsed() -> KindDecoder {
    KindDecoder("elapsed") { r in
      var v = Elapsed()
      r.set(&v, "age", \.age)
      r.set(&v, "stopped", \.stopped)
      r.set(&v, "format", \.format)
      return AnyView(v)
    }
  }

  static func rate() -> KindDecoder {
    KindDecoder("rate") { r in
      var v = Rate()
      r.set(&v, "value", \.value)
      r.set(&v, "unit", \.unit)
      return AnyView(v)
    }
  }

  static func progress() -> KindDecoder {
    KindDecoder("progress") { r in
      var v = ProgressView()
      r.set(&v, "value", \.value)
      r.set(&v, "label", \.label)
      return AnyView(v)
    }
  }

  static func meter() -> KindDecoder {
    KindDecoder("meter") { r in
      var v = Meter()
      r.set(&v, "value", \.value)
      r.set(&v, "parts", \.parts)
      r.set(&v, "thresholds", \.thresholds)
      let style: MeterStyle
      let variant: MeterVariant? = r.take("style")
      switch variant {
      case .bar: style = .bar
      case .blocks: style = .blocks
      case .ring: style = .ring
      case nil: style = .automatic
      }
      r.set(&v, "size", \.size)
      r.set(&v, "steps", \.steps)
      r.set(&v, "marks", \.marks)
      r.set(&v, "label", \.label)
      r.set(&v, "total", \.total)
      return AnyView(v.meterStyle(style))
    }
  }

  static func chart() -> KindDecoder {
    KindDecoder("chart") { r in
      var v = Chart(bars: [])
      if let data = Self.chartData(r) { v.data = data }
      r.set(&v, "size", \.size)
      r.set(&v, "token", \.token)
      r.set(&v, "summary", \.summary)
      r.set(&v, "labels", \.labels)
      r.set(&v, "unit", \.unit)
      r.set(&v, "last", \.last)
      r.set(&v, "min", \.min)
      r.set(&v, "max", \.max)
      r.set(&v, "marks", \.marks)
      r.set(&v, "total", \.total)
      r.set(&v, "caption", \.caption)
      r.set(&v, "tips", \.tips)
      r.set(&v, "rows", \.rows)
      r.set(&v, "cols", \.cols)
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
  /// The data of a `chart`, which the wire spells as its `kind` and the `series` or `cells`
  /// that kind draws; the other is left unread, so a recording that sends both is
  /// reported for it.
  @MainActor
  fileprivate static func chartData(_ r: NodeReader) -> ChartData? {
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
        return .heatmap(try [[Double?]](wire: data ?? .array([])))
      case "bars":
        return .bars(try [ChartBar](wire: data ?? .array([])))
      case "spark":
        return .spark(try [ChartBar](wire: data ?? .array([])))
      case "donut":
        return .donut(try [ChartSegment](wire: data ?? .array([])))
      case "line", "area":
        let wire = data ?? .array([])
        var several = false
        if case .array(let items) = wire, case .object(let fields)? = items.first {
          several = fields["values"] != nil
        }
        if several {
          let lines = try [ChartSeries](wire: wire)
          return kind == "line" ? .lines(lines) : .areas(lines)
        }
        let points = try [ChartValue](wire: wire)
        return kind == "line" ? .line(points) : .area(points)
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
