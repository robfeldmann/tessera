import TesseraCore
import TesseraLayout
import TesseraTerminalBuffer
import TesseraTerminalCore

/// A chart in cells: its data drawn, with the reading of the part under the pointer.
struct ChartCells: Equatable, LeafView {
  typealias Body = Never

  let chart: Chart
  /// The part under the pointer, as ``Chart/hoverPart(at:)`` names it.
  var part: Int?

  static func == (lhs: Self, rhs: Self) -> Bool {
    lhs.part == rhs.part && lhs.chart.isDrawn(as: rhs.chart)
  }

  func makeState() -> ChartScratch {
    ChartScratch()
  }

  func sizeThatFits(
    _ proposal: ProposedSize, state: inout ChartScratch, environment: EnvironmentValues
  ) -> TerminalSize {
    ChartPlan(
      chart, width: proposal.width, charset: environment.charset,
      wording: environment.wording
    ).size
  }

  func render(
    in region: inout RenderRegion, state: inout ChartScratch,
    environment: EnvironmentValues
  ) {
    let plan = ChartPlan(
      chart, width: region.bounds.size.columns, charset: environment.charset,
      wording: environment.wording,
      lineStyle: environment.chartLineStyle)
    plan.draw(reading: part, with: ChartInk(environment), scratch: &state, in: &region)
  }
}

/// Where the parts of a chart stand, for the form its data takes.
enum ChartPlan {
  case columns(ChartColumnsPlan)
  case donut(ChartDonutPlan)
  case heatmap(ChartHeatmapPlan)
  case plot(ChartPlotPlan)

  /// The cells the chart takes.
  var size: TerminalSize {
    switch self {
    case .columns(let plan): plan.size
    case .donut(let plan): plan.size
    case .heatmap(let plan): plan.size
    case .plot(let plan): plan.size
    }
  }

  /// The plan of `chart` in `width` columns, or at its own width without one.
  init(
    _ chart: Chart, width: Int?, charset: Charset, wording: Wording,
    lineStyle: ChartLineStyle = .braille
  ) {
    let width = width.map { max($0, 0) }
    switch chart.data {
    case .area(let values):
      self = .plot(
        ChartPlotPlan(
          chart, series: [ChartSeries(values: values)], isArea: true, width: width,
          charset: charset, wording: wording, lineStyle: lineStyle))
    case .areas(let series):
      self = .plot(
        ChartPlotPlan(
          chart, series: series, isArea: true, width: width, charset: charset,
          wording: wording,
          lineStyle: lineStyle))
    case .bars(let bars):
      self = .columns(
        ChartColumnsPlan(
          chart, bars: bars, isSpark: false, width: width, charset: charset,
          wording: wording))
    case .donut(let segments):
      self = .donut(
        ChartDonutPlan(
          chart, segments: segments, width: width, charset: charset, wording: wording))
    case .heatmap(let cells):
      self = .heatmap(
        ChartHeatmapPlan(
          chart, cells: cells, width: width, charset: charset, wording: wording))
    case .line(let values):
      self = .plot(
        ChartPlotPlan(
          chart, series: [ChartSeries(values: values)], isArea: false, width: width,
          charset: charset, wording: wording, lineStyle: lineStyle))
    case .lines(let series):
      self = .plot(
        ChartPlotPlan(
          chart, series: series, isArea: false, width: width, charset: charset,
          wording: wording,
          lineStyle: lineStyle))
    case .spark(let bars):
      self = .columns(
        ChartColumnsPlan(
          chart, bars: bars, isSpark: true, width: width, charset: charset,
          wording: wording))
    }
  }

  /// Draws the chart, with the reading of `part` when the chart has one for it.
  func draw(
    reading part: Int?, with ink: ChartInk, scratch: inout ChartScratch,
    in region: inout RenderRegion
  ) {
    switch self {
    case .columns(let plan): plan.draw(reading: part, with: ink, in: &region)
    case .donut(let plan): plan.draw(reading: part, with: ink, in: &region)
    case .heatmap(let plan): plan.draw(reading: part, with: ink, in: &region)
    case .plot(let plan):
      plan.draw(reading: part, with: ink, scratch: &scratch, in: &region)
    }
  }

