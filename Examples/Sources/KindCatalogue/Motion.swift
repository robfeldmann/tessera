import Tessera
@_spi(Kinds) import TesseraWidgets

// The Motion page's states, with the sample data of the reference's `motion` elements module
// and the Motion previews of its preview catalogue.

extension MotionPage {
  /// The states of the Motion page's kinds.
  public static var states: [KindState] {
    [
      KindState("spinner", "looks") { spinnerLooks() },
      KindState("spinner", "tones") { spinnerTones() },
      KindState("spinner", "looks-later", at: .milliseconds(360)) { spinnerLooks() },
      KindState("spinner", "narrow") { spinnerNarrow() },
      KindState("spinner", "looks-still", at: .milliseconds(360)) {
        spinnerLooks().reducesMotion()
      },

      KindState("shimmer", "default") { shimmer() },
      KindState("shimmer", "default-later", at: .milliseconds(960)) { shimmer() },
      KindState("shimmer", "default-back", at: .milliseconds(2_960)) { shimmer() },
      KindState("shimmer", "wrapped", at: .milliseconds(960)) {
        Shimmer("Rewriting the deploy script for staging...")
      },
      KindState("shimmer", "still", at: .milliseconds(960)) { shimmer().reducesMotion() },

      KindState("skeleton", "variants") { skeletonVariants() },
      KindState("skeleton", "variants-later", at: .milliseconds(960)) {
        skeletonVariants()
      },
      KindState("skeleton", "shimmer-later", at: .milliseconds(960)) {
        skeletonShapes(.shimmer)
      },
      KindState("skeleton", "pulse-later", at: .seconds(1)) {
        skeletonShapes(.pulse)
      },
      KindState("skeleton", "options") { skeletonOptions() },
      KindState("skeleton", "preview") { skeletonPreview() },
      KindState("skeleton", "mono", at: .milliseconds(960)) {
        skeletonParagraphAndRows()
      },
      KindState("skeleton", "variants-still", at: .milliseconds(960)) {
        skeletonVariants().reducesMotion()
      },

      KindState("elapsed", "default") { elapsed(building: true) },
      KindState("elapsed", "default-step-1") { elapsed(building: false) },
      KindState("elapsed", "preview-badges-and-elapsed") { elapsedPreview() },

      KindState("rate", "default") { rate(tokens: 42.26, idle: nil) },
      KindState("rate", "default-step-1") { rate(tokens: 88.5, idle: 7.5) },
      KindState("rate", "default-step-1-moving", at: .milliseconds(160)) {
        rateArriving()
      },
      KindState("rate", "default-step-1-still", at: .milliseconds(160)) {
        rateArriving().reducesMotion()
      },

      KindState("progress", "default", contentCharacters: "…") { progress() },
      KindState("progress", "moving", contentCharacters: "…") {
        progressMoving(value: 0, label: "Uploading…")
      },
      KindState("progress", "moving-step-1", contentCharacters: "…") {
        progressMoving(value: 0.7, label: "Uploading…")
      },
      KindState("progress", "moving-step-2") { progressMoving(value: 1, label: "Done") },

      KindState("meter", "bar") { meterBar() },
      KindState("meter", "level") { meterLevel(value: 0.84, label: "84%") },
      KindState("meter", "level-step-1") { meterLevel(value: 0.97, label: "97%") },
      KindState("meter", "ring") { meterRing() },
      KindState("meter", "blocks") { meterBlocks() },
      KindState("meter", "preview") { meterPreview() },

      KindState("chart", "heatmap") { chartHeatmap() },
      KindState("chart", "bars") { chartBars() },
      KindState("chart", "bars-grow") { chartBarsGrow(extra: []) },
      KindState("chart", "bars-grow-step-1") {
        chartBarsGrow(extra: [ChartBar(6, label: "Mon 2")])
      },
      KindState("chart", "spark") { chartSpark() },
      KindState("chart", "line") { chartLine() },
      KindState("chart", "line-moving") { chartLineMoving(values: latencyBefore) },
      KindState("chart", "line-moving-step-1") { chartLineMoving(values: latencyAfter) },
      KindState("chart", "series") { chartSeries() },
      KindState("chart", "joined") { chartJoined() },
      KindState("chart", "area") { chartArea() },
      KindState("chart", "donut") { chartDonut() },

      KindState("effort", "default") { effort() },
      KindState("effort", "change") { effortChange(.low) },
      KindState("effort", "change-step-1") { effortChange(.max) },
      KindState("effort", "change-step-2") { effortChange(.off) },
      KindState("effort", "named") { effortNamed() },
      KindState("effort", "narrow") { effortNarrow() },
    ]
  }

