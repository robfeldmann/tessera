import Tessera
import TesseraHarness

/// `weather`: the station on a small island. One chart of its readings takes eight forms,
/// four gauges say how things stand now, and a gust or a storm can be called up to see the
/// thresholds work.
///
/// The tabs or `1` to `8` choose the chart's form and `c` takes the next one. `w` changes the
/// sky and `s` the gauges' style, or a press on either. The head shows the other settings: `t` takes the next line
/// style, `z` the size, `y` the scale and `m` shows or hides the marks. `=` puts every
/// setting back, and `q` quits.
final class WeatherDemo: Demo {
  private enum Form: String, CaseIterable {
    case area = "Area"
    case areas = "Areas"
    case line = "Line"
    case lines = "Lines"
    case bars = "Bars"
    case spark = "Spark"
    case donut = "Donut"
    case heatmap = "Heat"

    var hasLines: Bool { self == .line || self == .lines }
    var hasScale: Bool { self != .donut && self != .heatmap }
  }
  private enum Gauged: String, CaseIterable {
    case bar = "Bar"
    case ring = "Ring"
    case blocks = "Blocks"
  }
  private enum Stroke: String, CaseIterable { case braille, joined }
  private enum Sized: String, CaseIterable { case lg, md, sm }
  private enum Scaled: String, CaseIterable { case fixed, fit }
  private enum Marked: String, CaseIterable { case on, off }

  /// One reading of the day, for its sparkline.
  private struct Reading {
    let name: String
    let short: String
    let values: [Double]
    let domain: ClosedRange<Double>
    let token: SpanToken
    let unit: String
  }

  /// What a person can set, all of which `=` puts back.
  private struct Setup {
    var form = Form.area
    var sky = Sky.fair
    var gauges = Gauged.bar
    var stroke = Stroke.braille
    var size = Sized.lg
    var scale = Scaled.fixed
    var marks = Marked.on
    var focus: String? = "Sky"
  }

  static let name = "weather"
  static let summary = "Gauges and charts of an island day"
  static let views = ["Gauge", "Chart"]
  static let sources = ["DemoSupport/StationDay.swift", "DemoSupport/WeatherDemo.swift"]
  static let minimum = TerminalSize(columns: 40, rows: 12)
  static let viewports: [Viewport] = [.desktop, .mobileScreen]
  static let fixtures: [DemoFixture<WeatherDemo>] = []

  private var setup = Setup()
  private var size = TerminalSize(columns: 80, rows: 24)
  private var quitRequested = false

  var isFinished: Bool { quitRequested }

  private var day: StationDay { StationDay(sky: setup.sky) }
  private var isWide: Bool { size.columns >= 72 }
  /// Whether only the two gauges that matter most have room.
  private var isShort: Bool { size.rows < 18 }
  private var isRoomy: Bool { size.rows >= 34 }
  /// Whether a tall screen has room for every reading under the chart.
  private var hasStrip: Bool { isRoomy && isWide && setup.form != .spark }
  private var gaugeColumns: Int { isShort && !isWide ? 1 : 2 }
  /// Whether blank rows set the head and the choosers apart.
  private var isAiry: Bool { size.rows >= 22 }
  /// The blank rows between the rows of gauges.
  private var gaugeGap: Int { isWide && size.rows >= 24 ? 1 : 0 }
  private var chartColumns: Int { size.columns - 2 }

