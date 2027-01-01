import Tessera
@_spi(Kinds) @_spi(Looks) import TesseraWidgets

/// The status page of the service `checkout-api` in production: everything above the dock.
///
/// It is laid out as the guide lays out a page: the header line and the figures sit on the
/// page itself, the running deploy is the only card and spans the width, and below it come
/// sections for earlier deploys, the service's resources and its incidents. At 40 columns
/// the header and the figures take more rows, the card puts its facts above its checks, and
/// an earlier deploy's version and time drop below its change.
struct StatusPageContent: View {
  var body: some View {
    VStack(alignment: .stretch, spacing: .sm) {
      head
      Stats([
        StatsItem("Requests", value: "1.2k/s", sub: "+4% on last hour"),
        StatsItem("Error rate", value: "0.42%", sub: "SLO 0.50%", tone: .warning),
        StatsItem("Median wait", value: "182 ms", sub: "budget 250 ms"),
        StatsItem("Updates today", value: "3", sub: [span("1 reverted", .error)]),
      ])
      inFlight
      recentDeploys
      resources
      incidents
    }
  }

  /// The service's name and its quiet facts on the left; the rollout's state and the people
  /// on call on the right.
  private var head: some View {
    HStack(alignment: .center, spacing: .sm) {
      HStack(alignment: .start, spacing: .xs) {
        Icon(.server)
        HStack(alignment: .start, spacing: .sm) {
          Text([span("checkout-api", .title)])
          Text([span("production, eu-west-1", .muted)])
        }
      }
      HStack(alignment: .center, spacing: .sm) {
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

  /// The deploy in flight, the page's one object: its rollout across the top, then its
  /// facts beside the checks it has to pass, which go under the facts when the card is too
  /// narrow for both.
  private var inFlight: some View {
    Card("v2.14.0", icon: .rocket, meta: "canary") {
      VStack(alignment: .stretch, spacing: .xs) {
        ProgressView(0.25, label: "3 of 12 pods")
        HStack(alignment: .start, spacing: .md) {
          KeyValueView([
            KeyValueItem("commit", [span("a1b9f3e", .monospaced)]),
            KeyValueItem("author", "Ada Lovelace"),
            KeyValueItem("started", "14:02 UTC"),
            KeyValueItem("next", "50% at 14:32"),
          ])
          .grow()
          VStack(alignment: .stretch, spacing: .none) {
            check(.check, .success, "Smoke tests", "passed")
            check(.check, .success, "Contract tests", "passed")
            check(.check, .success, "Migrations", "passed")
            check(.clock, .info, "Soak, 30 min", "running")
          }
          .grow()
        }
        .wrap()
      }
    }
    .status(.running)
  }

  /// The deploys before the one in flight, by day, each with who shipped it and how it
  /// went.
  private var recentDeploys: some View {
    Section("Recent deploys") {
      VStack(alignment: .stretch, spacing: .none) {
        Rule("Today")
        ForEach(Deploy.today, id: \.version) { deploy in
          deployRow(deploy)
        }
        Rule("Yesterday")
        ForEach(Deploy.yesterday, id: \.version) { deploy in
          deployRow(deploy)
        }
        Spacer(.sm)
        Text([span("Older deploys are in the deploy log.", .muted)])
      }
    }
  }

  /// How much of each resource the service's twelve pods use, against its warning levels.
  private var resources: some View {
    Section("Resources") {
      VStack(alignment: .stretch, spacing: .none) {
        Meter(0.62).thresholds(usage).label("CPU").total("62% of 24 cores")
        Meter(0.81).thresholds(usage).label("Memory").total("81% of 48 GiB")
        Meter(0.34).thresholds(usage).label("Disk").total("34% of 600 GiB")
      }
    }
  }

  /// No incident is open, which the page says where the incidents would be.
  private var incidents: some View {
    Section("Incidents") {
      Empty("No open incidents", icon: .check, text: "Last one closed 6 days ago.")
        .emptyStyle(.inline)
    }
  }

  private var usage: Thresholds {
    Thresholds(warn: 0.75, bad: 0.9)
  }

  /// One earlier deploy: who shipped it, its change and how it went, then its version and
  /// time at the right edge, where they line up from row to row. The version and time go
  /// under the change when the row is too narrow for both on one line.
  private func deployRow(_ deploy: Deploy) -> some View {
    HStack(alignment: .start, spacing: .xs) {
      Avatar(deploy.initials, seed: deploy.seed).size(.xs)
      HStack(alignment: .start, spacing: .xs) {
        HStack(alignment: .start, spacing: .xs) {
          Text(deploy.change).grow()
          Badge(deploy.verdict.label).tone(deploy.verdict.tone).shrink(0)
        }
        .grow()
        HStack(alignment: .start, spacing: .sm) {
          Text([span(deploy.version, .monospaced)])
          Text([span(deploy.time, .muted)])
        }
      }
      .wrap()
      .grow()
    }
  }

  /// One check of the deploy in flight: its mark, its name, and its verdict.
  private func check(_ icon: IconName, _ tone: Tone, _ name: String, _ verdict: String)
    -> some View
  {
    HStack(alignment: .center, spacing: .xs) {
      Icon(icon).tone(tone)
      Text(name).grow()
      Badge(verdict).tone(tone)
    }
  }
}

/// An earlier deploy of the service.
struct Deploy {
  static let today = [
    Self(
      initials: "GH", seed: "grace", version: "v2.13.2",
      change: "Fix tax rounding on refunds",
      time: "11:40", verdict: .live),
    Self(
      initials: "AL", seed: "ada", version: "v2.13.1", change: "Retry payment webhooks",
      time: "09:15", verdict: .reverted),
  ]

  static let yesterday = [
    Self(
      initials: "KJ", seed: "katherine", version: "v2.13.0",
      change: "Split the cart service",
      time: "16:20", verdict: .replaced),
    Self(
      initials: "GH", seed: "grace", version: "v2.12.9", change: "Bump the TLS library",
      time: "10:05", verdict: .replaced),
  ]

  /// The initials of the person who shipped it, and the seed that picks their colour.
  let initials: String
  let seed: String
  let version: String
  let change: String
  /// When it went out, as the page shows it.
  let time: String
  let verdict: Verdict
}

/// How a deploy went, as its badge says it.
enum Verdict {
  /// It is what production runs now.
  case live
  /// A later deploy took its place.
  case replaced
  /// It was rolled back.
  case reverted

  var label: String {
    switch self {
    case .live: "live"
    case .replaced: "replaced"
    case .reverted: "reverted"
    }
  }

  /// The guide's tone for the state: healthy, failed, or neutral for a deploy that simply
  /// gave way to the next.
  var tone: Tone? {
    switch self {
    case .live: .success
    case .replaced: nil
    case .reverted: .error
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
/// legend on the right, where `c` says `mode:` and the drawing mode now showing. When the
/// strip runs short the facts drop first, then the scroll keys, then the mode key; `more`
/// and `quit` stay longest. At 40 columns that leaves `more`, `c` and `quit`.
struct StatusPageDock: View {
  let scroll: StatusPageScroll
  let drawing: KindLooksDrawing

  var body: some View {
    Status {
      StatusItem("main", icon: .branch, priority: 1)
      StatusItem("updated 14:08", icon: .clock, priority: 0)
      if scroll == .moreBelow {
        StatusItem("more", icon: .arrowDown, side: .right, priority: 4).tone(.accent)
      }
      if scroll != .none {
        StatusItem("scroll", side: .right, priority: 2) { KeyCaps("j", "k") }
      }
      StatusItem("mode: \(drawing.words)", side: .right, priority: 3) { KeyCaps("c") }
      StatusItem("quit", side: .right, priority: 5) { KeyCaps("q") }
    }
  }
}

extension KindLooksDrawing {
  /// What the dock calls the drawing mode: the terminal's own colours and glyphs, no
  /// colour, or ASCII glyphs.
  var words: String {
    switch self {
    case .terminal: "colour"
    case .noColor: "no colour"
    case .ascii: "ASCII"
    }
  }
}

/// A run of `text` in the span style `tokens`.
private func span(_ text: String, _ tokens: SpanToken...) -> TextSpan {
  TextSpan(text, tokens: tokens)
}