  /// The Motion states the kinds cannot show yet.
  public static var gaps: [KindGap] {
    [
      KindGap("meter", "preview-wave", lacks: "the `wave` case of `MeterStyle`")
    ]
  }
}

// MARK: - Spinner

extension MotionPage {
  /// The section `spinner looks`: every style, a label of spans, no label, a named one.
  @ViewBuilder
  private static func spinnerLooks() -> some View {
    Spinner("braille", style: .braille)
    Spinner("starburst", style: .starburst)
    Spinner("dots", style: .dots)
    Spinner("orbit", style: .orbit)
    Spinner([span("Syncing "), span("3 repos", .muted)], style: .dots).tone(.info)
    Spinner().tone(.success)
    Spinner("Fetching", style: .braille).accessibilityLabel("Fetching hosts")
  }

  /// The section `spinner narrow`: a name wider than a narrow terminal.
  private static func spinnerNarrow() -> some View {
    Spinner("Fetching the service list from acme-api")
  }

  /// The section `spinner tones`: dots in every tone.
  @ViewBuilder
  private static func spinnerTones() -> some View {
    Spinner("neutral", style: .dots).tone(.neutral)
    Spinner("accent", style: .dots).tone(.accent)
    Spinner("info", style: .dots).tone(.info)
    Spinner("success", style: .dots).tone(.success)
    Spinner("warning", style: .dots).tone(.warning)
    Spinner("error", style: .dots).tone(.error)
    Spinner("pending", style: .dots).tone(.pending)
    Spinner("muted", style: .dots).tone(.muted)
    Spinner("user", style: .dots).tone(.user)
  }
}

// MARK: - Shimmer

extension MotionPage {
  /// The section `shimmer`: both modes, a palette, a label of spans.
  @ViewBuilder
  private static func shimmer() -> some View {
    Shimmer("Thinking...").mode(.classic)
    Shimmer("Building the preview...")
      .mode(.kitt)
      .palette(ShimmerPalette(low: .muted, mid: .info, high: .accent))
    Shimmer([span("Compacting ", .strong), span("history", .muted)])
    Shimmer("Applying patch...").palette(ShimmerPalette(high: "toolDiffAdded"))
  }
}

// MARK: - Skeleton

extension MotionPage {
  /// The section `skeleton variants`: every shape in every look.
  @ViewBuilder
  private static func skeletonVariants() -> some View {
    skeletonShapes(.shimmer)
    skeletonShapes(.pulse)
    skeletonShapes(.wire)
  }

  /// One of each shape in `variant`.
  @ViewBuilder
  private static func skeletonShapes(_ variant: SkeletonVariant) -> some View {
    Skeleton(.text, variant: variant).lines(3)
    Skeleton(.avatar, variant: variant)
    Skeleton(.rows, variant: variant).rows(4)
    Skeleton(.card, variant: variant).tiles(3)
    Skeleton(.block, variant: variant).frame(minHeight: .lines(5))
  }

  /// The section `skeleton options`: a tone, a height and width bound, a line, row and
  /// tile count, an accessible name, and no shape.
  @ViewBuilder
  private static func skeletonOptions() -> some View {
    Skeleton(.block, variant: .shimmer)
      .tone(.accent)
      .frame(minHeight: .lines(5), maxWidth: .fraction(0.3))
    Skeleton(.text).lines(1)
    Skeleton(.text, variant: .pulse).lines(6).tone(.muted)
    Skeleton(.card, variant: .pulse).tiles(8).accessibilityLabel("Loading stats")
    Skeleton(.rows, variant: .wire).rows(6).tone(.info)
    Skeleton()
  }

  /// A paragraph and rows apart, for the look of the band without colour.
  @ViewBuilder
  private static func skeletonParagraphAndRows() -> some View {
    Skeleton(.text)
    Skeleton(.rows).rows(3).padding(
      EdgeInsets(top: 1, leading: 0, bottom: 0, trailing: 0))
  }

