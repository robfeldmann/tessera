import Tessera
@_spi(Kinds) import TesseraWidgets

/// The status page of the service `checkout-api` in production: everything above the dock.
///
/// It follows the guide's page shape: the head row and the stats strip directly on the
/// page, then the view, the recent deploys with the deploy in flight as the one card beside
/// them, then the service's resources and its incidents, each a section on the page. At 40
/// columns the card goes under the deploys and the stats strip wraps its tiles.
struct StatusPageContent: View {
  var body: some View {
    Col(alignment: .stretch, spacing: .sm) {
      head
      Stats([
        StatsItem("Requests", value: "1.2k/s", sub: "+4% on last hour"),
        StatsItem("Error rate", value: "0.42%", sub: "SLO 0.50%", tone: .warning),
        StatsItem("p95 latency", value: "182 ms", sub: "target 250 ms"),
        StatsItem("Deploys today", value: "3", sub: [span("1 reverted", .error)]),
      ])
      Row(alignment: .start, spacing: .sm) {
        recentDeploys.basis(.fraction(0.5)).grow()
        inFlight.grow()
      }
      .wrap()
      resources
      incidents
    }
  }

  /// The service's name and its quiet facts on the left; the rollout's state and the people
  /// on call on the right.
  private var head: some View {
    Row(alignment: .center, spacing: .sm) {
      Row(alignment: .start, spacing: .xs) {
        Icon(.server)
        TesseraWidgets.Text([
          span("checkout-api", .title), TextSpan("  "),
          span("production · eu-west-1", .muted),
        ])
      }
      Row(alignment: .center, spacing: .sm) {
        Badge("canary running").tone(.accent)
        Avatars(
          [
            AvatarsItem("AL", seed: "ada", help: "Ada Lovelace"),
            AvatarsItem("GH", seed: "grace", help: "Grace Hopper"),
          ],
          size: .xs, label: "on call")
      }
    }
    .justify(.between)
    .wrap()
  }

  /// The deploys before the one in flight, by day, each with who shipped it and how it
  /// went.
  private var recentDeploys: some View {
    Section("Recent deploys") {
      Col(alignment: .stretch, spacing: .none) {
        Rule("Today")
        deployRow(
          "GH", "grace", "v2.13.2", "Fix tax rounding on refunds", "11:40", "live")
        deployRow("AL", "ada", "v2.13.1", "Retry payment webhooks", "09:15", "reverted")
        Rule("Yesterday")
        deployRow("KJ", "katherine", "v2.13.0", "Split the cart service", "16:20", "done")
        deployRow("GH", "grace", "v2.12.9", "Bump the TLS library", "10:05", "done")
        SpacerView(.sm)
        TesseraWidgets.Text([span("Older deploys are in the deploy log.", .muted)])
      }
      .grow()
    }
  }

  /// The deploy in flight, the page's one object: its rollout, its facts, and the checks it
  /// has to pass before it goes further.
  private var inFlight: some View {
    Card("v2.14.0", icon: .rocket, meta: "canary") {
      Col(spacing: .xs) {
        ProgressView(0.25, label: "3 of 12 pods")
        KV([
          KVItem("commit", [span("a1b9f3e", .mono)]),
          KVItem("author", "Ada Lovelace"),
          KVItem("started", "14:02 UTC"),
          KVItem("next", "50% at 14:32"),
        ])
        Col(spacing: .none) {
          check(.check, .success, "Smoke tests", "passed")
          check(.check, .success, "Contract tests", "passed")
          check(.check, .success, "Migrations", "passed")
          check(.clock, .pending, "Soak, 30 min", "running")
        }
      }
    }
    .status(.running)
  }

  /// How much of each resource the service's twelve pods use, against its warning levels.
  private var resources: some View {
    Section("Resources") {
      Col(spacing: .none) {
        Meter(0.62).thresholds(usage).label("CPU").total("62% of 24 cores")
        Meter(0.81).thresholds(usage).label("Memory").total("81% of 48 GiB")
        Meter(0.34).thresholds(usage).label("Disk").total("34% of 600 GiB")
      }
      .grow()
    }
  }

  /// No incident is open, which the page says where the incidents would be.
  private var incidents: some View {
    Section("Incidents") {
      Empty("None open", icon: .check, text: "Last closed 6 days ago.")
        .variant(.inline)
    }
  }

  private var usage: Thresholds {
    Thresholds(warn: 0.75, bad: 0.9)
  }

  private static func tone(of verdict: String) -> Tone? {
    switch verdict {
    case "live": .success
    case "reverted": .error
    default: nil
    }
  }

  /// One earlier deploy: who shipped it, the change on top, its version and time under it,
  /// and how it went on the right.
  private func deployRow(
    _ initials: String, _ seed: String, _ version: String, _ change: String,
    _ time: String,
    _ verdict: String
  ) -> some View {
    Row(alignment: .start, spacing: .xs) {
      Avatar(initials, seed: seed).size(.xs)
      Col(spacing: .none) {
        TesseraWidgets.Text(change)
        TesseraWidgets.Text([span(version, .mono), span(" · \(time)", .muted)])
      }
      .grow()
      Badge(verdict).tone(Self.tone(of: verdict))
    }
  }

  /// One check of the deploy in flight: its mark, its name, and its verdict.
  private func check(_ icon: IconName, _ tone: Tone, _ name: String, _ verdict: String)
    -> some View
  {
    Row(alignment: .center, spacing: .xs) {
      Icon(icon).tone(tone)
      TesseraWidgets.Text(name).grow()
      Badge(verdict).tone(tone)
    }
  }
}

/// What the dock says about scrolling: nothing when the page fits, or the scroll keys,
/// with a word that more is below until the last row shows.
enum StatusPageScroll {
  case atEnd
  case moreBelow
  case none
}

/// The status strip at the bottom of the screen: the service's facts on the left, the key
/// legend on the right. The facts drop first when the strip runs short.
struct StatusPageDock: View {
  let scroll: StatusPageScroll

  var body: some View {
    Status {
      Seg("main", icon: .branch, priority: 1)
      Seg("updated 14:08", icon: .clock, priority: 0)
      if scroll == .moreBelow {
        Seg("more", icon: .arrowDown, side: .right, priority: 4).tone(.accent)
      }
      if scroll != .none {
        Seg("scroll", side: .right, priority: 3) { Kbd("j", "k") }
      }
      Seg("quit", side: .right, priority: 5) { Kbd("q") }
    }
  }
}

/// A run of `text` in the span style `tokens`.
private func span(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  TextSpan(text, tokens: tokens)
}
