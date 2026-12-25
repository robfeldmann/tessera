@_spi(Kinds) import TesseraWidgets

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
  /// The day deploys start again, or `nil` when they are not held.
  var freezeUntil: CalendarValue?
  var notes = ""

  /// What is wrong with each field that cannot be saved.
  var problems: [SettingsField: String] {
    var problems: [SettingsField: String] = [:]
    problems[.name] = nameProblem
    problems[.email] = emailProblem
    problems[.retries] = retriesProblem
    problems[.token] = tokenProblem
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

  static let regions = [
    SelectOption("us-east-1", label: "us-east-1", detail: "Virginia"),
    SelectOption("us-west-2", label: "us-west-2", detail: "Oregon"),
    SelectOption("eu-west-1", label: "eu-west-1", detail: "Ireland"),
    SelectOption("eu-central-1", label: "eu-central-1", detail: "Frankfurt"),
    SelectOption("ap-northeast-1", label: "ap-northeast-1", detail: "Tokyo"),
  ]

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
    PickerSheetItem("\(name)", id: name).detail("\(age)")
  }
}