  /// The skeleton preview: each shape and look.
  @ViewBuilder
  private static func skeletonPreview() -> some View {
    Skeleton(.avatar)
    Skeleton().lines(3)
    Skeleton(.card).tiles(3)
    Skeleton(.rows, variant: .pulse).rows(3)
    Skeleton(.card, variant: .wire)
    Skeleton(.block).tone(.accent).frame(minHeight: .lines(3))
  }
}

// MARK: - Elapsed

extension MotionPage {
  /// The section `elapsed`: a running timer, a stopped one, a countdown, both formats, and
  /// none; `building` is false once the first timer has stopped.
  @ViewBuilder
  private static func elapsed(building: Bool) -> some View {
    if building {
      Elapsed(age: 12_345)
    } else {
      Elapsed(stopped: 13_800)
    }
    Elapsed(stopped: 18_400)
    Elapsed(age: -30_000).format(.clock)
    Elapsed(age: 3_725_000).format(.clock)
    Elapsed(age: 3_725_000).format(.short)
    Elapsed()
  }

  /// The timers of the preview of icons, badges and timers: one running, one stopped as a
  /// clock.
  @ViewBuilder
  private static func elapsedPreview() -> some View {
    Row(spacing: .sm) {
      Elapsed(age: 12_345)
      Elapsed(stopped: 245_000).format(.clock)
    }
  }
}

// MARK: - Rate

extension MotionPage {
  /// The section `rate`: a rate with a unit and one without a value; `tokens` is the first
  /// rate's value, and `idle` the last one's value.
  @ViewBuilder
  private static func rate(tokens: Double, idle: Double?) -> some View {
    Rate(tokens, unit: "tok/s")
    Rate(1_234, unit: "req/s")
    Rate(idle)
  }

  /// The section `rate` whose new values arrive 80 ms from the start, so that its rates
  /// are read while they glide.
  private static func rateArriving() -> some View {
    TimelineView(.at(.milliseconds(80))) { context in
      let arrived = context.now >= .milliseconds(80)
      VStack(alignment: .leading, spacing: 0) {
        rate(tokens: arrived ? 88.5 : 42.26, idle: arrived ? 7.5 : nil)
      }
    }
  }
}

// MARK: - Progress

extension MotionPage {
  /// The section `progress`: a label of spans, every tone, no value, no label, and an empty
  /// bar.
  @ViewBuilder
  private static func progress() -> some View {
    ProgressView(0.4, label: [span("40% ", .strong), span("12 MB", .muted)])
    ProgressView(0.85, label: "85%").tone(.success)
    ProgressView(nil, label: "Preparing…")
    ProgressView(0.6, label: "neutral").tone(.neutral)
    ProgressView(0.3, label: "30%").tone(.warning)
    ProgressView(0.9, label: "90%").tone(.error)
    ProgressView(0.5).tone(.info)
    ProgressView(0)
  }

  /// The section `progress moving`: one bar at `value` with `label`.
  @ViewBuilder
  private static func progressMoving(value: Double, label: String) -> some View {
    ProgressView(value, label: label)
  }
}

// MARK: - Meter

extension MotionPage {
  /// The section `meter bar`: thresholds and marks, every size, a tone, stacked parts, and
  /// an unknown level.
  @ViewBuilder
  private static func meterBar() -> some View {
    Meter(0.84)
      .thresholds(Thresholds(warn: 0.8, bad: 0.95))
      .marks([
        MeterMark(at: 0.9, tone: .warning, title: "quota"),
        MeterMark(at: 0.5, title: "trims here", icon: .bolt),
      ])
      .label("84%")
      .total("512G")
    Meter(0.5).style(.bar).size(.sm).label("sm")
    Meter(0.5).style(.bar).size(.md).label("md")
    Meter(0.5).style(.bar).size(.lg).label("lg")
    Meter(0.6).thresholds(Thresholds(warn: 0.5)).label("60%").tone(.success)
    Meter(parts: diskParts + [MeterPart(0.5, label: "overflow")])
      .label("50%")
      .help("Disk: used and cached")
    Meter().label("waiting")
  }

