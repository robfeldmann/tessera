@_spi(Kinds) import TesseraWidgets

// MARK: - Deploys

/// Where a deploy stands: in canary, serving everything, taken back, or replaced by a newer
/// one.
enum DeployState: Equatable {
  case canary
  case live
  case replaced
  case reverted

  var words: String {
    switch self {
    case .canary: "canary"
    case .live: "live"
    case .replaced: "replaced"
    case .reverted: "reverted"
    }
  }

  var tone: Tone {
    switch self {
    case .canary: .accent
    case .live: .success
    case .replaced: .muted
    case .reverted: .error
    }
  }
}

/// How a check of a deploy ended.
enum CheckResult: Equatable {
  case failed
  case passed
  case running
  case skipped

  var words: String {
    switch self {
    case .failed: "failed"
    case .passed: "passed"
    case .running: "running"
    case .skipped: "skipped"
    }
  }

  var icon: IconName {
    switch self {
    case .failed: .xCircle
    case .passed: .check
    case .running: .clock
    case .skipped: .minus
    }
  }

  var tone: Tone {
    switch self {
    case .failed: .error
    case .passed: .success
    case .running: .info
    case .skipped: .muted
    }
  }
}

struct DeployCheck: Equatable {
  var name: String
  var result: CheckResult
}

/// One deploy of `checkout-api`.
struct DashboardDeploy: Equatable {
  static let all = makeAll()
  var version: String
  var change: String
  var state: DeployState
  var when: String
  var commit: String
  var author: String
  var checks: [DeployCheck]

  init(
    _ version: String, _ change: String, _ state: DeployState, _ when: String,
    commit: String, author: String
  ) {
    self.version = version
    self.change = change
    self.state = state
    self.when = when
    self.commit = commit
    self.author = author
    switch state {
    case .canary:
      checks = Self.checks(.passed, .passed, .passed, .running)
    case .live, .replaced:
      checks = Self.checks(.passed, .passed, .passed, .passed)
    case .reverted:
      checks = Self.checks(.passed, .failed, .skipped, .skipped)
    }
  }

  private static func checks(_ results: CheckResult...) -> [DeployCheck] {
    zip(["Smoke tests", "Contract tests", "Migrations", "Soak, 30 min"], results)
      .map { DeployCheck(name: $0, result: $1) }
  }

  /// The deploys of the service, newest first: the ten the page is drawn with, then the
  /// older ones down to 48.
  private static func makeAll() -> [Self] {
    let authors = [
      "Ada Lovelace", "Grace Hopper", "Katherine J.", "Margaret Hamilton",
    ]
    var deploys = [
      Self(
        "v2.14.0", "Cache cart totals", .canary, "14:02", commit: "a1b9f3e",
        author: "Ada Lovelace"),
      Self(
        "v2.13.2", "Fix tax rounding", .live, "11:40", commit: "5c0e7d2",
        author: "Grace Hopper"),
      Self(
        "v2.13.1", "Retry payment webhooks", .reverted, "09:15", commit: "9e41b08",
        author: "Ada Lovelace"),
      Self(
        "v2.13.0", "Split the cart", .replaced, "Mon", commit: "3fa6c71",
        author: "Katherine J."),
      Self(
        "v2.12.9", "Bump TLS library", .replaced, "Mon", commit: "d27b5a9",
        author: "Grace Hopper"),
      Self(
        "v2.12.8", "Add Apple Pay", .replaced, "Fri", commit: "71c8e04",
        author: "Margaret Hamilton"),
      Self(
        "v2.12.7", "Log slow queries", .replaced, "Fri", commit: "b60d2f3",
        author: "Ada Lovelace"),
      Self(
        "v2.12.6", "Trim cart payloads", .reverted, "Thu", commit: "2a9f6d5",
        author: "Katherine J."),
      Self(
        "v2.12.5", "New Postgres driver", .replaced, "Thu", commit: "e8d1c37",
        author: "Grace Hopper"),
      Self(
        "v2.12.4", "Rename tax service", .replaced, "Wed", commit: "48b3a1e",
        author: "Margaret Hamilton"),
    ]
    let changes = [
      "Index the orders table", "Drop the old coupon API", "Fix a currency typo",
      "Batch inventory reads", "Upgrade the HTTP client", "Mask card numbers in logs",
      "Move sessions to Redis", "Speed up the search box", "Fix the empty cart crash",
      "Add order notes", "Retire the v1 endpoints", "Tune the connection pool",
    ]
    let days = ["Wed", "Tue", "Tue", "Mon", "Sun", "Sat", "Fri"]
    var minor = 12
    var patch = 3
    for index in 0..<38 {
      let version = "v2.\(minor).\(patch)"
      let state: DeployState = index % 7 == 4 ? .reverted : .replaced
      let commit = String((0x1000000 + index * 7_919_321) % 0xFFF_FFFF, radix: 16)
      deploys.append(
        Self(
          version, changes[index % changes.count], state, days[(index / 2) % days.count],
          commit: String(commit.prefix(7)), author: authors[index % authors.count]))
      patch -= 1
      if patch < 0 {
        minor -= 1
        patch = 9
      }
    }
    return deploys
  }
}

