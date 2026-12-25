/// The log of five services as it stands a given time after the stream opened. Everything is
/// worked out from that time alone, so an instant reads the same however it was reached, and
/// reading part of a log costs what that part holds, however long the stream has been open.
struct LogStream: Equatable, Sendable {
  /// Whole seconds the stream has been open. Lines are written on whole seconds.
  let second: Int

  /// The lines every service has written.
  var lineCount: Int {
    let (full, partial) = second.quotientAndRemainder(dividingBy: 10)
    return Self.lineCount(tenSeconds: full) + partial
      + Self.othersCount(within: partial, of: full)
  }

  /// The lines every service has written at the error level.
  var errorCount: Int {
    // The gateway alone writes errors, at seconds 2, 10, 18, and so on.
    (second + 6) / 8
  }

  /// The lines of every service in each full ten seconds, oldest first: the last 24.
  var counts: some RandomAccessCollection<Int> {
    let full = second / 10
    return (max(0, full - 24)..<full).lazy.map { Self.count(tenSeconds: $0) }
  }

  /// Lines a minute: those of the last six full ten seconds.
  var rate: Int {
    let full = second / 10
    return Self.lineCount(tenSeconds: full)
      - Self.lineCount(tenSeconds: max(0, full - 6))
  }

  init(openedFor duration: Duration) {
    second = Int(duration.components.seconds)
  }

  /// One service's share of ``rate``.
  func rate(of service: Service) -> Int {
    let full = second / 10
    return Self.lineCount(of: service, through: full * 10)
      - Self.lineCount(of: service, through: max(0, full - 6) * 10)
  }

  /// One service's log, oldest first.
  func lines(of service: Service) -> Lines {
    Lines(service: service, endIndex: Self.lineCount(of: service, through: second))
  }
}

// MARK: - Services and lines

extension LogStream {
  enum Level: Equatable, Sendable {
    case error
    case info
    case warn
  }

  struct Line: Equatable, Identifiable, Sendable {
    /// The line's position in its service's log, which later lines do not change.
    let id: Int
    /// Seconds after the stream opened.
    let second: Int
    let level: Level
    let message: String
    let trace: String

    /// The time of day the line was written, as `12:05:09`.
    var clock: String {
      let time = (LogStream.openingTimeOfDay + second) % 86_400
      func digits(_ value: Int) -> String { value < 10 ? "0\(value)" : "\(value)" }
      return "\(digits(time / 3_600)):\(digits(time / 60 % 60)):\(digits(time % 60))"
    }
  }

  /// A service's log. A line is made when it is read.
  struct Lines: RandomAccessCollection, Sendable {
    let service: Service
    let endIndex: Int
    var startIndex: Int { 0 }

    subscript(position: Int) -> Line {
      precondition(indices.contains(position), "no such line")
      return LogStream.line(position, of: service)
    }
  }

  /// In the order the page lists them.
  enum Service: CaseIterable, Equatable, Sendable {
    case apiGateway
    case worker
    case billing
    case search
    case cron

    var name: String {
      switch self {
      case .apiGateway: "booking-api"
      case .billing: "billing"
      case .cron: "cron"
      case .search: "search"
      case .worker: "worker"
      }
    }

    var status: Status {
      switch self {
      case .apiGateway, .search, .worker: .running
      case .billing: .failed
      case .cron: .idle
      }
    }
  }

  enum Status: Equatable, Sendable {
    case failed
    case idle
    case running
  }
}

// MARK: - The schedule

// The gateway writes one line a second, from the first second on: ten in each ten seconds.
// The rest of a ten seconds' count is the worker's and the search service's, spread over
// its seconds, at most three of them the search service's.
extension LogStream {
  /// Seconds after midnight at which the stream opened: 12:00:57.
  private static let openingTimeOfDay = 12 * 3_600 + 57

  /// The lines of every service in each of the first ten seconds. From ``repeatStart`` on,
  /// the counts that are left repeat for good.
  private static let openingCounts = [
    12, 14, 13, 16, 18, 17, 15, 19, 21, 20,
    18, 22, 23, 21, 20, 22, 24, 23, 21, 22,
    24, 23, 25, 24, 24, 23, 24, 23, 24,
  ]
  private static let repeatStart = openingCounts.count - 6

  /// At `n`, the lines of the first `n` ten seconds.
  private static let openingTotals = openingCounts.reduce(into: [0]) { totals, count in
    totals.append(totals[totals.count - 1] + count)
  }

  /// At `n`, the worker's lines in the first `n` ten seconds.
  private static let workerTotals = openingTotals.indices.map { full in
    openingTotals[full] - 10 * full - searchCount(tenSeconds: full)
  }

  private static func count(tenSeconds index: Int) -> Int {
    index < openingCounts.count
      ? openingCounts[index]
      : openingCounts[repeatStart + (index - repeatStart) % 6]
  }

  /// The lines of the first `full` ten seconds.
  private static func lineCount(tenSeconds full: Int) -> Int {
    let past = full - openingCounts.count
    guard past > 0 else {
      return openingTotals[full]
    }
    let repeated = openingTotals[openingCounts.count] - openingTotals[repeatStart]
    return openingTotals[openingCounts.count] + past / 6 * repeated
      + openingTotals[repeatStart + past % 6] - openingTotals[repeatStart]
  }