  /// The section `meter level`: a quota meter at `value`, labeled `label`.
  @ViewBuilder
  private static func meterLevel(value: Double, label: String) -> some View {
    Meter(value)
      .thresholds(Thresholds(warn: 0.8, bad: 0.95))
      .marks([MeterMark(at: 0.9, tone: .warning, title: "quota")])
      .label(label)
      .total("512G")
  }

  /// The section `meter ring`: a ring in each size, with a value, with parts, and with
  /// thresholds and marks.
  @ViewBuilder
  private static func meterRing() -> some View {
    Meter(0.5).style(.ring).size(.sm)
    Meter(parts: Array(diskParts.prefix(2))).style(.ring).size(.md).label("50%")
    Meter(0.75)
      .style(.ring)
      .size(.lg)
      .thresholds(Thresholds(warn: 0.7, bad: 0.9))
      .marks([MeterMark(at: 0.5, tone: .muted), MeterMark(at: 0.9, tone: .error)])
      .label("75%")
  }

  /// The section `meter blocks`: a block grid in each size, a step count, and parts.
  @ViewBuilder
  private static func meterBlocks() -> some View {
    Meter(0.6).style(.blocks).size(.sm).label("60%")
    Meter(0.6).style(.blocks).size(.md).label("60%")
    Meter(0.6).style(.blocks).size(.lg).label("60%")
    Meter(0.6).style(.blocks).steps(5).total("5 steps")
    Meter(parts: [
      MeterPart(0.3, token: .success),
      MeterPart(0.2, token: .warning, hatch: true),
    ])
    .style(.blocks)
    .size(.md)
    .label("50%")
  }

  /// The meter of the fallback preview: a label and no level.
  @ViewBuilder
  private static func meterPreview() -> some View {
    Meter().label("context")
  }

}

// MARK: - Chart

extension MotionPage {
  /// The section `chart heatmap`: a labeled heatmap with tooltips, and one in each other
  /// size.
  @ViewBuilder
  private static func chartHeatmap() -> some View {
    let runs: [[Double?]] = [
      [0, 0.25, 0.5, 0.75, 1, nil],
      [0.1, 0, 0.3, 0.6, 0.9, 0.2],
      [0.5, 0.5, 0, 0.25, 0.8, 0.4],
      [1, 0.75, 0.5, 0.25, 0, 0],
      [0.2, 0.4, 0.6, 0.8, 0.5, 0.1],
    ]
    let tips: [[String?]] = [
      ["0 runs", "1 run", "2 runs", "3 runs", "4 runs", nil],
      ["1 run", "0 runs", "2 runs", "5 runs", "9 runs", "2 runs"],
      ["3 runs", "3 runs", "0 runs", "2 runs", "8 runs", "4 runs"],
      ["10 runs", "6 runs", "4 runs", "2 runs", "0 runs", "0 runs"],
      ["2 runs", "4 runs", "6 runs", "8 runs", "5 runs", "1 run"],
    ]
    let small: [[Double?]] = [[0.2, 0.6, 1], [0, 0.4, nil], [1, 0.8, 0.3]]
    let large: [[Double?]] = [[0.9, 0.5, 0.1], [0.3, 0.7, 0], [0.6, 0.2, 1]]
    Chart(heatmap: runs)
      .token(.success)
      .rows(["Mon", "", "Wed", "", "Fri"])
      .cols([
        ChartCol(at: 0, label: "Sep"),
        ChartCol(at: 2, label: "Oct"),
        ChartCol(at: 4, label: "Nov"),
      ])
      .tips(tips)
      .summary("412 builds")
    Chart(heatmap: small).size(.sm)
    Chart(heatmap: large).size(.lg).token(.info)
  }

  /// The section `chart bars`: a week of bars, bars with a domain, a mark, a summary and
  /// tones, and unlabeled bars.
  @ViewBuilder
  private static func chartBars() -> some View {
    Chart(bars: weekBars).size(.sm)
    Chart(bars: [
      ChartBar(6, label: "Mon", title: "6 runs"),
      ChartBar(8, label: "Tue", tone: .success),
      ChartBar(0, label: "Wed"),
      ChartBar(12, label: "Thu", tone: .error),
      ChartBar(-2, label: "Fri"),
    ])
    .size(.md)
    .domain(min: 0, max: 10)
    .marks([ChartMark(8, tone: .warning, title: "target")])
    .summary("jobs per day")
    Chart(bars: [ChartBar(2), ChartBar(5), ChartBar(8)]).size(.lg).token(.info)
  }

