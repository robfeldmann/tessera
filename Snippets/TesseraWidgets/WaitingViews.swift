// The views pictured on the ProgressView, Elapsed, Rate, Skeleton and Shimmer pages: what a
// keeper at the small menagerie watches while something is on its way.

import Tessera
import TesseraHarness

// snippet.bars
struct FeedingRound: View {
  var body: some View {
    VStack(spacing: .md) {
      ProgressView("Otters fed", value: 3, total: 12)
      ProgressView("Hay stored", value: 0.1).tone(.warning)
      ProgressView("Gates shut", value: 1).tone(.success)
    }
  }
}
// snippet.end

// snippet.unknown
struct Search: View {
  var body: some View {
    VStack(spacing: 0) {
      ProgressView("Looking for the tortoise")
      ProgressView("Counting frogs").spinnerStyle(.dots)
      ProgressView("Asking the owl").spinnerStyle(.orbit)
    }
  }
}
// snippet.end

// snippet.times
struct NapTimes: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("Koala's nap    ")
        Elapsed(.seconds(8_100))
      }
      HStack {
        Text("Seal's swim    ")
        Elapsed(.seconds(150)).format(.clock)
      }
      HStack {
        Text("Breakfast took ")
        Elapsed(stopped: .milliseconds(7_500))
      }
    }
  }
}
// snippet.end

// snippet.again
struct OwlFlight: View {
  /// How many times the owl has set off tonight.
  let flight: Int

  var body: some View {
    HStack {
      Text("Owl out for")
      Elapsed().id(flight)
    }
  }
}
// snippet.end

// snippet.figures
struct Pace: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Text("Rabbit ")
        Rate(42.3, unit: "nibble/min")
      }
      HStack {
        Text("Goat   ")
        Rate(125, unit: "nibble/min")
      }
      HStack {
        Text("Sloth  ")
        Rate(unit: "nibble/min")
      }
    }
  }
}
// snippet.end

// snippet.page
struct AnimalFileLoading: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Skeleton(.avatar)
      Skeleton(.rows).rows(3)
    }
  }
}
// snippet.end

// snippet.shapes
struct LoadingShapes: View {
  var body: some View {
    VStack(alignment: .leading, spacing: 1) {
      Skeleton().lines(2)
      Skeleton(.card).tiles(2)
      Skeleton(.block).frame(height: 3)
    }
  }
}
// snippet.end

// snippet.wire
struct QuietLoading: View {
  var body: some View {
    AnimalFileLoading()
      .skeletonStyle(.wire)
  }
}
// snippet.end

// snippet.label
struct WakingSloth: View {
  var body: some View {
    Shimmer("Waking the sloth, gently...")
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
  _ name: String, _ columns: Int, _ rows: Int, after steps: [String] = [],
  _ view: @escaping @MainActor () -> Content
) {
  let size = TerminalSize(columns: columns, rows: rows)
  pages.register(name, after: steps, viewports: [.custom(size)]) { Page(view()) }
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

picture("progress-bars", 40, 5) { FeedingRound() }
picture("progress-unknown", 34, 3, after: ["wait 320ms"]) { Search() }
card("progress-card", 32, 5) { FeedingRound() }
picture("elapsed-times", 28, 3) { NapTimes() }
card("elapsed-card") { NapTimes() }
picture("rate-figures", 30, 3) { Pace() }
card("rate-card") { Pace() }
picture("skeleton-page", 34, 6, after: ["wait 800ms"]) { AnimalFileLoading() }
picture("skeleton-shapes", 34, 10, after: ["wait 800ms"]) { LoadingShapes() }
picture("skeleton-wire", 34, 6) { QuietLoading() }
card("skeleton-card", 30, 6) { AnimalFileLoading() }
picture("shimmer-label", 30, 1, after: ["wait 800ms"]) { WakingSloth() }
card("shimmer-card") { WakingSloth() }
await HarnessCLI.main(registry: pages)