// MARK: - Activity

/// One entry of the activity feed.
struct FeedEvent: Equatable {
  static let base = makeBase()
  var icon: IconName
  var tone: Tone
  var title: String
  var detail: String
  var time: String
  /// The deploy the entry opens, when it belongs to one.
  var deploy: String?

  /// The newest events of the feed, then a cycle of older ones that carries it to 212.
  private static func makeBase() -> [Self] {
    var events = [
      Self(
        icon: .rocket, tone: .accent, title: "Canary at 25%",
        detail: "v2.14.0, Ada Lovelace", time: "14:20", deploy: "v2.14.0"),
      Self(
        icon: .check, tone: .success, title: "Contract tests passed", detail: "v2.14.0",
        time: "14:12", deploy: "v2.14.0"),
      Self(
        icon: .check, tone: .success, title: "Smoke tests passed", detail: "v2.14.0",
        time: "14:06", deploy: "v2.14.0"),
      Self(
        icon: .play, tone: .accent, title: "Deploy started",
        detail: "v2.14.0, Ada Lovelace", time: "14:02", deploy: "v2.14.0"),
      Self(
        icon: .info, tone: .info, title: "Grace Hopper went on call",
        detail: "until Fri 09:00", time: "12:00", deploy: nil),
      Self(
        icon: .check, tone: .success, title: "Deploy finished",
        detail: "v2.13.2, Grace Hopper", time: "11:52", deploy: "v2.13.2"),
      Self(
        icon: .play, tone: .accent, title: "Deploy started",
        detail: "v2.13.2, Grace Hopper", time: "11:40", deploy: "v2.13.2"),
      Self(
        icon: .history, tone: .error, title: "Rolled back",
        detail: "v2.13.1, error rate 2.1%", time: "09:31", deploy: "v2.13.1"),
      Self(
        icon: .warn, tone: .warning, title: "Error rate over SLO",
        detail: "2.1% against 0.50%", time: "09:24", deploy: "v2.13.1"),
      Self(
        icon: .play, tone: .accent, title: "Deploy started",
        detail: "v2.13.1, Ada Lovelace", time: "09:15", deploy: "v2.13.1"),
      Self(
        icon: .info, tone: .info, title: "Config changed",
        detail: "canary steps 25, 50, 100", time: "08:50", deploy: nil),
      Self(
        icon: .check, tone: .success, title: "Deploy finished",
        detail: "v2.13.0, Katherine J.", time: "Mon", deploy: "v2.13.0"),
    ]
    let cycle: [(IconName, Tone, String)] = [
      (.play, .accent, "Deploy started"), (.check, .success, "Smoke tests passed"),
      (.check, .success, "Contract tests passed"), (.check, .success, "Deploy finished"),
      (.info, .info, "Config changed"), (.warn, .warning, "Error rate over SLO"),
    ]
    let deploys = DashboardDeploy.all.dropFirst(4)
    for index in 0..<(212 - events.count) {
      let (icon, tone, title) = cycle[index % cycle.count]
      let deploy = deploys[deploys.startIndex + (index / cycle.count) % deploys.count]
      let isConfig = title == "Config changed"
      events.append(
        Self(
          icon: icon, tone: tone, title: title,
          detail: isConfig
            ? "soak 30 min per step" : "\(deploy.version), \(deploy.author)",
          time: deploy.when, deploy: isConfig ? nil : deploy.version))
    }
    return events
  }
}

// MARK: - Pods

struct PodNode: Equatable {
  var id: String
  var zone: String
  var pods: [String]
}

/// The pods of the service, by zone and node, and what the card says about each.
enum Pods {
  static let zones: [(id: String, name: String, nodes: [PodNode])] = [
    (
      "zone-a", "eu-west-1a",
      [
        PodNode(
          id: "node-a1", zone: "eu-west-1a",
          pods: ["7d9f-2kq4", "7d9f-8mzp", "6c1e-r5tw"]),
        PodNode(id: "node-a2", zone: "eu-west-1a", pods: ["7d9f-n4cb", "6c1e-x9sd"]),
      ]
    ),
    (
      "zone-b", "eu-west-1b",
      [
        PodNode(id: "node-b1", zone: "eu-west-1b", pods: ["7d9f-q2lx", "6c1e-h8vd"]),
        PodNode(id: "node-b2", zone: "eu-west-1b", pods: ["7d9f-w6fj", "6c1e-t3ke"]),
      ]
    ),
    (
      "zone-c", "eu-west-1c",
      [
        PodNode(
          id: "node-c1", zone: "eu-west-1c",
          pods: ["7d9f-d7pa", "7d9f-m1zs", "6c1e-b5gu"])
      ]
    ),
  ]