  /// The part with a reading at `position`, if any.
  func part(at position: TerminalPosition) -> Int? {
    switch self {
    case .columns(let plan): plan.part(at: position)
    case .donut(let plan): plan.part(at: position)
    case .heatmap(let plan): plan.part(at: position)
    case .plot(let plan): plan.part(at: position)
    }
  }
}

/// A label under a plot or under bars, from the column it starts in.
struct ChartLabel {
  let column: Int
  let text: String

  /// `labels`, in the order they stand, or those ``spacing(of:blanks:cap:)`` keeps.
  static func thinned(_ labels: [Self], blanks: Int, cap: Int) -> [Self] {
    let every = spacing(of: labels, blanks: blanks, cap: cap)
    guard every > 1 else {
      return labels
    }
    return stride(from: (labels.count - 1) % every, to: labels.count, by: every)
      .map { labels[$0] }
  }

  /// The least count such that of `labels` each which is that far from the next, counted
  /// back from the last, has `blanks` cells between any two that have text, and no more
  /// than `cap` are kept.
  static func spacing(of labels: [Self], blanks: Int, cap: Int) -> Int {
    var every = 1
    while every < labels.count {
      var end = -blanks
      var fits = (labels.count + every - 1) / every <= cap
      let kept = stride(from: (labels.count - 1) % every, to: labels.count, by: every)
      for index in kept where fits && !labels[index].text.isEmpty {
        fits = labels[index].column >= end + blanks
        end = labels[index].column + cellWidth(of: labels[index].text)
      }
      if fits {
        break
      }
      every += 1
    }
    return every
  }
}

/// What a chart draws with: the charset and the roles of its environment.
struct ChartInk {
  private static let asciiPartGlyphs = ["#", ":", "+", "-"]
  private static let monochromePartGlyphs = ["█", "░", "▓", "▒"]

  let charset: Charset
  let wording: Wording
  let roles: StyleRoles
  private let base: Style

  var isASCII: Bool {
    charset == .ascii
  }

  /// Whether the terminal shows no colour, so that only glyphs tell parts apart.
  var isMonochrome: Bool {
    roles.inputs.tier == .monochrome
  }

  /// The glyph of a grid line, the zero line among them.
  var gridGlyph: String {
    isASCII ? "." : "┈"
  }

  /// The glyph of a mark line.
  var markGlyph: String {
    isASCII ? "=" : "╌"
  }

  /// What stands between the parts of a reading.
  var separator: String {
    isASCII ? " - " : " · "
  }

  init(_ environment: EnvironmentValues) {
    self.charset = environment.charset
    self.wording = environment.wording
    self.roles = environment.styleRoles
    self.base = environment.defaultStyle
  }

  /// The columns `spans` take as drawn.
  static func width(of spans: Spans, in charset: Charset, wording: Wording) -> Int {
    spans.runs.drawnAsText(in: charset, wording: wording).reduce(0) {
      $0 + cellWidth(of: $1.content)
    }
  }

  /// The glyph of the part at `index` of a whole drawn in fills: its own where colour
  /// cannot tell the parts apart, else `otherwise`.
  func partGlyph(at index: Int, otherwise: String) -> String {
    if isASCII {
      return Self.asciiPartGlyphs[index % Self.asciiPartGlyphs.count]
    }
    return isMonochrome
      ? Self.monochromePartGlyphs[index % Self.monochromePartGlyphs.count] : otherwise
  }

  /// Whether only the texture of its glyph tells the fill of the part at `index` from the
  /// others, which reversing a cell would lose: the parts after the first of each round,
  /// without colour.
  func isTextured(partAt index: Int) -> Bool {
    isMonochrome && !index.isMultiple(of: Self.monochromePartGlyphs.count)
  }

  /// The role `role` draws in: without colour the accent is bold, which a chart keeps for
  /// its total and its readings, so its hue draws plain.
  private func drawn(_ role: StyleRole) -> StyleRole {
    isMonochrome && role == .accent ? .primary : role
  }

  /// The look of `role`.
  func style(_ role: StyleRole) -> Style {
    base.merging(roles[drawn(role)])
  }

