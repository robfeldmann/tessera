// The views pictured on the Chart page: the numbers a keeper at the small menagerie looks
// back on, from visitors at the gate to naps in the wombat den.

import Tessera
import TesseraHarness

// snippet.bars
struct FeedingTimes: View {
  var body: some View {
    Chart(bars: [
      ChartBar(5, label: "Mon"),
      ChartBar(8, label: "Tue"),
      ChartBar(6, label: "Wed"),
      ChartBar(9, label: "Thu"),
      ChartBar(12, label: "Fri").help("Fish day: 12 feeds"),
    ])
    .marks([ChartMark(10, tone: .warning, label: "plan")])
    .summary("Otter feeds this week")
  }
}
// snippet.end

// snippet.spark
struct GateVisitors: View {
  var body: some View {
    Chart(spark: [3.0, 5, 4, 8, 9, 12, 11, 7, 6, 10, 14, 13])
      .summary("visitors, by hour")
  }
}
// snippet.end

// snippet.line
struct PoolTemperature: View {
  var body: some View {
    Chart(line: [14.0, 14.5, 15, 17, 18.5, 18, 16.5, 15.5])
      .unit("°")
      .labels(["6h", "", "10h", "", "14h", "", "18h", ""])
      .summary("Pool water today")
  }
}
// snippet.end

// snippet.lines
struct WeighingDay: View {
  var body: some View {
    Chart(lines: [
      ChartSeries("Juniper", values: [6.1, 6.4, 6.9, 7.2, 7.8]),
      ChartSeries("Bramble", values: [5.2, 5.9, 6.1, 6.8, 7.0]),
    ])
    .domain(5...8)
    .labels(["May", "Jun", "Jul", "Aug", "Sep"])
  }
}
// snippet.end

// snippet.area
struct WombatNaps: View {
  var body: some View {
    Chart(area: [3.0, 5, nil, 8, 9, 7, 11, 12])
      .unit("h")
      .lastValue("12 h today")
      .summary("Naps, last 8 days")
  }
}
// snippet.end

// snippet.areas
struct SeedStores: View {
  var body: some View {
    Chart(areas: [
      ChartSeries("finches", values: [40.0, 36, 31, 27, 22, 18]),
      ChartSeries("parrots", values: [70.0, 66, 58, 55, 49, 41]),
    ])
    .unit("kg")
  }
}
// snippet.end

// snippet.donut
struct KeeperHours: View {
  var body: some View {
    Chart(donut: [
      ChartSegment(18, label: "feeding"),
      ChartSegment(12, label: "cleaning", token: .info),
      ChartSegment(6, label: "belly rubs", token: .success),
    ])
    .unit("h")
    .caption("this week")
  }
}
// snippet.end

// snippet.heatmap
struct OwlWatch: View {
  var body: some View {
    Chart(heatmap: [
      [0.1, 0.0, 0.3, 0.5, 0.9, 1.0, 0.6],
      [0.2, 0.4, nil, 0.7, 0.8, 0.9, 0.3],
      [0.0, 0.1, 0.1, 0.2, 0.6, 0.4, 0.2],
    ])
    .rows(["dusk", "night", "dawn"])
    .columns([ChartColumn(at: 0, label: "Mon"), ChartColumn(at: 4, label: "Fri")])
    .cellHelp([["a quiet dusk"], ["two hoots"]])
    .summary("Owl hoots this week")
    .controlSize(.lg)
  }
}
// snippet.end

// snippet.style
struct GeeseCount: View {
  var body: some View {
    Chart(line: [8.0, 8, 12, 12, 9, 9, 14])
      .token(.info)
      .summary("Geese on the pond")
      .chartLineStyle(.joined)
  }
}
// snippet.end

struct Visitors: View {
  var body: some View {
    Chart(line: [42.0, 55, 49, 68, 90, 84, 120])
      .controlSize(.sm)
      .summary("Visitors this week")
  }
}

final class Page<Content: View>: Application {
  let body: Content

  init(_ body: Content) {
    self.body = body
  }

  func apply(_ event: InputEvent) {}
}

var pages = ApplicationRegistry()

@MainActor
func picture<Content: View>(
  _ name: String, _ columns: Int, _ rows: Int, _ view: @escaping @MainActor () -> Content
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, viewports: [.custom(size)]) { Page(view()) }
}

// The picture of a view in the gallery, centered in 40 by 11 cells, the shape of a card. Only
// a view that fills the room it gets needs a size.
@MainActor
func card<Content: View>(
  _ name: String, _ columns: Int? = nil, _ rows: Int? = nil,
  _ view: @escaping @MainActor () -> Content
) {
  picture(name, 40, 11) {
    view().frame(width: columns, height: rows).frame(
      width: 40, height: 11, alignment: .center)
  }
}

picture("chart-bars", 40, 7) { FeedingTimes() }
picture("chart-spark", 40, 2) { GateVisitors() }
picture("chart-line", 40, 9) { PoolTemperature() }
picture("chart-lines", 40, 10) { WeighingDay() }
picture("chart-area", 40, 8) { WombatNaps() }
picture("chart-areas", 40, 9) { SeedStores() }
picture("chart-donut", 40, 6) { KeeperHours() }
picture("chart-heatmap", 40, 5) { OwlWatch() }
picture("chart-style", 40, 8) { GeeseCount() }
card("chart-card", 36) { Visitors() }

await HarnessCLI.main(registry: pages)