  /// The folds the tree starts in: the first two zones open, and the first node of each.
  static let initiallyOpen: Set<String> = ["zone-a", "node-a1", "zone-b", "node-b1"]

  /// The pod the cursor starts on, and so the card.
  static let shown = "checkout-7d9f-8mzp"

  /// The names a replacement pod takes, in turn.
  static let spares = ["4nvx", "9hrc", "2wqe", "k7tm", "p3zy", "x8bd", "m5ja"]

  /// The restarts of the pods the demo starts with, by pod name; the rest have none.
  static let restarted: [String: Int] = ["checkout-6c1e-r5tw": 2]

  /// The pod rows under each node, by the node's id.
  static var initialPods: [String: [String]] {
    var pods: [String: [String]] = [:]
    for zone in zones {
      for node in zone.nodes {
        pods[node.id] = node.pods.map { "checkout-\($0)" }
      }
    }
    return pods
  }

  /// The deploy a pod runs, by its replica set.
  static func image(of pod: String) -> String {
    pod.hasPrefix("checkout-7d9f") ? "v2.14.0" : "v2.13.2"
  }

  /// The ids of the rows under the group `id`, a zone or a node, at any depth.
  static func rows(under id: String) -> Set<String> {
    var found: Set<String> = []
    for zone in zones {
      let nodes = zone.id == id ? zone.nodes : zone.nodes.filter { $0.id == id }
      for node in nodes {
        found.formUnion(node.pods.map { "checkout-\($0)" })
        if zone.id == id {
          found.insert(node.id)
        }
      }
    }
    return found
  }

  /// What a group row is called on the card: a zone by its name, a node by its id.
  static func title(ofGroup id: String) -> String? {
    zones.first { $0.id == id }?.name
      ?? zones.flatMap(\.nodes).first { $0.id == id }?.id
  }

  /// The zone name of a node.
  static func zone(of node: String) -> String? {
    zones.flatMap(\.nodes).first { $0.id == node }?.zone
  }
}

// MARK: - Config

/// A page of the Config tab: what the section is called and its facts.
struct ConfigSection {
  static let all = makeAll()

  /// The sections that sit in a group of the nav, by the group's id.
  static let groups: [String: [String]] = [
    "environments": ["production", "staging", "preview"]
  ]

  /// The ids of the nav's items by position, as the number keys pick them.
  static let positions = ["general", "environments", "hooks", "secrets", "access"]

  var id: String
  var title: String
  var facts: [(key: String, value: String)]

  /// The id of the group the section sits in.
  var group: String? {
    Self.groups.first { $0.value.contains(id) }?.key
  }

  private static func makeAll() -> [Self] {
    [
      Self(
        id: "general", title: "General",
        facts: [
          ("name", "checkout-api"), ("owner", "Payments"),
          ("repository", "acme/checkout-api"), ("runtime", "Swift 6.2 on Linux"),
        ]),
      Self(
        id: "production", title: "Production",
        facts: [
          ("region", "eu-west-1"), ("replicas", "12, 3 per zone"),
          ("canary", "25%, 50%, 100%"), ("soak", "30 min per step"),
          ("approvers", "Ada Lovelace, Grace Hopper"),
          ("rollback", "error rate over 0.50% for 5 min"),
        ]),
      Self(
        id: "staging", title: "Staging",
        facts: [
          ("region", "eu-west-1"), ("replicas", "2, 1 per zone"),
          ("canary", "off"), ("soak", "none"), ("approvers", "none"),
          ("rollback", "never"),
        ]),
      Self(
        id: "preview", title: "Preview",
        facts: [
          ("region", "eu-west-1"), ("replicas", "1"), ("canary", "off"),
          ("soak", "none"), ("approvers", "none"), ("rollback", "never"),
        ]),
      Self(
        id: "hooks", title: "Hooks",
        facts: [
          ("pre-deploy", "migrate --check"), ("post-deploy", "warm-cache"),
          ("on failure", "page the on-call"),
        ]),
      Self(
        id: "secrets", title: "Secrets",
        facts: [("PAYMENT_KEY", "set 12 days ago"), ("DATABASE_URL", "set 31 days ago")]),
      Self(
        id: "access", title: "Access",
        facts: [
          ("deployers", "Payments, Platform"),
          ("approvers", "Ada Lovelace, Grace Hopper"),
          ("viewers", "everyone at acme"),
        ]),
    ]
  }

  static func section(_ id: String) -> Self {
    all.first { $0.id == id } ?? all[0]
  }

  /// The section the number key `position` (1 to 5) shows.
  static func section(atPosition position: Int) -> Self {
    let id = positions[position - 1]
    return section(groups[id]?.first ?? id)
  }
}