  /// The look of the soft fill of `role`, dim without colour.
  func soft(_ role: StyleRole) -> Style {
    base.merging(roles.soft(drawn(role)))
  }

  /// The look of a rule's glyph, in `ink`, across a cell that a fill of `role`, soft or
  /// solid, covers: the fill stays whole behind it.
  func across(_ role: StyleRole, isSoft: Bool, ink: StyleRole) -> Style {
    base.merging(roles.across(drawn(role), isSoft: isSoft, ink: drawn(ink)))
  }

  func write(
    _ text: String, column: Int, row: Int, style: Style, in region: inout RenderRegion
  ) {
    region.write(text, at: TerminalPosition(column: column, row: row), style: style)
  }

  func write(
    _ text: String, column: Int, row: Int, _ role: StyleRole, bold: Bool = false,
    in region: inout RenderRegion
  ) {
    var style = style(role)
    if bold {
      style.attributes.insert(.bold)
    }
    write(text, column: column, row: row, style: style, in: &region)
  }

  /// Writes `spans` from `column` of `row`, each run that names no look of its own in
  /// `role`.
  func write(
    _ spans: Spans, column: Int, row: Int, _ role: StyleRole, bold: Bool = false,
    in region: inout RenderRegion
  ) {
    var column = column
    for run in spans.runs.drawnAsText(in: charset, wording: wording) {
      var style =
        run.look == nil
        ? roles[drawn(role)].merging(run.style) : run.resolvedStyle(in: roles)
      if bold {
        style.attributes.insert(.bold)
      }
      region.write(
        run.content, at: TerminalPosition(column: column, row: row),
        style: base.merging(style))
      column += cellWidth(of: run.content)
    }
  }

  /// Writes the reading of a part on `row`, centred on the column `center` and held within
  /// `width` columns.
  func writeReading(
    _ text: String, center: Int, row: Int, width: Int, in region: inout RenderRegion
  ) {
    let length = cellWidth(of: text)
    let column = max(min(center - length / 2, width - length), 0)
    write(text, column: column, row: row, .primary, bold: true, in: &region)
  }
}

extension ChartMark {
  /// The role the mark's line draws in.
  var role: StyleRole {
    tone?.role ?? .secondary
  }
}

extension Chart {
  /// The hues the series and the parts after the first take in turn, those that mean
  /// trouble last.
  private static let hueOrder: [StyleRole] = [
    .pending, .info, .success, .warning, .error, .accent,
  ]

  /// The hue of the chart, and of its first series or part.
  var hue: StyleRole {
    token?.role ?? .accent
  }

  /// The most columns a donut takes at its size, and the width of a chart that fills, when
  /// it is offered none.
  var widthCap: Int {
    switch controlSize ?? .md {
    case .lg: 56
    case .md: 40
    case .sm, .xs: 24
    }
  }

  /// A chart that draws its cells takes the pointer's motion, for its readings.
  package var pointerInterest: PointerInterest {
    Self.cells == .drawn ? .hover : []
  }

  /// The hue of the series or part at `index`, which names `token` or none.
  func hue(at index: Int, token: SpanToken?) -> StyleRole {
    if let role = token?.role {
      return role
    }
    return index == 0 ? hue : Self.hueOrder[(index - 1) % Self.hueOrder.count]
  }

  /// The part with a reading under the pointer: a column of bars, of a sparkline or of a
  /// plot, a cell of a heatmap, or a segment of a donut.
  package func hoverPart(at pointer: PointerEvent) -> Int? {
    ChartPlan(
      self, width: pointer.size.columns, charset: pointer.charset, wording: wording
    )
    .part(at: pointer.position)
  }

  /// Whether `other` draws the same cells.
  func isDrawn(as other: Self) -> Bool {
    data == other.data && controlSize == other.controlSize && token == other.token
      && summary == other.summary && labels == other.labels && unit == other.unit
      && lastValue == other.lastValue && min == other.min && max == other.max
      && marks == other.marks && total == other.total && caption == other.caption
      && tips == other.tips && rows == other.rows && columns == other.columns
  }
}