  private static func lineCount(of service: Service, through second: Int) -> Int {
    let (full, partial) = second.quotientAndRemainder(dividingBy: 10)
    switch service {
    case .apiGateway:
      return second
    case .billing, .cron:
      return 0
    case .search, .worker:
      let others = count(tenSeconds: full) - 10
      let written = othersCount(within: partial, of: full)
      let search = written * min(3, others) / others
      return service == .search
        ? searchCount(tenSeconds: full) + search
        : lineCount(tenSeconds: full) - 10 * full - searchCount(tenSeconds: full)
          + written - search
    }
  }

  /// The worker's and the search service's lines in the first `seconds` seconds of a ten
  /// seconds.
  private static func othersCount(within seconds: Int, of tenSeconds: Int) -> Int {
    ((count(tenSeconds: tenSeconds) - 10) * seconds + 9) / 10
  }

  /// The search service's lines in the first `full` ten seconds: three in each but the
  /// first, which has room for two.
  private static func searchCount(tenSeconds full: Int) -> Int {
    full == 0 ? 0 : 3 * full - 1
  }

  private static func line(_ position: Int, of service: Service) -> Line {
    switch service {
    case .apiGateway:
      let second = position + 1
      let (level, message, trace) = gatewayEntry(second % 8)
      return Line(
        id: position, second: second, level: level, message: message, trace: trace)
    case .billing, .cron:
      preconditionFailure("\(service.name) writes no lines")
    case .search:
      let full = (position + 1) / 3
      let second = otherSecond(
        position - searchCount(tenSeconds: full), tenSeconds: full, isSearch: true)
      let (message, trace) = searchEntry(position % 4)
      return Line(
        id: position, second: second, level: .info, message: message, trace: trace)
    case .worker:
      let full = workerTenSeconds(holding: position)
      let before = lineCount(of: .worker, through: full * 10)
      let second = otherSecond(position - before, tenSeconds: full, isSearch: false)
      let (message, trace) = workerEntry(position % 5)
      return Line(
        id: position, second: second, level: .info, message: message, trace: trace)
    }
  }

  /// The ten seconds in which the worker wrote the line at `position`.
  private static func workerTenSeconds(holding position: Int) -> Int {
    var target = position
    var skipped = 0
    let opening = workerTotals[openingCounts.count]
    if position >= opening {
      let repeated = opening - workerTotals[repeatStart]
      let past = position - opening
      target = workerTotals[repeatStart] + past % repeated
      skipped = 6 * (past / repeated + 1)
    }
    // The totals never fall, so those not past the target lead the list.
    return workerTotals.prefix { $0 <= target }.count - 1 + skipped
  }

  /// The second of the `ordinal`th line the search service, or else the worker, wrote in a
  /// ten seconds.
  private static func otherSecond(
    _ ordinal: Int,
    tenSeconds: Int,
    isSearch: Bool
  ) -> Int {
    let others = count(tenSeconds: tenSeconds) - 10
    let search = min(3, others)
    var left = ordinal
    for slot in 0..<others
    where ((slot + 1) * search / others > slot * search / others) == isSearch {
      if left == 0 {
        return tenSeconds * 10 + slot * 10 / others + 1
      }
      left -= 1
    }
    preconditionFailure("no such line in these ten seconds")
  }

  /// The gateway's lines come round every eight seconds.
  private static func gatewayEntry(_ step: Int) -> (Level, String, String) {
    switch step {
    case 0: (.warn, "retry 1 of 3: inventory timed out after 2s", "8f21d1")
    case 1: (.info, "GET /v1/orders/9931 200 9ms", "8f21e0")
    case 2: (.error, "inventory: connection refused 10.0.4.12:8443", "8f21d1")
    case 3: (.info, "GET /healthz 200 1ms", "8f21e7")
    case 4: (.info, "GET /v1/orders 200 12ms", "8f21ea")
    case 5: (.info, "GET /v1/orders 200 14ms", "8f21c0")
    case 6: (.info, "GET /v1/stock/118 200 3ms", "8f21c4")
    default: (.info, "POST /v1/orders 201 41ms", "8f21d1")
    }
  }

  private static func searchEntry(_ step: Int) -> (String, String) {
    switch step {
    case 0: ("GET /v1/search?q=desk 200 18ms", "8f22a0")
    case 1: ("index products: 128 changed in 44ms", "8f22a3")
    case 2: ("GET /v1/search?q=lamp 200 7ms", "8f22a9")
    default: ("GET /v1/search?q=chair 200 11ms", "8f22b4")
    }
  }

  private static func workerEntry(_ step: Int) -> (String, String) {
    switch step {
    case 0: ("job email.receipt done in 84ms", "8f2307")
    case 1: ("job stock.sync done in 12ms", "8f230c")
    case 2: ("job invoice.render done in 230ms", "8f2311")
    case 3: ("job image.resize done in 61ms", "8f2318")
    default: ("job cart.expire done in 5ms", "8f231d")
    }
  }
}