  /// The section `chart bars grow`: the week of bars, then `extra` bars after it.
  @ViewBuilder
  private static func chartBarsGrow(extra: [ChartBar]) -> some View {
    Chart(bars: weekBars + extra).size(.sm)
  }

  /// The section `chart spark`: a trend with a summary, and a sparkline with a domain, a
  /// mark and labeled bars.
  @ViewBuilder
  private static func chartSpark() -> some View {
    let trend: [Double] = [4, 2, 3, 6, 5, 8, 7, 9, 6, 4, 7, 10, 8, 6, 9]
    Chart(spark: trend.map { ChartBar($0) })
      .token(.success)
      .summary("queue wait, last 15 min")
    Chart(spark: [
      ChartBar(2, label: "a"),
      ChartBar(-1, label: "b"),
      ChartBar(12, label: "c", tone: .error),
    ])
    .size(.lg)
    .domain(min: 0, max: 10)
    .marks([ChartMark(6, tone: .warning, title: "limit")])
  }

  /// The section `chart line`: a line with gaps, a line with labeled points, and a line
  /// with a domain and a mark.
  @ViewBuilder
  private static func chartLine() -> some View {
    Chart(line: latencyBefore)
      .size(.md)
      .unit("ms")
      .last(true)
      .labels(dayLabels)
      .summary("response time, last 7 days")
    Chart(line: [
      ChartValue(58, label: "00h", title: "Midnight"),
      ChartValue(61, label: "06h"),
      ChartValue(66, label: "12h", title: "Noon peak"),
      ChartValue(nil, label: "18h"),
    ])
    .size(.sm)
    .token(.pending)
    .unit("req/s")
    .last(span("now", .strong))
    let goal: [Double?] = [40, 55, nil, 70, 78, 79]
    Chart(line: goal)
      .size(.lg)
      .domain(min: 0, max: 100)
      .unit("%")
      .last(false)
      .labels(["Jan", "Feb", "Mar", "Apr", "May", "Jun"])
      .marks([ChartMark(75, tone: .success, title: "goal")])
  }

  /// The section `chart line moving`: the latency line over `values`.
  @ViewBuilder
  private static func chartLineMoving(values: [Double?]) -> some View {
    Chart(line: values).unit("ms").labels(dayLabels)
  }

  /// The section `chart series`: several lines, and several areas.
  @ViewBuilder
  private static func chartSeries() -> some View {
    Chart(lines: [
      ChartSeries("p50", values: [12, 14, 13, 15, 12, 11, 13]),
      ChartSeries(
        "p95", token: .pending,
        values: [45, 48, nil, 52, 44, 40, ChartValue(61, title: "deploy spike")]),
      ChartSeries("p99", token: .warning, values: [80, 85, 90, 88, 79, 75, 82]),
    ])
    .size(.lg)
    .unit("ms")
    .labels(["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"])
    Chart(areas: [
      ChartSeries("read", token: .info, values: [12, 30, 22, 18]),
      ChartSeries("write", token: .success, values: [4, 9, 14, 6]),
    ])
    .size(.sm)
    .unit("MB/s")
    .labels(["06h", "12h", "18h", "24h"])
  }