  // MARK: Body

  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      ViewThatFits(in: .horizontal) {
        settings(.choices, spacing: 3)
        settings(.current, spacing: 3)
        settings(.short, spacing: 2)
      }
      if isAiry { Text("") }
      TabBar(selection: bind(\.form)) {
        for form in Form.allCases {
          Text(form.rawValue).tag(form)
        }
      }
      .keys(.digits)
      Spacer()
      chart.padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
      Spacer(minLength: isAiry ? 1 : 0)
      if hasStrip {
        strip.padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
        Spacer()
      }
      gauges.padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
      if isAiry { Text("") }
      choosers.padding(EdgeInsets(top: 0, leading: 1, bottom: 0, trailing: 1))
      KeyLegend()
    }
    .chartLineStyle(setup.stroke == .braille ? .braille : .joined)
    .keyBinding("c", label: "chart", priority: 540) {
      self.setup.form = self.setup.form.next
    }
    .keyBinding("=", label: "reset", priority: 510) { self.setup = Setup() }
    .keyBinding("q", label: "quit", priority: 560) { self.quitRequested = true }
  }

  /// The sky and the gauges' style, each after its key. A press chooses; where rows are
  /// short each is a menu.
  private var choosers: some View {
    let isSmall = isShort && !isWide
    let sky = HStack(spacing: 1) {
      key("w")
      Picker("Sky", selection: bind(\.sky)) {
        for sky in Sky.allCases {
          Text(sky.rawValue).tag(sky)
        }
      }
      .pickerStyle(isSmall ? .quietMenu : .segmented)
      .focused(bind(\.focus), equals: "Sky")
      .tabStopName("sky")
      .frame(width: isSmall ? 14 : isWide ? 30 : 33, alignment: .leading)
    }
    let style = HStack(spacing: 1) {
      key("s")
      Picker("Gauges", selection: bind(\.gauges)) {
        for gauged in Gauged.allCases {
          Text(gauged.rawValue).tag(gauged)
        }
      }
      .pickerStyle(isSmall ? .quietMenu : .segmented)
      .focused(bind(\.focus), equals: "Gauges")
      .tabStopName("gauges")
      .frame(width: isSmall ? 18 : 33, alignment: .leading)
    }
    return VStack(alignment: .leading, spacing: 0) {
      if isSmall || size.columns >= 72 {
        HStack(spacing: isSmall ? 2 : 6) {
          sky
          style
        }
      } else {
        sky
        style
      }
    }
  }

  // MARK: Gauges

  @ViewBuilder private var gauges: some View {
    if gaugeColumns == 1 {
      VStack(alignment: .leading, spacing: gaugeGap) {
        wind
        barrel
        if !isShort {
          battery
          sea
        }
      }
    } else {
      let width = (chartColumns - 2) / 2
      VStack(alignment: .leading, spacing: gaugeGap) {
        HStack(alignment: .top, spacing: 2) {
          wind.frame(width: width, alignment: .leading)
          barrel.frame(width: width, alignment: .leading)
        }
        if !isShort {
          HStack(alignment: .top, spacing: 2) {
            battery.frame(width: width, alignment: .leading)
            sea.frame(width: width, alignment: .leading)
          }
        }
      }
    }
  }

  private var wind: some View {
    let knots = day.windNow
    let gauge = Gauge("Wind", value: knots, in: 0...50)
      .thresholds(Thresholds(warn: 22, bad: 34))
      .currentValueLabel("\(Int(knots)) kn")
      .marks(marks([GaugeMark(at: 34, tone: .error)]))
    return styled(gauge)
  }

  private var barrel: some View {
    let litres = day.barrel
    var gauge = Gauge("Barrel", value: litres, in: 0...200)
      .thresholds(Thresholds(warn: 140, bad: 185))
      .currentValueLabel("\(Int(litres)) L")
      .marks(marks([GaugeMark(at: 140, tone: .warning)]))
    if isWide { gauge = gauge.total("of 200") }
    return styled(gauge)
  }

  /// The battery in two parts, the sun's and the mill's, in the warning color when it is
  /// nearly flat.
  private var battery: some View {
    let charge = day.charge
    let total = Int(charge.sun + charge.mill)
    let gauge = Gauge(
      "Battery",
      parts: [
        GaugePart(charge.sun, token: .warning),
        GaugePart(charge.mill, token: .info, hatch: true),
      ],
      in: 0...100
    )
    .currentValueLabel("\(total)%")
    .marks(marks([GaugeMark(at: 25, tone: .warning)]))
    return styled(gauge).tone(total < 25 ? .warning : nil)
  }

  private var sea: some View {
    let degrees = day.sea
    let gauge = Gauge("Sea", value: degrees, in: 0...20)
      .currentValueLabel(degrees.map { "\($0) °C" } ?? "no signal")
    return styled(gauge)
  }

  // MARK: Chart

  /// The rows left for the chart between the head and the gauges.
  private var chartRows: Int {
    let gauges = isShort ? 1 : 2
    let count = gaugeColumns == 1 ? gauges * 2 : gauges
    let isBlocks = setup.gauges == .blocks && setup.size != .sm && !isShort
    // Where a column is narrow, the words stand under the shape.
    let each = isBlocks ? 2 : !isWide && !isShort && setup.gauges != .ring ? 2 : 1
    let gaugeRows = count * each + (count - 1) * gaugeGap
    let chooserRows = isWide || isShort ? 1 : 2
    let blanks = isAiry ? 3 : 0
    let stripRows = hasStrip ? 4 : 0
    // The settings, the two rows of the tabs, and the keys.
    return size.rows - 4 - gaugeRows - stripRows - blanks - chooserRows
  }

  private var lineSize: ControlSize {
    fitted(
      plot: [.lg: 11, .md: 7, .sm: 3],
      beside: setup.form == .lines || setup.form == .areas ? 3 : 2)
  }

  @ViewBuilder private var chart: some View {
    switch setup.form {
    case .line: temperature
    case .lines: windLines
    case .area: tide
    case .areas: power
    case .bars: rain
    case .spark: sparks
    case .donut: skies
    case .heatmap: heat
    }
  }

  private var temperature: some View {
    plot(
      Chart(line: day.temperature.map { ChartValue($0) })
        .unit("°C")
        .token(.warning)
        .summary(
          told(
            "Temperature: a mild, still afternoon", "Temperature: cooling as it blows up",
            "Temperature: down fast behind the front")),
      domain: 4...16, marks: [ChartMark(10, label: "mild")])
  }

  private var windLines: some View {
    plot(
      Chart(lines: [
        ChartSeries("wind", token: .info, values: day.wind),
        ChartSeries("gusts", token: .pending, values: day.gusts),
      ])
      .unit("kn")
      .summary(
        told(
          "Wind: light from the southwest", "Wind: gusting hard since noon",
          "Wind: a gale, and the mill is furled")),
      domain: 0...60, marks: [ChartMark(34, tone: .error, label: "gale")])
  }

  private var tide: some View {
    plot(
      Chart(area: day.tide)
        .unit("m")
        .token(.info)
        .summary(
          told(
            "Tide: high water, well below the quay", "Tide: a lively high water",
            "Tide: the sea is over the quay!")),
      domain: 0...6, marks: [ChartMark(4.6, tone: .error, label: "quay")])
  }

  private var power: some View {
    plot(
      Chart(areas: [
        ChartSeries("sun", token: .warning, values: day.sunPower),
        ChartSeries("mill", token: .info, values: day.windPower),
      ])
      .unit("W")
      .summary(
        told(
          "Power: the sun does most of the work", "Power: the mill takes over",
          "Power: no sun and no mill, on battery")),
      domain: 0...240, marks: [ChartMark(60, label: "lamp")])
  }

  private var rain: some View {
    var chart = Chart(bars: day.rain)
      .token(.info)
      .controlSize(fitted(plot: [.lg: 8, .md: 4, .sm: 2], beside: 3))
      .summary(
        told(
          "Rain in mm: a dry day after a wet week", "Rain in mm: showers on the way in",
          "Rain in mm: more today than all week"))
    if setup.scale == .fixed { chart = chart.domain(0...40) }
    if setup.marks == .on {
      chart = chart.marks([ChartMark(10, tone: .warning, label: "wet day")])
    }
    return chart.frame(width: chartColumns, alignment: .center)
  }

  /// Every sixth hour, and the last, which is now.
  private var labels: [String] {
    StationDay.hours.enumerated().map { index, hour in
      index == 23 ? "now" : index.isMultiple(of: 6) ? hour : ""
    }
  }

  private var readings: [Reading] {
    let day = day
    return [
      Reading(
        name: "Temperature", short: "Temp", values: day.temperature, domain: 4...16,
        token: .warning, unit: "°C"),
      Reading(
        name: "Wind", short: "Wind", values: day.wind, domain: 0...50, token: .info,
        unit: "kn"),
      Reading(
        name: "Pressure", short: "Baro", values: day.pressure, domain: 980...1_025,
        token: .pending, unit: "hPa"),
      Reading(
        name: "Humidity", short: "Damp", values: day.humidity, domain: 40...100,
        token: .success, unit: "%"),
      Reading(
        name: "Tide", short: "Tide", values: day.tide, domain: 0...6, token: .info,
        unit: "m"),
      Reading(
        name: "Sunlight", short: "Sun", values: day.sunPower, domain: 0...240,
        token: .warning, unit: "W"),
    ]
  }

  /// A sparkline for each reading, as many as the rows hold.
  private var sparks: some View {
    let shown = Array(readings.prefix(max(chartRows, 1)))
    let spread = setup.size == .lg && chartRows >= 2 * shown.count ? 1 : 0
    // Two columns a reading where the screen is wide, and four-letter names where it is
    // narrow.
    let repeats = size.columns >= 66 ? 2 : 1
    return VStack(alignment: .leading, spacing: spread) {
      ForEach(shown, id: \.name) { [self] reading in
        spark(reading, repeats: repeats, isNarrow: size.columns < 50)
      }
    }
  }

  /// Every reading under the chart, in two columns.
  private var strip: some View {
    let all = readings
    let width = (chartColumns - 2) / 2
    return VStack(alignment: .leading, spacing: 0) {
      ForEach(Array(0..<all.count / 2), id: \.self) { [self] index in
        HStack(spacing: 2) {
          column(all[index], width: width)
          column(all[index + all.count / 2], width: width)
        }
      }
    }
  }

  private var skies: some View {
    let chart = Chart(donut: day.skyHours)
      .unit("h")
      .total("24 h")
      .caption("of sky")
      .controlSize(fitted(plot: [.lg: 3, .md: 2, .sm: 1], beside: 6))
    return chart.frame(width: min(chartColumns, 56)).frame(width: chartColumns)
  }

  private var heat: some View {
    // The newest days, as many as the rows hold.
    let week = day.week.suffix(max(chartRows - 2, 1))
    let chart = Chart(heatmap: week.map { day in day.knots.map { min($0 / 40, 1) } })
      .rows(week.map(\.day))
      .columns([0, 6, 12, 18].map { ChartColumn(at: $0, label: StationDay.hours[$0]) })
      .cellHelp(
        week.map { day in
          day.knots.enumerated().map { hour, knots in
            "\(day.day) \(StationDay.hours[hour]): \(Int(knots)) kn of wind"
          }
        }
      )
      .token(.info)
      .controlSize(setup.size == .lg ? .lg : setup.size == .md ? .md : .sm)
      .summary("Wind, hour by hour for a week")
    return chart.frame(width: chartColumns, alignment: .leading)
  }

  init() {}

  private func key(_ letter: String) -> Text {
    Text([TextSpan(letter, style: Style(attributes: .bold))])
  }

  /// `gauge` in the chosen style, at the chosen size as far as the rows go: a grid of
  /// blocks grows by the row, a bar only to two.
  private func styled(_ gauge: Gauge) -> some View {
    let fitted: Gauge =
      switch (setup.gauges, setup.size) {
      case (.blocks, _) where isShort || setup.size == .sm: gauge.steps(10)
      case (.blocks, .lg) where isRoomy: gauge.controlSize(.md)
      case (.blocks, _): gauge.controlSize(.sm)
      case (.bar, .lg) where isRoomy: gauge.controlSize(.lg)
      case (.bar, .sm): gauge.controlSize(.sm)
      default: gauge
      }
    let style: GaugeStyle =
      switch setup.gauges {
      case .bar: .bar
      case .ring: .ring
      case .blocks: .blocks
      }
    return fitted.gaugeStyle(style)
  }

  private func marks(_ marks: [GaugeMark]) -> [GaugeMark] {
    setup.marks == .on ? marks : []
  }

  /// The chosen size, or the largest below it whose plot leaves `beside` rows for words.
  private func fitted(plot: [Sized: Int], beside: Int) -> ControlSize {
    let sizes: [Sized] = [.lg, .md, .sm]
    let wanted = sizes.drop { $0 != setup.size }
    let fitting = wanted.first { plot[$0, default: 0] + beside <= chartRows }
    switch fitting ?? .sm {
    case .lg: return .lg
    case .md: return .md
    case .sm: return .sm
    }
  }

  private func plot(
    _ chart: Chart, domain: ClosedRange<Double>, marks: [ChartMark]
  ) -> some View {
    var chart = chart.labels(labels).controlSize(lineSize)
    if setup.scale == .fixed { chart = chart.domain(domain) }
    if setup.marks == .on { chart = chart.marks(marks) }
    return chart.frame(width: chartColumns, alignment: .leading)
  }

  private func told(_ fair: String, _ gusty: String, _ storm: String) -> String {
    switch setup.sky {
    case .fair: fair
    case .gusty: gusty
    case .storm: storm
    }
  }

  private func spark(_ reading: Reading, repeats: Int, isNarrow: Bool) -> some View {
    let drawn = reading.values.flatMap { Array(repeating: $0, count: repeats) }
    var spark = Chart(spark: drawn).token(reading.token)
    if setup.scale == .fixed { spark = spark.domain(reading.domain) }
    return HStack(spacing: 1) {
      Text([TextSpan(isNarrow ? reading.short : reading.name, tokens: [.muted])])
        .frame(width: isNarrow ? 4 : 11, alignment: .leading)
      spark.frame(width: drawn.count, alignment: .leading)
      Text("\(number(reading.values[23])) \(reading.unit)")
    }
  }

  private func column(_ reading: Reading, width: Int) -> some View {
    spark(reading, repeats: 1, isNarrow: false).frame(width: width, alignment: .leading)
  }

  private func number(_ value: Double) -> String {
    value == value.rounded() || value >= 100 ? "\(Int(value))" : "\(value)"
  }

  private func settings(_ form: DemoSettingForm, spacing: Int) -> some View {
    HStack(spacing: spacing) {
      if setup.form.hasLines {
        DemoSetting("Line", key: "t", choice: setup.stroke, form: form)
      }
      DemoSetting("Size", key: "z", choice: setup.size, form: form)
      if setup.form.hasScale {
        DemoSetting("Scale", key: "y", choice: setup.scale, form: form)
      }
      DemoSetting("Marks", key: "m", choice: setup.marks, form: form)
    }
  }

  private func bind<Value>(_ path: WritableKeyPath<Setup, Value>) -> Binding<Value> {
    Binding(get: { self.setup[keyPath: path] }, set: { self.setup[keyPath: path] = $0 })
  }

  /// The head shows the keys of the settings, so they are read here: a key binding would
  /// list them in the legend again.
  func apply(_ event: InputEvent) {
    switch event {
    case .resize(let size): self.size = size
    case .key(let key) where key.kind != .release && key.modifiers.isEmpty:
      switch key.code {
      case .character("w"): setup.sky = setup.sky.next
      case .character("s"): setup.gauges = setup.gauges.next
      case .character("t") where setup.form.hasLines: setup.stroke = setup.stroke.next
      case .character("z"): setup.size = setup.size.next
      case .character("y") where setup.form.hasScale: setup.scale = setup.scale.next
      case .character("m"): setup.marks = setup.marks.next
      default: break
      }
    default: break
    }
  }
}
