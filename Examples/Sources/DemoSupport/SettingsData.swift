import TesseraWidgets

/// A field of the settings form.
enum SettingsField: Hashable {
  case alerts
  case branch
  case email
  case freeze
  case name
  case notes
  case region
  case retries
  case scaleUp
  case token

  /// Every field, in the order the page shows them.
  static let pageOrder: [Self] = [
    .name, .email, .region, .branch, .retries, .scaleUp, .token, .alerts, .freeze, .notes,
  ]

  var label: String {
    switch self {
    case .name: "Name"
    case .email: "Email"
    case .region: "Region"
    case .branch: "Deploys from"
    case .retries: "Retries"
    case .scaleUp: "Scale up at"
    case .token: "API token"
    case .alerts: "Alerts"
    case .freeze: "Freeze until"
    case .notes: "Notes"
    }
  }
}

/// What a service is set to.
struct ServiceSettings: Equatable {
  static let retryLimit = 10
  private static let nameLimit = 40

  var name = "booking-api"
  var email = "ops@example.com"
  var region = "us-east-1"
  var branch = "main"
  /// The retries as they were typed, which need not be a number.
  var retries = "3"
  /// The share of its processors in use, in percent, at which a service gets another pod.
  var scaleUp = 70.0
  var token = "tk_live_4f9a27c1"
  var sendsAlerts = true
  /// The day deploys start again, as it was typed: `2026-10-28`, or nothing when they are
  /// not held.
  var freezeUntil = ""
  var notes = ""

  /// What is wrong with each field that cannot be saved.
  var problems: [SettingsField: String] {
    var problems: [SettingsField: String] = [:]
    problems[.name] = nameProblem
    problems[.email] = emailProblem
    problems[.retries] = retriesProblem
    problems[.token] = tokenProblem
    problems[.freeze] = freezeProblem
    return problems
  }

  private var nameProblem: String? {
    if name.allSatisfy(\.isWhitespace) {
      return "Enter a name"
    }
    return name.count > Self.nameLimit
      ? "Use \(Self.nameLimit) characters or fewer" : nil
  }

  private var emailProblem: String? {
    if email.isEmpty {
      return sendsAlerts ? "Enter an email, or turn alerts off" : nil
    }
    let parts = email.split(separator: "@", omittingEmptySubsequences: false)
    let isAddress =
      parts.count == 2 && !parts[0].isEmpty && !email.contains(where: \.isWhitespace)
      && parts[1].split(separator: ".", omittingEmptySubsequences: false).count > 1
      && !parts[1].split(separator: ".", omittingEmptySubsequences: false)
        .contains(where: \.isEmpty)
    return isAddress ? nil : "Enter an address like ops@example.com"
  }

  private var retriesProblem: String? {
    guard let count = Int(retries), (0...Self.retryLimit).contains(count) else {
      return "Enter a number from 0 to \(Self.retryLimit)"
    }
    return nil
  }

  private var freezeProblem: String? {
    if freezeUntil.isEmpty {
      return nil
    }
    guard isFreezeDay else {
      return "Enter a date like 2026-10-28"
    }
    // Days written year, month, day, each at full width, sort as text in date order.
    return freezeUntil < SettingsChoices.today
      ? "Pick \(SettingsChoices.today) or a later day" : nil
  }

  /// Whether `freezeUntil` is a day the calendar has, written `YYYY-MM-DD`.
  private var isFreezeDay: Bool {
    let parts = freezeUntil.split(separator: "-", omittingEmptySubsequences: false)
    guard parts.map(\.count) == [4, 2, 2],
      parts.allSatisfy({ $0.allSatisfy { ("0"..."9").contains($0) } }),
      let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
      (1...12).contains(month)
    else {
      return false
    }
    let isLeap =
      year.isMultiple(of: 4) && (!year.isMultiple(of: 100) || year.isMultiple(of: 400))
    let lengths = [31, isLeap ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
    return (1...lengths[month - 1]).contains(day)
  }

  private var tokenProblem: String? {
    if token.isEmpty {
      return "Enter a token, or rotate to get one"
    }
    return token.contains(where: \.isWhitespace) ? "A token has no spaces" : nil
  }

  /// The fields that differ from `other`'s, in page order.
  func changes(from other: Self) -> [SettingsField] {
    SettingsField.pageOrder.filter { field in
      switch field {
      case .name: name != other.name
      case .email: email != other.email
      case .region: region != other.region
      case .branch: branch != other.branch
      case .retries: retries != other.retries
      case .scaleUp: scaleUp != other.scaleUp
      case .token: token != other.token
      case .alerts: sendsAlerts != other.sendsAlerts
      case .freeze: freezeUntil != other.freezeUntil
      case .notes: notes != other.notes
      }
    }
  }
}

/// What the form offers to choose from.
enum SettingsChoices {
  /// The day the page takes for today, so that it looks the same whenever it runs.
  static let today = "2026-10-21"
  /// The code that lets the token be rotated.
  static let rotationCode = "246810"
  static let crowdedRegion = "eu-west-1"

  @ChoiceBuilder<String>
  static var regions: ChoiceGroup<String> {
    Text("us-east-1").tag("us-east-1").hint("Virginia")
    Text("us-west-2").tag("us-west-2").hint("Oregon")
    Text("eu-west-1").tag("eu-west-1").hint("Ireland")
    Text("eu-central-1").tag("eu-central-1").hint("Frankfurt")
    Text("ap-northeast-1").tag("ap-northeast-1").hint("Tokyo")
  }

  static let branches = [
    ("main", "2 hours ago"),
    ("release/2.4", "yesterday"),
    ("release/2.3", "3 weeks ago"),
    ("fix/retry-queue", "3 days ago"),
    ("fix/login-timeout", "4 days ago"),
    ("feature/regional-failover", "5 days ago"),
    ("feature/usage-export", "last week"),
    ("chore/update-certificates", "last month"),
  ].map { name, age in
    SearchPanelItem(name, value: name).detail(age)
  }
}