  /// The section `chart joined`: a line, then two lines that cross and break, in the
  /// joined line style.
  @ViewBuilder
  private static func chartJoined() -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Chart(
        line: [62, 80, 118, 104, 96, 128, 188, 112, 84, 70, 92, 130, 148, 142] as [Double]
      )
      .unit("ms")
      .labels(dayLabels)
      Chart(lines: [
        ChartSeries(
          "read", values: [40, 66, 98, 120, nil, 110, 96, 84, 70, 58, 64, 82, 96, 104]),
        ChartSeries(
          "write",
          values: [150, 132, 112, 92, 84, 78, 88, 104, 128, 140, 122, 100, 84, 72]),
      ])
      .unit("ms")
      .labels(dayLabels)
    }
    .chartLineStyle(.joined)
  }

  /// The section `chart area`: an area with a domain, a mark, and a summary.
  @ViewBuilder
  private static func chartArea() -> some View {
    let disk: [Double] = [18, 19, 20.5, 21, 22.4, 23.6, 24.8]
    Chart(area: disk)
      .domain(min: 0, max: 30)
      .unit("GB")
      .labels(["Mon", "", "Wed", "", "Fri", "", "Sun"])
      .marks([ChartMark(20, tone: .warning, title: "quota")])
      .summary("disk used")
  }

  /// The section `chart donut`: a donut with a caption, one with a total and an empty
  /// segment, and one of a single segment.
  @ViewBuilder
  private static func chartDonut() -> some View {
    Chart(donut: [
      ChartSegment(552, label: "api"),
      ChartSegment(288, label: "web", token: .info),
      ChartSegment(216, label: "worker", token: .pending, title: "workers: 216 req"),
      ChartSegment(144, label: "cron", token: .warning),
    ])
    .unit("req")
    .caption("requests")
    Chart(donut: [
      ChartSegment(40, label: "apps"),
      ChartSegment(24, label: "cache"),
      ChartSegment(0, label: "empty"),
    ])
    .size(.sm)
    .unit("GB")
    .total(span("64 GB", .strong))
    .caption(span("used", .muted))
    Chart(donut: [ChartSegment(882, label: "tokens", token: .success)])
      .size(.lg)
      .caption("tokens")
  }
}

// MARK: - Effort

extension MotionPage {
  /// The section `effort`: no level, then every level.
  @ViewBuilder
  private static func effort() -> some View {
    Effort()
    Effort(.off)
    Effort(.minimal)
    Effort(.low)
    Effort(.medium)
    Effort(.high).accessibilityLabel("Reasoning effort")
    Effort(.xhigh)
    Effort(.max)
    Effort(.auto)
  }

  /// Every level beside its name, as a menu or a status row shows it.
  @ViewBuilder
  private static func effortNamed() -> some View {
    ForEach(effortLevels, id: \.name) { level in
      Row(spacing: .sm) {
        Effort(level.level)
        Text(level.name)
      }
    }
  }

  /// Every level in three cells, where the count stands for the pips.
  @ViewBuilder
  private static func effortNarrow() -> some View {
    ForEach(effortLevels, id: \.name) { level in
      Effort(level.level).frame(maxWidth: .characters(3))
    }
  }

  /// The section `effort change`: one glyph at `level`.
  @ViewBuilder
  private static func effortChange(_ level: EffortLevel) -> some View {
    Effort(level)
  }
}

// MARK: - Sample data

extension MotionPage {
  /// The disk parts of the sample data: used, cached, and free.
  private static var diskParts: [MeterPart] {
    [
      MeterPart(0.42, token: .info, label: "used"),
      MeterPart(0.08, token: .muted, label: "cache", hatch: true),
      MeterPart(0.1, token: "track", label: "free"),
    ]
  }

  /// Every level from `off` up, then `auto`, each with its name.
  private static var effortLevels: [(name: String, level: EffortLevel)] {
    [
      ("off", .off), ("minimal", .minimal), ("low", .low), ("medium", .medium),
      ("high", .high), ("xhigh", .xhigh), ("max", .max), ("auto", .auto),
    ]
  }

  /// The bars of the week of the sample data.
  private static var weekBars: [ChartBar] {
    [
      ChartBar(3, label: "Mon"),
      ChartBar(7, label: "Tue"),
      ChartBar(5, label: "Wed"),
      ChartBar(9, label: "Thu"),
      ChartBar(4, label: "Fri"),
      ChartBar(1, label: "Sat"),
      ChartBar(2, label: "Sun"),
    ]
  }

  /// The latency line's values before it moves.
  private static var latencyBefore: [Double?] {
    [182, 170, 165, nil, 190, 175, 160, 150, 158, 166, 172, 180, 169, 182]
  }

  /// The latency line's values after it moves.
  private static var latencyAfter: [Double?] {
    [176, 171, 168, 172, 185, 180, 166, 158, 160, 171, 175, 184, 177, 190]
  }

  /// The x labels of the latency line: a day name here and there.
  private static var dayLabels: [String] {
    ["Mon", "", "", "", "Wed", "", "", "", "", "Fri", "", "", "", "Sun"]
  }
}
