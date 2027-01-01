// The views pictured on the Gauge page: the levels a keeper at the small menagerie
// watches, from the otters' water to the hay in the barn.

import Tessera
import TesseraHarness

// snippet.level
struct OtterPool: View {
  var body: some View {
    Gauge("Pool water", value: 5.2, in: 0...8)
  }
}
// snippet.end

// snippet.thresholds
struct LaundryBaskets: View {
  var body: some View {
    let limits = Thresholds(warn: 70, bad: 90)
    VStack(alignment: .leading, spacing: .md) {
      Gauge("towels", value: 40, in: 0...100).thresholds(limits)
      Gauge("bedding", value: 75, in: 0...100).thresholds(limits)
      Gauge("bibs", value: 96, in: 0...100).thresholds(limits)
    }
  }
}
// snippet.end

// snippet.parts
struct HayBarn: View {
  var body: some View {
    Gauge(
      "Hay",
      parts: [
        GaugePart(18, token: .info),
        GaugePart(9, token: .warning, hatch: true),
      ],
      in: 0...40
    )
    .total("of 40 bales")
  }
}
// snippet.end

// snippet.marks
struct WombatScale: View {
  var body: some View {
    Gauge(value: 26, in: 0...40)
      .marks([GaugeMark(at: 32, tone: .warning)])
      .currentValueLabel("26 kg")
  }
}
// snippet.end

// snippet.sizes
struct SeedBins: View {
  var body: some View {
    VStack(alignment: .leading, spacing: .md) {
      Gauge("finches", value: 0.3).controlSize(.sm)
      Gauge("parrots", value: 0.6)
      Gauge("geese", value: 0.8).controlSize(.lg)
    }
  }
}
// snippet.end

// snippet.blocks
struct EggCount: View {
  var body: some View {
    VStack(alignment: .leading, spacing: .md) {
      Gauge(value: 0.62).currentValueLabel("62%").controlSize(.sm)
      Gauge(value: 4, in: 0...6).steps(6).total("4 of 6 eggs")
    }
    .gaugeStyle(.blocks)
  }
}
// snippet.end

// snippet.ring
struct NapGauge: View {
  var body: some View {
    HStack(spacing: .md) {
      Gauge("sloth", value: 0.9)
      Gauge("otter", value: 0.25)
      Gauge("owl", value: 0.5)
    }
    .gaugeStyle(.ring)
  }
}
// snippet.end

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
    view()
      .frame(width: columns, height: rows)
      .frame(width: 40, height: 11, alignment: .center)
  }
}

picture("gauge-level", 40, 1) { OtterPool() }
picture("gauge-thresholds", 40, 5) { LaundryBaskets() }
picture("gauge-parts", 40, 1) { HayBarn() }
picture("gauge-marks", 40, 1) { WombatScale() }
picture("gauge-sizes", 40, 6) { SeedBins() }
picture("gauge-blocks", 34, 4) { EggCount() }
picture("gauge-ring", 34, 1) { NapGauge() }
card("gauge-card", 36, 5) { LaundryBaskets() }

await HarnessCLI.main(registry: pages)
